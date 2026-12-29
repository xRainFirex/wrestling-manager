extends Control

## Attach to TitlesScreen root. A LOCKED-FRAME screen (see UITheme.locked_page): a tab bar with the Divisions and Create New Title buttons on its right, and
## one Tree table per tab that scrolls on its own:
##   Active Championships - titles that are active and held
##   Vacant / Inactive    - titles with no champion right now, and retired ones
##   Title History        - every reign, current and past, with who held it (found from the wrestlers' own reign lists, which share the TitleReign objects)
## Click a row to open the title.

const COLUMN_TITLES: Array[String] = [
	"Name", "Type", "Division", "Brand", "Holder(s)", "Defences", "Days Held",
	"Prestige", "Fan Opinion", "Status"
]
const COLUMN_WIDTHS: Array[int] = [420, 150, 120, 150, 340, 130, 130, 130, 160, 140]

const TABS: Array[String] = ["Active Championships", "Vacant / Inactive", "Title History"]
const HISTORY_COLUMNS: Array[String] = ["Title", "Champion(s)", "Reign", "Defences", "Won", "Ended"]
const HISTORY_WIDTHS: Array[int] = [420, 340, 130, 130, 170, 170]

const PRESET_TYPES: Array[String] = [
	"Singles", "Tag Team", "Trios", "Stable",
	"Lightweight", "Hardcore", "24/7"
]

## Colour per title type, so the table has a bit of variety at a glance.
## (Getters, not consts: the colours follow the Settings theme - UITheme.apply_palette.)
static var TYPE_COLORS: Dictionary:
	get: return {
	"Singles": UITheme.GOLD,
	"Tag Team": UITheme.TEAL,
	"Trios": UITheme.PURPLE,
	"Stable": UITheme.PURPLE,
	"Women's": UITheme.PINK,
	"Lightweight": UITheme.BLUE,
	"Hardcore": UITheme.RED,
	"24/7": UITheme.ORANGE,
}

static var DIVISION_COLORS: Dictionary:
	get: return {
	"Men's": UITheme.BLUE,
	"Women's": UITheme.PINK,
	"Open": UITheme.PURPLE,
}

@onready var page: VBoxContainer = $Page

var tree: Tree = null                 # the table of the tab showing
var create_button: Button = null
var _tab: String = TABS[0]
var _body: VBoxContainer = null


func _ready() -> void:
	_build()


## The whole page: tab bar with its buttons, and the tab body. (Rebuilt after a title is created.)
func _build() -> void:
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	var vacant_count: int = 0
	for title in GameState.titles:
		if title.is_active and title.is_vacant:
			vacant_count += 1
	var subtitle: String = "%s  -  %d vacant" % [UITheme.plural(GameState.titles.size(), "title"), vacant_count]
	var frame: Dictionary = UITheme.locked_page("Titles", subtitle, TABS, _tab, _on_tab_chosen)
	# Men's and women's divisions, and whether men and women work together (see DivisionsPopup); and a new belt.
	var divisions_button := Button.new()
	divisions_button.text = "Divisions"
	divisions_button.pressed.connect(_open_divisions_popup)
	frame["actions"].add_child(divisions_button)
	create_button = Button.new()
	create_button.text = "Create New Title"
	UITheme.make_primary(create_button)
	create_button.pressed.connect(_open_create_title_popup)
	frame["actions"].add_child(create_button)
	page.add_child(frame["page"])
	_body = frame["body"]
	_show_tab()


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_show_tab()


func _show_tab() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	tree = null
	match _tab:
		"Active Championships":
			_show_titles(GameState.titles.filter(func(t: Title) -> bool: return t.is_active and not t.is_vacant), "No championship is held right now.")
		"Vacant / Inactive":
			_show_titles(GameState.titles.filter(func(t: Title) -> bool: return not t.is_active or t.is_vacant), "Every title is active and has a champion.")
		"Title History":
			_show_history()


func _make_tree(titles: Array, widths: Array[int]) -> Tree:
	var table := Tree.new()
	table.columns = titles.size()
	table.column_titles_visible = true
	table.hide_root = true
	UITheme.fill(table)
	for i in range(titles.size()):
		table.set_column_title(i, String(titles[i]))
		table.set_column_custom_minimum_width(i, widths[i])
		table.set_column_expand(i, false)
		table.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
	table.set_column_expand(titles.size() - 1, true)
	table.item_selected.connect(_on_row_selected)
	return table


func _show_titles(titles: Array, empty_text: String) -> void:
	if titles.is_empty():
		_body.add_child(UITheme.label(empty_text, "Dim"))
		return
	tree = _make_tree(COLUMN_TITLES, COLUMN_WIDTHS)
	_body.add_child(tree)
	_populate_titles(titles)


func _populate_titles(titles: Array) -> void:
	tree.clear()
	var root: TreeItem = tree.create_item()

	for i in range(titles.size()):
		var title: Title = titles[i]
		var item: TreeItem = tree.create_item(root)
		item.set_text(0, title.title_name)
		item.set_custom_font(0, UITheme.heading_font())
		item.set_custom_font_size(0, UITheme.SIZE_H3)
		item.set_custom_color(0, UITheme.GOLD if title.get_status() == "Active" else UITheme.TEXT_DIM)

		item.set_text(1, title.title_type)
		item.set_custom_color(1, TYPE_COLORS.get(title.title_type, UITheme.TEXT))
		item.set_custom_font(1, UITheme.heading_font())

		item.set_text(2, title.division)
		item.set_custom_color(2, DIVISION_COLORS.get(title.division, UITheme.TEXT))

		item.set_text(3, Brands.display(title.brand))
		item.set_custom_color(3, UITheme.TEXT_DIM)

		item.set_text(4, title.get_holder_display())
		item.set_custom_color(4, UITheme.TEXT if not title.is_vacant else UITheme.TEXT_MUTED)

		item.set_text(5, str(title.defences))
		item.set_text(6, str(title.get_days_held()))
		item.set_custom_color(5, UITheme.TEXT_DIM)
		item.set_custom_color(6, UITheme.TEXT_DIM)

		item.set_text(7, str(title.prestige))
		item.set_custom_color(7, UITheme.stat_color(title.prestige))
		item.set_text(8, str(title.fan_opinion))
		item.set_custom_color(8, UITheme.stat_color(title.fan_opinion))
		item.set_custom_font(7, UITheme.heading_font())
		item.set_custom_font(8, UITheme.heading_font())

		item.set_text(9, title.get_status())
		item.set_custom_font(9, UITheme.heading_font())
		item.set_metadata(0, title)

		if title.get_status() == "Retired":
			item.set_custom_color(9, UITheme.TEXT_MUTED)
		elif title.get_status() == "Vacant":
			item.set_custom_color(9, UITheme.RED)
		else:
			item.set_custom_color(9, UITheme.GREEN)

		var row_color: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
		for col in range(COLUMN_TITLES.size()):
			item.set_custom_bg_color(col, row_color)


# --- Title history -------------------------------------------------------------------------------------

## Every reign, newest first: the ones still running, then the completed ones (Title.history), each with who held it.
func get_history_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and not title.holder_names.is_empty():
			rows.append({"title": title, "champions": title.get_holder_display(), "days": title.get_days_held(), "defences": title.defences,
				"won": title.reign_start_display, "ended": "Current", "sort": title.reign_start_total_days, "current": true})
		for i in range(title.history.size() - 1, -1, -1):
			var reign: TitleReign = title.history[i]
			rows.append({"title": title, "champions": _reign_holders(reign), "days": reign.days_held, "defences": reign.defences,
				"won": reign.start_date, "ended": reign.end_date, "sort": -1000000 + i, "current": false})
	# Current reigns first (newest start first), then past ones with the most recently ended first.
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["current"] != b["current"]:
			return a["current"]
		return int(a["sort"]) > int(b["sort"]))
	return rows


## Who held a completed reign (see Lineage.get_holders).
func _reign_holders(reign: TitleReign) -> String:
	return Lineage.get_holders(reign)


func _show_history() -> void:
	var rows: Array[Dictionary] = get_history_rows()
	if rows.is_empty():
		_body.add_child(UITheme.label("No reigns yet.", "Dim"))
		return
	tree = _make_tree(HISTORY_COLUMNS, HISTORY_WIDTHS)
	_body.add_child(tree)
	var root: TreeItem = tree.create_item()
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, row["title"])
		item.set_text(0, (row["title"] as Title).title_name)
		item.set_custom_font(0, UITheme.heading_font())
		item.set_custom_font_size(0, UITheme.SIZE_H3)
		item.set_custom_color(0, UITheme.GOLD if row["current"] else UITheme.TEXT_DIM)
		item.set_text(1, String(row["champions"]))
		item.set_text(2, UITheme.plural(int(row["days"]), "day"))
		item.set_text(3, str(row["defences"]))
		item.set_text(4, String(row["won"]))
		item.set_text(5, String(row["ended"]))
		item.set_custom_color(5, UITheme.GREEN if row["current"] else UITheme.TEXT_DIM)
		for col in [2, 3, 4]:
			item.set_custom_color(col, UITheme.TEXT_DIM)
		var stripe: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
		for col in range(HISTORY_COLUMNS.size()):
			item.set_custom_bg_color(col, stripe)

func _open_divisions_popup() -> void:
	var popup := DivisionsPopup.new()
	add_child(popup)
	popup.open()


func _on_row_selected() -> void:
	var item: TreeItem = tree.get_selected()
	if item == null:
		return
	GameState.selected_title = item.get_metadata(0)
	UIManager.show_screen("res://ui/screens/title_detail_screen.tscn")


## Simple creation popup: name, type dropdown, initial holder dropdown
## (Vacant or any roster member).
func _open_create_title_popup() -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.custom_minimum_size = Vector2(300, 0)
	popup.add_child(vbox)

	var title_label := Label.new()
	title_label.text = "Create New Title"
	title_label.theme_type_variation = "H2"
	vbox.add_child(title_label)

	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "Title name"
	vbox.add_child(name_edit)

	var type_dropdown := OptionButton.new()
	for t in PRESET_TYPES:
		type_dropdown.add_item(t)
	vbox.add_child(type_dropdown)

	# Who can hold it: Men's, Women's or Open (anyone). The holder list follows the choice.
	var division_dropdown := OptionButton.new()
	for d in Divisions.DIVISIONS:
		division_dropdown.add_item("%s division" % d)
	vbox.add_child(division_dropdown)

	var holder_dropdown := OptionButton.new()
	var holder_pool: Array[Wrestler] = []
	var fill_holders := func() -> void:
		# (a lambda can't reassign a captured variable, so the same array is refilled)
		holder_pool.clear()
		holder_pool.append_array(Divisions.get_eligible(GameState.roster, Divisions.DIVISIONS[division_dropdown.get_selected()]))
		holder_dropdown.clear()
		holder_dropdown.add_item("Vacant")
		for w in holder_pool:
			holder_dropdown.add_item(w.wrestler_name)
	fill_holders.call()
	division_dropdown.item_selected.connect(func(_index): fill_holders.call())
	vbox.add_child(holder_dropdown)

	var save_button := Button.new()
	save_button.text = "Create"
	UITheme.make_primary(save_button)
	vbox.add_child(save_button)

	save_button.pressed.connect(func():
		if name_edit.text.strip_edges() == "":
			return
		var new_title := Title.new()
		new_title.title_name = name_edit.text.strip_edges()
		new_title.title_type = PRESET_TYPES[type_dropdown.get_selected()]
		new_title.division = Divisions.DIVISIONS[division_dropdown.get_selected()]
		new_title.prestige = 40
		new_title.fan_opinion = 50
		new_title.reign_start_total_days = GameState.get_total_days_elapsed()
		new_title.reign_start_display = GameState.get_month_year_string()

		var holder_index: int = holder_dropdown.get_selected()
		if holder_index == 0:
			new_title.is_vacant = true
		else:
			new_title.holder_names = [holder_pool[holder_index - 1].wrestler_name]

		GameState.titles.append(new_title)
		popup.hide()
		popup.queue_free()
		_build()
	)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 40, fit.y + 40)
	popup.popup_centered(popup.size)
