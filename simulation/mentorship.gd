extends RefCounted
class_name Mentorship

## MENTORSHIP - a veteran teaches a youngster. Pure logic, no UI. The pair is stored on the MENTEE (Wrestler.mentor_name, mentor_since_day).
##
## - A MENTOR is 34 or older with good ring psychology (MatchEngine._get_psychology, MENTOR_MIN_PSYCHOLOGY) and leadership (MENTOR_MIN_LEADERSHIP), and can look after
##   MAX_MENTEES at once. A MENTEE is under 25 and on your roster. You pair them from the mentee's (or mentor's) profile; the Staff Meeting also suggests pairs.
## - The mentee TRAINS better (their weekly development roll is scaled up by MAX_TRAINING_BONUS at the best mentor: Staff._train_roster asks get_training_bonus) and has an
##   extra weekly chance to improve a ring-psychology attribute even with no coach in that area (get_psychology_chance).
## - They grow close: every month their bond strengthens (up to BOND_CAP) and both are a little happier.
## - It ends by itself when the mentee turns 25 (graduates - the veteran is thanked in the Inbox), or when either leaves the roster, or you end it. A mentor also puts their
##   mentee over more willingly (see Resistance.would_put_over).
## How good a mentor is (get_quality, 0-1): 60% ring psychology, 40% leadership.
##
## COMPATIBILITY (get_compatibility, phase 22): a good teacher is not enough - the pair has to get on. Their personalities (Personalities.PAIR_SCORES, mentor first), sides
## (face / heel) and preferred in-ring styles are scored into a tier: Clashing, Poor, Workable, Good or Excellent. Assigning a poor pair still works (the mentor card warns you), but:
##  - a good pair trains even better; a poor one is STUNTED (the training bonus shrinks, and can turn into a penalty) and the psychology lessons dry up (get_effect_factor);
##  - every month a Poor or Clashing pair may suffer FALLOUT (run_fallout): the mentee picks up bad habits (a ring-psychology attribute drops), or they have a row - the bond falls,
##    both are unhappy and friends of the one at fault lose respect for them; the Head Trainer reports it in the Inbox. A Clashing pair's bond keeps sinking, and when it reaches
##    "dislike each other" the mentorship falls apart.

const MENTOR_MIN_AGE: int = 34
const MENTOR_MIN_PSYCHOLOGY: float = 62.0
const MENTOR_MIN_LEADERSHIP: int = 60
const MENTEE_MAX_AGE: int = 24
const MAX_MENTEES: int = 2
const MAX_TRAINING_BONUS: float = 0.30
const BOND_CAP: int = 70
const BOND_PER_MONTH: int = 3
const START_BOND: int = 8

## Compatibility tiers (index into TIER_WORDS) by score.
const TIER_WORDS: Array[String] = ["Clashing", "Poor", "Workable", "Good", "Excellent"]
const EXCELLENT_FROM: int = 45
const GOOD_FROM: int = 20
const WORKABLE_FROM: int = -10
const POOR_FROM: int = -35
## The in-ring styles by feel: a rough brawler and a smooth technician have little in common.
const ROUGH_STYLES: Array[String] = ["brawling", "hardcore", "powerhouse"]
const SMOOTH_STYLES: Array[String] = ["technical", "submission"]
## Fallout for a Poor pair (index 1) or a Clashing one (index 0): the monthly chance of bad habits and of a row, and how much a row costs the bond.
const HABITS_CHANCE: Array[float] = [0.5, 0.25]
const ARGUMENT_CHANCE: Array[float] = [0.4, 0.2]
const ARGUMENT_BOND: Array[int] = [8, 5]
## Friends of the wrestler at fault lose this much respect for them after a row (at most WITNESS_LIMIT of them).
const RESPECT_LOSS: int = 3
const WITNESS_LIMIT: int = 3
## A Clashing pair's bond sinks this much a month (and both are a little unhappy).
const CLASH_BOND_PER_MONTH: int = 2


# --- Reading ------------------------------------------------------------------------------------

## Who mentors this wrestler (a roster wrestler), or null.
static func get_mentor(w: Wrestler) -> Wrestler:
	if w.mentor_name == "":
		return null
	return GameState.get_wrestler_by_name(w.mentor_name)


## The wrestlers this one mentors.
static func get_mentees(mentor: Wrestler) -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for w in GameState.roster:
		if w.mentor_name == mentor.wrestler_name:
			found.append(w)
	return found


## How good a teacher (0-1).
static func get_quality(mentor: Wrestler) -> float:
	return clampf(MatchEngine._get_psychology(mentor) / 100.0 * 0.6 + mentor.leadership / 100.0 * 0.4, 0.0, 1.0)


static func get_quality_word(mentor: Wrestler) -> String:
	var quality: float = get_quality(mentor)
	return "Outstanding" if quality >= 0.8 else ("Very good" if quality >= 0.7 else ("Good" if quality >= 0.6 else "Fair"))


# --- Compatibility ---------------------------------------------------------------------------------

## The style they are best at ("brawling", "technical", ...).
static func get_best_style(w: Wrestler) -> String:
	var best: String = MatchEngine.STYLES[0]
	for style in MatchEngine.STYLES:
		if int(w.get(style)) > int(w.get(best)):
			best = style
	return best


## How well two styles sit together: the same style +20, the same feel +10, rough with smooth -25, high-flying with rough -10.
static func _style_score(mentor_style: String, mentee_style: String) -> int:
	if mentor_style == mentee_style:
		return 20
	var mentor_rough: bool = ROUGH_STYLES.has(mentor_style)
	var mentee_rough: bool = ROUGH_STYLES.has(mentee_style)
	var mentor_smooth: bool = SMOOTH_STYLES.has(mentor_style)
	var mentee_smooth: bool = SMOOTH_STYLES.has(mentee_style)
	if (mentor_rough and mentee_rough) or (mentor_smooth and mentee_smooth):
		return 10
	if (mentor_rough and mentee_smooth) or (mentor_smooth and mentee_rough):
		return -25
	if (mentor_style == "high_flying" and mentee_rough) or (mentee_style == "high_flying" and mentor_rough):
		return -10
	return 0


## How well these two would get on as mentor and mentee: {"score": int (about -80 to +80), "tier": 0 Clashing .. 4 Excellent, "word": String, "reasons": Array[String]}.
static func get_compatibility(mentor: Wrestler, mentee: Wrestler) -> Dictionary:
	var reasons: Array[String] = []
	var personality: int = Personalities.get_pair_score(mentor.personality, mentee.personality)
	reasons.append("%s mentor, %s mentee: %s." % [mentor.personality, mentee.personality.to_lower(),
		"a natural fit" if personality >= 20 else ("no real friction" if personality > -10 else ("a poor fit" if personality > -35 else "a clash waiting to happen"))])
	var side: int = 0
	if mentor.disposition != "Tweener" and mentee.disposition != "Tweener":
		side = 10 if mentor.disposition == mentee.disposition else -10
		reasons.append("They work the same side (%s)." % mentor.disposition.to_lower() if side > 0 else "One is a %s and the other a %s: different ideas about the business." % [mentor.disposition.to_lower(), mentee.disposition.to_lower()])
	var mentor_style: String = get_best_style(mentor)
	var mentee_style: String = get_best_style(mentee)
	var style: int = _style_score(mentor_style, mentee_style)
	if style >= 10:
		reasons.append("Both work %s." % ("a %s style" % mentor_style.replace("_", "-") if style == 20 else "a similar style (%s and %s)" % [mentor_style.replace("_", " "), mentee_style.replace("_", " ")]))
	elif style < 0:
		reasons.append("Their styles don't mix: %s and %s." % [mentor_style.replace("_", " "), mentee_style.replace("_", " ")])
	var score: int = personality + side + style
	var tier: int = 4 if score >= EXCELLENT_FROM else (3 if score >= GOOD_FROM else (2 if score >= WORKABLE_FROM else (1 if score >= POOR_FROM else 0)))
	return {"score": score, "tier": tier, "word": TIER_WORDS[tier], "reasons": reasons}


static func get_compatibility_word(mentor: Wrestler, mentee: Wrestler) -> String:
	return String(get_compatibility(mentor, mentee)["word"])


## What the compatibility does to the lessons: a multiplier on the mentor's effect (1.0 for a neutral pair, up to 1.2 for the best, down to -0.5 for the worst).
static func get_effect_factor(score: int) -> float:
	if score >= 0:
		return 1.0 + minf(float(score), 60.0) / 300.0
	return maxf(1.0 + score / 50.0, -0.5)


## Would this pairing go badly (a Poor or Clashing one)?
static func is_troubled(mentor: Wrestler, mentee: Wrestler) -> bool:
	return int(get_compatibility(mentor, mentee)["tier"]) <= 1


## "" if this wrestler could mentor someone, or why not.
static func check_mentor(m: Wrestler) -> String:
	if not GameState.roster.has(m):
		return "%s isn't on your roster." % m.wrestler_name
	if m.age < MENTOR_MIN_AGE:
		return "%s is too young to be a mentor (%d or older)." % [m.wrestler_name, MENTOR_MIN_AGE]
	if MatchEngine._get_psychology(m) < MENTOR_MIN_PSYCHOLOGY:
		return "%s doesn't have the ring psychology to teach." % m.wrestler_name
	if m.leadership < MENTOR_MIN_LEADERSHIP:
		return "%s isn't enough of a leader." % m.wrestler_name
	if get_mentees(m).size() >= MAX_MENTEES:
		return "%s already has %s to look after." % [m.wrestler_name, UITheme.plural(MAX_MENTEES, "mentee")]
	return ""


## "" if this wrestler could be mentored, or why not.
static func check_mentee(w: Wrestler) -> String:
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	if w.age > MENTEE_MAX_AGE:
		return "%s is too experienced to need a mentor (under 25 only)." % w.wrestler_name
	if w.mentor_name != "":
		return "%s already has a mentor." % w.wrestler_name
	return ""


## "" if this pairing is allowed, or why not.
static func check_pair(mentor: Wrestler, mentee: Wrestler) -> String:
	if mentor == mentee:
		return "They can't mentor themselves."
	var problem: String = check_mentor(mentor)
	if problem == "":
		problem = check_mentee(mentee)
	if problem != "":
		return problem
	if Relationships.get_bond(mentor, mentee.wrestler_name) <= Relationships.DISLIKE:
		return "%s and %s can't stand each other." % [mentor.wrestler_name, mentee.wrestler_name]
	return ""


## Roster wrestlers who could mentor this one, best teachers first.
static func get_eligible_mentors(mentee: Wrestler) -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for m in GameState.roster:
		if check_pair(m, mentee) == "":
			found.append(m)
	# The best teachers first, but a pair that gets on counts for as much as a better teacher.
	found.sort_custom(func(a: Wrestler, b: Wrestler) -> bool:
		var value_a: float = get_quality(a) + get_effect_factor(int(get_compatibility(a, mentee)["score"])) * 0.5
		var value_b: float = get_quality(b) + get_effect_factor(int(get_compatibility(b, mentee)["score"])) * 0.5
		if value_a != value_b:
			return value_a > value_b
		return a.wrestler_name < b.wrestler_name)
	return found


## Youngsters without a mentor that this veteran could take on, the ones with most to learn first.
static func get_eligible_mentees(mentor: Wrestler) -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	if check_mentor(mentor) != "":
		return found
	for w in GameState.roster:
		if check_pair(mentor, w) == "":
			found.append(w)
	found.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return Training.get_potential_gap(a) > Training.get_potential_gap(b))
	return found


## Pairings worth making: unmentored youngsters with room to grow and the best free teacher for each: [{"mentor": Wrestler, "mentee": Wrestler}], at most `limit`.
static func get_suggestions(limit: int = 3) -> Array[Dictionary]:
	var suggestions: Array[Dictionary] = []
	var used: Array[Wrestler] = []
	var youngsters: Array[Wrestler] = []
	for w in GameState.roster:
		if check_mentee(w) == "" and Training.get_potential_gap(w) >= 5.0:
			youngsters.append(w)
	youngsters.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return Training.get_potential_gap(a) > Training.get_potential_gap(b))
	for mentee in youngsters:
		for mentor in get_eligible_mentors(mentee):
			# (The staff don't suggest a pair that would clash.)
			if is_troubled(mentor, mentee):
				continue
			var already: int = 0
			for u in used:
				if u == mentor:
					already += 1
			if get_mentees(mentor).size() + already < MAX_MENTEES:
				suggestions.append({"mentor": mentor, "mentee": mentee})
				used.append(mentor)
				break
		if suggestions.size() >= limit:
			break
	return suggestions


# --- Effects -------------------------------------------------------------------------------------

## Is this wrestler being mentored right now (their mentor is still on the roster)?
static func is_mentored(w: Wrestler) -> bool:
	return get_mentor(w) != null


## How much better they train: a multiplier (1.0 with no mentor, up to 1 + MAX_TRAINING_BONUS with the best teacher - more with a mentor they get on with, and BELOW 1.0 when
## the pair clash: bad lessons are worse than none).
static func get_training_bonus(w: Wrestler) -> float:
	var mentor: Wrestler = get_mentor(w)
	if mentor == null:
		return 1.0
	return 1.0 + MAX_TRAINING_BONUS * get_quality(mentor) * get_effect_factor(int(get_compatibility(mentor, w)["score"]))


## The extra weekly chance (0-1) that a mentee improves a ring-psychology attribute, whatever the coaches are doing. A pair that clash learn nothing this way.
static func get_psychology_chance(w: Wrestler) -> float:
	var mentor: Wrestler = get_mentor(w)
	if mentor == null:
		return 0.0
	return (0.02 + 0.10 * get_quality(mentor)) * maxf(get_effect_factor(int(get_compatibility(mentor, w)["score"])), 0.0)


# --- Pairing and ending ----------------------------------------------------------------------------

## Pairs a mentor with a mentee. Returns "" or the reason it can't be done.
static func assign(mentor: Wrestler, mentee: Wrestler) -> String:
	var problem: String = check_pair(mentor, mentee)
	if problem != "":
		return problem
	mentee.mentor_name = mentor.wrestler_name
	mentee.mentor_since_day = GameState.get_total_days_elapsed()
	if Relationships.get_bond(mentor, mentee.wrestler_name) < START_BOND:
		Relationships.set_bond(mentor, mentee, START_BOND, "Mentor and mentee")
	mentor.morale = clampi(mentor.morale + 3, 0, 100)
	mentee.morale = clampi(mentee.morale + 2, 0, 100)
	return ""


## Ends a mentorship (you did, or they outgrew it, or someone left).
static func end(mentee: Wrestler) -> void:
	mentee.mentor_name = ""
	mentee.mentor_since_day = 0


## Someone left the roster: any mentorship they were part of ends.
static func on_left(w: Wrestler) -> void:
	end(w)
	for other in GameState.roster:
		if other.mentor_name == w.wrestler_name:
			end(other)


## Every 1st of the month: the bond grows, both are a little happier, and a mentee who turns 25 graduates (the mentor is thanked in the Inbox).
static func monthly_update() -> void:
	for mentee in GameState.roster.duplicate():
		if mentee.mentor_name == "":
			continue
		var mentor: Wrestler = get_mentor(mentee)
		if mentor == null:
			end(mentee)
			continue
		if mentee.age > MENTEE_MAX_AGE:
			var months: int = int((GameState.get_total_days_elapsed() - mentee.mentor_since_day) / 30.0)
			end(mentee)
			Inbox.post("Roster", "%s has outgrown %s's mentoring" % [mentee.wrestler_name, mentor.wrestler_name],
				"%s turned %d and is now their own man after %s under %s's wing. The two remain close." % [mentee.wrestler_name, mentee.age, UITheme.plural(months, "month"), mentor.wrestler_name],
				"wrestler:%s" % mentee.wrestler_name, "graduated:%s:%s" % [mentee.wrestler_name, mentor.wrestler_name])
			continue
		var compat: Dictionary = get_compatibility(mentor, mentee)
		var tier: int = int(compat["tier"])
		if tier >= 2:
			if Relationships.get_bond(mentor, mentee.wrestler_name) < BOND_CAP:
				Relationships.change(mentor, mentee, BOND_PER_MONTH, "Mentor and mentee")
			mentor.morale = clampi(mentor.morale + 1, 0, 100)
			mentee.morale = clampi(mentee.morale + 1, 0, 100)
			continue
		# A pair that don't get on: no closer for it, and a Clashing one grow apart. Things can go wrong.
		if tier == 0:
			Relationships.change(mentor, mentee, -CLASH_BOND_PER_MONTH, "Mentoring clash")
			mentor.morale = clampi(mentor.morale - 1, 0, 100)
			mentee.morale = clampi(mentee.morale - 1, 0, 100)
		run_fallout(mentor, mentee, compat, randf(), randf())
		# ...and one that has turned to open dislike is over.
		if Relationships.get_bond(mentor, mentee.wrestler_name) <= Relationships.DISLIKE:
			end(mentee)
			Inbox.post("Roster", "%s's mentoring of %s has fallen apart" % [mentor.wrestler_name, mentee.wrestler_name],
				"The two never got on (%s) and it has come to a head: they can't stand each other now and the mentorship is over. A mentor with a better fit for %s's personality and style would have got further." % [
					String(compat["reasons"][0]).trim_suffix("."), mentee.wrestler_name],
				"wrestler:%s" % mentee.wrestler_name, "mentorfailed:%s:%s" % [mentee.wrestler_name, mentor.wrestler_name], "Head Trainer")


## What goes wrong for a Poor or Clashing pair this month. `habits_roll` and `argument_roll` are 0-1 dice (a low one means it happens: see HABITS_CHANCE and ARGUMENT_CHANCE - pass 0.0 to force
## it). Returns the lines that describe what happened (also sent to the Inbox from the Head Trainer).
static func run_fallout(mentor: Wrestler, mentee: Wrestler, compat: Dictionary, habits_roll: float, argument_roll: float) -> Array[String]:
	var lines: Array[String] = []
	var tier: int = int(compat["tier"])
	if tier > 1:
		return lines
	# Bad habits: the lessons do harm - a ring-psychology attribute slips.
	if habits_roll < HABITS_CHANCE[tier]:
		var candidates: Array[String] = []
		for stat in Staff.RING_PSYCHOLOGY:
			if int(mentee.get(stat)) > 20:
				candidates.append(stat)
		if not candidates.is_empty():
			var stat: String = candidates[randi() % candidates.size()]
			mentee.set(stat, int(mentee.get(stat)) - 1)
			mentee.gains_this_month = maxi(mentee.gains_this_month - 1, 0)
			lines.append("%s is picking up bad habits from %s: their %s has slipped." % [mentee.wrestler_name, mentor.wrestler_name, stat.replace("_", " ")])
	# A row: the bond falls, both are unhappy, and the one at fault loses the respect of their friends.
	if argument_roll < ARGUMENT_CHANCE[tier]:
		var at_fault: Wrestler = _at_fault(mentor, mentee)
		var other: Wrestler = mentee if at_fault == mentor else mentor
		Relationships.change(mentor, mentee, -ARGUMENT_BOND[tier], "Mentoring clash")
		mentor.morale = clampi(mentor.morale - 2, 0, 100)
		mentee.morale = clampi(mentee.morale - 2, 0, 100)
		var witnesses: Array[String] = []
		for witness in GameState.roster:
			if witness == mentor or witness == mentee or witnesses.size() >= WITNESS_LIMIT:
				continue
			if Relationships.get_bond(witness, at_fault.wrestler_name) > 0:
				Relationships.change(witness, at_fault, -RESPECT_LOSS, "Lost respect after a row with %s" % other.wrestler_name)
				witnesses.append(witness.wrestler_name)
		var line: String = "%s and %s had a row in the locker room" % [mentor.wrestler_name, mentee.wrestler_name]
		line += " (%s was to blame)" % at_fault.wrestler_name
		if not witnesses.is_empty():
			line += ": %s lost some respect for them" % MatchTypes.join_names(witnesses)
		lines.append(line + ".")
	if not lines.is_empty():
		var key_day: int = int(GameState.get_total_days_elapsed() / 30.0)
		Inbox.post("Roster", "Trouble with %s's mentoring" % mentor.wrestler_name,
			"%s\n\nThe pairing is rated %s (%s). Ending it and finding %s a better fit may be kinder to both." % ["\n".join(lines), String(compat["word"]).to_lower(), String(compat["reasons"][0]).trim_suffix("."), mentee.wrestler_name],
			"wrestler:%s" % mentee.wrestler_name, "mentortrouble:%s:%s:%d" % [mentee.wrestler_name, mentor.wrestler_name, key_day], "Head Trainer")
	return lines


## Who is to blame for a row: the volatile one, else the ambitious one, else the veteran (who should know better).
static func _at_fault(mentor: Wrestler, mentee: Wrestler) -> Wrestler:
	for personality in ["Volatile", "Ambitious"]:
		if mentor.personality == personality:
			return mentor
		if mentee.personality == personality:
			return mentee
	return mentor
