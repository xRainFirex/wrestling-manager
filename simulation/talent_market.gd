extends RefCounted
class_name TalentMarket

## (Phase 99) THE WORLD TALENT MARKET - pure logic, no UI. Besides the classic free-agent pool (GameState.free_agents, full Wrestlers -
## see FreeAgency), every Market territory has its own scene of unsigned wrestlers: 100-300 each, by the size of the market
## (get_target), about 2,900 across the world (since 2026-10-11 1,000 to 6,000 - the game's WORLD_SIZES choice). They are kept as small RECORDS in GameState.talent_market["records"], not as Wrestlers:
## a record is the summary the Free Agency screen filters and sorts on (name, nationality, territory, sex, age, height, weight, best
## style, gimmick, alignment, ability, potential, popularity, asking wage) plus the SEED it was generated from. A full Wrestler costs ~5 KB
## of save and a place in every system that walks the free agents; a record ~300 bytes and nothing.
##
## - MATERIALISING (materialize): opening a record's profile, scouting it, booking a tryout or talking terms rebuilds the Wrestler from its
##   seed (WrestlerGenerator is deterministic for a seed - same attributes, moves, personality), restores the summary on top (name,
##   nationality, age, size, wage), moves it into GameState.free_agents and drops the record. From then on it is an ordinary free agent.
## - TURNOVER (monthly_update): each month about MONTHLY_DEPARTURES of each territory sign with someone local and leave the market, the
##   ask of anyone unsigned for ASK_DROP_AFTER_DAYS may drop by ASK_DROP (down to ASK_FLOOR of where it started), and fresh faces - mostly
##   young - top every territory back up. Every January the records age a year (over RETIRE_AGE they leave).
## - KNOWLEDGE (fog of war): a record's ratings show as Scouting.describe_rating bands from what your scouts know - its entry in
##   PlayerProfile.scouting_knowledge (by name, so it carries over when it materialises), raised to TERRITORY_KNOWLEDGE in a territory a
##   Scout covers (Scouting territories, via Market.REGIONS "scout") and to CAMP_KNOWLEDGE by an open tryout camp.
## - INTEREST (get_interest): how keen someone is on you, 0-100 - your reputation in their territory, how far it is from your home, whether
##   your promotion is big enough for their ability, their language, and (a Wrestler) their opinion of you. It moves their ask
##   (get_interest_multiplier, through Contracts.get_ask) and below REFUSE_BELOW they won't talk (Contracts.get_refusal).
## - WORK VISAS (needs_visa): a non-American signing for a US-based promotion costs VISA_FEE and can't work until Wrestler.visa_until_day
##   (VISA_DAYS by their part of the world) - FreeAgency.sign applies it; MatchTypes.validate and the pickers respect it.
## - THE SHORTLIST (talent_market["shortlist"]): keys "m:<id>" (a record) or "w:<name>" (a free agent or a rival's wrestler). The Inbox
##   tells you when a rival bids, an ask drops, someone signs elsewhere, or a rival deal of theirs is nearly up (weekly / monthly_update).
## - OPEN TRYOUT CAMPS (hold_camp): pay CAMP_COST (+ travel) to hold a camp in a territory: every free agent there becomes well scouted
##   (CAMP_KNOWLEDGE), a few unknown rookies turn up (CAMP_ROOKIES), and the best prospects are written up in the Inbox. One per territory
##   every CAMP_COOLDOWN_DAYS.

const POOL_MIN: int = 100
const POOL_MAX: int = 300
## A territory's Market "size" from SIZE_LOW (POOL_MIN records) to SIZE_HIGH (POOL_MAX).
const SIZE_LOW: float = 0.5
const SIZE_HIGH: float = 1.2
## Who lives in each territory: nationality -> weight.
const TERRITORY_NATIONALITIES: Dictionary = {
	"US East Coast": {"American": 1.0}, "US Midwest": {"American": 1.0}, "US South": {"American": 1.0}, "US West Coast": {"American": 1.0},
	"Canada": {"Canadian": 1.0},
	"Mexico & Central America": {"Mexican": 0.75, "Puerto Rican": 0.15, "Jamaican": 0.1},
	"UK & Ireland": {"British": 0.6, "Scottish": 0.15, "Irish": 0.15, "Welsh": 0.1},
	"Continental Europe": {"German": 0.25, "French": 0.15, "Italian": 0.12, "Spanish": 0.12, "Dutch": 0.1, "Polish": 0.1, "Swedish": 0.08, "Russian": 0.08},
	"Middle East & North Africa": {"Egyptian": 0.4, "Moroccan": 0.3, "Saudi": 0.3},
	"Sub-Saharan Africa": {"Nigerian": 0.45, "South African": 0.4, "Ghanaian": 0.15},
	"Japan": {"Japanese": 1.0},
	"Rest of Asia": {"Korean": 0.3, "Chinese": 0.25, "Filipino": 0.25, "Indian": 0.2},
	"Australia & New Zealand": {"Australian": 0.75, "New Zealander": 0.25},
	"South America": {"Argentine": 0.5, "Brazilian": 0.5},
}
const MONTHLY_DEPARTURES: float = 0.06
const FRESH_YOUNG_SHARE: float = 0.75
const RETIRE_AGE: int = 46
const ASK_DROP_AFTER_DAYS: int = 60
const ASK_DROP_CHANCE: float = 0.35
const ASK_DROP: float = 0.1
const ASK_FLOOR: float = 0.6
## Scouting errors on a record (rating points either way), like a classic free agent's (FreeAgency.MAX_*_ERROR).
const ABILITY_ERROR: int = 8
const POTENTIAL_ERROR: int = 15
const TERRITORY_KNOWLEDGE: int = 40
## Interest.
const INTEREST_BASE: float = 60.0
const OPPORTUNITY_BONUS: float = 8.0
## Below this they won't talk at all - the same line as the "Not interested" word.
const REFUSE_BELOW: int = 30
const INTEREST_WORDS: Array = [[70, "Keen"], [50, "Open"], [30, "Lukewarm"], [0, "Not interested"]]
## Work visas.
const VISA_FEE: Dictionary = {"Global": 6000, "National": 4000, "Regional": 2500, "Independent": 1500}
const VISA_DAYS: Dictionary = {"North America": 14, "Europe & Africa": 28, "Asia & Oceania": 35}
const VISA_DAYS_SPREAD: int = 7
## Open tryout camps.
const CAMP_COST: Dictionary = {"Global": 60000, "National": 25000, "Regional": 8000, "Independent": 3000}
const CAMP_COOLDOWN_DAYS: int = 60
const CAMP_KNOWLEDGE: int = 80
const CAMP_ROOKIES_MIN: int = 3
const CAMP_ROOKIES_MAX: int = 5
const CAMP_REPORT_COUNT: int = 5
const SHORTLIST_MAX: int = 80


# --- State ------------------------------------------------------------------------------------------------

static func _state() -> Dictionary:
	var state: Dictionary = GameState.talent_market
	if not state.has("records"):
		state["records"] = []
		state["next_id"] = 1
		state["shortlist"] = []
		state["camps"] = {}
	return state


static func get_records() -> Array:
	return _state()["records"]


## Builds the market if it is empty (a new game, or the first use on an older save): every territory filled to its target.
static func ensure() -> void:
	if GameState.promotion == null:
		return
	var state: Dictionary = _state()
	if bool(state.get("built", false)):
		return
	state["built"] = true
	var taken: Dictionary = _taken_names()
	for territory in Market.REGIONS:
		for i in range(get_target(territory)):
			get_records().append(_new_record(territory, false, taken))


## How many free agents a territory's market holds: POOL_MIN to POOL_MAX by its Market size (about 2,900 in all), scaled so the world
## holds the game's chosen WORLD_SIZES total.
static func get_target(territory: String) -> int:
	return maxi(int(round(_get_base_target(territory) * get_size_factor())), 1)


static func _get_base_target(territory: String) -> int:
	var t: float = clampf((Market.get_region_size(territory) - SIZE_LOW) / (SIZE_HIGH - SIZE_LOW), 0.0, 1.0)
	return int(round(lerpf(POOL_MIN, POOL_MAX, t)))


# --- The world's size (2026-10-11) -------------------------------------------------------------------------

## How many unsigned wrestlers the world's market holds, chosen on the New Game wizard (PlayerProfile.talent_market_size), like a football
## manager's database size. A bigger world means more to find, but every month's turnover takes longer and the save grows with it.
const WORLD_SIZES: Dictionary = {
	"Small": {"total": 1000, "blurb": "About 1,000 unsigned wrestlers around the world. The quickest days and the smallest saves, but fewer hidden gems."},
	"Regular": {"total": 2900, "blurb": "About 2,900 unsigned wrestlers around the world - the standard world."},
	"Large": {"total": 4000, "blurb": "About 4,000 unsigned wrestlers. More to scout and sign; month-ends take a little longer and saves are a little bigger."},
	"Massive": {"total": 6000, "blurb": "About 6,000 unsigned wrestlers. The deepest world; month-ends are slower and saves noticeably bigger."},
}
const WORLD_SIZE_NAMES: Array[String] = ["Small", "Regular", "Large", "Massive"]
const DEFAULT_WORLD_SIZE: String = "Regular"


## The game's world size (Regular with no player, or for a save from before the choice).
static func get_size_name() -> String:
	var player: PlayerProfile = GameState.player
	if player == null or not WORLD_SIZES.has(player.talent_market_size):
		return DEFAULT_WORLD_SIZE
	return player.talent_market_size


## What each territory's base target is multiplied by so the world adds up to its size's total.
static func get_size_factor() -> float:
	var base_total: int = 0
	for territory in Market.REGIONS:
		base_total += _get_base_target(territory)
	return float(WORLD_SIZES[get_size_name()]["total"]) / maxf(base_total, 1.0)


static func count_in(territory: String) -> int:
	var count: int = 0
	for record in get_records():
		if String(record["territory"]) == territory:
			count += 1
	return count


static func find_record(id: int) -> Dictionary:
	for record in get_records():
		if int(record["id"]) == id:
			return record
	return {}


# --- Making records -----------------------------------------------------------------------------------------

## Every wrestler name already in the world (so a record never shares one).
static func _taken_names() -> Dictionary:
	var taken: Dictionary = {}
	for group in [GameState.roster, GameState.trainees, GameState.free_agents, GameState.other_wrestlers, GameState.alumni, GameState.prospects]:
		for w in group:
			taken[w.wrestler_name] = true
	for record in get_records():
		taken[String(record["name"])] = true
	return taken


static func _pick_nationality(territory: String) -> String:
	var weights: Dictionary = TERRITORY_NATIONALITIES.get(territory, {"American": 1.0})
	var total: float = 0.0
	for key in weights:
		total += float(weights[key])
	var roll: float = randf() * total
	for key in weights:
		roll -= float(weights[key])
		if roll <= 0.0:
			return String(key)
	return String(weights.keys()[0])


## A new record for `territory`. `fresh`: new to the business (mostly 18-26, some 27-38) rather than the mixed ages of a new game's market.
## `rookie`: an open tryout camp's find (18-23, the most promising of a few tries).
static func _new_record(territory: String, fresh: bool, taken: Dictionary, rookie: bool = false) -> Dictionary:
	var state: Dictionary = _state()
	var record: Dictionary = {}
	var best: Wrestler = null
	for attempt in range(3 if rookie else 1):
		# "gen" 2: generated with builds shaping the attributes (after phase 100); a record without it rebuilds with the legacy generator.
		var candidate: Dictionary = {"territory": territory, "nationality": _pick_nationality(territory), "gender": Divisions.roll_gender(), "seed": randi(), "gen": 2}
		if rookie:
			candidate["age_lo"] = 18
			candidate["age_hi"] = 23
		elif fresh:
			var young: bool = randf() < FRESH_YOUNG_SHARE
			candidate["age_lo"] = 18 if young else 27
			candidate["age_hi"] = 26 if young else 38
		else:
			candidate["age_lo"] = 19
			candidate["age_hi"] = 40
		var w: Wrestler = _build_wrestler(candidate)
		if best == null or w.potential_rating > best.potential_rating:
			best = w
			record = candidate
	record["id"] = int(state["next_id"])
	state["next_id"] = int(state["next_id"]) + 1
	var record_name: String = NamePool.get_name_for_nationality(String(record["nationality"]), String(record["gender"]))
	var attempts: int = 0
	while taken.has(record_name) and attempts < 40:
		record_name = NamePool.get_name_for_nationality(String(record["nationality"]), String(record["gender"]))
		attempts += 1
	taken[record_name] = true
	record["name"] = record_name
	record["age"] = best.age
	record["height"] = best.height_inches
	record["weight"] = best.weight_lbs
	record["style"] = Market.get_best_style(best)
	record["gimmick"] = best.gimmick
	record["disposition"] = best.disposition
	record["ability"] = snappedf(best.get_overall_rating(), 0.1)
	record["potential"] = snappedf(best.potential_rating, 0.1)
	record["popularity"] = best.popularity
	record["wage"] = Contracts.get_market_wage(best)
	record["base_wage"] = int(record["wage"])
	record["arrived"] = GameState.get_total_days_elapsed()
	record["last_drop"] = int(record["arrived"])
	record["err_ca"] = randi_range(-ABILITY_ERROR, ABILITY_ERROR)
	record["err_pa"] = randi_range(-POTENTIAL_ERROR, POTENTIAL_ERROR)
	if rookie:
		record["camp"] = true
	return record


## The Wrestler a record was (or will be) generated as: the generator re-run from the record's seed, which gives the same person every
## time. The global random sequence is put back afterwards, so this doesn't disturb anything else's dice.
static func _build_wrestler(record: Dictionary) -> Wrestler:
	var resume: int = randi()
	seed(int(record["seed"]))
	var bank: String = NamePool.get_pool_for_nationality(String(record["nationality"]))
	var classic_bank: String = bank if NamePool.POOL_NATIONALITIES.has(bank) else ""
	WrestlerGenerator.legacy_builds = int(record.get("gen", 1)) < 2
	var w: Wrestler = WrestlerGenerator.generate_wrestler([] as Array[int], int(record["age_lo"]), int(record["age_hi"]), String(record["gender"]), classic_bank)
	WrestlerGenerator.legacy_builds = false
	seed(resume)
	return w


## Turns a record into a real free agent (see the header): the Wrestler, its summary restored, in GameState.free_agents; the record and
## any shortlist key move over to the Wrestler. Returns it (null if there is no such record).
static func materialize(id: int) -> Wrestler:
	var record: Dictionary = find_record(id)
	if record.is_empty():
		return null
	var known: int = get_record_knowledge(record)
	var w: Wrestler = _build_wrestler(record)
	w.wrestler_name = String(record["name"])
	w.nationality = String(record["nationality"])
	w.age = int(record["age"])
	w.height_inches = int(record["height"])
	w.weight_lbs = int(record["weight"])
	w.home_region = String(record["territory"])
	w.market_id = id
	w.salary_per_show = int(record["wage"])
	w.contract_weeks_remaining = 0
	w.employer = ""
	w.opinion_of_you = 50
	w.scouting_error = int(record["err_pa"])
	w.ability_error = int(record["err_ca"])
	get_records().erase(record)
	GameState.free_agents.append(w)
	if GameState.player != null and Scouting.is_fog_active():
		GameState.player.scouting_knowledge[w.wrestler_name] = maxi(int(GameState.player.scouting_knowledge.get(w.wrestler_name, 0)), known)
	for item in _state()["shortlist"]:
		if String(item["key"]) == "m:%d" % id:
			item["key"] = "w:%s" % w.wrestler_name
	return w


# --- Every month and week -------------------------------------------------------------------------------------

## The 1st of every month (after FreeAgency's pool has turned over): departures, ask drops, arrivals, and (in January) birthdays.
static func monthly_update() -> void:
	if GameState.promotion == null:
		return
	ensure()
	var records: Array = get_records()
	var today: int = GameState.get_total_days_elapsed()
	var shortlisted: Dictionary = _shortlist_set()
	# Birthdays (January), and the oldest hang up their boots.
	if GameState.current_month == 1:
		for record in records.duplicate():
			record["age"] = int(record["age"]) + 1
			if int(record["age"]) >= RETIRE_AGE:
				_remove(record, shortlisted, "%s has retired from wrestling." % record["name"])
	# Departures: some sign with someone local.
	for territory in Market.REGIONS:
		var here: Array = []
		for record in records:
			if String(record["territory"]) == territory:
				here.append(record)
		here.shuffle()
		for record in here.slice(0, int(round(here.size() * MONTHLY_DEPARTURES))):
			_remove(record, shortlisted, "%s has signed with a promotion in %s and is off the market." % [record["name"], territory])
	# Ask drops for anyone left on the shelf.
	for record in records:
		if today - int(record["last_drop"]) >= ASK_DROP_AFTER_DAYS and randf() < ASK_DROP_CHANCE:
			var floor_wage: int = int(round(int(record["base_wage"]) * ASK_FLOOR))
			var dropped: int = maxi(int(round(int(record["wage"]) * (1.0 - ASK_DROP) / 10.0) * 10), floor_wage)
			record["last_drop"] = today
			if dropped < int(record["wage"]):
				var before: int = int(record["wage"])
				record["wage"] = dropped
				if shortlisted.has("m:%d" % int(record["id"])):
					Inbox.post("Talent", "Shortlist: %s has lowered their ask" % record["name"],
						"%s (%s) has been on the market a while and now asks about %s a show instead of %s." % [record["name"], record["territory"], UITheme.money(dropped), UITheme.money(before)],
						"res://ui/screens/free_agency_screen.tscn")
	# Arrivals: every territory topped back up with fresh faces.
	var taken: Dictionary = _taken_names()
	for territory in Market.REGIONS:
		var missing: int = get_target(territory) - count_in(territory)
		for i in range(maxi(missing, 0)):
			records.append(_new_record(territory, true, taken))


## A record leaves the market: its scouting notes go with it, and a shortlisted one says so (`why`).
static func _remove(record: Dictionary, shortlisted: Dictionary, why: String) -> void:
	get_records().erase(record)
	var key: String = "m:%d" % int(record["id"])
	if shortlisted.has(key):
		Inbox.post("Talent", "Shortlist: %s is gone" % record["name"], why, "res://ui/screens/free_agency_screen.tscn")
		remove_from_shortlist(key)
	if GameState.player != null:
		GameState.player.scouting_knowledge.erase(String(record["name"]))


## Every Monday: work visas that have come through, and the shortlist's news (a rival bid, a rival deal nearly up, a signing elsewhere).
static func weekly_update() -> void:
	if GameState.promotion == null:
		return
	var today: int = GameState.get_total_days_elapsed()
	for w in GameState.roster:
		if w.visa_until_day >= 0 and w.visa_until_day <= today:
			w.visa_until_day = -1
			Inbox.post("Talent", "%s's work visa is through" % w.wrestler_name, "%s's work visa has been approved: they can be booked from today." % w.wrestler_name, "wrestler:%s" % w.wrestler_name)
	for item in (_state()["shortlist"] as Array).duplicate():
		var key: String = String(item["key"])
		if not key.begins_with("w:"):
			continue
		var w: Wrestler = GameState.find_wrestler_anywhere(key.substr(2))
		if w == null or w.retired or GameState.roster.has(w):
			remove_from_shortlist(key)
			continue
		var bid: Dictionary = Bidding.get_best(w) if GameState.free_agents.has(w) else {}
		if not bid.is_empty() and String(item.get("bid", "")) != String(bid["rival"]):
			item["bid"] = String(bid["rival"])
			Inbox.post("Talent", "Shortlist: %s has bid for %s" % [bid["rival"], w.wrestler_name], Bidding.describe(bid) + " Match it before it runs out or lose them.",
				"res://ui/screens/free_agency_screen.tscn")
		if Bidding.is_rival_talent(w):
			if String(item.get("employer", "")) != w.employer:
				if String(item.get("employer", "")) == "" and bool(item.get("was_free", false)):
					Inbox.post("Talent", "Shortlist: %s has signed with %s" % [w.wrestler_name, w.employer], "%s is now under contract with %s. They stay on your shortlist: you'll hear when the deal nears its end." % [w.wrestler_name, w.employer],
						"res://ui/screens/free_agency_screen.tscn")
				item["employer"] = w.employer
				item["end_alerted"] = false
			if w.contract_weeks_remaining <= 4 and not bool(item.get("end_alerted", false)):
				item["end_alerted"] = true
				Inbox.post("Talent", "Shortlist: %s's deal with %s is nearly up" % [w.wrestler_name, w.employer],
					"%s's contract with %s ends in %s. You can approach them now from Free Agency (Signable Elsewhere)." % [w.wrestler_name, w.employer, Contracts.describe_weeks(w.contract_weeks_remaining)],
					"res://ui/screens/free_agency_screen.tscn")
		else:
			item["was_free"] = GameState.free_agents.has(w)


# --- Knowledge and ratings ----------------------------------------------------------------------------------

## The covered territories (a Scout on their scouting patch) - checked once per call site that loops many records.
static func get_covered_territories() -> Dictionary:
	var banks: Array[String] = Staff.get_covered_territories()
	var covered: Dictionary = {}
	for territory in Market.REGIONS:
		var bank: String = Scouting.get_territory_for_market(territory)
		if bank != "" and banks.has(bank):
			covered[territory] = true
	return covered


## What your scouts know about a record, 0-100 (see the header). `covered`: get_covered_territories, passed in when looping.
static func get_record_knowledge(record: Dictionary, covered: Dictionary = {}) -> int:
	if not Scouting.is_fog_active():
		return Scouting.MAX_KNOWLEDGE
	var known: int = int(GameState.player.scouting_knowledge.get(String(record["name"]), 0)) if GameState.player != null else 0
	if covered.is_empty():
		covered = get_covered_territories()
	if covered.has(String(record["territory"])):
		known = maxi(known, TERRITORY_KNOWLEDGE)
	return clampi(known, 0, Scouting.MAX_KNOWLEDGE)


## A record's ability and potential as the player may see them ({"ability", "potential"} - Scouting.describe_rating shapes).
static func describe_record_ratings(record: Dictionary, known: int) -> Dictionary:
	var estimate: Dictionary = estimate_record(record)
	return {"ability": Scouting.describe_rating(float(record["ability"]), float(estimate["ability"]), known),
		"potential": Scouting.describe_rating(float(record["potential"]), float(estimate["potential"]), known)}


## A record's ability and potential as your staff estimate them, 0-100 ({"ability", "potential"}): its estimation errors, shrunk the better
## your staff judge talent (get_estimate_shrink). (Also what a delegated Signings search goes by - Delegation._signings.) A loop over many
## records passes `shrink` (get_estimate_shrink, read once) - working it out scans the scouts every call.
static func estimate_record(record: Dictionary, shrink: Vector2 = Vector2(-1.0, -1.0)) -> Dictionary:
	if shrink.x < 0.0:
		shrink = get_estimate_shrink()
	var est_ca: float = clampf(float(record["ability"]) + int(record["err_ca"]) * shrink.x, 0.0, 100.0)
	var est_pa: float = clampf(maxf(float(record["potential"]) + int(record["err_pa"]) * shrink.y, est_ca), 0.0, 100.0)
	return {"ability": est_ca, "potential": est_pa}


## How much of a record's estimation error is left after your scouts' judgement: (ability, potential), 1.0 (none of it judged away) down
## to 0.15.
static func get_estimate_shrink() -> Vector2:
	return Vector2(1.0 - 0.85 * Staff.get_judging("judging_ability"), 1.0 - 0.85 * Staff.get_judging("judging_potential"))


# --- Interest and visas -------------------------------------------------------------------------------------

## How keen someone from `territory` with this `ability` (0-100), `nationality` and `opinion` of you is to join you, 0-100.
static func get_interest(territory: String, ability: float, nationality: String, opinion: int = 50) -> int:
	if GameState.promotion == null:
		return 50
	var score: float = INTEREST_BASE
	if Market.REGIONS.has(territory):
		score += (Market.get_reputation(territory) - 40) * 0.4
		score -= minf(Market.get_distance(Market.get_home_region(), territory) / 600.0, 1.0) * 18.0
	# A star wants a big stage - and for a modest worker, a promotion above their level is the break of a lifetime (OPPORTUNITY_BONUS a
	# tier, up to two).
	var wants: int = 0 if ability < 50.0 else (1 if ability < 62.0 else (2 if ability < 72.0 else 3))
	var rank: int = int(Rivals.TIER_RANK.get(GameState.promotion.tier, 1))
	score -= maxi(wants - rank, 0) * 14.0
	score += mini(maxi(rank - wants, 0), 2) * OPPORTUNITY_BONUS
	if Languages.get_native_language(nationality) != "English":
		score -= 6.0
	score += (opinion - 50) * 0.5
	return clampi(int(round(score)), 0, 100)


static func get_wrestler_interest(w: Wrestler) -> int:
	return get_interest(Contracts.get_home_region(w), w.get_overall_rating(), w.nationality, w.opinion_of_you)


static func get_interest_word(interest: int) -> String:
	for entry in INTEREST_WORDS:
		if interest >= int(entry[0]):
			return String(entry[1])
	return "Not interested"


static func get_interest_color(interest: int) -> Color:
	if interest >= 70:
		return UITheme.GREEN
	if interest >= 50:
		return UITheme.TEAL
	if interest >= 30:
		return UITheme.YELLOW
	return UITheme.RED


## What their interest does to their ask: a keen one comes cheaper, a reluctant one wants more (x0.9 - x1.3).
static func get_interest_multiplier(interest: int) -> float:
	return clampf(1.0 + (55 - interest) * 0.006, 0.9, 1.3)


## Does signing someone of this nationality need a work visa? (Every promotion is US-based - Market.STARTING_REGIONS.)
static func needs_visa(nationality: String) -> bool:
	return nationality != "American"


static func get_visa_fee() -> int:
	return int(VISA_FEE.get(GameState.promotion.tier, 2500)) if GameState.promotion != null else 0


## How many days a visa takes for someone of this nationality (by their part of the world), give or take VISA_DAYS_SPREAD.
static func get_visa_days(nationality: String) -> int:
	var group: String = Market.get_group(Market.get_region_for_nationality(nationality))
	return int(VISA_DAYS.get(group, 28))


static func is_awaiting_visa(w: Wrestler) -> bool:
	return w != null and w.visa_until_day > GameState.get_total_days_elapsed()


static func get_visa_days_left(w: Wrestler) -> int:
	return maxi(w.visa_until_day - GameState.get_total_days_elapsed(), 0)


## A just-signed foreign worker: the fee is paid and they wait for their papers (FreeAgency.sign calls this).
static func start_visa(w: Wrestler) -> void:
	if not needs_visa(w.nationality):
		return
	var days: int = maxi(get_visa_days(w.nationality) + randi_range(-VISA_DAYS_SPREAD, VISA_DAYS_SPREAD), 7)
	w.visa_until_day = GameState.get_total_days_elapsed() + days
	Finances.record_expense("Overheads", get_visa_fee(), "Work visa - %s" % w.wrestler_name)
	Inbox.post("Talent", "%s is waiting for a work visa" % w.wrestler_name,
		"%s's work visa is in hand (%s). They can't be booked until it comes through, around %s." % [w.wrestler_name, UITheme.money(get_visa_fee()), GameState.get_date_from_total_days(w.visa_until_day)],
		"wrestler:%s" % w.wrestler_name)


# --- The shortlist --------------------------------------------------------------------------------------------

static func _shortlist_set() -> Dictionary:
	var keys: Dictionary = {}
	for item in _state()["shortlist"]:
		keys[String(item["key"])] = true
	return keys


static func get_shortlist_keys() -> Dictionary:
	return _shortlist_set()


static func is_shortlisted(key: String) -> bool:
	return _shortlist_set().has(key)


## Adds or removes a key: "added", "removed", or "full" (SHORTLIST_MAX reached - nothing changed).
static func toggle_shortlist(key: String) -> String:
	if is_shortlisted(key):
		remove_from_shortlist(key)
		return "removed"
	var shortlist: Array = _state()["shortlist"]
	if shortlist.size() >= SHORTLIST_MAX:
		return "full"
	var item: Dictionary = {"key": key}
	if key.begins_with("w:"):
		var w: Wrestler = GameState.find_wrestler_anywhere(key.substr(2))
		if w != null:
			item["employer"] = w.employer if Bidding.is_rival_talent(w) else ""
			item["was_free"] = GameState.free_agents.has(w)
	shortlist.append(item)
	return "added"


static func remove_from_shortlist(key: String) -> void:
	var shortlist: Array = _state()["shortlist"]
	for item in shortlist.duplicate():
		if String(item["key"]) == key:
			shortlist.erase(item)


# --- Open tryout camps -----------------------------------------------------------------------------------------

static func get_camp_cost(territory: String) -> int:
	return int(CAMP_COST.get(GameState.promotion.tier, 8000)) + Market.get_travel_cost(territory)


## The day of the last camp held in a territory (-1 = never).
static func get_last_camp(territory: String) -> int:
	return int(_state()["camps"].get(territory, -1))


## "" if a camp can be held in `territory` now, or why not.
static func check_camp(territory: String) -> String:
	if not Market.REGIONS.has(territory):
		return "Unknown territory."
	var last: int = get_last_camp(territory)
	var today: int = GameState.get_total_days_elapsed()
	if last >= 0 and today - last < CAMP_COOLDOWN_DAYS:
		return "You held a camp there recently - the next can be from %s." % GameState.get_date_from_total_days(last + CAMP_COOLDOWN_DAYS)
	if GameState.finances.balance < get_camp_cost(territory):
		return "You can't afford it (%s)." % UITheme.money(get_camp_cost(territory))
	return ""


## Holds an open tryout camp (see the header). Returns {"ok", "text", "rookies": [names]}.
static func hold_camp(territory: String) -> Dictionary:
	var problem: String = check_camp(territory)
	if problem != "":
		return {"ok": false, "text": problem, "rookies": []}
	ensure()
	var cost: int = get_camp_cost(territory)
	Finances.record_expense("Travel", cost, "Open tryout camp - %s" % territory)
	_state()["camps"][territory] = GameState.get_total_days_elapsed()
	var taken: Dictionary = _taken_names()
	var rookies: Array[String] = []
	for i in range(randi_range(CAMP_ROOKIES_MIN, CAMP_ROOKIES_MAX)):
		var record: Dictionary = _new_record(territory, true, taken, true)
		get_records().append(record)
		rookies.append(String(record["name"]))
	# Everyone who turned up is seen properly.
	var here: Array = []
	if GameState.player != null:
		for record in get_records():
			if String(record["territory"]) == territory:
				here.append(record)
				var name_key: String = String(record["name"])
				GameState.player.scouting_knowledge[name_key] = maxi(int(GameState.player.scouting_knowledge.get(name_key, 0)), CAMP_KNOWLEDGE)
		for w in GameState.free_agents:
			if Contracts.get_home_region(w) == territory:
				GameState.player.scouting_knowledge[w.wrestler_name] = maxi(int(GameState.player.scouting_knowledge.get(w.wrestler_name, 0)), CAMP_KNOWLEDGE)
	here.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["potential"]) > float(b["potential"]))
	var lines: Array[String] = []
	for record in here.slice(0, CAMP_REPORT_COUNT):
		var shown: Dictionary = describe_record_ratings(record, get_record_knowledge(record))
		lines.append("- %s (%d, %s, %s): ability %s, potential %s%s" % [record["name"], int(record["age"]), record["nationality"], String(record["style"]).replace("_", "-"),
			shown["ability"]["display"], shown["potential"]["display"], "  - new face" if bool(record.get("camp", false)) and rookies.has(String(record["name"])) else ""])
	var text: String = "%s free agents came to your open tryout camp in %s (%s), %s among them nobody had seen before. The best prospects:\n%s" % [
		UITheme.number(here.size()), territory, UITheme.money(cost), UITheme.plural(rookies.size(), "newcomer"), "\n".join(lines)]
	Inbox.post("Talent", "Tryout camp report: %s" % territory, text, "res://ui/screens/free_agency_screen.tscn")
	return {"ok": true, "text": "Camp held in %s: %s seen, %s new." % [territory, UITheme.number(here.size()), UITheme.plural(rookies.size(), "rookie")], "rookies": rookies}


# --- What the Free Agency screen lists ----------------------------------------------------------------------

## Every entry the screen can show, as plain view rows (see _entry): `which` "free" (the territory records plus the classic pool),
## "shortlist" (whatever is on it, wherever they are) or "elsewhere" (rivals' wrestlers you could approach now, or soon: a handshake
## deal, a deal ending within SOON_WEEKS, or unhappy).
const SOON_WEEKS: int = 26


static func get_entries(which: String) -> Array[Dictionary]:
	ensure()
	var covered: Dictionary = get_covered_territories()
	var shortlisted: Dictionary = _shortlist_set()
	var entries: Array[Dictionary] = []
	match which:
		"free":
			for record in get_records():
				entries.append(_record_entry(record, covered, shortlisted))
			for w in GameState.free_agents:
				entries.append(_wrestler_entry(w, shortlisted))
		"shortlist":
			for key in shortlisted:
				if String(key).begins_with("m:"):
					var record: Dictionary = find_record(int(String(key).substr(2)))
					if not record.is_empty():
						entries.append(_record_entry(record, covered, shortlisted))
				else:
					var w: Wrestler = GameState.find_wrestler_anywhere(String(key).substr(2))
					if w != null and not GameState.roster.has(w):
						entries.append(_wrestler_entry(w, shortlisted))
		"elsewhere":
			for w in GameState.other_wrestlers:
				if not Bidding.is_rival_talent(w) or w.retired or w.retire_on_day >= 0 or w.loan_direction == "out":
					continue
				if Bidding.is_poachable(w) or w.contract_weeks_remaining <= SOON_WEEKS:
					entries.append(_wrestler_entry(w, shortlisted))
	return entries


static func _record_entry(record: Dictionary, covered: Dictionary, shortlisted: Dictionary) -> Dictionary:
	var known: int = get_record_knowledge(record, covered)
	var shown: Dictionary = describe_record_ratings(record, known)
	var key: String = "m:%d" % int(record["id"])
	return {
		"key": key, "record": record, "wrestler": null, "name": String(record["name"]), "territory": String(record["territory"]),
		"nationality": String(record["nationality"]), "gender": String(record["gender"]), "age": int(record["age"]),
		"height": int(record["height"]), "weight": int(record["weight"]),
		"style": String(record["style"]) if known >= Scouting.STYLE_BAND_MIN or not Scouting.is_fog_active() else "",
		"gimmick": String(record["gimmick"]), "disposition": String(record["disposition"]),
		"ability": shown["ability"], "potential": shown["potential"], "known": known,
		"interest": get_interest(String(record["territory"]), float(record["ability"]), String(record["nationality"])),
		"wage": int(record["wage"]), "visa": needs_visa(String(record["nationality"])), "employer": "", "status": "",
		"shortlisted": shortlisted.has(key), "new": bool(record.get("camp", false)),
	}


static func _wrestler_entry(w: Wrestler, shortlisted: Dictionary) -> Dictionary:
	var key: String = "w:%s" % w.wrestler_name
	var known: int = Scouting.get_knowledge(w)
	var rival: Rival = Bidding.get_employer(w)
	var status: String = ""
	if rival != null:
		status = Bidding.describe_poach_window(w) if Bidding.is_poachable(w) else "Deal with %s ends in %s" % [rival.rival_name, Contracts.describe_weeks(w.contract_weeks_remaining)]
	elif not Bidding.get_best(w).is_empty():
		status = "Bid: %s" % Bidding.get_best(w)["rival"]
	return {
		"key": key, "record": {}, "wrestler": w, "name": w.wrestler_name, "territory": Contracts.get_home_region(w),
		"nationality": w.nationality, "gender": w.gender, "age": w.age, "height": w.height_inches, "weight": w.weight_lbs,
		"style": Market.get_best_style(w) if known >= Scouting.STYLE_BAND_MIN or not Scouting.is_fog_active() else "",
		"gimmick": w.gimmick, "disposition": w.disposition,
		"ability": Scouting.get_scouted_display_ca(w), "potential": Scouting.get_scouted_display_pa(w), "known": known,
		"interest": get_wrestler_interest(w),
		"wage": maxi(w.salary_per_show, int(Bidding.get_best(w).get("salary", 0))) if rival == null else maxi(Contracts.get_market_wage(w), w.salary_per_show),
		"visa": needs_visa(w.nationality), "employer": rival.rival_name if rival != null else "", "status": status,
		"poachable": Bidding.is_poachable(w), "shortlisted": shortlisted.has(key), "new": false,
	}


## The Wrestler behind an entry - a record is materialised first (so it can be opened, scouted, tried out or signed).
static func get_wrestler_for(entry: Dictionary) -> Wrestler:
	if entry.get("wrestler") != null:
		return entry["wrestler"]
	var record: Dictionary = entry.get("record", {})
	if record.is_empty():
		return null
	return materialize(int(record["id"]))
