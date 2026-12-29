extends Node

## Autoload (singleton). Register this in Project Settings > Autoload, same
## way GameState was registered.
##
## MainLayout registers its ContentArea with this on startup. Any script,
## anywhere, can then call UIManager.show_screen(...) to change what's
## displayed, without needing a direct reference to MainLayout itself.
##
## NAVIGATION IS BROWSER-STYLE. Every move to a new screen (a sidebar section or a drill-in
## detail page) pushes the screen you leave onto `history_back` and clears `history_forward`;
## go_back() / go_forward() walk the two stacks, and jump() moves several steps at once (the
## top bar's back / forward buttons show the last few pages in a right-click menu). Each
## history entry remembers WHAT was open, not just which scene: the selected wrestler / title /
## show / staff member / group / storyline (so Back from a wrestler's profile to the previous
## wrestler's works) and which tab the screen was on. Entries whose object no longer exists
## (a deleted title, a show that was removed) are silently skipped.
##
## A screen with tabs keeps its current tab in `screen_tabs` through get_tab() / set_tab(),
## so leaving and coming back reopens the same tab.

## Emitted whenever the displayed screen changes, with its scene path.
## MainLayout listens to this to keep the sidebar highlight in step and to re-check
## whether the top bar's main button should say "Go to Show".
signal screen_changed(scene_path: String)

## Emitted whenever the back / forward stacks change, so the top bar can enable or disable
## its two buttons.
signal history_changed

## Emitted when what the top bar's search block should show about the current page changes (a screen set its context, or its tab changed).
signal context_changed

## Emitted by any screen that changes data the top bar depends on (e.g.
## scheduling a new show) - MainLayout listens and re-checks whether the
## pill button should say "Go to Show".
signal topbar_refresh_requested

const COMING_SOON_PATH: String = "res://ui/screens/coming_soon_screen.tscn"
## The most pages kept in each direction.
const MAX_HISTORY: int = 50

## Emitted by show_toast(). MainLayout listens and shows a brief message at
## the bottom of the window.
signal toast_requested(message: String, is_error: bool)

## (After phase 89) The Settings popup changed the navigation style (Settings "nav_style": top bar or sidebar); MainLayout swaps them.
signal navigation_style_changed

## (After phase 103) The Settings popup changed the colour theme (Settings "theme"). Every screen bakes its colours in as it is built, so
## MainLayout rebuilds the whole interface: it sets `rebuild_pending` and reloads its scene, and the new MainLayout reopens the page you
## were on (reopen_current) instead of the main menu. GameState and the history here are autoloads, so nothing in the game is lost.
signal theme_changed
var rebuild_pending: bool = false

var content_area: Control = null
## Where modal overlays (OverlayPanel: the match builder, the segment popup...) are put so they cover the whole window. Registered by MainLayout.
var overlay_host: Control = null
var current_path: String = ""
## Pages you can go back to, oldest first / the most recent last. Each entry is
## {"path": String, "label": String, "state": {"wrestler", "title", "event", "staff", "faction",
## "storyline" (the selected objects), "tab": String}}.
var history_back: Array[Dictionary] = []
## Pages you left with Back, most recent last.
var history_forward: Array[Dictionary] = []
## Scene path -> the tab that screen was last showing.
var screen_tabs: Dictionary = {}

## (Phase 88; made generic in phase 91) FULL-PAGE BOOKING - the Match Builder (MatchBuilderScreen) and the Segment Builder
## (SegmentBuilderScreen). A booking page is a page like any other, so it can't hand what it built back through a signal - the event screen
## that opened it is freed when it opens. open_booking_page() leaves the request here ({"path", "show", ...the page's own keys}), and
## finish_booking_page() leaves the result (the request plus what was built - {"match"} or {"segment"}; nothing = cancelled) for the event
## screen to pick up (take_booking_result) when Back reopens it. open_match_builder / open_segment_builder and friends are the two pages'
## shorthands.
const MATCH_BUILDER_PATH: String = "res://ui/screens/match_builder_screen.tscn"
const SEGMENT_BUILDER_PATH: String = "res://ui/screens/segment_builder_screen.tscn"
## (Phase 92) The Group Builder (tag teams, trios and stables) uses the same hand-off: its request is {"kinds", "faction"}, and it makes the
## group itself, so it only goes Back (finish_booking_page({})).
const GROUP_BUILDER_PATH: String = "res://ui/screens/group_builder_screen.tscn"
const BOOKING_PAGES: Array[String] = [MATCH_BUILDER_PATH, SEGMENT_BUILDER_PATH, GROUP_BUILDER_PATH]
var booking_request: Dictionary = {}
var booking_result: Dictionary = {}

var _current_entry: Dictionary = {}
## What the current page says about itself for the top bar (see set_context): {"title", "subtitle"}; empty = use the defaults.
var _context: Dictionary = {}


## Called once by MainLayout._ready() - tells UIManager where new screens
## should be added.
func register_content_area(area: Control) -> void:
	content_area = area


func register_overlay_host(host: Control) -> void:
	overlay_host = host


## Call this after changing data the top bar might care about (like
## GameState.events) without navigating to a new screen - navigation
## alone triggers screen_changed, but staying on the same screen doesn't.
func request_topbar_refresh() -> void:
	topbar_refresh_requested.emit()


## Shows a brief non-blocking message ("Game saved") that fades away on its
## own. Any script can call this. is_error tints it red.
func show_toast(message: String, is_error: bool = false) -> void:
	toast_requested.emit(message, is_error)
	# (Phase 97) A chime - or a thud for an error or refusal (SoundManager).
	SoundManager.play_ui("error" if is_error else "toast")


# --- Tabs ---------------------------------------------------------------------------------------

## The tab a screen last showed (`default_tab` the first time).
func get_tab(scene_path: String, default_tab: String) -> String:
	return String(screen_tabs.get(scene_path, default_tab))


func set_tab(scene_path: String, tab_name: String) -> void:
	screen_tabs[scene_path] = tab_name
	if scene_path == current_path:
		context_changed.emit()


# --- What the top bar shows ------------------------------------------------------------------------

## (Phase 66) Every page's heading lives in the top bar, never in the scene: `[CATEGORY]  Name  •  Subtitle / Tab`. A screen tells the top bar
## what it is showing - `title` is the name ("Jack Steele", or the screen's own name for a section such as "Roster"), `subtitle` a short line
## about it ("ACW World Heavyweight Champion - 34 yrs", "32 wrestlers - 3 champions"), `category` the kind of page ("Wrestler"; "" = worked
## out from the scene - see CATEGORY_NAMES). Call it from the screen's _ready() / rebuild function; it is cleared whenever a new page opens.
## See Breadcrumb for ready-made ones (set_crumb) for wrestlers, titles, storylines, groups, staff and shows.
func set_context(title: String, subtitle: String = "", category: String = "") -> void:
	_context = {"title": title, "subtitle": subtitle, "category": category}
	context_changed.emit()


## set_context from a Breadcrumb Dictionary ({"category", "title", "subtitle"}).
func set_crumb(crumb: Dictionary) -> void:
	set_context(String(crumb.get("title", "")), String(crumb.get("subtitle", "")), String(crumb.get("category", "")))


## The category a page falls under when its screen doesn't name one: detail pages by what they show, anything else by the screen's own name.
const CATEGORY_NAMES: Dictionary = {
	"wrestler_detail_screen": "Wrestler", "title_detail_screen": "Championship", "event_detail_screen": "Show",
	"staff_detail_screen": "Staff", "faction_detail_screen": "Group", "storyline_detail_screen": "Storyline", "profile_screen": "Booker",
}


## The context to display, standardised as {"category" (upper case), "title", "subtitle"}:
## - the category is the screen's (or CATEGORY_NAMES', or the screen's own name);
## - on a section page whose name only repeats the category ("ROSTER - Roster"), the open tab becomes the name ("ROSTER - Overview") -
##   or, with no tabs, the subtitle does;
## - the open tab is otherwise added to the subtitle ("ACW World Champion - 34 yrs  •  Career History").
## (Phase 71) Plus "heading" and "detail", the unified search header's two lines: a section page keeps its own name as the heading
## ("Roster") with the tab and the summary under it; any other page its title, over the subtitle and the tab.
func get_context() -> Dictionary:
	var screen_name: String = _label_for(current_path, _capture_selection()) if current_path != "" else ""
	var basename: String = current_path.get_file().get_basename()
	var category: String = String(_context.get("category", ""))
	if category == "":
		category = String(CATEGORY_NAMES.get(basename, screen_name))
	var title: String = String(_context.get("title", ""))
	var subtitle: String = String(_context.get("subtitle", ""))
	if title == "":
		title = screen_name if not CATEGORY_NAMES.has(basename) else String(_current_entry.get("label", screen_name))
	var tab: String = String(screen_tabs.get(current_path, ""))
	# (Phase 71) The unified search header's two lines, as FM24 has them: the page's own name in bold ("Roster", "Inbox" - or the thing
	# being read, "Jack Steele") over what it is showing ("Overview  •  32 wrestlers - 3 champions").
	var heading: String = title
	var details: Array[String] = []
	if title.to_lower() == category.to_lower():
		heading = screen_name if screen_name != "" else title
		if tab != "":
			details.append(tab)
		if subtitle != "":
			details.append(subtitle)
	else:
		if subtitle != "":
			details.append(subtitle)
		if tab != "" and tab != title and tab != subtitle:
			details.append(tab)
	var detail: String = "  •  ".join(details)
	if title.to_lower() == category.to_lower():
		if tab != "":
			title = tab
			tab = ""
		elif subtitle != "":
			title = subtitle
			subtitle = ""
	if tab != "" and tab != title and tab != subtitle:
		subtitle = tab if subtitle == "" else "%s  •  %s" % [subtitle, tab]
	return {"category": category.to_upper(), "title": title, "subtitle": subtitle, "heading": heading, "detail": detail}


# --- Going somewhere ------------------------------------------------------------------------------

## Switches to a top-level section (a sidebar item or the startup screen). Now the same as
## show_screen(): it is a page in the history like any other.
func show_section(scene_path: String) -> void:
	show_screen(scene_path)


## Clears the content area and instances a new screen scene into it, remembering the screen
## we leave so Back can return to it. Opening the page that is already showing (with the same
## selection) just refreshes it, without adding a history entry.
func show_screen(scene_path: String) -> void:
	var same_page: bool = scene_path == current_path and not _current_entry.is_empty() and _same_selection(_current_entry["state"], _capture_selection())
	if not same_page:
		_leave_current()
		history_forward.clear()
	_open(scene_path)


## Returns to the page before this one. Does nothing if there is none.
func go_back() -> void:
	jump(true, 1)


## Returns to the page you last went Back from. Does nothing if there is none.
func go_forward() -> void:
	jump(false, 1)


func can_go_back() -> bool:
	_purge_invalid()
	return not history_back.is_empty()


func can_go_forward() -> bool:
	_purge_invalid()
	return not history_forward.is_empty()


## Moves `steps` pages back (or forward): the page you are on and every page in between are
## kept, in order, on the opposite stack. Only the last page is opened.
func jump(back: bool, steps: int) -> void:
	_purge_invalid()
	var from: Array[Dictionary] = history_back if back else history_forward
	var to: Array[Dictionary] = history_forward if back else history_back
	if from.is_empty() or steps < 1 or current_path == "":
		return
	_record_tab()
	var moving: Dictionary = _current_entry
	for i in range(steps):
		if from.is_empty():
			break
		var next_entry: Dictionary = from.pop_back()
		to.append(moving)
		moving = next_entry
	while to.size() > MAX_HISTORY:
		to.pop_front()
	_restore(moving)


## The last few pages in one direction (most recent first) for the right-click menu:
## [{"label": String}].
func get_history_menu(back: bool, count: int = 10) -> Array[Dictionary]:
	_purge_invalid()
	var source: Array[Dictionary] = history_back if back else history_forward
	var items: Array[Dictionary] = []
	for i in range(source.size() - 1, maxi(source.size() - 1 - count, -1), -1):
		items.append({"label": source[i]["label"]})
	return items


## (Phase 88) Opens the full-page Match Builder for `target_show` (GameState.selected_event should already be it): a new match, or
## `existing` to edit. `slot` is a CardFlow slot the new match fills ({} = the end of the card).
func open_match_builder(target_show: Show, existing: Dictionary = {}, preset_dark: bool = false, slot: Dictionary = {}) -> void:
	open_booking_page(MATCH_BUILDER_PATH, {"show": target_show, "existing": existing, "preset_dark": preset_dark, "slot": slot})


## (Phase 88) The Match Builder is done: `built_match` is the match ({} = cancelled).
func finish_match_builder(built_match: Dictionary) -> void:
	finish_booking_page({"match": built_match} if not built_match.is_empty() else {})


## (Phase 88) The Match Builder's result for `target_show`: {"match", "show", "existing", "slot"}, handed over once ({} if none).
func take_match_builder_result(target_show: Show) -> Dictionary:
	return take_booking_result(MATCH_BUILDER_PATH, target_show)


## (Phase 91) Opens the full-page Segment Builder for `target_show`: a new segment, or `existing` to edit; `slot` is a CardFlow slot it fills
## ({} = the end of the card) and `preferred_kind` the kind to start on (a Promo slot starts on Promo).
func open_segment_builder(target_show: Show, existing: Dictionary = {}, slot: Dictionary = {}, preferred_kind: String = "") -> void:
	open_booking_page(SEGMENT_BUILDER_PATH, {"show": target_show, "existing": existing, "slot": slot, "preferred_kind": preferred_kind})


## (Phase 91) The Segment Builder is done: `segment` is the segment ({} = cancelled).
func finish_segment_builder(segment: Dictionary) -> void:
	finish_booking_page({"segment": segment} if not segment.is_empty() else {})


## (Phase 91) The Segment Builder's result for `target_show`: {"segment", "show", "existing", "slot"}, handed over once ({} if none).
func take_segment_builder_result(target_show: Show) -> Dictionary:
	return take_booking_result(SEGMENT_BUILDER_PATH, target_show)


## (Phase 92) Opens the full-page Group Builder: forming a group of one of `kinds` ("Tag Team", "Trio", "Stable" - starting on
## `start_kind` if given, phase 93), or - with `faction` - editing that group's name, members, leader and (phase 93) manager.
func open_group_builder(kinds: Array, faction: Faction = null, start_kind: String = "") -> void:
	open_booking_page(GROUP_BUILDER_PATH, {"kinds": kinds.duplicate(), "faction": faction, "start_kind": start_kind})


## (Phase 91) Opens a booking page (BOOKING_PAGES) with its request ({"show", ...}; GameState.selected_event should already be the show).
func open_booking_page(path: String, request: Dictionary) -> void:
	booking_request = request.duplicate()
	booking_request["path"] = path
	booking_result = {}
	show_screen(path)


## The booking page is done: `built` holds what it made ({} = cancelled). Goes back to the page that opened it, and forgets the booking page
## so Forward can't reopen a spent request.
func finish_booking_page(built: Dictionary) -> void:
	var path: String = String(booking_request.get("path", ""))
	if not built.is_empty():
		booking_result = booking_request.duplicate()
		booking_result.merge(built, true)
	booking_request = {}
	if can_go_back():
		go_back()
	if not history_forward.is_empty() and BOOKING_PAGES.has(String(history_forward[-1]["path"])):
		history_forward.pop_back()
		history_changed.emit()
	if path == "":
		push_warning("UIManager.finish_booking_page: no booking page was open.")


## The result of the booking page at `path` for `target_show`, handed over once ({} if there is none for it).
func take_booking_result(path: String, target_show: Show) -> Dictionary:
	if booking_result.is_empty() or String(booking_result.get("path", "")) != path or booking_result.get("show") != target_show:
		return {}
	var result: Dictionary = booking_result
	booking_result = {}
	return result


## (Phase 89) The page swapped what it shows in place (the profile's Previous / Next): the current history entry now remembers the new
## selection (GameState.selected_*) and label, without adding a page to Back for every step.
func retarget_current() -> void:
	if _current_entry.is_empty():
		return
	var tab: String = String(_current_entry["state"].get("tab", ""))
	_current_entry["state"] = _capture_selection()
	_current_entry["state"]["tab"] = tab
	_current_entry["label"] = _label_for(String(_current_entry["path"]), _current_entry["state"])
	history_changed.emit()


## (After phase 103) Builds the current page again in place - in a freshly registered content area after the interface was rebuilt for a
## new theme. The history is untouched.
func reopen_current() -> void:
	if current_path == "" or content_area == null:
		return
	_context = {}
	_clear_content()
	var screen: Control = load(current_path).instantiate()
	content_area.add_child(screen)
	screen_changed.emit(current_path)
	context_changed.emit()
	history_changed.emit()


## Forgets all history (a new game was started, or a save was loaded).
func clear_history() -> void:
	history_back.clear()
	history_forward.clear()
	_current_entry = {}
	current_path = ""
	history_changed.emit()


## Convenience for nav sections that don't have a real screen built yet -
## shows a generic placeholder instead of crashing on a missing scene.
func show_coming_soon(section_name: String) -> void:
	show_screen(COMING_SOON_PATH)
	if content_area != null and content_area.get_child_count() > 0:
		var screen: Node = content_area.get_child(content_area.get_child_count() - 1)
		if screen.has_method("set_section_name"):
			screen.set_section_name(section_name)


# --- Internals --------------------------------------------------------------------------------------

## Instances the screen and records it as the current page.
func _open(scene_path: String) -> void:
	current_path = scene_path
	_context = {}
	_clear_content()
	_current_entry = _make_entry(scene_path)
	var screen: Control = load(scene_path).instantiate()
	content_area.add_child(screen)
	screen_changed.emit(scene_path)
	context_changed.emit()
	history_changed.emit()


## Opens a page from history: its selection and tab are put back first.
func _restore(entry: Dictionary) -> void:
	var state: Dictionary = entry["state"]
	GameState.selected_wrestler = state.get("wrestler")
	GameState.selected_title = state.get("title")
	GameState.selected_event = state.get("event")
	GameState.selected_staff = state.get("staff")
	GameState.selected_faction = state.get("faction")
	GameState.selected_storyline = state.get("storyline")
	GameState.selected_rival = state.get("rival")
	if String(state.get("tab", "")) != "":
		screen_tabs[entry["path"]] = state["tab"]
	_open(entry["path"])


func _leave_current() -> void:
	if _current_entry.is_empty():
		return
	_record_tab()
	history_back.append(_current_entry)
	while history_back.size() > MAX_HISTORY:
		history_back.pop_front()


## Notes which tab the current page was on when it is left.
func _record_tab() -> void:
	if not _current_entry.is_empty():
		_current_entry["state"]["tab"] = String(screen_tabs.get(_current_entry["path"], ""))


func _capture_selection() -> Dictionary:
	return {
		"wrestler": GameState.selected_wrestler, "title": GameState.selected_title,
		"event": GameState.selected_event, "staff": GameState.selected_staff,
		"faction": GameState.selected_faction, "storyline": GameState.selected_storyline,
		# (Phase 103) The promotion profile's rival, so Back reopens the right promotion.
		"rival": GameState.selected_rival,
		"tab": "",
	}


func _same_selection(a: Dictionary, b: Dictionary) -> bool:
	for key in ["wrestler", "title", "event", "staff", "faction", "storyline", "rival"]:
		if a.get(key) != b.get(key):
			return false
	return true


func _make_entry(scene_path: String) -> Dictionary:
	var state: Dictionary = _capture_selection()
	return {"path": scene_path, "label": _label_for(scene_path, state), "state": state}


## What a page is called in the history menu: the name of the thing on a detail page, else
## the screen's own name ("free_agency_screen" -> "Free Agency").
func _label_for(scene_path: String, state: Dictionary) -> String:
	match scene_path.get_file().get_basename():
		"wrestler_detail_screen":
			return state["wrestler"].wrestler_name if state["wrestler"] != null else "Wrestler"
		"title_detail_screen":
			return state["title"].title_name if state["title"] != null else "Title"
		"event_detail_screen":
			return state["event"].show_name if state["event"] != null else "Show"
		"staff_detail_screen":
			return state["staff"].staff_name if state["staff"] != null else "Staff member"
		"faction_detail_screen":
			return state["faction"].faction_name if state["faction"] != null else "Group"
		"storyline_detail_screen":
			return state["storyline"].storyline_name if state["storyline"] != null else "Storyline"
	var words: PackedStringArray = scene_path.get_file().get_basename().replace("_screen", "").split("_")
	var parts: Array[String] = []
	for word in words:
		parts.append(word.capitalize())
	return " ".join(parts)


## Drops history entries whose page no longer exists (a released wrestler is still a valid
## page, but a deleted title or a removed show is not).
func _purge_invalid() -> void:
	if GameState.promotion == null:
		return
	for stack in [history_back, history_forward]:
		for i in range(stack.size() - 1, -1, -1):
			if not _entry_valid(stack[i]):
				stack.remove_at(i)


func _entry_valid(entry: Dictionary) -> bool:
	var state: Dictionary = entry["state"]
	match String(entry["path"]).get_file().get_basename():
		"wrestler_detail_screen":
			return state["wrestler"] != null and GameState.find_wrestler_anywhere(state["wrestler"].wrestler_name) == state["wrestler"]
		"title_detail_screen":
			return state["title"] != null and GameState.titles.has(state["title"])
		"event_detail_screen":
			return state["event"] != null and GameState.events.has(state["event"])
		"staff_detail_screen":
			return state["staff"] != null and (Staff.get_staff().has(state["staff"]) or GameState.staff_state.market.has(state["staff"]))
		"faction_detail_screen":
			return state["faction"] != null and GameState.factions.has(state["faction"])
		"storyline_detail_screen":
			return state["storyline"] != null and GameState.storylines.has(state["storyline"])
		# (Phase 88 / 91) A booking page left some other way (the sidebar) is spent: its request has gone.
		"match_builder_screen", "segment_builder_screen", "group_builder_screen":
			return false
	return true


func _clear_content() -> void:
	if content_area == null:
		push_error("UIManager: content_area not registered yet - is MainLayout set as the Main Scene?")
		return
	for child in content_area.get_children():
		child.queue_free()
