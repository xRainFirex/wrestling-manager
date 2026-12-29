extends Control

## Attach to FeudsScreen root. Your rivalries: the feuds that are running, and the
## head-to-head history between wrestlers worked out from past shows (who has fought
## whom, who won, how good the matches were), with suggestions for rivalries worth
## turning into a feud. Data comes from the Rivalries logic class (nothing extra
## is saved). Click a rivalry for the details and to start a feud; click a running
## feud to open its storyline. The page is rebuilt by _build_screen().

const FEUD_COLUMNS: Array[String] = ["Feud", "Type", "Stage", "Heat", "Head to Head"]
const FEUD_WIDTHS: Array[int] = [420, 140, 200, 130, 300]
const RIVALRY_COLUMNS: Array[String] = ["Rivalry", "Matches", "Head to Head", "Average", "Last Met", "Status"]
const RIVALRY_WIDTHS: Array[int] = [460, 110, 300, 170, 170, 200]
const FILTERS: Array[String] = ["All rivalries", "Worth a feud", "Most recent"]

@onready var page: VBoxContainer = $Page
var content: VBoxContainer = null    # the scrolling column inside the locked frame (rebuilt with the page)

var _filter_index: int = 0
var _table_slot: VBoxContainer = null


func _ready() -> void:
	_build_screen()


func _build_screen() -> void:
	# (Phase 66) No in-page header: the summary line is the top bar's context.
	var subtitle: String = ""
	if GameState.promotion != null:
		subtitle = "%d running  -  %d rivalries on record" % [Rivalries.get_active_feuds().size(), Rivalries.get_all().size()]
	var frame: Dictionary = UITheme.scroll_frame(page, "Feuds", subtitle)
	content = frame["content"]

	if GameState.promotion == null:
		content.add_child(UITheme.label("No game in progress.", "Dim"))
		return

	content.add_child(_build_summary_tiles())
	content.add_child(_build_feuds_card())
	content.add_child(_build_rivalries_card())


func _build_summary_tiles() -> Control:
	var feuds: Array[Storyline] = Rivalries.get_active_feuds()
	var all: Array[Dictionary] = Rivalries.get_all()
	var best: Dictionary = {}
	for record in all:
		if float(record["rating"]) >= 0.0 and (best.is_empty() or float(record["rating"]) > float(best["rating"])) and int(record["matches"]) >= 2:
			best = record
	var tiles: Array = [
		["Running feuds", str(feuds.size()), UITheme.RED],
		["Hottest", Storylines.get_heat_label(feuds[0].heat) if not feuds.is_empty() else "-", UITheme.tier_color(Storylines.get_heat_index(feuds[0].heat)) if not feuds.is_empty() else UITheme.TEXT_MUTED],
		["Worth a feud", str(Rivalries.get_suggestions().size()), UITheme.GOLD],
		["Best rivalry", "%s  %s" % [best["a"].get_slice(" ", 1), MatchEngine.format_star_rating(best["rating"], false)] if not best.is_empty() else "-", UITheme.TEAL],
	]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	for tile in tiles:
		var card: PanelContainer = UITheme.card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(UITheme.stat_tile(tile[0], tile[1], tile[2]))
		row.add_child(card)
	return row


# --- Running feuds ----------------------------------------------------------------------------

func _build_feuds_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Running Feuds")
	var body: VBoxContainer = UITheme.card_body(card)
	var feuds: Array[Storyline] = Rivalries.get_active_feuds()
	if feuds.is_empty():
		var hint := UITheme.label("No feuds are running. Start one below from a rivalry, or from the Storylines screen.", "Dim")
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		body.add_child(hint)
		return card

	var tree: Tree = _make_tree(FEUD_COLUMNS, FEUD_WIDTHS, feuds.size())
	var root: TreeItem = tree.create_item()
	for i in range(feuds.size()):
		var story: Storyline = feuds[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, story)
		item.set_text(0, story.storyline_name)
		item.set_custom_font(0, UITheme.heading_font())
		item.set_custom_font_size(0, UITheme.SIZE_H3)
		item.set_text(1, story.kind)
		item.set_custom_color(1, UITheme.storyline_color(story.kind))
		item.set_custom_font(1, UITheme.heading_font())
		item.set_text(2, Storylines.get_stage(story)["name"])
		item.set_text(3, Storylines.get_heat_label(story.heat))
		item.set_custom_color(3, UITheme.tier_color(Storylines.get_heat_index(story.heat)))
		item.set_custom_font(3, UITheme.heading_font())
		item.set_text(4, _record_text(Rivalries.get_record(story.participants[0], story.participants[1]), story.participants[0], story.participants[1]))
		item.set_custom_color(4, UITheme.TEXT_DIM)
		_stripe(item, i, FEUD_COLUMNS.size())
	tree.item_selected.connect(func():
		var picked: TreeItem = tree.get_selected()
		if picked != null:
			GameState.selected_storyline = picked.get_metadata(0)
			UIManager.show_screen("res://ui/screens/storyline_detail_screen.tscn")
	)
	body.add_child(tree)
	return card


# --- Rivalries ------------------------------------------------------------------------------------

func _build_rivalries_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Rivalries")
	var body: VBoxContainer = UITheme.card_body(card)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	var hint := UITheme.label("Everyone who has been on opposite sides of a match. The more they've fought - and the better it was - the bigger the rivalry.", "Dim")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	top_row.add_child(hint)
	top_row.add_child(UITheme.label("Show:", "Dim"))
	var filter_option := OptionButton.new()
	for filter_name in FILTERS:
		filter_option.add_item(filter_name)
	filter_option.select(_filter_index)
	filter_option.item_selected.connect(func(index):
		_filter_index = index
		_refresh_table()
	)
	top_row.add_child(filter_option)
	body.add_child(top_row)

	_table_slot = VBoxContainer.new()
	body.add_child(_table_slot)
	_refresh_table()
	return card


func _refresh_table() -> void:
	for child in _table_slot.get_children():
		_table_slot.remove_child(child)
		child.queue_free()

	var suggestions: Array[Dictionary] = Rivalries.get_suggestions()
	var records: Array[Dictionary] = []
	match _filter_index:
		1:
			records = suggestions
		2:
			records = Rivalries.get_all()
			records.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["last_day"] > y["last_day"])
		_:
			records = Rivalries.get_all()
	if records.is_empty():
		var text: String = "No rivalries yet - run some shows and they'll build up here." if _filter_index != 1 else "Nothing stands out yet. Rivalries need a couple of good matches."
		_table_slot.add_child(UITheme.label(text, "Dim"))
		return
	records = records.slice(0, 30)

	var tree: Tree = _make_tree(RIVALRY_COLUMNS, RIVALRY_WIDTHS, records.size())
	var root: TreeItem = tree.create_item()
	for i in range(records.size()):
		var record: Dictionary = records[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, record)
		item.set_text(0, "%s  vs  %s" % [record["a"], record["b"]])
		item.set_custom_font(0, UITheme.heading_font())
		item.set_custom_font_size(0, UITheme.SIZE_H3)
		item.set_text(1, str(record["matches"]))
		item.set_text(2, _record_text(record, record["a"], record["b"]))
		item.set_text(3, MatchEngine.format_star_rating(record["rating"], false) if float(record["rating"]) >= 0.0 else "-")
		item.set_custom_color(3, UITheme.GOLD)
		item.set_text(4, GameState.get_date_from_total_days(int(record["last_day"])))
		for col in [1, 2, 4]:
			item.set_custom_color(col, UITheme.TEXT_DIM)
		if record["storyline"] != null:
			item.set_text(5, "Feud running")
			item.set_custom_color(5, UITheme.RED)
		elif suggestions.has(record):
			item.set_text(5, "Worth a feud")
			item.set_custom_color(5, UITheme.GOLD)
		else:
			item.set_text(5, "-")
			item.set_custom_color(5, UITheme.TEXT_MUTED)
		item.set_custom_font(5, UITheme.heading_font())
		_stripe(item, i, RIVALRY_COLUMNS.size())
	tree.item_selected.connect(func():
		var picked: TreeItem = tree.get_selected()
		if picked != null:
			_open_popup(picked.get_metadata(0))
	)
	_table_slot.add_child(tree)


## "Blackwood 3 - 2 Steele" (or "Blackwood 3 - 2 Steele, 1 other result").
func _record_text(record: Dictionary, name_a: String, name_b: String) -> String:
	if record.is_empty():
		return "Never met"
	var a_first: bool = record["a"] == name_a
	var wins_a: int = int(record["wins_a"]) if a_first else int(record["wins_b"])
	var wins_b: int = int(record["wins_b"]) if a_first else int(record["wins_a"])
	var text: String = "%s %d - %d %s" % [name_a.get_slice(" ", 1), wins_a, wins_b, name_b.get_slice(" ", 1)]
	var draws: int = int(record.get("draws", 0))
	if draws > 0:
		text += ", %s" % UITheme.plural(draws, "draw")
	return text


func _make_tree(columns: Array[String], widths: Array[int], row_count: int) -> Tree:
	var tree := Tree.new()
	tree.columns = columns.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	for i in range(columns.size()):
		tree.set_column_title(i, columns[i])
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_custom_minimum_width(i, widths[i])
		tree.set_column_expand(i, false)
	tree.set_column_expand(columns.size() - 1, true)
	tree.custom_minimum_size = Vector2(0, 76 + row_count * 52)
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return tree


func _stripe(item: TreeItem, index: int, column_count: int) -> void:
	var color: Color = UITheme.BG_CARD if index % 2 == 0 else UITheme.BG_ROW_STRIPE
	for col in range(column_count):
		item.set_custom_bg_color(col, color)


# --- A rivalry's popup ---------------------------------------------------------------------------------

func _open_popup(record: Dictionary) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.custom_minimum_size = Vector2(500, 0)
	popup.add_child(vbox)

	vbox.add_child(UITheme.label("%s vs %s" % [record["a"], record["b"]], "H2"))
	vbox.add_child(UITheme.kv("Matches", str(record["matches"])))
	vbox.add_child(UITheme.kv("Head to head", _record_text(record, record["a"], record["b"])))
	if float(record["rating"]) >= 0.0:
		vbox.add_child(UITheme.kv("Average rating", MatchEngine.format_star_rating(record["rating"])))
	vbox.add_child(UITheme.kv("Last met", GameState.get_date_from_total_days(int(record["last_day"]))))

	var pair: Array[String] = [record["a"], record["b"]]
	if record["storyline"] != null:
		var story: Storyline = record["storyline"]
		var view_story := Button.new()
		view_story.text = "Open the running %s" % story.kind.to_lower()
		view_story.pressed.connect(func():
			popup.hide()
			GameState.selected_storyline = story
			UIManager.show_screen("res://ui/screens/storyline_detail_screen.tscn")
		)
		vbox.add_child(view_story)
	else:
		var error: String = Storylines.check_can_start("Feud", pair)
		var start_button := Button.new()
		start_button.text = "Start a feud"
		UITheme.make_primary(start_button)
		start_button.disabled = error != ""
		start_button.pressed.connect(func():
			var story: Storyline = Storylines.start("Feud", pair)
			UIManager.show_toast("Feud started: %s" % story.storyline_name)
			popup.hide()
			_build_screen()
		)
		vbox.add_child(start_button)
		if error != "":
			var why := UITheme.label(error, "Small")
			why.add_theme_color_override("font_color", UITheme.ORANGE)
			why.autowrap_mode = TextServer.AUTOWRAP_WORD
			why.custom_minimum_size = Vector2(460, 0)
			vbox.add_child(why)

	for wrestler_name in pair:
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w != null:
			var profile_button := Button.new()
			profile_button.text = "View %s" % wrestler_name
			profile_button.pressed.connect(func():
				popup.hide()
				GameState.selected_wrestler = w
				UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")
			)
			vbox.add_child(profile_button)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(popup.hide)
	vbox.add_child(close_button)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)
