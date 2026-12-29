extends RefCounted
class_name CardFlow

## THE SHAPE OF A CARD - pure logic, no UI. A show's matches (Show.matches) and segments (Show.segments) are two lists, but the show runs as ONE running order:
##  - Each match and segment carries an "order" number (lower runs first). An entry with no "order" (older data, or one a test appended directly) falls back to the old
##    way - segments first, then matches, in the order they were booked - after everything that has one. `assign_orders` writes explicit numbers; the up / down buttons on
##    the event page swap two of them (`move`). A post-match angle is not in the order: it belongs to its match (Show.segments entry with "after_match") and runs straight after it.
##  - A match can be a DARK MATCH ("dark": true): on a TV Show, PPV or Main Event it runs BEFORE the broadcast, is left out of the running time and the show's rating, builds
##    almost nothing (a small popularity and chemistry effect: see MatchEngine.book "dark"), and is a safe place to try a prospect. Dark matches always sort first.
##  - Empty SLOTS (Show.slots) are the places a card template (`auto_fill`) or a copy of the last show's layout (`copy_last_layout`) leaves for you to fill (`fill_slot`).
##  - DOUBLE BOOKINGS (`get_double_bookings`): a wrestler in more than one match or physical segment on the night; the second appearance costs condition and risks injury
##    (see the event page's _run_show and MatchEngine.book "double"), and the crowd tires of seeing them (`get_double_crowd_penalty`).
##  - `get_warnings` is what the event page shows an unrun card: double bookings, a possible death spot before the main event, empty slots
##    - and (phase 68) a one-night tournament bout placed before the bout that decides its line-up. `move`, `move_to` and `set_dark` refuse
##    (and undo) a change that would newly cause that (see Tournaments.check_card_order).

const DARK_TYPES: Array[String] = ["TV Show", "PPV", "Main Event"]
## Segments where a wrestler is not really working: they don't count towards a double booking (and a Promo or Interview cools a crowd down: see Pacing).
const TALKING_SEGMENTS: Array[String] = ["Promo", "Interview", "Press Conference", "Group Promo"]
const DOUBLE_CROWD_PENALTY: float = 0.15
const MAX_DOUBLE_CROWD_PENALTY: float = 0.30

## What each kind of show's template lays out (see auto_fill).
const TEMPLATES: Dictionary = {
	"House Show": ["Opener Match", "Midcard Match", "Promo", "Midcard Match", "Main Event"],
	"TV Show": ["Opener Match", "Promo", "Midcard Match", "Interview", "Main Event"],
	"Web Show": ["Opener Match", "Promo", "Main Event"],
	"PPV": ["Dark Match", "Opener Match", "Midcard Match", "Promo", "Midcard Match", "Interview", "Semi-Main Event", "Main Event"],
	"Main Event": ["Dark Match", "Opener Match", "Midcard Match", "Promo", "Midcard Match", "Interview", "Semi-Main Event", "Main Event"],
}
const DEFAULT_TEMPLATE: Array[String] = ["Opener Match", "Midcard Match", "Main Event"]


# --- The running order -----------------------------------------------------------------------------------

static func allows_dark(show: Show) -> bool:
	return DARK_TYPES.has(show.show_type)


static func is_dark(match_data: Dictionary) -> bool:
	return bool(match_data.get("dark", false))


## Everything that runs, in order: [{"kind": "match" / "segment" / "slot", "entry": Dictionary, "index": int (in its own list), "dark": bool, "key": float}]. Dark matches
## come first. Post-match angles are not listed (they follow their match); empty slots are listed only when `include_slots`.
static func get_running_order(show: Show, include_slots: bool = false) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for i in range(show.segments.size()):
		var segment: Dictionary = show.segments[i]
		if Angles.is_angle(segment):
			continue
		items.append({"kind": "segment", "entry": segment, "index": i, "dark": false, "key": float(segment["order"]) if segment.has("order") else 1000.0 + i})
	for i in range(show.matches.size()):
		var match_data: Dictionary = show.matches[i]
		items.append({"kind": "match", "entry": match_data, "index": i, "dark": is_dark(match_data), "key": float(match_data["order"]) if match_data.has("order") else 2000.0 + i})
	if include_slots:
		for i in range(show.slots.size()):
			var slot: Dictionary = show.slots[i]
			items.append({"kind": "slot", "entry": slot, "index": i, "dark": bool(slot.get("dark", false)), "key": float(slot["order"]) if slot.has("order") else 3000.0 + i})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["dark"] != b["dark"]:
			return a["dark"]
		if a["key"] != b["key"]:
			return a["key"] < b["key"]
		return int(a["index"]) < int(b["index"]))
	return items


## Writes an explicit "order" on everything (matches, segments and slots), 0, 1, 2 ... in the order they currently run.
static func assign_orders(show: Show) -> void:
	var items: Array[Dictionary] = get_running_order(show, true)
	for i in range(items.size()):
		items[i]["entry"]["order"] = i


## Gives a new match or segment the last place on the card (call before adding it to the show).
static func place_at_end(show: Show, entry: Dictionary) -> void:
	assign_orders(show)
	entry["order"] = get_running_order(show, true).size()


static func _index_of(items: Array[Dictionary], entry: Dictionary) -> int:
	for i in range(items.size()):
		if is_same(items[i]["entry"], entry):
			return i
	return -1


## Moves an entry one place earlier (`delta` -1) or later (+1) among the entries of its own section (the pre-show, or the show). "" or why it can't.
static func move(show: Show, entry: Dictionary, delta: int) -> String:
	if show.is_completed or show.is_cancelled:
		return "That show is over."
	assign_orders(show)
	var items: Array[Dictionary] = get_running_order(show, true)
	var i: int = _index_of(items, entry)
	if i < 0:
		return "That isn't on the card."
	var j: int = i + delta
	if j < 0 or j >= items.size() or items[j]["dark"] != items[i]["dark"]:
		return "It is already %s." % ("first" if delta < 0 else "last")
	var before: String = Tournaments.check_card_order(show)
	var snapshot: Array = _snapshot_orders(items)
	var first_order: int = int(items[i]["entry"]["order"])
	items[i]["entry"]["order"] = int(items[j]["entry"]["order"])
	items[j]["entry"]["order"] = first_order
	return _keep_tournament_order(show, before, snapshot)


## (Phase 68) Every entry's "order", so a reordering can be undone.
static func _snapshot_orders(items: Array[Dictionary]) -> Array:
	var snapshot: Array = []
	for item in items:
		snapshot.append([item["entry"], item["entry"].get("order", -1)])
	return snapshot


## (Phase 68) After a reordering: if it put a one-night tournament bout before the bout that decides its line-up (a problem the card didn't
## already have - `before`), it is undone and the reason returned. "" if it stands.
static func _keep_tournament_order(show: Show, before: String, snapshot: Array) -> String:
	var after: String = Tournaments.check_card_order(show)
	if after == "" or after == before:
		return ""
	for pair in snapshot:
		pair[0]["order"] = pair[1]
	return after


## Moves an entry straight to where `target` is (phase 60 - drag and drop on the event page): the ones in between shift up or down by one.
## Only within its own section (the pre-show, or the show). "" or why it can't.
static func move_to(show: Show, entry: Dictionary, target: Dictionary) -> String:
	if show.is_completed or show.is_cancelled:
		return "That show is over."
	if is_same(entry, target):
		return ""
	assign_orders(show)
	var items: Array[Dictionary] = get_running_order(show, true)
	var from: int = _index_of(items, entry)
	var to: int = _index_of(items, target)
	if from < 0 or to < 0:
		return "That isn't on the card."
	if items[from]["dark"] != items[to]["dark"]:
		return "The pre-show and the main card are reordered separately (use Dark match to move a match between them)."
	var before: String = Tournaments.check_card_order(show)
	var snapshot: Array = _snapshot_orders(items)
	var moving: Dictionary = items[from]
	items.remove_at(from)
	items.insert(to, moving)
	for i in range(items.size()):
		items[i]["entry"]["order"] = i
	return _keep_tournament_order(show, before, snapshot)


## Puts a match in the pre-show (dark) or back on the main card. "" or why it can't.
static func set_dark(show: Show, match_data: Dictionary, dark: bool) -> String:
	if String(match_data["result"]) != "":
		return "That match has already been run."
	# (Phase 68) The pre-show runs first: moving a match in or out of it mustn't put a tournament bout before the one that decides it.
	var before: String = Tournaments.check_card_order(show)
	if not dark:
		match_data.erase("dark")
		var after_main: String = Tournaments.check_card_order(show)
		if after_main != "" and after_main != before:
			match_data["dark"] = true
			return after_main
		return ""
	var problem: String = check_can_dark(show, match_data)
	if problem != "":
		return problem
	match_data["dark"] = true
	var after_dark: String = Tournaments.check_card_order(show)
	if after_dark != "" and after_dark != before:
		match_data.erase("dark")
		return after_dark
	return ""


## "" or why this match can't go in the pre-show.
static func check_can_dark(show: Show, match_data: Dictionary) -> String:
	if not allows_dark(show):
		return "A %s has no pre-show slot: dark matches are for TV Shows and pay-per-views." % show.show_type
	if bool(match_data["is_title_match"]):
		return "A dark match can't be for a title."
	if not Angles.get_for_match(show, show.matches.find(match_data)).is_empty():
		return "Take its post-match angle off first: a dark match has none."
	return ""


## The matches on the main card (not the pre-show), in running order, that haven't been cancelled.
static func get_main_card_matches(show: Show) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for item in get_running_order(show):
		if item["kind"] == "match" and not item["dark"] and not String(item["entry"]["result"]).begins_with("Match cancelled"):
			found.append(item["entry"])
	return found


## The last match of the main card (the main event when there are three or more), or {}.
static func get_last_match(show: Show) -> Dictionary:
	var matches: Array[Dictionary] = get_main_card_matches(show)
	return matches[-1] if not matches.is_empty() else {}


# --- Double bookings ------------------------------------------------------------------------------------------

## Wrestlers booked more than once on the night (in a match, the pre-show included, or a physical segment): [{"wrestler": name, "count": int}].
static func get_double_bookings(show: Show) -> Array[Dictionary]:
	var counts: Dictionary = {}
	for match_data in show.matches:
		if String(match_data["result"]).begins_with("Match cancelled"):
			continue
		for wrestler_name in MatchTypes.get_participants(match_data):
			counts[wrestler_name] = int(counts.get(wrestler_name, 0)) + 1
	for segment in show.segments:
		if Angles.is_angle(segment) or TALKING_SEGMENTS.has(String(segment["kind"])) or String(segment["result"]).begins_with("Segment cancelled"):
			continue
		for wrestler_name in segment["wrestlers"]:
			counts[wrestler_name] = int(counts.get(wrestler_name, 0)) + 1
	var found: Array[Dictionary] = []
	for wrestler_name in counts:
		if int(counts[wrestler_name]) > 1:
			found.append({"wrestler": wrestler_name, "count": int(counts[wrestler_name])})
	return found


## Crowd stars a match loses because it features wrestlers the crowd has already seen tonight (`doubles`: their names).
static func get_double_crowd_penalty(doubles: Array) -> float:
	return -minf(doubles.size() * DOUBLE_CROWD_PENALTY, MAX_DOUBLE_CROWD_PENALTY)


# --- Warnings -----------------------------------------------------------------------------------------------------

## What is wrong with an unrun card, for the event page: [{"kind": "double" / "death_spot" / "slots", "text": String}].
static func get_warnings(show: Show) -> Array[Dictionary]:
	var warnings: Array[Dictionary] = []
	for entry in get_double_bookings(show):
		warnings.append({"kind": "double", "text": "%s is booked %d times tonight: expect fatigue, a higher injury risk and a crowd that has seen enough of them." % [Personas.display(String(entry["wrestler"])), int(entry["count"])]})
	var spot: String = get_death_spot_risk(show)
	if spot != "":
		warnings.append({"kind": "death_spot", "text": spot})
	if not show.slots.is_empty():
		warnings.append({"kind": "slots", "text": "%s still empty on the card." % UITheme.plural(show.slots.size(), "slot") + (" They won't run until you fill them." if show.slots.size() > 0 else "")})
	# (Phase 68) A one-night tournament bout that would come up before its line-up is decided (it would be called off on the night).
	for problem in Tournaments.get_card_problems(show):
		warnings.append({"kind": "tournament", "text": problem})
	return warnings


## "" or a warning that the two matches straight before the main event are both spectacles (a stipulation match, or a crowd of four or more), with no promo,
## interview or short match between them and the main event to let the crowd breathe - a DEATH SPOT (see Pacing).
static func get_death_spot_risk(show: Show) -> String:
	var items: Array[Dictionary] = []
	for item in get_running_order(show):
		if not item["dark"] and not (item["kind"] == "match" and String(item["entry"]["result"]).begins_with("Match cancelled")):
			items.append(item)
	# The last item that is a match is the main event (with three or more matches).
	var match_positions: Array[int] = []
	for i in range(items.size()):
		if items[i]["kind"] == "match":
			match_positions.append(i)
	if match_positions.size() < 3:
		return ""
	var main_position: int = match_positions[-1]
	var before_one: int = match_positions[-2]
	var before_two: int = match_positions[-3]
	# Anything that isn't a match between them and the main event is a chance for the crowd to breathe.
	if before_one != main_position - 1 or before_two != before_one - 1:
		return ""
	if not (_is_spectacle(items[before_one]["entry"]) and _is_spectacle(items[before_two]["entry"])):
		return ""
	if Shows.get_match_minutes(items[before_one]["entry"]) <= Pacing.COOL_DOWN_MINUTES:
		return ""
	return "Two spectacle matches in a row straight before the main event: the crowd may be spent by then (a death spot). A promo, an interview or a short match in between would help."


## A match that takes a lot out of a crowd: a stipulation match, or four or more wrestlers in it.
static func _is_spectacle(match_data: Dictionary) -> bool:
	return String(match_data["stipulation"]) != "Standard" or MatchTypes.get_participants(match_data).size() >= 4


# --- Templates and slots ------------------------------------------------------------------------------------------

static func get_template(show_type: String) -> Array[String]:
	var labels: Array[String] = []
	for label in TEMPLATES.get(show_type, DEFAULT_TEMPLATE):
		labels.append(String(label))
	return labels


## "" or why the card can't take a template (it must be an unrun show with nothing booked yet).
static func check_can_template(show: Show) -> String:
	if show.is_completed or show.is_cancelled:
		return "That show is over."
	if not show.matches.is_empty() or not show.segments.is_empty() or not show.slots.is_empty():
		return "The card already has something on it."
	return ""


static func _make_slot(label: String, order: int) -> Dictionary:
	var kind: String = "match"
	if label == "Promo" or label == "Interview":
		kind = label
	return {"kind": kind, "label": label, "order": order, "dark": label == "Dark Match"}


## Lays out this kind of show's usual structure as empty slots, ready for talent (a Dark Match slot only where the show allows one). "" or why not.
static func auto_fill(show: Show) -> String:
	var problem: String = check_can_template(show)
	if problem != "":
		return problem
	var order: int = 0
	for label in get_template(show.show_type):
		if label == "Dark Match" and not allows_dark(show):
			continue
		show.slots.append(_make_slot(label, order))
		order += 1
	return ""


## The show whose layout "Copy last week's layout" would use: the most recent earlier show of the same weekly series (or, for a one-off, the same kind of show) that was run.
static func find_last_layout(show: Show) -> Show:
	var best: Show = null
	for other in GameState.events:
		if other == show or not other.is_completed or other.is_cancelled or other.scheduled_total_days >= show.scheduled_total_days:
			continue
		var same: bool = other.series_name == show.series_name if show.series_name != "" else (other.show_type == show.show_type and other.series_name == "")
		if not same:
			continue
		if best == null or other.scheduled_total_days > best.scheduled_total_days:
			best = other
	return best


## Copies the shape (not the wrestlers) of the last show onto an empty card as slots. "" or why not.
static func copy_last_layout(show: Show) -> String:
	var problem: String = check_can_template(show)
	if problem != "":
		return problem
	var source: Show = find_last_layout(show)
	if source == null:
		return "There is no earlier show to copy."
	var items: Array[Dictionary] = get_running_order(source)
	var main_matches: Array[Dictionary] = get_main_card_matches(source)
	var order: int = 0
	for item in items:
		if item["kind"] == "match":
			var label: String = "Midcard Match"
			if item["dark"]:
				if not allows_dark(show):
					continue
				label = "Dark Match"
			elif not main_matches.is_empty() and is_same(main_matches[0], item["entry"]):
				label = "Opener Match"
			elif main_matches.size() >= 3 and is_same(main_matches[-1], item["entry"]):
				label = "Main Event"
			show.slots.append(_make_slot(label, order))
		else:
			show.slots.append(_make_slot(String(item["entry"]["kind"]), order))
		order += 1
	return ""


## A slot has been filled with a new match or segment: it takes the slot's place on the card and the slot goes.
static func fill_slot(show: Show, slot: Dictionary, entry: Dictionary) -> void:
	entry["order"] = int(slot.get("order", 0))
	if entry.has("type") and bool(slot.get("dark", false)) and allows_dark(show) and not bool(entry.get("is_title_match", false)):
		entry["dark"] = true
	for i in range(show.slots.size()):
		if is_same(show.slots[i], slot):
			show.slots.remove_at(i)
			return


static func remove_slot(show: Show, slot: Dictionary) -> void:
	for i in range(show.slots.size()):
		if is_same(show.slots[i], slot):
			show.slots.remove_at(i)
			return
