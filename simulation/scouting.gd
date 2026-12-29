extends RefCounted
class_name Scouting

## SCOUTING NOTES for the academy - pure logic, no UI. What a scout writes about a young wrestler (a prospect you could sign, or a trainee):
## their ceiling, how finished they are, what stands out, what needs work, and (only from a good scout) hidden things like being injury-prone.
## How many notes you get, and how much they say, depends on your Scouts (Staff.get_scouting_strength / get_judging): with none you get
## a couple of vague lines. Each month, with a Scout on staff, the best prospect on offer is written up in your inbox (monthly_update).
## SCOUTING TERRITORIES (phase 27): a Scout assigned to a territory (StaffMember.scout_region) biases the free-agent pool and files a
## bimonthly report on free agents from their patch - see the section below.
## FOG OF WAR (phase 42): with the fog on, unsigned talent's ratings and attributes are hidden or banded by how much your scouts
## know about them - see the last section.

const STANDOUT: Dictionary = {
	"brawling": "A natural brawler", "technical": "Technically gifted", "submission": "A born submission specialist",
	"high_flying": "Spectacular in the air", "hardcore": "Fearless and hardcore", "powerhouse": "Built like a powerhouse",
	"strength": "Freakishly strong", "stamina": "Never seems to tire", "fitness": "In remarkable shape", "speed": "Lightning quick",
	"agility": "Remarkably agile", "resilience": "Takes punishment like a veteran", "charisma": "The crowd notices them the moment they walk out",
	"mic_skills": "A natural on the mic", "star_power": "Has real star quality", "determination": "Relentlessly driven",
	"work_rate": "Works hard in the ring", "selling": "An excellent seller", "vision": "Reads a match well", "teamwork": "A real team player",
}
const WEAK: Dictionary = {
	"stamina": "Gasses out quickly", "strength": "Needs to get a lot stronger", "mic_skills": "Struggles on the mic", "charisma": "Not much presence yet",
	"technical": "Raw technically", "fitness": "Needs conditioning", "selling": "Poor at selling", "speed": "Slow around the ring",
	"determination": "Doesn't seem to want it enough", "work_rate": "Lazy in the ring",
}
const STANDOUT_LEVEL: int = 68
const WEAK_LEVEL: int = 30
const BASE_NOTES: int = 2


## How many notes the current scouts can write.
static func get_note_count() -> int:
	return BASE_NOTES + int(round(Staff.get_scouting_strength() * 3.0))


## What the scouts say about a wrestler, most important first. `is_prospect`: a prospect's ability and potential are only estimates
## (Development.estimate_*); a trainee you have signed is known exactly. `limit` overrides how many notes to return (-1: what the scouts can manage).
static func get_notes(w: Wrestler, is_prospect: bool = true, limit: int = -1) -> Array[String]:
	var notes: Array[String] = []
	var strength: float = Staff.get_scouting_strength()
	var judging: float = Staff.get_judging("judging_ability")
	var potential: float = float(Development.estimate_potential(w)) if is_prospect else w.potential_rating
	var ability: float = float(Development.estimate_ability(w)) if is_prospect else w.get_overall_rating()

	# 1. The ceiling.
	if potential >= 80.0:
		notes.append("Could become a top star.")
	elif potential >= 65.0:
		notes.append("An upper-card ceiling.")
	elif potential >= 50.0:
		notes.append("A solid midcard hand at best.")
	else:
		notes.append("Likely a depth wrestler.")

	# 2. How finished they are.
	if ability >= potential * 0.9:
		notes.append("Close to the finished article: not much more to learn.")
	elif ability < potential * 0.5:
		notes.append("Very raw: plenty of development ahead.")

	# 3. What stands out, and what needs work (a scout has to be able to tell).
	if strength >= 0.15:
		var best_stat: String = ""
		var best_value: int = 0
		for stat in STANDOUT:
			var value: int = int(w.get(stat))
			if value > best_value:
				best_value = value
				best_stat = stat
		if best_value >= STANDOUT_LEVEL:
			notes.append("%s." % STANDOUT[best_stat])
		var worst_stat: String = ""
		var worst_value: int = 101
		for stat in WEAK:
			var value: int = int(w.get(stat))
			if value < worst_value:
				worst_value = value
				worst_stat = stat
		if worst_value <= WEAK_LEVEL + int((1.0 - strength) * 8.0):
			notes.append("%s." % WEAK[worst_stat])

	# 4. Things only a good scout picks up.
	if judging >= 0.4 and w.injury_proneness >= 65:
		notes.append("Injury-prone: needs careful handling.")
	if strength >= 0.5:
		var dream: String = Gimmicks.get_dream(w)
		if dream != "None":
			notes.append("Would suit a %s character." % dream)
	if w.age >= 27:
		notes.append("Older than most prospects: less time to grow.")
	elif w.age <= 19:
		notes.append("Very young: a long career ahead.")
	if Families.has_relatives(w):
		notes.append("Comes from a wrestling family.")
	if is_prospect == false:
		notes.append("%s." % Development.get_readiness(w))

	var wanted: int = get_note_count() if limit < 0 else limit
	if notes.size() > wanted:
		notes.resize(wanted)
	return notes


## The best prospect on offer (by the scouts' view of their potential), or null.
static func get_top_prospect() -> Wrestler:
	var best: Wrestler = null
	for w in GameState.prospects:
		if best == null or Development.estimate_potential(w) > Development.estimate_potential(best):
			best = w
	return best


## Every 1st of the month: a scout writes up the best prospect on offer.
static func monthly_update() -> void:
	if Staff.get_members("Scout").is_empty() or GameState.prospects.is_empty():
		return
	var top: Wrestler = get_top_prospect()
	var notes: Array[String] = get_notes(top, true)
	Inbox.post("Talent", "Scouting report: %s" % top.wrestler_name,
		"Your scouts have been watching the academy prospects. The one they like best this month is %s (age %d). %s" % [top.wrestler_name, top.age, " ".join(notes)],
		"res://ui/screens/development_screen.tscn", "scout:%s:%d" % [top.wrestler_name, GameState.current_month + GameState.current_year * 12], "Scout")


# --- Scouting territories (phase 27) -------------------------------------------------------------
##
## A Scout can be assigned to one TERRITORY - a part of the wrestling world, the same four
## demographic banks NamePool draws names from (StaffMember.scout_region). A territory scout
## biases who turns up in the free-agent pool towards their patch (FreeAgency._pick_territory_bias,
## Staff.get_territory_strength) and, every other month, writes up the 2-3 best free agents
## spotted there (territory_monthly_update) - a second, narrower report alongside the academy one above.

const TERRITORY_LABELS: Dictionary = {
	"anglo": "North America, UK & Australia", "latino": "Latin America", "japanese": "Japan", "german": "Europe",
}


static func get_territory_label(region: String) -> String:
	return String(TERRITORY_LABELS.get(region, region))


## Free agents from this territory (their nationality maps to the bank - see NamePool), the
## scouts' best guess at potential first.
static func get_territory_prospects(region: String) -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for w in GameState.free_agents:
		if NamePool.get_pool_for_nationality(w.nationality) == region:
			found.append(w)
	found.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return FreeAgency.estimate_potential(a) > FreeAgency.estimate_potential(b))
	return found


## Every other month: each covered territory's scout writes up the best 2-3 free agents they've
## spotted there.
static func territory_monthly_update() -> void:
	if GameState.current_month % 2 != 0:
		return
	for region in Staff.get_covered_territories():
		var found: Array[Wrestler] = get_territory_prospects(region)
		if found.is_empty():
			continue
		var count: int = mini(found.size(), 3)
		var lines: Array[String] = []
		for i in range(count):
			var w: Wrestler = found[i]
			var notes: Array[String] = get_notes(w, true, 2)
			lines.append("- %s (age %d, %s): %s" % [w.wrestler_name, w.age, w.nationality, " ".join(notes)])
		Inbox.post("Talent", "Scouting report from %s" % get_territory_label(region),
			"Your scout covering %s has been busy. Here's who's worth a look right now:\n%s" % [get_territory_label(region), "\n".join(lines)],
			"res://ui/screens/free_agency_screen.tscn", "territory:%s:%d" % [region, GameState.current_year * 12 + GameState.current_month], "Scout")


## (Phase 95) The scouting territory that covers a Market territory (Market.REGIONS "scout"; "" = no scouting network reaches it yet).
static func get_territory_for_market(market_region: String) -> String:
	return String(Market.REGIONS.get(market_region, {}).get("scout", ""))


## (Phase 95) Scouts on staff with no territory yet - the ones the world map's "Deploy Scout..." can send.
static func get_unassigned_scouts() -> Array[StaffMember]:
	var found: Array[StaffMember] = []
	for member in Staff.get_members("Scout"):
		if member.scout_region == "":
			found.append(member)
	return found


## (Phase 95) Sends `member` to cover the scouting territory that reaches `market_region` (the same as setting it on their profile).
## Returns the territory's label, or "" if no scouting network reaches there.
static func deploy_to_market(member: StaffMember, market_region: String) -> String:
	var territory: String = get_territory_for_market(market_region)
	if territory == "" or member == null:
		return ""
	member.scout_region = territory
	return get_territory_label(territory)


# --- Fog of war (phase 42) -----------------------------------------------------------------------
##
## With the fog on (PlayerProfile.fog_of_war), what the player sees of an UNSIGNED wrestler depends on KNOWLEDGE, 0-100 by name
## (PlayerProfile.scouting_knowledge): "???" at first, then a star band that narrows as knowledge grows, then the exact figure.
## Knowledge comes from:
##  - a territory scout: a free agent from a covered territory (Staff.get_covered_territories) starts at PASSIVE_KNOWLEDGE;
##  - a tryout: booking one adds TRYOUT_KNOWLEDGE at once (on_tryout_booked);
##  - an assigned Scout (assign_scout): WEEKLY_MIN..WEEKLY_MAX a week until they know everything. The weeks are counted when the
##    knowledge is next read (_settle_assignment), so no weekly hook is needed; the gain for each week is fixed by a hash, so reading
##    early or late gives the same answer.
## Your own roster is always known exactly.

const MAX_KNOWLEDGE: int = 100
const PASSIVE_KNOWLEDGE: int = 25
const TRYOUT_KNOWLEDGE: int = 40
const WEEKLY_MIN: int = 15
const WEEKLY_MAX: int = 25
## Ability / potential: "???" below BAND_MIN, a star band up to EXACT_MIN, exact from there.
const BAND_MIN: int = 25
const EXACT_MIN: int = 85
## Style and character attributes: "???" below STYLE_BAND_MIN, a range up to STYLE_EXACT_MIN, exact from there.
const STYLE_BAND_MIN: int = 35
const STYLE_EXACT_MIN: int = 75
## How wide a band is: (MAX_KNOWLEDGE - knowledge) * this, in rating points either side, narrowed by a good scout's judging.
const BAND_WIDTH: float = 0.3
const UNKNOWN: String = "???"


## Is the fog on for this game? Off only when there is a player who switched it off.
static func is_fog_active() -> bool:
	if GameState.player != null and not GameState.player.fog_of_war:
		return false
	return true


## What the scouts know about this wrestler, 0-100 (see the section comment).
static func get_knowledge(w: Wrestler) -> int:
	if w == null:
		return 0
	# (After phase 99) Your own - and anyone who has worked for you, or whose career is over and on the record - are known exactly.
	if GameState.roster.has(w) or w.ever_yours or w.retired:
		return MAX_KNOWLEDGE
	_settle_assignment(w)
	var known: int = 0
	if GameState.player != null:
		known = int(GameState.player.scouting_knowledge.get(w.wrestler_name, 0))
	if Staff.get_covered_territories().has(NamePool.get_pool_for_nationality(w.nationality)):
		known = maxi(known, PASSIVE_KNOWLEDGE)
	return clampi(known, 0, MAX_KNOWLEDGE)


static func add_knowledge(w: Wrestler, amount: int) -> void:
	if w == null or GameState.player == null:
		return
	GameState.player.scouting_knowledge[w.wrestler_name] = clampi(get_knowledge(w) + amount, 0, MAX_KNOWLEDGE)


## A tryout has been booked: the scouts get a good look at them.
static func on_tryout_booked(w: Wrestler) -> void:
	add_knowledge(w, TRYOUT_KNOWLEDGE)


## "None", "Rumoured", "Scouted" or "Verified".
static func get_depth_label(knowledge: int) -> String:
	if knowledge < BAND_MIN:
		return "None"
	if knowledge < 55:
		return "Rumoured"
	if knowledge < EXACT_MIN:
		return "Scouted"
	return "Verified"


# Scout assignments.

## The Scout working on this wrestler ("" if none).
static func get_assigned_scout(w: Wrestler) -> String:
	if w == null or GameState.player == null:
		return ""
	_settle_assignment(w)
	var job: Dictionary = GameState.player.scout_assignments.get(w.wrestler_name, {})
	return String(job.get("scout", ""))


## A Scout on staff who isn't working on anyone, or null.
static func get_free_scout() -> StaffMember:
	var busy: Array[String] = []
	if GameState.player != null:
		# Settle every job first: finished ones, and ones for wrestlers who have since signed somewhere, free their Scout.
		for wrestler_name in GameState.player.scout_assignments.keys():
			var w: Wrestler = _find_free_agent(String(wrestler_name))
			if w != null:
				_settle_assignment(w)
			else:
				GameState.player.scout_assignments.erase(wrestler_name)
		for job in GameState.player.scout_assignments.values():
			busy.append(String(job["scout"]))
	for scout in Staff.get_members("Scout"):
		if not busy.has(scout.staff_name):
			return scout
	return null


## Why a Scout can't be put on this wrestler right now ("" if one can).
static func get_assign_problem(w: Wrestler) -> String:
	if GameState.player == null:
		return "No game in progress."
	if get_knowledge(w) >= MAX_KNOWLEDGE:
		return "Your scouts already know everything about them."
	if get_assigned_scout(w) != "":
		return "%s is already on it." % get_assigned_scout(w)
	if Staff.get_members("Scout").is_empty():
		return "You have no Scouts on staff - hire one in Staff."
	if get_free_scout() == null:
		return "All your Scouts are busy with other free agents."
	return ""


## Puts a free Scout on this wrestler. Returns the scout's name, or "" if nobody could be assigned (see get_assign_problem).
static func assign_scout(w: Wrestler) -> String:
	if get_assign_problem(w) != "":
		return ""
	var scout: StaffMember = get_free_scout()
	GameState.player.scout_assignments[w.wrestler_name] = {"scout": scout.staff_name, "from_day": GameState.get_total_days_elapsed()}
	return scout.staff_name


## Counts the whole weeks a Scout has worked on this wrestler since last time into their knowledge, and ends the job when there is
## nothing left to learn, the wrestler is no longer a free agent, or the Scout has left.
static func _settle_assignment(w: Wrestler) -> void:
	if GameState.player == null or not GameState.player.scout_assignments.has(w.wrestler_name):
		return
	var job: Dictionary = GameState.player.scout_assignments[w.wrestler_name]
	var still_employed: bool = false
	for scout in Staff.get_members("Scout"):
		if scout.staff_name == String(job["scout"]):
			still_employed = true
	if not still_employed or not GameState.free_agents.has(w):
		GameState.player.scout_assignments.erase(w.wrestler_name)
		return
	var from_day: int = int(job["from_day"])
	@warning_ignore("integer_division")
	var weeks: int = (GameState.get_total_days_elapsed() - from_day) / 7
	if weeks <= 0:
		return
	var known: int = int(GameState.player.scouting_knowledge.get(w.wrestler_name, 0))
	if Staff.get_covered_territories().has(NamePool.get_pool_for_nationality(w.nationality)):
		known = maxi(known, PASSIVE_KNOWLEDGE)
	for week in range(weeks):
		var seed_text: String = "%s:%d" % [w.wrestler_name, from_day + week * 7]
		known += WEEKLY_MIN + absi(hash(seed_text)) % (WEEKLY_MAX - WEEKLY_MIN + 1)
	known = mini(known, MAX_KNOWLEDGE)
	GameState.player.scouting_knowledge[w.wrestler_name] = known
	if known >= MAX_KNOWLEDGE:
		GameState.player.scout_assignments.erase(w.wrestler_name)
	else:
		job["from_day"] = from_day + weeks * 7


static func _find_free_agent(wrestler_name: String) -> Wrestler:
	for w in GameState.free_agents:
		if w.wrestler_name == wrestler_name:
			return w
	return null


# What the player is shown.

## Current ability as the player may see it: {"banded": false, "stars", "display"} when known exactly (no fog, or knowledge >= EXACT_MIN);
## {"banded": true, "display": "???", "min_stars": 1.0, "max_stars": 5.0} below BAND_MIN; otherwise a star band such as "2.0★ – 3.5★"
## ({"banded": true, "display", "min_stars", "max_stars", "stars": the band's middle}) around the scouts' estimate.
static func get_scouted_display_ca(w: Wrestler) -> Dictionary:
	return _scouted_rating(w, w.get_overall_rating(), FreeAgency.estimate_ability(w))


## The same for potential.
static func get_scouted_display_pa(w: Wrestler) -> Dictionary:
	return _scouted_rating(w, w.potential_rating, FreeAgency.estimate_potential(w))


static func _scouted_rating(w: Wrestler, exact: float, estimate: float) -> Dictionary:
	return describe_rating(exact, estimate, get_knowledge(w))


## (Phase 99) A rating as the player may see it for a given level of knowledge (the shape get_scouted_display_ca returns) - also used for the
## world talent market's records (TalentMarket), which aren't Wrestlers.
static func describe_rating(exact: float, estimate: float, known: int) -> Dictionary:
	if not is_fog_active() or known >= EXACT_MIN:
		return {"banded": false, "stars": exact / 20.0, "display": MatchEngine.format_star_rating(exact / 20.0, false)}
	if known < BAND_MIN:
		return {"banded": true, "display": UNKNOWN, "min_stars": 1.0, "max_stars": 5.0}
	var half: float = _band_half_width(known)
	var min_stars: float = clampf(floor((estimate - half) / 10.0) / 2.0, 0.5, 5.0)
	var max_stars: float = clampf(ceil((estimate + half) / 10.0) / 2.0, 0.5, 5.0)
	if max_stars <= min_stars:
		max_stars = minf(min_stars + 0.5, 5.0)
		min_stars = max_stars - 0.5
	return {"banded": true, "display": "%.1f★ – %.1f★" % [min_stars, max_stars], "min_stars": min_stars, "max_stars": max_stars, "stars": (min_stars + max_stars) / 2.0}


## A style or character attribute as the player may see it: the number, "???", or a range such as "45–65" that always contains it
## (its middle is shifted a little, per wrestler, so it doesn't give the number away).
static func get_scouted_style(w: Wrestler, style_val: int) -> String:
	if not is_fog_active():
		return str(style_val)
	var known: int = get_knowledge(w)
	if known >= STYLE_EXACT_MIN:
		return str(style_val)
	if known < STYLE_BAND_MIN:
		return UNKNOWN
	var half: float = _band_half_width(known)
	var shift: float = (float(absi(hash("%s:%d" % [w.wrestler_name, style_val])) % 1001) / 1000.0 - 0.5) * half
	var low: int = clampi(int(floor((style_val + shift - half) / 5.0)) * 5, 0, 100)
	var high: int = clampi(int(ceil((style_val + shift + half) / 5.0)) * 5, 0, 100)
	return "%d–%d" % [low, high]


## Rating points either side of the middle: wide when little is known, narrower with a good scout's judging.
static func _band_half_width(known: int) -> float:
	var judging: float = clampf(Staff.get_judging("judging_ability"), 0.0, 1.0)
	return (MAX_KNOWLEDGE - known) * BAND_WIDTH * (1.0 - 0.4 * judging)
