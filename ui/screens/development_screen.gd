extends Control

## Attach to DevelopmentScreen root. The developmental academy as a LOCKED-FRAME screen (see UITheme.locked_page): young prospects you can sign, and the trainees
## you have, developed quickly by your coaches until they are ready to be promoted to the main roster. Data and rules come from the Development logic class.
##   Trainees           - the academy summary tiles, the month's Academy Showcase (phase 58: "Run Trainee Card") and a table of your trainees
##                        with their academy deal, loyalty and any rival circling (click a row for their card)
##   Scouted Prospects  - the prospects you could sign, as your scouts see them
##   Academy TV         - (phase 76) the weekly developmental show (Development.launch_academy_show): "Schedule Weekly Academy Show" if it
##                        isn't running; otherwise its night, guest veterans, the last episode's results and the trainees' standings
##   Academy Facilities - the academy facility's level, benefits and upkeep with a "Request Academy Expansion" shortcut (phase 75), then
##                        places, stipends, the coaches and scouts, and how clear the reports are
## The page is rebuilt by _build_screen(); a tab change rebuilds only the body.

const TABS: Array[String] = ["Trainees", "Scouted Prospects", "Academy TV", "Academy Facilities"]
const TRAINEE_COLUMNS: Array[String] = ["Name", "Age", "Ability", "Potential", "Readiness", "Months", "Academy Deal", "Loyalty", "Focus / Intensity", "Gains (now / last)"]
const TRAINEE_WIDTHS: Array[int] = [260, 70, 120, 120, 160, 90, 220, 230, 230, 170]
const PROSPECT_COLUMNS: Array[String] = ["Name", "Age", "Role", "Ability", "Potential (scouted)", "Nationality", "Style", "Stipend"]
const PROSPECT_WIDTHS: Array[int] = [290, 80, 120, 140, 200, 180, 170, 140]

const STYLE_NAMES: Dictionary = {
	"brawling": "Brawler", "technical": "Technician", "submission": "Submission",
	"high_flying": "High Flyer", "hardcore": "Hardcore", "powerhouse": "Powerhouse",
}

@onready var page: VBoxContainer = $Page

var _tab: String = TABS[0]
var _body: VBoxContainer = null


func _ready() -> void:
	_build_screen()


func _build_screen() -> void:
	if GameState.promotion == null:
		var empty: Dictionary = UITheme.scroll_frame(page, "Development")
		empty["content"].add_child(UITheme.label("No game in progress.", "Dim"))
		return
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	var subtitle: String = "%d of %d places filled  -  %s a month" % [
		GameState.trainees.size(), Development.get_places(), UITheme.money(Development.get_monthly_stipends())
	]
	var frame: Dictionary = UITheme.rebuild_frame(page, "Development", subtitle, TABS, _tab, _on_tab_chosen)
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
	match _tab:
		"Trainees":
			_body.add_child(_build_summary_tiles())
			_body.add_child(_build_showcase_row())
			_body.add_child(_build_trainee_card())
		"Scouted Prospects":
			_body.add_child(_build_prospect_card())
		"Academy TV":
			var tv_inner: VBoxContainer = UITheme.scroll_body(_body)
			tv_inner.add_theme_constant_override("separation", 24)
			tv_inner.add_child(_build_academy_tv_card())
			if not (Development.get_academy_show()["history"] as Array).is_empty():
				var columns := HBoxContainer.new()
				columns.add_theme_constant_override("separation", 24)
				var last: Control = _build_academy_results_card()
				last.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				columns.add_child(last)
				var table: Control = _build_academy_standings_card()
				table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				columns.add_child(table)
				tv_inner.add_child(columns)
		"Academy Facilities":
			var inner: VBoxContainer = UITheme.scroll_body(_body)
			inner.add_theme_constant_override("separation", 24)
			inner.add_child(_build_facilities_card())


## Read-only status of the academy: how many places and what they cost, who coaches and who scouts (in words), and how clear the reports are.
func _build_facilities_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Academy Facilities")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	# (Phase 75) The facility itself: its level, what that gives, what it costs to keep, and the next step up.
	var level: int = Boardroom.get_academy_facility_level()
	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 12)
	var level_label := UITheme.label("%s - level %d of %d" % [Boardroom.ACADEMY_LEVEL_NAMES[level], level, Boardroom.MAX_ACADEMY_LEVEL], "H2")
	level_label.add_theme_color_override("font_color", UITheme.GOLD)
	level_row.add_child(level_label)
	body.add_child(level_row)
	body.add_child(UITheme.kv("Benefits", Boardroom.describe_academy_level(level)))
	body.add_child(UITheme.kv("Facility upkeep", "%s a month for both facilities (%s per level)" % [UITheme.money(Boardroom.get_facility_upkeep()), UITheme.money(Boardroom.get_upkeep_per_level())]))
	if level < Boardroom.MAX_ACADEMY_LEVEL:
		body.add_child(UITheme.kv("Next level", "%s: %s - %s to build" % [Boardroom.ACADEMY_LEVEL_NAMES[level + 1], Boardroom.describe_academy_level(level + 1), UITheme.money(Boardroom.get_facility_cost("academy", level + 1))], UITheme.TEXT_DIM))
		var expand := Button.new()
		expand.text = "Request Academy Expansion..."
		expand.tooltip_text = "Put an academy upgrade to the board (Board Requests)."
		expand.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		UITheme.make_primary(expand)
		expand.pressed.connect(func():
			var popup := BoardRequestPopup.new()
			add_child(popup)
			popup.decided.connect(func(_result): _show_tab())
			popup.open("academy_facility")
		)
		body.add_child(expand)
	else:
		body.add_child(UITheme.label("The academy is as big as it gets.", "Small"))
	body.add_child(UITheme.kv("Places", "%d of %d filled" % [GameState.trainees.size(), Development.get_places()]))
	body.add_child(UITheme.kv("Monthly stipends", UITheme.money(Development.get_monthly_stipends())))
	var ready_count: int = 0
	for w in GameState.trainees:
		if Development.is_ready(w):
			ready_count += 1
	body.add_child(UITheme.kv("Ready for the roster", str(ready_count), UITheme.GREEN if ready_count > 0 else UITheme.TEXT))
	body.add_child(UITheme.caption("Coaching"))
	for role in ["Head Trainer", "Development Coach", "Strength Coach", "Promo Coach"]:
		var holders: Array[StaffMember] = Staff.get_members(role)
		var value: String = "Nobody hired"
		var color: Color = UITheme.TEXT_MUTED
		if not holders.is_empty():
			value = "%s (%s)" % [holders[0].staff_name, Welcome.get_strength_word(Staff.get_strength(role))]
			color = UITheme.TEXT
		body.add_child(UITheme.kv(role, value, color))
	body.add_child(UITheme.caption("Scouting"))
	var scouts: Array[StaffMember] = Staff.get_members("Scout")
	body.add_child(UITheme.kv("Scout", "%s (%s)" % [scouts[0].staff_name, Welcome.get_strength_word(Staff.get_strength("Scout"))] if not scouts.is_empty() else "Nobody hired", UITheme.TEXT if not scouts.is_empty() else UITheme.TEXT_MUTED))
	body.add_child(UITheme.kv("Prospects on offer", str(GameState.prospects.size())))
	body.add_child(UITheme.kv("Report accuracy", "Ability give or take %d, potential give or take %d" % [FreeAgency.get_ability_margin(), FreeAgency.get_report_margin()]))
	var note := UITheme.label("A Development Coach brings on the young and unfinished, and every coach helps a little. A Scout finds more and better prospects and makes the reports clearer. About 40% of the prospects move on each month.", "Dim")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(700, 0)
	body.add_child(note)
	return card

func _build_summary_tiles() -> Control:
	var ready_count: int = 0
	for w in GameState.trainees:
		if Development.is_ready(w):
			ready_count += 1
	var tiles: Array = [
		["Academy places", "%d / %d" % [GameState.trainees.size(), Development.get_places()], UITheme.PURPLE],
		["Monthly stipends", UITheme.money(Development.get_monthly_stipends()), UITheme.ORANGE],
		["Ready for the roster", str(ready_count), UITheme.GREEN if ready_count > 0 else UITheme.TEXT_MUTED],
		["Prospects to sign", str(GameState.prospects.size()), UITheme.TEAL],
		["Roster spots", "%d / %d" % [GameState.roster.size(), FreeAgency.get_roster_cap()], UITheme.BLUE],
	]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	for tile in tiles:
		var card: PanelContainer = UITheme.card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(UITheme.stat_tile(tile[0], tile[1], tile[2]))
		row.add_child(card)
	return row


func _build_trainee_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("The Academy")
	var body: VBoxContainer = UITheme.card_body(card)
	if GameState.trainees.is_empty():
		var hint := UITheme.label("Nobody is in the academy. Sign prospects below: your coaches develop them far faster than the main roster, and you can promote them when they're ready.", "Dim")
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		body.add_child(hint)
		return card
	body.add_child(UITheme.label("Trainees develop every week (your coaches all help - a Development Coach most of all). They aren't on shows, and are paid a small monthly stipend.", "Dim"))

	var trainees: Array[Wrestler] = GameState.trainees.duplicate()
	trainees.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.get_overall_rating() > b.get_overall_rating())
	var tree: Tree = _make_tree(TRAINEE_COLUMNS, TRAINEE_WIDTHS, trainees.size())
	var root: TreeItem = tree.create_item()
	for i in range(trainees.size()):
		var w: Wrestler = trainees[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, w)
		_style_name(item, w)
		item.set_text(1, str(w.age))
		item.set_custom_color(1, UITheme.TEXT_DIM)
		item.set_text(2, MatchEngine.format_star_rating(w.get_overall_rating() / 20.0, false))
		item.set_custom_color(2, UITheme.GOLD)
		item.set_text(3, MatchEngine.format_star_rating(w.potential_rating / 20.0, false))
		item.set_custom_color(3, UITheme.GOLD_LIGHT)
		var readiness: String = Development.get_readiness(w)
		item.set_text(4, readiness)
		item.set_custom_color(4, {"Ready": UITheme.GREEN, "Nearly ready": UITheme.LIME, "Developing": UITheme.YELLOW, "Raw": UITheme.TEXT_DIM}[readiness])
		item.set_custom_font(4, UITheme.heading_font())
		item.set_text(5, str(w.academy_months))
		item.set_custom_color(5, UITheme.TEXT_DIM)
		# (Phase 58) the academy deal, loyalty, and a rival circling a ready trainee.
		var deal: String = Development.describe_deal(w)
		item.set_text(6, deal)
		item.set_custom_color(6, UITheme.ORANGE if deal.begins_with("Expiring") else UITheme.TEXT_DIM)
		var loyalty: String = Development.describe_loyalty(w)
		if w.academy_interest != "":
			loyalty += "  -  %s interested" % w.academy_interest
		item.set_text(7, loyalty)
		item.set_custom_color(7, UITheme.RED if w.academy_interest != "" else {"Devoted": UITheme.GREEN, "Loyal": UITheme.TEXT, "Restless": UITheme.YELLOW, "Looking around": UITheme.ORANGE}[Development.describe_loyalty(w)])
		item.set_text(8, "%s / %s" % [w.training_focus, w.training_intensity])
		item.set_custom_color(8, UITheme.TEXT_DIM)
		item.set_text(9, "+%d  /  +%d" % [w.gains_this_month, w.gains_last_month])
		item.set_custom_color(9, UITheme.GREEN if w.gains_this_month > 0 else UITheme.TEXT_MUTED)
		_stripe(item, i, TRAINEE_COLUMNS.size())
	tree.item_selected.connect(_on_row_selected.bind(tree, false))
	body.add_child(tree)
	UITheme.fill_chain(tree, card)
	return card


## The month's Academy Showcase (phase 58 - Development.run_showcase): what it is, whether it can run, and "Run Trainee Card".
func _build_showcase_row() -> Control:
	var card: PanelContainer = UITheme.card("CardAlt")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(UITheme.label("Academy Showcase", "H3"))
	var problem: String = Development.check_can_run_showcase()
	var detail: String = "Once a month: trainee-vs-trainee matches away from the cameras. Match experience, a little loyalty, no risk to the main roster. Costs %s." % UITheme.money(Development.get_showcase_cost())
	if problem != "":
		detail += "  %s" % problem
	var detail_label := UITheme.label(detail, "Small")
	detail_label.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	detail_label.custom_minimum_size = Vector2(700, 0)
	text.add_child(detail_label)
	row.add_child(text)
	var run_button := Button.new()
	run_button.text = "Run Trainee Card"
	run_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	run_button.disabled = problem != ""
	run_button.tooltip_text = problem if problem != "" else "Pair up your fit trainees and run this month's showcase."
	UITheme.make_primary(run_button)
	run_button.pressed.connect(func():
		var result: Dictionary = Development.run_showcase()
		UIManager.show_toast(String(result["text"]) if not bool(result["ok"]) else "Showcase run - the results are in your inbox.", not bool(result["ok"]))
		_build_screen()
	)
	row.add_child(run_button)
	return card


## (Phase 76) Academy TV: launch it (a night and "Schedule Weekly Academy Show"), or - while it runs - its night, the next episode, the
## guest veterans (add / remove) and "End the Show".
func _build_academy_tv_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Academy TV")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var about := UITheme.label("A weekly developmental show: your trainees work real matches in front of a crowd and a streaming audience - a much faster education than the gym (+150%% development that week, ring psychology from the matches) - with main-roster veterans as guests to learn from. The coaches book it: trainees go over the guests, and the best prospects are built up. It is rated on a developmental scale (%s to %s) and makes a little money; there's no network, so nothing to lose on TV." % [
		MatchEngine.format_star_rating(Development.ACADEMY_STARS_MIN), MatchEngine.format_star_rating(Development.ACADEMY_STARS_MAX)], "Dim")
	about.autowrap_mode = TextServer.AUTOWRAP_WORD
	about.custom_minimum_size = Vector2(700, 0)
	body.add_child(about)
	var state: Dictionary = Development.get_academy_show()
	if not bool(state["active"]):
		var problem: String = Development.check_can_launch_academy_show()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_child(UITheme.label("Every", "H3"))
		var night := OptionButton.new()
		for day_name in GameState.WEEKDAY_NAMES:
			night.add_item(day_name)
		night.select(int(state["weekday"]))
		row.add_child(night)
		var launch := Button.new()
		launch.text = "Schedule Weekly Academy Show"
		UITheme.make_primary(launch)
		launch.disabled = problem != ""
		launch.tooltip_text = problem
		launch.pressed.connect(func():
			var result: String = Development.launch_academy_show(night.selected)
			UIManager.show_toast(result if result != "" else "%s is on the schedule." % Development.get_academy_show()["name"], result != "")
			_show_tab()
		)
		row.add_child(launch)
		body.add_child(row)
		if problem != "":
			var why := UITheme.label(problem, "Small")
			why.add_theme_color_override("font_color", UITheme.ORANGE)
			body.add_child(why)
		return card

	body.add_child(UITheme.label(String(state["name"]), "H2"))
	var next_day: int = Development.get_next_academy_show_day()
	body.add_child(UITheme.kv("Airs", "Every %s  -  next on %s" % [GameState.WEEKDAY_NAMES[int(state["weekday"])], GameState.get_date_from_total_days(next_day)]))
	body.add_child(UITheme.kv("Fit trainees", "%d (it needs %d)" % [Development.get_showcase_candidates().size(), Development.ACADEMY_SHOW_MIN_TRAINEES],
		UITheme.GREEN if Development.get_showcase_candidates().size() >= Development.ACADEMY_SHOW_MIN_TRAINEES else UITheme.ORANGE))
	# The guest veterans.
	body.add_child(UITheme.caption("Guest veterans (up to %d)" % Development.ACADEMY_MAX_GUESTS))
	var guests: Array[Wrestler] = Development.get_academy_guests()
	if guests.is_empty():
		body.add_child(UITheme.label("None - the trainees only work each other.", "Small"))
	for guest in guests:
		var guest_row := HBoxContainer.new()
		guest_row.add_theme_constant_override("separation", 12)
		guest_row.add_child(UITheme.label(guest.wrestler_name, "H3"))
		var remove := Button.new()
		remove.text = "Remove"
		remove.pressed.connect(func():
			Development.toggle_academy_guest(guest)
			_show_tab()
		)
		guest_row.add_child(remove)
		body.add_child(guest_row)
	if guests.size() < Development.ACADEMY_MAX_GUESTS:
		var add_row := HBoxContainer.new()
		add_row.add_theme_constant_override("separation", 12)
		var pick := OptionButton.new()
		var options: Array[Wrestler] = GameState.roster.filter(func(w: Wrestler) -> bool: return not guests.has(w))
		options.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.get_overall_rating() > b.get_overall_rating())
		for w in options:
			pick.add_item("%s  (%s)" % [w.wrestler_name, MatchEngine.format_star_rating(w.get_overall_rating() / 20.0, false)])
		add_row.add_child(pick)
		var add := Button.new()
		add.text = "Add Guest Veteran"
		add.disabled = options.is_empty()
		add.pressed.connect(func():
			if pick.selected >= 0 and pick.selected < options.size():
				var problem: String = Development.toggle_academy_guest(options[pick.selected])
				if problem != "":
					UIManager.show_toast(problem, true)
			_show_tab()
		)
		add_row.add_child(add)
		body.add_child(add_row)
	var end := Button.new()
	end.text = "End the Show"
	UITheme.make_danger(end)
	end.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	end.pressed.connect(func():
		Development.end_academy_show()
		_show_tab()
	)
	body.add_child(end)
	return card


## (Phase 76) The latest Academy TV episode: each match and its rating.
func _build_academy_results_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Last Episode")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	var episode: Dictionary = (Development.get_academy_show()["history"] as Array)[-1]
	body.add_child(UITheme.kv(String(episode["date"]), "%s average  -  %s after costs" % [MatchEngine.format_star_rating(float(episode["stars"])), UITheme.money(int(episode["revenue"]))], UITheme.GOLD))
	for m in episode["matches"]:
		var loser: String = String(m["sides"][1]) if String(m["winner"]) == String(m["sides"][0]) else String(m["sides"][0])
		var line := UITheme.label("%s def. %s%s  -  %s" % [m["winner"], loser, " (guest)" if String(m.get("guest", "")) == loser else "", MatchEngine.format_star_rating(float(m["stars"]))], "Small")
		body.add_child(line)
	return card


## (Phase 76) The trainees' win-loss records on Academy TV.
func _build_academy_standings_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Standings")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 6)
	var rows: Array[Dictionary] = Development.get_academy_standings()
	if rows.is_empty():
		body.add_child(UITheme.label("No trainees in the academy.", "Dim"))
	for i in range(rows.size()):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		var name_label := UITheme.label("%d. %s" % [i + 1, rows[i]["name"]], "H3" if i == 0 else "")
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		line.add_child(UITheme.label("%d - %d" % [int(rows[i]["w"]), int(rows[i]["l"])], "H3"))
		body.add_child(line)
	return card


func _build_prospect_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Prospects")
	var body: VBoxContainer = UITheme.card_body(card)
	if GameState.prospects.is_empty():
		body.add_child(UITheme.label("No prospects right now. New ones arrive every month.", "Dim"))
		return card
	var hint := UITheme.label("Young, raw talents with a lot of room to grow. About 40%% move on each month. A Scout finds more and better prospects, and makes the potential reports clearer (currently ability give or take %d, potential give or take %d)." % [FreeAgency.get_ability_margin(), FreeAgency.get_report_margin()], "Dim")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(hint)

	var prospects: Array[Wrestler] = GameState.prospects.duplicate()
	prospects.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return Development.estimate_potential(a) > Development.estimate_potential(b))
	var tree: Tree = _make_tree(PROSPECT_COLUMNS, PROSPECT_WIDTHS, prospects.size())
	var root: TreeItem = tree.create_item()
	for i in range(prospects.size()):
		var w: Wrestler = prospects[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, w)
		_style_name(item, w)
		item.set_text(1, str(w.age))
		item.set_custom_color(1, UITheme.TEXT_DIM)
		item.set_text(2, w.disposition)
		item.set_custom_color(2, UITheme.disposition_color(w.disposition))
		item.set_custom_font(2, UITheme.heading_font())
		item.set_text(3, MatchEngine.format_star_rating(Development.estimate_ability(w) / 20.0, false))
		item.set_custom_color(3, UITheme.GOLD)
		item.set_text(4, MatchEngine.format_star_rating(Development.estimate_potential(w) / 20.0, false))
		item.set_custom_color(4, UITheme.GOLD_LIGHT)
		item.set_text(5, w.nationality)
		item.set_custom_color(5, UITheme.TEXT_DIM)
		item.set_text(6, _best_style(w))
		item.set_custom_color(6, UITheme.TEXT_DIM)
		item.set_text(7, "%s / month" % UITheme.money(Development.get_stipend(w)))
		_stripe(item, i, PROSPECT_COLUMNS.size())
	tree.item_selected.connect(_on_row_selected.bind(tree, true))
	body.add_child(tree)
	UITheme.fill_chain(tree, card)
	return card


func _best_style(w: Wrestler) -> String:
	var best_key: String = "brawling"
	for key in STYLE_NAMES:
		if int(w.get(key)) > int(w.get(best_key)):
			best_key = key
	return STYLE_NAMES[best_key]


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
	UITheme.fill_tree(tree)
	return tree


func _style_name(item: TreeItem, w: Wrestler) -> void:
	item.set_text(0, w.wrestler_name)
	item.set_custom_font(0, UITheme.heading_font())
	item.set_custom_font_size(0, UITheme.SIZE_H3)


func _stripe(item: TreeItem, index: int, column_count: int) -> void:
	var color: Color = UITheme.BG_CARD if index % 2 == 0 else UITheme.BG_ROW_STRIPE
	for col in range(column_count):
		item.set_custom_bg_color(col, color)


func _on_row_selected(tree: Tree, is_prospect: bool) -> void:
	var item: TreeItem = tree.get_selected()
	if item == null:
		return
	var popup := AcademyPopup.new()
	add_child(popup)
	popup.changed.connect(_build_screen)
	popup.open(item.get_metadata(0), is_prospect)
