extends RefCounted
class_name Matchups

## HOW OFTEN THE SAME MATCH HAS BEEN SEEN - pure logic, no UI, nothing extra is saved (it is worked out from the matches on completed shows, like Rivalries). A MATCHUP is the
## same pairing: the same wrestlers on the same sides, so one singles pair, or one team against another (a crowd match such as a battle royal has none). Dark matches don't count:
## nobody saw them. `classify` says what the crowd makes of a match booked now, and MatchEngine.book turns it into crowd stars:
##  - FIRST TIME: they have never met in the promotion: a fresh matchup, +FIRST_TIME_BONUS.
##  - STALE: the same pairing within STALE_DAYS, unless a storyline is behind it: the crowd has just seen it, -1.0 (a week ago) fading to -0.5 (four weeks ago).
##  - RUBBER MATCH: a long rivalry (RUBBER_MIN_MEETINGS or more meetings, wins within one of each other) whose last meeting was RUBBER_MIN_DAYS or more ago: +RUBBER_BONUS.
##  - otherwise FRESH: no effect.
## The match builder shows the same reading before you book (head_to_head_text), so the advisory and the engine can never disagree.

const STALE_DAYS: int = 28
const FIRST_TIME_BONUS: float = 0.25
const STALE_PENALTY_MAX: float = 1.0
const STALE_PENALTY_MIN: float = 0.5
const RUBBER_MIN_MEETINGS: int = 3
const RUBBER_MIN_DAYS: int = 60
const RUBBER_MAX_WIN_GAP: int = 1
const RUBBER_BONUS: float = 0.5


## The pairing as a key: each side's names sorted and joined, the sides sorted and joined. "" for a match with no pairing (a crowd match).
static func get_signature(sides: Array) -> String:
	if sides.size() < 2:
		return ""
	var parts: Array[String] = []
	var total: int = 0
	for side in sides:
		total += side.size()
		parts.append(_side_key(side))
	if total > Rivalries.MAX_PARTICIPANTS:
		return ""
	parts.sort()
	return "|".join(parts)


static func _side_key(side: Array) -> String:
	var names: Array[String] = []
	for wrestler_name in side:
		names.append(String(wrestler_name))
	names.sort()
	return "+".join(names)


## Every time this pairing has met on a completed show: {"count", "wins": {side key: wins} (a Time-Limit Draw counts towards neither), "draws", "last_day", "last_rating" (-1 if
## unrated), "last_show"}. count is 0 for a new pairing.
static func get_history(sides: Array) -> Dictionary:
	var history: Dictionary = {"count": 0, "wins": {}, "draws": 0, "last_day": -99999, "last_rating": -1.0, "last_show": ""}
	var signature: String = get_signature(sides)
	if signature == "":
		return history
	for show in GameState.events:
		if not show.is_completed or show.is_cancelled:
			continue
		for match_data in show.matches:
			var result: String = String(match_data["result"])
			if result == "" or result.begins_with("Match cancelled") or bool(match_data.get("dark", false)):
				continue
			if MatchTypes.is_royal(match_data["type"]) or get_signature(match_data["sides"]) != signature:
				continue
			history["count"] = int(history["count"]) + 1
			if MatchTypes.is_draw(match_data):
				history["draws"] = int(history["draws"]) + 1
			else:
				var winner_side: int = int(match_data["winner_side"])
				if winner_side >= 0 and winner_side < match_data["sides"].size():
					var key: String = _side_key(match_data["sides"][winner_side])
					history["wins"][key] = int(history["wins"].get(key, 0)) + 1
			if show.scheduled_total_days >= int(history["last_day"]):
				history["last_day"] = show.scheduled_total_days
				history["last_rating"] = float(match_data.get("rating", -1.0))
				history["last_show"] = show.show_name
	return history


## The crowd's reading of this pairing booked for `day` (0 = today): {"kind": "none" / "first" / "fresh" / "stale" / "rubber" / "storyline", "mod": crowd stars (+/-), "text": one sentence for
## the advisory, "note": one sentence for the match result and show report ("" when nothing is worth saying), "history", "related" (the storylines behind it)}.
static func classify(sides: Array, day: int = 0) -> Dictionary:
	var today: int = day if day > 0 else GameState.get_total_days_elapsed()
	var result: Dictionary = {"kind": "none", "mod": 0.0, "text": "", "note": "", "history": {}, "related": Storylines.find_related_sides(sides)}
	var history: Dictionary = get_history(sides)
	result["history"] = history
	if get_signature(sides) == "":
		return result
	var related: Array[Storyline] = result["related"]
	var count: int = int(history["count"])
	if count == 0:
		result["kind"] = "first"
		result["mod"] = FIRST_TIME_BONUS
		result["text"] = "First time this pairing has met in the promotion: the crowd is curious (+%.2f crowd stars)." % FIRST_TIME_BONUS
		result["note"] = "First-time encounter: the crowd was curious (+%.2f crowd stars)." % FIRST_TIME_BONUS
		return result
	var days_since: int = maxi(today - int(history["last_day"]), 0)
	var wins: Array = history["wins"].values()
	var most: int = 0
	var least: int = 0
	if wins.size() >= 1:
		most = int(wins.max())
		least = int(wins.min()) if wins.size() >= sides.size() else 0
	if count >= RUBBER_MIN_MEETINGS and most - least <= RUBBER_MAX_WIN_GAP and days_since >= RUBBER_MIN_DAYS:
		result["kind"] = "rubber"
		result["mod"] = RUBBER_BONUS
		result["text"] = "Rubber match: %d meetings and nearly level, %d days since the last: the fans have waited for this (+%.2f crowd stars)." % [count, days_since, RUBBER_BONUS]
		result["note"] = "Rubber match: a rivalry with %d meetings, nearly level, and the fans wanted it (+%.2f crowd stars)." % [count, RUBBER_BONUS]
		return result
	if days_since < STALE_DAYS:
		if not related.is_empty():
			result["kind"] = "storyline"
			result["text"] = "They met %d days ago, but %s is behind this one, so the crowd accepts it." % [days_since, related[0].storyline_name]
			return result
		var penalty: float = lerpf(STALE_PENALTY_MAX, STALE_PENALTY_MIN, clampf(float(days_since) / float(STALE_DAYS), 0.0, 1.0))
		result["kind"] = "stale"
		result["mod"] = -penalty
		result["text"] = "Stale: they met %d days ago with no storyline behind it - the crowd has just seen this (-%.2f crowd stars)." % [days_since, penalty]
		result["note"] = "Stale rematch: the same match only %d days ago flattened the crowd (-%.2f crowd stars)." % [days_since, penalty]
		return result
	result["kind"] = "fresh"
	result["text"] = "Fresh: they last met %d days ago." % days_since
	return result


## The advisory the match builder shows: the head-to-head record, when and how well they last met, and what the crowd will make of it. "" for a match with no pairing.
static func head_to_head_text(sides: Array, day: int = 0) -> String:
	if get_signature(sides) == "":
		return ""
	var reading: Dictionary = classify(sides, day)
	var history: Dictionary = reading["history"]
	var count: int = int(history["count"])
	var parts: Array[String] = []
	if count > 0:
		var record: String = "Met %s" % UITheme.plural(count, "time")
		if sides.size() == 2:
			var wins_a: int = int(history["wins"].get(_side_key(sides[0]), 0))
			var wins_b: int = int(history["wins"].get(_side_key(sides[1]), 0))
			var name_a: String = MatchTypes.describe_side(sides[0])
			var name_b: String = MatchTypes.describe_side(sides[1])
			if wins_a > wins_b:
				record = "%s lead%s %d-%d" % [name_a, "" if sides[0].size() > 1 else "s", wins_a, wins_b]
			elif wins_b > wins_a:
				record = "%s lead%s %d-%d" % [name_b, "" if sides[1].size() > 1 else "s", wins_b, wins_a]
			else:
				record = "Level at %d-%d" % [wins_a, wins_b]
			if int(history["draws"]) > 0:
				record += " (%s)" % UITheme.plural(int(history["draws"]), "draw")
		var last: String = "last met %s" % GameState.get_date_from_total_days(int(history["last_day"]))
		if float(history["last_rating"]) >= 0.0:
			last += " (%s)" % MatchEngine.format_star_rating(float(history["last_rating"]))
		parts.append("Head to head: %s, %s." % [record, last])
	parts.append(String(reading["text"]))
	return " ".join(parts)
