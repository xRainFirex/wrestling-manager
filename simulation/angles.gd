extends RefCounted
class_name Angles

## POST-MATCH ANGLES - what happens after the bell: a beatdown, a run-in to make the save, a staredown. Pure logic, no UI. An angle is a SEGMENT on the show
## (Show.segments) with "after_match" (the index of the match it follows) and "helper", so it counts towards the running time like any segment. It runs
## straight after its match, works out who is who from how the match ACTUALLY ended (an audible can change the winner), is rated like a segment, and:
##  - builds HEAT in any storyline between the people involved (and counts as an encounter for the Feuds screen's rivalries, see Rivalries);
##  - moves morale, momentum and popularity: the aggressors look strong, the beaten are sympathetic (or buried), a saviour gets a big pop.
##
## - Post-Match Beatdown: the winning side attacks the losing side. No helper.
## - Run-In Save: after the beatdown, `helper` (someone not in the match) runs in to save the losers.
## - Staredown: the winner (the first of the winning side) and `helper` (someone not in the match) face off.
## A crowd match (battle royal ...) can only have a staredown. At most MAX_PER_MATCH angles follow any one match.

const KINDS: Array[String] = ["Post-Match Beatdown", "Run-In Save", "Staredown"]
const NEEDS_HELPER: Array[String] = ["Run-In Save", "Staredown"]
const HELPER_LABELS: Dictionary = {"Run-In Save": "Who runs in", "Staredown": "Who steps up"}
const MAX_PER_MATCH: int = 1
## Morale and momentum changes (popularity follows the rating).
const SAVIOUR_MORALE: int = 3
const SAVIOUR_MOMENTUM: int = 3
const BEATEN_MORALE: int = -2
const AGGRESSOR_MORALE: int = 2


static func is_angle(segment: Dictionary) -> bool:
	return segment.has("after_match") and int(segment["after_match"]) >= 0


## The angles booked after the match at `index`.
static func get_for_match(show: Show, index: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for segment in show.segments:
		if is_angle(segment) and int(segment["after_match"]) == index:
			found.append(segment)
	return found


## "" if an angle can be added after this match, or the reason it can't.
static func check_can_attach(show: Show, index: int) -> String:
	if index < 0 or index >= show.matches.size():
		return "That match isn't on the card."
	var match_data: Dictionary = show.matches[index]
	if String(match_data["result"]) != "":
		return "That match has already been run."
	if CardFlow.is_dark(match_data):
		return "A dark match has no post-match angle."
	if MatchTypes.is_draw(match_data):
		return "A time-limit draw has no post-match angle: nobody won."
	if get_for_match(show, index).size() >= MAX_PER_MATCH:
		return "That match already has a post-match angle."
	return ""


## The angle kinds this match can have (a crowd match only allows a staredown).
static func get_kinds_for(match_data: Dictionary) -> Array[String]:
	if MatchTypes.is_royal(String(match_data["type"])):
		return ["Staredown"] as Array[String]
	return KINDS.duplicate()


## Roster wrestlers who could run in or step up after this match: healthy, not in the match, not resting, walked out or being repackaged (and, on a branded
## show, on its brand).
static func get_helpers(show: Show, match_data: Dictionary) -> Array[Wrestler]:
	var in_match: Array[String] = MatchTypes.get_participants(match_data)
	var found: Array[Wrestler] = []
	for w in GameState.roster:
		if in_match.has(w.wrestler_name) or w.is_injured or w.is_resting or Resistance.is_walked_out(w) or Discipline.is_suspended(w) or Alignment.is_repackaging(w):
			continue
		if not Brands.belongs_on(w, show):
			continue
		found.append(w)
	return found


## Who is in an angle, as booked (from the PLANNED result; it is worked out again from the real result when the show runs).
static func get_people(kind: String, match_data: Dictionary, helper: String) -> Array[String]:
	var people: Array[String] = []
	var sides: Array = match_data["sides"]
	var winner_side: int = clampi(int(match_data["winner_side"]), 0, sides.size() - 1)
	if kind == "Staredown":
		people.append(String(sides[winner_side][0]))
	else:
		for wrestler_name in sides[winner_side]:
			people.append(String(wrestler_name))
		for i in range(sides.size()):
			if i != winner_side:
				for wrestler_name in sides[i]:
					people.append(String(wrestler_name))
	if helper != "" and not people.has(helper):
		people.append(helper)
	return people


## "" if this angle could be added, else what is wrong with it.
static func validate(show: Show, index: int, kind: String, helper: String) -> String:
	var reason: String = check_can_attach(show, index)
	if reason != "":
		return reason
	var match_data: Dictionary = show.matches[index]
	if not KINDS.has(kind):
		return "Pick an angle."
	if not get_kinds_for(match_data).has(kind):
		return "A %s can only have a staredown after it." % String(match_data["type"])
	if NEEDS_HELPER.has(kind):
		if helper == "":
			return "Pick who %s." % ("runs in" if kind == "Run-In Save" else "steps up")
		var w: Wrestler = GameState.get_wrestler_by_name(helper)
		if w == null:
			return "%s isn't on your roster." % helper
		if MatchTypes.get_participants(match_data).has(helper):
			return "%s is in the match." % helper
		if w.is_injured or w.is_resting or Resistance.is_walked_out(w) or Discipline.is_suspended(w) or Alignment.is_repackaging(w):
			return "%s isn't available." % helper
	elif helper != "":
		return "A beatdown needs nobody else."
	var brand_problem: String = Brands.check_card(show, get_people(kind, match_data, helper))
	if brand_problem != "":
		return brand_problem
	return ""


## The segment Dictionary for an angle (add it to show.segments yourself after validate()).
static func make(show: Show, index: int, kind: String, helper: String, minutes: int = 0) -> Dictionary:
	var match_data: Dictionary = show.matches[index]
	return {
		"storyline": "",
		"kind": kind,
		"wrestlers": get_people(kind, match_data, helper),
		"minutes": minutes if minutes > 0 else Shows.default_segment_minutes(kind),
		"result": "",
		"after_match": index,
		"helper": helper,
	}


## A match on the card was edited: its angles are worked out again from the new line-up, and one that no longer makes sense (its run-in is now in the match, say) is
## dropped. Returns the kinds that were dropped.
static func on_match_edited(show: Show, index: int) -> Array[String]:
	var dropped: Array[String] = []
	for angle in get_for_match(show, index):
		var position: int = show.segments.find(angle)
		show.segments.remove_at(position)
		var helper: String = String(angle.get("helper", ""))
		if validate(show, index, String(angle["kind"]), helper) != "":
			dropped.append(String(angle["kind"]))
			continue
		show.segments.insert(position, make(show, index, String(angle["kind"]), helper, int(angle["minutes"])))
	return dropped


## A match was taken off the card: its angles go with it, and the ones after later matches move up a place.
static func on_match_removed(show: Show, index: int) -> void:
	var keep: Array[Dictionary] = []
	for segment in show.segments:
		if is_angle(segment):
			var after: int = int(segment["after_match"])
			if after == index:
				continue
			if after > index:
				segment["after_match"] = after - 1
		keep.append(segment)
	show.segments = keep


## "After the match: A vs B" for the segments card ("" if this isn't an angle).
static func describe_position(show: Show, segment: Dictionary) -> String:
	var index: int = int(segment.get("after_match", -1))
	if index < 0 or index >= show.matches.size():
		return ""
	return "After the match: %s" % MatchTypes.describe_match(show.matches[index])


# --- Running an angle -------------------------------------------------------------------------------

## Runs an angle straight after its match. `match_data` has been run (its "result" and winner are final). Fills in the segment's "result" and returns
## {"ran": bool, "stars": float, "wrestlers": Array[Wrestler] (everyone who took part), "pairs": Array (of [a, b] names: who it built heat between)}.
static func run(segment: Dictionary, match_data: Dictionary) -> Dictionary:
	var kind: String = String(segment["kind"])
	var none: Dictionary = {"ran": false, "stars": 0.0, "wrestlers": [] as Array[Wrestler], "pairs": []}
	if String(match_data["result"]) == "" or String(match_data["result"]).begins_with("Match cancelled"):
		segment["result"] = "Segment cancelled - the match didn't take place."
		return none

	# Who is who, from how the match really ended.
	var sides: Array = match_data["sides"]
	var winner_side: int = int(match_data["winner_side"])
	var winners: Array[Wrestler] = []
	var losers: Array[Wrestler] = []
	for i in range(sides.size()):
		for wrestler_name in sides[i]:
			var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
			if w == null:
				continue
			if i == winner_side:
				winners.append(w)
			else:
				losers.append(w)
	var helper: Wrestler = null
	if NEEDS_HELPER.has(kind):
		helper = GameState.get_wrestler_by_name(String(segment.get("helper", "")))
		if helper == null:
			segment["result"] = "Segment cancelled - %s left the promotion." % String(segment.get("helper", "they"))
			return none
		if helper.is_injured or helper.is_resting or Resistance.is_walked_out(helper) or Discipline.is_suspended(helper) or Alignment.is_repackaging(helper):
			segment["result"] = "Segment cancelled - %s isn't available." % helper.wrestler_name
			return none

	# Aggressors must still be on their feet; the beaten can be hurt (they sell it).
	var aggressors: Array[Wrestler] = []
	for w in winners:
		if not w.is_injured and not Resistance.is_walked_out(w) and not Discipline.is_suspended(w) and not Alignment.is_repackaging(w):
			aggressors.append(w)
	if aggressors.is_empty():
		segment["result"] = "Segment cancelled - the winner was hurt."
		return none
	if kind != "Staredown" and losers.is_empty():
		segment["result"] = "Segment cancelled - there was nobody left to take part."
		return none

	# The two lead wrestlers rate it (a segment is rated on two people, so face vs heel counts).
	var lead_a: Wrestler = aggressors[0]
	var lead_b: Wrestler = null
	match kind:
		"Post-Match Beatdown":
			lead_b = losers[0]
		"Run-In Save":
			lead_a = helper
			lead_b = aggressors[0]
		_:
			lead_b = helper
	var rated: Array[Wrestler] = [lead_a, lead_b]
	var stars: float = Storylines.rate_segment(kind, rated)

	var today: int = GameState.get_total_days_elapsed()
	var pairs: Array = []
	var lines: Array[String] = ["%s: %s" % [kind, MatchEngine.format_star_rating(stars)]]
	var effect: float = stars - 2.5
	var workers: Array[Wrestler] = []
	# Heat goes to any running storyline between these two groups (worked out below).
	var groups: Array = []
	match kind:
		"Post-Match Beatdown":
			for w in aggressors:
				w.popularity = clampi(int(round(w.popularity + effect * 0.8)), 0, 100)
				w.morale = clampi(w.morale + AGGRESSOR_MORALE, 0, 100)
				w.momentum = clampi(w.momentum + 2, -50, 50)
				workers.append(w)
			for w in losers:
				# The beaten are buried a little - unless the fans feel for a hero.
				w.morale = clampi(w.morale + BEATEN_MORALE, 0, 100)
				w.momentum = clampi(w.momentum - 2, -50, 50)
				if w.disposition == "Face" and stars >= 3.0:
					w.popularity = clampi(w.popularity + 1, 0, 100)
				workers.append(w)
			for a in aggressors:
				for l in losers:
					pairs.append([a.wrestler_name, l.wrestler_name])
			lines.append("Note: %s beat down %s after the bell." % [MatchTypes.join_names(_names(aggressors)), MatchTypes.join_names(_names(losers))])
			groups = [_names(aggressors), _names(losers)]
		"Run-In Save":
			helper.popularity = clampi(helper.popularity + 2 + int(round(maxf(effect, 0.0))), 0, 100)
			helper.morale = clampi(helper.morale + SAVIOUR_MORALE, 0, 100)
			helper.momentum = clampi(helper.momentum + SAVIOUR_MOMENTUM, -50, 50)
			helper.last_match_day = today
			workers.append(helper)
			for w in aggressors:
				w.momentum = clampi(w.momentum - 1, -50, 50)
				workers.append(w)
			for w in losers:
				w.morale = clampi(w.morale + 1, 0, 100)
				workers.append(w)
			for a in aggressors:
				pairs.append([helper.wrestler_name, a.wrestler_name])
			lines.append("Note: %s ran in to save %s from %s." % [Personas.display_of(helper), MatchTypes.join_names(_names(losers)), MatchTypes.join_names(_names(aggressors))])
			groups = [[helper.wrestler_name], _names(aggressors)]
		_:
			for w in [lead_a, helper]:
				w.popularity = clampi(int(round(w.popularity + effect * 0.5)), 0, 100)
				w.morale = clampi(w.morale + 1, 0, 100)
				w.last_match_day = today
				workers.append(w)
			pairs.append([lead_a.wrestler_name, helper.wrestler_name])
			lines.append("Note: %s stared down %s." % [Personas.display_of(lead_a), Personas.display_of(helper)])
			groups = [[lead_a.wrestler_name], [helper.wrestler_name]]

	# Heat: a running storyline between the two groups takes the angle as one of its segments.
	var stories: Array[Storyline] = Storylines.find_related_sides(groups)
	for story in stories:
		lines.append_array(Storylines.register_angle(story, stars, kind))
	if stories.is_empty() and stars >= 3.5:
		lines.append("Note: the crowd wanted more - there's no storyline behind it, and a feud would make the most of this.")

	segment["result"] = "\n".join(lines)
	segment["stars"] = stars
	segment["pairs"] = pairs
	var unique: Array[Wrestler] = []
	for w in workers:
		if not unique.has(w):
			unique.append(w)
	return {"ran": true, "stars": stars, "wrestlers": unique, "pairs": pairs}


static func _names(group: Array) -> Array[String]:
	var names: Array[String] = []
	for w in group:
		names.append(w.wrestler_name)
	return names
