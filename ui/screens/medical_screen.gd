extends Control

## Attach to MedicalScreen root. The medical room: who is injured and what
## treatment costs, who is worn out and could do with a rest, and what the
## Physio is doing for you. Click a wrestler to treat or rest them. Data comes
## from the Medical logic class; the page is rebuilt by _build_screen() (the
## ContentVBox pattern).
## Phase 58: a Ring Rust column on the condition table and the watchlist (which also lists anyone rusty or long out of the ring), the injury's
## plan in the ward, and the conservative rehab / elective surgery choice in the popup (Medical.get_treatment_options).

## Phase 74: body health - the weakest zone as a column on every table (Medical.get_weakest_part), the injury's name in the ward, anyone with a
## compromised zone on the watchlist, and the six-zone meter (_build_body_meter) in the wrestler popup; the Overview rows open it too.

const INJURY_COLUMNS: Array[String] = ["Name", "Injury", "Weeks Left", "Condition", "Recovery", "Plan", "Treatment"]
const INJURY_WIDTHS: Array[int] = [280, 250, 130, 130, 200, 190, 220]
const FATIGUE_COLUMNS: Array[String] = ["Name", "Condition", "Weakest Zone", "Injury Risk", "Status", "Ring Rust", "Age"]
const FATIGUE_WIDTHS: Array[int] = [280, 130, 180, 150, 180, 240, 80]

const TABS: Array[String] = ["Overview", "Treatment"]
const OVERVIEW_COLUMNS: Array[String] = ["Wrestler", "Condition", "Weakest Zone", "Injury risk", "Status", "Ring Rust", "Age"]
const OVERVIEW_WIDTHS: Array[int] = [260, 130, 180, 150, 240, 240, 80]
const ZONE_BAR_WIDTH: float = 240.0

@onready var page: VBoxContainer = $Page

var _tab: String = TABS[0]
var _body: VBoxContainer = null


func _ready() -> void:
	_build_screen()


## A LOCKED-FRAME screen (see UITheme.locked_page): Overview (the tiles, your physios and a read-only condition table for the whole roster) is kept apart from
## Treatment (the injury ward and the fatigue watchlist, where you click a wrestler to pay for treatment or rest them).
func _build_screen() -> void:
	if GameState.promotion == null:
		var empty: Dictionary = UITheme.scroll_frame(page, "Medical")
		empty["content"].add_child(UITheme.label("No game in progress.", "Dim"))
		return
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	var subtitle: String = "%d injured  -  %d resting" % [Medical.get_injured().size(), Medical.get_resting().size()]
	var frame: Dictionary = UITheme.rebuild_frame(page, "Medical", subtitle, TABS, _tab, _on_tab_chosen)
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
		"Overview":
			_body.add_child(_build_summary_tiles())
			_body.add_child(_build_physio_card())
			_body.add_child(_build_overview_table())
		"Treatment":
			var injury: Control = _build_injury_card()
			var fatigue: Control = _build_fatigue_card()
			UITheme.fill(injury)
			UITheme.fill(fatigue)
			_body.add_child(injury)
			_body.add_child(fatigue)


## Everyone on the roster, worst condition first - read-only (the Treatment tab has the editors).
func _build_overview_table() -> Control:
	var card: PanelContainer = UITheme.titled_card("Roster Condition")
	var body: VBoxContainer = UITheme.card_body(card)
	var list: Array[Wrestler] = GameState.roster.duplicate()
	list.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.condition < b.condition)
	var tree: Tree = _make_tree(OVERVIEW_COLUMNS, OVERVIEW_WIDTHS, list.size())
	var root: TreeItem = tree.create_item()
	for i in range(list.size()):
		var w: Wrestler = list[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, w)
		_style_name(item, w)
		item.set_text(1, "%d%%" % w.condition)
		item.set_custom_color(1, UITheme.stat_color(w.condition))
		_set_weakest_zone(item, 2, w)
		item.set_text(3, Medical.get_risk_label(w))
		item.set_custom_color(3, [UITheme.GREEN, UITheme.YELLOW, UITheme.ORANGE, UITheme.RED][Medical.get_risk_index(w)])
		item.set_text(4, "%s - %s" % [Medical.describe_injury(w), UITheme.plural(w.injury_weeks_remaining, "week")] if w.is_injured else ("Resting" if w.is_resting else "Fit"))
		item.set_custom_color(4, UITheme.RED if w.is_injured else (UITheme.TEAL if w.is_resting else UITheme.TEXT_DIM))
		_set_rust(item, 5, w)
		item.set_text(6, str(w.age))
		item.set_custom_color(6, UITheme.TEXT_DIM)
		_stripe(item, i, OVERVIEW_COLUMNS.size())
	# (Phase 74) Click a wrestler for their body chart.
	tree.item_selected.connect(_on_row_selected.bind(tree))
	body.add_child(tree)
	UITheme.fill_chain(tree, card)
	return card

func _build_summary_tiles() -> Control:
	var injured: int = Medical.get_injured().size()
	var fatigued: int = Medical.get_fatigued().size()
	var average: int = int(round(Medical.get_average_condition()))
	var tiles: Array = [
		["Injured", str(injured), UITheme.RED if injured > 0 else UITheme.GREEN],
		["Worn out", str(fatigued), UITheme.ORANGE if fatigued > 0 else UITheme.GREEN],
		["Average condition", "%d%%" % average, UITheme.stat_color(average)],
		["Medical spend this month", UITheme.money(int(GameState.finances.month_expenses.get("Medical", 0))), UITheme.ORANGE],
	]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	for tile in tiles:
		var card: PanelContainer = UITheme.card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(UITheme.stat_tile(tile[0], tile[1], tile[2]))
		row.add_child(card)
	return row


func _build_physio_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Your Physios")
	var body: VBoxContainer = UITheme.card_body(card)
	var physios: Array[StaffMember] = Staff.get_members("Physio")
	if physios.is_empty():
		var hint := UITheme.label("You have no physio. Hire one on the Staff screen: fewer injuries, faster recoveries and cheaper medical bills.", "Dim")
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		body.add_child(hint)
		return card
	var effect := UITheme.label(Staff.describe_effect("Physio"), "H2")
	effect.add_theme_color_override("font_color", UITheme.GOLD)
	body.add_child(effect)
	for member in physios:
		body.add_child(UITheme.kv(member.staff_name, MatchEngine.format_star_rating(member.ability / 20.0, false)))
	body.add_child(UITheme.label("Recoveries are helped along by up to a week (%d%% of weeks) and medical bills are %d%% lower." % [
		int(round(Staff.get_extra_heal_chance() * 100.0)), int(round((1.0 - Staff.get_medical_cost_multiplier()) * 100.0))
	], "Small"))
	return card


func _build_injury_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Injury Ward")
	var body: VBoxContainer = UITheme.card_body(card)
	var injured: Array[Wrestler] = Medical.get_injured()
	if injured.is_empty():
		body.add_child(UITheme.label("Nobody is injured. Click a wrestler in the list below to rest them.", "Dim"))
		return card
	body.add_child(UITheme.label("Click a wrestler to pay for treatment. Each can be treated once a week.", "Dim"))

	var tree: Tree = _make_tree(INJURY_COLUMNS, INJURY_WIDTHS, injured.size())
	var root: TreeItem = tree.create_item()
	for i in range(injured.size()):
		var w: Wrestler = injured[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, w)
		_style_name(item, w)
		item.set_text(1, Medical.describe_injury(w))
		item.set_custom_color(1, UITheme.RED)
		item.set_text(2, UITheme.plural(w.injury_weeks_remaining, "week"))
		item.set_custom_color(2, UITheme.RED if w.injury_weeks_remaining >= 4 else UITheme.ORANGE)
		item.set_text(3, "%d%%" % w.condition)
		item.set_custom_color(3, UITheme.stat_color(w.condition))
		item.set_text(4, "Back around %s" % GameState.get_date_after_weeks_short(w.injury_weeks_remaining))
		item.set_custom_color(4, UITheme.TEXT_DIM)
		var plan: String = Medical.describe_plan(w)
		if plan == "" and w.injury_weeks_remaining >= Medical.SURGERY_MIN_WEEKS:
			plan = "Surgery or rehab?"
		item.set_text(5, plan if plan != "" else "-")
		item.set_custom_color(5, UITheme.GOLD if plan == "Surgery or rehab?" else (UITheme.TEXT if plan != "" else UITheme.TEXT_MUTED))
		var error: String = Medical.check_can_treat(w)
		if error == "":
			var options: Array[Dictionary] = Medical.get_treatment_options(w)
			item.set_text(6, "From %s" % UITheme.money(int(options[0]["cost"])))
			item.set_custom_color(6, UITheme.GREEN)
		else:
			item.set_text(6, "Treated this week")
			item.set_custom_color(6, UITheme.TEXT_MUTED)
		_stripe(item, i, INJURY_COLUMNS.size())
	tree.item_selected.connect(_on_row_selected.bind(tree))
	body.add_child(tree)
	UITheme.fill_chain(tree, card)
	return card


func _build_fatigue_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Fatigue Watchlist")
	var body: VBoxContainer = UITheme.card_body(card)
	var tired: Array[Wrestler] = Medical.get_fatigued()
	# (Phase 58) ...and the healthy ones carrying ring rust, or long enough out of the ring to be rusty next time.
	# (Phase 74) ...and anyone with a body zone below Medical.COMPROMISED_LEVEL.
	for w in GameState.roster:
		if not w.is_injured and not tired.has(w) and (Medical.get_rust_label(w) != "" or Medical.has_compromised_part(w)):
			tired.append(w)
	if tired.is_empty():
		body.add_child(UITheme.label("Everyone is in good shape.", "Dim"))
		return card
	var intro := UITheme.label("Wrestlers below %d%% condition (or resting), anyone with a body zone below %d%%, and anyone rusty. A worn-out wrestler - or one whose zone the match punishes is already critical - is far more likely to be hurt; a rusty one drags a match down until they have worked it off. Click one to rest them." % [Medical.FATIGUE_LEVEL, Medical.COMPROMISED_LEVEL], "Dim")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(intro)

	var tree: Tree = _make_tree(FATIGUE_COLUMNS, FATIGUE_WIDTHS, tired.size())
	var root: TreeItem = tree.create_item()
	for i in range(tired.size()):
		var w: Wrestler = tired[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, w)
		_style_name(item, w)
		item.set_text(1, "%d%%" % w.condition)
		item.set_custom_color(1, UITheme.stat_color(w.condition))
		item.set_custom_font(1, UITheme.heading_font())
		_set_weakest_zone(item, 2, w)
		item.set_text(3, Medical.get_risk_label(w))
		item.set_custom_color(3, [UITheme.GREEN, UITheme.YELLOW, UITheme.ORANGE, UITheme.RED][Medical.get_risk_index(w)])
		item.set_text(4, "Resting" if w.is_resting else ("Heavy training" if w.training_intensity == "Heavy" else "Working"))
		item.set_custom_color(4, UITheme.TEAL if w.is_resting else (UITheme.ORANGE if w.training_intensity == "Heavy" else UITheme.TEXT_DIM))
		_set_rust(item, 5, w)
		item.set_text(6, str(w.age))
		item.set_custom_color(6, UITheme.TEXT_DIM)
		_stripe(item, i, FATIGUE_COLUMNS.size())
	tree.item_selected.connect(_on_row_selected.bind(tree))
	body.add_child(tree)
	UITheme.fill_chain(tree, card)
	return card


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


## The Ring Rust cell (phase 58): carrying rust in orange, long out of the ring (rusty next time) in yellow, "-" otherwise.
func _set_rust(item: TreeItem, column: int, w: Wrestler) -> void:
	var rust: String = Medical.get_rust_label(w)
	item.set_text(column, rust if rust != "" else "-")
	item.set_custom_color(column, (UITheme.ORANGE if w.rust_matches_left > 0 else UITheme.YELLOW) if rust != "" else UITheme.TEXT_MUTED)


## The Weakest Zone cell (phase 74): "Legs 38%" in its health colour, or "All healthy" (dim) when every zone is 75 or more.
func _set_weakest_zone(item: TreeItem, column: int, w: Wrestler) -> void:
	var part: String = Medical.get_weakest_part(w)
	var value: int = w.get_body_part_condition(part)
	if Medical.get_zone_status(value) == "Healthy":
		item.set_text(column, "All healthy")
		item.set_custom_color(column, UITheme.TEXT_MUTED)
		return
	item.set_text(column, "%s %d%%" % [Medical.get_part_label(part), value])
	item.set_custom_color(column, UITheme.stat_color(value))


## The six-zone body chart (phase 74): each zone's name, a bar coloured teal (healthy) to red (critical - UITheme.stat_color), its health
## and a word for it (Medical.get_zone_status); the injured zone is marked.
func _build_body_meter(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.card("CardAlt")
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	column.add_child(UITheme.caption("Body health"))
	# The anatomical chart (BodyConditionView - hover a zone for its details) beside the zone bars.
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 18)
	column.add_child(split)
	var figure := BodyConditionView.new()
	figure.custom_minimum_size = Vector2(240, 320)
	figure.set_wrestler(w)
	split.add_child(figure)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	split.add_child(grid)
	w.ensure_body_health()
	for part in Wrestler.BODY_PARTS:
		var value: int = w.get_body_part_condition(part)
		var injured_here: bool = w.is_injured and w.injury_part == part
		var zone_color: Color = BodyConditionView.zone_color(value)
		var zone_label := UITheme.label(Medical.get_part_label(part), "Dim")
		zone_label.custom_minimum_size = Vector2(70, 0)
		grid.add_child(zone_label)
		grid.add_child(UITheme.stat_bar(value, ZONE_BAR_WIDTH, zone_color))
		var value_label := UITheme.label("%d%%" % value)
		value_label.add_theme_color_override("font_color", zone_color)
		value_label.custom_minimum_size = Vector2(50, 0)
		grid.add_child(value_label)
		var status := UITheme.label(("Injured - " + w.injury_name) if injured_here else BodyConditionView.zone_word(value), "Small")
		status.add_theme_color_override("font_color", UITheme.RED if injured_here else zone_color)
		grid.add_child(status)
	var note := UITheme.label("Matches wear down the zones their stipulation punishes; zones heal a little every day, faster on rest. A zone below %d%% makes an injury there - and its serious one - far likelier." % Medical.COMPROMISED_LEVEL, "Small")
	note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(440, 0)
	column.add_child(note)
	return card


func _stripe(item: TreeItem, index: int, column_count: int) -> void:
	var color: Color = UITheme.BG_CARD if index % 2 == 0 else UITheme.BG_ROW_STRIPE
	for col in range(column_count):
		item.set_custom_bg_color(col, color)


func _on_row_selected(tree: Tree) -> void:
	var item: TreeItem = tree.get_selected()
	if item == null:
		return
	_open_popup(item.get_metadata(0))


# --- The treatment / rest popup ------------------------------------------------------------

func _open_popup(w: Wrestler) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.custom_minimum_size = Vector2(480, 0)
	popup.add_child(vbox)

	vbox.add_child(UITheme.label(w.wrestler_name, "H1"))
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 10)
	if w.is_injured:
		badges.add_child(UITheme.badge("%s - %s" % [Medical.describe_injury(w), UITheme.plural(w.injury_weeks_remaining, "week")], UITheme.RED))
	elif w.is_resting:
		badges.add_child(UITheme.badge("Resting", UITheme.TEAL))
	badges.add_child(UITheme.badge("Injury risk: %s" % Medical.get_risk_label(w), UITheme.ORANGE))
	# (Phase 58) the injury's plan, a rushed return, and ring rust.
	if Medical.describe_plan(w) != "":
		badges.add_child(UITheme.badge(Medical.describe_plan(w), UITheme.BLUE))
	if Medical.is_rushed(w):
		badges.add_child(UITheme.badge("Rushed back - re-injury risk", UITheme.RED))
	if Medical.get_rust_label(w) != "":
		badges.add_child(UITheme.badge(Medical.get_rust_label(w), UITheme.YELLOW))
	vbox.add_child(badges)
	vbox.add_child(UITheme.kv("Condition", "%d%%" % w.condition, UITheme.stat_color(w.condition)))
	vbox.add_child(_build_body_meter(w))

	if w.is_injured:
		var error: String = Medical.check_can_treat(w)
		if error != "":
			vbox.add_child(UITheme.label(error, "Dim"))
		else:
			var options: Array[Dictionary] = Medical.get_treatment_options(w)
			for option in options:
				var button := Button.new()
				button.text = String(option.get("text", "%s: %s off, %s" % [option["label"], UITheme.plural(int(option["weeks"]), "week"), UITheme.money(int(option["cost"]))]))
				button.disabled = GameState.finances.balance < int(option["cost"])
				if option["id"] == "surgery" or option["id"] == "rehab":
					UITheme.make_primary(button)
				# .bind gives each button its own treatment id.
				button.pressed.connect(_treat.bind(w, option["id"], popup))
				vbox.add_child(button)
			for option in options:
				if option["id"] == "surgery":
					var choice := UITheme.label("A serious injury: choose a plan once - conservative rehab (the full recovery, free, and it rules out rushing them back) or elective surgery (half the time, for a fee, and a little resilience lost for good).", "Small")
					choice.autowrap_mode = TextServer.AUTOWRAP_WORD
					choice.custom_minimum_size = Vector2(440, 0)
					vbox.add_child(choice)
		vbox.add_child(UITheme.label("Injured wrestlers already rest. Treatment shortens the injury.", "Small"))
	else:
		var rest_button := Button.new()
		rest_button.text = "Take off rest" if w.is_resting else "Put on rest"
		if not w.is_resting:
			UITheme.make_primary(rest_button)
		rest_button.pressed.connect(func():
			Medical.set_rest(w, not w.is_resting)
			popup.hide()
			_build_screen()
		)
		vbox.add_child(rest_button)
		var note := UITheme.label(
			"A resting wrestler recovers %d extra condition a day (and their body heals faster) but can't be booked or train. They go back to work once they reach %d%% condition and every body zone is back to %d%%." % [Medical.REST_BONUS, Medical.REST_ENDS_AT, Medical.REST_BODY_TARGET],
			"Small"
		)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		note.custom_minimum_size = Vector2(440, 0)
		vbox.add_child(note)

	var profile_button := Button.new()
	profile_button.text = "View profile"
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


func _treat(w: Wrestler, option_id: String, popup: PopupPanel) -> void:
	var error: String = Medical.treat(w, option_id)
	if error == "":
		UIManager.show_toast({"rehab": "%s is on conservative rehab", "surgery": "%s has had surgery"}.get(option_id, "%s treated") % w.wrestler_name)
	else:
		UIManager.show_toast(error, true)
	popup.hide()
	_build_screen()
