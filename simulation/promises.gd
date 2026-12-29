extends RefCounted
class_name Promises

## Promises you make to wrestlers - pure logic, no UI. Promise a wrestler a title shot (to
## keep them, to sign them cheaper, to calm them down) and it is written down on their
## profile with a deadline. Every week each open promise is checked against what really
## happened: KEEP it and they are thrilled (morale and opinion of you rise); BREAK it and
## they are furious (morale and opinion fall hard). You can only be held to what can be
## checked, so the promises are:
##
## - "title_shot": be booked in a title match within 12 weeks.
## - "main_event": be in the last match of a show within 12 weeks.
## - "title": win a championship within 26 weeks.
## - "work": work at least 6 matches within 12 weeks.
## - "sign": you will sign a particular person (a relative) within 8 weeks.
## (Phase 61) and three more:
## - "create_title": you will introduce a new championship within 26 weeks (any active title that didn't exist when it was made).
## - "ppv_main_event": the last match of a PPV or a flagship show within 12 weeks.
## - "beat_rival": they will beat a named rival (`target` - suggest_rival: their storyline opponent, else the most popular wrestler of
##   their division above them) with a clean finish within 16 weeks.
##
## A promise: {"kind", "text", "made_day", "deadline_day", "status" ("open" / "kept" /
## "broken"), "baseline_matches", "baseline_reigns", "target" (a name, for "sign" and "beat_rival"),
## "baseline_titles" (phase 61 - the title names when it was made, for "create_title")}.

const KINDS: Dictionary = {
	"title_shot": {"weeks": 12, "label": "A title shot", "text": "a title match within 12 weeks"},
	"main_event": {"weeks": 12, "label": "A main event", "text": "a main event within 12 weeks"},
	"title": {"weeks": 26, "label": "A championship", "text": "a championship within 26 weeks"},
	"work": {"weeks": 12, "label": "Regular work", "text": "at least 6 matches within 12 weeks"},
	"sign": {"weeks": 8, "label": "Sign a relative", "text": "to sign their relative within 8 weeks"},
	"create_title": {"weeks": 26, "label": "A new championship", "text": "a new championship created within 26 weeks"},
	"ppv_main_event": {"weeks": 12, "label": "A PPV main event", "text": "the main event of a PPV or flagship within 12 weeks"},
	"beat_rival": {"weeks": 16, "label": "A win over a rival", "text": "a clean win over a rival within 16 weeks"},
}
const WORK_MATCHES: int = 6
const KEEP_MORALE: int = 12
const KEEP_OPINION: int = 10
const BREAK_MORALE: int = 20
const BREAK_OPINION: int = 22
const MAX_HISTORY: int = 8


## The kinds you can offer in a negotiation or to talk someone out of leaving.
static func get_offerable_kinds() -> Array[String]:
	return ["title_shot", "main_event", "title", "work", "create_title", "ppv_main_event", "beat_rival"]


## Writes a promise down. Returns it. `target`: for "sign", the person's name; for "beat_rival", the rival ("" = suggest_rival's pick -
## and with nobody to suggest, any clean win over someone at least as popular counts).
static func make(w: Wrestler, kind: String, target: String = "") -> Dictionary:
	var info: Dictionary = KINDS[kind]
	var today: int = GameState.get_total_days_elapsed()
	if kind == "beat_rival" and target == "":
		target = suggest_rival(w)
	var text: String = "Promised %s" % String(info["text"])
	if kind == "sign":
		text = "Promised to sign %s within %d weeks" % [target, int(info["weeks"])]
	elif kind == "beat_rival" and target != "":
		text = "Promised a clean win over %s within %d weeks" % [Personas.display(target), int(info["weeks"])]
	var titles_now: Array[String] = []
	for title in GameState.titles:
		titles_now.append(title.title_name)
	var promise: Dictionary = {
		"kind": kind,
		"text": text,
		"made_day": today,
		"deadline_day": today + int(info["weeks"]) * 7,
		"status": "open",
		"baseline_matches": w.career_matches,
		"baseline_reigns": w.title_reigns.size(),
		"target": target,
		"baseline_titles": titles_now,
	}
	w.promises.append(promise)
	_trim(w)
	return promise


## Who a "beat_rival" promise names: the other side of their active Feud (or any two-person storyline), else the most popular healthy roster
## wrestler of their gender who is more popular than them. "" if there is nobody.
static func suggest_rival(w: Wrestler) -> String:
	for story in Storylines.get_for_wrestler(w.wrestler_name):
		if story.participants.size() == 2:
			return story.participants[1] if story.participants[0] == w.wrestler_name else story.participants[0]
	var best: Wrestler = null
	for other in GameState.roster:
		if other == w or other.gender != w.gender or other.is_injured or other.popularity <= w.popularity:
			continue
		if best == null or other.popularity > best.popularity:
			best = other
	return best.wrestler_name if best != null else ""


static func get_open(w: Wrestler) -> Array[Dictionary]:
	var open: Array[Dictionary] = []
	for promise in w.promises:
		if promise["status"] == "open":
			open.append(promise)
	return open


## "Promised a title match within 12 weeks - 5 weeks left".
static func describe(promise: Dictionary) -> String:
	var days_left: int = int(promise["deadline_day"]) - GameState.get_total_days_elapsed()
	match promise["status"]:
		"kept":
			return "%s - kept" % promise["text"]
		"broken":
			return "%s - broken" % promise["text"]
	return "%s - %s left" % [promise["text"], UITheme.plural(maxi(int(ceil(days_left / 7.0)), 0), "week")]


# --- Checking ---------------------------------------------------------------------------------------

## Has this promise been kept? (Only meaningful for an open one.)
static func is_fulfilled(w: Wrestler, promise: Dictionary) -> bool:
	var made: int = int(promise["made_day"])
	match promise["kind"]:
		"work":
			return w.career_matches - int(promise["baseline_matches"]) >= WORK_MATCHES
		"title":
			for title in Contracts.get_titles_held(w):
				if title.reign_start_total_days >= made:
					return true
			return w.title_reigns.size() > int(promise["baseline_reigns"])
		"title_shot":
			return _worked_match_since(w, made, true)
		"main_event":
			return _worked_match_since(w, made, false)
		"sign":
			return GameState.get_wrestler_by_name(String(promise["target"])) != null
		"create_title":
			var before: Array = promise.get("baseline_titles", [])
			for title in GameState.titles:
				if title.is_active and not before.has(title.title_name):
					return true
			return false
		"ppv_main_event":
			return _main_evented_big_show_since(w, made)
		"beat_rival":
			return _beat_rival_since(w, made, String(promise["target"]))
	return false


## (Phase 61) Did they work the last match of a PPV or a flagship show run since `since_day`?
static func _main_evented_big_show_since(w: Wrestler, since_day: int) -> bool:
	for show in GameState.events:
		if not show.is_completed or show.scheduled_total_days < since_day or not (show.show_type == "PPV" or show.is_flagship):
			continue
		var last_match: Dictionary = CardFlow.get_last_match(show)
		if last_match.is_empty() or String(last_match["result"]) == "" or String(last_match["result"]).begins_with("Match cancelled"):
			continue
		if MatchTypes.get_participants(last_match).has(w.wrestler_name):
			return true
	return false


## (Phase 61) Did they win a match with a clean finish over `rival` (on a losing side) since `since_day`? With no rival named, a clean win
## over anyone at least as popular as them counts.
static func _beat_rival_since(w: Wrestler, since_day: int, rival: String) -> bool:
	for show in GameState.events:
		if not show.is_completed or show.scheduled_total_days < since_day:
			continue
		for match_data in show.matches:
			if String(match_data["result"]) == "" or String(match_data["result"]).begins_with("Match cancelled") or MatchTypes.is_draw(match_data):
				continue
			if not MatchTypes.is_clean_finish(MatchTypes.get_match_finish(match_data)):
				continue
			var sides: Array = match_data["sides"]
			var winner: int = int(match_data["winner_side"])
			if winner < 0 or winner >= sides.size() or not sides[winner].has(w.wrestler_name):
				continue
			for i in range(sides.size()):
				if i == winner:
					continue
				for loser_name in sides[i]:
					if rival != "" and loser_name == rival:
						return true
					if rival == "":
						var loser: Wrestler = GameState.get_wrestler_by_name(String(loser_name))
						if loser != null and loser.popularity >= w.popularity:
							return true
	return false


## Did they work a title match (or the show's last match) on a show run since `since_day`?
static func _worked_match_since(w: Wrestler, since_day: int, title_only: bool) -> bool:
	for show in GameState.events:
		if not show.is_completed or show.scheduled_total_days < since_day or show.matches.is_empty():
			continue
		var last_match: Dictionary = CardFlow.get_last_match(show)
		var candidates: Array = show.matches if title_only else ([last_match] if not last_match.is_empty() else [])
		for match_data in candidates:
			if match_data["result"] == "" or String(match_data["result"]).begins_with("Match cancelled"):
				continue
			if title_only and not match_data["is_title_match"]:
				continue
			if MatchTypes.get_participants(match_data).has(w.wrestler_name):
				return true
	return false


## Every Monday: keeps or breaks each promise that has come to a head.
static func weekly_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for w in GameState.roster:
		for promise in w.promises:
			if promise["status"] != "open":
				continue
			if is_fulfilled(w, promise):
				_resolve(w, promise, true)
			elif today >= int(promise["deadline_day"]):
				_resolve(w, promise, false)


static func _resolve(w: Wrestler, promise: Dictionary, kept: bool) -> void:
	promise["status"] = "kept" if kept else "broken"
	if kept:
		w.morale = mini(w.morale + KEEP_MORALE, 100)
		Contracts.change_opinion(w, KEEP_OPINION)
		Inbox.post("Talent", "%s is pleased" % w.wrestler_name,
			"You kept your word to %s (%s). They appreciate it." % [w.wrestler_name, String(promise["text"]).to_lower()],
			"wrestler:%s" % w.wrestler_name)
	else:
		w.morale = maxi(w.morale - BREAK_MORALE, 0)
		Contracts.change_opinion(w, -BREAK_OPINION)
		Inbox.post("Talent", "%s says you broke your promise" % w.wrestler_name,
			"You didn't keep your word to %s (%s). They are furious, and word will get round." % [w.wrestler_name, String(promise["text"]).to_lower()],
			"wrestler:%s" % w.wrestler_name)
		# Word gets round the locker room a little.
		for other in GameState.roster:
			if other != w:
				other.morale = maxi(other.morale - 1, 0)


## Keeps a wrestler's list of promises short: all the open ones plus the latest resolved.
static func _trim(w: Wrestler) -> void:
	while w.promises.size() > MAX_HISTORY:
		var dropped: bool = false
		for i in range(w.promises.size()):
			if w.promises[i]["status"] != "open":
				w.promises.remove_at(i)
				dropped = true
				break
		if not dropped:
			break
