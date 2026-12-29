extends RefCounted
class_name FreeAgency

## The rules for signing and releasing wrestlers - pure logic, no UI. The
## unsigned wrestlers live in GameState.free_agents; the Free Agency screen
## displays them.
##
## - The POOL is a set of wrestlers looking for work. About a third of it signs with other
##   promotions each month (see POOL_TURNOVER) - they stay in the world, working elsewhere
##   until their deals run out (see Lifecycle) - and fresh young faces arrive to top it up.
## - SCOUTS make the pool bigger and better (each new arrival is the best of
##   several tries) and make their reports on a wrestler's POTENTIAL clearer.
##   Without a scout you see a rough guess up to +/-15 out; with a great scout
##   it is within a couple of points. Current ability is always visible.
## - A scout assigned to a TERRITORY (StaffMember.scout_region, set on their profile) has a
##   chance to steer a new arrival from that part of the world into the pool instead of the
##   usual mix (see NamePool's demographic banks, _pick_territory_bias) - see Scouting for the
##   report they file on it every other month.
## - A free agent can be given a TRYOUT (see Tryouts) - a one-off dark match, paid at their
##   usual rate, to see them work before you sign anything.
## - SIGNING is a negotiation (see Contracts): the signing fee is two shows' wages at the
##   agreed rate, and it needs a free roster spot - each tier has a roster cap.
## - RELEASING pays out part of the remaining contract, vacates any title the
##   wrestler held, cancels their upcoming matches, and hurts how the locker room, the
##   talent market and the fans see you - in proportion to how influential they were.

## roster_cap: most wrestlers you can employ.  pool: free agents available
## with no scouts (scouts add up to POOL_SCOUT_BONUS more).
## (Phase 94) Resized with the rosters (Promotion.ROSTER_RANGES): each cap a little over the tier's biggest starting roster, and a pool
## deep enough for a roster that size to shop in.
const TIERS: Dictionary = {
	"Global": {"roster_cap": 215, "pool": 40},
	"National": {"roster_cap": 125, "pool": 32},
	"Regional": {"roster_cap": 52, "pool": 22},
	"Independent": {"roster_cap": 30, "pool": 14},
}
const POOL_SCOUT_BONUS: int = 10
const POOL_TURNOVER: float = 0.3
const SIGNING_FEE_SHOWS: int = 2
const MAX_SEVERANCE_SHOWS: int = Contracts.MAX_SEVERANCE_SHOWS
const CONTRACT_WEEKS: int = 52
const MAX_SCOUTING_ERROR: int = 15
## How far off a report on a wrestler's CURRENT ability can be with no scout at all.
const MAX_ABILITY_ERROR: int = 8


static func get_tier(tier_name: String) -> Dictionary:
	return TIERS.get(tier_name, TIERS["Independent"])


## The most wrestlers you can employ - the tier's cap, or a few more than the size the
## promotion started with if that is bigger (a big roll, or a custom promotion).
static func get_roster_cap() -> int:
	# (Phase 75) plus any extra places the board has granted (Boardroom.submit_board_request).
	return maxi(int(get_tier(GameState.promotion.tier)["roster_cap"]), GameState.promotion.roster_size + 4) + GameState.promotion.board_roster_bonus


## How many free agents the pool holds at the moment: more with a good scout.
static func get_pool_size() -> int:
	var base: int = int(get_tier(GameState.promotion.tier)["pool"])
	return base + int(round(POOL_SCOUT_BONUS * Staff.get_scouting_strength()))


static func has_free_spot() -> bool:
	return GameState.roster.size() < get_roster_cap()


# --- Making the pool ------------------------------------------------------------------

## A fresh pool for a new game (or an old save that never had one).
static func create_pool() -> Array[Wrestler]:
	var pool: Array[Wrestler] = []
	_refill(pool)
	return pool


## Every 1st of the month (from GameState.advance_day): some free agents sign with other
## promotions (they stay in the world - see Lifecycle.sign_elsewhere), and the pool is
## topped back up with fresh talent.
static func monthly_update() -> void:
	var pool: Array[Wrestler] = GameState.free_agents
	var leaving: int = int(round(pool.size() * POOL_TURNOVER))
	for i in range(leaving):
		# (Someone with a rival bid open is left for you to sign or lose - see Bidding.)
		var unbid: Array[Wrestler] = []
		for candidate in pool:
			if not Bidding.has_offers(candidate):
				unbid.append(candidate)
		if not unbid.is_empty():
			var gone: Wrestler = unbid[randi() % unbid.size()]
			pool.erase(gone)
			Lifecycle.sign_elsewhere(gone)
	_refill(pool, true)


## (Phase 115) How much a scout's style brief weighs in picking an arrival (potential points).
const FOCUS_BONUS: float = 15.0


## Tops the pool up to its target size. `fresh`: the arrivals are new to the business
## (mostly young), rather than the mixed ages of a pool made at the start of a game.
static func _refill(pool: Array[Wrestler], fresh: bool = false) -> void:
	var target: int = get_pool_size()
	# Better scouting = more tries at each arrival, keeping the most promising.
	var tries: int = 1 + int(round(2.0 * Staff.get_scouting_strength()))
	# (Phase 115) A Scout told to look for a style (StaffMember.scout_focus) looks a little harder, and a candidate who works it counts
	# FOCUS_BONUS more potential in the comparison.
	var focuses: Array[String] = []
	for scout in Staff.get_members("Scout"):
		if scout.scout_focus != "" and not focuses.has(scout.scout_focus):
			focuses.append(scout.scout_focus)
	if not focuses.is_empty():
		tries += 1
	var promotion: Promotion = GameState.promotion
	while pool.size() < target:
		var best: Wrestler = null
		var best_score: float = -1.0
		for i in range(tries):
			var candidate: Wrestler = _new_face(promotion, fresh)
			var score: float = candidate.potential_rating + (FOCUS_BONUS if focuses.has(Market.get_best_style(candidate)) else 0.0)
			if best == null or score > best_score:
				best = candidate
				best_score = score
		best.popularity = clampi(best.popularity + promotion.popularity_offset, 0, 100)
		if fresh:
			# Some are from wrestling families (a child or sibling of someone already in the game).
			Families.maybe_make_relative(best)
		best.salary_per_show = Contracts.get_market_wage(best)
		best.contract_weeks_remaining = 0
		best.opinion_of_you = randi_range(42, 58)
		best.scouting_error = randi_range(-MAX_SCOUTING_ERROR, MAX_SCOUTING_ERROR)
		best.ability_error = randi_range(-MAX_ABILITY_ERROR, MAX_ABILITY_ERROR)
		_make_name_unique(best, pool)
		pool.append(best)


## One new wrestler for the pool. Fresh talent is mostly young (18-26) with a few
## experienced hands (27-38); the pool made at the start of a game has every age.
static func _new_face(promotion: Promotion, fresh: bool) -> Wrestler:
	var forced_pool: String = _pick_territory_bias()
	if not fresh:
		return WrestlerGenerator.generate_wrestler(promotion.favoured_archetypes, 20, 45, "", forced_pool)
	if randf() < 0.75:
		return WrestlerGenerator.generate_wrestler(promotion.favoured_archetypes, 18, 26, "", forced_pool)
	return WrestlerGenerator.generate_wrestler(promotion.favoured_archetypes, 27, 38, "", forced_pool)


## Chance a new arrival is steered towards a scouted territory rather than the usual weighted
## mix (see NamePool.NAME_POOL_WEIGHTS) - the point of assigning a Scout to one.
const TERRITORY_BIAS_CHANCE: float = 0.5


## "" (no bias) or a demographic bank a Scout is covering, weighted by how strong their
## coverage is (Staff.get_territory_strength) when more than one territory is covered.
static func _pick_territory_bias() -> String:
	var covered: Array[String] = Staff.get_covered_territories()
	if covered.is_empty() or randf() >= TERRITORY_BIAS_CHANCE:
		return ""
	var weights: Array[float] = []
	var total: float = 0.0
	for region in covered:
		var strength: float = maxf(Staff.get_territory_strength(region), 0.05)
		weights.append(strength)
		total += strength
	var roll: float = randf() * total
	for i in range(covered.size()):
		roll -= weights[i]
		if roll <= 0.0:
			return covered[i]
	return covered[-1]


static func _make_name_unique(w: Wrestler, pool: Array[Wrestler]) -> void:
	var attempts: int = 0
	while _name_taken(w.wrestler_name, w, pool) and attempts < 50:
		w.wrestler_name = NamePool.get_random_full_name(w.gender)
		attempts += 1


static func _name_taken(name_text: String, self_wrestler: Wrestler, pool: Array[Wrestler]) -> bool:
	for other in pool:
		if other != self_wrestler and other.wrestler_name == name_text:
			return true
	return GameState.find_wrestler_anywhere(name_text) != null


# --- What the scouts say --------------------------------------------------------------

## How far off a scout's report can be right now: 15 with no scout, about 2
## with the best one.
static func get_report_margin() -> int:
	return int(round(MAX_SCOUTING_ERROR * (1.0 - 0.85 * Staff.get_judging("judging_potential"))))


## The same for reports on CURRENT ability: 8 with no scout, about 1 with the best.
static func get_ability_margin() -> int:
	return int(round(MAX_ABILITY_ERROR * (1.0 - 0.85 * Staff.get_judging("judging_ability"))))


## The scouts' guess at a wrestler's current overall rating (0-100): their true rating
## plus a fixed piece of noise that a good judge of ability shrinks.
static func estimate_ability(w: Wrestler) -> int:
	var shrink: float = 1.0 - 0.85 * Staff.get_judging("judging_ability")
	return clampi(int(round(w.get_overall_rating() + w.ability_error * shrink)), 0, 100)


## The scouts' guess at a free agent's potential (0-100). Never lower than
## what the wrestler already is.
static func estimate_potential(w: Wrestler) -> int:
	var shrink: float = 1.0 - 0.85 * Staff.get_judging("judging_potential")
	var guess: int = int(round(w.potential_rating + w.scouting_error * shrink))
	return clampi(maxi(guess, estimate_ability(w)), 0, 100)


# --- Signing and releasing --------------------------------------------------------------

## The signing fee: two shows' wages at the agreed rate (`wage` -1 = their listed ask).
static func get_signing_fee(w: Wrestler, wage: int = -1) -> int:
	return (w.salary_per_show if wage < 0 else wage) * SIGNING_FEE_SHOWS


## Signs a free agent on agreed terms (`salary` a show, `years` long, and an optional
## promise - see Promises; salary -1 means their listed ask for one year). Returns "" on
## success, or the reason it failed.
static func sign(w: Wrestler, salary: int = -1, years: int = 1, promise_kind: String = "", creative_control: bool = false, contract_type: String = "Written", merch_cut: int = 0) -> String:
	if not GameState.free_agents.has(w):
		return "That wrestler is no longer available."
	if not has_free_spot():
		return "Your roster is full (%d wrestlers)." % get_roster_cap()
	var wage: int = w.salary_per_show if salary < 0 else salary
	var fee: int = get_signing_fee(w, wage)
	# (Phase 99) A foreign signing's work visa is paid up front (TalentMarket.start_visa).
	var visa: int = TalentMarket.get_visa_fee() if TalentMarket.needs_visa(w.nationality) else 0
	if GameState.finances.balance < fee + visa:
		return "You can't afford the signing fee%s." % (" and the work visa (%s)" % UITheme.money(visa) if visa > 0 else "")

	GameState.free_agents.erase(w)
	Bidding.clear(w)
	w.scouting_error = 0
	w.ability_error = 0
	w.salary_per_show = wage
	w.contract_weeks_remaining = years * Contracts.WEEKS_PER_YEAR
	w.creative_control = creative_control
	w.contract_type = contract_type
	w.merch_cut = clampi(merch_cut, 0, Contracts.MERCH_CUT_MAX)
	w.morale = 70 + int(w.merch_cut / 3.0)              # thrilled to have a job (and a share of the merch)
	w.last_match_day = GameState.get_total_days_elapsed()   # not "buried" from day one
	w.ever_yours = true
	w.employer = ""
	Contracts.change_opinion(w, 3)
	GameState.roster.append(w)
	Contracts.on_joined(w)
	Brands.assign_new(w)
	Finances.record_expense("Wages", fee, "Signing fee - %s" % w.wrestler_name)
	if promise_kind != "":
		Promises.make(w, promise_kind)
	Families.on_relative_signed(w)
	Relationships.on_signed(w)
	Career.on_signed(w)
	TalentMarket.start_visa(w)
	TalentMarket.remove_from_shortlist("w:%s" % w.wrestler_name)
	return ""


## What releasing this wrestler would cost in severance (see Contracts.get_severance).
static func get_severance(w: Wrestler) -> int:
	return Contracts.get_severance(w)


## Lets a wrestler go, paying severance. They join the free-agent pool - and the locker
## room, the talent market, the fans and their family react in proportion to how
## influential they were (see Contracts.get_release_impact).
static func release(w: Wrestler) -> void:
	if not GameState.roster.has(w):
		return
	var impact: Dictionary = Contracts.get_release_impact(w)
	Finances.record_expense("Wages", int(impact["severance"]), "Severance - %s" % w.wrestler_name)
	remove_from_roster(w, "left the promotion")
	Contracts.apply_release_impact(w, impact)
	add_to_pool(w)
	Career.on_released(w)


## Takes someone off the roster and tidies up after them: titles they held are vacated
## (a natural circumstance, not a booking failure), storylines and groups lose them, and
## their upcoming matches and segments are cancelled. `reason` finishes the sentence
## "... - Name <reason>." in those cancellations.
static func remove_from_roster(w: Wrestler, reason: String) -> void:
	# Done while they are still on the roster so a reign is filed in their history.
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and title.holder_names.has(w.wrestler_name):
			title.vacate("unavailable")

	Storylines.on_wrestler_left(w.wrestler_name)
	Factions.on_wrestler_left(w.wrestler_name)
	Contracts.bank_tenure(w)
	Mentorship.on_left(w)
	LockerRoom.on_wrestler_left(w)
	GameState.roster.erase(w)
	if GameState.selected_wrestler == w:
		GameState.selected_wrestler = null

	# Their upcoming matches can''t go ahead.
	for show in GameState.events:
		if show.is_completed or show.is_cancelled:
			continue
		for match_data in show.matches:
			if match_data["result"] == "":
				if MatchTypes.get_participants(match_data).has(w.wrestler_name):
					match_data["result"] = "Match cancelled - %s %s." % [w.wrestler_name, reason]
		for segment in show.segments:
			if segment["result"] == "" and segment["wrestlers"].has(w.wrestler_name):
				segment["result"] = "Segment cancelled - %s %s." % [w.wrestler_name, reason]

	# Their promises to nobody, and any request they had open, die with the job.
	w.promises = []
	w.creative_control = false
	w.contract_type = "Written"
	w.merch_cut = 0
	# The wage floor, win bonus and injury cover were for this deal: what they owe up to today is paid, then they go.
	Contracts.settle_clauses_for(w)
	Contracts.clear_clauses(w)
	w.walkout_from_day = -1
	w.walkout_until_day = -1
	Requests.close_for(w.wrestler_name)
	w.manager_name = ""
	w.tag_team_name = ""      # (Factions.on_wrestler_left has already taken them out of their groups)
	w.stable_name = ""


## Puts a wrestler who is no longer working for you on the market, asking their worth.
static func add_to_pool(w: Wrestler) -> void:
	w.scouting_error = randi_range(-MAX_SCOUTING_ERROR, MAX_SCOUTING_ERROR)
	w.ability_error = randi_range(-MAX_ABILITY_ERROR, MAX_ABILITY_ERROR)
	w.contract_weeks_remaining = 0
	w.employer = ""
	w.rival_offers = []
	w.salary_per_show = Contracts.get_market_wage(w)
	GameState.free_agents.append(w)