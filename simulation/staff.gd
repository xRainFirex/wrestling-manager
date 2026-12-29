extends RefCounted
class_name Staff

## The rules for the promotion's backstage staff - pure logic, no UI. The
## people live in GameState.staff_state (a StaffState).
##
## Eighteen roles in five groups (ROLE_GROUPS), each doing one concrete job in a system
## that already exists:
##
## In the Ring
## - Road Agent          better match quality                          (MatchEngine)
## - Referee             more consistent matches, slightly fewer injuries (MatchEngine)
## - Announcer           hotter crowds                                 (MatchEngine)
## Creative
## - Head Booker         softer resistance to unbuilt upsets, an extra weekly pitch
##                       (get_upset_penalty_multiplier, get_extra_weekly_pitches - for Resistance / Storylines); and (phase 69)
##                       ADVICE - title contenders, the match being built, the card (see "The Head Booker's eye")
## - Writer             wins/losses make stars faster; better segments, more storylines,
##                       slower heat decay, storyline pitches (MatchEngine, Boardroom, Storylines)
## - Interviewer         promos and interviews land better         (Storylines)
## - Production Manager  TV, venues and sponsors rate your shows higher (Boardroom)
## - Manager             boosts ONE wrestler's draw (assigned on the wrestler's profile)
## Talent Development
## - Head Trainer        in-ring styles and ring psychology develop    (weekly_update)
## - Strength Coach      physical attributes develop; faster condition recovery (weekly_update, GameState)
## - Promo Coach         charisma, mic skills, star power develop      (weekly_update)
## - Development Coach   academy trainees and young wrestlers with room to grow develop faster (Development, weekly_update)
##   (Any coach can also take up to two wrestlers one-on-one - StaffMember.assigned_wrestlers -
##   whose rolls in that coach's area count 1.5x, see _train_roster.)
## Support
## - Physio              fewer injuries, faster recovery, cheaper bills (MatchEngine, GameState, Finances)
## - Talent Relations    happier locker room                           (GameState)
## - Scout               a bigger, better free-agent pool, clearer reports (FreeAgency)
## - Translator          (phase 64) bridges workers who share no language: no language-barrier penalty (Languages)
## Business
## - Marketing Manager   more merchandise, better sponsor offers       (Finances)
## - Accountant          lower overheads and production costs          (Finances)
##
## Everyone also has a PROFILE of attributes (StaffProfile): a person's ability is what
## their role cares about, but the rest of the profile matters too - which wrestling
## styles a trainer knows best, whether they are better with youngsters or veterans,
## how motivating they are, how quickly a new hire settles in, how well a scout judges
## ability and potential, and a personality that changes how they behave.
#### A department's STRENGTH (0-1.3) comes from its members' effective ability
## (ability after morale): the best counts fully, the second 40%, the third
## 20%. Every effect function below returns a neutral value when there's
## no game or no staff, so callers never need to check.

const ROLE_NAMES: Array[String] = [
	"Road Agent", "Referee", "Announcer",
	"Head Booker", "Writer", "Interviewer", "Production Manager", "Manager",
	"Head Trainer", "Strength Coach", "Promo Coach", "Development Coach",
	"Physio", "Talent Relations", "Scout", "Translator",
	"Marketing Manager", "Accountant",
]

## The roles by group, in the order they are shown.
const ROLE_GROUPS: Dictionary = {
	"In the Ring": ["Road Agent", "Referee", "Announcer"],
	"Creative": ["Head Booker", "Writer", "Interviewer", "Production Manager", "Manager"],
	"Talent Development": ["Head Trainer", "Strength Coach", "Promo Coach", "Development Coach"],
	"Support": ["Physio", "Talent Relations", "Scout", "Translator"],
	"Business": ["Marketing Manager", "Accountant"],
}
## salary: how expensive the role is relative to the tier's base pay.
## blurb: what they do. (The attributes each role is judged on are StaffProfile.ROLE_KEYS.)
const ROLE_INFO: Dictionary = {
	"Road Agent": {"salary": 1.0, "blurb": "Guides wrestlers backstage so their matches come together better."},
	"Referee": {"salary": 0.6, "blurb": "Officiates the matches: bouts are more consistent and slightly safer."},
	"Announcer": {"salary": 0.8, "blurb": "Calls the action and hypes the crowd, making them hotter."},
	"Head Booker": {"salary": 1.1, "blurb": "Runs the creative team: softens the locker room's resistance to upsets you haven't built up with a storyline (by up to 30%) and brings one extra creative pitch a week."},
	"Writer": {"salary": 0.9, "blurb": "Writes the storylines: pitches ideas, allows more at once, sharpens segments and slows heat decay. Wins and losses make stars faster."},
	"Interviewer": {"salary": 0.7, "blurb": "Runs backstage interviews and promo segments, making them land better."},
	"Production Manager": {"salary": 0.9, "blurb": "Runs the presentation: TV, venues and sponsors rate your shows higher."},
	"Manager": {"salary": 0.8, "blurb": "An on-screen manager who speaks for one wrestler and boosts their draw."},
	"Head Trainer": {"salary": 1.0, "blurb": "Coaches ring skill and ring psychology. Veterans decline more slowly."},
	"Strength Coach": {"salary": 0.85, "blurb": "Builds athletes: physical attributes improve and wrestlers recover condition faster."},
	"Promo Coach": {"salary": 0.9, "blurb": "Works on charisma, mic skills and star power."},
	"Development Coach": {"salary": 0.9, "blurb": "Specialises in raw talent: academy trainees and young wrestlers with room to grow develop faster."},
	"Physio": {"salary": 0.9, "blurb": "Keeps wrestlers healthy: fewer injuries, faster recoveries, smaller medical bills."},
	"Talent Relations": {"salary": 0.8, "blurb": "Keeps the locker room happy: morale recovers faster and being left off shows stings less."},
	"Scout": {"salary": 0.7, "blurb": "Finds talent: a bigger, better free-agent pool, with clearer reports on potential. Assign one to a territory (their profile) to bias who turns up and get a report every other month on the best of them."},
	"Translator": {"salary": 0.5, "blurb": "Speaks two or three languages: workers who share no language but one they can each talk to them in lose nothing to the language barrier in a match."},
	"Marketing Manager": {"salary": 0.9, "blurb": "Sells the product: more merchandise income and better sponsor offers."},
	"Accountant": {"salary": 1.0, "blurb": "Keeps the books tight: lower overheads and production costs."},
}

const TIERS: Dictionary = {
	"Global": {
		"pay": 30000, "mean": 72, "slots": 28,
		"start": [
			"Road Agent", "Road Agent", "Referee", "Referee", "Announcer", "Announcer",
			"Writer", "Writer", "Interviewer", "Production Manager", "Manager",
			"Head Trainer", "Head Trainer", "Strength Coach", "Promo Coach", "Development Coach", "Development Coach",
			"Physio", "Physio", "Talent Relations", "Scout",
			"Marketing Manager", "Accountant",
		],
	},
	"National": {
		"pay": 9000, "mean": 60, "slots": 18,
		"start": [
			"Road Agent", "Referee", "Announcer", "Writer", "Interviewer", "Production Manager",
			"Head Trainer", "Strength Coach", "Development Coach", "Physio", "Marketing Manager", "Accountant",
		],
	},
	"Regional": {
		"pay": 3000, "mean": 50, "slots": 11,
		"start": ["Road Agent", "Referee", "Production Manager", "Head Trainer", "Physio"],
	},
	"Independent": {
		"pay": 900, "mean": 42, "slots": 6,
		"start": ["Road Agent", "Referee"],
	},
}
## (2026-10-11) CAPACITY: how many of each role the promotion's workload calls for - a SOFT cap under the overall ceiling (get_slots):
## you may hire more, but each one over capacity adds little to the department (OVER_CAPACITY_WEIGHT) and a crew well over it worries
## the board about the wage bill (_check_overstaffing); a department short of it does its job less well (UNDERSTAFFED_FLOOR). Per role:
## "per" - what drives it ("shows": shows a week; "tv": TV series; "roster": roster size; "trainees"; "languages": the roster's native
## languages other than English; "" = fixed), "every" (one per that much of it, rounded), "offset" (taken off the workload first - a
## Head Booker writes one show), "base" (the least it can be - a number, or one per tier: a Global card is bigger, so it wants more hands
## whatever the schedule), "tiers" (only promotions of these tiers need the role at all) and, for "tier", a number per promotion tier.
## Tuned so each tier's starting crew is about at capacity (no department weaker on day one than before capacity existed) and a tier's
## total fits its slots (Independent 6, Regional 10 of 11, National 18, Global about 25 of 28).
## (2026-10-12) Show and TV roles are one per 1.5 shows / TV shows (were one per show): a Global promotion with three TV deals and a
## monthly PPV wanted 3 of each, and filling that cost about $13M more in wages over three years for +0.1 stars a show.
const ROLE_CAPACITY: Dictionary = {
	"Road Agent": {"per": "shows", "every": 1.5, "base": {"Independent": 1, "Regional": 1, "National": 1, "Global": 2}},
	"Referee": {"per": "shows", "every": 1.5, "base": {"Independent": 1, "Regional": 1, "National": 1, "Global": 2}},
	"Announcer": {"per": "shows", "every": 1.5, "base": {"Independent": 1, "Regional": 1, "National": 1, "Global": 2}},
	"Head Booker": {"per": "", "base": 1},
	"Writer": {"per": "shows", "every": 1.5, "offset": 1.0, "base": {"Independent": 0, "Regional": 0, "National": 1, "Global": 2}},
	"Interviewer": {"per": "tv", "every": 1.5, "base": 0, "tiers": ["National", "Global"]},
	"Production Manager": {"per": "tv", "every": 1.5, "base": 0},
	"Manager": {"per": "roster", "every": 160.0, "base": 0},
	"Head Trainer": {"per": "roster", "every": 80.0, "base": 1},
	"Strength Coach": {"per": "roster", "every": 150.0, "base": 0},
	"Promo Coach": {"per": "roster", "every": 150.0, "base": 0},
	"Development Coach": {"per": "trainees", "every": 6.0, "base": {"Independent": 0, "Regional": 0, "National": 1, "Global": 2}},
	"Physio": {"per": "roster", "every": 80.0, "base": 1},
	"Talent Relations": {"per": "roster", "every": 160.0, "base": 0},
	"Scout": {"per": "tier", "tier": {"Independent": 0, "Regional": 1, "National": 1, "Global": 1}},
	"Translator": {"per": "languages", "every": 3.0, "base": 0, "tiers": ["Regional", "National", "Global"]},
	"Marketing Manager": {"per": "tier", "tier": {"Independent": 0, "Regional": 1, "National": 1, "Global": 1}},
	"Accountant": {"per": "tier", "tier": {"Independent": 0, "Regional": 0, "National": 1, "Global": 1}},
}
## A department short of capacity works at this share of its strength with one of N, rising to full at capacity.
const UNDERSTAFFED_FLOOR: float = 0.6
## What each person beyond capacity adds to a department's strength, as a share of their ability (the first three within it count 1.0,
## 0.4 and 0.2, any more within it 0.2).
const OVER_CAPACITY_WEIGHT: float = 0.1
## The board notices this many people over capacity across the crew (Staff.monthly_update): a confidence hit of the surplus less one, at
## most OVERSTAFF_MAX_HIT.
const OVERSTAFF_GRUMBLE: int = 2
const OVERSTAFF_MAX_HIT: int = 3
## The job market (2026-10-11 - it was 24 people, 6 turning over, all within about 22 points of the tier's usual ability): hundreds of
## people of every standard. Most cluster around the tier's mean (MARKET_SPREAD, a normal spread); MARKET_WILDCARD of them can be anyone
## from a no-hoper to the best in the business (MARKET_WILD_MIN-MAX). A big name still won't join a small promotion (phase 113).
const MARKET_SIZE: int = 300
const MARKET_TURNOVER: int = 30      # candidates who move on each month
const MARKET_SPREAD: float = 15.0
const MARKET_WILDCARD: float = 0.2
const MARKET_WILD_MIN: int = 15
const MARKET_WILD_MAX: int = 95
const CONTRACT_MONTHS: int = 12
const SEVERANCE_MONTHS: int = 2      # released staff are paid this many months
const LOG_LENGTH: int = 15

## Which attributes each coach develops. (The Head Trainer's style stats are
## handled separately - they depend on potential and which styles the trainer knows.)
const RING_PSYCHOLOGY: Array[String] = [
	"teamwork", "work_rate", "vision", "selling", "anticipation", "concentration", "composure", "decisions",
]
const PHYSICAL_ATTRIBUTES: Array[String] = [
	"strength", "stamina", "fitness", "balance", "aerial_ability", "speed", "agility", "resilience",
]
const CHARACTER_ATTRIBUTES: Array[String] = ["charisma", "mic_skills", "star_power", "flair", "leadership"]

## One-on-one coaching (StaffMember.assigned_wrestlers): which of the three training rolls in
## _train_roster each coach boosts ("head" = ring skill and psychology, "physical", "character"),
## by how much, and how much closer coach and wrestler grow each month (up to close friends).
const ONE_ON_ONE_TRACKS: Dictionary = {
	"Head Trainer": "head", "Development Coach": "head", "Strength Coach": "physical", "Promo Coach": "character",
}
const ONE_ON_ONE_MULTIPLIER: float = 1.5
const ONE_ON_ONE_BOND: int = 2


# --- Setting up -------------------------------------------------------------------

## Fresh staff for a new game: the tier's starting crew and a job market.
static func create_state(promotion: Promotion) -> StaffState:
	var tier: Dictionary = get_tier(promotion.tier)
	var state := StaffState.new()
	var used_names: Array[String] = []
	for role in tier["start"]:
		var member: StaffMember = _make_member(role, promotion.tier, int(tier["mean"]), used_names, false)
		member.contract_months_remaining = randi_range(4, 12)
		# They were here before you arrived.
		member.signed_total_days = -randi_range(30, 5 * 365)
		member.company_opinion = 55
		state.staff.append(member)
	state.market = []
	_refill_market(state, promotion.tier, int(tier["mean"]), used_names)
	return state


static func get_tier(tier_name: String) -> Dictionary:
	return TIERS.get(tier_name, TIERS["Independent"])


## The group a role belongs to ("In the Ring", "Creative", ...).
static func get_group(role: String) -> String:
	for group in ROLE_GROUPS:
		if ROLE_GROUPS[group].has(role):
			return group
	return ""


# --- Role profiles ----------------------------------------------------------------------------
# Every role (the Head Booker included, since phase 53) is in StaffProfile.ROLE_KEYS; these are
# thin wrappers kept for the screens that call them.

## The attribute -> weight map a role is judged on (StaffProfile.expand_keys).
static func get_role_keys(role: String) -> Dictionary:
	return StaffProfile.expand_keys(role)


static func is_judged_on(role: String, attribute: String) -> bool:
	return StaffProfile.is_key(role, attribute)


static func _generate_profile(role: String, target: int) -> Dictionary:
	return StaffProfile.generate(role, target)


static func compute_ability(role: String, attributes: Dictionary) -> int:
	return StaffProfile.compute_ability(role, attributes)


## "Creativity, Wrestling Knowledge" for tables (StaffProfile.get_summary).
static func get_summary(member: StaffMember) -> String:
	return StaffProfile.get_summary(member)


# --- Reading the staff ----------------------------------------------------------------

static func get_slots() -> int:
	# (Phase 75) plus any extra slots the board has granted.
	return int(_tier()["slots"]) + (GameState.promotion.board_staff_bonus if GameState.promotion != null else 0)


static func get_staff() -> Array[StaffMember]:
	if GameState.staff_state == null:
		return []
	return GameState.staff_state.staff


static func get_members(role: String) -> Array[StaffMember]:
	var members: Array[StaffMember] = []
	for member in get_staff():
		if member.role == role:
			members.append(member)
	return members


static func get_monthly_payroll() -> int:
	var total: int = 0
	for member in get_staff():
		total += member.salary_per_month
	return total


## Average staff morale (0-100), or -1 if there are no staff at all.
static func get_average_morale() -> float:
	var staff: Array[StaffMember] = get_staff()
	if staff.is_empty():
		return -1.0
	var total: float = 0.0
	for member in staff:
		total += member.morale
	return total / staff.size()


## How strong a group of staff is, 0 (empty) to about 1.3: the best member counts
## fully, the second 40% and the third 20%. (2026-10-11) `capacity` > 0: only the best `capacity` count like that (any more within it
## 20%); the rest add OVER_CAPACITY_WEIGHT each, and a group short of it is scaled down towards UNDERSTAFFED_FLOOR. 0 = the old rule
## (the first three, nobody after) - a Scout territory, or a role the workload doesn't call for yet.
static func _strength_of(members: Array[StaffMember], capacity: int = 0) -> float:
	var abilities: Array[float] = []
	for member in members:
		abilities.append(member.get_effective_ability())
	abilities.sort()
	abilities.reverse()
	var weights: Array[float] = [1.0, 0.4, 0.2]
	var total: float = 0.0
	if capacity <= 0:
		for i in range(mini(abilities.size(), weights.size())):
			total += abilities[i] * weights[i]
		return clampf(total / 100.0, 0.0, 1.3)
	for i in range(abilities.size()):
		var weight: float = (weights[i] if i < weights.size() else 0.2) if i < capacity else OVER_CAPACITY_WEIGHT
		total += abilities[i] * weight
	var strength: float = total / 100.0
	if abilities.size() < capacity:
		strength *= UNDERSTAFFED_FLOOR + (1.0 - UNDERSTAFFED_FLOOR) * abilities.size() / float(capacity)
	return clampf(strength, 0.0, 1.3)


## How strong a department is (see _strength_of) - everyone in that role, against the role's capacity (get_capacity).
static func get_strength(role: String) -> float:
	return _strength_of(get_members(role), get_capacity(role))


# --- Capacity (2026-10-11) ---------------------------------------------------------------------

## The workload, worked out once a day (and again if the calendar, series, roster or academy change size): {"shows": shows a week,
## "tv": TV series, "roster", "trainees", "languages"}. get_strength runs for nearly every match, so it must stay cheap.
static var _workload: Dictionary = {}
static var _workload_key: String = ""


static func get_workload() -> Dictionary:
	if GameState.promotion == null:
		return {"shows": 0.0, "tv": 0, "roster": 0, "trainees": 0, "languages": 0}
	var today: int = GameState.get_total_days_elapsed()
	var key: String = "%d/%d/%d/%d/%d" % [today, GameState.events.size(), GameState.show_series.size(), GameState.roster.size(), GameState.trainees.size()]
	if key == _workload_key:
		return _workload
	# Shows a week: every weekly series, plus the one-off shows (PPVs, specials...) in the four weeks around today, as a weekly rate.
	var series_count: int = 0
	var tv_count: int = 0
	for series in Shows.get_active_series():
		series_count += 1
		if series.show_type == "TV Show":
			tv_count += 1
	var one_offs: int = 0
	for show in GameState.events:
		if show.series_name == "" and not show.is_cancelled and absi(show.scheduled_total_days - today) <= 14:
			one_offs += 1
	var languages: Array[String] = []
	for w in GameState.roster:
		var language: String = Languages.get_native_language(w.nationality)
		if language != "English" and not languages.has(language):
			languages.append(language)
	_workload = {"shows": series_count + one_offs * 7.0 / 28.0, "tv": tv_count, "roster": GameState.roster.size(),
		"trainees": GameState.trainees.size(), "languages": languages.size()}
	_workload_key = key
	return _workload


## (2026-10-12) Off: every role counts as before capacity existed (get_capacity 0 - the old best / 40% / 20% rule, no understaffing,
## no board complaint). A switch for balance tests that compare the two; nothing in the game turns it off.
static var capacity_enabled: bool = true


## How many of `role` the workload calls for (ROLE_CAPACITY) - 0 means none are needed yet.
static func get_capacity(role: String) -> int:
	var rule: Dictionary = ROLE_CAPACITY.get(role, {})
	if rule.is_empty() or GameState.promotion == null or not capacity_enabled:
		return 0
	var tier: String = GameState.promotion.tier
	if rule.has("tiers") and not Array(rule["tiers"]).has(tier):
		return 0
	var per: String = String(rule.get("per", ""))
	if per == "tier":
		return int(rule["tier"].get(tier, 0))
	var base_rule: Variant = rule.get("base", 0)
	var base: int = int(base_rule.get(tier, 0)) if base_rule is Dictionary else int(base_rule)
	if per == "":
		return base
	var amount: float = maxf(float(get_workload().get(per, 0)) - float(rule.get("offset", 0.0)), 0.0)
	return maxi(base, int(round(amount / float(rule["every"]))))


## Why the role's capacity is what it is, in words ("1 per show a week - you run 2.3").
static func describe_capacity(role: String) -> String:
	var rule: Dictionary = ROLE_CAPACITY.get(role, {})
	var workload: Dictionary = get_workload()
	if rule.has("tiers") and GameState.promotion != null and not Array(rule["tiers"]).has(GameState.promotion.tier):
		return "Not needed at a promotion this size."
	match String(rule.get("per", "")):
		"tier":
			return "Set by the size of the promotion (%s)." % GameState.promotion.tier
		"shows":
			var text: String = "About one per %s shows a week - you run %.1f a week" % [_ratio_words(float(rule["every"])), float(workload["shows"])]
			text += " (the Head Booker writes one)." if rule.has("offset") else "."
			if rule.get("base") is Dictionary and int(rule["base"].get(GameState.promotion.tier, 0)) > 0:
				text += " At least %d at a promotion this size." % int(rule["base"][GameState.promotion.tier])
			return text
		"tv":
			return "About one per %s TV shows - you have %d." % [_ratio_words(float(rule["every"])), int(workload["tv"])]
		"roster":
			return "One per %d wrestlers - your roster is %d." % [int(rule["every"]), int(workload["roster"])]
		"trainees":
			return "One per %d trainees - your academy has %d." % [int(rule["every"]), int(workload["trainees"])]
		"languages":
			return "One per %d languages your wrestlers speak besides English - they speak %d." % [int(rule["every"]), int(workload["languages"])]
	return "Every promotion needs one."


## "one and a half", "two", "1.3" - a ROLE_CAPACITY "every" in words for describe_capacity.
static func _ratio_words(every: float) -> String:
	match every:
		1.0:
			return "one"
		1.5:
			return "one and a half"
		2.0:
			return "two"
	return "%.1f" % every


## Everyone over capacity across the crew (a role that needs nobody yet still allows one).
static func get_overstaffing() -> int:
	var surplus: int = 0
	for role in ROLE_CAPACITY:
		surplus += maxi(get_members(role).size() - maxi(get_capacity(role), 1), 0)
	return surplus


## (Monthly) A crew well over capacity worries the board about the wage bill.
static func _check_overstaffing() -> void:
	if not capacity_enabled:
		return
	var surplus: int = get_overstaffing()
	if surplus < OVERSTAFF_GRUMBLE:
		return
	Boardroom.record_hit("board", mini(surplus - 1, OVERSTAFF_MAX_HIT), "%d more staff than the workload needs." % surplus)
	Inbox.post("Board", "The board is asking about the staff wage bill",
		"You have %d more staff than your shows and roster need (see each role's capacity on the Staff screen's Overview). Those extra hands add little, and the board would rather not pay for them." % surplus,
		"res://ui/screens/staff_screen.tscn", "overstaffed:%d" % (GameState.current_year * 4 + floori((GameState.current_month - 1) / 3.0)))


## A territory Scout's strength (see _strength_of), just the scouts assigned to it
## (StaffMember.scout_region) - see Scouting.TERRITORY_LABELS.
static func get_territory_strength(region: String) -> float:
	var members: Array[StaffMember] = []
	for member in get_members("Scout"):
		if member.scout_region == region:
			members.append(member)
	return minf(_strength_of(members), 1.0)


## Which territories (NamePool bank keys) have at least one Scout assigned to them right now.
static func get_covered_territories() -> Array[String]:
	var found: Array[String] = []
	for member in get_members("Scout"):
		if member.scout_region != "" and not found.has(member.scout_region):
			found.append(member.scout_region)
	return found


## A department's strength capped at 1 - what most effects scale with (also used
## by Development for the academy's coaching).
static func _s(role: String) -> float:
	return minf(get_strength(role), 1.0)


# --- What staff DO (each returns a neutral value with no staff) ---------------------------

## Road agents: extra points (0-100 scale) on a match's quality. Up to +8 (~0.4 stars).
static func get_match_quality_bonus() -> float:
	return _s("Road Agent") * 8.0


## Referees: multiplies how wide a match's good-night/bad-night swing is. 1.0 down to 0.7.
static func get_swing_multiplier() -> float:
	return 1.0 - 0.3 * _s("Referee")


## Announcers: extra points (0-100 scale) on a match's crowd reaction. Up to +6.
static func get_crowd_bonus() -> float:
	return _s("Announcer") * 6.0


## Physios (and, a little, referees): multiplies injury chance. 1.0 down to about 0.58.
static func get_injury_multiplier() -> float:
	return (1.0 - 0.35 * _s("Physio")) * (1.0 - 0.10 * _s("Referee"))


## Physios: the chance each week that an injury heals a week faster (up to 50%).
static func get_extra_heal_chance() -> float:
	return 0.5 * _s("Physio")


## Physios: multiplies medical bills. 1.0 down to 0.6.
static func get_medical_cost_multiplier() -> float:
	return 1.0 - 0.4 * _s("Physio")


## Writers: multiplies the popularity a wrestler GAINS from a match. 1.0 up to 1.4.
static func get_popularity_gain_multiplier() -> float:
	return 1.0 + 0.4 * _s("Writer")


## Writers: points of fan confidence added each week by good storylines (up to +1).
static func get_weekly_fan_engagement() -> float:
	return _s("Writer") * 1.0


## Writers: extra points (0-100 scale) on every storyline segment's rating (up
## to +8), and Interviewers: up to +10 more for promos and interviews.
## An interview run by a NAMED Interviewer (`interviewer`, see find_interviewer) gets that person's own ability instead of the department's.
static func get_segment_bonus(segment_kind: String, interviewer: StaffMember = null) -> float:
	var bonus: float = _s("Writer") * 8.0
	if segment_kind == "Interview" and interviewer != null:
		bonus += minf(interviewer.get_effective_ability() / 100.0, 1.0) * 10.0
	elif segment_kind == "Promo" or segment_kind == "Interview":
		bonus += _s("Interviewer") * 10.0
	return bonus


## The employed Interviewer with this name, or null.
static func find_interviewer(staff_name: String) -> StaffMember:
	if staff_name == "":
		return null
	for member in get_members("Interviewer"):
		if member.staff_name == staff_name:
			return member
	return null


## Writers: extra storylines you can run at once (0-2).
static func get_storyline_slot_bonus() -> int:
	return int(round(2.0 * _s("Writer")))


## Writers: multiplies how fast an unfed storyline cools. 1.0 down to 0.6.
static func get_heat_decay_multiplier() -> float:
	return 1.0 - 0.4 * _s("Writer")


## Head Booker: multiplies the patience a wrestler needs to swallow an upset you haven't
## built up with a storyline (Resistance.get_upset_multiplier). 1.0 down to 0.7.
static func get_upset_penalty_multiplier() -> float:
	return 1.0 - 0.3 * _s("Head Booker")


## Head Booker: extra creative pitches a week (see Storylines.get_pitches) - 1 with one hired.
static func get_extra_weekly_pitches() -> int:
	return 0 if get_members("Head Booker").is_empty() else 1


## Production managers: extra stars added to how a show is rated by TV,
## venues, sponsors and the board (Boardroom.record_show). Up to +0.3.
static func get_presentation_bonus() -> float:
	return _s("Production Manager") * 0.3


## Strength coaches: extra condition every wrestler recovers each day (0-2).
static func get_condition_recovery_bonus() -> int:
	return int(round(1.5 * _s("Strength Coach")))


## Talent relations: the chance each week that a wrestler's morale gets a lift.
static func get_morale_boost_chance() -> float:
	return _s("Talent Relations")


## Talent relations: multiplies the morale lost by being left off shows. 1.0 down to 0.5.
static func get_neglect_multiplier() -> float:
	return 1.0 - 0.5 * _s("Talent Relations")


## Scouts: 0 (none) to 1. Drives the free-agent pool (see FreeAgency).
## (Phase 106) Plus the scouting budget's bonus (Budgets - a cut budget takes some away, never below 0).
static func get_scouting_strength() -> float:
	return maxf(_s("Scout") + Budgets.get_scouting_bonus(), 0.0)


## How well the best Scout judges wrestlers, 0 (no scout) to 1: their Judging Ability or
## Judging Potential attribute (`attribute` is "judging_ability" or "judging_potential"),
## reduced if their morale is low. Drives how accurate scouting reports are (FreeAgency).
static func get_judging(attribute: String) -> float:
	var best: float = 0.0
	for scout in get_members("Scout"):
		var ratio: float = scout.get_effective_ability() / maxf(float(scout.ability), 1.0)
		best = maxf(best, StaffProfile.get_attr(scout, attribute, scout.ability) * ratio)
	return clampf(best / 100.0, 0.0, 1.0)


## Marketing managers: multiplies merchandise income. 1.0 up to 1.5.
static func get_merch_multiplier() -> float:
	return 1.0 + 0.5 * _s("Marketing Manager")


## Marketing managers: multiplies the fees sponsors offer. 1.0 up to 1.2.
static func get_sponsor_offer_multiplier() -> float:
	return 1.0 + 0.2 * _s("Marketing Manager")


## Accountants: multiplies monthly overheads. 1.0 down to 0.85.
static func get_overhead_multiplier() -> float:
	return 1.0 - 0.15 * _s("Accountant")


## Accountants: multiplies a show's production cost. 1.0 down to 0.92.
static func get_production_multiplier() -> float:
	return 1.0 - 0.08 * _s("Accountant")


## Development coaches: multiplies how fast academy trainees develop. 1.0 up to 1.6.
static func get_development_multiplier() -> float:
	return 1.0 + 0.6 * _s("Development Coach")


## Development coaches: multiplies the training of young wrestlers (under 25) who still
## have room to grow. 1.0 up to 1.3.
static func get_youth_boost() -> float:
	return 1.0 + 0.3 * _s("Development Coach")


## How well the best member of a department suits this wrestler's age: their
## "Working with Youngsters" (under 25) or "Working with Veterans" (32 and over) skill,
## as a multiplier from 0.75 (hopeless) to 1.25 (superb). 1.0 in the middle years or
## when there is nobody / no profile.
static func get_age_fit(role: String, w: Wrestler) -> float:
	var best: StaffMember = _best_member(role)
	if best == null:
		return 1.0
	if w.age < 25:
		return 0.75 + 0.5 * StaffProfile.get_attr(best, "young", 50) / 100.0
	if w.age >= 32:
		return 0.75 + 0.5 * StaffProfile.get_attr(best, "veterans", 50) / 100.0
	return 1.0


## How motivating the coaches are: the average Motivating of the best coach in each
## coaching department, as a multiplier on how hard wrestlers work (0.9 to 1.1).
static func get_motivation_factor() -> float:
	var total: float = 0.0
	var count: int = 0
	for role in ["Head Trainer", "Strength Coach", "Promo Coach", "Development Coach"]:
		var best: StaffMember = _best_member(role)
		if best != null:
			total += StaffProfile.get_attr(best, "motivating", 50)
			count += 1
	return 0.9 + 0.2 * (total / count / 100.0) if count > 0 else 1.0


## How well a department knows a wrestling style (0-100): its members' style skill,
## the best counting fully, the second 40% and the third 20% (a member with no profile
## counts as their overall ability).
static func get_style_level(role: String, style: String) -> float:
	var members: Array[StaffMember] = get_members(role)
	members.sort_custom(func(a: StaffMember, b: StaffMember) -> bool: return a.get_effective_ability() > b.get_effective_ability())
	var weights: Array[float] = [1.0, 0.4, 0.2]
	var total: float = 0.0
	var weight_sum: float = 0.0
	for i in range(mini(members.size(), weights.size())):
		total += StaffProfile.get_attr(members[i], style, members[i].ability) * weights[i]
		weight_sum += weights[i]
	return total / weight_sum if weight_sum > 0.0 else 0.0


## Picks one of the six styles at random, favouring the ones these departments know
## best (weight = (level + 10) squared, so a specialist's style comes up a lot).
static func pick_style(roles: Array = ["Head Trainer"]) -> String:
	var weights: Array[float] = []
	var total: float = 0.0
	for style in MatchEngine.STYLES:
		var level: float = 0.0
		var counted: int = 0
		for role in roles:
			if not get_members(role).is_empty():
				level += get_style_level(role, style)
				counted += 1
		level = level / counted if counted > 0 else 50.0
		var weight: float = pow(level + 10.0, 2.0)
		weights.append(weight)
		total += weight
	var roll: float = randf() * total
	for i in range(MatchEngine.STYLES.size()):
		roll -= weights[i]
		if roll <= 0.0:
			return MatchEngine.STYLES[i]
	return MatchEngine.STYLES[0]


static func _best_member(role: String) -> StaffMember:
	var best: StaffMember = null
	for member in get_members(role):
		if best == null or member.get_effective_ability() > best.get_effective_ability():
			best = member
	return best


## (Phase 93) A group manager's draw bonus for EACH member, as a share of what they'd give one wrestler of their own: a tag team or trio
## shares its manager's attention two or three ways; a stable's members get less each.
const GROUP_MANAGER_SHARE: Dictionary = {"Tag Team": 0.5, "Trio": 0.4, "Stable": 0.3}


## The staff Manager speaking for this wrestler, or null: their own (on their profile), or - with none - (phase 93) their tag team's or
## stable's (Faction.manager).
static func get_manager_for(w: Wrestler) -> StaffMember:
	var manager_name: String = get_manager_name_for(w)
	if manager_name == "":
		return null
	for member in get_members("Manager"):
		if member.staff_name == manager_name:
			return member
	return null


## Who manages this wrestler, by name ("" = nobody): their own manager, else a staff Manager their team's or stable's (a group's wrestler
## mouthpiece doesn't count - no effect).
static func get_manager_name_for(w: Wrestler) -> String:
	if w.manager_name != "":
		return w.manager_name
	var group: Faction = _managed_group_of(w)
	return group.manager if group != null else ""


## The wrestler's team or stable whose manager is one of your staff Managers (the team first), or null.
static func _managed_group_of(w: Wrestler) -> Faction:
	for group in [Factions.get_team_of(w.wrestler_name), Factions.get_stable_of(w.wrestler_name)]:
		if group != null and group.manager != "" and is_staff_manager(group.manager):
			return group
	return null


## Managers: extra draw points (0-100 scale) for the wrestler they manage. Up to +15 - or, through their group (phase 93), that times
## GROUP_MANAGER_SHARE for the group's kind.
static func get_manager_draw_bonus(w: Wrestler) -> float:
	var manager: StaffMember = get_manager_for(w)
	if manager == null:
		return 0.0
	var share: float = 1.0
	if w.manager_name == "":
		var group: Faction = _managed_group_of(w)
		share = float(GROUP_MANAGER_SHARE.get(group.kind, 0.3)) if group != null else 0.0
	return manager.get_effective_ability() * 0.15 * Relationships.get_manager_factor(w) * share


## Is `person` one of your staff Managers?
static func is_staff_manager(person: String) -> bool:
	for member in get_members("Manager"):
		if member.staff_name == person:
			return true
	return false


## (Phase 93) Who a staff Manager already speaks for - a wrestler's name, or a group's - other than `except_group` ("" = nobody).
static func get_manager_client(manager_name: String, except_group: Faction = null, except_wrestler: Wrestler = null) -> String:
	for w in GameState.roster:
		if w != except_wrestler and w.manager_name == manager_name:
			return w.wrestler_name
	for group in GameState.factions:
		if group != except_group and group.manager == manager_name:
			return group.faction_name
	return ""


# --- One-on-one coaching ------------------------------------------------------------------------

## The coaches taking this wrestler one-on-one (StaffMember.assigned_wrestlers).
static func get_one_on_one_coaches(w: Wrestler) -> Array[StaffMember]:
	var coaches: Array[StaffMember] = []
	for member in get_staff():
		if member.assigned_wrestlers.has(w.wrestler_name):
			coaches.append(member)
	return coaches


## ONE_ON_ONE_MULTIPLIER if a coach working on this training track (see ONE_ON_ONE_TRACKS) has
## the wrestler one-on-one, else 1.0.
static func get_one_on_one_multiplier(w: Wrestler, track: String) -> float:
	for member in get_one_on_one_coaches(w):
		if ONE_ON_ONE_TRACKS.get(member.role, "") == track:
			return ONE_ON_ONE_MULTIPLIER
	return 1.0


## "" if this coach can take this wrestler one-on-one, or the reason they can't. A wrestler has
## at most one one-on-one coach per department.
static func check_assign_wrestler(member: StaffMember, w: Wrestler) -> String:
	if not get_staff().has(member):
		return "They don't work for you."
	if not StaffMember.COACHING_ROLES.has(member.role):
		return "Only coaches take wrestlers one-on-one."
	if member.assigned_wrestlers.has(w.wrestler_name):
		return "%s is already coaching %s." % [member.staff_name, w.wrestler_name]
	if not member.can_assign_wrestler():
		return "%s already has %s one-on-one - take one off first." % [member.staff_name, UITheme.plural(StaffMember.MAX_TRAINEES, "wrestler")]
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	if w.is_injured:
		return "%s is injured." % w.wrestler_name
	for other in get_members(member.role):
		if other != member and other.assigned_wrestlers.has(w.wrestler_name):
			return "%s already coaches %s one-on-one." % [other.staff_name, w.wrestler_name]
	return ""


## Puts a wrestler under a coach one-on-one. Returns "" on success, or the reason it failed.
static func assign_wrestler(member: StaffMember, w: Wrestler) -> String:
	var error: String = check_assign_wrestler(member, w)
	if error != "":
		return error
	member.assigned_wrestlers.append(w.wrestler_name)
	_note("%s is coaching %s one-on-one." % [member.staff_name, w.wrestler_name], true)
	return ""


static func unassign_wrestler(member: StaffMember, wrestler_name: String) -> void:
	if member.assigned_wrestlers.has(wrestler_name):
		member.assigned_wrestlers.erase(wrestler_name)
		_note("%s is no longer coaching %s one-on-one." % [member.staff_name, wrestler_name], false)


## Drops one-on-one trainees who have left the roster (and any a non-coach somehow holds).
static func _prune_assignments() -> void:
	for member in get_staff():
		if member.assigned_wrestlers.is_empty():
			continue
		if not StaffMember.COACHING_ROLES.has(member.role):
			member.assigned_wrestlers.clear()
			continue
		for wrestler_name in member.assigned_wrestlers.duplicate():
			if _find_on_roster(wrestler_name) == null:
				member.assigned_wrestlers.erase(wrestler_name)


static func _find_on_roster(wrestler_name: String) -> Wrestler:
	for w in GameState.roster:
		if w.wrestler_name == wrestler_name:
			return w
	return null


# --- The Head Booker's eye (phase 69) ----------------------------------------------------------------------
# Advice only - nothing here changes the game. The best Head Booker on staff reads the titles, the match being built and the card, and
# what they notice depends on their four attributes (StaffProfile.ROLE_KEYS): Creativity (storylines), Wrestling Knowledge (who can
# work, stamina), Ring Psychology (pacing, styles, momentum) and People Management (who the locker room and the fans expect to see).
# An attribute below ADVICE_FLOOR is a blind spot: they simply don't notice that kind of thing. With nobody hired, every helper returns
# nothing (or NO_HEAD_BOOKER), so callers only need to check `get_head_booker() != null` to show the "vacant" notice.

const NO_HEAD_BOOKER: String = "No Head Booker hired — advice unavailable"
## An attribute (0-100) below this is a blind spot - see above.
const ADVICE_FLOOR: int = 40
## How many contenders evaluate_title_contenders returns at most.
const CONTENDER_COUNT: int = 5
## A storyline this hot (Storylines.get_heat_index: 3 = Hot, 4 = Red Hot) is worth building around.
const HOT_STORY_INDEX: int = 3
## Match length (minutes) from which stamina is judged, and the stamina a worker needs: STAMINA_BASE + STAMINA_PER_MINUTE a minute
## (20 minutes -> 64, 30 -> 76), plus IRON_MAN_STAMINA in an Iron Man match (no rest holds when every fall counts).
const STAMINA_CHECK_MINUTES: int = 15
const STAMINA_BASE: float = 40.0
const STAMINA_PER_MINUTE: float = 1.2
const IRON_MAN_STAMINA: float = 8.0
## Long spectacles back to back (both at least this many minutes) with nothing between them wear a crowd out.
const LONG_SPECTACLE_MINUTES: int = 15
## A match whose wrestlers average this much more popularity than the main event's draws better than it.
const MAIN_EVENT_DRAW_GAP: int = 10
## A performance-rating gap (MatchEngine.get_performance_rating) this wide means one side is carrying the other.
const CARRY_GAP: float = 18.0
## Styles that tell a story together (+1) or fight each other (-1), keyed "a|b" in alphabetical order. (The engine doesn't score style
## matchups: this is the booker's feel for how a match will read, not a hidden modifier.)
const STYLE_CHEMISTRY: Dictionary = {
	"high_flying|powerhouse": [1, "a flyer bumping around for a powerhouse is a classic David-and-Goliath story"],
	"submission|technical": [1, "two mat workers can chain-wrestle all night"],
	"brawling|hardcore": [1, "two brawlers will tear the place apart"],
	"high_flying|technical": [1, "a technician grounding a flyer gives the match a clear story"],
	"hardcore|technical": [-1, "a technician and a hardcore brawler want very different matches"],
	"high_flying|submission": [-1, "a submission grinder will slow a flyer's match to a crawl"],
	"hardcore|high_flying": [-1, "a flyer in a garbage brawl is an injury waiting to happen"],
	"powerhouse|submission": [-1, "a powerhouse and a submission specialist struggle to find a rhythm"],
}


## The Head Booker whose advice counts (the most able one), or null.
static func get_head_booker() -> StaffMember:
	return _best_member("Head Booker")


## "Sam Cole (Head Booker)" - how their notes are signed ("" with nobody hired).
static func get_head_booker_label() -> String:
	var booker: StaffMember = get_head_booker()
	return "%s (Head Booker)" % booker.staff_name if booker != null else ""


## (Phase 90) The roles that can book a weekly show of their own (ShowSeries.booker).
const SHOW_BOOKER_ROLES: Array[String] = ["Head Booker", "Writer"]


## Is `staff_name` one of your Head Bookers or Writers?
static func can_book_show(staff_name: String) -> bool:
	for role in SHOW_BOOKER_ROLES:
		for member in get_members(role):
			if member.staff_name == staff_name:
				return true
	return false


## (Phase 90) Who advises on `show`: its series' own booker (a Head Booker or Writer still on staff), else the promotion's Head Booker
## (get_head_booker), else null. So a series can have a writer of its own - even with no Head Booker hired - and their attributes decide
## what the advice notices on its episodes.
static func get_show_booker(show: Show) -> StaffMember:
	var series: ShowSeries = Shows.find_series(show.series_name) if show != null and show.series_name != "" else null
	if series != null and series.booker != "":
		for role in SHOW_BOOKER_ROLES:
			for member in get_members(role):
				if member.staff_name == series.booker:
					return member
	return get_head_booker()


## How a show's advice is signed: "Sam Cole (Head Booker)", or "Jo Park (Show Booker)" for a series' own booker ("" with nobody).
static func get_show_booker_label(show: Show) -> String:
	var booker: StaffMember = get_show_booker(show)
	if booker == null:
		return ""
	return "%s (%s)" % [booker.staff_name, "Head Booker" if booker == get_head_booker() else "Show Booker"]


## One of the Head Booker's attributes (0-100; 50 if their profile lacks it).
static func _booker_attr(booker: StaffMember, key: String) -> int:
	return StaffProfile.get_attr(booker, key, 50)


## Does the Head Booker notice this kind of thing (their `key` attribute is at least ADVICE_FLOOR)?
static func _booker_sees(booker: StaffMember, key: String) -> bool:
	return booker != null and _booker_attr(booker, key) >= ADVICE_FLOOR


## A wrestler's best in-ring style (a MatchEngine.STYLES name).
static func _best_style(w: Wrestler) -> String:
	var best: String = MatchEngine.STYLES[0]
	for style in MatchEngine.STYLES:
		if int(w.get(style)) > int(w.get(best)):
			best = style
	return best


## The hottest active storyline this wrestler is in, or null.
static func _hottest_story(wrestler_name: String) -> Storyline:
	var best: Storyline = null
	for story in Storylines.get_active():
		if story.participants.has(wrestler_name) and (best == null or story.heat > best.heat):
			best = story
	return best


## The Head Booker's shortlist for a title: everyone who could hold it (its division, its brand once the roster is split, fit to work,
## not already champion), best first - [{"name", "score" (0-100), "ability", "popularity", "momentum", "story" (storyline name or ""),
## "story_heat", "reason" (why they are on the list)}], at most CONTENDER_COUNT. Each wrestler is scored on four things, weighted by the
## booker's eye: ability (Wrestling Knowledge), popularity (People Management), momentum (Ring Psychology) and storyline ties (Creativity -
## a storyline over this title, or with its champion, counts extra). [] with no Head Booker.
static func evaluate_title_contenders(title: Title) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var booker: StaffMember = get_head_booker()
	if booker == null or title == null:
		return found
	var weights: Dictionary = {
		"ability": 0.30 * (0.5 + _booker_attr(booker, "wrestling_knowledge") / 100.0),
		"popularity": 0.25 * (0.5 + _booker_attr(booker, "people_management") / 100.0),
		"momentum": 0.20 * (0.5 + _booker_attr(booker, "psychology") / 100.0),
		"story": 0.25 * (0.5 + _booker_attr(booker, "creativity") / 100.0),
	}
	var total_weight: float = 0.0
	for key in weights:
		total_weight += float(weights[key])
	var branded: bool = Brands.is_split() and title.brand != Brands.OPEN and Brands.get_brand(title.brand) != null
	for w in GameState.roster:
		if title.holder_names.has(w.wrestler_name) or not Divisions.can_hold(w, title):
			continue
		if MatchTypes.get_ringside_problem(w) != "" or (branded and w.brand != title.brand):
			continue
		var ability: float = MatchEngine.get_performance_rating(w)
		var momentum_score: float = clampf(50.0 + w.momentum, 0.0, 100.0)
		var story: Storyline = _hottest_story(w.wrestler_name)
		var story_score: float = 0.0
		if story != null:
			story_score = float(story.heat)
			# A storyline over this very belt, or against its champion, is a ready-made title programme.
			var over_title: bool = story.title_name == title.title_name
			for holder in title.holder_names:
				if story.participants.has(holder):
					over_title = true
			if over_title:
				story_score = minf(story_score + 25.0, 100.0)
		var parts: Dictionary = {"ability": ability, "popularity": float(w.popularity), "momentum": momentum_score, "story": story_score}
		var score: float = 0.0
		for key in weights:
			score += float(parts[key]) * float(weights[key])
		score /= total_weight
		found.append({
			"name": w.wrestler_name, "score": int(round(score)), "ability": int(round(ability)), "popularity": w.popularity,
			"momentum": w.momentum, "story": story.storyline_name if story != null else "", "story_heat": story.heat if story != null else 0,
			"reason": _contender_reason(parts, weights, story),
		})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["score"]) > int(b["score"]) if int(a["score"]) != int(b["score"]) else String(a["name"]) < String(b["name"]))
	return found.slice(0, CONTENDER_COUNT)


## Why a contender made the list: whichever of the four counted most for them.
static func _contender_reason(parts: Dictionary, weights: Dictionary, story: Storyline) -> String:
	var best_key: String = "ability"
	for key in parts:
		if float(parts[key]) * float(weights[key]) > float(parts[best_key]) * float(weights[best_key]):
			best_key = key
	match best_key:
		"story":
			return "%s storyline: %s" % [Storylines.get_heat_label(story.heat), story.storyline_name] if story != null else "No storyline yet"
		"momentum":
			return "Riding momentum (%+d)" % int(round(float(parts["momentum"]) - 50.0))
		"popularity":
			return "The fans are behind them (popularity %d)" % int(parts["popularity"])
	return "One of the best workers eligible, a %s hand in the ring" % StaffProfile.get_level_word(int(round(float(parts["ability"])))).to_lower()


## A reason from _contender_reason, to go mid-sentence (only its first letter lowered - a name or a storyline keeps its capitals).
static func _mid_sentence(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)


## The Head Booker's read on a title, signed with their name - who should have it next and why. NO_HEAD_BOOKER with nobody hired.
static func get_head_booker_title_advice(title: Title) -> String:
	var booker: StaffMember = get_head_booker()
	if booker == null:
		return NO_HEAD_BOOKER
	if title == null or not title.is_active:
		return "%s: a retired title needs no plans." % get_head_booker_label()
	var contenders: Array[Dictionary] = evaluate_title_contenders(title)
	var signed_by: String = get_head_booker_label()
	if contenders.is_empty():
		return "%s: nobody on the roster is fit and eligible to challenge for the %s right now." % [signed_by, title.title_name]
	var top: Dictionary = contenders[0]
	var top_name: String = Personas.display(String(top["name"]))
	if title.is_vacant:
		var runner: String = (" against %s" % Personas.display(String(contenders[1]["name"]))) if contenders.size() > 1 else ""
		return "%s: crown %s%s - %s." % [signed_by, top_name, runner, _mid_sentence(String(top["reason"]))]
	if title.has_unavailable_holder():
		return "%s: the champion can't defend it. Vacate the %s and put %s in the match for it - %s." % [signed_by, title.title_name, top_name, _mid_sentence(String(top["reason"]))]
	var champion_name: String = title.holder_names[0] if not title.holder_names.is_empty() else ""
	var champion: Wrestler = GameState.get_wrestler_by_name(champion_name)
	# A storyline already running between them is the programme to pay off (Creativity notices).
	if _booker_sees(booker, "creativity") and String(top["story"]) != "":
		var story: Storyline = null
		for s in Storylines.get_active():
			if s.storyline_name == String(top["story"]):
				story = s
		if story != null and story.participants.has(champion_name) and Storylines.get_heat_index(story.heat) >= HOT_STORY_INDEX:
			return "%s: %s is %s - pay it off with the %s on the line against %s." % [signed_by, story.storyline_name, Storylines.get_heat_label(story.heat).to_lower(), title.title_name, top_name]
	# A stale reign, or a champion in a slump (Ring Psychology notices the slump), is time for a change.
	if title.fan_opinion < 45 or (_booker_sees(booker, "psychology") and champion != null and champion.momentum <= -10):
		return "%s: this reign has gone stale. %s is the one to take it - %s." % [signed_by, top_name, _mid_sentence(String(top["reason"]))]
	if title.fan_opinion >= 70:
		return "%s: the fans are into this reign - keep it going, and build %s as the next challenger (%s)." % [signed_by, top_name, _mid_sentence(String(top["reason"]))]
	return "%s: %s is the top contender (%s). A storyline between them and the champion would make the title match mean more." % [signed_by, top_name, _mid_sentence(String(top["reason"]))]


## The Head Booker's read on a match as it is being built (the Match Builder's "Head Booker Advice"): {"available": bool (someone is
## hired), "booker": their signed label, "notes": [{"text", "tone": "good" / "warn"}]}. `sides` are real names per side; a side may be
## empty (a one-night tournament's undecided side - skipped). Stamina against the booked length (Wrestling Knowledge), one side carrying
## the other and how the styles mesh (Ring Psychology), and hot storylines these wrestlers are in that the match doesn't feed and nothing
## else on `show` does (Creativity).
static func evaluate_match_setup(format: String, stipulation: String, sides: Array, minutes: int, show: Show) -> Dictionary:
	# (Phase 90) The show's own booker when its series has one.
	var booker: StaffMember = get_show_booker(show)
	var result: Dictionary = {"available": booker != null, "booker": get_show_booker_label(show), "notes": [] as Array[Dictionary]}
	if booker == null:
		return result
	var notes: Array[Dictionary] = result["notes"]
	var side_workers: Array = []
	for side in sides:
		var workers: Array[Wrestler] = []
		for wrestler_name in side:
			var w: Wrestler = GameState.get_wrestler_by_name(String(wrestler_name))
			if w != null:
				workers.append(w)
		side_workers.append(workers)
	var everyone: Array[Wrestler] = []
	for workers in side_workers:
		everyone.append_array(workers)
	if everyone.is_empty():
		return result
	var royal: bool = MatchTypes.is_royal(format)

	# Stamina against the length (a crowd match's entrants aren't in there the whole time).
	var iron_man: bool = stipulation == "Iron Man"
	if _booker_sees(booker, "wrestling_knowledge") and not royal and (minutes >= STAMINA_CHECK_MINUTES or iron_man):
		var needed: float = STAMINA_BASE + STAMINA_PER_MINUTE * minutes + (IRON_MAN_STAMINA if iron_man else 0.0)
		var gassed: Array[String] = []
		var weakest: int = 100
		for w in everyone:
			if w.stamina < needed:
				gassed.append(w.wrestler_name)
				weakest = mini(weakest, w.stamina)
		if not gassed.is_empty():
			# How long the weakest of them can really go (in an ordinary match - an Iron Man needs more than they have at any length).
			var sensible: int = maxi(int((weakest - STAMINA_BASE) / STAMINA_PER_MINUTE), 5)
			var fix: String = "book them in an ordinary match instead, or find a workhorse" if iron_man or sensible < STAMINA_CHECK_MINUTES \
				else "keep it to about %d minutes, or pair them with a workhorse" % sensible
			notes.append({"tone": "warn", "text": "%s won't last %d minutes%s - they'll be blown up long before the finish: %s." % [
				MatchTypes.join_names(gassed), minutes, " of an Iron Man match" if iron_man else "", fix]})
		elif minutes >= 20 or iron_man:
			notes.append({"tone": "good", "text": "Everyone in it has the gas tank for %d minutes." % minutes})

	# Ring psychology: one side carrying the other, and how the styles read together (the first worker of each of the first two sides).
	if _booker_sees(booker, "psychology") and not royal and side_workers.size() >= 2 and not (side_workers[0] as Array).is_empty() and not (side_workers[1] as Array).is_empty():
		var a: Wrestler = side_workers[0][0]
		var b: Wrestler = side_workers[1][0]
		var gap: float = MatchEngine.get_performance_rating(a) - MatchEngine.get_performance_rating(b)
		if absf(gap) >= CARRY_GAP:
			var carrier: Wrestler = a if gap > 0.0 else b
			var carried: Wrestler = b if gap > 0.0 else a
			notes.append({"tone": "warn", "text": "%s will have to carry %s: keep it short, or let them be protected by the finish." % [carrier.get_display_name(), carried.get_display_name()]})
		var style_a: String = _best_style(a)
		var style_b: String = _best_style(b)
		var key: String = "%s|%s" % ([style_a, style_b] if style_a < style_b else [style_b, style_a])
		if STYLE_CHEMISTRY.has(key):
			var entry: Array = STYLE_CHEMISTRY[key]
			var reading: String = String(entry[1])
			notes.append({"tone": "good" if int(entry[0]) > 0 else "warn", "text": "Styles: %s%s." % [reading.left(1).to_upper(), reading.substr(1)]})
		elif style_a == style_b:
			notes.append({"tone": "good", "text": "Styles: both are %s specialists - they'll speak the same language in the ring." % style_a.replace("_", "-")})

	# Creativity: a hot storyline these wrestlers are in that this match doesn't feed, and nothing else on the card does either.
	if _booker_sees(booker, "creativity"):
		var fed: Array[Storyline] = Storylines.find_related_sides(sides)
		var on_card: Array[Storyline] = _stories_on_card(show)
		var mentioned: Array[Storyline] = []
		for w in everyone:
			for story in Storylines.get_for_wrestler(w.wrestler_name):
				if mentioned.has(story) or fed.has(story) or on_card.has(story) or Storylines.get_heat_index(story.heat) < HOT_STORY_INDEX:
					continue
				mentioned.append(story)
				var others: Array[String] = []
				for other in story.participants:
					if other != w.wrestler_name:
						others.append(other)
				var who: String = (" - put %s in it, or add a post-match angle" % MatchTypes.join_names(others)) if not others.is_empty() and others.size() <= 2 else " - a post-match angle would tie it in"
				notes.append({"tone": "good", "text": "%s is %s and nothing on this card feeds it%s." % [
					story.storyline_name, Storylines.get_heat_label(story.heat).to_lower(), who]})
		for story in fed:
			if Storylines.get_heat_index(story.heat) >= HOT_STORY_INDEX:
				notes.append({"tone": "good", "text": "This match feeds %s (%s) - the crowd will be invested." % [story.storyline_name, Storylines.get_heat_label(story.heat).to_lower()]})
				break
	return result


## Every active storyline something booked on this show (a match or a segment) already feeds.
static func _stories_on_card(show: Show) -> Array[Storyline]:
	var found: Array[Storyline] = []
	if show == null:
		return found
	for match_data in show.matches:
		if String(match_data.get("result", "")).begins_with("Match cancelled"):
			continue
		for story in Storylines.find_related_sides(match_data["sides"]):
			if not found.has(story):
				found.append(story)
	for segment in show.segments:
		for wrestler_name in segment.get("wrestlers", []):
			for story in Storylines.get_for_wrestler(String(wrestler_name)):
				if not found.has(story):
					found.append(story)
	return found


## The Head Booker's notes on an unrun card, for the event page's Card Warnings (on top of CardFlow.get_warnings): [{"kind", "text"}].
## Ring Psychology: long spectacles back to back, and how to fix a death spot; Wrestling Knowledge: a match that draws better than the
## main event; People Management: top stars left off; Creativity: a hot storyline nobody on the card is in. [] with nobody hired, or an
## empty card.
static func get_card_advice(show: Show) -> Array[Dictionary]:
	var notes: Array[Dictionary] = []
	# (Phase 90) The show's own booker when its series has one.
	var booker: StaffMember = get_show_booker(show)
	if booker == null or show == null or show.is_completed or show.is_cancelled or show.matches.is_empty():
		return notes
	var main: Array[Dictionary] = CardFlow.get_main_card_matches(show)
	if _booker_sees(booker, "psychology"):
		var items: Array[Dictionary] = []
		for item in CardFlow.get_running_order(show):
			if not item["dark"]:
				items.append(item)
		var last_match_place: int = -1
		for i in range(items.size()):
			if items[i]["kind"] == "match":
				last_match_place = i
		for i in range(1, items.size()):
			if items[i]["kind"] != "match" or items[i - 1]["kind"] != "match" or i == last_match_place:
				continue
			var first: Dictionary = items[i - 1]["entry"]
			var second: Dictionary = items[i]["entry"]
			if CardFlow._is_spectacle(first) and CardFlow._is_spectacle(second) and Shows.get_match_minutes(first) >= LONG_SPECTACLE_MINUTES and Shows.get_match_minutes(second) >= LONG_SPECTACLE_MINUTES:
				notes.append({"kind": "pacing", "text": "%s and %s are long spectacles back to back: a promo or a short cool-down match between them would let the crowd breathe." % [
					MatchTypes.describe_match(first), MatchTypes.describe_match(second)]})
				break
		if CardFlow.get_death_spot_risk(show) != "" and main.size() >= 3:
			notes.append({"kind": "death_spot", "text": "Move %s earlier in the night - two spectacles straight before %s will leave nothing for the main event." % [
				MatchTypes.describe_match(main[-3]), MatchTypes.describe_match(main[-1])]})
	if _booker_sees(booker, "wrestling_knowledge") and main.size() >= 3:
		var main_draw: float = _average_popularity(main[-1])
		for i in range(main.size() - 1):
			if _average_popularity(main[i]) >= main_draw + MAIN_EVENT_DRAW_GAP:
				notes.append({"kind": "main_event", "text": "%s draws better than your main event (%s): consider swapping them." % [
					MatchTypes.describe_match(main[i]), MatchTypes.describe_match(main[-1])]})
				break
	var card_names: Array[String] = Market.get_card_names(show)
	if _booker_sees(booker, "people_management") and main.size() >= 3:
		var missing: Array[String] = []
		for w in Market.get_excluded_stars(card_names):
			if Brands.belongs_on(w, show) and MatchTypes.get_ringside_problem(w) == "":
				missing.append(w.wrestler_name)
		if not missing.is_empty():
			notes.append({"kind": "top_stars", "text": "%s %s not on the card - the fans and the locker room expect to see the top stars." % [
				MatchTypes.join_names(missing), "is" if missing.size() == 1 else "are"]})
	if _booker_sees(booker, "creativity"):
		for story in Storylines.get_active():
			if Storylines.get_heat_index(story.heat) < HOT_STORY_INDEX:
				continue
			var anyone: bool = false
			for wrestler_name in story.participants:
				if card_names.has(wrestler_name):
					anyone = true
			if not anyone:
				notes.append({"kind": "storyline", "text": "%s is %s but nobody in it is on this card - a promo or a match would keep it burning." % [
					story.storyline_name, Storylines.get_heat_label(story.heat).to_lower()]})
	return notes


## The average popularity of a match's wrestlers.
static func _average_popularity(match_data: Dictionary) -> float:
	var total: float = 0.0
	var count: int = 0
	for wrestler_name in MatchTypes.get_participants(match_data):
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w != null:
			total += w.popularity
			count += 1
	return total / count if count > 0 else 0.0


## How a department rates, weakest first (see get_department_tier). Player-facing words only - the Staff screen never shows the numbers
## behind a department (booker's intuition, not a spreadsheet).
const DEPARTMENT_TIERS: Array[String] = ["Deficient", "Adequate", "Strong", "Elite"]
## The lowest department strength (_s, 0 to 1) for each tier after Deficient.
const DEPARTMENT_TIER_FLOORS: Array[float] = [0.4, 0.6, 0.8]
## What each department looks after, for describe_effect.
const DEPARTMENT_AREAS: Dictionary = {
	"Road Agent": "how well matches come together",
	"Referee": "consistent, safe officiating",
	"Announcer": "the crowd's reaction",
	"Head Booker": "creative pitches and selling upsets to the locker room",
	"Writer":"storylines, segments and building new stars",
	"Interviewer": "promos and interviews",
	"Production Manager": "how the shows look and feel",
	"Head Trainer": "wrestlers' in-ring development",
	"Promo Coach": "wrestlers' microphone skills",
	"Development Coach": "the academy and young talent",
	"Strength Coach": "conditioning and recovery",
	"Physio": "keeping wrestlers healthy",
	"Talent Relations": "backstage morale",
	"Scout": "finding new talent",
	"Translator": "bridging language barriers",
	"Marketing Manager": "merchandise sales",
	"Accountant": "keeping overheads down",
}


## "Deficient", "Adequate", "Strong" or "Elite" - how good this department is right now (everyone in the role, see _strength_of).
static func get_department_tier(role: String) -> String:
	var strength: float = _s(role)
	var index: int = 0
	for floor_value in DEPARTMENT_TIER_FLOORS:
		if strength >= floor_value:
			index += 1
	return DEPARTMENT_TIERS[index]


## A short plain-English line for the Staff screen: how good this department is and what it looks after - never the figures behind it.
static func describe_effect(role: String) -> String:
	if get_members(role).is_empty():
		return "Nobody in this role"
	if role == "Manager":
		# (Phase 93) A Manager looking after a group counts as busy too.
		var managed: int = 0
		for member in get_members(role):
			if get_manager_client(member.staff_name) != "":
				managed += 1
		return "Managing %d of %d" % [managed, get_members(role).size()]
	var area: String = String(DEPARTMENT_AREAS.get(role, "the promotion"))
	var tier: String = get_department_tier(role)
	var line: String = ""
	match tier:
		"Deficient":
			line = "Deficient - doing little for %s" % area
		"Adequate":
			line = "Adequate - some help with %s" % area
		"Strong":
			line = "Strong - a real boost to %s" % area
		_:
			line = "Elite - a major boost to %s" % area
	if role == "Scout":
		line += " (%s in the pool)" % UITheme.plural(GameState.free_agents.size(), "free agent")
	return line


static func _development_word(strength: float) -> String:
	return ["slow", "steady", "quick", "fast"][clampi(int(strength * 3.99), 0, 3)]


# --- Hiring, renewing, releasing ---------------------------------------------------------

## (Phase 113) REPUTATION AND POACHING. A member of staff's REPUTATION (get_reputation, 0-100) is what the business knows of them: their
## ability, their trophies (REP_PER_TROPHY each, up to REP_TROPHY_MAX) and their years in the business (up to REP_YEARS_MAX). It moves
## their price (get_reputation_factor - x0.9 to x1.2 on what they ask: Contracts.get_staff_ask, and the job market's quotes), and a big
## name (BIG_NAME) won't take a job with a Regional or Independent promotion (Contracts.get_staff_refusal). RIVALS COURT your well-regarded
## people (POACH_MIN_REPUTATION) whose deals are nearly up or who are unhappy (POACH_CHANCE a month - StaffMember.rival_offer, an Inbox
## warning): renew them for at least the rival's money before POACH_DAYS run out, or they leave for it.
const REP_PER_TROPHY: float = 6.0
const REP_TROPHY_MAX: float = 30.0
const REP_YEARS_MAX: float = 20.0
const BIG_NAME: int = 75
const POACH_MIN_REPUTATION: int = 55
const POACH_CHANCE: float = 0.12
const POACH_DAYS: int = 30
const POACH_RAISE: Array[float] = [1.2, 1.45]


static func get_reputation(member: StaffMember) -> int:
	var years: float = 0.0
	for stint in member.career_history:
		years += float(stint.get("years", 0))
	var score: float = member.ability * 0.5 + minf(member.trophies.size() * REP_PER_TROPHY, REP_TROPHY_MAX) + minf(years, REP_YEARS_MAX)
	return clampi(int(round(score)), 0, 100)


static func get_reputation_word(reputation: int) -> String:
	return ["Unknown", "Journeyman", "Respected", "Renowned", "Legendary"][GameState.get_tier_index(reputation)]


## What their name is worth on top of their ability: x0.9 (unknown) to x1.2 (legendary).
static func get_reputation_factor(member: StaffMember) -> float:
	return 0.9 + get_reputation(member) / 100.0 * 0.3


## The 1st of the month (from monthly_update): rival offers that have run out are settled, and rivals court new people.
static func _poaching() -> void:
	var state: StaffState = GameState.staff_state
	var today: int = GameState.get_total_days_elapsed()
	for member in state.staff.duplicate():
		if member.rival_offer.is_empty():
			continue
		if today < int(member.rival_offer["expires_day"]):
			continue
		var offer: Dictionary = member.rival_offer
		member.rival_offer = {}
		if member.salary_per_month >= int(offer["salary"]):
			continue
		_remove(member)
		_note("%s left for %s." % [member.staff_name, offer["rival"]], false)
		var rival: Rival = Rivals.find(String(offer["rival"]))
		if rival != null:
			Rivals.add_log(rival, "Hired %s (%s) from %s." % [member.staff_name, member.role, GameState.promotion.promotion_name])
		Inbox.post("Staff", "%s has left for %s" % [member.staff_name, offer["rival"]],
			"%s (%s) has taken %s's offer of %s a month. You didn't match it." % [member.staff_name, member.role, offer["rival"], UITheme.money(int(offer["salary"]))],
			"res://ui/screens/staff_screen.tscn", "staff_poached:%s" % member.staff_name)
	var rivals: Array[Rival] = Rivals.get_active()
	if rivals.is_empty():
		return
	for member in state.staff:
		if not member.rival_offer.is_empty() or get_reputation(member) < POACH_MIN_REPUTATION:
			continue
		if member.contract_months_remaining > 3 and member.morale >= 40:
			continue
		if randf() >= POACH_CHANCE:
			continue
		var rival: Rival = rivals[randi() % rivals.size()]
		var salary: int = int(round(member.salary_per_month * randf_range(POACH_RAISE[0], POACH_RAISE[1]) / 50.0) * 50.0)
		member.rival_offer = {"rival": rival.rival_name, "salary": salary, "expires_day": today + POACH_DAYS}
		Inbox.post("Staff", "%s is being courted by %s" % [member.staff_name, rival.rival_name],
			"%s has offered your %s, %s, %s a month (you pay %s). Renew their contract for at least that much within %d days, or they'll go." % [
				rival.rival_name, member.role, member.staff_name, UITheme.money(salary), UITheme.money(member.salary_per_month), POACH_DAYS],
			"res://ui/screens/staff_screen.tscn", "staff_courted:%s:%d" % [member.staff_name, today])


## What this person would cost per month at the current tier.
static func quote_salary(ability: int, role: String, tier_name: String) -> int:
	var base: float = float(get_tier(tier_name)["pay"]) * float(ROLE_INFO[role]["salary"])
	var scaled: float = base * (0.4 + pow(ability / 100.0, 2.0) * 1.8)
	return int(round(scaled / 50.0) * 50.0)


## Signs a candidate from the job market on agreed terms (`salary` a month for `months`;
## salary -1 = what they are asking for a year). Returns "" on success, or the reason it
## failed. Costs one month's salary as a signing fee.
static func hire(candidate: StaffMember, salary: int = -1, months: int = CONTRACT_MONTHS) -> String:
	var state: StaffState = GameState.staff_state
	if state.staff.size() >= get_slots():
		return "You have no free staff slots."
	if not state.market.has(candidate):
		return "That candidate is no longer available."
	state.market.erase(candidate)
	if salary >= 0:
		candidate.salary_per_month = salary
	candidate.contract_months_remaining = months
	candidate.morale = 60 + int(candidate.loyalty / 20.0)
	candidate.months_in_role = 0          # everyone is a little rusty at first
	Contracts.change_opinion(candidate, 3)
	state.staff.append(candidate)
	Contracts.on_joined(candidate)
	Finances.record_expense("Staff", candidate.salary_per_month, "Signing fee - %s" % candidate.staff_name)
	_note("%s joined as %s." % [candidate.staff_name, candidate.role], true)
	Career.on_staff_hired(candidate)
	return ""


## Releases a member of staff, paying severance. Anyone they were managing loses their
## manager, the rest of the crew take it personally in proportion to how good the person
## was (see Contracts.get_staff_release_impact), and the person goes back on the job market
## remembering how you treated them.
static func release(member: StaffMember) -> void:
	var state: StaffState = GameState.staff_state
	if not state.staff.has(member):
		return
	var impact: Dictionary = Contracts.get_staff_release_impact(member)
	Finances.record_expense("Staff", int(impact["severance"]), "Severance - %s" % member.staff_name)
	_remove(member)
	Contracts.apply_staff_release_impact(member, impact)
	Relationships.on_staff_released(member)
	_back_to_market(member)
	_note("%s was released." % member.staff_name, false)


## A member of staff QUITS (a failed Backstage Revolt crisis - Boardroom._resign_unhappiest_staff): unlike release(), no severance is paid
## and the crew don't hold it against you - they walked out, you didn't sack them. Wrestlers who were fond of them are a little down to see
## them go. Anyone they managed is on their own again, and they go back on the job market.
static func resign(member: StaffMember) -> void:
	var state: StaffState = GameState.staff_state
	if not state.staff.has(member):
		return
	_remove(member)
	for w in GameState.roster:
		var bond: int = Relationships.get_bond(w, member.staff_name)
		if bond >= Relationships.FRIEND:
			w.morale = maxi(w.morale - 3, 0)
		if bond != 0:
			w.relationships.erase(member.staff_name)
	_back_to_market(member)
	_note("%s resigned." % member.staff_name, false)


## Puts new terms on a member of staff (`salary` a month for `months`; salary -1 = today's
## asking price for a year), and cheers them up a little.
static func renew(member: StaffMember, salary: int = -1, months: int = CONTRACT_MONTHS) -> void:
	var quote: int = salary
	if quote < 0:
		quote = quote_salary(member.ability, member.role, GameState.promotion.tier)
		if member.personality == "Ambitious":
			quote = int(round(quote * 1.10 / 50.0) * 50.0)      # ambitious people ask for more
	member.salary_per_month = quote
	member.contract_months_remaining = months
	member.morale = mini(member.morale + 5, 100)
	Contracts.change_opinion(member, 4)
	_note("%s signed a new contract (%s a month, %s)." % [member.staff_name, UITheme.money(quote), UITheme.plural(months, "month")], true)
	# (Phase 113) Matching a rival's money ends the courting.
	if not member.rival_offer.is_empty() and quote >= int(member.rival_offer["salary"]):
		_note("%s turned down %s to stay." % [member.staff_name, member.rival_offer["rival"]], true)
		member.rival_offer = {}


## A member of staff who has left goes back on the job market with a fresh contract offer.
static func _back_to_market(member: StaffMember) -> void:
	member.contract_months_remaining = CONTRACT_MONTHS
	member.salary_per_month = quote_salary(member.ability, member.role, GameState.promotion.tier)
	member.months_in_role = 0
	GameState.staff_state.market.append(member)


## Retirement: the person leaves for good (there is no staff alumni), and you are told.
static func retire_member(member: StaffMember) -> void:
	if not GameState.staff_state.staff.has(member):
		return
	_remove(member)
	_note("%s retired." % member.staff_name, false)
	Inbox.post("Staff", "%s has retired" % member.staff_name,
		"%s (%s) has retired at %d after a long career. The job is vacant: have a look at the job market for a replacement." % [member.staff_name, member.role, member.age],
		"res://ui/screens/staff_screen.tscn", "staff_retired:%s:%d" % [member.staff_name, member.age])


## The Staff job market gets a retired wrestler who wants a backstage job (see Lifecycle).
## Returns them, or null if the market is full.
static func offer_retired_wrestler(w: Wrestler) -> StaffMember:
	var state: StaffState = GameState.staff_state
	if state == null or state.market.size() >= MARKET_SIZE + 20:
		return null
	var member: StaffMember = make_from_wrestler(w)
	state.market.append(member)
	return member


## The roles a wrestler on your roster can move into (see hire_from_roster).
const INTERNAL_HIRE_ROLES: Array[String] = [
	"Head Trainer", "Strength Coach", "Promo Coach", "Development Coach", "Road Agent", "Manager",
	"Announcer", "Interviewer", "Referee", "Scout", "Talent Relations", "Head Booker",
]


## "" if this wrestler can move from your roster into a backstage job now, or the reason they can't.
static func check_hire_from_roster(w: Wrestler) -> String:
	if GameState.staff_state == null:
		return "No game in progress."
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	if get_staff().size() >= get_slots():
		return "You have no free staff slots."
	for member in get_staff():
		if member.staff_name == w.wrestler_name:
			return "Someone called %s already works for you." % w.wrestler_name
	return ""


## The role a wrestler would suit best backstage (INTERNAL_HIRE_ROLES, see _role_scores).
static func get_best_role_for(w: Wrestler) -> String:
	var scores: Dictionary = _role_scores(w)
	var best: String = INTERNAL_HIRE_ROLES[0]
	for role in INTERNAL_HIRE_ROLES:
		if float(scores[role]) > float(scores[best]):
			best = role
	return best


## Internal hiring: a wrestler on your roster (an active veteran, or one about to retire) hangs
## up their boots and joins the staff in `role` - no signing fee, a 12-month deal at the going
## rate (needs a free slot). They come off the roster the usual way (titles vacated, matches
## cancelled - FreeAgency.remove_from_roster) and go on file as retired, in the Alumni. What
## they keep: their time with the company, their opinion of you and of the promotion, and their
## bonds with the locker room (those are kept on the other wrestlers under their name, which is
## now a staff name - see Relationships). Returns the new member of staff, or null if they can't
## move (see check_hire_from_roster).
static func hire_from_roster(w: Wrestler, role: String) -> StaffMember:
	if check_hire_from_roster(w) != "" or not ROLE_INFO.has(role):
		return null
	var today: int = GameState.get_total_days_elapsed()
	var tenure: int = Contracts.get_tenure_days(w)      # while they are still on the roster
	var member: StaffMember = make_from_wrestler(w, role)

	FreeAgency.remove_from_roster(w, "moved into a backstage job")
	for coach in get_staff():
		coach.assigned_wrestlers.erase(w.wrestler_name)
	w.retired = true
	w.retirement_reason = "Age"
	w.retired_on = GameState.get_date_from_total_days(today)
	w.retired_total_days = today
	w.retire_on_day = -1
	w.is_injured = false
	w.injury_weeks_remaining = 0
	w.employer = ""
	w.contract_weeks_remaining = 0
	if not GameState.alumni.has(w):
		GameState.alumni.append(w)

	member.signed_total_days = today - tenure
	member.morale = 60 + int(member.loyalty / 20.0)
	member.months_in_role = 0          # a new job, even in a familiar building
	GameState.staff_state.staff.append(member)
	_note("%s hung up their boots and joined the staff as %s." % [member.staff_name, role], true)
	Career.on_staff_hired(member)
	return member


const RETIREE_ROLES: Array[String] = [
	"Head Trainer", "Strength Coach", "Promo Coach", "Development Coach", "Road Agent", "Manager",
	"Announcer", "Interviewer", "Referee", "Scout", "Talent Relations",
]


## How well a wrestler would suit each backstage role (roughly 0-100), from what they were good at.
static func _role_scores(w: Wrestler) -> Dictionary:
	var styles: float = (w.brawling + w.technical + w.submission + w.high_flying + w.hardcore + w.powerhouse) / 6.0
	return {
		"Head Trainer": styles,
		"Strength Coach": (w.strength + w.stamina + w.fitness) / 3.0 - 4.0,
		"Promo Coach": (w.charisma + w.mic_skills + w.star_power) / 3.0 - 2.0,
		"Road Agent": (w.vision + w.decisions + w.anticipation + w.selling + w.work_rate) / 5.0,
		"Development Coach": (w.leadership + w.teamwork + w.vision) / 3.0 - 4.0,
		"Manager": (w.charisma + w.mic_skills + w.leadership) / 3.0 - 3.0,
		"Announcer": (w.mic_skills + w.charisma) / 2.0 - 6.0,
		"Interviewer": w.mic_skills - 8.0,
		"Referee": (w.decisions + w.concentration + w.fitness) / 3.0 - 12.0,
		"Scout": (w.vision + w.decisions) / 2.0 - 12.0,
		"Talent Relations": (w.leadership + w.teamwork + w.composure) / 3.0 - 8.0,
		"Head Booker": (w.vision + w.decisions + w.selling + w.leadership) / 4.0 - 8.0,
	}


## A retired wrestler as a member of staff. The role that suits them is picked from what
## they were good at (a technical wizard makes a Head Trainer, a great talker an Interviewer
## or Manager...), with some luck - or is `role`, if given (see hire_from_roster); a coach
## knows the styles they mastered.
static func make_from_wrestler(w: Wrestler, role: String = "") -> StaffMember:
	var scores: Dictionary = _role_scores(w)
	if role == "":
		var ranked: Array = RETIREE_ROLES.duplicate()
		ranked.sort_custom(func(a: String, b: String) -> bool: return float(scores[a]) > float(scores[b]))
		var pick: float = randf()
		role = ranked[0] if pick < 0.55 else (ranked[1] if pick < 0.85 else ranked[2])

	var member := StaffMember.new()
	member.role = role
	member.staff_name = w.wrestler_name
	member.age = w.age
	member.birth_month = w.birth_month
	member.nationality = w.nationality
	member.languages = Languages.get_languages(w).duplicate()
	member.former_wrestler = true
	if not w.title_reigns.is_empty():
		member.career_note = "Former champion"
	elif w.popularity >= 60:
		member.career_note = "Former star"
	else:
		member.career_note = "Veteran of %s" % UITheme.plural(w.career_matches, "match")

	var target: int = clampi(int(round(float(scores.get(role, 40.0)) * 0.85 + (w.popularity - 40) * 0.2)) + randi_range(-4, 4), 25, 92)
	member.attributes = _generate_profile(role, target)
	if role == "Head Trainer" or role == "Development Coach" or role == "Strength Coach":
		for style in MatchEngine.STYLES:
			member.attributes[style] = clampi(int(round(0.6 * int(w.get(style)) + 0.4 * int(member.attributes.get(style, 30)))), 5, 95)
	member.attributes["wrestling_knowledge"] = clampi(int(member.attributes.get("wrestling_knowledge", 30)) + mini(int(w.career_matches / 30.0), 15), 1, 95)
	member.ability = clampi(compute_ability(role, member.attributes), 15, 98)
	member.personality = StaffProfile.random_personality()
	member.loyalty = clampi(30 + int(w.opinion_of_you / 2.0) + randi_range(-10, 10), 10, 95)
	member.morale = 60
	member.opinion_of_you = w.opinion_of_you
	member.company_opinion = w.company_opinion
	member.contract_months_remaining = CONTRACT_MONTHS
	member.salary_per_month = quote_salary(member.ability, role, GameState.promotion.tier)
	if role == "Head Trainer" or role == "Development Coach":
		member.specialty = StaffProfile.get_best_style(member)
	# (Phase 62) Their history is their wrestling career, their trophies its championships.
	member.history_ready = true
	member.career_history = [{"promotion": "The ring", "role": "Wrestler", "years": maxi(w.age - 20, 1)}] as Array[Dictionary]
	for reign in w.title_reigns:
		if not member.trophies.has("Champion: %s" % reign.title_name):
			member.trophies.append("Champion: %s" % reign.title_name)
	return member


static func get_severance(member: StaffMember) -> int:
	return member.salary_per_month * mini(SEVERANCE_MONTHS, maxi(member.contract_months_remaining, 1))


# --- Things that happen -------------------------------------------------------------------

## Every Monday: staff mood, wrestler training and ageing.
static func weekly_update() -> void:
	var state: StaffState = GameState.staff_state
	if state == null:
		return

	# Mood settles towards each person's own baseline, and drops when the
	# promotion can't pay its bills.
	var in_the_red: bool = GameState.finances != null and GameState.finances.balance < 0
	for member in state.staff:
		var baseline: int = 40 + int(member.loyalty * 0.4)
		if member.personality == "Laid-back":
			baseline += 8
		if member.morale > baseline:
			member.morale -= 1
		elif member.morale < baseline:
			member.morale += 1
		if in_the_red:
			# Determined people take bad times better, and Professionals hardly notice.
			var penalty: float = 2.0 * (1.0 - 0.4 * StaffProfile.get_attr(member, "determination", 0) / 100.0)
			if member.personality == "Professional":
				penalty *= 0.5
			member.morale = maxi(member.morale - int(penalty) - (1 if randf() < penalty - int(penalty) else 0), 0)
		if member.personality == "Volatile":
			member.morale = clampi(member.morale + randi_range(-3, 3), 0, 100)
	_prune_assignments()
	_train_roster()


## Every 1st of the month: salaries are paid, contracts run down (renewing or
## ending), and the job market turns over.
static func monthly_update() -> void:
	var state: StaffState = GameState.staff_state
	if state == null:
		return

	if not state.staff.is_empty():
		Finances.record_expense("Staff", get_monthly_payroll(), "Staff salaries")

	# Iterate a copy: members may be removed as we go.
	for member in state.staff.duplicate():
		member.months_in_role += 1
		member.contract_months_remaining -= 1
		if member.contract_months_remaining > 0:
			continue
		# The deal is over. Nobody is re-signed for you: renew them before this happens.
		# (A happy person leaves on good terms, an unhappy one sourly. Loyal people are
		# content more easily.)
		var happy: bool = member.morale >= (35 if member.personality == "Loyal" else 50)
		_remove(member)
		Contracts.change_opinion(member, 5 if happy else -8)
		_back_to_market(member)
		_note("%s has left - their contract ended%s." % [member.staff_name, "" if happy else " and they were unhappy here"], happy)
		Inbox.post("Staff", "%s has left" % member.staff_name,
			"%s (%s) has left: their contract ran out and it wasn't renewed. You can still try to hire them again from the job market." % [member.staff_name, member.role],
			"res://ui/screens/staff_screen.tscn", "staff_left:%s:%d" % [member.staff_name, GameState.current_year * 12 + GameState.current_month])

	# (Phase 113) Rivals court your best people.
	_poaching()
	# (2026-10-11) Paying for more staff than the workload needs.
	_check_overstaffing()

	# One-on-one coaching brings coach and wrestler closer, up to close friends. (Staff bonds
	# live only on the wrestler's side - see Relationships - so they are stored directly.)
	_prune_assignments()
	for member in state.staff:
		for wrestler_name in member.assigned_wrestlers:
			var w: Wrestler = _find_on_roster(wrestler_name)
			var bond: int = Relationships.get_bond(w, member.staff_name)
			if w != null and bond < Relationships.CLOSE:
				Relationships._store(w, member.staff_name, mini(bond + ONE_ON_ONE_BOND, Relationships.CLOSE), "one-on-one coaching")

	# The job market: a few move on, new faces arrive.
	var tier_name: String = GameState.promotion.tier
	var mean: int = int(get_tier(tier_name)["mean"]) + int(round((GameState.boardroom.confidence["board"] - 50) * 0.2))
	for i in range(MARKET_TURNOVER):
		if not state.market.is_empty():
			state.market.remove_at(randi() % state.market.size())
	var used_names: Array[String] = _all_names(state)
	_refill_market(state, tier_name, mean, used_names)


# --- Internals -----------------------------------------------------------------------------

static func _tier() -> Dictionary:
	return get_tier(GameState.promotion.tier)


static func _all_names(state: StaffState) -> Array[String]:
	var names: Array[String] = []
	for member in state.staff:
		names.append(member.staff_name)
	for member in state.market:
		names.append(member.staff_name)
	return names


## Tops the market up to MARKET_SIZE, making sure every role has at least one candidate.
static func _refill_market(state: StaffState, tier_name: String, mean: int, used_names: Array[String]) -> void:
	for role in ROLE_NAMES:
		var has_role: bool = false
		for candidate in state.market:
			if candidate.role == role:
				has_role = true
		if not has_role:
			state.market.append(_make_member(role, tier_name, mean, used_names))
	while state.market.size() < MARKET_SIZE:
		state.market.append(_make_member(ROLE_NAMES[randi() % ROLE_NAMES.size()], tier_name, mean, used_names))


## `wide`: a job-market candidate (any standard - see MARKET_SPREAD); false for the crew a new game starts with, who are close to the
## tier's usual standard.
static func _make_member(role: String, tier_name: String, mean: int, used_names: Array[String], wide: bool = true) -> StaffMember:
	var member := StaffMember.new()
	member.role = role

	# (2026-10-11) A name and the nationality it belongs to from the wrestlers' name banks (Staff's own 30 x 30 names would run out across
	# hundreds of candidates, and the nationality used to be drawn separately from the name).
	var identity: Dictionary = NamePool.get_random_identity("Female" if randf() < 0.3 else "Male")
	var attempts: int = 0
	while used_names.has(String(identity["name"])) and attempts < 50:
		identity = NamePool.get_random_identity("Female" if randf() < 0.3 else "Male")
		attempts += 1
	used_names.append(String(identity["name"]))
	member.staff_name = String(identity["name"])

	member.age = randi_range(28, 64)
	member.birth_month = randi_range(1, 12)
	member.opinion_of_you = randi_range(42, 58)
	member.company_opinion = randi_range(42, 58)
	member.nationality = String(identity["nationality"])
	# Mostly around the tier's typical ability, some anyone at all (see MARKET_SPREAD) - and then a full profile of attributes, from which
	# their real ability is worked out.
	var target: int
	if not wide:
		target = clampi(mean + randi_range(-14, 14) + randi_range(-8, 8), 15, 98)
	elif randf() < MARKET_WILDCARD:
		target = randi_range(MARKET_WILD_MIN, MARKET_WILD_MAX)
	else:
		target = clampi(int(round(randfn(float(mean), MARKET_SPREAD))), 15, 98)
	member.attributes = _generate_profile(role, target)
	member.ability = clampi(compute_ability(role, member.attributes), 15, 98)
	member.personality = StaffProfile.random_personality()
	member.loyalty = randi_range(30, 80)
	member.morale = 55 + int(member.loyalty / 10.0)
	member.contract_months_remaining = CONTRACT_MONTHS
	member.salary_per_month = quote_salary(member.ability, role, tier_name)
	if role == "Head Trainer" or role == "Development Coach":
		member.specialty = StaffProfile.get_best_style(member)
	Languages.ensure(member)
	ensure_history(member)
	# (Phase 113) A name costs more.
	member.salary_per_month = int(round(member.salary_per_month * get_reputation_factor(member) / 50.0) * 50.0)
	return member


# --- Staff history and reputation (phase 62) ------------------------------------------------------------
##
## Every member of staff has a CAREER HISTORY (the promotions they worked for before you, from Lifecycle.RIVALS and the rival names, a
## few years each - more stints the older they are) and TROPHIES (achievements - the better they are, the more they have: ABILITY_TROPHIES
## by role, one per 20 points of ability above 40, at random). A former wrestler's history starts with their wrestling career. While with
## you they earn more (award_trophy): a Classic storyline credits the Head Booker and the Writers (Storylines.conclude -> record_classic).

const ROLE_TROPHIES: Dictionary = {
	"Head Booker": ["Booker of the Year", "Built a Classic Storyline", "Sold-Out Flagship Event"],
	"Writer": ["Storyline of the Year", "Wrote a Classic Feud"],
	"Head Trainer": ["Trained a World Champion", "Rookie of the Year Coach"],
	"Development Coach": ["Produced a Future Champion", "Academy of the Year"],
	"Strength Coach": ["Injury-Free Season", "Conditioning Programme of the Year"],
	"Promo Coach": ["Promo of the Year Coach"],
	"Physio": ["Fastest Recoveries in the Business"],
	"Road Agent": ["Match of the Year Producer"],
	"Referee": ["Referee of the Year"],
	"Announcer": ["Commentary Team of the Year"],
	"Interviewer": ["Interview of the Year"],
	"Production Manager": ["Best Production Values"],
	"Scout": ["Discovered a Future Star"],
	"Talent Relations": ["Happiest Locker Room"],
	"Manager": ["Manager of the Year"],
}
const DEFAULT_TROPHY: String = "Industry Award"


## Gives a member without a history (new, or from a save before phase 62) their past promotions and trophies.
static func ensure_history(member: StaffMember) -> void:
	if member.history_ready:
		return
	member.history_ready = true
	var promotions: Array[String] = Lifecycle.RIVALS.duplicate()
	for rival in GameState.rivals:
		if not promotions.has(rival.rival_name):
			promotions.append(rival.rival_name)
	if GameState.promotion != null:
		promotions.erase(GameState.promotion.promotion_name)
	promotions.shuffle()
	if member.former_wrestler:
		member.career_history.append({"promotion": "The ring", "role": "Wrestler", "years": randi_range(8, 20)})
	var stints: int = clampi(int((member.age - 26) / 9.0) + randi_range(0, 1), 0, 4)
	for i in range(mini(stints, promotions.size())):
		member.career_history.append({"promotion": promotions[i], "role": member.role, "years": randi_range(1, 6)})
	var options: Array = ROLE_TROPHIES.get(member.role, [DEFAULT_TROPHY])
	var year: int = GameState.current_year if GameState.current_year > 0 else GameState.EPOCH_YEAR
	for i in range(maxi(int((member.ability - 40) / 20.0), 0)):
		if member.career_history.is_empty():
			break
		var stint: Dictionary = member.career_history[randi() % member.career_history.size()]
		member.trophies.append("%s (%s, %d)" % [options[randi() % options.size()], stint["promotion"], year - randi_range(1, 12)])


## A trophy won with you ("Built a Classic Storyline: X (2027)").
static func award_trophy(member: StaffMember, text: String) -> void:
	ensure_history(member)
	member.trophies.append("%s (%d)" % [text, GameState.current_year])
	_note("%s earned a mention: %s." % [member.staff_name, text], true)


## A Classic storyline: the Head Booker and the Writers share the credit.
static func record_classic(story_name: String) -> void:
	for role in ["Head Booker", "Writer"]:
		for member in get_members(role):
			award_trophy(member, "%s: %s" % ["Built a Classic Storyline" if role == "Head Booker" else "Wrote a Classic Storyline", story_name])


## "Worked at A (3 years, Head Trainer), B (2 years)" - their history in one line ("" if none).
static func describe_history(member: StaffMember) -> String:
	ensure_history(member)
	var parts: Array[String] = []
	for stint in member.career_history:
		parts.append("%s (%s, %s)" % [stint["promotion"], UITheme.plural(int(stint["years"]), "year"), stint["role"]])
	return ", ".join(PackedStringArray(parts))


static func _remove(member: StaffMember) -> void:
	GameState.staff_state.staff.erase(member)
	member.assigned_wrestlers.clear()
	# Whoever this person was managing is on their own again - (phase 93) a group too.
	for w in GameState.roster:
		if w.manager_name == member.staff_name:
			w.manager_name = ""
	for group in GameState.factions:
		if group.manager == member.staff_name:
			group.manager = ""


static func _note(text: String, good: bool) -> void:
	var state: StaffState = GameState.staff_state
	state.log.append({
		"date": GameState.get_date_from_total_days(GameState.get_total_days_elapsed()),
		"text": text,
		"good": good,
	})
	while state.log.size() > LOG_LENGTH:
		state.log.pop_front()


## The coaches' weekly work. Each coaching department gives every healthy wrestler a
## chance to improve one attribute in its area:
## - Head Trainer: in-ring style stats - the styles this trainer knows best are the
##   likeliest to be picked - only while overall ability is below potential, or
##   ring-psychology attributes.
## - Strength Coach: physical attributes.
## - Promo Coach: charisma, mic skills, star power, flair, leadership.
## The chance is (0.004 + 0.045 x that department's strength), higher for the young
## (under 25 x1.4 ... 35+ x0.15) and for the determined, and then scaled by:
## - the coach's fit with the wrestler's age (Working with Youngsters / Veterans: x0.75 to x1.25),
## - how motivating the coaches are (x0.9 to x1.1),
## - a Development Coach's help for young wrestlers who still have room to grow (up to x1.3),
## - the wrestler's own Training focus and intensity (see Training),
## - x1.5 on a roll whose coach has the wrestler one-on-one (get_one_on_one_multiplier: a Head
##   Trainer or Development Coach the ring-skill/psychology roll, a Strength Coach the physical
##   one, a Promo Coach the character one).
## With no coach in an area, wrestlers there almost never improve. (Getting older is
## handled by Aging: a good Head Trainer or Strength Coach slows the decline.)
static func _train_roster() -> void:
	var trainer_strength: float = _s("Head Trainer")
	var strength_coach: float = _s("Strength Coach")
	var promo_coach: float = _s("Promo Coach")
	# (Phase 70) A backstage work-to-rule (Boardroom's "staff" crisis): the coaches do the bare minimum.
	var motivation: float = get_motivation_factor() * Boardroom.get_training_multiplier()
	var youth_boost: float = get_youth_boost()

	for w in GameState.roster:
		# Injured, resting or worn-out wrestlers don't train (see Training).
		if not Training.can_train(w):
			continue

		var age_factor: float = 1.4 if w.age < 25 else (1.0 if w.age < 30 else (0.5 if w.age < 35 else 0.15))
		var drive: float = (0.6 + w.determination / 100.0 * 0.8) * motivation
		# How hard they train, and what they are pointed at (see Training).
		# (Phase 75: ...and what the training facility lets them do - Training.get_facility_roll_multiplier.)
		var effort: float = age_factor * drive * Training.get_chance_multiplier(w) * Training.get_facility_roll_multiplier()
		# A Development Coach brings on the young and unfinished.
		if w.age < 25 and Training.get_potential_gap(w) >= 5.0:
			effort *= youth_boost
		# A veteran's mentoring makes every session count for more (see Mentorship) - and teaches ring psychology on its own account.
		effort *= Mentorship.get_training_bonus(w)
		if randf() < Mentorship.get_psychology_chance(w):
			_improve(w, RING_PSYCHOLOGY[randi() % RING_PSYCHOLOGY.size()], true)

		# (Phase 58) A drill makes its tracks' rolls a little likelier and points most of them at its attributes - see Training.pick_drill_stat.
		if randf() < (0.004 + 0.045 * trainer_strength) * effort * Training.get_track_multiplier(w, "head") * Training.get_drill_multiplier(w, "head") * get_age_fit("Head Trainer", w) * get_one_on_one_multiplier(w, "head"):
			var stat: String = Training.pick_drill_stat(w, "head", _pick_trainer_stat(w))
			# A trainer is worse at developing a style they don't know well.
			var accepted: bool = true
			if MatchEngine.STYLES.has(stat):
				accepted = randf() < minf(0.6 + 0.8 * get_style_level("Head Trainer", stat) / 100.0, 1.0)
			if accepted:
				_improve(w, stat, true)
		if randf() < (0.004 + 0.045 * strength_coach) * effort * Training.get_track_multiplier(w, "physical") * Training.get_drill_multiplier(w, "physical") * get_age_fit("Strength Coach", w) * get_one_on_one_multiplier(w, "physical"):
			_improve(w, Training.pick_drill_stat(w, "physical", PHYSICAL_ATTRIBUTES[randi() % PHYSICAL_ATTRIBUTES.size()]), false)
		if randf() < (0.004 + 0.045 * promo_coach) * effort * Training.get_track_multiplier(w, "character") * Training.get_drill_multiplier(w, "character") * get_age_fit("Promo Coach", w) * get_one_on_one_multiplier(w, "character"):
			_improve(w, Training.pick_drill_stat(w, "character", CHARACTER_ATTRIBUTES[randi() % CHARACTER_ATTRIBUTES.size()]), true)


## +1 to an attribute (max 100). Noteworthy gains go in the news feed.
static func _improve(w: Wrestler, stat: String, log_it: bool) -> void:
	if stat == "" or int(w.get(stat)) >= 100:
		return
	# (After phase 100) A build that works against the attribute makes the gain harder to land (Physique.get_gain_chance).
	var chance: float = Physique.get_gain_chance(w, stat)
	if chance < 1.0 and randf() >= chance:
		return
	w.set(stat, int(w.get(stat)) + 1)
	w.gains_this_month += 1
	if log_it:
		_note("%s improved their %s." % [w.wrestler_name, stat.replace("_", " ")], true)


## A style stat (the styles the Head Trainer knows best are likeliest) or, half the
## time - and always once the wrestler has hit their potential - a ring-psychology
## attribute (or always one kind if the wrestler's Training focus says so).
static func _pick_trainer_stat(w: Wrestler) -> String:
	var below_potential: bool = w.get_overall_rating() < w.potential_rating
	# A wrestler on a Ring Skill / Ring Psychology focus is always pointed at that
	# (a style needs room below potential; otherwise it falls back to psychology).
	var mode: String = Training.get_head_mode(w)
	var wants_style: bool = randf() < 0.5 if mode == "" else mode == "skill"
	if below_potential and wants_style:
		return pick_style(["Head Trainer"])
	return RING_PSYCHOLOGY[randi() % RING_PSYCHOLOGY.size()]