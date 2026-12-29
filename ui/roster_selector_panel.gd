extends PanelContainer
class_name RosterSelectorPanel

## (Phase 88) The Match Builder page's built-in roster selector (its right-hand column): instant search, filter drop-downs (alignment,
## gender, availability, brand - one row since after phase 89), a sort drop-down, and a scrolling candidate list. Clicking a row emits `worker_picked` - the builder puts that
## worker into its active slot (the caller decides who is eligible, like WorkerPickerModal: set_target gives the candidates and a caption
## for the slot being filled). Rows reuse WorkerPickerModal's static helpers (unavailable reasons, ability stars) so the two read alike.
##
## Usage:
##   var selector := RosterSelectorPanel.new()
##   selector.show_context = show            # brand chips and "booked tonight" (optional)
##   parent.add_child(selector)
##   selector.worker_picked.connect(_on_picked)
##   selector.set_target("Side 1, Slot 1", candidates, current_worker)

## A row was clicked: fill the active slot with this worker.
signal worker_picked(w: Wrestler)
## (After phase 89) The pointer has rested on a row for HOVER_DELAY seconds (the Match Builder shows their profile above the list). The
## delay means sweeping the pointer across rows - on the way up to the profile's tabs, say - doesn't swap the profile for each one.
signal worker_hovered(w: Wrestler)

const HOVER_DELAY: float = 0.18
const ALIGNMENT_CHIPS: Array[String] = ["All", "Face", "Heel", "Tweener"]
const GENDER_CHIPS: Array[String] = ["All", "Men", "Women"]
const AVAILABILITY_CHIPS: Array[String] = ["All", "Available", "Not booked tonight"]
const BRAND_CHIPS: Array[String] = ["All brands", "This brand"]
const SORTS: Array[String] = ["Popularity", "Current ability", "Momentum", "Condition", "Name"]
## The widths (canvas px) of a row's right-hand columns: a status pill (injured, booked tonight...), gender, ability stars, alignment.
const STATUS_WIDTH: float = 150.0
const GENDER_WIDTH: float = 44.0
const STARS_WIDTH: float = 90.0
const ALIGNMENT_WIDTH: float = 124.0

## The show the match is for (brand chips, "booked tonight"); null = none.
var show_context: Show = null
## Champion names -> true, for the gold star (the builder's own cache).
var champions: Dictionary = {}
## (After phase 89) Rows can be DRAGGED (Godot's built-in drag-and-drop: the row's drag data is {"kind": DRAG_KIND, "wrestler": w}, and
## the caller's drop targets accept it) - a way to fill any slot besides clicking into the active one. `drag_hint` is a line under the
## heading saying so ("" = none); each row gets a ≡ grip.
var draggable: bool = false
var drag_hint: String = ""
const DRAG_KIND: String = "roster_wrestler"

var _candidates: Array[Wrestler] = []
var _current: Wrestler = null
var _ticked: Array[Wrestler] = []
var _multi: bool = false
var _alignment: String = "All"
var _gender: String = "All"
var _availability: String = "All"
var _brand: String = "All brands"
var _sort: String = "Popularity"
var _booked_tonight: Array[String] = []

var _target_label: Label = null
var _search: LineEdit = null
var _list: VBoxContainer = null
var _scroll: ScrollContainer = null
var _count_label: Label = null
## (Phase 94) Wrestler -> their row's parts ({"row", "tick", "status_cell", "state", "status"}) - made once, reused by every refresh.
var _rows: Dictionary = {}
var _none_label: Label = null
var _more_rows_queued: bool = false
## (Phase 94) The most rows made in one refresh (the rest come a frame later - _queue_more_rows).
const ROW_BUILD_BUDGET: int = 40
var _hover_timer: Timer = null
var _hover_pending: Wrestler = null


func _ready() -> void:
	# A Timer node: one-shot, restarted by each row the pointer enters; when it runs out, that row's worker is announced.
	_hover_timer = Timer.new()
	_hover_timer.one_shot = true
	_hover_timer.wait_time = HOVER_DELAY
	_hover_timer.timeout.connect(_on_hover_settled)
	add_child(_hover_timer)
	add_theme_stylebox_override("panel", UITheme.box(UITheme.BG_CARD, UITheme.RADIUS_PANEL, UITheme.BORDER, 1, 16, 14))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)

	# (After phase 89) The header: what is being filled on the left, the sort and the count right-aligned beside it (a row saved for the list).
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	var heading := VBoxContainer.new()
	heading.add_theme_constant_override("separation", 2)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(UITheme.caption("Roster"))
	_target_label = UITheme.label("", "H3")
	_target_label.add_theme_color_override("font_color", UITheme.TEAL)
	_target_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	heading.add_child(_target_label)
	header.add_child(heading)
	var sort_column := VBoxContainer.new()
	sort_column.add_theme_constant_override("separation", 2)
	var sort_row := HBoxContainer.new()
	sort_row.add_theme_constant_override("separation", 8)
	sort_row.alignment = BoxContainer.ALIGNMENT_END
	var sort_caption := UITheme.caption("Sort by")
	sort_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sort_row.add_child(sort_caption)
	var sort_dropdown := OptionButton.new()
	sort_dropdown.focus_mode = Control.FOCUS_NONE
	for option in SORTS:
		sort_dropdown.add_item(option)
	sort_dropdown.item_selected.connect(func(index: int):
		_sort = SORTS[index]
		_refresh_list()
	)
	sort_row.add_child(sort_dropdown)
	sort_column.add_child(sort_row)
	_count_label = UITheme.label("", "Small")
	_count_label.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sort_column.add_child(_count_label)
	header.add_child(sort_column)
	column.add_child(header)
	if drag_hint != "":
		var hint := UITheme.label(drag_hint, "Small")
		hint.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		column.add_child(hint)

	_search = LineEdit.new()
	_search.placeholder_text = "Search by name, ring name or gimmick..."
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_text: String): _refresh_list())
	column.add_child(_search)

	# (After phase 89) The filters are one row of drop-downs, each titled inside ("Gender: Women"), rather than a row of chips apiece.
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 8)
	filters.add_child(_filter_dropdown("Alignment", ALIGNMENT_CHIPS, _alignment, func(value: String): _alignment = value))
	filters.add_child(_filter_dropdown("Gender", GENDER_CHIPS, _gender, func(value: String): _gender = value))
	filters.add_child(_filter_dropdown("Availability", AVAILABILITY_CHIPS, _availability, func(value: String): _availability = value))
	if show_context != null and Brands.is_split() and Brands.is_branded(show_context):
		filters.add_child(_filter_dropdown("Brand", BRAND_CHIPS, _brand, func(value: String): _brand = value))
	column.add_child(filters)

	# The list scrolls inside the panel; nothing else on the page does.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.fill(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	column.add_child(_scroll)
	_refresh_list()


## What the list is for now: the slot's caption, who may fill it, and who holds it (highlighted).
## `multi`: a TICK LIST instead (a crowd match's field) - every row has a tick box, `ticked` are ticked, and a click toggles (the caller
## decides; the list is refreshed through set_target again).
func set_target(caption_text: String, candidates: Array[Wrestler], current: Wrestler = null, ticked: Array[Wrestler] = [], multi: bool = false) -> void:
	_candidates = candidates.duplicate()
	_current = current
	_ticked = ticked.duplicate()
	_multi = multi
	_booked_tonight = _find_booked_tonight()
	if _target_label != null:
		_target_label.text = caption_text
	_refresh_list()


## A filter drop-down (an OptionButton) sharing the row equally; picking an option calls `apply` with its text and refilters. The list
## holds the plain options, but the closed button reads "Title: option" - OptionButton shows the chosen item's text, so it is set again
## after each pick.
func _filter_dropdown(title: String, options: Array[String], selected: String, apply: Callable) -> OptionButton:
	var dropdown := OptionButton.new()
	dropdown.focus_mode = Control.FOCUS_NONE
	dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dropdown.clip_text = true
	dropdown.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for option in options:
		dropdown.add_item(option)
	dropdown.select(maxi(options.find(selected), 0))
	_title_dropdown(dropdown, title, selected)
	dropdown.item_selected.connect(func(index: int):
		apply.call(options[index])
		_title_dropdown(dropdown, title, options[index])
		_refresh_list()
	)
	return dropdown


func _title_dropdown(dropdown: OptionButton, title: String, value: String) -> void:
	dropdown.text = "%s: %s" % [title, value]
	dropdown.tooltip_text = dropdown.text


func _find_booked_tonight() -> Array[String]:
	var names: Array[String] = []
	if show_context == null:
		return names
	for match_data in show_context.matches:
		names.append_array(MatchTypes.get_participants(match_data))
	for segment in show_context.segments:
		for wrestler_name in segment.get("wrestlers", []):
			names.append(String(wrestler_name))
	return names


func _matches(w: Wrestler, query: String) -> bool:
	if _alignment != "All" and w.get_active_disposition() != _alignment:
		return false
	if _gender == "Men" and w.is_female():
		return false
	if _gender == "Women" and not w.is_female():
		return false
	if _availability == "Available" and not WorkerPickerModal.is_available(w):
		return false
	if _availability == "Not booked tonight" and _booked_tonight.has(w.wrestler_name):
		return false
	if _brand == "This brand" and show_context != null and not Brands.belongs_on(w, show_context):
		return false
	if query == "":
		return true
	for text in [w.get_display_name(), w.wrestler_name, w.nickname, w.get_active_gimmick()]:
		if String(text).to_lower().contains(query):
			return true
	return false


func _sort_value(w: Wrestler) -> float:
	match _sort:
		"Current ability":
			return MatchEngine.get_performance_rating(w)
		"Momentum":
			return float(w.momentum)
		"Condition":
			return float(w.condition)
	return float(w.popularity)


func _refresh_list() -> void:
	if _list == null:
		return
	var query: String = _search.text.strip_edges().to_lower()
	var shown: Array[Wrestler] = []
	for w in _candidates:
		if _matches(w, query):
			shown.append(w)
	if _sort == "Name":
		shown.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.get_display_name() < b.get_display_name())
	else:
		shown.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return _sort_value(a) > _sort_value(b))
	# (Phase 94) Rows are made once per wrestler and kept (_rows): a refresh - every pick, tick or filter change - only shows, hides,
	# re-orders and restyles them. Rebuilding all of a 190-wrestler roster's rows took a quarter of a second a click.
	var kept_scroll: int = _scroll.scroll_vertical
	if _none_label == null:
		_none_label = UITheme.label("", "Dim")
		_none_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		_list.add_child(_none_label)
	_none_label.text = "Nobody matches the search and filters." if not _candidates.is_empty() else "Pick a slot on the left to fill it from here."
	_none_label.visible = shown.is_empty()
	_list.move_child(_none_label, 0)
	var showing: Dictionary = {}
	var built: int = 0
	var place: int = 1
	for i in range(shown.size()):
		var w: Wrestler = shown[i]
		var entry: Dictionary = _rows.get(w, {})
		if entry.is_empty():
			# (Phase 94) At most ROW_BUILD_BUDGET new rows a frame: a 190-wrestler roster's first open shows its top rows at once and the
			# rest over the next few frames, instead of stalling the page for most of a second.
			if built >= ROW_BUILD_BUDGET:
				_queue_more_rows()
				continue
			built += 1
			entry = _make_row(w)
			_rows[w] = entry
			_list.add_child(entry["row"])
		_update_row(w, entry)
		var row: Button = entry["row"]
		row.visible = true
		_list.move_child(row, place)
		place += 1
		showing[w] = true
	for w in _rows:
		if not showing.has(w):
			(_rows[w]["row"] as Button).visible = false
	_restore_scroll.call_deferred(kept_scroll)
	_count_label.text = "%d of %d shown" % [shown.size(), _candidates.size()]


## Rows still to build (ROW_BUILD_BUDGET): one more refresh next frame (only one queued at a time).
func _queue_more_rows() -> void:
	if _more_rows_queued:
		return
	_more_rows_queued = true
	await get_tree().process_frame
	_more_rows_queued = false
	if is_inside_tree():
		_refresh_list()


## (Phase 94) What a row shows that changes between refreshes: highlighted when it holds the slot or is ticked, the tick box (a tick list
## only), the tooltip, and the status pill (injured, booked tonight...) - rebuilt only when its text changes.
func _update_row(w: Wrestler, entry: Dictionary) -> void:
	var row: Button = entry["row"]
	var ticked: bool = _multi and _ticked.has(w)
	if _multi:
		row.tooltip_text = ("Take %s out" if ticked else "Put %s in") % w.get_display_name()
	else:
		row.tooltip_text = "Put %s in the active slot" % w.get_display_name()
	if draggable:
		row.tooltip_text += " - or drag them onto a slot"
	var current: bool = w == _current or ticked
	var state: String = "current" if current else "plain"
	if String(entry.get("state", "")) != state:
		entry["state"] = state
		var bg: Color = Color(UITheme.TEAL.r, UITheme.TEAL.g, UITheme.TEAL.b, 0.14) if current else UITheme.BG_CARD
		var border: Color = UITheme.TEAL if current else UITheme.BORDER
		row.add_theme_stylebox_override("normal", UITheme.box(bg, UITheme.RADIUS_SMALL, border, 2 if current else 1))
		row.add_theme_stylebox_override("pressed", UITheme.box(bg, UITheme.RADIUS_SMALL, border, 2))
	var tick: CheckBox = entry["tick"]
	tick.visible = _multi
	tick.set_pressed_no_signal(ticked)
	var reason: String = WorkerPickerModal.get_unavailable_reason(w)
	var status_text: String = reason if reason != "" else ("Booked tonight" if _booked_tonight.has(w.wrestler_name) else "")
	if String(entry.get("status", "-")) != status_text:
		entry["status"] = status_text
		var cell: CenterContainer = entry["status_cell"]
		for child in cell.get_children():
			cell.remove_child(child)
			child.queue_free()
		if status_text != "":
			var pill: Control = UITheme.badge(status_text, UITheme.ORANGE if reason != "" else UITheme.YELLOW)
			_ignore_mouse(pill)
			cell.add_child(pill)


## A row: the name (a gold star for a champion) over the gimmick, gender / brand / unavailable pills, ability stars, and the disposition.
## (Phase 94) Built once - returns {"row", "tick", "status_cell"} for _update_row, which sets what changes.
func _make_row(w: Wrestler) -> Dictionary:
	var row := Button.new()
	row.focus_mode = Control.FOCUS_NONE
	row.custom_minimum_size = Vector2(0, 54)
	row.clip_contents = true
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if draggable:
		# set_drag_forwarding: the row's "start a drag" hook, without giving every row a script of its own.
		row.set_drag_forwarding(_row_drag_data.bind(w, row), Callable(), Callable())
	# (Deferred: a pick can make the builder point the list somewhere else in the same moment.)
	row.pressed.connect(func(): _emit_picked.call_deferred(w))
	row.mouse_entered.connect(_on_row_entered.bind(w))
	row.mouse_exited.connect(_on_row_exited.bind(w))
	row.add_theme_stylebox_override("hover", UITheme.box(UITheme.BG_CARD_ALT, UITheme.RADIUS_SMALL, UITheme.GOLD_LIGHT, 1))

	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 12
	line.offset_right = -12
	line.add_theme_constant_override("separation", 8)
	if draggable:
		var grip := UITheme.label("≡", "H3")
		grip.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		grip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(grip)
	# A tick box in a tick list (a crowd match's field) - made for every row, shown only in a tick list (_update_row).
	var tick := CheckBox.new()
	tick.focus_mode = Control.FOCUS_NONE
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(tick)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_label := UITheme.label(("★ " if champions.has(w.wrestler_name) else "") + w.get_display_name(), "H3")
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if champions.has(w.wrestler_name):
		name_label.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	names.add_child(name_label)
	# (The brand, once split, goes on the second line with the gimmick rather than as another pill.)
	var sub_text: String = w.get_active_gimmick()
	if Brands.is_split() and w.brand != "":
		sub_text += "  -  %s" % w.brand
	var sub := UITheme.label(sub_text, "Small")
	sub.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(sub)
	line.add_child(names)
	# (After phase 89) Fixed-width columns on the right - status, gender, ability, alignment - so every row lines up whatever its pills say.
	# (The status pill is _update_row's.)
	var status_cell: Control = _cell(STATUS_WIDTH, null)
	line.add_child(status_cell)
	line.add_child(_cell(GENDER_WIDTH, UITheme.badge("W" if w.is_female() else "M", UITheme.PINK if w.is_female() else UITheme.TEAL)))
	var stars := UITheme.label(WorkerPickerModal.ability_stars(w), "Small")
	stars.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	line.add_child(_cell(STARS_WIDTH, stars))
	line.add_child(_cell(ALIGNMENT_WIDTH, UITheme.badge(w.get_active_disposition(), UITheme.disposition_color(w.get_active_disposition()))))
	_ignore_mouse(line)
	row.add_child(line)
	return {"row": row, "tick": tick, "status_cell": status_cell}


## A fixed-width column of a row, its content centred (`content` null = an empty column, so the rest still line up).
func _cell(width: float, content: Control) -> Control:
	var cell := CenterContainer.new()
	cell.custom_minimum_size = Vector2(width, 0)
	cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if content != null:
		cell.add_child(content)
	return cell


## After the rebuilt rows are laid out (a frame later), scrolls back to where the list was.
func _restore_scroll(value: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = value


func _emit_picked(w: Wrestler) -> void:
	worker_picked.emit(w)


## A drag has started from a row (Godot calls this once the pointer moves far enough with the button held): a name pill follows the
## pointer, and the data says which wrestler it is.
func _row_drag_data(_at_position: Vector2, w: Wrestler, row: Control) -> Variant:
	_hover_timer.stop()
	var pill: PanelContainer = UITheme.badge(("★ " if champions.has(w.wrestler_name) else "") + w.get_display_name(), UITheme.GOLD_LIGHT)
	pill.modulate = Color(1, 1, 1, 0.9)
	row.set_drag_preview(pill)
	return {"kind": DRAG_KIND, "wrestler": w}


## The wrestler in some drag data from a row, or null if it isn't a row's.
static func dragged_wrestler(data: Variant) -> Wrestler:
	if data is Dictionary and String((data as Dictionary).get("kind", "")) == DRAG_KIND:
		return (data as Dictionary).get("wrestler") as Wrestler
	return null


func _on_row_entered(w: Wrestler) -> void:
	_hover_pending = w
	_hover_timer.start()


## Leaving a row before the delay is up cancels it (the profile keeps whoever it showed last).
func _on_row_exited(w: Wrestler) -> void:
	if _hover_pending == w:
		_hover_timer.stop()
		_hover_pending = null


func _on_hover_settled() -> void:
	if _hover_pending != null:
		worker_hovered.emit(_hover_pending)
	_hover_pending = null


func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)
