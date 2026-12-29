extends Control

## Attach to FreeAgencyScreen root. THE TALENT MARKET (reworked in phase 99): every unsigned wrestler in the world - the territories'
## markets (TalentMarket records, materialised only when you act on one) and the classic pool (GameState.free_agents) - plus your
## shortlist and the rivals' wrestlers you could take. Four tabs (a locked frame - only the table and the filter panel scroll):
##
## - FREE AGENTS: a filter panel on the left (search, saved views, territory, nationality, sex, age, height, weight, style, gimmick,
##   alignment, ability / potential minimums, interest, the most they'd want, work visa, scouted-only, camp finds) and on the right a
##   sortable table (click a column title; again to reverse) of up to ROW_LIMIT matches, a tick column for COMPARE (2-3 rows -
##   CompareTalentModal) and, for the selected row, an action bar: shortlist, scouting report, tryout, talk terms.
## - SHORTLIST: the same table for whoever you've starred, wherever they are now (free, or under contract with a rival).
## - SIGNABLE ELSEWHERE: rivals' wrestlers you can approach now (a handshake deal, a deal ending within Bidding.POACH_WINDOW_WEEKS, or
##   unhappy) or soon (a deal ending within TalentMarket.SOON_WEEKS) - Approach opens the poaching talks.
## - TERRITORIES & CAMPS: each territory's market size, your scouting cover there, and an OPEN TRYOUT CAMP (TalentMarket.hold_camp).
##
## Filtering runs over a cached list of view entries (TalentMarket.get_entries - rebuilt only when the data changes) through
## FreeAgencyFilters, so changing a filter only redraws the table.

const TABS: Array[String] = ["Free Agents", "Shortlist", "Signable Elsewhere", "Territories & Camps"]
const TAB_WHICH: Dictionary = {"Free Agents": "free", "Shortlist": "shortlist", "Signable Elsewhere": "elsewhere"}
const COLUMNS: Array[String] = ["", "Name", "Territory", "Nat.", "Sex", "Age", "Height", "Weight", "Style", "Gimmick", "Ability", "Potential", "Interest", "Wants"]
const ELSEWHERE_TITLES: Dictionary = {12: "Contract", 13: "Worth"}
const COLUMN_KEYS: Array[String] = ["", "name", "territory", "nationality", "gender", "age", "height", "weight", "style", "gimmick", "ability", "potential", "interest", "wage"]
const WIDTHS: Array[int] = [40, 240, 200, 64, 64, 54, 74, 84, 132, 190, 150, 150, 120, 120]
## On Signable Elsewhere the Interest column holds the rival's name: wider.
const ELSEWHERE_WIDTHS: Dictionary = {12: 230}
const ROW_LIMIT: int = 400
const FILTER_WIDTH: int = 360
const COMPARE_MAX: int = 3

@onready var page: VBoxContainer = $Page
var content: VBoxContainer = null    # the locked frame's body

var _tab: String = TABS[0]
## The filters, sort and selected row are STATIC (kept for the session): a screen is rebuilt from scratch when you come back to it (from
## the scouting report page, say), and they should be as you left them.
static var _filters: Dictionary = {}
var _entries: Array[Dictionary] = []      # the tab's view entries (TalentMarket.get_entries), cached
var _shown: Array[Dictionary] = []        # after filtering and sorting (every match, not just the drawn rows)
static var _sort_key: String = "ability"
static var _sort_ascending: bool = false
var _tree: Tree = null
var _count_label: Label = null
var _compare_button: Button = null
var _selection_slot: VBoxContainer = null
static var _selected_key: String = ""
var _checked: Dictionary = {}             # key -> entry, the rows ticked for comparing
var _views_option: OptionButton = null


func _ready() -> void:
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	if _filters.is_empty():
		_filters = FreeAgencyFilters.make_default()
	_build_screen()


func _build_screen() -> void:
	var subtitle: String = ""
	if GameState.promotion != null:
		TalentMarket.ensure()
		subtitle = "%s looking for work across %d territories  -  %s" % [UITheme.number(TalentMarket.get_records().size() + GameState.free_agents.size()),
			Market.REGIONS.size(), _scouting_line()]
	var frame: Dictionary = UITheme.rebuild_frame(page, "Free Agency", subtitle, TABS, _tab, _on_tab_chosen)
	content = frame["body"]
	_tree = null
	if GameState.promotion == null:
		content.add_child(UITheme.label("No game in progress.", "Dim"))
		return
	if _tab == "Territories & Camps":
		_build_camps_tab()
		return
	_load_entries()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	UITheme.fill(row)
	row.add_child(_build_results())
	row.add_child(_build_drawer())
	content.add_child(row)
	_refresh_results()


# --- The filter drawer (after phase 99, the user's request) ---------------------------------------------------------
# The filters live in a DRAWER on the right: a slim handle (always there) and the panel behind it, which slides out and back (a Tween on
# the clip box's width - the panel is anchored to the box's right edge, so it is revealed from the right). Shut, the results take the
# whole width; the header's Filters button says how many filters are on. Open / shut is remembered for the session (_drawer_open is
# static).
static var _drawer_open: bool = true
const DRAWER_TIME: float = 0.18
const HANDLE_WIDTH: int = 26
var _drawer_clip: Control = null
var _drawer_handle: Button = null
var _filters_button: Button = null
var _drawer_tween: Tween = null
var _drawer_width: float = FILTER_WIDTH
var _drawer_panel: Control = null


func _build_drawer() -> Control:
	var drawer := HBoxContainer.new()
	drawer.name = "FilterDrawer"
	drawer.add_theme_constant_override("separation", 8)
	drawer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_drawer_handle = Button.new()
	_drawer_handle.name = "DrawerHandle"
	_drawer_handle.custom_minimum_size = Vector2(HANDLE_WIDTH, 0)
	_drawer_handle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_drawer_handle.focus_mode = Control.FOCUS_NONE
	_drawer_handle.pressed.connect(_toggle_drawer)
	drawer.add_child(_drawer_handle)
	_drawer_clip = Control.new()
	_drawer_clip.name = "DrawerClip"
	_drawer_clip.clip_contents = true
	_drawer_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_drawer_panel = _build_filter_panel()
	_drawer_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_drawer_clip.add_child(_drawer_panel)
	_apply_drawer_width(FILTER_WIDTH)
	drawer.add_child(_drawer_clip)
	_update_drawer_labels()
	# Measured once it is in the tree (only then does the theme's font size count).
	_fit_drawer.call_deferred()
	return drawer


## The drawer is as wide as the panel really needs (a Control whose minimum size is bigger than its anchored rect grows past it - off
## the screen's edge), and never narrower than FILTER_WIDTH.
func _fit_drawer() -> void:
	if _drawer_panel == null or not is_instance_valid(_drawer_panel):
		return
	_apply_drawer_width(maxf(FILTER_WIDTH, _drawer_panel.get_combined_minimum_size().x))


func _apply_drawer_width(width: float) -> void:
	_drawer_width = width
	_drawer_panel.offset_left = -width
	_drawer_panel.offset_right = 0
	if _drawer_tween == null or not _drawer_tween.is_valid():
		_drawer_clip.custom_minimum_size.x = width if _drawer_open else 0.0


func _toggle_drawer() -> void:
	_drawer_open = not _drawer_open
	if _drawer_tween != null and _drawer_tween.is_valid():
		_drawer_tween.kill()
	_drawer_tween = create_tween()
	_drawer_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_drawer_tween.tween_property(_drawer_clip, "custom_minimum_size:x", _drawer_width if _drawer_open else 0.0, DRAWER_TIME)
	_update_drawer_labels()


## How many filters differ from "any".
func _count_active_filters() -> int:
	var count: int = 0
	for key in FreeAgencyFilters.DEFAULTS:
		if _filters.get(key) != FreeAgencyFilters.DEFAULTS[key] and not (key == "search" and String(_filters[key]).strip_edges() == ""):
			count += 1
	return count


func _update_drawer_labels() -> void:
	var active: int = _count_active_filters()
	if _drawer_handle != null:
		_drawer_handle.text = "›" if _drawer_open else "‹"
		_drawer_handle.tooltip_text = "Hide the filters" if _drawer_open else "Show the filters"
	if _filters_button != null:
		_filters_button.text = ("Filters (%d)" % active if active > 0 else "Filters") + ("  ›" if _drawer_open else "  ‹")
		_filters_button.tooltip_text = _drawer_handle.tooltip_text if _drawer_handle != null else ""
		if active > 0:
			_filters_button.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
		else:
			_filters_button.remove_theme_color_override("font_color")


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_selected_key = ""
	_checked.clear()
	_build_screen()


func _scouting_line() -> String:
	if Scouting.is_fog_active():
		return "Fog of War: ratings are banded until scouted - a Scout covering a territory, a tryout or a camp sharpens them"
	return "Fog of War off: every rating is exact"


func _load_entries() -> void:
	_entries = TalentMarket.get_entries(String(TAB_WHICH.get(_tab, "free")))


# --- The filter panel ---------------------------------------------------------------------------------------

func _build_filter_panel() -> Control:
	var card: PanelContainer = UITheme.card()
	card.custom_minimum_size.x = FILTER_WIDTH
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body: VBoxContainer = UITheme.scroll_body(card)
	body.add_theme_constant_override("separation", 10)

	var search := LineEdit.new()
	search.name = "Search"
	search.placeholder_text = "Search name, gimmick, country..."
	search.clear_button_enabled = true
	search.text = String(_filters["search"])
	search.text_changed.connect(func(text: String):
		_filters["search"] = text
		_refresh_results()
	)
	body.add_child(search)

	# Saved views.
	var views_row := HBoxContainer.new()
	views_row.add_theme_constant_override("separation", 6)
	_views_option = OptionButton.new()
	_views_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_views_option.add_item("Saved views...")
	for view in FreeAgencyFilters.get_saved_views():
		_views_option.add_item(String(view["name"]))
	_views_option.item_selected.connect(_on_view_chosen)
	body.add_child(_views_option)
	# (Save / Delete on a row of their own: beside the drop-down they were wider than the panel.)
	var save_view := Button.new()
	save_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_view.text = "Save"
	save_view.tooltip_text = "Save these filters as a named view (kept across games)."
	save_view.pressed.connect(_open_save_view)
	views_row.add_child(save_view)
	var delete_view := Button.new()
	delete_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	delete_view.text = "Delete"
	delete_view.tooltip_text = "Delete the chosen saved view."
	delete_view.pressed.connect(func():
		if _views_option.selected > 0:
			FreeAgencyFilters.delete_view(_views_option.get_item_text(_views_option.selected))
			_build_screen()
	)
	views_row.add_child(delete_view)
	body.add_child(views_row)
	body.add_child(HSeparator.new())

	var territories: Array[String] = []
	territories.assign(Market.REGIONS.keys())
	_add_choice(body, "Territory", "territory", territories, territories)
	var nationalities: Array[String] = FreeAgencyFilters.get_values(_entries, "nationality")
	_add_choice(body, "Nationality", "nationality", nationalities, nationalities)
	_add_choice(body, "Sex", "gender", ["Male", "Female"] as Array[String], ["Male", "Female"])
	_add_range(body, "Age", "age_min", "age_max", FreeAgencyFilters.AGE_STEPS, func(v: int): return str(v))
	_add_range(body, "Height", "height_min", "height_max", FreeAgencyFilters.HEIGHT_STEPS, func(v: int): return FreeAgencyFilters.format_height(v))
	_add_range(body, "Weight", "weight_min", "weight_max", FreeAgencyFilters.WEIGHT_STEPS, func(v: int): return "%d lbs" % v)
	var style_keys: Array[String] = []
	style_keys.assign(FreeAgencyFilters.STYLE_LABELS.keys())
	var style_labels: Array[String] = []
	for key in style_keys:
		style_labels.append(String(FreeAgencyFilters.STYLE_LABELS[key]))
	_add_choice(body, "Best style", "style", style_labels, style_keys)
	var gimmicks: Array[String] = FreeAgencyFilters.get_values(_entries, "gimmick")
	_add_choice(body, "Gimmick", "gimmick", gimmicks, gimmicks)
	_add_choice(body, "Alignment", "disposition", ["Face", "Heel", "Tweener"] as Array[String], ["Face", "Heel", "Tweener"])
	var star_labels: Array[String] = []
	for stars in FreeAgencyFilters.STAR_STEPS:
		star_labels.append("%.1f★ or better" % stars)
	_add_choice(body, "Ability", "ability_min", star_labels, FreeAgencyFilters.STAR_STEPS)
	_add_choice(body, "Potential", "potential_min", star_labels, FreeAgencyFilters.STAR_STEPS)
	var interest_labels: Array[String] = []
	var interest_values: Array = []
	for step in FreeAgencyFilters.INTEREST_STEPS:
		interest_labels.append(String(step[1]))
		interest_values.append(int(step[0]))
	_add_choice(body, "Interest in you", "interest_min", interest_labels, interest_values)
	var pay_labels: Array[String] = []
	for pay in FreeAgencyFilters.PAY_STEPS:
		pay_labels.append("Up to %s / show" % UITheme.money(pay))
	_add_choice(body, "Wants", "pay_max", pay_labels, FreeAgencyFilters.PAY_STEPS)
	_add_choice(body, "Work visa", "visa", ["Not needed", "Needed"] as Array[String], ["no", "yes"])
	_add_check(body, "Only those with scouted ratings", "known_only")
	_add_check(body, "Only new faces from tryout camps", "new_only")

	var reset := Button.new()
	reset.text = "Reset Filters"
	reset.pressed.connect(func():
		_filters = FreeAgencyFilters.make_default()
		_build_screen()
	)
	body.add_child(reset)
	return card


## A labelled drop-down: "Any" then `labels`, setting _filters[key] to the matching `values` entry ("" / 0 for Any).
func _add_choice(body: VBoxContainer, caption_text: String, key: String, labels: Array[String], values: Array) -> void:
	var option := OptionButton.new()
	option.name = "Filter_" + key
	option.add_item("Any")
	for label_text in labels:
		option.add_item(label_text)
	var index: int = values.find(_filters[key])
	option.select(index + 1 if index >= 0 else 0)
	option.item_selected.connect(func(i: int):
		_filters[key] = DefaultsHelper.blank(_filters[key]) if i == 0 else values[i - 1]
		_refresh_results()
	)
	body.add_child(_labelled(caption_text, option))


## A min / max pair of drop-downs over `steps`.
func _add_range(body: VBoxContainer, caption_text: String, min_key: String, max_key: String, steps: Array[int], format: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for pair in [[min_key, "Min"], [max_key, "Max"]]:
		var option := OptionButton.new()
		option.name = "Filter_" + String(pair[0])
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.add_item("%s: any" % pair[1])
		for step in steps:
			option.add_item(String(format.call(step)))
		var index: int = steps.find(int(_filters[pair[0]]))
		option.select(index + 1 if index >= 0 else 0)
		var key: String = String(pair[0])
		option.item_selected.connect(func(i: int):
			_filters[key] = 0 if i == 0 else steps[i - 1]
			_refresh_results()
		)
		row.add_child(option)
	body.add_child(_labelled(caption_text, row))


func _add_check(body: VBoxContainer, text: String, key: String) -> void:
	var check := CheckBox.new()
	check.name = "Filter_" + key
	check.text = text
	check.button_pressed = bool(_filters[key])
	check.focus_mode = Control.FOCUS_NONE
	check.toggled.connect(func(pressed: bool):
		_filters[key] = pressed
		_refresh_results()
	)
	body.add_child(check)


func _labelled(caption_text: String, control: Control) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.add_child(UITheme.caption(caption_text))
	box.add_child(control)
	return box


func _on_view_chosen(index: int) -> void:
	if index <= 0:
		return
	var view_name: String = _views_option.get_item_text(index)
	for view in FreeAgencyFilters.get_saved_views():
		if String(view["name"]) == view_name:
			_filters = FreeAgencyFilters.make_default()
			_filters.merge(view["filters"], true)
			_build_screen()
			return


func _open_save_view() -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(420, 0)
	popup.add_child(box)
	box.add_child(UITheme.label("Save this view", "H3"))
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "e.g. Japanese juniors under 25"
	box.add_child(name_edit)
	var save := Button.new()
	save.text = "Save View"
	UITheme.make_primary(save)
	var do_save := func():
		if name_edit.text.strip_edges() == "":
			return
		FreeAgencyFilters.save_view(name_edit.text, _filters)
		popup.hide()
		_build_screen()
	save.pressed.connect(do_save)
	name_edit.text_submitted.connect(func(_t: String): do_save.call())
	box.add_child(save)
	popup.popup_centered(Vector2(460, 0))
	name_edit.grab_focus()


# --- The results ------------------------------------------------------------------------------------------------

func _build_results() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	UITheme.fill(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	_count_label = UITheme.label("", "Dim")
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_count_label)
	_filters_button = Button.new()
	_filters_button.name = "FiltersButton"
	_filters_button.focus_mode = Control.FOCUS_NONE
	_filters_button.pressed.connect(_toggle_drawer)
	header.add_child(_filters_button)
	_compare_button = Button.new()
	_compare_button.text = "Compare"
	_compare_button.tooltip_text = "Tick two or three rows to compare them side by side."
	_compare_button.pressed.connect(_open_compare)
	header.add_child(_compare_button)
	var clear := Button.new()
	clear.text = "Clear Ticks"
	clear.pressed.connect(func():
		_checked.clear()
		_refresh_results()
	)
	header.add_child(clear)
	column.add_child(header)

	_tree = Tree.new()
	_tree.columns = COLUMNS.size()
	_tree.column_titles_visible = true
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_ROW
	for i in range(COLUMNS.size()):
		var title: String = String(ELSEWHERE_TITLES.get(i, COLUMNS[i])) if _tab == "Signable Elsewhere" else COLUMNS[i]
		_tree.set_column_title(i, title)
		_tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		_tree.set_column_custom_minimum_width(i, int(ELSEWHERE_WIDTHS.get(i, WIDTHS[i])) if _tab == "Signable Elsewhere" else WIDTHS[i])
		_tree.set_column_expand(i, false)
	_tree.set_column_expand(1, true)
	_tree.column_title_clicked.connect(_on_title_clicked)
	_tree.item_selected.connect(_on_row_selected)
	_tree.item_activated.connect(_open_report_for_selected)
	_tree.item_edited.connect(_on_item_edited)
	UITheme.fill_tree(_tree, 240)
	column.add_child(_tree)

	var bar: PanelContainer = UITheme.card("CardAlt")
	_selection_slot = VBoxContainer.new()
	_selection_slot.add_theme_constant_override("separation", 8)
	bar.add_child(_selection_slot)
	column.add_child(bar)
	return column


## Filters and sorts the cached entries and redraws the table (at most ROW_LIMIT rows) and the selection bar.
func _refresh_results() -> void:
	if _tree == null:
		return
	_shown = FreeAgencyFilters.filter(_entries, _filters)
	FreeAgencyFilters.sort(_shown, _sort_key, _sort_ascending)
	_tree.clear()
	var root: TreeItem = _tree.create_item()
	var elsewhere: bool = _tab == "Signable Elsewhere"
	for i in range(mini(_shown.size(), ROW_LIMIT)):
		var entry: Dictionary = _shown[i]
		var item: TreeItem = _tree.create_item(root)
		item.set_metadata(0, String(entry["key"]))
		item.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
		item.set_editable(0, true)
		item.set_checked(0, _checked.has(String(entry["key"])))
		var display_name: String = ("★ " if bool(entry["shortlisted"]) else "") + String(entry["name"]) + ("  (new)" if bool(entry.get("new", false)) else "")
		item.set_text(1, display_name)
		item.set_custom_font(1, UITheme.heading_font())
		if bool(entry["shortlisted"]):
			item.set_custom_color(1, UITheme.GOLD_LIGHT)
		item.set_text(2, String(entry["territory"]))
		item.set_text(3, Languages.get_code(String(entry["nationality"])))
		item.set_tooltip_text(3, String(entry["nationality"]))
		item.set_text(4, "M" if String(entry["gender"]) == "Male" else "F")
		item.set_text(5, str(int(entry["age"])))
		item.set_text(6, FreeAgencyFilters.format_height(int(entry["height"])))
		item.set_text(7, "%d lbs" % int(entry["weight"]))
		item.set_text(8, FreeAgencyFilters.style_label(String(entry["style"])))
		item.set_text(9, String(entry["gimmick"]))
		var ability: String = String(entry["ability"]["display"])
		var potential: String = String(entry["potential"]["display"])
		item.set_text(10, ability)
		item.set_custom_color(10, UITheme.TEXT_MUTED if ability == Scouting.UNKNOWN else UITheme.GOLD)
		item.set_text(11, potential)
		item.set_custom_color(11, UITheme.TEXT_MUTED if potential == Scouting.UNKNOWN else UITheme.GOLD_LIGHT)
		if elsewhere:
			item.set_text(12, String(entry["employer"]))
			item.set_tooltip_text(12, String(entry["status"]))
			item.set_custom_color(12, UITheme.GREEN if bool(entry.get("poachable", false)) else UITheme.TEXT_DIM)
		else:
			item.set_text(12, TalentMarket.get_interest_word(int(entry["interest"])))
			item.set_custom_color(12, TalentMarket.get_interest_color(int(entry["interest"])))
		item.set_text(13, UITheme.money(int(entry["wage"])))
		if String(entry["status"]).begins_with("Bid"):
			item.set_custom_color(13, UITheme.ORANGE)
			item.set_tooltip_text(13, String(entry["status"]))
		for col in [2, 3, 4, 5, 6, 7, 8, 9]:
			item.set_custom_color(col, UITheme.TEXT_DIM)
		var stripe: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
		if String(entry["key"]) == _selected_key:
			stripe = UITheme.BG_ROW_SELECTED
		for col in range(COLUMNS.size()):
			item.set_custom_bg_color(col, stripe)
	# The sorted column's title shows which way it runs.
	for i in range(COLUMNS.size()):
		var title: String = String(ELSEWHERE_TITLES.get(i, COLUMNS[i])) if elsewhere else COLUMNS[i]
		var arrow: String = ""
		if COLUMN_KEYS[i] != "" and COLUMN_KEYS[i] == _sort_key:
			arrow = " ▲" if _sort_ascending else " ▼"
		_tree.set_column_title(i, title + arrow)
	var total: int = _entries.size()
	if _shown.is_empty():
		_count_label.text = "Nobody matches these filters (%s in this list)." % UITheme.number(total)
	elif _shown.size() > ROW_LIMIT:
		_count_label.text = "Showing the first %d of %s matches (%s in this list) - narrow the filters to see the rest." % [ROW_LIMIT, UITheme.number(_shown.size()), UITheme.number(total)]
	else:
		# (Written out: UITheme.plural would say "matchs".)
		_count_label.text = ("%s matches of %s" % [UITheme.number(_shown.size()), UITheme.number(total)]) if _shown.size() != 1 else "1 match of %s" % UITheme.number(total)
	_compare_button.text = "Compare (%d)" % _checked.size()
	_compare_button.disabled = _checked.size() < 2
	_update_drawer_labels()
	_build_selection_bar()


func _on_title_clicked(column: int, mouse_button_index: int) -> void:
	if mouse_button_index != MOUSE_BUTTON_LEFT or column <= 0 or column >= COLUMN_KEYS.size():
		return
	var key: String = COLUMN_KEYS[column]
	if _tab == "Signable Elsewhere" and column == 12:
		key = "status"
	if key == _sort_key:
		_sort_ascending = not _sort_ascending
	else:
		_sort_key = key
		# Numbers start with the biggest; words with A.
		_sort_ascending = key in ["name", "territory", "nationality", "gender", "style", "gimmick", "status", "age", "wage"]
	_refresh_results()


func _find_entry(key: String) -> Dictionary:
	for entry in _entries:
		if String(entry["key"]) == key:
			return entry
	return {}


func _on_row_selected() -> void:
	var item: TreeItem = _tree.get_selected()
	if item == null:
		return
	_selected_key = String(item.get_metadata(0))
	_paint_selection()
	_build_selection_bar()


## The selected row in gold, the others back to their stripes - repainted in place (a row's custom background hides the Tree's own
## "selected" style, see docs/architecture/godot_gotchas.md), so the table keeps its scroll.
func _paint_selection() -> void:
	var item: TreeItem = _tree.get_root().get_first_child() if _tree != null and _tree.get_root() != null else null
	var i: int = 0
	while item != null:
		var stripe: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
		if String(item.get_metadata(0)) == _selected_key:
			stripe = UITheme.BG_ROW_SELECTED
		for col in range(COLUMNS.size()):
			item.set_custom_bg_color(col, stripe)
		item = item.get_next()
		i += 1


## A tick in the first column: rows for Compare (at most COMPARE_MAX).
func _on_item_edited() -> void:
	var item: TreeItem = _tree.get_edited()
	if item == null:
		return
	var key: String = String(item.get_metadata(0))
	if item.is_checked(0):
		if _checked.size() >= COMPARE_MAX:
			item.set_checked(0, false)
			UIManager.show_toast("You can compare up to %d at a time." % COMPARE_MAX, true)
		else:
			_checked[key] = _find_entry(key)
	else:
		_checked.erase(key)
	_compare_button.text = "Compare (%d)" % _checked.size()
	_compare_button.disabled = _checked.size() < 2


func _open_compare() -> void:
	var picked: Array[Dictionary] = []
	for key in _checked:
		if not (_checked[key] as Dictionary).is_empty():
			picked.append(_checked[key])
	if picked.size() < 2:
		return
	var modal := CompareTalentModal.new()
	add_child(modal)
	modal.open(picked)


# --- The selected row's action bar ---------------------------------------------------------------------------------

func _build_selection_bar() -> void:
	if _selection_slot == null:
		return
	for child in _selection_slot.get_children():
		_selection_slot.remove_child(child)
		child.queue_free()
	var entry: Dictionary = _find_entry(_selected_key) if _selected_key != "" else {}
	if entry.is_empty():
		_selection_slot.add_child(UITheme.label("Select someone to act on them - double-click opens their scouting report. Tick rows to compare them.", "Dim"))
		return
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	var title := UITheme.label(String(entry["name"]), "H3")
	title.add_theme_font_override("font", UITheme.heading_font())
	top.add_child(title)
	if String(entry["employer"]) != "":
		top.add_child(UITheme.badge(String(entry["employer"]), UITheme.ORANGE))
	if bool(entry["visa"]):
		top.add_child(UITheme.badge("Work visa needed", UITheme.TEXT_DIM))
	var facts := UITheme.label("%s  ·  %s  ·  %s, %d  ·  %s, %d lbs  ·  %s  ·  %s" % [entry["territory"], entry["nationality"], entry["gender"], int(entry["age"]),
		FreeAgencyFilters.format_height(int(entry["height"])), int(entry["weight"]), FreeAgencyFilters.style_label(String(entry["style"])), entry["gimmick"]], "Small")
	facts.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(facts)
	_selection_slot.add_child(top)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	var star := Button.new()
	star.text = "★ Shortlisted" if bool(entry["shortlisted"]) else "☆ Shortlist"
	star.pressed.connect(_toggle_shortlist.bind(String(entry["key"])))
	buttons.add_child(star)
	var w: Wrestler = entry.get("wrestler")
	if String(entry["employer"]) != "":
		var profile := Button.new()
		profile.text = "View Profile"
		profile.pressed.connect(func():
			GameState.selected_wrestler = w
			UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")
		)
		buttons.add_child(profile)
		var approach := Button.new()
		approach.text = "Approach"
		UITheme.make_primary(approach)
		var problem: String = Bidding.check_can_poach(w)
		approach.disabled = problem != ""
		approach.tooltip_text = problem if problem != "" else "%s. Buyout to %s: %s." % [String(entry["status"]), entry["employer"], UITheme.money(Bidding.get_buyout_fee(w))]
		approach.pressed.connect(_approach.bind(w))
		buttons.add_child(approach)
	else:
		var report := Button.new()
		report.text = "Scouting Report"
		report.tooltip_text = "Their full profile and your scouts' notes - assign a Scout from there."
		report.pressed.connect(_open_report.bind(String(entry["key"])))
		buttons.add_child(report)
		var tryout := Button.new()
		tryout.text = "Book Tryout"
		tryout.pressed.connect(_act.bind(String(entry["key"]), "tryout"))
		buttons.add_child(tryout)
		var talk := Button.new()
		talk.text = "Talk Terms"
		UITheme.make_primary(talk)
		talk.disabled = not FreeAgency.has_free_spot()
		talk.tooltip_text = "Your roster is full." if talk.disabled else "Open contract talks (they're %s)." % TalentMarket.get_interest_word(int(entry["interest"])).to_lower()
		talk.pressed.connect(_act.bind(String(entry["key"]), "negotiate"))
		buttons.add_child(talk)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(spacer)
	var summary := UITheme.label("Ability %s  ·  Potential %s  ·  %s  ·  wants about %s a show" % [entry["ability"]["display"], entry["potential"]["display"],
		TalentMarket.get_interest_word(int(entry["interest"])), UITheme.money(int(entry["wage"]))], "Small")
	summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buttons.add_child(summary)
	_selection_slot.add_child(buttons)


func _toggle_shortlist(key: String) -> void:
	var result: String = TalentMarket.toggle_shortlist(key)
	if result == "full":
		UIManager.show_toast("Your shortlist is full (%d) - take someone off first." % TalentMarket.SHORTLIST_MAX, true)
		return
	_load_entries()
	_refresh_results()


func _open_report_for_selected() -> void:
	if _selected_key != "" and String(_find_entry(_selected_key).get("employer", "")) == "":
		_open_report(_selected_key)


## The Wrestler behind a row - a market record is materialised into a real free agent first (TalentMarket.materialize). The row's
## key changes (m:<id> -> w:<name>), so the selection follows it.
func _resolve(key: String) -> Wrestler:
	var entry: Dictionary = _find_entry(key)
	if entry.is_empty():
		return null
	var materialising: bool = entry.get("wrestler") == null
	var w: Wrestler = TalentMarket.get_wrestler_for(entry)
	if w != null:
		_selected_key = "w:%s" % w.wrestler_name
		if materialising:
			_reload()
	return w


## The scouting report is the wrestler profile's Report tab (the profile serves free agents too - their ratings as the scouts see them,
## Talk Terms / Book Tryout / Shortlist in its top strip). Back returns here with the filters, sort and selection as they were (static,
## so they outlive this screen being rebuilt).
func _open_report(key: String) -> void:
	var w: Wrestler = _resolve(key)
	if w == null:
		return
	GameState.selected_wrestler = w
	UIManager.set_tab("res://ui/screens/wrestler_detail_screen.tscn", "Report")
	UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")


func _act(key: String, action: String) -> void:
	var w: Wrestler = _resolve(key)
	if w == null:
		return
	if action == "tryout":
		_open_tryout(w)
	else:
		_open_negotiation(w)


## The data changed (a signing, a scout assigned, a record materialised): the entries are rebuilt, the filters and scroll kept.
func _reload() -> void:
	_load_entries()
	_refresh_results()


func _open_tryout(w: Wrestler) -> void:
	await get_tree().process_frame
	var popup := TryoutPopup.new()
	add_child(popup)
	popup.booked.connect(_on_tryout_booked.bind(w))
	popup.open(w)


func _on_tryout_booked(w: Wrestler) -> void:
	Scouting.on_tryout_booked(w)
	_reload()


func _open_negotiation(w: Wrestler) -> void:
	await get_tree().process_frame
	var popup := ContractPopup.new()
	add_child(popup)
	popup.agreed.connect(_build_screen)
	popup.open_wrestler(w, true)
	_reload()


func _approach(w: Wrestler) -> void:
	var popup := ContractPopup.new()
	add_child(popup)
	popup.agreed.connect(_build_screen)
	popup.open_poach(w)


# --- Territories & camps ------------------------------------------------------------------------------------------

## Each territory: its market, your scouting cover, and an open tryout camp (TalentMarket.hold_camp).
func _build_camps_tab() -> void:
	var body: VBoxContainer = UITheme.scroll_body(content)
	body.add_theme_constant_override("separation", 10)
	var intro := UITheme.label("Every territory has its own free agents. A Scout covering a territory's scouting patch (Staff, or Deploy Scout on the Events screen's Market map) gives you a rough read on everyone there; an open tryout camp lets you see them properly and turns up a few unknown rookies. One camp per territory every %d days." % TalentMarket.CAMP_COOLDOWN_DAYS, "Dim")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(intro)
	var covered: Dictionary = TalentMarket.get_covered_territories()
	var home: String = Market.get_home_region()
	var names: Array[String] = Market.get_region_names()
	for territory in names:
		var card: PanelContainer = UITheme.card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		card.add_child(row)
		var name_box := VBoxContainer.new()
		name_box.custom_minimum_size.x = 300
		var title := UITheme.label(territory + ("  (home)" if territory == home else ""))
		title.add_theme_font_override("font", UITheme.heading_font())
		name_box.add_child(title)
		var sub := UITheme.label(Market.get_group(territory), "Small")
		sub.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		name_box.add_child(sub)
		row.add_child(name_box)
		row.add_child(_camp_stat("Free agents", UITheme.number(TalentMarket.count_in(territory)), UITheme.TEXT))
		var bank: String = Scouting.get_territory_for_market(territory)
		var cover: String = "No scouting network" if bank == "" else ("Scout on patch" if covered.has(territory) else "No scout there")
		row.add_child(_camp_stat("Scouting", cover, UITheme.GREEN if covered.has(territory) else UITheme.TEXT_DIM))
		var last: int = TalentMarket.get_last_camp(territory)
		row.add_child(_camp_stat("Last camp", GameState.get_date_from_total_days(last) if last >= 0 else "Never", UITheme.TEXT_DIM))
		row.add_child(_camp_stat("Camp cost", UITheme.money(TalentMarket.get_camp_cost(territory)), UITheme.TEXT))
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(spacer)
		var browse := Button.new()
		browse.text = "Browse"
		browse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		browse.pressed.connect(_browse_territory.bind(territory))
		row.add_child(browse)
		var camp := Button.new()
		camp.text = "Hold Tryout Camp"
		camp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var problem: String = TalentMarket.check_camp(territory)
		camp.disabled = problem != ""
		camp.tooltip_text = problem if problem != "" else "See everyone in %s properly, and find a few new faces." % territory
		camp.pressed.connect(_hold_camp.bind(territory))
		row.add_child(camp)
		body.add_child(card)


func _camp_stat(caption_text: String, value: String, color: Color) -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 210
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(UITheme.caption(caption_text))
	var value_label := UITheme.label(value)
	value_label.add_theme_color_override("font_color", color)
	box.add_child(value_label)
	return box


func _browse_territory(territory: String) -> void:
	_filters = FreeAgencyFilters.make_default()
	_filters["territory"] = territory
	_on_tab_chosen("Free Agents")


func _hold_camp(territory: String) -> void:
	var result: Dictionary = TalentMarket.hold_camp(territory)
	UIManager.show_toast(String(result["text"]), not bool(result["ok"]))
	_build_screen()


## (The blank value for a filter key's type: "" / 0 / 0.0 / false.)
class DefaultsHelper:
	static func blank(value: Variant) -> Variant:
		match typeof(value):
			TYPE_INT:
				return 0
			TYPE_FLOAT:
				return 0.0
			TYPE_BOOL:
				return false
		return ""
