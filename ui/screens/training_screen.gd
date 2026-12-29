extends Control

## Attach to TrainingScreen root. Sets how each wrestler trains: a FOCUS (which
## area to develop), a DRILL inside it (phase 58 - Selling, Aerial, Mic Work...) and an INTENSITY (how hard). Shows how far each is from their
## potential and how much they have gained lately, and who is coaching what. Data
## and rules come from the Training logic class (development itself happens in
## Staff._train_roster). The page is rebuilt by _build_screen(); changing a
## wrestler only refreshes the table and the editor. (Phase 64) The table shows the languages each speaks, and the editor can
## send them on a language course (Training.start_language_course).

const COLUMNS: Array[String] = ["Name", "Age", "Ability", "Room to Grow", "Focus", "Drill", "Intensity", "Condition", "Languages", "Gains (now / last)"]
const WIDTHS: Array[int] = [280, 70, 130, 180, 190, 220, 120, 120, 220, 190]
const FILTERS: Array[String] = ["Everyone", "Under 25", "Veterans (35+)", "On heavy training", "Lots of room to grow"]

const TABS: Array[String] = ["Overview", "Regimens"]

@onready var page: VBoxContainer = $Page

var _tab: String = TABS[0]
var _body: VBoxContainer = null
var _filter_index: int = 0
var _selected: Wrestler = null
var _table_slot: VBoxContainer = null
var _table_card: PanelContainer = null
var _editor_slot: VBoxContainer = null


func _ready() -> void:
	_build_screen()


## (Phase 75) Greys out an intensity the training facility can't support (Heavy at level 0 - Training.is_intensity_allowed), with the reason.
func _block_intensities(option: OptionButton, names: Array) -> void:
	for i in range(names.size()):
		if not Training.is_intensity_allowed(String(names[i])):
			option.set_item_disabled(i, true)
			option.set_item_tooltip(i, "Needs a better training facility - ask the board (Boardroom -> Board Requests).")


## A LOCKED-FRAME screen (see UITheme.locked_page): Overview (the summary tiles, your coaches and the quick settings that change everyone at once) is kept
## apart from Regimens (the roster table and the editor for one wrestler's focus and intensity).
func _build_screen() -> void:
	if GameState.promotion == null:
		var empty: Dictionary = UITheme.scroll_frame(page, "Training")
		empty["content"].add_child(UITheme.label("No game in progress.", "Dim"))
		return
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	var heavy: int = 0
	for w in GameState.roster:
		if w.training_intensity == "Heavy":
			heavy += 1
	var frame: Dictionary = UITheme.rebuild_frame(page, "Training", "%d on heavy training" % heavy, TABS, _tab, _on_tab_chosen)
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
			var inner: VBoxContainer = UITheme.scroll_body(_body)
			inner.add_theme_constant_override("separation", 24)
			inner.add_child(_build_summary_tiles())
			inner.add_child(_build_coaches_card())
			inner.add_child(_build_bulk_card())
		"Regimens":
			var table: Control = _build_table_card()
			UITheme.fill(table)
			_body.add_child(table)
			var editor_card: PanelContainer = UITheme.titled_card("Training Plan")
			_editor_slot = UITheme.card_body(editor_card)
			_body.add_child(editor_card)
			_refresh_editor()

func _build_summary_tiles() -> Control:
	var gains: int = 0
	var best: Wrestler = null
	for w in GameState.roster:
		gains += w.gains_this_month
		if best == null or w.gains_this_month > best.gains_this_month:
			best = w
	var growing: int = 0
	for w in GameState.roster:
		if Training.get_potential_gap(w) >= 7.0:
			growing += 1
	var tiles: Array = [
		["Gains this month", str(gains), UITheme.GREEN if gains > 0 else UITheme.TEXT_MUTED],
		["Top improver", best.wrestler_name if best != null and best.gains_this_month > 0 else "-", UITheme.GOLD],
		["Still developing", "%d / %d" % [growing, GameState.roster.size()], UITheme.BLUE],
		["Average condition", "%d%%" % int(round(Medical.get_average_condition())), UITheme.stat_color(int(round(Medical.get_average_condition())))],
	]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	for tile in tiles:
		var card: PanelContainer = UITheme.card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(UITheme.stat_tile(tile[0], tile[1], tile[2]))
		row.add_child(card)
	return row


## Who is coaching what - coaches are what make training work.
func _build_coaches_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Your Coaches")
	var body: VBoxContainer = UITheme.card_body(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	var tracks: Array = [
		["Head Trainer", "Ring skill & psychology"],
		["Strength Coach", "Physical attributes"],
		["Promo Coach", "Charisma & mic skills"],
		["Development Coach", "Youngsters with room to grow"],
	]
	for track in tracks:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 4)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_child(UITheme.caption(track[0]))
		var members: Array[StaffMember] = Staff.get_members(track[0])
		var text: String = Staff.describe_effect(track[0])
		var label := UITheme.label(text if not members.is_empty() else "Nobody", "H3")
		label.add_theme_color_override("font_color", UITheme.GOLD if not members.is_empty() else UITheme.ORANGE)
		column.add_child(label)
		column.add_child(UITheme.label(track[1], "Small"))
		row.add_child(column)
	body.add_child(row)
	var note := UITheme.label("A focus only helps if someone is coaching that area. Hire coaches on the Staff screen.", "Small")
	body.add_child(note)
	return card


# --- Bulk changes -------------------------------------------------------------------------------

func _build_bulk_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Quick Settings")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)

	var presets := HFlowContainer.new()
	presets.add_theme_constant_override("h_separation", 12)
	presets.add_theme_constant_override("v_separation", 8)
	presets.add_child(_preset_button("Push the youngsters (under 25: Heavy)", func(w): return w.age < 25, "", "Heavy"))
	presets.add_child(_preset_button("Ease off the veterans (35+: Light)", func(w): return w.age >= 35, "", "Light"))
	presets.add_child(_preset_button("Reset everyone (Balanced, Normal)", func(_w): return true, "Balanced", "Normal"))
	body.add_child(presets)

	var custom := HBoxContainer.new()
	custom.add_theme_constant_override("separation", 12)
	custom.add_child(UITheme.label("Set everyone to:", "Dim"))
	var focus_option := OptionButton.new()
	for focus in Training.FOCUSES:
		focus_option.add_item(focus)
	custom.add_child(focus_option)
	var intensity_option := OptionButton.new()
	for intensity in Training.INTENSITIES:
		intensity_option.add_item(intensity)
	_block_intensities(intensity_option, Training.INTENSITIES.keys())
	intensity_option.select(1)
	custom.add_child(intensity_option)
	var apply_button := Button.new()
	apply_button.text = "Apply to everyone"
	apply_button.pressed.connect(func():
		Training.apply_to(GameState.roster, Training.FOCUSES[focus_option.get_selected()], Training.INTENSITIES.keys()[intensity_option.get_selected()])
		UIManager.show_toast("Training plans updated")
		_build_screen()
	)
	custom.add_child(apply_button)
	body.add_child(custom)
	return card


## A button that applies a focus/intensity to the wrestlers a test selects ("" leaves one alone).
func _preset_button(text: String, test: Callable, focus: String, intensity: String) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(func():
		var chosen: Array[Wrestler] = []
		for w in GameState.roster:
			if test.call(w):
				chosen.append(w)
		Training.apply_to(chosen, focus, intensity)
		UIManager.show_toast("%s updated" % UITheme.plural(chosen.size(), "training plan"))
		_build_screen()
	)
	return button


# --- The table -------------------------------------------------------------------------------------

func _build_table_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Roster Training")
	_table_card = card
	var body: VBoxContainer = UITheme.card_body(card)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	var hint := UITheme.label("Click a wrestler to set their plan.", "Dim")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	UITheme.fill(_table_slot)
	body.add_child(_table_slot)
	_refresh_table()
	return card


func _passes_filter(w: Wrestler) -> bool:
	match _filter_index:
		1:
			return w.age < 25
		2:
			return w.age >= 35
		3:
			return w.training_intensity == "Heavy"
		4:
			return Training.get_potential_gap(w) >= 15.0
	return true


func _refresh_table() -> void:
	for child in _table_slot.get_children():
		_table_slot.remove_child(child)
		child.queue_free()

	var wrestlers: Array[Wrestler] = []
	for w in GameState.roster:
		if _passes_filter(w):
			wrestlers.append(w)
	if wrestlers.is_empty():
		_table_slot.add_child(UITheme.label("Nobody matches.", "Dim"))
		return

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
	UITheme.fill_tree(tree)

	var root: TreeItem = tree.create_item()
	for i in range(wrestlers.size()):
		var w: Wrestler = wrestlers[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, w)
		item.set_text(0, w.wrestler_name)
		item.set_custom_font(0, UITheme.heading_font())
		item.set_custom_font_size(0, UITheme.SIZE_H3)
		item.set_text(1, str(w.age))
		item.set_custom_color(1, UITheme.TEXT_DIM)
		item.set_text(2, MatchEngine.format_star_rating(w.get_overall_rating() / 20.0, false))
		item.set_custom_color(2, UITheme.GOLD)
		item.set_text(3, Training.get_gap_label(w))
		item.set_custom_color(3, UITheme.GREEN if Training.get_potential_gap(w) >= 15.0 else (UITheme.YELLOW if Training.get_potential_gap(w) >= 7.0 else UITheme.TEXT_DIM))
		item.set_text(4, w.training_focus)
		item.set_custom_color(4, UITheme.TEXT if w.training_focus != "Balanced" else UITheme.TEXT_DIM)
		# (After phase 100) A Physical focus their build partly fights is marked like a drill is.
		var focus_conflict: String = Training.describe_focus_build_conflict(w, w.training_focus)
		if focus_conflict != "":
			item.set_text(4, "%s (build)" % w.training_focus)
			item.set_custom_color(4, UITheme.ORANGE)
			item.set_tooltip_text(4, focus_conflict)
		item.set_text(5, w.training_drill if w.training_drill != "None" else "-")
		item.set_custom_color(5, UITheme.TEXT if w.training_drill != "None" else UITheme.TEXT_MUTED)
		# (After phase 100) A drill their build fights is marked in orange, the editor's warning as its tooltip.
		var build_conflict: String = Training.describe_build_conflict(w, w.training_drill)
		if build_conflict != "":
			item.set_text(5, "%s (build)" % w.training_drill)
			item.set_custom_color(5, UITheme.ORANGE)
			item.set_tooltip_text(5, build_conflict)
		item.set_text(6, w.training_intensity)
		item.set_custom_color(6, {"Light": UITheme.TEAL, "Normal": UITheme.TEXT_DIM, "Heavy": UITheme.ORANGE}[w.training_intensity])
		item.set_custom_font(6, UITheme.heading_font())
		var status: String = "%d%%" % w.condition
		if w.is_injured:
			status = "Injured"
		elif w.is_resting:
			status = "Resting"
		item.set_text(7, status)
		item.set_custom_color(7, UITheme.RED if w.is_injured else UITheme.stat_color(w.condition))
		# (Phase 64) What they speak, and a course in progress.
		item.set_text(8, Languages.describe(w) + ("  (+%s)" % w.language_course if w.language_course != "" else ""))
		item.set_custom_color(8, UITheme.TEAL if Languages.is_multilingual(w) else UITheme.TEXT_DIM)
		if w.language_course != "":
			item.set_tooltip_text(8, Training.describe_course(w))
		item.set_text(9, "+%d  /  +%d" % [w.gains_this_month, w.gains_last_month])
		item.set_custom_color(9, UITheme.GREEN if w.gains_this_month > 0 else UITheme.TEXT_MUTED)
		var stripe: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
		for col in range(COLUMNS.size()):
			item.set_custom_bg_color(col, stripe)
		if w == _selected:
			item.select(0)
	tree.item_selected.connect(func():
		var picked: TreeItem = tree.get_selected()
		if picked != null:
			_selected = picked.get_metadata(0)
			_refresh_editor()
	)
	_table_slot.add_child(tree)
	UITheme.fill_chain(tree, _table_card)


# --- The editor ---------------------------------------------------------------------------------------

func _refresh_editor() -> void:
	for child in _editor_slot.get_children():
		if child.get_index() > 0:      # keep the card's caption
			child.queue_free()
	if _selected == null or not GameState.roster.has(_selected):
		_selected = null
		_editor_slot.add_child(UITheme.label("Pick a wrestler in the table above to set their training.", "Dim"))
		return

	var w: Wrestler = _selected
	_editor_slot.add_child(UITheme.label(w.wrestler_name, "H2"))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var focus_column := VBoxContainer.new()
	focus_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_column.add_child(UITheme.caption("Focus"))
	var focus_option := OptionButton.new()
	for focus in Training.FOCUSES:
		focus_option.add_item(focus)
	focus_option.select(Training.FOCUSES.find(w.training_focus))
	focus_column.add_child(focus_option)
	var focus_hint := UITheme.label(Training.FOCUS_INFO[w.training_focus], "Small")
	focus_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	focus_hint.custom_minimum_size = Vector2(420, 40)
	focus_column.add_child(focus_hint)
	# (After phase 100) The Physical focus warns about the attributes their build fights, like a drill does.
	var focus_warning := UITheme.label(Training.describe_focus_build_conflict(w, w.training_focus), "Small")
	focus_warning.add_theme_color_override("font_color", UITheme.ORANGE)
	focus_warning.autowrap_mode = TextServer.AUTOWRAP_WORD
	focus_warning.custom_minimum_size = Vector2(420, 0)
	focus_warning.visible = focus_warning.text != ""
	focus_column.add_child(focus_warning)
	focus_option.item_selected.connect(func(index):
		focus_hint.text = Training.FOCUS_INFO[Training.FOCUSES[index]]
		focus_warning.text = Training.describe_focus_build_conflict(w, Training.FOCUSES[index])
		focus_warning.visible = focus_warning.text != ""
	)
	row.add_child(focus_column)

	# (Phase 58) A drill inside the focus: the attributes that get most of the work (see Training.DRILLS).
	var drill_column := VBoxContainer.new()
	drill_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drill_column.add_child(UITheme.caption("Drill"))
	var drill_option := OptionButton.new()
	for drill in Training.DRILL_NAMES:
		drill_option.add_item(drill)
	drill_option.select(maxi(Training.DRILL_NAMES.find(w.training_drill), 0))
	drill_column.add_child(drill_option)
	var drill_hint := UITheme.label(Training.describe_drill(w.training_drill), "Small")
	drill_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	drill_hint.custom_minimum_size = Vector2(360, 40)
	drill_column.add_child(drill_hint)
	# (After phase 100) A drill on attributes their build fights says so, and roughly how many gains will stick (Physique).
	var build_warning := UITheme.label(Training.describe_build_conflict(w, w.training_drill), "Small")
	build_warning.add_theme_color_override("font_color", UITheme.ORANGE)
	build_warning.autowrap_mode = TextServer.AUTOWRAP_WORD
	build_warning.custom_minimum_size = Vector2(360, 0)
	build_warning.visible = build_warning.text != ""
	drill_column.add_child(build_warning)
	drill_option.item_selected.connect(func(index):
		drill_hint.text = Training.describe_drill(Training.DRILL_NAMES[index])
		build_warning.text = Training.describe_build_conflict(w, Training.DRILL_NAMES[index])
		build_warning.visible = build_warning.text != ""
	)
	row.add_child(drill_column)

	var intensity_column := VBoxContainer.new()
	intensity_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intensity_column.add_child(UITheme.caption("Intensity"))
	var intensity_option := OptionButton.new()
	var intensity_names: Array = Training.INTENSITIES.keys()
	for intensity in intensity_names:
		intensity_option.add_item(intensity)
	_block_intensities(intensity_option, intensity_names)
	intensity_option.select(intensity_names.find(w.training_intensity))
	intensity_column.add_child(intensity_option)
	var intensity_hint := UITheme.label(Training.INTENSITIES[w.training_intensity]["blurb"], "Small")
	intensity_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	intensity_hint.custom_minimum_size = Vector2(420, 40)
	intensity_column.add_child(intensity_hint)
	row.add_child(intensity_column)
	_editor_slot.add_child(row)

	if not Training.can_train(w):
		var why: String = "injured" if w.is_injured else ("resting" if w.is_resting else "too worn out (below %d%%)" % Training.MIN_CONDITION_TO_TRAIN)
		var warning := UITheme.label("%s is %s and isn't training right now." % [w.wrestler_name, why])
		warning.add_theme_color_override("font_color", UITheme.ORANGE)
		_editor_slot.add_child(warning)
	elif w.training_intensity == "Heavy" and not Training.is_intensity_allowed("Heavy"):
		var blocked := UITheme.label("Your training facility can't support Heavy training, so %s trains at Normal. Ask the board for better facilities (Boardroom -> Board Requests)." % w.wrestler_name, "Small")
		blocked.add_theme_color_override("font_color", UITheme.ORANGE)
		_editor_slot.add_child(blocked)
	elif w.training_intensity == "Heavy":
		_editor_slot.add_child(UITheme.label("Heavy training costs %d condition a day, so keep an eye on their injury risk." % int(Training.INTENSITIES["Heavy"]["drain"]), "Small"))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	var save_button := Button.new()
	save_button.text = "Save plan"
	UITheme.make_primary(save_button)
	save_button.pressed.connect(func():
		Training.set_focus(w, Training.FOCUSES[focus_option.get_selected()])
		Training.set_drill(w, Training.DRILL_NAMES[drill_option.get_selected()])
		Training.set_intensity(w, intensity_names[intensity_option.get_selected()])
		UIManager.show_toast("%s's plan saved" % w.wrestler_name)
		_refresh_table()
		_refresh_editor()
	)
	buttons.add_child(save_button)
	var profile_button := Button.new()
	profile_button.text = "View profile"
	profile_button.pressed.connect(func():
		GameState.selected_wrestler = w
		UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")
	)
	buttons.add_child(profile_button)
	_editor_slot.add_child(buttons)
	_editor_slot.add_child(_build_one_on_one_row(w))
	_editor_slot.add_child(_build_language_row(w))


## (Phase 88) Their one-on-one coaches (Staff.get_one_on_one_coaches), with "Assign a Coach..." - a StaffPickerModal of your coaches, those
## who can't take them (Staff.check_assign_wrestler: full, or the department already has them) greyed out with the reason.
func _build_one_on_one_row(w: Wrestler) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.add_child(UITheme.caption("One-on-One Coaching"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var coaches: Array[StaffMember] = Staff.get_one_on_one_coaches(w)
	var names: Array[String] = []
	for coach in coaches:
		names.append("%s (%s)" % [coach.staff_name, coach.role])
	var current := UITheme.label(", ".join(PackedStringArray(names)) if not names.is_empty() else "Nobody coaches them personally.", "Small")
	current.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	current.autowrap_mode = TextServer.AUTOWRAP_WORD
	row.add_child(current)
	var assign := Button.new()
	assign.text = "Assign a Coach..."
	var candidates: Array[StaffMember] = []
	for member in Staff.get_staff():
		if StaffMember.COACHING_ROLES.has(member.role):
			candidates.append(member)
	assign.disabled = candidates.is_empty()
	assign.tooltip_text = "Hire a Head Trainer, Strength Coach, Promo Coach or Development Coach first." if candidates.is_empty() else "A coach's one-on-one trainees get 1.5x the chance to improve in their area."
	assign.pressed.connect(func():
		var picker := StaffPickerModal.new()
		add_child(picker)
		picker.action_text = "Assign Staff Member"
		picker.eligibility = func(member: StaffMember) -> String: return Staff.check_assign_wrestler(member, w)
		picker.staff_chosen.connect(func(member: StaffMember):
			var problem: String = Staff.assign_wrestler(member, w)
			UIManager.show_toast(problem if problem != "" else "%s is coaching %s one-on-one" % [member.staff_name, w.wrestler_name], problem != "")
			_refresh_editor()
		)
		picker.open(candidates, "", "Assign a One-on-One Coach to %s" % w.wrestler_name)
	)
	row.add_child(assign)
	column.add_child(row)
	return column


## (Phase 64) What they speak, a course in progress, and - if they aren't on one - a drop-down of languages to learn with
## "Send on Language Course" (Training.start_language_course).
func _build_language_row(w: Wrestler) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.add_child(UITheme.caption("Languages"))
	column.add_child(UITheme.label("%s (%s) - speaks %s." % [w.nationality, Languages.get_code(w.nationality), Languages.describe(w)]))
	if w.language_course != "":
		var studying := UITheme.label(Training.describe_course(w) + ".", "Small")
		studying.add_theme_color_override("font_color", UITheme.TEAL)
		column.add_child(studying)
		return column
	var options: Array[String] = Training.get_course_options(w)
	if options.is_empty():
		return column
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var language_option := OptionButton.new()
	for language in options:
		language_option.add_item(language)
	row.add_child(language_option)
	var course_button := Button.new()
	course_button.text = "Send on Language Course (%s, %d weeks)" % [UITheme.money(Training.LANGUAGE_COURSE_COST), Training.LANGUAGE_COURSE_WEEKS]
	course_button.tooltip_text = "Someone who can talk to their opponents and partners works better matches, and a native English speaker who speaks the local language gets a hotter crowd abroad."
	course_button.pressed.connect(_on_course_pressed.bind(w, language_option, options))
	row.add_child(course_button)
	column.add_child(row)
	return column


func _on_course_pressed(w: Wrestler, language_option: OptionButton, options: Array[String]) -> void:
	var language: String = options[language_option.get_selected()]
	var problem: String = Training.start_language_course(w, language)
	if problem != "":
		UIManager.show_toast(problem)
		return
	UIManager.show_toast("%s is off to learn %s" % [w.wrestler_name, language])
	_refresh_table()
	_refresh_editor()
