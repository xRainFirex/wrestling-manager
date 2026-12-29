extends RefCounted
class_name Rivalries

## Head-to-head history between wrestlers, worked out from the matches on
## completed shows - pure logic, no UI, nothing extra is saved. The Feuds screen
## displays it. A "rivalry" is any two wrestlers who have been on opposite sides
## of a match; the more they have fought (and the better those matches were)
## the more of a rivalry it is. Big crowd matches (battle royals...) don't count.

const MAX_PARTICIPANTS: int = 8
## Matches needed (and the average rating) before a rivalry is worth a feud.
const SUGGEST_MIN_MATCHES: int = 2
const SUGGEST_MIN_RATING: float = 3.0
const FEUD_KINDS: Array[String] = ["Feud", "Betrayal", "Title Chase", "Mask vs. Hair"]


## Every rivalry: [{"a", "b", "matches", "wins_a", "wins_b", "rating" (average
## stars, or -1 if none recorded), "last_day", "storyline" (Storyline or null)}],
## the best-known rivalries first.
static func get_all() -> Array[Dictionary]:
	var records: Dictionary = {}
	for show in GameState.events:
		if not show.is_completed:
			continue
		for match_data in show.matches:
			var result: String = match_data["result"]
			if result == "" or result.begins_with("Match cancelled"):
				continue
			if MatchTypes.is_royal(match_data["type"]) or MatchTypes.get_participants(match_data).size() > MAX_PARTICIPANTS:
				continue
			var sides: Array = match_data["sides"]
			var winner_side: int = int(match_data["winner_side"])
			var rating: float = float(match_data.get("rating", -1.0))
			var is_draw: bool = MatchTypes.is_draw(match_data)
			for i in range(sides.size()):
				for j in range(i + 1, sides.size()):
					for name_a in sides[i]:
						for name_b in sides[j]:
							_add(records, name_a, name_b, i == winner_side and not is_draw, j == winner_side and not is_draw, rating, show.scheduled_total_days, is_draw)
		# A post-match angle (a beatdown, a run-in, a staredown) is an encounter too: nobody wins it, but it builds the rivalry.
		for segment in show.segments:
			if not Angles.is_angle(segment) or not segment.has("pairs") or String(segment["result"]).begins_with("Segment cancelled"):
				continue
			for pair in segment["pairs"]:
				if pair[0] != pair[1]:
					_add(records, String(pair[0]), String(pair[1]), false, false, float(segment.get("stars", -1.0)), show.scheduled_total_days)

	var list: Array[Dictionary] = []
	for key in records:
		var record: Dictionary = records[key]
		record["rating"] = record["rating_total"] / record["rated"] if record["rated"] > 0 else -1.0
		record["storyline"] = _find_storyline(record["a"], record["b"])
		list.append(record)
	list.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if x["matches"] != y["matches"]:
			return x["matches"] > y["matches"]
		return x["rating"] > y["rating"]
	)
	return list


static func _add(records: Dictionary, name_a: String, name_b: String, a_won: bool, b_won: bool, rating: float, day: int, is_draw: bool = false) -> void:
	# The pair is stored in alphabetical order so it is the same either way round.
	var swap: bool = name_a > name_b
	var first: String = name_b if swap else name_a
	var second: String = name_a if swap else name_b
	var key: String = "%s|%s" % [first, second]
	if not records.has(key):
		records[key] = {"a": first, "b": second, "matches": 0, "wins_a": 0, "wins_b": 0, "draws": 0, "rating_total": 0.0, "rated": 0, "last_day": day}
	var record: Dictionary = records[key]
	record["matches"] += 1
	if is_draw:
		record["draws"] += 1
	var first_won: bool = b_won if swap else a_won
	var second_won: bool = a_won if swap else b_won
	if first_won:
		record["wins_a"] += 1
	if second_won:
		record["wins_b"] += 1
	if rating >= 0.0:
		record["rating_total"] += rating
		record["rated"] += 1
	record["last_day"] = maxi(int(record["last_day"]), day)


## The running feud-type storyline between two wrestlers, or null.
static func _find_storyline(name_a: String, name_b: String) -> Storyline:
	for story in Storylines.get_active():
		if FEUD_KINDS.has(story.kind) and story.participants.has(name_a) and story.participants.has(name_b):
			return story
	return null


## Running Feud / Betrayal / Title Chase storylines, hottest first.
static func get_active_feuds() -> Array[Storyline]:
	var feuds: Array[Storyline] = []
	for story in Storylines.get_active():
		if FEUD_KINDS.has(story.kind):
			feuds.append(story)
	feuds.sort_custom(func(x: Storyline, y: Storyline) -> bool: return x.heat > y.heat)
	return feuds


## The head-to-head record between two wrestlers ({} if they have never met).
static func get_record(name_a: String, name_b: String) -> Dictionary:
	for record in get_all():
		if (record["a"] == name_a and record["b"] == name_b) or (record["a"] == name_b and record["b"] == name_a):
			return record
	return {}


## Rivalries the crowd would buy as a feud: they have met a few times, those
## matches were good, both are on the roster and nothing is running between them.
static func get_suggestions() -> Array[Dictionary]:
	var suggestions: Array[Dictionary] = []
	for record in get_all():
		if record["storyline"] != null or int(record["matches"]) < SUGGEST_MIN_MATCHES:
			continue
		if float(record["rating"]) >= 0.0 and float(record["rating"]) < SUGGEST_MIN_RATING:
			continue
		var pair: Array[String] = [record["a"], record["b"]]
		if Storylines.check_can_start("Feud", pair) == "":
			suggestions.append(record)
	return suggestions
