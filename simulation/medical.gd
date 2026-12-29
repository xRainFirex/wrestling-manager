extends RefCounted
class_name Medical

## The rules for looking after wrestlers' bodies - pure logic, no UI. The Medical
## screen displays it.
##
## - INJURIES heal by themselves a week at a time (GameState._process_new_week,
##   faster with a good Physio). You can also PAY for treatment: standard treatment
##   takes a week off a recovery, intensive rehab takes off half of what is left.
##   Each wrestler can be treated once a week, and it costs (a fraction of) the
##   promotion's weekly medical cost, cheaper with a Physio.
## - REST: a tired wrestler can be put on rest. They recover 6 extra points of
##   condition a day, can't be booked or train, and go back to work automatically
##   once they are nearly fully fit (condition 95+ and every body zone REST_BODY_TARGET+).
## - RISK: how likely a wrestler is to be hurt in a normal match right now, shown
##   as Low / Moderate / High / Very High.
## - (Phase 58) SURGERY OR REHAB: an injury of SURGERY_MIN_WEEKS or more can be given a plan, once. Conservative rehab is free and safe
##   (the full recovery, and no intensive rehab to rush it); elective surgery halves what is left for a fee, at the cost of a little
##   resilience for good (Wrestler.injury_plan).
## - (Phase 58) RUSHED BACK: intensive rehab gets them back sooner, but for REINJURY_WINDOW_DAYS after they are due back they are likelier
##   to be hurt again - the more injuries in their recent history (Wrestler.injury_dates), the likelier (get_reinjury_multiplier, read by
##   MatchEngine.get_injury_chance). A wrestler who keeps getting hurt carries a little of that risk all the time.
## - (Phase 58) RING RUST: a wrestler who hasn't worked for RUST_AFTER_DAYS walks into their next match rusty (update_rust, from
##   MatchEngine.book): the match loses up to RUST_MAX_STARS of quality (get_rust_penalty), and the rust wears off over their first 2-3
##   matches back (shed_rust).
## - (Phase 74) BODY HEALTH: six zones per wrestler (Wrestler.body_health). Matches wear down the zones their stipulation punishes
##   (MatchEngine.get_match_wear); every day heals them (daily_update - faster on rest, injured or on light training). A zone below
##   COMPROMISED_LEVEL raises the injury chance (get_body_injury_multiplier) and makes that zone's own serious injury likelier (pick_injury).

## (Phase 115) CAREER-LONG DAMAGE: a serious injury takes SCAR_PER_SERIOUS off the most its zone can ever heal back to (Wrestler.body_scars,
## never below SCAR_FLOOR) - so a worn veteran's knees stay worn, the zone sits nearer COMPROMISED_LEVEL and the next injury there comes
## easier. Shown on the profile's body chart and the Medical screen (describe_scars).
const SCAR_PER_SERIOUS: int = 8
const SCAR_FLOOR: int = 60

const REST_BONUS: int = 6
## Surgery or rehab (phase 58): the shortest injury that gets the choice, surgery's fee (in weeks of the tier's medical budget, plus a little
## per week it saves) and what it costs the body for good.
const SURGERY_MIN_WEEKS: int = 4
const SURGERY_BASE_WEEKS: float = 3.0
const SURGERY_PER_WEEK_SAVED: float = 0.5
const SURGERY_RESILIENCE_COST: int = 2
const SURGERY_PRONENESS_COST: int = 1
## Rushed back (phase 58): how long after the due-back date the extra risk lasts, and how big it is.
const REINJURY_WINDOW_DAYS: int = 42
const REINJURY_BASE: float = 1.5
const REINJURY_PER_RECENT: float = 0.25
const REINJURY_MAX: float = 2.5
## Someone hurt again and again within a year carries this much extra risk per injury beyond the first (at most CHRONIC_MAX).
const CHRONIC_PER_RECENT: float = 0.1
const CHRONIC_MAX: float = 1.3
## Ring rust (phase 58).
const RUST_AFTER_DAYS: int = 45
const RUST_FULL_DAYS: int = 120
const RUST_MAX_STARS: float = 0.5
const RUST_LONG_LAYOFF: int = 90
const REST_ENDS_AT: int = 95
## Rest also lasts until every body zone is back to this (see end_finished_rests).
const REST_BODY_TARGET: int = 75
const TREATMENT_COOLDOWN_DAYS: int = 7
## Wrestlers below this condition go on the fatigue watchlist.
const FATIGUE_LEVEL: int = 70

const RISK_LABELS: Array[String] = ["Low", "Moderate", "High", "Very High"]


static func get_injured() -> Array[Wrestler]:
	var injured: Array[Wrestler] = []
	for w in GameState.roster:
		if w.is_injured:
			injured.append(w)
	injured.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.injury_weeks_remaining > b.injury_weeks_remaining)
	return injured


## Healthy wrestlers who are worn down (or resting), most tired first.
static func get_fatigued() -> Array[Wrestler]:
	var tired: Array[Wrestler] = []
	for w in GameState.roster:
		if not w.is_injured and (w.condition < FATIGUE_LEVEL or w.is_resting):
			tired.append(w)
	tired.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.condition < b.condition)
	return tired


static func get_resting() -> Array[Wrestler]:
	var resting: Array[Wrestler] = []
	for w in GameState.roster:
		if w.is_resting:
			resting.append(w)
	return resting


## 0 (Low) to 3 (Very High): the chance of an injury in a normal match.
static func get_risk_index(w: Wrestler) -> int:
	var chance: float = MatchEngine.get_injury_chance(w)
	if chance < 0.04:
		return 0
	if chance < 0.08:
		return 1
	if chance < 0.14:
		return 2
	return 3


static func get_risk_label(w: Wrestler) -> String:
	return RISK_LABELS[get_risk_index(w)]


## Average condition over the healthy roster (0-100).
static func get_average_condition() -> float:
	var total: float = 0.0
	var count: int = 0
	for w in GameState.roster:
		if not w.is_injured:
			total += w.condition
			count += 1
	return total / count if count > 0 else 100.0


# --- Treatment --------------------------------------------------------------------------

## The treatments on offer for an injured wrestler: [{"id", "label", "weeks" (off the recovery), "cost", "text" (the button's words)}].
## Standard treatment always; intensive rehab unless they are on conservative rehab; and - for an injury of SURGERY_MIN_WEEKS or more with no
## plan chosen yet - the choice of conservative rehab or elective surgery (phase 58).
static func get_treatment_options(w: Wrestler) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if not w.is_injured:
		return options
	var weekly: float = float(Finances.get_tier(GameState.promotion.tier)["medical_per_week"]) * Staff.get_medical_cost_multiplier()
	var standard_cost: int = int(round(weekly * 0.5))
	options.append({
		"id": "standard", "label": "Standard treatment", "weeks": 1, "cost": standard_cost,
		"text": "Standard treatment: 1 week off, %s" % UITheme.money(standard_cost),
	})
	var intensive_weeks: int = maxi(int(ceil(w.injury_weeks_remaining / 2.0)), 1)
	if w.injury_plan != "rehab":
		var intensive_cost: int = int(round(weekly * 1.2 * intensive_weeks))
		options.append({
			"id": "intensive", "label": "Intensive rehab", "weeks": intensive_weeks, "cost": intensive_cost,
			"text": "Intensive rehab: %s off, %s - rushes them back (a re-injury risk for a while)" % [UITheme.plural(intensive_weeks, "week"), UITheme.money(intensive_cost)],
		})
	if w.injury_plan == "" and w.injury_weeks_remaining >= SURGERY_MIN_WEEKS:
		options.append({
			"id": "rehab", "label": "Conservative rehab", "weeks": 0, "cost": 0,
			"text": "Conservative rehab: the full %s, free, and no lasting harm" % UITheme.plural(w.injury_weeks_remaining, "week"),
		})
		var saved: int = int(floor(w.injury_weeks_remaining / 2.0))
		var surgery_cost: int = int(round(weekly * (SURGERY_BASE_WEEKS + SURGERY_PER_WEEK_SAVED * saved)))
		options.append({
			"id": "surgery", "label": "Elective surgery", "weeks": saved, "cost": surgery_cost,
			"text": "Elective surgery: %s off, %s - a little resilience lost for good" % [UITheme.plural(saved, "week"), UITheme.money(surgery_cost)],
		})
	return options


## The plan for their injury, in words ("" if none chosen).
static func describe_plan(w: Wrestler) -> String:
	match w.injury_plan:
		"rehab":
			return "Conservative rehab"
		"surgery":
			return "Had surgery"
	return ""


## Returns "" if this wrestler could be treated now, or the reason not.
static func check_can_treat(w: Wrestler) -> String:
	if not w.is_injured:
		return "%s isn't injured." % w.wrestler_name
	if GameState.get_total_days_elapsed() - w.last_treatment_day < TREATMENT_COOLDOWN_DAYS:
		return "%s has already had treatment this week." % w.wrestler_name
	return ""


## Pays for a treatment ("standard" or "intensive") and shortens the injury.
## Returns "" on success or the reason it failed.
static func treat(w: Wrestler, option_id: String) -> String:
	var error: String = check_can_treat(w)
	if error != "":
		return error
	for option in get_treatment_options(w):
		if option["id"] != option_id:
			continue
		# Conservative rehab is a plan, not a treatment: free, and it doesn't use up this week's treatment.
		if option_id == "rehab":
			w.injury_plan = "rehab"
			return ""
		if GameState.finances.balance < int(option["cost"]):
			return "You can't afford that."
		Finances.record_expense("Medical", int(option["cost"]), "%s - %s" % [option["label"], w.wrestler_name])
		w.injury_weeks_remaining = maxi(w.injury_weeks_remaining - int(option["weeks"]), 0)
		var today: int = GameState.get_total_days_elapsed()
		if option_id == "surgery":
			w.injury_plan = "surgery"
			w.resilience = clampi(w.resilience - SURGERY_RESILIENCE_COST, 0, 100)
			w.injury_proneness = clampi(w.injury_proneness + SURGERY_PRONENESS_COST, 0, 100)
		elif option_id == "intensive":
			# Back before the body is ready: extra risk until a while after they are due back.
			w.rushed_until_day = today + w.injury_weeks_remaining * 7 + REINJURY_WINDOW_DAYS
		if w.injury_weeks_remaining == 0:
			w.is_injured = false
			w.injury_name = ""
			w.injury_part = ""
		w.last_treatment_day = today
		return ""
	return "Unknown treatment."


# --- Re-injury (phase 58) -------------------------------------------------------------------

## Injuries in the last year (from Wrestler.injury_dates).
static func get_recent_injuries(w: Wrestler) -> int:
	var today: int = GameState.get_total_days_elapsed()
	var count: int = 0
	for day in w.injury_dates:
		if today - day <= 365:
			count += 1
	return count


## Multiplies their injury chance (see MatchEngine.get_injury_chance): rushed back by intensive rehab and still inside the window,
## REINJURY_BASE plus REINJURY_PER_RECENT per injury in the last year beyond the first (at most REINJURY_MAX); otherwise a chronic
## CHRONIC_PER_RECENT per recent injury beyond the first (at most CHRONIC_MAX).
static func get_reinjury_multiplier(w: Wrestler) -> float:
	var extra: int = maxi(get_recent_injuries(w) - 1, 0)
	if w.rushed_until_day >= 0 and GameState.get_total_days_elapsed() <= w.rushed_until_day:
		return minf(REINJURY_BASE + REINJURY_PER_RECENT * extra, REINJURY_MAX)
	return minf(1.0 + CHRONIC_PER_RECENT * extra, CHRONIC_MAX)


static func is_rushed(w: Wrestler) -> bool:
	return w.rushed_until_day >= 0 and GameState.get_total_days_elapsed() <= w.rushed_until_day


## A new injury starts with no plan (MatchEngine._roll_for_injury calls this).
static func on_injured(w: Wrestler) -> void:
	w.injury_plan = ""


# --- Body health (phase 74) ------------------------------------------------------------------

## A zone below this is COMPROMISED: an injury is likelier, likelier to land there, and likelier to be that zone's serious one.
const COMPROMISED_LEVEL: int = 40
## Each compromised zone adds up to this much to the injury chance (all of it at 0 health, and more the more the match lands there - see
## get_body_injury_multiplier), up to BODY_INJURY_MAX in all.
const BODY_INJURY_PER_ZONE: float = 0.5
const BODY_INJURY_MAX: float = 2.5
## The chance a compromised zone's injury is its serious one: this, plus up to COMPROMISED_SIGNATURE_DEPTH more at 0 health.
const COMPROMISED_SIGNATURE_BASE: float = 0.3
const COMPROMISED_SIGNATURE_DEPTH: float = 0.4
## The zone that gave way takes this much more on top.
const INJURY_ZONE_DAMAGE: int = 15
## Daily healing (daily_update): everyone BODY_REGEN_DAILY; resting or injured BODY_REGEN_REST more; light training BODY_REGEN_LIGHT more,
## heavy training one less. Anyone not on your roster heals as if resting.
## (Rebalanced after the year-long playtest: zones healed as fast as weekly matches wore them, so nobody's body ever wore down.)
const BODY_REGEN_DAILY: int = 1
const BODY_REGEN_REST: int = 3
const BODY_REGEN_LIGHT: int = 1
const BODY_PART_LABELS: Dictionary = {"head": "Head", "neck": "Neck", "torso": "Torso", "arms": "Arms", "legs": "Legs", "back": "Back"}
## Each zone's injuries: the everyday knocks (1-6 weeks) and its own serious one - {"name", "min", "max" (weeks), "serious" (counts towards a
## career-ending injury)}.
const BODY_INJURIES: Dictionary = {
	"head": {"minor": ["Broken Nose", "Deep Laceration", "Burst Eardrum"], "signature": {"name": "Concussion", "min": 3, "max": 8, "serious": false}},
	"neck": {"minor": ["Neck Stinger", "Neck Strain"], "signature": {"name": "Neck Fracture", "min": 16, "max": 40, "serious": true}},
	"torso": {"minor": ["Cracked Ribs", "Bruised Sternum", "Abdominal Strain"], "signature": {"name": "Torn Pectoral", "min": 12, "max": 26, "serious": true}},
	"arms": {"minor": ["Dislocated Shoulder", "Sprained Wrist", "Elbow Strain"], "signature": {"name": "Torn Rotator Cuff", "min": 12, "max": 30, "serious": true}},
	"legs": {"minor": ["Sprained Ankle", "Knee Sprain", "Hamstring Strain"], "signature": {"name": "Torn ACL", "min": 24, "max": 40, "serious": true}},
	"back": {"minor": ["Back Spasms", "Lower Back Strain"], "signature": {"name": "Herniated Disc", "min": 12, "max": 30, "serious": true}},
}


## How far gone a compromised zone is: 0 at COMPROMISED_LEVEL or above, 1 at 0 health.
static func get_compromise_depth(w: Wrestler, part: String) -> float:
	return clampf(float(COMPROMISED_LEVEL - w.get_body_part_condition(part)) / COMPROMISED_LEVEL, 0.0, 1.0)


## Multiplies their injury chance (MatchEngine.get_injury_chance): 1 + BODY_INJURY_PER_ZONE x depth for each compromised zone - x (0.5 + 2 x
## the zone's share of `body_split`) when the match's split is known - at most BODY_INJURY_MAX.
static func get_body_injury_multiplier(w: Wrestler, body_split: Dictionary = {}) -> float:
	var extra: float = 0.0
	for part in Wrestler.BODY_PARTS:
		var depth: float = get_compromise_depth(w, part)
		if depth <= 0.0:
			continue
		var focus: float = 1.0 if body_split.is_empty() else 0.5 + 2.0 * float(body_split.get(part, 0.0))
		extra += BODY_INJURY_PER_ZONE * depth * focus
	return minf(1.0 + extra, BODY_INJURY_MAX)


## Which injury it is (MatchEngine._roll_for_injury): {"part", "name", "weeks", "serious"}. The zone is picked by the match's split (evenly
## without one), each zone weighted up to 4x by how compromised it is; a compromised zone gives its serious injury COMPROMISED_SIGNATURE_BASE
## + depth x COMPROMISED_SIGNATURE_DEPTH of the time, any other zone `serious_chance` of the time; otherwise it is one of its knocks (1-6 weeks).
static func pick_injury(w: Wrestler, body_split: Dictionary = {}, serious_chance: float = 0.06) -> Dictionary:
	var weights: Dictionary = {}
	var total: float = 0.0
	for zone in Wrestler.BODY_PARTS:
		var share: float = float(body_split.get(zone, 0.0)) if not body_split.is_empty() else 1.0 / Wrestler.BODY_PARTS.size()
		var weight: float = (share + 0.02) * (1.0 + 3.0 * get_compromise_depth(w, zone))
		weights[zone] = weight
		total += weight
	var roll: float = randf() * total
	var part: String = Wrestler.BODY_PARTS[Wrestler.BODY_PARTS.size() - 1]
	for candidate in Wrestler.BODY_PARTS:
		roll -= float(weights[candidate])
		if roll <= 0.0:
			part = candidate
			break
	var depth: float = get_compromise_depth(w, part)
	var chance: float = COMPROMISED_SIGNATURE_BASE + depth * COMPROMISED_SIGNATURE_DEPTH if depth > 0.0 else serious_chance
	var info: Dictionary = BODY_INJURIES[part]
	if randf() < chance:
		var signature: Dictionary = info["signature"]
		return {"part": part, "name": String(signature["name"]), "weeks": randi_range(int(signature["min"]), int(signature["max"])), "serious": bool(signature["serious"])}
	var minor: Array = info["minor"]
	return {"part": part, "name": String(minor[randi() % minor.size()]), "weeks": randi_range(1, 6), "serious": false}


## Puts a picked injury on them (pick_injury): its name, zone and length, and the zone takes INJURY_ZONE_DAMAGE more.
static func apply_injury(w: Wrestler, injury: Dictionary) -> void:
	w.injury_name = String(injury["name"])
	w.injury_part = String(injury["part"])
	w.injury_weeks_remaining = int(injury["weeks"])
	# (Phase 115) A serious one leaves its mark for good.
	if bool(injury.get("serious", false)):
		scar(w, w.injury_part)
	w.damage_body_part(w.injury_part, INJURY_ZONE_DAMAGE)


## (Phase 115) Lowers a zone's ceiling for good (see SCAR_PER_SERIOUS).
static func scar(w: Wrestler, part: String) -> void:
	if not Wrestler.BODY_PARTS.has(part):
		return
	var ceiling: int = maxi(w.get_body_part_cap(part) - SCAR_PER_SERIOUS, SCAR_FLOOR)
	w.body_scars[part] = ceiling
	if w.get_body_part_condition(part) > ceiling:
		w.body_health[part] = ceiling


## (Phase 115) "Legs (heals to 84 at best), Back (92)" - "" with no old injuries.
static func describe_scars(w: Wrestler) -> String:
	var parts: PackedStringArray = []
	for part in Wrestler.BODY_PARTS:
		if w.body_scars.has(part):
			parts.append("%s (%d at best)" % [get_part_label(part), int(w.body_scars[part])])
	return ", ".join(parts)


## "Torn ACL (Legs)", or "Injured" for an injury with no name (one from before phase 74).
static func describe_injury(w: Wrestler) -> String:
	if w.injury_name == "":
		return "Injured"
	return "%s (%s)" % [w.injury_name, get_part_label(w.injury_part)] if w.injury_part != "" else w.injury_name


static func get_part_label(part: String) -> String:
	return String(BODY_PART_LABELS.get(part, part.capitalize()))


## A word for a zone's health: Healthy (75+), Sore (55+), Worn (COMPROMISED_LEVEL+) or Critical.
static func get_zone_status(value: int) -> String:
	if value >= 75:
		return "Healthy"
	if value >= 55:
		return "Sore"
	if value >= COMPROMISED_LEVEL:
		return "Worn"
	return "Critical"


## Their most worn-down zone (the first of them on a tie; "head" when all are sound).
static func get_weakest_part(w: Wrestler) -> String:
	var weakest: String = Wrestler.BODY_PARTS[0]
	for part in Wrestler.BODY_PARTS:
		if w.get_body_part_condition(part) < w.get_body_part_condition(weakest):
			weakest = part
	return weakest


## A zone counts as "hit" by a match when it takes at least this share of the match's body wear (MatchEngine.get_body_wear_split).
const RISK_ZONE_SHARE: float = 0.2
## Condition below this gets a warning in the Match Builder.
const RISK_CONDITION: int = 50


## The Match Builder's medical warnings for a match as booked (see its Crowd & Medical block): each wrestler with a compromised zone the
## stipulation / directive lands on (and that zone's serious injury), and anyone badly worn out. Plain strings, worst first.
static func describe_match_risks(names: Array, stip: String, directive: String) -> Array[String]:
	var lines: Array[String] = []
	var split: Dictionary = MatchEngine.get_body_wear_split(stip, directive)
	for wrestler_name in names:
		var w: Wrestler = GameState.get_wrestler_by_name(String(wrestler_name))
		if w == null:
			continue
		for part in Wrestler.BODY_PARTS:
			var value: int = w.get_body_part_condition(part)
			if value < COMPROMISED_LEVEL and float(split.get(part, 0.0)) >= RISK_ZONE_SHARE:
				var plural: bool = part == "arms" or part == "legs"
				lines.append("%s's %s %s at %d%% and this match lands on %s - a real risk of a %s." % [
					Personas.display_of(w), get_part_label(part).to_lower(), "are" if plural else "is", value, "them" if plural else "it",
					String(BODY_INJURIES[part]["signature"]["name"])])
		if w.condition < RISK_CONDITION:
			lines.append("%s is worn out (%d%% condition) - far likelier to get hurt." % [Personas.display_of(w), w.condition])
	return lines


static func has_compromised_part(w: Wrestler) -> bool:
	return w.get_body_part_condition(get_weakest_part(w)) < COMPROMISED_LEVEL


## Every day (GameState.advance_day): the zones heal - BODY_REGEN_DAILY for everyone on the roster, BODY_REGEN_REST more on rest or while
## injured (light duties), BODY_REGEN_LIGHT more on light training and one less on heavy; free agents and other promotions' wrestlers heal as
## if resting.
static func daily_update() -> void:
	for w in GameState.roster:
		var amount: int = BODY_REGEN_DAILY
		if w.is_resting or w.is_injured:
			amount += BODY_REGEN_REST
		elif w.training_intensity == "Light":
			amount += BODY_REGEN_LIGHT
		elif w.training_intensity == "Heavy":
			amount -= 1
		_heal_body(w, amount)
	for group in [GameState.free_agents, GameState.other_wrestlers]:
		for w: Wrestler in group:
			_heal_body(w, BODY_REGEN_DAILY + BODY_REGEN_REST)


static func _heal_body(w: Wrestler, amount: int) -> void:
	if amount <= 0:
		return
	w.ensure_body_health()
	for part in Wrestler.BODY_PARTS:
		if w.get_body_part_condition(part) < 100:
			w.damage_body_part(part, -amount)


# --- Ring rust (phase 58) -------------------------------------------------------------------

## Called for everyone in a match as it starts (MatchEngine.book): out of the ring RUST_AFTER_DAYS or more, and not already carrying rust,
## they walk in rusty - three matches to shake it off after a long layoff (RUST_LONG_LAYOFF+), two otherwise.
static func update_rust(w: Wrestler, day: int) -> void:
	if w.rust_matches_left > 0:
		return
	var out: int = day - w.last_match_day
	if out >= RUST_AFTER_DAYS:
		w.ring_rust_days = out
		w.rust_matches_left = 3 if out >= RUST_LONG_LAYOFF else 2


## The stars a rusty wrestler takes off a match: deeper the longer the layoff (40% of RUST_MAX_STARS at RUST_AFTER_DAYS, all of it at
## RUST_FULL_DAYS), and less with each match back (a third of it goes per match).
static func get_rust_penalty(w: Wrestler) -> float:
	if w.rust_matches_left <= 0:
		return 0.0
	var depth: float = clampf(0.4 + 0.6 * float(w.ring_rust_days - RUST_AFTER_DAYS) / float(RUST_FULL_DAYS - RUST_AFTER_DAYS), 0.4, 1.0)
	return RUST_MAX_STARS * depth * minf(w.rust_matches_left / 3.0, 1.0)


## A match worked: a little rust gone (MatchEngine.book, after the match).
static func shed_rust(w: Wrestler) -> void:
	if w.rust_matches_left <= 0:
		return
	w.rust_matches_left -= 1
	if w.rust_matches_left == 0:
		w.ring_rust_days = 0


## For the Medical screen: "Rusty - 2 matches to go", "Out 60 days - will be rusty", or "".
static func get_rust_label(w: Wrestler) -> String:
	if w.rust_matches_left > 0:
		return "Rusty - %s to go" % UITheme.plural(w.rust_matches_left, "match")
	var out: int = GameState.get_total_days_elapsed() - w.last_match_day
	if out >= RUST_AFTER_DAYS:
		return "Out %d days - will be rusty" % out
	return ""


# --- Rest ---------------------------------------------------------------------------------

## Puts a wrestler on rest (or takes them off it). Injured wrestlers are already resting.
static func set_rest(w: Wrestler, resting: bool) -> void:
	w.is_resting = resting and not w.is_injured


## Called every day (GameState._recover_condition): the extra recovery for a
## wrestler on rest, and the end of their rest when they are fit again. Returns the
## extra condition points to add today.
static func get_rest_bonus(w: Wrestler) -> int:
	if not w.is_resting:
		return 0
	return REST_BONUS


## Ends the rest of everyone who has recovered - condition back to REST_ENDS_AT and (phase 74 rebalance) every body zone back to
## REST_BODY_TARGET, so rest actually heals a battered body instead of ending the day after condition bounces back. Call after condition
## has been updated.
static func end_finished_rests() -> Array[Wrestler]:
	var finished: Array[Wrestler] = []
	for w in GameState.roster:
		if w.is_resting and w.condition >= REST_ENDS_AT and w.get_body_part_condition(get_weakest_part(w)) >= REST_BODY_TARGET:
			w.is_resting = false
			finished.append(w)
	return finished
