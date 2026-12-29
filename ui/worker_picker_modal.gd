extends OverlayPanel
class_name WorkerPickerModal

## A reusable two-pane WORKER PICKER: a searchable, filterable, sortable list of candidates on the left and a live
## inspector for the highlighted one on the right. The caller decides who is eligible - the picker only
## shows what it is given. Up/Down move the highlight (the inspector follows), Enter or a double-click
## confirms, Escape or Back cancel (phase 57 dropped the header's "×" button).
##
## (Phase 73) A large card (CARD_SIZE). The left pane has a search box and a row of four filter drop-downs - Alignment (All / Face /
## Heel / Tweener), Gender (All / Men / Women), Availability (All / Available / Booked tonight / Injured - "booked tonight" is who is on
## guest_show's card) and Sort by (Popularity / Current ability / Stamina / Condition / Name) - over rich rows: the name, the gimmick or
## real name, a gender pill, a brand pill (once the roster is split), ability stars and condition. The inspector shows the portrait (or
## monogram), disposition, personality and influence, condition / morale / momentum meters, the in-ring picture (top styles, stamina,
## work rate, mic skills, charisma), belts and storylines, and - against context_target - the head-to-head and their chemistry.
##
## Usage:
##   var picker := WorkerPickerModal.new()
##   add_child(picker)
##   picker.worker_chosen.connect(_on_worker_chosen)
##   picker.open(candidates, current, "Choose Challenger", champion)
## The optional context_target is who the pick is being made against (an opponent, a champion): the inspector then
## warns about a shared storyline or bad blood with them, and shows their history together.
## Set guest_show (before open) when booking a show's card: on a branded show, anyone from another brand is badged as a guest and the
## inspector says how many guests the card can still take (see Brands.check_card, which the caller still enforces).

## Emitted when the player confirms a worker (the picker then closes itself).
signal worker_chosen(wrestler: Wrestler)

const CARD_SIZE: Vector2 = Vector2(1280, 800)
const LEFT_SHARE: float = 0.46
const RIGHT_SHARE: float = 0.54
const ALIGNMENTS: Array[String] = ["All", "Face", "Heel", "Tweener"]
const GENDERS: Array[String] = ["All", "Men", "Women"]
## The gender each gender option keeps (Wrestler.gender).
const GENDER_FILTERS: Dictionary = {"Men": "Male", "Women": "Female"}
const AVAILABILITY: Array[String] = ["All", "Available", "Booked tonight", "Injured"]
const SORTS: Array[String] = ["Popularity", "Current ability", "Stamina", "Condition", "Name"]
const STYLES: Array = [
	["Brawling", "brawling"], ["Technical", "technical"], ["Submission", "submission"],
	["High-Flying", "high_flying"], ["Hardcore", "hardcore"], ["Powerhouse", "powerhouse"],
]
const MORALE_WORDS: Array[String] = ["Miserable", "Unhappy", "Content", "Happy", "Delighted"]
## A wrestler's influence backstage, from their leadership (the same 0-100 scale): what the inspector calls it.
const INFLUENCE_WORDS: Array[String] = ["None", "Minor", "Respected", "Influential", "Leader"]

## The show being booked, if any (see the usage notes above).
var guest_show: Show = null
## (Phase 84) Set before open for a specialty match (MatchTypes.get_stip_boundaries): anyone who refuses one of these boundaries is
## badged "Won't: ..." in red (the caller still decides who can be picked - MatchTypes.validate refuses the booking).
var boundary_keys: Array[String] = []

var _candidates: Array[Wrestler] = []
var _shown: Array[Wrestler] = []
var _rows: Array[Button] = []
var _highlight: Wrestler = null
var _target: Wrestler = null
var _alignment_filter: String = "All"
var _gender_filter: String = ""      # "" = anyone, else a Wrestler.gender (see GENDER_FILTERS)
var _availability_filter: String = "All"
var _sort: String = "Popularity"
var _booked_tonight: Array[String] = []
## The Alignment, Availability and Sort by choices are remembered for the rest of the session and come back the next time any picker opens
## (Gender isn't: a picker a caller has already limited to one division would show nothing with the other one remembered).
static var _remembered: Dictionary = {}

var _search: LineEdit = null
var _list: VBoxContainer = null
var _list_scroll: ScrollContainer = null
var _count_label: Label = null
var _inspector: VBoxContainer = null
var _confirm_button: Button = null


func open(candidates: Array[Wrestler], current_selection: Wrestler = null, context_title: String = "Select Worker", context_target: Wrestler = null) -> void:
	_candidates = candidates.duplicate()
	_target = context_target
	_highlight = current_selection if _candidates.has(current_selection) else null
	_booked_tonight = _find_booked_tonight()

	var root := VBoxContainer.new()
	root.custom_minimum_size = CARD_SIZE
	root.add_theme_constant_override("separation", 12)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	var title_label := UITheme.label(context_title, "H2")
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_row.add_child(title_label)
	if _target != null:
		var against := UITheme.badge("Against: %s" % _target.get_display_name(), UITheme.TEXT_DIM)
		title_row.add_child(against)
	root.add_child(title_row)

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
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(_count_label)
	var back_button := Button.new()
	back_button.text = "Back"
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.pressed.connect(close)
	footer.add_child(back_button)
	_confirm_button = Button.new()
	_confirm_button.text = "Confirm Selection"
	_confirm_button.focus_mode = Control.FOCUS_NONE
	UITheme.make_primary(_confirm_button)
	_confirm_button.pressed.connect(_confirm_selection)
	footer.add_child(_confirm_button)
	root.add_child(footer)

	_refresh_list()
	present(root)
	_search.grab_focus.call_deferred()


## Not injured, resting, suspended, walked out or off TV being repackaged.
static func is_available(w: Wrestler) -> bool:
	return get_unavailable_reason(w) == ""


## "" if they can work, otherwise a word for why not.
static func get_unavailable_reason(w: Wrestler) -> String:
	var today: int = GameState.get_total_days_elapsed()
	if w.is_injured:
		return "Injured"
	if is_walked_out(w):
		return "Walked out"
	if w.repackaged_until_day > today:
		return "Repackaging"
	if w.suspended_until_day > today:
		return "Suspended"
	if w.is_resting:
		return "Resting"
	# (Phase 76) Written off TV by an Injury Angle.
	if Storylines.is_written_off(w):
		return "Written off"
	# (Phase 99) A foreign signing waiting for a work visa.
	if TalentMarket.is_awaiting_visa(w):
		return "Awaiting visa"
	return ""


static func is_walked_out(w: Wrestler) -> bool:
	var today: int = GameState.get_total_days_elapsed()
	return w.walkout_until_day >= 0 and today >= w.walkout_from_day and today < w.walkout_until_day


## (Phase 73) "★★★½" - a wrestler's current ability (MatchEngine.get_performance_rating, 0-100) as five-star rating.
static func ability_stars(w: Wrestler) -> String:
	return MatchEngine.format_star_rating(MatchEngine.get_performance_rating(w) / 20.0)


## Would they be a guest from another brand on guest_show?
func _is_guest(w: Wrestler) -> bool:
	return guest_show != null and not Brands.belongs_on(w, guest_show)


## The "Guest: Raw" badge for a guest from another brand, in that brand's colour.
func _guest_badge(w: Wrestler) -> Control:
	return UITheme.badge("Guest: %s" % _brand_of(w), Brands.get_color(w.brand))


func _brand_of(w: Wrestler) -> String:
	return w.brand if w.brand != "" else "no brand"


## (Phase 73) Who is already booked on guest_show's card (any match or segment) - the "Booked tonight" filter.
func _find_booked_tonight() -> Array[String]:
	var names: Array[String] = []
	if guest_show == null:
		return names
	for match_data in guest_show.matches:
		names.append_array(MatchTypes.get_participants(match_data))
	for segment in guest_show.segments:
		for wrestler_name in segment.get("wrestlers", []):
			names.append(String(wrestler_name))
	return names


# --- Left pane: search, filters, list -----------------------------------------------------------------

func _build_list_pane() -> Control:
	var pane := VBoxContainer.new()
	pane.add_theme_constant_override("separation", 10)
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.size_flags_stretch_ratio = LEFT_SHARE

	_search = LineEdit.new()
	_search.placeholder_text = "Search by name, ring name or gimmick..."
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_text: String): _refresh_list())
	pane.add_child(_search)

	# (Phase 73) Four structured filters in one row: each a caption over a drop-down.
	var filters := GridContainer.new()
	filters.columns = 4
	filters.add_theme_constant_override("h_separation", 8)
	filters.add_theme_constant_override("v_separation", 2)
	for caption_text in ["Alignment", "Gender", "Availability", "Sort by"]:
		filters.add_child(UITheme.caption(caption_text))
	_alignment_filter = String(_remembered.get("alignment", _alignment_filter))
	_availability_filter = String(_remembered.get("availability", _availability_filter))
	_sort = String(_remembered.get("sort", _sort))
	# ("Booked tonight" means nothing without a show.)
	if guest_show == null and _availability_filter == "Booked tonight":
		_availability_filter = "All"
	filters.add_child(_filter_dropdown(ALIGNMENTS, _alignment_filter, func(value: String):
		_alignment_filter = value
		_remembered["alignment"] = value
	))
	filters.add_child(_filter_dropdown(GENDERS, "All", func(value: String): _gender_filter = String(GENDER_FILTERS.get(value, ""))))
	var availability: OptionButton = _filter_dropdown(AVAILABILITY, _availability_filter, func(value: String):
		_availability_filter = value
		_remembered["availability"] = value
	)
	if guest_show == null:
		availability.set_item_disabled(AVAILABILITY.find("Booked tonight"), true)
	filters.add_child(availability)
	filters.add_child(_filter_dropdown(SORTS, _sort, func(value: String):
		_sort = value
		_remembered["sort"] = value
	))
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


## A filter drop-down: `options`, `selected` chosen; picking one calls `apply` with its text, then refilters the list.
func _filter_dropdown(options: Array[String], selected: String, apply: Callable) -> OptionButton:
	var dropdown := OptionButton.new()
	dropdown.focus_mode = Control.FOCUS_NONE
	dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dropdown.clip_text = true
	for option in options:
		dropdown.add_item(option)
	dropdown.select(maxi(options.find(selected), 0))
	dropdown.item_selected.connect(func(index: int):
		apply.call(options[index])
		_refresh_list()
	)
	return dropdown


func _matches(w: Wrestler, query: String) -> bool:
	if _alignment_filter != "All" and w.get_active_disposition() != _alignment_filter:
		return false
	if _gender_filter != "" and w.gender != _gender_filter:
		return false
	match _availability_filter:
		"Available":
			if not is_available(w):
				return false
		"Booked tonight":
			if not _booked_tonight.has(w.wrestler_name):
				return false
		"Injured":
			if not w.is_injured:
				return false
	if query == "":
		return true
	for text in [w.get_display_name(), w.wrestler_name, w.nickname, w.get_active_gimmick()]:
		if String(text).to_lower().contains(query):
			return true
	return false


## The sort value (higher first; Name sorts A-Z).
func _sort_value(w: Wrestler) -> float:
	match _sort:
		"Current ability":
			return MatchEngine.get_performance_rating(w)
		"Stamina":
			return float(w.stamina)
		"Condition":
			return float(w.condition)
	return float(w.popularity)


func _refresh_list() -> void:
	var query: String = _search.text.strip_edges().to_lower()
	_shown.clear()
	for w in _candidates:
		if _matches(w, query):
			_shown.append(w)
	if _sort == "Name":
		_shown.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.get_display_name() < b.get_display_name())
	else:
		_shown.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return _sort_value(a) > _sort_value(b))
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	if _shown.is_empty():
		var none := UITheme.label("Nobody matches the search and filters." if not _candidates.is_empty() else "Nobody is eligible.", "Dim")
		none.autowrap_mode = TextServer.AUTOWRAP_WORD
		_list.add_child(none)
	for w in _shown:
		var row: Button = _make_row(w)
		_rows.append(row)
		_list.add_child(row)
	_count_label.text = "%d of %s shown - sorted by %s" % [_shown.size(), UITheme.plural(_candidates.size(), "candidate"), _sort.to_lower()]
	if not _shown.has(_highlight):
		_highlight = _shown[0] if not _shown.is_empty() else null
	_update_highlight(true)


## (Phase 73) A candidate row: the name over the gimmick (or real name), then pills - gender, brand once split, an unavailable reason or
## a guest - then ability stars and condition in fixed columns, then the disposition.
func _make_row(w: Wrestler) -> Button:
	var row := Button.new()
	row.focus_mode = Control.FOCUS_NONE
	row.custom_minimum_size = Vector2(0, 56)
	row.clip_contents = true
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.pressed.connect(_select.bind(w))
	row.gui_input.connect(_on_row_input.bind(w))

	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 12
	line.offset_right = -12
	line.add_theme_constant_override("separation", 8)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_label := UITheme.label(w.get_display_name(), "H3")
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(name_label)
	var sub_text: String = w.get_active_gimmick()
	if w.get_display_name() != w.wrestler_name:
		sub_text = "%s  -  %s" % [w.wrestler_name, sub_text]
	var sub := UITheme.label(sub_text, "Small")
	sub.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(sub)
	line.add_child(names)
	line.add_child(UITheme.badge("W" if w.is_female() else "M", UITheme.PINK if w.is_female() else UITheme.TEAL))
	if Brands.is_split() and w.brand != "":
		line.add_child(UITheme.badge(w.brand, Brands.get_color(w.brand)))
	var reason: String = get_unavailable_reason(w)
	if reason != "":
		line.add_child(UITheme.badge(reason, UITheme.ORANGE))
	if _is_guest(w):
		line.add_child(_guest_badge(w))
	# (Phase 84) A boundary this match would cross.
	for key in boundary_keys:
		if not w.will_do(key):
			var refusal: Control = UITheme.badge("Won't: %s" % Wrestler.BOUNDARY_LABELS[key], UITheme.RED)
			refusal.tooltip_text = "%s refuses to take part: will not %s." % [w.get_display_name(), Wrestler.BOUNDARY_ACTIONS[key]]
			refusal.mouse_filter = Control.MOUSE_FILTER_PASS
			line.add_child(refusal)
	var stars := UITheme.label(ability_stars(w), "Small")
	stars.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	stars.custom_minimum_size = Vector2(76, 0)
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(stars)
	var condition := UITheme.label("%d%%" % w.condition, "Small")
	condition.add_theme_color_override("font_color", UITheme.stat_color(w.condition))
	condition.custom_minimum_size = Vector2(46, 0)
	condition.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	condition.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	condition.tooltip_text = "Condition"
	line.add_child(condition)
	line.add_child(UITheme.badge(w.get_active_disposition(), UITheme.disposition_color(w.get_active_disposition())))
	_ignore_mouse(line)
	row.add_child(line)
	return row


func _style_row(row: Button, selected: bool) -> void:
	var bg: Color = Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.14) if selected else UITheme.BG_CARD
	var border: Color = UITheme.GOLD if selected else UITheme.BORDER
	var normal: StyleBoxFlat = UITheme.box(bg, UITheme.RADIUS_SMALL, border, 2 if selected else 1)
	var hover: StyleBoxFlat = UITheme.box(bg if selected else UITheme.BG_CARD_ALT, UITheme.RADIUS_SMALL, border, 2 if selected else 1)
	row.add_theme_stylebox_override("normal", normal)
	row.add_theme_stylebox_override("pressed", normal)
	row.add_theme_stylebox_override("hover", hover)
	row.add_theme_stylebox_override("hover_pressed", hover)


func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)


func _select(w: Wrestler) -> void:
	_highlight = w
	_update_highlight(false)


func _on_row_input(event: InputEvent, w: Wrestler) -> void:
	if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		_highlight = w
		_confirm_selection()


## Restyles the rows, refreshes the inspector and scrolls the highlighted row into view (after the next layout if the list was just rebuilt).
func _update_highlight(wait_for_layout: bool) -> void:
	var index: int = _shown.find(_highlight)
	for i in range(_rows.size()):
		_style_row(_rows[i], i == index)
	_confirm_button.disabled = _highlight == null
	_show_inspector(_highlight)
	if index >= 0:
		_reveal(_rows[index], wait_for_layout)


func _reveal(row: Button, wait_for_layout: bool) -> void:
	if wait_for_layout:
		await get_tree().process_frame
		await get_tree().process_frame
	if is_instance_valid(row) and is_instance_valid(_list_scroll):
		_list_scroll.ensure_control_visible(row)


func _move(delta: int) -> void:
	if _shown.is_empty():
		return
	var index: int = _shown.find(_highlight)
	index = 0 if index < 0 else clampi(index + delta, 0, _shown.size() - 1)
	_highlight = _shown[index]
	_update_highlight(false)


func _confirm_selection() -> void:
	if _highlight == null:
		return
	worker_chosen.emit(_highlight)
	close()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and is_visible_in_tree():
		match event.keycode:
			KEY_UP:
				get_viewport().set_input_as_handled()
				_move(-1)
				return
			KEY_DOWN:
				get_viewport().set_input_as_handled()
				_move(1)
				return
			KEY_ENTER, KEY_KP_ENTER:
				if not event.echo:
					get_viewport().set_input_as_handled()
					_confirm_selection()
				return
	super(event)


# --- Right pane: inspector -----------------------------------------------------------------------------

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


func _show_inspector(w: Wrestler) -> void:
	for child in _inspector.get_children():
		_inspector.remove_child(child)
		child.queue_free()
	if w == null:
		var empty := UITheme.label("Nobody to show. Loosen the search or filters.", "Dim")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD
		_inspector.add_child(empty)
		return

	# Portrait, names, badges, and who they are backstage.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(_make_portrait(w))
	var ident := VBoxContainer.new()
	ident.add_theme_constant_override("separation", 4)
	ident.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ring := UITheme.label(w.get_display_name(), "H1")
	ring.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ident.add_child(ring)
	var real_bits: Array[String] = []
	if w.get_display_name() != w.wrestler_name:
		real_bits.append("Real name: %s" % w.wrestler_name)
	if w.nickname != "":
		real_bits.append("\"%s\"" % w.nickname)
	real_bits.append("%d yrs, %s" % [w.age, w.get_weight_class().to_lower()])
	var real := UITheme.label("  -  ".join(PackedStringArray(real_bits)), "Dim")
	real.autowrap_mode = TextServer.AUTOWRAP_WORD
	ident.add_child(real)
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 6)
	badges.add_theme_constant_override("v_separation", 4)
	badges.add_child(UITheme.badge(w.get_active_disposition(), UITheme.disposition_color(w.get_active_disposition())))
	badges.add_child(UITheme.badge(w.personality, UITheme.PURPLE))
	badges.add_child(UITheme.badge("Influence: %s" % INFLUENCE_WORDS[clampi(GameState.get_tier_index(w.leadership), 0, INFLUENCE_WORDS.size() - 1)], UITheme.TEAL))
	if w.masked:
		badges.add_child(UITheme.badge("Masked", UITheme.GOLD_LIGHT))
	var reason: String = get_unavailable_reason(w)
	if reason != "":
		badges.add_child(UITheme.badge(reason, UITheme.ORANGE))
	if _is_guest(w):
		badges.add_child(_guest_badge(w))
	ident.add_child(badges)
	top.add_child(ident)
	_inspector.add_child(top)

	# Condition, morale, momentum as meters.
	var morale_index: int = GameState.get_tier_index(w.morale)
	var momentum_word: String = "Rising" if w.momentum > 0 else ("Slumping" if w.momentum < 0 else "Steady")
	var meters := GridContainer.new()
	meters.columns = 3
	meters.add_theme_constant_override("h_separation", 12)
	meters.add_theme_constant_override("v_separation", 4)
	_add_meter(meters, "Condition", "%d%%" % w.condition, w.condition, UITheme.tier_color(GameState.get_tier_index(w.condition)))
	_add_meter(meters, "Morale", MORALE_WORDS[clampi(morale_index, 0, MORALE_WORDS.size() - 1)], w.morale, UITheme.tier_color(morale_index))
	_add_meter(meters, "Momentum", "%s %+d" % [momentum_word, w.momentum], 50 + w.momentum, UITheme.GREEN if w.momentum > 0 else (UITheme.RED if w.momentum < 0 else UITheme.TEXT_DIM))
	_inspector.add_child(meters)

	# In the ring: the top three styles, then the ratings that decide how a match goes.
	_inspector.add_child(UITheme.caption("In the Ring  -  %s" % ability_stars(w)))
	var ring_grid := GridContainer.new()
	ring_grid.columns = 3
	ring_grid.add_theme_constant_override("h_separation", 12)
	ring_grid.add_theme_constant_override("v_separation", 4)
	var ranked: Array = STYLES.duplicate()
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return int(w.get(a[1])) > int(w.get(b[1])))
	for i in range(3):
		_add_meter(ring_grid, String(ranked[i][0]), str(int(w.get(ranked[i][1]))), int(w.get(ranked[i][1])))
	_add_meter(ring_grid, "Stamina", str(w.stamina), w.stamina)
	_add_meter(ring_grid, "Work rate", str(w.work_rate), w.work_rate)
	_add_meter(ring_grid, "Mic skills", str(w.mic_skills), w.mic_skills)
	_add_meter(ring_grid, "Charisma", str(w.charisma), w.charisma)
	_add_meter(ring_grid, "Popularity", str(w.popularity), w.popularity)
	_add_meter(ring_grid, "Star power", str(w.star_power), w.star_power)
	_inspector.add_child(ring_grid)

	# Belts and storylines.
	_inspector.add_child(UITheme.caption("Commitments"))
	var commitments := GridContainer.new()
	commitments.columns = 2
	commitments.add_theme_constant_override("h_separation", 16)
	commitments.add_theme_constant_override("v_separation", 6)
	var belts: Array[String] = []
	for title in GameState.titles:
		if title.is_active and title.holder_names.has(w.wrestler_name):
			belts.append(title.title_name)
	_add_fact(commitments, "Belts held", ", ".join(PackedStringArray(belts)) if not belts.is_empty() else "None", UITheme.GOLD_LIGHT if not belts.is_empty() else UITheme.TEXT)
	var stories: Array[Storyline] = Storylines.get_for_wrestler(w.wrestler_name)
	var story_names: Array[String] = []
	for story in stories:
		story_names.append("%s (%s)" % [story.storyline_name, story.kind])
	var full: bool = stories.size() >= Storylines.MAX_PER_WRESTLER
	_add_fact(commitments, "Storylines", ("%d/%d: " % [stories.size(), Storylines.MAX_PER_WRESTLER]) + (", ".join(PackedStringArray(story_names)) if not story_names.is_empty() else "none"), UITheme.ORANGE if full else UITheme.TEXT)
	_add_fact(commitments, "Gimmick", w.get_active_gimmick())
	if _booked_tonight.has(w.wrestler_name):
		_add_fact(commitments, "Tonight", "Already booked on this card", UITheme.ORANGE)
	_inspector.add_child(commitments)

	# Against the target: their history together and how they get on.
	if _target != null and _target != w:
		_inspector.add_child(UITheme.caption("Against %s" % _target.get_display_name()))
		var today: int = guest_show.scheduled_total_days if guest_show != null else 0
		var history := UITheme.label(Matchups.head_to_head_text([[w.wrestler_name], [_target.wrestler_name]], today), "Small")
		history.autowrap_mode = TextServer.AUTOWRAP_WORD
		history.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		_inspector.add_child(history)
		var bond: int = Relationships.get_bond(w, _target.wrestler_name)
		_add_fact(_inspector_grid(), "Chemistry", Relationships.get_word(bond), UITheme.GREEN if bond >= Relationships.FRIEND else (UITheme.RED if bond <= Relationships.DISLIKE else UITheme.TEXT))

	# Things to know before picking them.
	var advisories: Array = _get_advisories(w)
	if not advisories.is_empty():
		_inspector.add_child(UITheme.caption("Advisory"))
		for advisory in advisories:
			var note := UITheme.label(advisory[0], "Small")
			note.add_theme_color_override("font_color", advisory[1])
			note.autowrap_mode = TextServer.AUTOWRAP_WORD
			_inspector.add_child(note)


## A fresh two-column fact grid added to the inspector.
func _inspector_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	_inspector.add_child(grid)
	return grid


## (Phase 73) One labelled meter cell: "STAMINA  72" over a thin bar, `value` 0-100.
func _add_meter(grid: GridContainer, caption_text: String, value_text: String, value: float, color: Color = Color(0, 0, 0, 0)) -> void:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	var cap := UITheme.caption(caption_text)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(cap)
	var value_label := UITheme.label(value_text, "Small")
	value_label.add_theme_color_override("font_color", color if color.a > 0.0 else UITheme.stat_color(value))
	head.add_child(value_label)
	cell.add_child(head)
	var bar: ProgressBar = UITheme.stat_bar(clampf(value, 0.0, 100.0), 0.0, color)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(bar)
	grid.add_child(cell)


## [text, color] pairs: warnings in orange/red, good news in green.
func _get_advisories(w: Wrestler) -> Array:
	var notes: Array = []
	var reason: String = get_unavailable_reason(w)
	if reason != "":
		notes.append(["%s right now - can't be booked on shows until that changes." % reason, UITheme.ORANGE])
	if _is_guest(w):
		var guests: Array[String] = Brands.get_guests(guest_show)
		if guests.has(w.wrestler_name) or guests.size() < Brands.MAX_GUESTS:
			notes.append(["A guest (%s): %s can feature up to %d guests from other brands (%d on the card so far)." % [
				_brand_of(w), guest_show.show_name, Brands.MAX_GUESTS, guests.size()], UITheme.TEXT_DIM])
		else:
			notes.append(["A guest (%s): %s already has its %d guests from other brands, so this match can't be added with them in it." % [
				_brand_of(w), guest_show.show_name, Brands.MAX_GUESTS], UITheme.ORANGE])
	if w.condition < 50:
		notes.append(["Worn down (%d%% condition): a heavy schedule risks injury." % w.condition, UITheme.ORANGE])
	var stories: int = Storylines.get_for_wrestler(w.wrestler_name).size()
	if stories == Storylines.MAX_PER_WRESTLER - 1:
		notes.append(["This fills their last storyline slot.", UITheme.TEXT_DIM])
	if w.gimmick_liking < 45:
		notes.append(["Unhappy with their gimmick - their morale may slip.", UITheme.TEXT_DIM])
	if _target != null and _target != w:
		var other: String = _target.get_display_name()
		for story in Storylines.get_for_wrestler(w.wrestler_name):
			if story.participants.has(_target.wrestler_name):
				notes.append(["Already in a storyline with %s (%s)." % [other, story.storyline_name], UITheme.RED])
				break
		var bond: int = Relationships.get_bond(w, _target.wrestler_name)
		if bond <= Relationships.ENEMY:
			notes.append(["Chemistry conflict: refuses to work with %s." % other, UITheme.RED])
		elif bond <= Relationships.DISLIKE:
			notes.append(["Chemistry conflict with %s (%s): expect stiff, riskier matches." % [other, Relationships.get_word(bond)], UITheme.ORANGE])
		elif bond >= Relationships.FRIEND:
			notes.append(["Friends with %s - they bring out the best in each other." % other, UITheme.GREEN])
	return notes


func _add_fact(grid: GridContainer, key: String, value: String, color: Color = UITheme.TEXT) -> void:
	var key_label := UITheme.label(key, "Dim")
	key_label.custom_minimum_size = Vector2(120, 0)
	grid.add_child(key_label)
	var value_label := UITheme.label(value)
	value_label.add_theme_color_override("font_color", color)
	value_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(value_label)


func _make_portrait(w: Wrestler) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(120, 120)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG_APP, UITheme.RADIUS_CONTROL, UITheme.disposition_color(w.get_active_disposition()), 2))
	var texture: Texture2D = w.get_portrait_texture()
	if texture != null:
		var picture := TextureRect.new()
		picture.texture = texture
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.add_child(picture)
	else:
		var initials := UITheme.label(_initials(w.get_display_name()), "H1")
		initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		initials.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		frame.add_child(initials)
	return frame


func _initials(display_name: String) -> String:
	var letters: String = ""
	for part in display_name.split(" ", false):
		letters += part.left(1).to_upper()
		if letters.length() >= 2:
			break
	return letters if letters != "" else "?"
