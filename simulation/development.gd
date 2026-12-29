extends RefCounted
class_name Development

## The rules for the developmental academy - pure logic, no UI. Prospects (young,
## raw talents) are signed into the academy, where your coaches develop them
## quickly, and are promoted to the main roster when they are ready. The Development
## screen displays it.
##
## - PROSPECTS (GameState.prospects) are a pool like the free agents: about half
##   the size, refreshed monthly. Scouts make it bigger and better and make the
##   reports on their potential clearer (same rules as FreeAgency).
## - TRAINEES (GameState.trainees) are the wrestlers you have signed. They don't
##   appear on the roster or on shows, and aren't on the payroll - they get a small
##   monthly STIPEND instead. The academy has limited places (by tier).
## - Every week each trainee develops FAST - far faster than anyone on the roster -
##   depending on your coaches: the Head Trainer drives in-ring skill and psychology,
##   the Strength Coach physical attributes, the Promo Coach character, and a
##   Development Coach speeds all of it up (up to +60%). With no coaches they still
##   improve, slowly. Style skills stop at their potential.
## - PROMOTING a trainee moves them to the roster (needs a free roster spot) on a
##   normal 52-week contract. They are READY when their overall rating is close to
##   what the roster's wrestlers are worth.
## - (Phase 58) ACADEMY DEALS AND LOYALTY: a trainee signs an academy deal of ACADEMY_DEAL_WEEKS (Wrestler.academy_deal_weeks, counted
##   down every Monday) and has a LOYALTY to the academy (Wrestler.academy_loyalty, 0-100): it grows while they develop and with every
##   showcase, and drains once they are Ready and still waiting for their chance. When the deal runs out a loyal trainee (RESIGN_LOYALTY+)
##   re-signs; anyone else leaves - to a rival if they are ready, otherwise into the free-agent pool.
## - (Phase 58) POACHING: each month a READY trainee may catch a rival's eye (Wrestler.academy_interest - an Inbox warning); the next
##   months that rival may sign them away (likelier if their loyalty is low or their deal is nearly up). Promote them and it's over.
## - (Phase 58) THE ACADEMY SHOWCASE: once a calendar month, a card of trainee-vs-trainee matches (run_showcase) - off TV and off the
##   books except a small production cost. It gives them match experience (a chance of ring-psychology gains per match), a little loyalty,
##   and a winner's lift in morale; nobody gets hurt and it doesn't touch the main roster.

## - (Phase 76) ACADEMY TV: a Regional (or bigger) promotion can launch a weekly developmental show on a night of its choosing
##   (launch_academy_show; the state is Promotion.academy_show). It runs itself on that night (daily_update -> run_academy_show): fit
##   trainees, plus up to ACADEMY_MAX_GUESTS main-roster veterans assigned as guests, work a card of up to ACADEMY_SHOW_MAX_MATCHES matches.
##   It is booked by the coaches to a plan, not rolled: a trainee always goes over a guest veteran (that's what the guests are there for),
##   and between two trainees the one with the higher potential wins (the coaches build their best prospect). Matches are rated on a
##   developmental scale (ACADEMY_STARS_MIN-ACADEMY_STARS_MAX). Trainees get real match experience: an extra ACADEMY_GROWTH x a week's
##   development, ring-psychology rolls, condition wear and a win/loss record (the standings). A little streaming and ticket money comes in,
##   against a small production cost; there is no network, so no TV fee, rating, dock or delivery check - and it never touches the main
##   roster's shows, ratings or card checks (it is not a Show in GameState.events).
## places (no longer used since phase 75 - see PLACES_BY_LEVEL): how many trainees at once.  stipend: monthly pay per trainee (a base;
## more able trainees are paid a bit more).  pool: prospects on offer with no scouts.
const TIERS: Dictionary = {
	"Global": {"places": 12, "stipend": 2500, "pool": 10},
	"National": {"places": 8, "stipend": 900, "pool": 8},
	"Regional": {"places": 5, "stipend": 350, "pool": 6},
	"Independent": {"places": 3, "stipend": 120, "pool": 5},
}
const POOL_SCOUT_BONUS: int = 6
const POOL_TURNOVER: float = 0.4
## Academy deals, loyalty and poaching (phase 58).
const ACADEMY_DEAL_WEEKS: int = 104
const START_LOYALTY: int = 60
const LOYALTY_DEVELOPING: int = 2       # a month in the academy, still developing
const LOYALTY_WAITING: int = -4         # a month Ready and not promoted
const LOYALTY_SHOWCASE: int = 3
const RESIGN_LOYALTY: int = 50
const INTEREST_CHANCE: float = 0.25     # a Ready trainee catching a rival's eye, per month
const POACH_BASE: float = 0.08          # a rival with its eye on them signing them away, per month...
const POACH_DISLOYAL: float = 0.15      # ...more if their loyalty is under RESIGN_LOYALTY...
const POACH_EXPIRING: float = 0.12      # ...and more with DEAL_WARNING_WEEKS or less on their deal
const DEAL_WARNING_WEEKS: int = 12
## The academy showcase (phase 58).
const SHOWCASE_MIN_TRAINEES: int = 2
const SHOWCASE_MAX_MATCHES: int = 4
const SHOWCASE_MIN_CONDITION: int = 50
## Its cost, in months of the tier's base stipend.
const SHOWCASE_COST_STIPENDS: float = 1.5

## Academy TV (phase 76 - see the notes at the top).
const ACADEMY_SHOW_TIERS: Array[String] = ["Regional", "National", "Global"]
const ACADEMY_SHOW_MIN_TRAINEES: int = 2
const ACADEMY_SHOW_MAX_MATCHES: int = 5
const ACADEMY_MAX_GUESTS: int = 2
const ACADEMY_STARS_MIN: float = 1.5
const ACADEMY_STARS_MAX: float = 3.5
## A week of Academy TV is worth this much of a normal week's development on top of it (+150% of the standard rate).
const ACADEMY_GROWTH: float = 1.5
const ACADEMY_WEAR_MIN: int = 5
const ACADEMY_WEAR_MAX: int = 10
const ACADEMY_SHOW_HISTORY_KEPT: int = 8
## Money: streaming and tickets, as multiples of the tier's base stipend at a 2.5-star show, against ACADEMY_COST_STIPENDS of production.
const ACADEMY_STREAMING_STIPENDS: float = 1.2
const ACADEMY_TICKETS_STIPENDS: float = 0.8
const ACADEMY_COST_STIPENDS: float = 1.0

## Everything a wrestler is rated on (used to make a prospect raw).
const STYLE_STATS: Array[String] = ["brawling", "technical", "submission", "high_flying", "hardcore", "powerhouse"]
const MENTAL_STATS: Array[String] = [
	"teamwork", "work_rate", "vision", "selling", "flair", "leadership", "determination", "decisions",
	"concentration", "composure", "bravery", "anticipation", "aggression",
]
const RAW_STATS: Array[String] = [
	"brawling", "technical", "submission", "high_flying", "hardcore", "powerhouse",
	"strength", "stamina", "fitness", "balance", "aerial_ability", "speed", "agility", "resilience",
	"teamwork", "work_rate", "vision", "selling", "flair", "leadership", "determination", "decisions",
	"concentration", "composure", "bravery", "anticipation", "aggression",
	"charisma", "mic_skills", "star_power",
]


static func get_tier(tier_name: String) -> Dictionary:
	return TIERS.get(tier_name, TIERS["Independent"])


## (Phase 75) The academy's places, and the lowest potential a new prospect can have, by the academy facility's level (Boardroom.
## get_academy_facility_level - a tier starts on the level that matches its old fixed places: Independent 0, Regional 1, National 2, Global 3).
const PLACES_BY_LEVEL: Array[int] = [2, 5, 8, 12]
const MIN_POTENTIAL_BY_LEVEL: Array[int] = [40, 45, 55, 65]


static func get_places() -> int:
	return PLACES_BY_LEVEL[Boardroom.get_academy_facility_level()]


static func has_free_place() -> bool:
	return GameState.trainees.size() < get_places()


## A trainee's monthly stipend: the tier's base, from 70% (a rough one) to 130%.
static func get_stipend(w: Wrestler) -> int:
	var base: float = float(get_tier(GameState.promotion.tier)["stipend"])
	return int(round(base * (0.7 + 0.6 * w.get_overall_rating() / 100.0) / 10.0) * 10.0)


static func get_monthly_stipends() -> int:
	var total: int = 0
	for w in GameState.trainees:
		total += get_stipend(w)
	return total


static func get_signing_fee(w: Wrestler) -> int:
	return get_stipend(w)


static func get_pool_size() -> int:
	return int(get_tier(GameState.promotion.tier)["pool"]) + int(round(POOL_SCOUT_BONUS * Staff.get_scouting_strength()))


# --- The prospect pool ---------------------------------------------------------------------

## A raw young talent: 18-23, most attributes around half of a wrestler's, but with
## a lot of room to grow (potential 20 to 50 above where they start).
static func make_prospect() -> Wrestler:
	var w: Wrestler = WrestlerGenerator.generate_wrestler(GameState.promotion.favoured_archetypes)
	w.age = randi_range(18, 23)
	for stat in RAW_STATS:
		w.set(stat, clampi(int(round(int(w.get(stat)) * randf_range(0.5, 0.72))), 5, 100))
	w.popularity = randi_range(2, 14)
	w.morale = 70
	w.condition = 100
	w.injury_proneness = randi_range(20, 70)
	w.potential_rating = clampf(w.get_overall_rating() + randi_range(20, 50), 40.0, 98.0)
	# (Phase 75) A better academy attracts better prospects: no one below its level's floor (a little spread above it).
	var floor_potential: float = float(MIN_POTENTIAL_BY_LEVEL[Boardroom.get_academy_facility_level()])
	if w.potential_rating < floor_potential:
		w.potential_rating = minf(floor_potential + randi_range(0, 8), 98.0)
	w.scouting_error = randi_range(-FreeAgency.MAX_SCOUTING_ERROR, FreeAgency.MAX_SCOUTING_ERROR)
	w.ability_error = randi_range(-FreeAgency.MAX_ABILITY_ERROR, FreeAgency.MAX_ABILITY_ERROR)
	w.salary_per_show = 0
	w.contract_weeks_remaining = 0
	w.gimmick = "None"
	w.disposition = ["Face", "Heel", "Tweener"][randi() % 3]
	return w


static func create_pool() -> Array[Wrestler]:
	var pool: Array[Wrestler] = []
	_refill(pool)
	return pool


## Every 1st of the month: about 40% of the prospects move on and new ones appear.
static func _refill(pool: Array[Wrestler]) -> void:
	var target: int = get_pool_size()
	# Better scouting = more tries at each arrival, keeping the most promising.
	var tries: int = 1 + int(round(2.0 * Staff.get_scouting_strength()))
	while pool.size() < target:
		var best: Wrestler = null
		for i in range(tries):
			var candidate: Wrestler = make_prospect()
			if best == null or candidate.potential_rating > best.potential_rating:
				best = candidate
		_make_name_unique(best, pool)
		pool.append(best)


static func _make_name_unique(w: Wrestler, pool: Array[Wrestler]) -> void:
	var attempts: int = 0
	while _name_taken(w.wrestler_name, w, pool) and attempts < 50:
		w.wrestler_name = NamePool.get_random_full_name(w.gender)
		attempts += 1


static func _name_taken(name_text: String, self_wrestler: Wrestler, pool: Array[Wrestler]) -> bool:
	for group in [pool, GameState.trainees, GameState.roster, GameState.free_agents, GameState.other_wrestlers, GameState.alumni]:
		for other in group:
			if other != self_wrestler and other.wrestler_name == name_text:
				return true
	return false


# --- What the scouts say --------------------------------------------------------------------

## The scouts' guess at a prospect's potential and current ability (same clarity rules
## as free agents - see FreeAgency).
static func estimate_potential(w: Wrestler) -> int:
	return FreeAgency.estimate_potential(w)


static func estimate_ability(w: Wrestler) -> int:
	return FreeAgency.estimate_ability(w)


## A word for how close a trainee is to being ready for the main roster.
static func get_readiness(w: Wrestler) -> String:
	if is_ready(w):
		return "Ready"
	var target: float = get_ready_level()
	var ratio: float = w.get_overall_rating() / maxf(target, 1.0)
	if ratio >= 0.8:
		return "Nearly ready"
	if ratio >= 0.55:
		return "Developing"
	return "Raw"


## The overall rating at which a trainee counts as ready: 85% of what the roster
## averages (at least 35).
static func get_ready_level() -> float:
	if GameState.roster.is_empty():
		return 35.0
	var total: float = 0.0
	for w in GameState.roster:
		total += w.get_overall_rating()
	return maxf(total / GameState.roster.size() * 0.85, 35.0)


static func is_ready(w: Wrestler) -> bool:
	return w.get_overall_rating() >= get_ready_level()


# --- Signing, promoting, releasing ------------------------------------------------------------

## Signs a prospect into the academy. Returns "" on success or the reason it failed.
static func sign(w: Wrestler) -> String:
	if not GameState.prospects.has(w):
		return "That prospect is no longer available."
	if not has_free_place():
		return "The academy is full (%d places)." % get_places()
	var fee: int = get_signing_fee(w)
	if GameState.finances.balance < fee:
		return "You can't afford the signing fee."
	GameState.prospects.erase(w)
	w.scouting_error = 0
	w.ability_error = 0
	w.academy_months = 0
	w.training_focus = "Balanced"
	w.training_drill = "None"
	w.training_intensity = "Normal"
	w.academy_deal_weeks = ACADEMY_DEAL_WEEKS
	w.academy_loyalty = START_LOYALTY
	w.academy_interest = ""
	w.showcase_matches = 0
	GameState.trainees.append(w)
	Finances.record_expense("Wages", fee, "Academy signing - %s" % w.wrestler_name)
	return ""


## Moves a trainee onto the main roster. Returns "" on success or the reason it failed.
static func promote(w: Wrestler) -> String:
	if not GameState.trainees.has(w):
		return "%s isn't in the academy." % w.wrestler_name
	if not FreeAgency.has_free_spot():
		return "Your roster is full (%d wrestlers)." % FreeAgency.get_roster_cap()
	GameState.trainees.erase(w)
	# A normal wage for their level, on a full-year contract.
	var promotion: Promotion = GameState.promotion
	w.salary_per_show = maxi(int(round((200.0 + w.get_overall_rating() * 12.0) * promotion.salary_multiplier)), 50)
	w.contract_weeks_remaining = FreeAgency.CONTRACT_WEEKS
	w.morale = 75
	w.ever_yours = true
	w.opinion_of_you = maxi(w.opinion_of_you, 60)
	# Graduates get a character that suits them (the fans start fairly cold on it).
	Gimmicks.initialize(w)
	w.gimmick_over = mini(w.gimmick_over, 40)
	w.gimmick_since_day = GameState.get_total_days_elapsed()
	w.popularity = clampi(w.popularity + 5, 0, 100)
	w.last_match_day = GameState.get_total_days_elapsed()
	GameState.roster.append(w)
	Contracts.on_joined(w)
	w.company_opinion = maxi(w.company_opinion, 60)      # the academy made them
	w.contract_type = "Written"
	w.merch_cut = 0
	w.academy_interest = ""      # (whoever was circling has missed out)
	Brands.assign_new(w)
	return ""


## Lets a trainee go (no severance - the stipend simply stops).
static func release(w: Wrestler) -> void:
	GameState.trainees.erase(w)


# --- Time passing ----------------------------------------------------------------------------------

## Every Monday: each trainee's development. Two rolls for in-ring style, one each
## for psychology, physical and character, each helped by the relevant coach.
static func weekly_update() -> void:
	# (Phase 58) Academy deals run down a week; one that runs out is settled after the loop (it may take the trainee out of the list).
	var expired: Array[Wrestler] = []
	for w in GameState.trainees:
		_ensure_academy_fields(w)
		w.academy_deal_weeks = maxi(w.academy_deal_weeks - 1, 0)
		if w.academy_deal_weeks == 0:
			expired.append(w)
	for w in expired:
		_deal_ends(w)

	for w in GameState.trainees:
		if w.is_injured or w.is_resting:
			continue
		_develop(w, 1.0)


## One week's development for a trainee at `rate` (1.0 = the normal weekly rolls; phase 76's Academy TV adds ACADEMY_GROWTH more): two rolls
## for in-ring style, one each for psychology, physical and character, each helped by the relevant coach.
static func _develop(w: Wrestler, rate: float) -> void:
	var head: float = minf(Staff.get_strength("Head Trainer"), 1.0)
	var strength: float = minf(Staff.get_strength("Strength Coach"), 1.0)
	var promo: float = minf(Staff.get_strength("Promo Coach"), 1.0)
	# Development Coaches speed everything up; motivating coaches drive them harder.
	var development: float = Staff.get_development_multiplier()
	var motivation: float = Staff.get_motivation_factor()
	# Hungry, disciplined trainees learn faster; the very young a bit more so; and a
	# Development Coach who is good with youngsters gets more out of them.
	var drive: float = 0.7 + w.determination / 100.0 * 0.6
	var youth: float = 1.2 if w.age < 21 else 1.0
	var effort: float = drive * youth * Training.get_chance_multiplier(w) * development * motivation * Staff.get_age_fit("Development Coach", w) * rate

	# (Phase 58) A drill points most of each track's rolls at its own attributes (Training.pick_drill_stat).
	for i in range(2):
		if randf() < (0.35 + 0.5 * head) * effort * _track(w, "head", "skill"):
			if w.get_overall_rating() < w.potential_rating:
				# The styles the trainers know best are the likeliest to be worked on.
				_gain(w, Training.pick_drill_stat(w, "head", Staff.pick_style(["Head Trainer", "Development Coach"])))
	if randf() < (0.20 + 0.40 * head) * effort * _track(w, "head", "psychology"):
		_gain(w, Training.pick_drill_stat(w, "head", Staff.RING_PSYCHOLOGY[randi() % Staff.RING_PSYCHOLOGY.size()]))
	if randf() < (0.25 + 0.40 * strength) * effort * Training.get_track_multiplier(w, "physical") * Training.get_drill_multiplier(w, "physical"):
		_gain(w, Training.pick_drill_stat(w, "physical", Staff.PHYSICAL_ATTRIBUTES[randi() % Staff.PHYSICAL_ATTRIBUTES.size()]))
	if randf() < (0.20 + 0.40 * promo) * effort * Training.get_track_multiplier(w, "character") * Training.get_drill_multiplier(w, "character"):
		_gain(w, Training.pick_drill_stat(w, "character", Staff.CHARACTER_ATTRIBUTES[randi() % Staff.CHARACTER_ATTRIBUTES.size()]))


## The focus multiplier for the Head Trainer's two sub-tracks.
static func _track(w: Wrestler, _track_name: String, sub: String) -> float:
	match w.training_focus:
		"Balanced":
			return 1.0
		"Ring Skill":
			return 2.0 if sub == "skill" else 0.5
		"Ring Psychology":
			return 2.0 if sub == "psychology" else 0.5
	return 0.5


static func _gain(w: Wrestler, stat: String) -> void:
	# (After phase 100) A build that works against the attribute makes the gain harder to land (Physique.get_gain_chance).
	var chance: float = Physique.get_gain_chance(w, stat)
	if chance < 1.0 and randf() >= chance:
		return
	if int(w.get(stat)) < 100:
		w.set(stat, int(w.get(stat)) + 1)
		w.gains_this_month += 1


## The 1st of every month: stipends are paid, trainees put in another month and the
## prospect pool turns over.
static func monthly_update() -> void:
	if not GameState.trainees.is_empty():
		Finances.record_expense("Wages", get_monthly_stipends(), "Academy stipends")
	for w in GameState.trainees:
		w.academy_months += 1
	_monthly_loyalty_and_poaching()

	var leaving: int = int(round(GameState.prospects.size() * POOL_TURNOVER))
	for i in range(leaving):
		if not GameState.prospects.is_empty():
			GameState.prospects.remove_at(randi() % GameState.prospects.size())
	_refill(GameState.prospects)


# --- Academy deals, loyalty and poaching (phase 58) -------------------------------------------------

## A trainee from before phase 58 has no deal or loyalty yet: they get a fresh deal and the starting loyalty.
static func _ensure_academy_fields(w: Wrestler) -> void:
	if w.academy_deal_weeks < 0:
		w.academy_deal_weeks = ACADEMY_DEAL_WEEKS
	if w.academy_loyalty < 0:
		w.academy_loyalty = START_LOYALTY


## For the Development screen: "18 months left", "Expiring - 8 weeks".
static func describe_deal(w: Wrestler) -> String:
	_ensure_academy_fields(w)
	if w.academy_deal_weeks <= DEAL_WARNING_WEEKS:
		return "Expiring - %s" % UITheme.plural(w.academy_deal_weeks, "week")
	return "%s left" % UITheme.plural(int(round(w.academy_deal_weeks / 4.33)), "month")


## A word for their loyalty ("Devoted", "Loyal", "Restless", "Looking around").
static func describe_loyalty(w: Wrestler) -> String:
	_ensure_academy_fields(w)
	if w.academy_loyalty >= 80:
		return "Devoted"
	if w.academy_loyalty >= RESIGN_LOYALTY:
		return "Loyal"
	if w.academy_loyalty >= 30:
		return "Restless"
	return "Looking around"


## The deal has run out: a loyal trainee re-signs; anyone else walks - to a rival if they are ready (and there is one), otherwise into the pool.
static func _deal_ends(w: Wrestler) -> void:
	if w.academy_loyalty >= RESIGN_LOYALTY:
		w.academy_deal_weeks = ACADEMY_DEAL_WEEKS
		w.academy_loyalty = clampi(w.academy_loyalty - 5, 0, 100)
		Inbox.post("Academy", "%s re-signs with the academy" % w.wrestler_name,
			"%s's academy deal ran out and they have signed a new one. They still want their shot at the main roster." % w.wrestler_name,
			"res://ui/screens/development_screen.tscn")
		return
	var rival_name: String = w.academy_interest if w.academy_interest != "" else (Rivals.pick_employer() if is_ready(w) else "")
	if rival_name != "" and Rivals.find(rival_name) != null and not Rivals.find(rival_name).folded:
		_lose_to_rival(w, rival_name, "Their academy deal ran out and they didn't want to stay.")
		return
	GameState.trainees.erase(w)
	w.academy_interest = ""
	w.salary_per_show = Contracts.get_market_wage(w)
	FreeAgency.add_to_pool(w)
	Inbox.post("Academy", "%s has left the academy" % w.wrestler_name,
		"%s's academy deal ran out and they didn't re-sign. They are in the free-agent pool now." % w.wrestler_name,
		"res://ui/screens/free_agency_screen.tscn")


## A rival signs a trainee away: they join its roster (Rivals.get_roster) on a deal of its own, and it is logged and reported.
static func _lose_to_rival(w: Wrestler, rival_name: String, why: String) -> void:
	GameState.trainees.erase(w)
	w.academy_interest = ""
	w.employer = rival_name
	w.contract_weeks_remaining = randi_range(52, 104)
	w.salary_per_show = Contracts.get_market_wage(w)
	w.opinion_of_you = mini(w.opinion_of_you, 45)
	GameState.other_wrestlers.append(w)
	var rival: Rival = Rivals.find(rival_name)
	if rival != null:
		Rivals.add_log(rival, "Signed %s out of %s's academy." % [w.wrestler_name, GameState.promotion.promotion_name])
	Inbox.post("Academy", "%s has been poached by %s" % [w.wrestler_name, rival_name],
		"%s has left the academy for %s. %s" % [w.wrestler_name, rival_name, why], "res://ui/screens/rivals_screen.tscn")


## The 1st of the month: loyalty drifts (up while developing, down while Ready and kept waiting), and Ready trainees attract - and may be
## lost to - the rivals.
static func _monthly_loyalty_and_poaching() -> void:
	var rivals_exist: bool = not Rivals.get_active().is_empty()
	for w in GameState.trainees.duplicate():
		_ensure_academy_fields(w)
		var ready: bool = is_ready(w)
		w.academy_loyalty = clampi(w.academy_loyalty + (LOYALTY_WAITING if ready else LOYALTY_DEVELOPING), 0, 100)
		if not ready or not rivals_exist:
			w.academy_interest = ""
			continue
		if w.academy_interest == "" or Rivals.find(w.academy_interest) == null or Rivals.find(w.academy_interest).folded:
			w.academy_interest = ""
			if randf() < INTEREST_CHANCE:
				w.academy_interest = Rivals.pick_employer()
				if w.academy_interest != "":
					Inbox.post("Academy", "%s has caught %s's eye" % [w.wrestler_name, w.academy_interest],
						"%s is ready for the big time, and %s knows it. Promote them to the main roster, or they may be signed away." % [w.wrestler_name, w.academy_interest],
						"res://ui/screens/development_screen.tscn")
			continue
		var chance: float = POACH_BASE
		if w.academy_loyalty < RESIGN_LOYALTY:
			chance += POACH_DISLOYAL
		if w.academy_deal_weeks <= DEAL_WARNING_WEEKS:
			chance += POACH_EXPIRING
		if randf() < chance:
			_lose_to_rival(w, w.academy_interest, "You didn't give them their chance on the main roster.")


# --- The academy showcase (phase 58) --------------------------------------------------------------------

## Trainees fit to work a showcase: not injured or resting, and in decent condition.
static func get_showcase_candidates() -> Array[Wrestler]:
	var fit: Array[Wrestler] = []
	for w in GameState.trainees:
		if not w.is_injured and not w.is_resting and w.condition >= SHOWCASE_MIN_CONDITION:
			fit.append(w)
	return fit


## Has this calendar month's showcase been run? (Kept on the trainees: the latest of their last_showcase_day.)
static func showcase_run_this_month() -> bool:
	var month_start: int = GameState.get_total_days_elapsed() - (GameState.current_day - 1)
	for w in GameState.trainees:
		if w.last_showcase_day >= month_start:
			return true
	return false


static func get_showcase_cost() -> int:
	return int(round(float(get_tier(GameState.promotion.tier)["stipend"]) * SHOWCASE_COST_STIPENDS))


## "" if a showcase can be run now, or why not.
static func check_can_run_showcase() -> String:
	if showcase_run_this_month():
		return "This month's showcase has already been run."
	if get_showcase_candidates().size() < SHOWCASE_MIN_TRAINEES:
		return "A showcase needs at least %d trainees fit to work." % SHOWCASE_MIN_TRAINEES
	if GameState.finances.balance < get_showcase_cost():
		return "You can't afford the showcase (%s)." % UITheme.money(get_showcase_cost())
	return ""


## Runs the month's showcase: fit trainees are paired at random (up to SHOWCASE_MAX_MATCHES matches; an odd one out sits it out), each
## match rated from their ability, the winner picked by it. Each trainee gets match experience (one or two chances at a ring-psychology
## gain, better in a better match), LOYALTY_SHOWCASE loyalty and the day on record; the winner +3 morale. Returns {"ok", "text",
## "matches": [{"sides": [a, b], "winner", "stars"}]}.
static func run_showcase() -> Dictionary:
	var problem: String = check_can_run_showcase()
	if problem != "":
		return {"ok": false, "text": problem, "matches": []}
	var cost: int = get_showcase_cost()
	Finances.record_expense("Production", cost, "Academy showcase")
	var pool: Array[Wrestler] = get_showcase_candidates()
	pool.shuffle()
	var today: int = GameState.get_total_days_elapsed()
	var matches: Array[Dictionary] = []
	var lines: Array[String] = []
	while pool.size() >= 2 and matches.size() < SHOWCASE_MAX_MATCHES:
		var a: Wrestler = pool.pop_back()
		var b: Wrestler = pool.pop_back()
		var ability: float = (a.get_overall_rating() + b.get_overall_rating()) / 2.0
		var stars: float = snappedf(clampf(1.0 + ability / 100.0 * 3.0 + randf_range(-0.5, 0.5), 0.5, 4.5), 0.25)
		var winner: Wrestler = a if randf() * (a.get_overall_rating() + b.get_overall_rating()) < a.get_overall_rating() else b
		for w in [a, b]:
			w.last_showcase_day = today
			w.last_match_day = today
			w.showcase_matches += 1
			w.academy_loyalty = clampi(w.academy_loyalty + LOYALTY_SHOWCASE, 0, 100)
			for i in range(2):
				if randf() < 0.3 + stars * 0.08:
					_gain(w, Staff.RING_PSYCHOLOGY[randi() % Staff.RING_PSYCHOLOGY.size()])
		winner.morale = clampi(winner.morale + 3, 0, 100)
		matches.append({"sides": [a.wrestler_name, b.wrestler_name], "winner": winner.wrestler_name, "stars": stars})
		lines.append("%s def. %s (%s)" % [winner.wrestler_name, b.wrestler_name if winner == a else a.wrestler_name, MatchEngine.format_star_rating(stars)])
	var text: String = "The academy showcase: %s." % "; ".join(PackedStringArray(lines))
	Inbox.post("Academy", "Academy showcase results", "%s The trainees got valuable match experience away from the cameras (cost %s)." % [text, UITheme.money(cost)],
		"res://ui/screens/development_screen.tscn")
	return {"ok": true, "text": text, "matches": matches}


# --- Academy TV: the weekly developmental show (phase 76) --------------------------------------------------------------

## The show's state (Promotion.academy_show), with its keys filled in.
static func get_academy_show() -> Dictionary:
	var state: Dictionary = GameState.promotion.academy_show
	for key in ["active", "name", "weekday", "started_day", "guests", "history", "standings"]:
		if not state.has(key):
			state[key] = {"active": false, "name": "", "weekday": 3, "started_day": -1, "guests": [], "history": [], "standings": {}}[key]
	return state


static func is_academy_show_running() -> bool:
	return GameState.promotion != null and bool(get_academy_show()["active"])


## "" if an Academy TV show can be launched, or why not.
static func check_can_launch_academy_show() -> String:
	if GameState.promotion == null:
		return "No game in progress."
	if not ACADEMY_SHOW_TIERS.has(GameState.promotion.tier):
		return "Only a Regional promotion or bigger can put its academy on a weekly show."
	if is_academy_show_running():
		return "%s is already running." % get_academy_show()["name"]
	return ""


## Launches the weekly show on `weekday` (an index into GameState.WEEKDAY_NAMES). Returns "" or why not.
static func launch_academy_show(weekday: int, show_name: String = "") -> String:
	var problem: String = check_can_launch_academy_show()
	if problem != "":
		return problem
	var state: Dictionary = get_academy_show()
	state["active"] = true
	state["weekday"] = clampi(weekday, 0, 6)
	state["name"] = show_name if show_name.strip_edges() != "" else "%s Academy TV" % GameState.promotion.abbreviation
	state["started_day"] = GameState.get_total_days_elapsed()
	Inbox.post("Academy", "%s launches" % state["name"], "Your academy has its own weekly show: every %s, the trainees (and any guest veterans you assign) work a card in front of a crowd and a streaming audience. Real matches make them better wrestlers faster." % GameState.WEEKDAY_NAMES[int(state["weekday"])],
		"res://ui/screens/development_screen.tscn")
	return ""


## Takes the weekly show off the schedule (its history and standings are kept).
static func end_academy_show() -> void:
	get_academy_show()["active"] = false


## Guest veterans: roster wrestlers who work the show with the trainees (at most ACADEMY_MAX_GUESTS).
static func get_academy_guests() -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for guest_name in get_academy_show()["guests"]:
		var w: Wrestler = GameState.get_wrestler_by_name(String(guest_name))
		if w != null:
			found.append(w)
	return found


## Adds or removes a guest veteran. Returns "" or why not.
static func toggle_academy_guest(w: Wrestler) -> String:
	var guests: Array = get_academy_show()["guests"]
	if guests.has(w.wrestler_name):
		guests.erase(w.wrestler_name)
		return ""
	if guests.size() >= ACADEMY_MAX_GUESTS:
		return "At most %d guest veterans." % ACADEMY_MAX_GUESTS
	guests.append(w.wrestler_name)
	return ""


## The next night the show is on (today if it is on today), or -1 when it isn't running.
static func get_next_academy_show_day() -> int:
	if not is_academy_show_running():
		return -1
	return GameState.get_next_weekday_total_days(int(get_academy_show()["weekday"]))


## Every day (from GameState.advance_day): the show runs on its night.
static func daily_update() -> void:
	if not is_academy_show_running():
		return
	var today: int = GameState.get_total_days_elapsed()
	if posmod(today, 7) != int(get_academy_show()["weekday"]):
		return
	run_academy_show()


## Runs one episode. Fit trainees (get_showcase_candidates) are paired - each guest veteran with a trainee first, then trainee against
## trainee - for up to ACADEMY_SHOW_MAX_MATCHES matches. The coaches' plan decides each winner (see the notes at the top); the rating is on
## the developmental scale. Trainees: ACADEMY_GROWTH x a week's development, ring-psychology rolls from the match, wear, a record in the
## standings and the loyalty of a showcase; guests: wear, and a little morale for passing it on. Returns the episode's record ({} if it
## couldn't run - fewer than ACADEMY_SHOW_MIN_TRAINEES fit trainees).
static func run_academy_show() -> Dictionary:
	var state: Dictionary = get_academy_show()
	var trainees: Array[Wrestler] = get_showcase_candidates()
	if trainees.size() < ACADEMY_SHOW_MIN_TRAINEES:
		Inbox.post("Academy", "%s: no show this week" % state["name"], "Fewer than %d trainees were fit to work, so this week's episode was called off." % ACADEMY_SHOW_MIN_TRAINEES,
			"res://ui/screens/development_screen.tscn", "academy_off:%d" % GameState.get_total_days_elapsed())
		return {}
	trainees.shuffle()
	var guests: Array[Wrestler] = []
	for w in get_academy_guests():
		if MatchTypes.get_ringside_problem(w) == "" and w.condition >= SHOWCASE_MIN_CONDITION:
			guests.append(w)
	var today: int = GameState.get_total_days_elapsed()
	var pairs: Array = []
	for guest in guests:
		if trainees.is_empty() or pairs.size() >= ACADEMY_SHOW_MAX_MATCHES:
			break
		pairs.append([trainees.pop_back(), guest])
	while trainees.size() >= 2 and pairs.size() < ACADEMY_SHOW_MAX_MATCHES:
		pairs.append([trainees.pop_back(), trainees.pop_back()])
	var matches: Array[Dictionary] = []
	var lines: Array[String] = []
	var total: float = 0.0
	var standings: Dictionary = state["standings"]
	for pair in pairs:
		var a: Wrestler = pair[0]
		var b: Wrestler = pair[1]
		var guest_match: bool = guests.has(b)
		var stars: float = get_academy_stars(a, b)
		# The coaches' plan: the trainee goes over a guest; between trainees, the better prospect.
		var winner: Wrestler = a if guest_match or a.potential_rating >= b.potential_rating else b
		var loser: Wrestler = b if winner == a else a
		for w in [a, b]:
			w.last_match_day = today
			w.change_condition(-randi_range(ACADEMY_WEAR_MIN, ACADEMY_WEAR_MAX))
			if GameState.trainees.has(w):
				w.academy_tv_matches += 1
				w.academy_loyalty = clampi(w.academy_loyalty + 1, 0, 100)
				_develop(w, ACADEMY_GROWTH)
				for i in range(2):
					if randf() < 0.3 + stars * 0.08:
						_gain(w, Staff.RING_PSYCHOLOGY[randi() % Staff.RING_PSYCHOLOGY.size()])
				var record: Dictionary = standings.get(w.wrestler_name, {"w": 0, "l": 0})
				record["w" if w == winner else "l"] = int(record["w" if w == winner else "l"]) + 1
				standings[w.wrestler_name] = record
			else:
				w.morale = clampi(w.morale + 1, 0, 100)
		winner.morale = clampi(winner.morale + 2, 0, 100)
		total += stars
		matches.append({"sides": [a.wrestler_name, b.wrestler_name], "winner": winner.wrestler_name, "stars": stars, "guest": b.wrestler_name if guest_match else ""})
		lines.append("%s def. %s%s (%s)" % [winner.wrestler_name, loser.wrestler_name, " (guest)" if guest_match else "", MatchEngine.format_star_rating(stars)])
	var average: float = snappedf(total / pairs.size(), 0.01) if not pairs.is_empty() else ACADEMY_STARS_MIN
	# Money: a little streaming and a small crowd, against a small production cost - no network, no fee, no docks.
	var stipend: float = float(get_tier(GameState.promotion.tier)["stipend"])
	var draw: float = average / 2.5
	var streaming: int = int(round(stipend * ACADEMY_STREAMING_STIPENDS * draw))
	var tickets: int = int(round(stipend * ACADEMY_TICKETS_STIPENDS * draw))
	var cost: int = int(round(stipend * ACADEMY_COST_STIPENDS))
	Finances.record_income("Streaming", streaming, "%s - streaming" % state["name"])
	Finances.record_income("Tickets", tickets, "%s - tickets" % state["name"])
	Finances.record_expense("Production", cost, "%s - production" % state["name"])
	var episode: Dictionary = {"day": today, "date": GameState.get_date_from_total_days(today), "stars": average, "revenue": streaming + tickets - cost, "matches": matches}
	var history: Array = state["history"]
	history.append(episode)
	while history.size() > ACADEMY_SHOW_HISTORY_KEPT:
		history.pop_front()
	Inbox.post("Academy", "%s: results" % state["name"], "%s. Averaged %s on the developmental scale; it made %s after costs." % [
		"; ".join(PackedStringArray(lines)), MatchEngine.format_star_rating(average), UITheme.money(streaming + tickets - cost)],
		"res://ui/screens/development_screen.tscn", "academy_tv:%d" % today, "Head Trainer")
	return episode


## A match rating on the developmental scale (ACADEMY_STARS_MIN-ACADEMY_STARS_MAX): the pair's ability, a guest veteran carrying it a little,
## and a good or bad night.
static func get_academy_stars(a: Wrestler, b: Wrestler) -> float:
	var ability: float = (a.get_overall_rating() + b.get_overall_rating()) / 2.0
	var raw: float = clampf((ability - 25.0) / 55.0, 0.0, 1.0) + randf_range(-0.15, 0.15)
	return snappedf(clampf(ACADEMY_STARS_MIN + raw * (ACADEMY_STARS_MAX - ACADEMY_STARS_MIN), ACADEMY_STARS_MIN, ACADEMY_STARS_MAX), 0.25)


## The trainees' standings on the show, best record first: [{"name", "w", "l"}] (only those still in the academy).
static func get_academy_standings() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var standings: Dictionary = get_academy_show()["standings"]
	for w in GameState.trainees:
		var record: Dictionary = standings.get(w.wrestler_name, {"w": 0, "l": 0})
		rows.append({"name": w.wrestler_name, "w": int(record["w"]), "l": int(record["l"])})
	rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["w"]) - int(x["l"]) > int(y["w"]) - int(y["l"]))
	return rows
