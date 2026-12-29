extends OverlayPanel
class_name StaffPickerModal

## (Phase 88) The UNIVERSAL STAFF PICKER - the staff counterpart of WorkerPickerModal, used wherever the game asks "which member of staff?":
## hiring from the job market (the Staff screen's Browse Candidates), a wrestler's one-on-one coach (the Training screen) and the broadcast
## booth's seats (BroadcastBoothPopup). A 1280x800 (canvas pixels) overlay:
##  - LEFT: search, filters (role group, role, employment status) and a sort (ability, wage, age, or any single attribute), then a list of
##    rich rows - name, role badge, ability stars and salary (or asking salary).
##  - RIGHT: an inspector - a monogram, personality and morale, what their department is doing for you (Staff.describe_effect) and every
##    attribute as a bar, grouped Coaching / Scouting / Mental / Knowledge (StaffProfile.GROUPS), their role's key ones highlighted.
## The caller decides who is offered (the candidates) and, through `eligibility`, who can't be picked right now (shown greyed with why).
## The action button reads `action_text` ("Hire Candidate" / "Assign Staff Member"). `extra_entries` adds people who aren't staff (a
## booth seat can go to a wrestler or a legend): their rows have no attributes. `allow_none` adds a "Nobody" row.
##
## Usage:
##   var picker := StaffPickerModal.new()
##   add_child(picker)
##   picker.action_text = "Assign Staff Member"
##   picker.eligibility = func(member: StaffMember) -> String: return Staff.check_assign_wrestler(member, w)
##   picker.staff_chosen.connect(_on_coach_chosen)
##   picker.open(candidates, current_name, "Assign a One-on-One Coach")

## A member of staff was picked.
signal staff_chosen(member: StaffMember)
## An extra (non-staff) entry was picked, by name ("" = Nobody).
signal entry_chosen(entry_name: String)

const CARD_SIZE: Vector2 = Vector2(1280, 800)
const LEFT_SHARE: float = 0.46
const RIGHT_SHARE: float = 0.54
const STATUSES: Array[String] = ["All", "On your staff", "Job market"]
## The role colours (the Staff screen uses them too).
## (A getter, not a const: the colours follow the Settings theme - UITheme.apply_palette.)
static var ROLE_COLORS: Dictionary:
	get: return {
	"Road Agent": UITheme.BLUE, "Referee": UITheme.TEXT_DIM, "Announcer": UITheme.YELLOW,
	"Head Booker": UITheme.GOLD, "Writer": UITheme.PURPLE, "Interviewer": UITheme.YELLOW, "Production Manager": UITheme.GOLD_LIGHT,
	"Manager": UITheme.PURPLE, "Head Trainer": UITheme.GREEN, "Strength Coach": UITheme.LIME, "Promo Coach": UITheme.ORANGE,
	"Development Coach": UITheme.PINK, "Physio": UITheme.RED, "Talent Relations": UITheme.TEAL, "Scout": UITheme.BLUE,
	"Translator": UITheme.LIME, "Marketing Manager": UITheme.ORANGE, "Accountant": UITheme.TEAL,
}
const MORALE_WORDS: Array[String] = ["Miserable", "Unhappy", "Content", "Happy", "Delighted"]
## Sorts before the attribute list.
const BASE_SORTS: Array[String] = ["Ability", "Wage (highest)", "Wage (lowest)", "Age (youngest)", "Name"]

var action_text: String = "Assign Staff Member"
var eligibility: Callable = Callable()
var extra_entries: Array[Dictionary] = []
var allow_none: bool = false

var _candidates: Array[StaffMember] = []
var _shown: Array = []              # StaffMember or an entry Dictionary ({"name", "kind"}; {"name": ""} = Nobody)
var _rows: Array[Button] = []
var _highlight: Variant = null
var _group: String = "All"
var _role: String = "All"
var _status: String = "All"
var _sort: String = "Ability"
var _sorts: Array[String] = []
var _search: LineEdit = null
var _role_dropdown: OptionButton = null
var _list: VBoxContainer = null
var _list_scroll: ScrollContainer = null
var _count_label: Label = null
var _inspector: VBoxContainer = null
var _confirm_button: Button = null
var _problem_label: Label = null


## `current_name`: who holds the seat / slot now (highlighted first), by name.
func open(candidates: Array[StaffMember], current_name: String = "", context_title: String = "Select Staff") -> void:
	_candidates = candidates.duplicate()
	_sorts = BASE_SORTS.duplicate()
	for group in StaffProfile.GROUPS:
		for key in StaffProfile.GROUPS[group]:
			_sorts.append(String(StaffProfile.NAMES[key]))

	var root := VBoxContainer.new()
	root.custom_minimum_size = CARD_SIZE
	root.add_theme_constant_override("separation", 12)
	var title_label := UITheme.label(context_title, "H2")
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	root.add_child(title_label)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_build_list_pane())
	body.add_child(_build_inspector_pane())
	root.add_child(body)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	_count_label = UITheme.label("", "Small")
	_count_label.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(_count_label)
	_problem_label = UITheme.label("", "Small")
	_problem_label.add_theme_color_override("font_color", UITheme.ORANGE)
	_problem_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_problem_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_problem_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(_problem_label)
	var back_button := Button.new()
	back_button.text = "Back"
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.pressed.connect(close)
	footer.add_child(back_button)
	_confirm_button = Button.new()
	_confirm_button.text = action_text
	_confirm_button.focus_mode = Control.FOCUS_NONE
	UITheme.make_primary(_confirm_button)
	_confirm_button.pressed.connect(_confirm_selection)
	footer.add_child(_confirm_button)
	root.add_child(footer)

	for member in _candidates:
		if member.staff_name == current_name and current_name != "":
			_highlight = member
	for entry in extra_entries:
		if String(entry["name"]) == current_name and current_name != "":
			_highlight = entry
	_refresh_list()
	present(root)
	_search.grab_focus.call_deferred()


# --- Left pane --------------------------------------------------------------------------------------

func _build_list_pane() -> Control:
	var pane := VBoxContainer.new()
	pane.add_theme_constant_override("separation", 10)
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.size_flags_stretch_ratio = LEFT_SHARE

	_search = LineEdit.new()
	_search.placeholder_text = "Search by name, role or nationality..."
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_text: String): _refresh_list())
	pane.add_child(_search)

	var filters := GridContainer.new()
	filters.columns = 4
	filters.add_theme_constant_override("h_separation", 8)
	filters.add_theme_constant_override("v_separation", 2)
	for caption_text in ["Role group", "Role", "Status", "Sort by"]:
		filters.add_child(UITheme.caption(caption_text))
	var groups: Array[String] = ["All"]
	for group in Staff.ROLE_GROUPS:
		groups.append(String(group))
	filters.add_child(_dropdown(groups, _group, func(value: String):
		_group = value
		_role = "All"
		_fill_roles()
	))
	_role_dropdown = _dropdown(["All"] as Array[String], "All", func(value: String): _role = value)
	filters.add_child(_role_dropdown)
	_fill_roles()
	filters.add_child(_dropdown(STATUSES, _status, func(value: String): _status = value))
	filters.add_child(_dropdown(_sorts, _sort, func(value: String): _sort = value))
	pane.add_child(filters)

	_list_scroll = ScrollContainer.new()
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.add_child(_list)
	pane.add_child(_list_scroll)
	return pane


func _dropdown(options: Array[String], selected: String, apply: Callable) -> OptionButton:
	var dropdown := OptionButton.new()
	dropdown.focus_mode = Control.FOCUS_NONE
	dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dropdown.clip_text = true
	for option in options:
		dropdown.add_item(option)
	dropdown.select(maxi(options.find(selected), 0))
	dropdown.item_selected.connect(func(index: int):
		apply.call(dropdown.get_item_text(index))
		_refresh_list()
	)
	return dropdown


## The Role drop-down lists the roles of the chosen group that some candidate has.
func _fill_roles() -> void:
	if _role_dropdown == null:
		return
	_role_dropdown.clear()
	_role_dropdown.add_item("All")
	for role in Staff.ROLE_NAMES:
		if _group != "All" and Staff.get_group(role) != _group:
			continue
		for member in _candidates:
			if member.role == role:
				_role_dropdown.add_item(role)
				break
	_role_dropdown.select(0)


func _matches(member: StaffMember, query: String) -> bool:
	if _group != "All" and Staff.get_group(member.role) != _group:
		return false
	if _role != "All" and member.role != _role:
		return false
	var on_staff: bool = Staff.get_staff().has(member)
	if _status == "On your staff" and not on_staff:
		return false
	if _status == "Job market" and on_staff:
		return false
	if query == "":
		return true
	for text in [member.staff_name, member.role, member.nationality, member.career_note]:
		if String(text).to_lower().contains(query):
			return true
	return false


func _sort_value(member: StaffMember) -> float:
	match _sort:
		"Ability":
			return float(member.ability)
		"Wage (highest)":
			return float(member.salary_per_month)
		"Wage (lowest)":
			return -float(member.salary_per_month)
		"Age (youngest)":
			return -float(member.age)
	# An attribute, by its display name.
	var key: Variant = StaffProfile.NAMES.find_key(_sort)
	return float(member.attributes.get(key, 0)) if key != null else 0.0


func _refresh_list() -> void:
	var query: String = _search.text.strip_edges().to_lower()
	_shown.clear()
	if allow_none and query == "":
		_shown.append({"name": "", "kind": "Nobody"})
	var staff: Array[StaffMember] = []
	for member in _candidates:
		if _matches(member, query):
			staff.append(member)
	if _sort == "Name":
		staff.sort_custom(func(a: StaffMember, b: StaffMember) -> bool: return a.staff_name < b.staff_name)
	else:
		staff.sort_custom(func(a: StaffMember, b: StaffMember) -> bool: return _sort_value(a) > _sort_value(b))
	_shown.append_array(staff)
	# Non-staff entries only while no staff-only filter is on.
	if _group == "All" and _role == "All" and _status == "All":
		for entry in extra_entries:
			if query == "" or String(entry["name"]).to_lower().contains(query) or String(entry["kind"]).to_lower().contains(query):
				_shown.append(entry)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	if _shown.is_empty():
		var none := UITheme.label("Nobody matches the search and filters." if not _candidates.is_empty() or not extra_entries.is_empty() else "Nobody is available.", "Dim")
		none.autowrap_mode = TextServer.AUTOWRAP_WORD
		_list.add_child(none)
	for item in _shown:
		var row: Button = _make_row(item)
		_rows.append(row)
		_list.add_child(row)
	_count_label.text = "%d shown - sorted by %s" % [_shown.size(), _sort.to_lower()]
	if not _shown.has(_highlight):
		_highlight = _shown[0] if not _shown.is_empty() else null
	_update_highlight()


func _reason(item: Variant) -> String:
	if item is StaffMember and eligibility.is_valid():
		return String(eligibility.call(item))
	return ""


## A row: name over the role (or career note), a role badge, the ability stars and the salary - or, for an extra entry, its kind.
func _make_row(item: Variant) -> Button:
	var row := Button.new()
	row.focus_mode = Control.FOCUS_NONE
	row.custom_minimum_size = Vector2(0, 56)
	row.clip_contents = true
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.pressed.connect(_select.bind(item))
	row.gui_input.connect(_on_row_input.bind(item))
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 12
	line.offset_right = -12
	line.add_theme_constant_override("separation", 8)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if item is StaffMember:
		var member: StaffMember = item
		var name_label := UITheme.label(member.staff_name, "H3")
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		names.add_child(name_label)
		var sub := UITheme.label(member.career_note if member.former_wrestler else "%s, %d" % [member.nationality, member.age], "Small")
		sub.add_theme_color_override("font_color", UITheme.GOLD_LIGHT if member.former_wrestler else UITheme.TEXT_DIM)
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		names.add_child(sub)
		line.add_child(names)
		line.add_child(UITheme.badge(member.role, ROLE_COLORS.get(member.role, UITheme.TEXT)))
		var reason: String = _reason(member)
		if reason != "":
			line.add_child(UITheme.badge("Unavailable", UITheme.ORANGE))
		var stars := UITheme.label(MatchEngine.format_star_rating(member.ability / 20.0, false), "Small")
		stars.add_theme_color_override("font_color", UITheme.GOLD)
		stars.custom_minimum_size = Vector2(76, 0)
		stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(stars)
		var on_staff: bool = Staff.get_staff().has(member)
		var wage := UITheme.label(("%s/mo" if on_staff else "asks %s/mo") % UITheme.money(member.salary_per_month), "Small")
		wage.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		wage.custom_minimum_size = Vector2(150, 0)
		wage.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		wage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(wage)
	else:
		var entry: Dictionary = item
		var entry_name: String = String(entry["name"])
		names.add_child(UITheme.label(entry_name if entry_name != "" else "Nobody", "H3"))
		line.add_child(names)
		line.add_child(UITheme.badge(String(entry["kind"]), UITheme.TEXT_DIM))
	_ignore_mouse(line)
	row.add_child(line)
	return row


func _style_row(row: Button, selected: bool, blocked: bool) -> void:
	var bg: Color = Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.14) if selected else UITheme.BG_CARD
	var border: Color = UITheme.GOLD if selected else UITheme.BORDER
	var normal: StyleBoxFlat = UITheme.box(bg, UITheme.RADIUS_SMALL, border, 2 if selected else 1)
	var hover: StyleBoxFlat = UITheme.box(bg if selected else UITheme.BG_CARD_ALT, UITheme.RADIUS_SMALL, border, 2 if selected else 1)
	row.add_theme_stylebox_override("normal", normal)
	row.add_theme_stylebox_override("pressed", normal)
	row.add_theme_stylebox_override("hover", hover)
	row.add_theme_stylebox_override("hover_pressed", hover)
	row.modulate = Color(1, 1, 1, 0.55) if blocked else Color.WHITE


func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)


func _select(item: Variant) -> void:
	_highlight = item
	_update_highlight()


func _on_row_input(event: InputEvent, item: Variant) -> void:
	if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		_highlight = item
		_confirm_selection()


func _update_highlight() -> void:
	var index: int = _shown.find(_highlight)
	for i in range(_rows.size()):
		_style_row(_rows[i], i == index, _reason(_shown[i]) != "")
	var reason: String = _reason(_highlight)
	_problem_label.text = reason
	_confirm_button.disabled = _highlight == null or reason != ""
	_show_inspector(_highlight)


func _confirm_selection() -> void:
	if _highlight == null or _reason(_highlight) != "":
		return
	if _highlight is StaffMember:
		staff_chosen.emit(_highlight)
	else:
		entry_chosen.emit(String((_highlight as Dictionary)["name"]))
	close()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and is_visible_in_tree() and not _shown.is_empty():
		match event.keycode:
			KEY_UP, KEY_DOWN:
				get_viewport().set_input_as_handled()
				var index: int = _shown.find(_highlight)
				index = 0 if index < 0 else clampi(index + (-1 if event.keycode == KEY_UP else 1), 0, _shown.size() - 1)
				_highlight = _shown[index]
				_update_highlight()
				if index < _rows.size():
					_list_scroll.ensure_control_visible(_rows[index])
				return
			KEY_ENTER, KEY_KP_ENTER:
				if not event.echo:
					get_viewport().set_input_as_handled()
					_confirm_selection()
				return
	super(event)


# --- Right pane: inspector --------------------------------------------------------------------------

func _build_inspector_pane() -> Control:
	var card: PanelContainer = UITheme.card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = RIGHT_SHARE
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	_inspector = VBoxContainer.new()
	_inspector.add_theme_constant_override("separation", 12)
	_inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_inspector)
	return card


func _show_inspector(item: Variant) -> void:
	for child in _inspector.get_children():
		_inspector.remove_child(child)
		child.queue_free()
	if item == null:
		var empty := UITheme.label("Nobody to show. Loosen the search or filters.", "Dim")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD
		_inspector.add_child(empty)
		return
	if not (item is StaffMember):
		var entry: Dictionary = item
		var entry_name: String = String(entry["name"])
		_inspector.add_child(UITheme.label(entry_name if entry_name != "" else "Nobody", "H1"))
		var note := UITheme.label("Leave this seat empty." if entry_name == "" else "Not on your staff (%s): no staff attributes to show." % entry["kind"], "Dim")
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		_inspector.add_child(note)
		return

	var member: StaffMember = item
	var color: Color = ROLE_COLORS.get(member.role, UITheme.TEXT)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(UITheme.monogram(_initials(member.staff_name), color, 110.0))
	var ident := VBoxContainer.new()
	ident.add_theme_constant_override("separation", 4)
	ident.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := UITheme.label(member.staff_name, "H1")
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ident.add_child(name_label)
	var facts := UITheme.label("%s  -  %d yrs, %s%s" % [member.role, member.age, member.nationality, ("  -  " + member.career_note) if member.former_wrestler else ""], "Dim")
	facts.autowrap_mode = TextServer.AUTOWRAP_WORD
	ident.add_child(facts)
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 6)
	badges.add_theme_constant_override("v_separation", 4)
	badges.add_child(UITheme.badge(member.role, color))
	var personality: Control = UITheme.badge(member.personality, UITheme.PURPLE)
	personality.tooltip_text = String(StaffProfile.PERSONALITIES.get(member.personality, ""))
	personality.mouse_filter = Control.MOUSE_FILTER_PASS
	badges.add_child(personality)
	if member.specialty != "":
		badges.add_child(UITheme.badge("Specialty: %s" % member.specialty, UITheme.TEAL))
	var on_staff: bool = Staff.get_staff().has(member)
	badges.add_child(UITheme.badge("On your staff" if on_staff else "Job market", UITheme.GREEN if on_staff else UITheme.BLUE))
	ident.add_child(badges)
	var stars := UITheme.label("%s   %s a month%s" % [MatchEngine.format_star_rating(member.ability / 20.0, false), UITheme.money(member.salary_per_month), "" if on_staff else " (asking)"], "H3")
	stars.add_theme_color_override("font_color", UITheme.GOLD)
	ident.add_child(stars)
	top.add_child(ident)
	_inspector.add_child(top)

	# Morale, and what the department is doing for you now.
	var morale_index: int = clampi(GameState.get_tier_index(member.morale), 0, MORALE_WORDS.size() - 1)
	var morale_row := HBoxContainer.new()
	morale_row.add_theme_constant_override("separation", 12)
	var morale_caption := UITheme.caption("Morale")
	morale_caption.custom_minimum_size = Vector2(120, 0)
	morale_row.add_child(morale_caption)
	var morale_bar: ProgressBar = UITheme.stat_bar(float(member.morale), 0.0, UITheme.tier_color(morale_index))
	morale_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	morale_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	morale_row.add_child(morale_bar)
	morale_row.add_child(UITheme.label(MORALE_WORDS[morale_index], "Small"))
	_inspector.add_child(morale_row)
	_inspector.add_child(UITheme.caption("Department"))
	var blurb := UITheme.label(String(Staff.ROLE_INFO[member.role]["blurb"]), "Small")
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	blurb.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	_inspector.add_child(blurb)
	var effect := UITheme.label("Now: %s" % Staff.describe_effect(member.role), "Small")
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD
	effect.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	_inspector.add_child(effect)

	# Every attribute, by group; the ones their role is judged on in gold.
	if member.attributes.is_empty():
		_inspector.add_child(UITheme.label("No attribute profile.", "Dim"))
	for group in StaffProfile.GROUPS:
		_inspector.add_child(UITheme.caption(String(group)))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 4)
		for key in StaffProfile.GROUPS[group]:
			_add_meter(grid, String(StaffProfile.NAMES[key]), int(member.attributes.get(key, 0)), StaffProfile.is_key(member.role, key), String(StaffProfile.BLURBS.get(key, "")))
		_inspector.add_child(grid)

	var reason: String = _reason(member)
	if reason != "":
		var why := UITheme.label(reason, "Small")
		why.add_theme_color_override("font_color", UITheme.ORANGE)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD
		_inspector.add_child(why)


## One attribute: its name (gold if the role is judged on it) and value over a bar.
func _add_meter(grid: GridContainer, caption_text: String, value: int, key: bool, tooltip: String) -> void:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.tooltip_text = tooltip
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	var head := HBoxContainer.new()
	var cap := UITheme.caption(caption_text)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if key:
		cap.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	head.add_child(cap)
	var value_label := UITheme.label(str(value), "Small")
	value_label.add_theme_color_override("font_color", UITheme.stat_color(value))
	head.add_child(value_label)
	cell.add_child(head)
	var bar: ProgressBar = UITheme.stat_bar(clampf(float(value), 0.0, 100.0), 0.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(bar)
	grid.add_child(cell)


func _initials(full_name: String) -> String:
	var letters: String = ""
	for part in full_name.split(" ", false):
		letters += part.left(1).to_upper()
		if letters.length() >= 2:
			break
	return letters if letters != "" else "?"
