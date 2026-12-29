extends Control

## Attach to AlumniScreen root. Two tabs: ALUMNI (below) and HALL OF FAME (the legends you can induct each November-December, and who is already in: see
## simulation/hall_of_fame.gd). The wrestlers who have retired: anyone who worked for you and
## the big names from around the business, kept so their profiles (and titles, records and
## families) can still be looked at. Some go on to work backstage. Click a row to open the
## profile, which says "Retired". Data comes from GameState.alumni. Rebuilt by _build_screen()
## (the ContentVBox pattern); the filter only rebuilds the table.

const TABS: Array[String] = ["Alumni", "Hall of Fame"]
const HALL_COLUMNS: Array[String] = ["Name", "Class", "Titles", "Matches", "Record", "Case"]
const HALL_WIDTHS: Array[int] = [300, 100, 100, 120, 150, 260]
const COLUMNS: Array[String] = ["Name", "Age", "Retired", "Reason", "Ability", "Titles", "Record", "Since"]
const WIDTHS: Array[int] = [280, 80, 170, 170, 130, 90, 150, 320]

@onready var page: VBoxContainer = $Page

var content: VBoxContainer = null       # the locked frame's body (it doesn't scroll; the tables and lists in it do)
var _tab: String = TABS[0]
var _yours_only: bool = false
var _table_slot: VBoxContainer = null


func _ready() -> void:
	_build_screen()


func _build_screen() -> void:
	if GameState.promotion == null:
		var empty: Dictionary = UITheme.scroll_frame(page, "Alumni")
		empty["content"].add_child(UITheme.label("No game in progress.", "Dim"))
		return
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	var frame: Dictionary = UITheme.rebuild_frame(page, "Alumni", "%s of wrestling history" % UITheme.plural(GameState.alumni.size(), "retired wrestler"), TABS, _tab, _on_tab_chosen)
	# No page scroll: the tiles / the induction card stay pinned at the top, and the tables and lists below scroll inside themselves.
	content = frame["body"]
	content.add_theme_constant_override("separation", 24)
	if _tab == "Hall of Fame":
		_build_hall_tab()
		return
	content.add_child(_build_tiles())
	var table_card: Control = _build_table_card()
	content.add_child(table_card)
	UITheme.fill(table_card)


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_build_screen()

func _build_tiles() -> Control:
	var yours: int = 0
	var champions: int = 0
	var backstage: int = 0
	for w in GameState.alumni:
		if w.ever_yours:
			yours += 1
		if not w.title_reigns.is_empty():
			champions += 1
		if _staff_role_of(w) != "":
			backstage += 1
	var tiles: Array = [
		["Alumni", str(GameState.alumni.size()), UITheme.TEAL],
		["Worked for you", str(yours), UITheme.GOLD],
		["Former champions", str(champions), UITheme.PURPLE],
		["Hall of Famers", str(GameState.hall_of_fame.size()), UITheme.GOLD_LIGHT],
		["Backstage now", str(backstage), UITheme.GREEN],
	]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	for tile in tiles:
		var card: PanelContainer = UITheme.card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(UITheme.stat_tile(tile[0], tile[1], tile[2]))
		row.add_child(card)
	return row


func _build_table_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Retired Wrestlers")
	var body: VBoxContainer = UITheme.card_body(card)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	var hint := UITheme.label("Wrestlers retire when they get old, or when a serious injury ends their career. Some move into coaching or other backstage jobs, and appear on the Staff job market.", "Dim")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	top_row.add_child(hint)
	var toggle := CheckButton.new()
	toggle.text = "Only those who worked for you"
	toggle.button_pressed = _yours_only
	toggle.toggled.connect(func(pressed: bool):
		_yours_only = pressed
		_refresh_table()
	)
	top_row.add_child(toggle)
	body.add_child(top_row)
	_table_slot = VBoxContainer.new()
	body.add_child(_table_slot)
	UITheme.fill_chain(_table_slot, card)
	_refresh_table()
	return card


func _refresh_table() -> void:
	for child in _table_slot.get_children():
		_table_slot.remove_child(child)
		child.queue_free()

	var list: Array[Wrestler] = []
	for w in GameState.alumni:
		if not _yours_only or w.ever_yours:
			list.append(w)
	if list.is_empty():
		_table_slot.add_child(UITheme.label("Nobody yet." if not _yours_only else "Nobody who worked for you has retired yet.", "Dim"))
		return
	# Most recent first (the list is kept in order of retirement).
	list.reverse()

	var tree := Tree.new()
	tree.columns = COLUMNS.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	for i in range(COLUMNS.size()):
		tree.set_column_title(i, COLUMNS[i])
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_custom_minimum_width(i, WIDTHS[i])
		tree.set_column_expand(i, false)
	tree.set_column_expand(COLUMNS.size() - 1, true)
	UITheme.fill_tree(tree, 240)

	var root: TreeItem = tree.create_item()
	for i in range(list.size()):
		var w: Wrestler = list[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, w)
		item.set_text(0, w.wrestler_name)
		item.set_custom_font(0, UITheme.heading_font())
		item.set_custom_font_size(0, UITheme.SIZE_H3)
		if not w.title_reigns.is_empty():
			item.set_custom_color(0, UITheme.GOLD)
		item.set_text(1, str(w.age))
		item.set_text(2, w.retired_on)
		item.set_text(3, w.retirement_reason)
		item.set_custom_color(3, UITheme.RED if w.retirement_reason == "Injury" else UITheme.TEXT_DIM)
		item.set_text(4, MatchEngine.format_star_rating(w.get_overall_rating() / 20.0, false))
		item.set_custom_color(4, UITheme.GOLD)
		item.set_text(5, str(w.title_reigns.size()))
		item.set_text(6, "%d - %d" % [w.career_wins, w.career_losses])
		var role: String = _staff_role_of(w)
		if HallOfFame.is_member(w):
			item.set_text(7, "Hall of Fame, class of %d" % w.hall_of_fame_year)
			item.set_custom_color(7, UITheme.GOLD_LIGHT)
		elif role != "":
			item.set_text(7, role)
			item.set_custom_color(7, UITheme.GREEN)
		elif w.ever_yours:
			item.set_text(7, "Worked for you")
			item.set_custom_color(7, UITheme.GOLD_LIGHT)
		else:
			item.set_text(7, "Retired")
			item.set_custom_color(7, UITheme.TEXT_MUTED)
		for col in [1, 2, 5, 6]:
			item.set_custom_color(col, UITheme.TEXT_DIM)
		var stripe: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
		for col in range(COLUMNS.size()):
			item.set_custom_bg_color(col, stripe)
	tree.item_selected.connect(_on_row_selected.bind(tree))
	_table_slot.add_child(tree)


## "Your Road Agent" / "On the job market as Head Trainer" / "" for a retired wrestler.
func _staff_role_of(w: Wrestler) -> String:
	for member in Staff.get_staff():
		if member.former_wrestler and member.staff_name == w.wrestler_name:
			return "On your staff as %s" % member.role
	for candidate in GameState.staff_state.market:
		if candidate.former_wrestler and candidate.staff_name == w.wrestler_name:
			return "Looking for work as %s" % candidate.role
	return ""


func _on_row_selected(tree: Tree) -> void:
	var item: TreeItem = tree.get_selected()
	if item == null:
		return
	GameState.selected_wrestler = item.get_metadata(0)
	UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")

# --- Hall of Fame ---------------------------------------------------------------------------------------------------

## The induction card pinned at the top; below it the candidates (left, scrolling inside their card) and the Hall of Famers' table (right,
## scrolling inside itself).
func _build_hall_tab() -> void:
	content.add_child(_build_hall_status())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	UITheme.fill(columns)
	content.add_child(columns)
	var candidates: Control = _build_hall_candidates()
	UITheme.fill(candidates)
	columns.add_child(candidates)
	var members: Control = _build_hall_members()
	UITheme.fill(members)
	columns.add_child(members)


func _build_hall_status() -> Control:
	var card: PanelContainer = UITheme.titled_card("Induction")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var open: bool = HallOfFame.is_window_open()
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 40)
	tiles.add_child(UITheme.stat_tile("In the Hall", str(GameState.hall_of_fame.size()), UITheme.GOLD_LIGHT))
	tiles.add_child(UITheme.stat_tile("Candidates", str(HallOfFame.get_candidates().size()), UITheme.TEAL))
	tiles.add_child(UITheme.stat_tile("This year's class", "%d / %d" % [HallOfFame.get_pending().size(), HallOfFame.MAX_CLASS] if open else "-", UITheme.GREEN if open else UITheme.TEXT_MUTED))
	body.add_child(tiles)
	var text: String
	if open:
		text = "Induction season is open: choose up to %d legends for the class of %d. The ceremony is on 1 January. A deserving legend you leave out is snubbed - the fans and the sponsors will mind, and so will they." % [HallOfFame.MAX_CLASS, HallOfFame.get_class_year()]
	else:
		text = "The next induction season opens on 1 November. Your staff will put their favourites forward in the Inbox, and you choose the class by the end of December."
	var label := UITheme.label(text, "Dim")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.custom_minimum_size = Vector2(900, 0)
	body.add_child(label)
	return card


func _build_hall_candidates() -> Control:
	var card: PanelContainer = UITheme.titled_card("Candidates")
	var card_body: VBoxContainer = UITheme.card_body(card)
	UITheme.fill_chain(card_body, card)
	var body: VBoxContainer = UITheme.scroll_body(card_body)
	body.add_theme_constant_override("separation", 10)
	var candidates: Array[Wrestler] = HallOfFame.get_candidates()
	# A legend already picked for this year's class is still eligible (they are not yet inducted), so they show here too.
	if candidates.is_empty():
		var none := UITheme.label("Nobody has a strong enough case yet: a legend needs a long career, title reigns or real popularity, and to have been retired for a year.", "Dim")
		none.autowrap_mode = TextServer.AUTOWRAP_WORD
		none.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(none)
		return card
	for w in candidates.slice(0, 12):
		body.add_child(_build_candidate_row(w))
	return card


func _build_candidate_row(w: Wrestler) -> Control:
	var panel: PanelContainer = UITheme.card("CardAlt")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var name_button := Button.new()
	name_button.text = w.wrestler_name
	name_button.flat = true
	name_button.pressed.connect(_open_profile.bind(w))
	top.add_child(name_button)
	var score: float = HallOfFame.get_score(w)
	top.add_child(UITheme.badge(HallOfFame.get_case_word(score), UITheme.GOLD if score >= HallOfFame.DESERVE_SCORE else UITheme.TEAL))
	if HallOfFame.is_deserving(w):
		top.add_child(UITheme.badge("Deserves the call", UITheme.ORANGE))
	if w.hall_snubs > 0:
		top.add_child(UITheme.badge("Passed over %s" % UITheme.plural(w.hall_snubs, "time"), UITheme.RED))
	if HallOfFame.is_pending(w):
		top.add_child(UITheme.badge("In this year's class", UITheme.GREEN))
	if GameState.hall_state.get("nominated", []).has(w.wrestler_name):
		top.add_child(UITheme.badge("Nominated by staff", UITheme.PURPLE))
	info.add_child(top)
	var reasons := UITheme.label(HallOfFame.get_reasons(w), "Small")
	reasons.autowrap_mode = TextServer.AUTOWRAP_WORD
	reasons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(reasons)
	row.add_child(info)
	var button := Button.new()
	if HallOfFame.is_pending(w):
		button.text = "Withdraw"
		button.disabled = not HallOfFame.is_window_open()
		button.pressed.connect(_on_withdraw.bind(w))
	else:
		button.text = "Induct"
		UITheme.make_primary(button)
		var problem: String = HallOfFame.check_can_pick(w)
		button.disabled = problem != ""
		button.tooltip_text = problem
		button.pressed.connect(_on_pick.bind(w))
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(button)
	return panel


func _build_hall_members() -> Control:
	var card: PanelContainer = UITheme.titled_card("Hall of Famers")
	var body: VBoxContainer = UITheme.card_body(card)
	var members: Array[Wrestler] = HallOfFame.get_members()
	if members.is_empty():
		body.add_child(UITheme.label("Nobody has been inducted yet.", "Dim"))
		return card
	var tree := Tree.new()
	tree.columns = HALL_COLUMNS.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	for i in range(HALL_COLUMNS.size()):
		tree.set_column_title(i, HALL_COLUMNS[i])
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_custom_minimum_width(i, HALL_WIDTHS[i])
		tree.set_column_expand(i, false)
	tree.set_column_expand(HALL_COLUMNS.size() - 1, true)
	UITheme.fill_tree(tree, 200)
	var root: TreeItem = tree.create_item()
	for i in range(members.size()):
		var w: Wrestler = members[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, w)
		item.set_text(0, w.wrestler_name)
		item.set_custom_font(0, UITheme.heading_font())
		item.set_custom_font_size(0, UITheme.SIZE_H3)
		item.set_custom_color(0, UITheme.GOLD_LIGHT)
		item.set_text(1, str(w.hall_of_fame_year))
		item.set_text(2, str(w.title_reigns.size()))
		item.set_text(3, str(w.career_matches))
		item.set_text(4, "%d - %d" % [w.career_wins, w.career_losses])
		item.set_text(5, HallOfFame.get_case_word(HallOfFame.get_score(w)))
		for col in [1, 2, 3, 4, 5]:
			item.set_custom_color(col, UITheme.TEXT_DIM)
		var stripe: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
		for col in range(HALL_COLUMNS.size()):
			item.set_custom_bg_color(col, stripe)
	tree.item_selected.connect(_on_row_selected.bind(tree))
	body.add_child(tree)
	UITheme.fill_chain(tree, card)
	return card


func _open_profile(w: Wrestler) -> void:
	GameState.selected_wrestler = w
	UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")


func _on_pick(w: Wrestler) -> void:
	var problem: String = HallOfFame.pick(w)
	if problem != "":
		UIManager.show_toast(problem, true)
	_build_screen()


func _on_withdraw(w: Wrestler) -> void:
	HallOfFame.withdraw(w)
	_build_screen()
