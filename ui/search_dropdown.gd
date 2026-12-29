extends PanelContainer

## (Phase 103) The top bar's SEARCH RESULTS, as a drop-down hanging from the search box (it replaced phase 60's RichSearchModal overlay,
## which opened a second search field in the middle of the screen). You keep typing in the top bar's own field; MainLayout positions this
## under the box at the box's width, feeds it the text (set_query) and passes on Up / Down / Enter (move, open_highlighted). Category
## chips narrow the list; each result is a compact row - initials or portrait, the name, a kind badge (and a wrestler's belts), the detail
## line - and clicking one (or Enter) emits `picked` with it. Results come from Search.query; MainLayout calls Search.open.
## No class_name on purpose: MainLayout preloads it by path, so an editor that hasn't rescanned its classes can still parse the layout.

signal picked(result: Dictionary)

const MAX_LIST_HEIGHT: float = 760.0
const ROW_HEIGHT: float = 64.0
const QUERY_LIMIT: int = 200
const SHOWN_LIMIT: int = 40
const CHIPS: Array[String] = ["All", "Workers", "Promotions", "Titles", "Shows", "Groups", "Staff"]
## Which Search result kinds each chip keeps ("All" keeps everything).
const CHIP_KINDS: Dictionary = {
	"Workers": ["Wrestler", "Free agent", "Trainee", "Prospect", "Alumni", "Rival worker"],
	"Promotions": ["Promotion"],
	"Titles": ["Title", "Rival title"],
	"Shows": ["Show"],
	"Groups": ["Tag Team", "Trio", "Stable", "Storyline"],
	"Staff": ["Staff"],
}
## The colour of each kind's badge (and its initials tile).
## (A getter, not a const: the colours follow the Settings theme - UITheme.apply_palette.)
static var KIND_COLORS: Dictionary:
	get: return {
	"Wrestler": UITheme.GOLD, "Free agent": UITheme.TEAL, "Trainee": UITheme.LIME, "Prospect": UITheme.LIME, "Alumni": UITheme.TEXT_DIM,
	"Title": UITheme.GOLD_LIGHT, "Show": UITheme.BLUE, "Tag Team": UITheme.PURPLE, "Trio": UITheme.PURPLE, "Stable": UITheme.PURPLE,
	"Storyline": UITheme.ORANGE, "Staff": UITheme.GREEN, "Promotion": UITheme.RED, "Rival worker": UITheme.ORANGE, "Rival title": UITheme.ORANGE,
}

var _query: String = ""
var _chip: String = "All"
var _chips: Dictionary = {}
var _scroll: ScrollContainer = null
var _list: VBoxContainer = null
var _count_label: Label = null
var _results: Array[Dictionary] = []
var _rows: Array[PanelContainer] = []
var _highlight: int = 0


func _ready() -> void:
	top_level = true
	z_index = 50
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UITheme.box(UITheme.BG_CARD, UITheme.RADIUS_PANEL, UITheme.GOLD, 2, 14, 12))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)

	var chip_row := HFlowContainer.new()
	chip_row.add_theme_constant_override("h_separation", 8)
	chip_row.add_theme_constant_override("v_separation", 6)
	var group := ButtonGroup.new()
	for chip_name in CHIPS:
		var chip: Button = UITheme.toggle_chip(chip_name, UITheme.GOLD, chip_name == _chip)
		chip.button_group = group
		# (The top bar's field keeps the focus, so typing carries on.)
		chip.focus_mode = Control.FOCUS_NONE
		chip.pressed.connect(func():
			_chip = chip_name
			_refresh()
		)
		_chips[chip_name] = chip
		chip_row.add_child(chip)
	column.add_child(chip_row)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	column.add_child(_scroll)

	_count_label = UITheme.label("", "Small")
	_count_label.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	column.add_child(_count_label)


## Shows the results for `text` (the top bar's field changed).
func set_query(text: String) -> void:
	_query = text.strip_edges()
	_refresh()


func _refresh() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	_results.clear()
	_highlight = 0
	for result in Search.query(_query, QUERY_LIMIT):
		if _chip == "All" or (CHIP_KINDS[_chip] as Array).has(String(result["kind"])):
			_results.append(result)
	var total: int = _results.size()
	_results = _results.slice(0, SHOWN_LIMIT)
	if _results.is_empty():
		_list.add_child(UITheme.label("Nothing matches \"%s\"%s." % [_query, "" if _chip == "All" else " in %s" % _chip], "Dim"))
	for i in range(_results.size()):
		var row: PanelContainer = _build_row(_results[i], i)
		_rows.append(row)
		_list.add_child(row)
	_count_label.text = "%d found%s  -  Up / Down to move, Enter to open, Esc to close" % [total, (" (showing the first %d)" % SHOWN_LIMIT) if total > SHOWN_LIMIT else ""]
	_scroll.custom_minimum_size.y = clampf(maxf(_results.size(), 1) * (ROW_HEIGHT + 4.0), ROW_HEIGHT, MAX_LIST_HEIGHT)
	reset_size()
	_restyle()


## One result as a compact row: picture, name, kind badge (and a wrestler's belts), and the detail on the right.
func _build_row(result: Dictionary, index: int) -> PanelContainer:
	var card: PanelContainer = UITheme.card("CardAlt")
	card.custom_minimum_size.y = ROW_HEIGHT
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var kind: String = String(result["kind"])
	var color: Color = KIND_COLORS.get(kind, UITheme.TEXT_DIM)
	var payload: Variant = result["payload"]
	row.add_child(_make_picture(String(result["label"]), payload, color))
	var display: String = (payload as Wrestler).get_display_name() if payload is Wrestler else String(result["label"])
	var name_label := UITheme.label(display)
	name_label.add_theme_font_override("font", UITheme.heading_font())
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_label)
	var badge: PanelContainer = UITheme.badge(kind, color)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	if payload is Wrestler:
		for title in GameState.titles:
			if title.is_active and title.holder_names.has((payload as Wrestler).wrestler_name):
				var belt: PanelContainer = UITheme.badge("★ %s" % title.title_name, UITheme.GOLD)
				belt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(belt)
	var detail := UITheme.label(String(result["detail"]), "Small")
	detail.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(detail)
	UITheme.ignore_mouse(row)
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_open(index)
	)
	card.mouse_entered.connect(func():
		_highlight = index
		_restyle()
	)
	return card


## A wrestler's portrait if they have one, else a tile with the name's initials in the kind's colour.
func _make_picture(label_text: String, payload: Variant, color: Color) -> Control:
	if payload is Wrestler and (payload as Wrestler).get_portrait_texture() != null:
		var picture := TextureRect.new()
		picture.texture = (payload as Wrestler).get_portrait_texture()
		picture.custom_minimum_size = Vector2(44, 44)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return picture
	if payload is Rival:
		return UITheme.monogram((payload as Rival).abbreviation, (payload as Rival).color, 44.0)
	var letters: String = ""
	for part in label_text.split(" ", false):
		letters += part.left(1).to_upper()
		if letters.length() >= 2:
			break
	return UITheme.monogram(letters if letters != "" else "?", color, 44.0)


func _restyle() -> void:
	for i in range(_rows.size()):
		_rows[i].theme_type_variation = "CardSelected" if i == _highlight else "CardAlt"
	if _highlight >= 0 and _highlight < _rows.size():
		_scroll.ensure_control_visible(_rows[_highlight])


## Moves the highlight (Up / Down in the top bar's field).
func move(delta: int) -> void:
	if _rows.is_empty():
		return
	_highlight = clampi(_highlight + delta, 0, _rows.size() - 1)
	_restyle()


## Opens the highlighted result (Enter in the top bar's field). False if there was nothing to open.
func open_highlighted() -> bool:
	if _highlight < 0 or _highlight >= _results.size():
		return false
	_open(_highlight)
	return true


func _open(index: int) -> void:
	if index >= 0 and index < _results.size():
		picked.emit(_results[index])
