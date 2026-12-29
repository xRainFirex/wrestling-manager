extends RefCounted
class_name Pacing

## CARD PACING - how the crowd's energy holds up over a whole show. Pure logic, no UI. A live crowd tires: several hot matches in a row leave it
## spent, and whatever comes next (worst of all, the main event) gets less out of it. A slow COOL-DOWN match lets it recover, and a rested crowd is
## a little hotter for what follows. The card is run in order (the last match of the main card is the main event), so the booker's ordering matters:
##  - OPENER: a first match worked at a high work rate gets the crowd going (a crowd bonus, get_modifier).
##  - MAIN EVENT: the premium spot. Everyone in it gains popularity and its winners momentum (apply_main_event).
##  - DEATH SPOT: two barnburners (crowd 4 stars or more) in a row straight before the main event leave the crowd spent for it (an extra penalty).
##  - COOL-DOWN: a Cool-Down match, ANY short match (6 minutes or less), or a promo or an interview (record_segment) lets a tired crowd recover before what follows.
##
## A run keeps a small state Dictionary (new_state) that the event page passes through the card:
##   modifier = get_modifier(state, index, count, match_data)   # before a match: stars to add to its crowd reaction (and a note)
##   MatchEngine.book(match_data, {"crowd_mod": modifier["mod"]})
##   record(state, index, count, match_data, result)            # after it
##   record_angle(state, label, stars)                          # a post-match angle, for the crowd curve
## and at the end state["notes"] are the pacing notes and state["curve"] the crowd's reaction across the night (for the show report).

## A match with at least this crowd reaction (stars) wears the crowd out; at or below EASY it lets them breathe.
const HOT: float = 3.5
const EASY: float = 2.75
## Fatigue points a hot match adds per star above 2.5, and an easy one takes off.
const FATIGUE_PER_STAR: float = 1.0
const RECOVERY: float = 1.0
## Fatigue below this costs nothing; above it each point costs PENALTY_PER_POINT crowd stars, at most MAX_PENALTY (1.5x that for a main event).
const TIRED_FROM: float = 2.0
const PENALTY_PER_POINT: float = 0.2
const MAX_PENALTY: float = 0.6
const MAIN_EVENT_FACTOR: float = 1.5
## A crowd that a cool-down has just rested (it was properly tired) is this much hotter for the next match.
const RESTED_BONUS: float = 0.25
const MIN_TIRED_TO_BE_RESTED: float = 2.0
## A match this short (minutes) is a breather like a Cool-Down match.
const COOL_DOWN_MINUTES: int = 6
## Promos and interviews let a crowd recover, too.
const COOL_SEGMENTS: Array[String] = ["Promo", "Interview"]
## An opener whose workers average this work rate (or more) warms the crowd up.
const OPENER_HIGH_WORK: float = 70.0
const OPENER_GOOD_WORK: float = 60.0
const OPENER_BONUS_HIGH: float = 0.30
const OPENER_BONUS_GOOD: float = 0.15
## Two matches this hot in a row straight before the main event are a death spot.
const DEATH_SPOT_CROWD: float = 4.0
const DEATH_SPOT_PENALTY: float = 0.5
## The main event: popularity for everyone in it (more for the winners) and momentum for the winners.
const MAIN_EVENT_WINNER_POPULARITY: int = 2
const MAIN_EVENT_LOSER_POPULARITY: int = 1
const MAIN_EVENT_MOMENTUM: int = 3


static func new_state() -> Dictionary:
	return {"fatigue": 0.0, "hot_run": 0, "recent": [] as Array[float], "rested": false, "notes": [] as Array[String], "curve": [] as Array[Dictionary]}


## How the crowd will treat this match: {"mod": float (crowd stars to add; negative when they are spent), "note": String}. `index` is its place on the
## card (0 = the opener) out of `count` matches; the last one is the main event (on a card of three or more).
static func get_modifier(state: Dictionary, index: int, count: int, match_data: Dictionary) -> Dictionary:
	if is_cool_down(match_data):
		return {"mod": 0.0, "note": ""}
	var main_event: bool = count >= 3 and index == count - 1
	var mod: float = 0.0
	var note: String = ""
	var fatigue: float = float(state["fatigue"])
	var notes: Array[String] = []
	# A good worker in the opening spot gets the crowd going.
	if index == 0 and count >= 2:
		var work: float = _average_work_rate(match_data)
		var opener_bonus: float = OPENER_BONUS_HIGH if work >= OPENER_HIGH_WORK else (OPENER_BONUS_GOOD if work >= OPENER_GOOD_WORK else 0.0)
		if opener_bonus > 0.0:
			mod += opener_bonus
			notes.append("Opener: a fast, well-worked start got the crowd going (+%.2f crowd stars)." % opener_bonus)
	# Two barnburners in a row straight before the main event: a death spot.
	var recent: Array = state["recent"]
	if main_event and not bool(state["rested"]) and recent.size() >= 2 and float(recent[-1]) >= DEATH_SPOT_CROWD and float(recent[-2]) >= DEATH_SPOT_CROWD:
		mod -= DEATH_SPOT_PENALTY
		state["death_spot"] = true
		notes.append("Death spot: two barnburners in a row straight before the main event left the crowd spent (-%.2f crowd stars)." % DEATH_SPOT_PENALTY)
	if bool(state["rested"]):
		mod += RESTED_BONUS
		note = "%s: the cool-down had let the crowd recover, and they were fired up again (+%.2f crowd stars)." % [_label(index, main_event), RESTED_BONUS]
	elif fatigue > TIRED_FROM:
		var penalty: float = minf((fatigue - TIRED_FROM) * PENALTY_PER_POINT, MAX_PENALTY)
		if main_event:
			penalty = minf(penalty * MAIN_EVENT_FACTOR, MAX_PENALTY * MAIN_EVENT_FACTOR)
		mod -= penalty
		var run: int = maxi(int(state["hot_run"]), 1)
		note = "%s: the crowd was worn out after %s (-%.2f crowd stars)%s." % [
			_label(index, main_event), "a very hot match" if run == 1 else "%d hot matches in a row" % run, penalty,
			" - a cool-down match before it would have helped" if main_event else ""]
	if not notes.is_empty():
		note = " ".join(notes) + ((" " + note) if note != "" else "")
	return {"mod": mod, "note": note}


## Is this match a breather for the crowd: a Cool-Down, or any short match?
static func is_cool_down(match_data: Dictionary) -> bool:
	return MatchTypes.get_match_directive(match_data) == "Cool-Down" or Shows.get_match_minutes(match_data) <= COOL_DOWN_MINUTES


static func _average_work_rate(match_data: Dictionary) -> float:
	var total: float = 0.0
	var count: int = 0
	for wrestler_name in MatchTypes.get_participants(match_data):
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w != null:
			total += w.work_rate
			count += 1
	return total / count if count > 0 else 0.0


## The main event has just been run: the premium spot lifts everyone in it, the winners most. A Time-Limit Draw leaves nobody beaten, so everybody gets the winner's
## share - it takes something special to go to a draw in the main event. Returns a note for the show report.
static func apply_main_event(match_data: Dictionary) -> String:
	var is_draw: bool = MatchTypes.is_draw(match_data)
	var participants: Array[String] = MatchTypes.get_participants(match_data)
	var winners: Array[String] = participants if is_draw else MatchTypes.get_winning_side(match_data)
	for wrestler_name in participants:
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w == null:
			continue
		if winners.has(wrestler_name):
			w.popularity = clampi(w.popularity + MAIN_EVENT_WINNER_POPULARITY, 0, 100)
			w.momentum = clampi(w.momentum + MAIN_EVENT_MOMENTUM, -50, 50)
		else:
			w.popularity = clampi(w.popularity + MAIN_EVENT_LOSER_POPULARITY, 0, 100)
	if is_draw:
		return "Main event: a time-limit draw that left the crowd wanting more - the top spot lifted everyone in it."
	return "Main event: the top spot lifted everyone in it, and %s most of all." % MatchTypes.join_names(winners)


## A match has just been run: the crowd tires, recovers or is rested. Adds the note (if any) and a point on the crowd curve.
static func record(state: Dictionary, index: int, count: int, match_data: Dictionary, result: Dictionary, applied: Dictionary = {}) -> void:
	var crowd: float = float(result["crowd_reaction"])
	var directive: String = MatchTypes.get_match_directive(match_data)
	var main_event: bool = count >= 3 and index == count - 1
	var cool: bool = is_cool_down(match_data)
	if String(applied.get("note", "")) != "":
		(state["notes"] as Array[String]).append(String(applied["note"]))
	state["rested"] = false
	if cool:
		if float(state["fatigue"]) >= MIN_TIRED_TO_BE_RESTED:
			state["rested"] = true
			(state["notes"] as Array[String]).append("%s: the cool-down match gave a tired crowd a chance to recover." % _label(index, false))
		state["fatigue"] = 0.0
		state["hot_run"] = 0
		(state["recent"] as Array[float]).clear()
	elif crowd >= HOT:
		state["fatigue"] = float(state["fatigue"]) + (crowd - 2.5) * FATIGUE_PER_STAR
		state["hot_run"] = int(state["hot_run"]) + 1
	elif crowd <= EASY:
		state["fatigue"] = maxf(float(state["fatigue"]) - RECOVERY, 0.0)
		state["hot_run"] = 0
	if not cool:
		(state["recent"] as Array[float]).append(crowd)
	(state["curve"] as Array[Dictionary]).append({
		"label": _label(index, main_event, true), "crowd": crowd, "kind": "match", "main": main_event, "directive": directive,
	})


## A segment has just been run: a promo or an interview lets a tired crowd catch its breath (like a cool-down match), and every segment goes on the crowd curve.
static func record_segment(state: Dictionary, segment: Dictionary, stars: float) -> void:
	var kind: String = String(segment["kind"])
	if COOL_SEGMENTS.has(kind):
		if float(state["fatigue"]) >= MIN_TIRED_TO_BE_RESTED:
			state["rested"] = true
			(state["notes"] as Array[String]).append("The %s let a tired crowd catch its breath." % kind.to_lower())
		state["fatigue"] = 0.0
		state["hot_run"] = 0
		(state["recent"] as Array[float]).clear()
	record_angle(state, kind, stars)


## A post-match angle or other segment on the crowd curve (it doesn't tire the crowd).
static func record_angle(state: Dictionary, label: String, stars: float) -> void:
	(state["curve"] as Array[Dictionary]).append({"label": label, "crowd": stars, "kind": "angle", "main": false, "directive": ""})


static func _label(index: int, main_event: bool, short: bool = false) -> String:
	if short:
		return "Main event" if main_event else "Match %d" % (index + 1)
	return "The main event" if main_event else "Match %d" % (index + 1)
