extends Control

## The start screen: a full-window overlay shown on top of the game shell
## (MainLayout adds it, and removes it once a game starts or loads). It has:
##   - a main menu: Resume / Continue, New Game, Load Game, Quit
##   - a three-step New Game wizard: 1 your profile, 2 your promotion, 3 confirm
##
## Every view is built in code and swapped into `_stage` (same "rebuild it from
## scratch" idea as the detail screens). MainLayout listens to GameState's
## `game_state_replaced` to know a game has begun, so this script only has to
## call GameState.start_new_game() / SaveManager.load_from_slot().

## Emitted when the player picks "Resume Game" (a game is already running).
signal resume_requested

const BASE_STEP_NAMES: Array[String] = ["Profile", "Promotion", "Start"]
const PAGE_WIDTH: int = 1500
const AVATAR_COUNT: int = 8
const FOG_HINT: String = "When enabled, unsigned talent attributes and CA/PA ratings are obscured or banded until scouted or tested on tryouts."

var _stage: MarginContainer = null

# --- New Game wizard state (kept while moving between steps) ---
var _profile: PlayerProfile = null
var _presets: Array[Promotion] = []
var _promotion_mode: String = "existing"       # "existing" or "create"
var _selected_preset: int = 2                  # index into _presets (set to the default preset when the wizard opens)
# A "Database" step 0 only shows up when at least one mod exists (see Importer) - most games
# never see it, so it doesn't clutter the wizard for players who haven't modded.
var _mods: Array[String] = []
var _selected_mod: String = ""                 # "" = a fully generated world
var _custom_name: String = ""
var _custom_style: String = "Balanced"
var _custom_size_index: int = 1
var _custom_color_index: int = 1

# --- Widgets that later code needs to read/update ---
var _first_edit: LineEdit = null
var _last_edit: LineEdit = null
var _day_option: OptionButton = null
var _month_option: OptionButton = null
var _year_spin: SpinBox = null
var _nationality_option: OptionButton = null
var _age_label: Label = null
var _warning_label: Label = null
var _preview_portrait: PortraitView = null
var _avatar_views: Array[PortraitView] = []
var _promotion_body: VBoxContainer = null
var _custom_monogram_slot: HBoxContainer = null
# (Phase 98) The Promotion step's pinned caption, the scrolling preset list and its cards, and the selected preset's customiser.
var _promotion_caption: Label = null
var _preset_scroll: ScrollContainer = null
var _preset_cards: Array[PanelContainer] = []
var _customizer_slot: VBoxContainer = null
var _customizer_preview: HBoxContainer = null   # the inspector header's monogram slot
var _inspector_name: Label = null                # the inspector header's name (follows the edits)
var _inspector_titles: VBoxContainer = null      # the inspector's championship names (follow the edits)
var _identity_slot: VBoxContainer = null         # "Make it yours", pinned at the inspector's foot
## The selected preset under its new identity: {"index", "name", "abbreviation", "color"} (index -1 = nothing customised yet).
var _preset_custom: Dictionary = {"index": -1}


func _ready() -> void:
	_build_background()
	_stage = MarginContainer.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_theme_constant_override("margin_left", 60)
	_stage.add_theme_constant_override("margin_right", 60)
	_stage.add_theme_constant_override("margin_top", 40)
	_stage.add_theme_constant_override("margin_bottom", 40)
	add_child(_stage)


## Opens the screen on "menu" (the main menu) or "new_game" (the wizard).
func open(view: String) -> void:
	if view == "new_game":
		_begin_new_game()
	else:
		_show_menu()


## A dark navy backdrop with a soft lighter glow behind the middle.
func _build_background() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = UITheme.BG_APP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var gradient := Gradient.new()
	gradient.set_color(0, UITheme.START_GLOW)
	gradient.set_color(1, UITheme.BG_APP)
	var glow := GradientTexture2D.new()
	glow.gradient = gradient
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.35)
	glow.fill_to = Vector2(1.0, 0.95)
	glow.width = 512
	glow.height = 512
	var glow_rect := TextureRect.new()
	glow_rect.texture = glow
	glow_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow_rect.stretch_mode = TextureRect.STRETCH_SCALE
	glow_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow_rect)


## Replaces whatever is on screen with a new view.
func _set_view(view: Control) -> void:
	for child in _stage.get_children():
		_stage.remove_child(child)
		child.queue_free()
	_stage.add_child(view)


# =========================================================================
# MAIN MENU
# =========================================================================

func _show_menu() -> void:
	var center := CenterContainer.new()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.custom_minimum_size = Vector2(560, 0)
	center.add_child(column)

	var title := UITheme.label("WRESTLING", "Wordmark")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var subtitle := UITheme.label("MANAGER", "H1")
	subtitle.add_theme_color_override("font_color", UITheme.GOLD)
	subtitle.add_theme_font_override("font", UITheme.caption_font())
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)

	var divider := ColorRect.new()
	divider.color = UITheme.GOLD
	divider.custom_minimum_size = Vector2(140, 4)
	divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(divider)

	var tagline := UITheme.label("Book the show. Build the legend.", "Dim")
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tagline)
	# The build: an alpha, with the version from project.godot (Project Settings -> Application -> Config -> Version).
	var build_badge: Control = UITheme.badge("Alpha  v%s" % get_game_version(), UITheme.ORANGE)
	build_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(build_badge)

	column.add_child(_spacer(36))

	# Resume (a game is already running) or Continue (the newest save).
	if GameState.game_active:
		var resume_button := _menu_button("Resume Game", "BigPrimary")
		resume_button.pressed.connect(func(): resume_requested.emit())
		column.add_child(resume_button)
	else:
		var latest_slot: String = SaveManager.get_latest_slot()
		if latest_slot != "":
			var latest: SaveGame = SaveManager.peek_slot(latest_slot)
			var continue_button := _menu_button("Continue", "BigPrimary")
			continue_button.pressed.connect(_continue_latest.bind(latest_slot))
			column.add_child(continue_button)
			var continue_info := UITheme.label(
				"%s  -  %s" % [latest.get_headline(), latest.get_game_date_text()], "Small"
			)
			continue_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(continue_info)

	var new_button := _menu_button("New Game", "BigButton")
	new_button.pressed.connect(_begin_new_game)
	column.add_child(new_button)

	var load_button := _menu_button("Load Game", "BigButton")
	load_button.pressed.connect(_open_load_popup)
	column.add_child(load_button)

	var mods_button := _menu_button("Custom Databases / Mods", "BigButton")
	mods_button.pressed.connect(_open_mod_manager)
	column.add_child(mods_button)

	var settings_button := _menu_button("Settings", "BigButton")
	settings_button.pressed.connect(func():
		var popup := SettingsPopup.new()
		add_child(popup)
		popup.open()
	)
	column.add_child(settings_button)

	var quit_button := _menu_button("Quit", "BigButton")
	quit_button.pressed.connect(func(): get_tree().quit())
	column.add_child(quit_button)

	# Credits.
	column.add_child(_spacer(30))
	var credit := UITheme.label("Designed, built and written by RainFire", "Small")
	credit.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(credit)
	var build_note := UITheme.label("Alpha build v%s - expect rough edges, and back up your saves." % get_game_version(), "Small")
	build_note.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	build_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(build_note)

	_set_view(center)


## The game's version (project.godot's application/config/version, e.g. "0.7").
static func get_game_version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", "0.0"))


func _menu_button(text: String, variation: String) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = variation
	button.custom_minimum_size = Vector2(0, 68)
	return button


func _spacer(height: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	return spacer


func _continue_latest(slot: String) -> void:
	if SaveManager.load_from_slot(slot):
		UIManager.show_toast("Loaded %s" % SaveManager.get_slot_label(slot))
	else:
		UIManager.show_toast("Couldn't load that save", true)


func _open_load_popup() -> void:
	var popup := SaveLoadPopup.new()
	add_child(popup)
	popup.open(SaveLoadPopup.Purpose.LOAD)


func _open_mod_manager() -> void:
	var popup := ModManagerPopup.new()
	add_child(popup)
	popup.open()


# =========================================================================
# NEW GAME WIZARD - shared frame
# =========================================================================

func _begin_new_game() -> void:
	_profile = PlayerProfile.new()
	# Names start blank on purpose - typing them is the player's first choice.
	_profile.first_name = ""
	_profile.last_name = ""
	_profile.fog_of_war = bool(Settings.get_value("fog_of_war"))
	_presets = PromotionPresets.get_presets()
	_promotion_mode = "existing"
	# (Phase 94) Start on the default preset (found by name: the list grew and it is no longer second).
	_selected_preset = _default_preset_index()
	_preset_custom = {"index": -1}
	_custom_name = ""
	_custom_style = "Balanced"
	_custom_size_index = 1
	_custom_color_index = 1
	_mods = Importer.list_mods()
	_selected_mod = ""
	if _mods.is_empty():
		_show_profile_step()
	else:
		_show_database_step()


## The frame every wizard step shares: a title with the step indicator on the
## right, the step's content in a card, and Back / Next buttons underneath.
## (After phase 98, from the user's screenshot) `wide`: the step uses the whole screen - the page fills the stage (no centred PAGE_WIDTH
## column, no page scroll) and the card takes all the height between the header and the footer, so the step lays itself out inside it
## (the Promotion step). The title is H1 on every step (it was the much larger Display size).
func _build_wizard_view(
	step: int, title: String, subtitle: String, body: Control,
	next_text: String, next_action: Callable, back_action: Callable, next_variation: String = "PrimaryButton", wide: bool = false
) -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 18 if wide else 22)
	var root: Control = page
	if wide:
		UITheme.fill(page)
	else:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var center := CenterContainer.new()
		center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(center)
		page.custom_minimum_size = Vector2(PAGE_WIDTH, 0)
		center.add_child(page)
		root = scroll

	# Header: title + subtitle on the left, step indicator on the right.
	var header := HBoxContainer.new()
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 2)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(UITheme.label(title, "H1"))
	titles.add_child(UITheme.label(subtitle, "Dim"))
	header.add_child(titles)
	var indicator: Control = _build_step_indicator(step)
	indicator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(indicator)
	page.add_child(header)

	var card: PanelContainer = UITheme.card("Card")
	card.add_child(body)
	if wide:
		UITheme.fill(card)
		UITheme.fill(body)
	page.add_child(card)

	# Reserved line for validation messages (so showing one doesn't shift the layout).
	_warning_label = UITheme.label(" ")
	_warning_label.add_theme_color_override("font_color", UITheme.RED)
	page.add_child(_warning_label)

	var footer := HBoxContainer.new()
	var back_button := Button.new()
	back_button.text = "Back"
	back_button.pressed.connect(back_action)
	footer.add_child(back_button)
	var footer_spacer := Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_spacer)
	var next_button := Button.new()
	next_button.text = next_text
	next_button.theme_type_variation = next_variation
	next_button.pressed.connect(next_action)
	footer.add_child(next_button)
	page.add_child(footer)

	return root


## ["Database", "Profile", "Promotion", "Start"] when at least one mod was found, else just
## BASE_STEP_NAMES - see _mods / _begin_new_game.
func _step_names() -> Array[String]:
	if _mods.is_empty():
		return BASE_STEP_NAMES
	var names: Array[String] = ["Database"]
	names.append_array(BASE_STEP_NAMES)
	return names


## Where "Profile" sits in _step_names() - 1 if the Database step is showing, else 0. Every other
## step index used below is BASE index + this offset.
func _step_offset() -> int:
	return 0 if _mods.is_empty() else 1


## "1 PROFILE  2 PROMOTION  3 START" (or "1 DATABASE  2 PROFILE  ...") - done steps green,
## current gold, later dim.
func _build_step_indicator(active: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var names: Array[String] = _step_names()
	for i in range(names.size()):
		var color: Color = UITheme.TEXT_MUTED
		if i < active:
			color = UITheme.GREEN
		elif i == active:
			color = UITheme.GOLD
		row.add_child(UITheme.badge("%d  %s" % [i + 1, names[i]], color))
	return row


func _field(caption_text: String, control: Control) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.add_child(UITheme.caption(caption_text))
	column.add_child(control)
	return column


func _warn(message: String) -> void:
	if _warning_label != null:
		_warning_label.text = message


# =========================================================================
# STEP 0 - DATABASE (only shown when at least one mod exists - see Importer)
# =========================================================================

func _show_database_step() -> void:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.add_child(UITheme.label(
		"A database is a folder of wrestlers, titles and a promotion someone else made (see user://databases/). A partial one is fine - anything it doesn't cover is generated the normal way.",
		"Dim"
	))

	body.add_child(_build_database_card("", "Generated World", "A brand new world, entirely generated - the usual way to play."))
	for mod_name in _mods:
		var report: Dictionary = Importer.validate(mod_name)
		var bits: Array[String] = ["%s" % UITheme.plural(int(report["wrestler_count"]), "wrestler"), "%s" % UITheme.plural(int(report["title_count"]), "title")]
		if bool(report["has_promotion"]):
			bits.append("a promotion")
		if int(report.get("promotion_count", 0)) > 0:
			bits.append(UITheme.plural(int(report["promotion_count"]), "promotion"))
		if int(report.get("network_count", 0)) > 0:
			bits.append(UITheme.plural(int(report["network_count"]), "TV network"))
		if int(report.get("venue_count", 0)) > 0:
			bits.append(UITheme.plural(int(report["venue_count"]), "venue"))
		if int(report["staff_count"]) > 0:
			bits.append(UITheme.plural(int(report["staff_count"]), "staff member"))
		if int(report["storyline_count"]) > 0:
			bits.append(UITheme.plural(int(report["storyline_count"]), "storyline"))
		if int(report["rival_count"]) > 0:
			bits.append(UITheme.plural(int(report["rival_count"]), "rival"))
		var problems: int = (report["errors"] as Array).size() + (report["warnings"] as Array).size()
		if problems > 0:
			bits.append("%s to check" % UITheme.plural(problems, "note"))
		body.add_child(_build_database_card(mod_name, mod_name, ", ".join(bits)))

	var export_row := HBoxContainer.new()
	export_row.add_theme_constant_override("separation", 14)
	var export_button := Button.new()
	export_button.text = "Export a Template to Start Modding"
	export_button.pressed.connect(_on_export_template)
	export_row.add_child(export_button)
	body.add_child(export_row)

	_set_view(_build_wizard_view(
		0, "Choose a Database", "Play a generated world, or one someone built (or you did).", body,
		"Next: Your Profile", _show_profile_step, _show_menu
	))


func _build_database_card(mod_name: String, title_text: String, subtitle: String) -> Control:
	var card: PanelContainer = UITheme.card("CardSelected" if mod_name == _selected_mod else "Card")
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UITheme.label(title_text, "H3"))
	info.add_child(UITheme.label(subtitle, "Dim"))
	row.add_child(info)

	if mod_name != "":
		var details_button := Button.new()
		details_button.text = "View Details"
		details_button.pressed.connect(_open_import_log.bind(mod_name))
		row.add_child(details_button)

	for child in info.get_children():
		UITheme.ignore_mouse(child)
	card.gui_input.connect(_on_database_card_input.bind(mod_name))
	return card


func _open_import_log(mod_name: String) -> void:
	var popup := ImportLogPopup.new()
	add_child(popup)
	popup.open(mod_name)


func _on_database_card_input(event: InputEvent, mod_name: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_selected_mod = mod_name
		# (Phase 101) A database with its own promotions offers those on the Promotion step instead of the built-in presets.
		_presets = _fresh_presets()
		_selected_preset = _default_preset_index()
		_preset_custom = {"index": -1}
		_show_database_step()


## (Phase 101) A fresh copy of the promotions on offer: the selected database's own (Importer.get_mod_presets), else the built-in presets.
func _fresh_presets() -> Array[Promotion]:
	var from_mod: Array[Promotion] = Importer.get_mod_presets(_selected_mod)
	return from_mod if not from_mod.is_empty() else PromotionPresets.get_presets()


func _presets_from_mod() -> bool:
	return not Importer.get_mod_presets(_selected_mod).is_empty()


func _on_export_template() -> void:
	var path: String = Importer.export_template()
	if path == "":
		UIManager.show_toast("Couldn't write the template.", true)
		return
	UIManager.show_toast("Template written to %s" % path)
	_mods = Importer.list_mods()
	_show_database_step()


# =========================================================================
# STEP 1 - PROFILE
# =========================================================================

func _show_profile_step() -> void:
	_avatar_views.clear()

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 60)
	body.add_child(_build_portrait_column())
	body.add_child(_build_profile_form())

	_set_view(_build_wizard_view(
		0 + _step_offset(), "Your Profile", "Who's the booker? This is you.", body,
		"Next: Choose Promotion", _profile_next, _show_database_step if not _mods.is_empty() else _show_menu
	))


func _build_portrait_column() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	column.custom_minimum_size = Vector2(340, 0)

	_preview_portrait = PortraitView.new()
	_preview_portrait.custom_minimum_size = Vector2(230, 230)
	_preview_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_preview_portrait.show_profile(_profile)
	_preview_portrait.selected = true
	column.add_child(_preview_portrait)

	column.add_child(UITheme.caption("Choose an avatar"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	for i in range(AVATAR_COUNT):
		var avatar := PortraitView.new()
		avatar.custom_minimum_size = Vector2(72, 72)
		avatar.show_preset(i, _profile.gender)
		avatar.clickable = true
		# .bind(i) gives each avatar its own fixed index (a plain closure in a
		# loop would make every avatar report the last one).
		avatar.gui_input.connect(_on_avatar_input.bind(i))
		grid.add_child(avatar)
		_avatar_views.append(avatar)
	column.add_child(grid)

	var upload_button := Button.new()
	upload_button.text = "Upload Your Own Image..."
	upload_button.pressed.connect(_open_portrait_dialog)
	column.add_child(upload_button)
	var upload_note := UITheme.label("Cropped to a square and saved inside your save file.", "Small")
	upload_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	upload_note.custom_minimum_size = Vector2(320, 0)
	column.add_child(upload_note)

	_refresh_avatar_selection()
	return column


func _build_profile_form() -> Control:
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 20)
	form.custom_minimum_size = Vector2(640, 0)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# --- Name ---
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 16)
	_first_edit = LineEdit.new()
	_first_edit.placeholder_text = "First name"
	_first_edit.text = _profile.first_name
	_first_edit.text_changed.connect(func(text: String):
		_profile.first_name = text
		_warn(" ")
	)
	_first_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_last_edit = LineEdit.new()
	_last_edit.placeholder_text = "Last name"
	_last_edit.text = _profile.last_name
	_last_edit.text_changed.connect(func(text: String):
		_profile.last_name = text
		_warn(" ")
	)
	_last_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var first_field: Control = _field("First name", _first_edit)
	first_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var last_field: Control = _field("Last name", _last_edit)
	last_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(first_field)
	name_row.add_child(last_field)
	var random_button := Button.new()
	random_button.text = "Random"
	random_button.size_flags_vertical = Control.SIZE_SHRINK_END
	random_button.pressed.connect(_randomise_name)
	name_row.add_child(random_button)
	form.add_child(name_row)

	# --- Date of birth ---
	var dob_row := HBoxContainer.new()
	dob_row.add_theme_constant_override("separation", 12)
	_day_option = OptionButton.new()
	for day in range(1, GameState.DAYS_PER_MONTH + 1):
		_day_option.add_item(str(day))
	_day_option.select(_profile.birth_day - 1)
	_day_option.item_selected.connect(_on_dob_changed.unbind(1))
	dob_row.add_child(_day_option)
	_month_option = OptionButton.new()
	for month_name in GameState.MONTH_NAMES:
		_month_option.add_item(month_name)
	_month_option.select(_profile.birth_month - 1)
	_month_option.item_selected.connect(_on_dob_changed.unbind(1))
	dob_row.add_child(_month_option)
	_year_spin = SpinBox.new()
	_year_spin.min_value = GameState.EPOCH_YEAR - PlayerProfile.MAX_AGE
	_year_spin.max_value = GameState.EPOCH_YEAR - PlayerProfile.MIN_AGE
	_year_spin.value = _profile.birth_year
	_year_spin.custom_minimum_size = Vector2(150, 0)
	_year_spin.value_changed.connect(_on_dob_changed.unbind(1))
	dob_row.add_child(_year_spin)
	form.add_child(_field("Date of birth", dob_row))

	_age_label = UITheme.label("")
	_age_label.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	form.add_child(_age_label)
	_update_age_label()

	# --- (Phase 98) Gender ---
	form.add_child(_field("Gender", _build_gender_row()))

	# --- Nationality ---
	_nationality_option = OptionButton.new()
	for nationality in PlayerProfile.NATIONALITIES:
		_nationality_option.add_item(nationality)
	var current_index: int = PlayerProfile.NATIONALITIES.find(_profile.nationality)
	_nationality_option.select(maxi(current_index, 0))
	_nationality_option.item_selected.connect(_on_nationality_selected)
	form.add_child(_field("Nationality", _nationality_option))

	# --- (Phase 79) Booking style: "" follows the promotion's house style; it decides which fans take your word at a media scrum ---
	var style_option := OptionButton.new()
	style_option.add_item("Promotion's house style")
	for style_name in PromotionPresets.STYLES:
		style_option.add_item(style_name)
	var style_names: Array = PromotionPresets.STYLES.keys()
	style_option.select(style_names.find(_profile.booking_style) + 1)
	style_option.item_selected.connect(func(index: int): _profile.booking_style = "" if index == 0 else String(style_names[index - 1]))
	style_option.tooltip_text = "Your own taste as a booker. The fans who share it take your word for things when you face the press."
	form.add_child(_field("Booking style", style_option))

	# (Phase 98: the difficulty moved to the Promotion step's pinned options, beside the fog of war.)
	return form


## (Phase 98) The booker's gender: a segmented tab bar (UITheme.tab_bar). Choosing one redraws the avatar grid and the preview as that
## gender's silhouettes.
func _build_gender_row() -> Control:
	var row: HBoxContainer = UITheme.tab_bar(PlayerProfile.GENDERS, _profile.gender, _on_gender_chosen)
	row.name = "GenderRow"
	return row


func _on_gender_chosen(gender: String) -> void:
	_profile.gender = gender
	for i in range(_avatar_views.size()):
		_avatar_views[i].show_preset(i, gender)
	_refresh_avatar_selection()


func _on_dob_changed() -> void:
	_profile.birth_day = _day_option.get_selected() + 1
	_profile.birth_month = _month_option.get_selected() + 1
	_profile.birth_year = int(_year_spin.value)
	_update_age_label()


func _update_age_label() -> void:
	var age: int = _profile.get_age_on(GameState.EPOCH_YEAR, 1, 1)
	_age_label.text = "You'll be %d when the game begins (%s)." % [age, _profile.get_birthday_display()]


func _on_nationality_selected(index: int) -> void:
	_profile.nationality = PlayerProfile.NATIONALITIES[index]


func _randomise_name() -> void:
	var parts: PackedStringArray = NamePool.get_random_full_name().split(" ", false)
	_profile.first_name = parts[0]
	_profile.last_name = parts[parts.size() - 1]
	_first_edit.text = _profile.first_name
	_last_edit.text = _profile.last_name
	_warn(" ")


func _on_avatar_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_profile.set_preset_portrait(index)
		_refresh_avatar_selection()


## Rings the chosen avatar in gold and updates the big preview.
func _refresh_avatar_selection() -> void:
	for i in range(_avatar_views.size()):
		_avatar_views[i].selected = _profile.portrait_kind == "preset" and _profile.portrait_preset == i
	if _preview_portrait != null:
		_preview_portrait.show_profile(_profile)


func _open_portrait_dialog() -> void:
	var dialog := FileDialog.new()
	dialog.use_native_dialog = true   # the operating system's own file picker
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.title = "Choose a profile picture"
	dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp, *.bmp ; Image files"])
	dialog.file_selected.connect(_on_portrait_file_chosen)
	# Tidy the dialog away whether a file was picked or not.
	dialog.file_selected.connect(func(_path: String): dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered_ratio(0.6)


func _on_portrait_file_chosen(path: String) -> void:
	if load_portrait_from_file(path):
		_refresh_avatar_selection()
		_warn(" ")
	else:
		_warn("That file couldn't be read as an image.")


## Reads an image file and makes it the player's portrait. Returns false if
## the file isn't a usable image. (Public so it can be tested without the
## file picker.)
func load_portrait_from_file(path: String) -> bool:
	var image: Image = Image.load_from_file(path)
	if image == null or image.is_empty():
		return false
	_profile.set_custom_portrait(image)
	return true


func _profile_next() -> void:
	_profile.first_name = _profile.first_name.strip_edges()
	_profile.last_name = _profile.last_name.strip_edges()
	if _profile.first_name == "" or _profile.last_name == "":
		_warn("Please enter your first and last name.")
		return
	_show_promotion_step()


# =========================================================================
# STEP 2 - PROMOTION
# =========================================================================

## (Phase 98, reworked from the user's screenshot) A FULL-SCREEN step (the wizard's `wide` frame): PINNED at the top, the mode switch with
## its caption beside it; the MIDDLE takes every pixel left - for an existing promotion, two panes (_rebuild_promotion_body): a compact
## list of presets on the left scrolling inside itself, and the selected one's inspector on the right (its details and "Make it yours");
## PINNED at the bottom, the fog of war and the starting budget. Type is kept to body / small sizes - the hierarchy comes from weight, colour
## and spacing rather than big numbers.
func _show_promotion_step() -> void:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)

	# The two-way choice at the top.
	var toggle_row := HBoxContainer.new()
	toggle_row.add_theme_constant_override("separation", 14)
	var mode_group := ButtonGroup.new()
	var existing_button := Button.new()
	existing_button.text = "Take Over an Existing Promotion"
	existing_button.theme_type_variation = "SegButton"
	existing_button.toggle_mode = true
	existing_button.button_group = mode_group
	existing_button.button_pressed = _promotion_mode == "existing"
	existing_button.pressed.connect(_set_promotion_mode.bind("existing"))
	toggle_row.add_child(existing_button)
	var create_button := Button.new()
	create_button.text = "Create a New Promotion"
	create_button.theme_type_variation = "SegButton"
	create_button.toggle_mode = true
	create_button.button_group = mode_group
	create_button.button_pressed = _promotion_mode == "create"
	create_button.pressed.connect(_set_promotion_mode.bind("create"))
	toggle_row.add_child(create_button)
	_promotion_caption = UITheme.label("", "Dim")
	_promotion_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# It wraps rather than setting the page's minimum width (at a larger interface size one line didn't fit).
	_promotion_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_promotion_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var caption_gap := Control.new()
	caption_gap.custom_minimum_size = Vector2(12, 0)
	toggle_row.add_child(caption_gap)
	toggle_row.add_child(_promotion_caption)
	body.add_child(toggle_row)

	_promotion_body = VBoxContainer.new()
	_promotion_body.add_theme_constant_override("separation", 14)
	UITheme.fill(_promotion_body)
	body.add_child(_promotion_body)

	body.add_child(HSeparator.new())
	body.add_child(_build_game_options())

	_set_view(_build_wizard_view(
		1 + _step_offset(), "Your Promotion", "Take charge of an established name, or build your own from scratch.", body,
		"Next: Review", _promotion_next, _show_profile_step, "PrimaryButton", true
	))
	_rebuild_promotion_body()


## (Phase 98) The pinned options under the promotion: the fog of war (a game-wide rule, chosen once per game - see Scouting.is_fog_active;
## also remembered as the next game's default) and the starting budget (Career.STARTING_BUDGETS - the difficulty until 2026-10-11), side by
## side with what each means underneath.
func _build_game_options() -> Control:
	var row := HBoxContainer.new()
	row.name = "GameOptions"
	row.add_theme_constant_override("separation", 40)
	var fog_box := VBoxContainer.new()
	fog_box.add_theme_constant_override("separation", 4)
	fog_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fog_check := CheckBox.new()
	fog_check.text = "Scouting Fog of War"
	fog_check.tooltip_text = FOG_HINT
	fog_check.button_pressed = _profile.fog_of_war
	# Only as wide as its words, and no focus ring (it drew a full-width gold box after a click).
	fog_check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	fog_check.focus_mode = Control.FOCUS_NONE
	fog_check.toggled.connect(func(pressed: bool):
		_profile.fog_of_war = pressed
		Settings.set_value("fog_of_war", pressed)
	)
	fog_box.add_child(fog_check)
	var fog_hint := UITheme.label(FOG_HINT, "Small")
	fog_hint.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	fog_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	fog_hint.custom_minimum_size = Vector2(560, 0)
	fog_box.add_child(fog_hint)
	row.add_child(fog_box)

	# The starting budget (Career.STARTING_BUDGETS - it replaced the phase-97 difficulty: the rules are the same in every game, and the
	# player makes it easier or harder with the money they start with).
	var budget_box := VBoxContainer.new()
	budget_box.add_theme_constant_override("separation", 4)
	budget_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var budget_row := HBoxContainer.new()
	budget_row.add_theme_constant_override("separation", 12)
	var budget_label := UITheme.label("Starting budget")
	budget_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	budget_row.add_child(budget_label)
	var budget_option := OptionButton.new()
	budget_option.name = "BudgetOption"
	for budget_name in Career.BUDGET_NAMES:
		budget_option.add_item(budget_name)
	budget_option.select(maxi(Career.BUDGET_NAMES.find(_profile.starting_budget), 0))
	budget_row.add_child(budget_option)
	budget_box.add_child(budget_row)
	var budget_blurb := UITheme.label(String(Career.STARTING_BUDGETS[Career.BUDGET_NAMES[budget_option.selected]]["blurb"]), "Small")
	budget_blurb.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	budget_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	budget_blurb.custom_minimum_size = Vector2(560, 0)
	budget_option.item_selected.connect(func(index: int):
		_profile.starting_budget = Career.BUDGET_NAMES[index]
		budget_blurb.text = String(Career.STARTING_BUDGETS[_profile.starting_budget]["blurb"])
	)
	budget_box.add_child(budget_blurb)
	row.add_child(budget_box)

	# (2026-10-11) The world's size: how many unsigned wrestlers the talent market holds (TalentMarket.WORLD_SIZES), like a football
	# manager's database size - with what it costs in speed and save size.
	var world_box := VBoxContainer.new()
	world_box.add_theme_constant_override("separation", 4)
	world_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var world_row := HBoxContainer.new()
	world_row.add_theme_constant_override("separation", 12)
	var world_label := UITheme.label("Talent market")
	world_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	world_row.add_child(world_label)
	var world_option := OptionButton.new()
	world_option.name = "WorldSizeOption"
	for size_name in TalentMarket.WORLD_SIZE_NAMES:
		world_option.add_item("%s (%s)" % [size_name, UITheme.number(int(TalentMarket.WORLD_SIZES[size_name]["total"]))])
	world_option.select(maxi(TalentMarket.WORLD_SIZE_NAMES.find(_profile.talent_market_size), 0))
	world_row.add_child(world_option)
	world_box.add_child(world_row)
	var world_blurb := UITheme.label(String(TalentMarket.WORLD_SIZES[TalentMarket.WORLD_SIZE_NAMES[world_option.selected]]["blurb"]), "Small")
	world_blurb.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	world_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	world_blurb.custom_minimum_size = Vector2(560, 0)
	world_option.item_selected.connect(func(index: int):
		_profile.talent_market_size = TalentMarket.WORLD_SIZE_NAMES[index]
		world_blurb.text = String(TalentMarket.WORLD_SIZES[_profile.talent_market_size]["blurb"])
	)
	world_box.add_child(world_blurb)
	row.add_child(world_box)
	return row


func _set_promotion_mode(mode: String) -> void:
	_promotion_mode = mode
	_warn(" ")
	_rebuild_promotion_body()


## The middle band. For an existing promotion, two panes filling the space: the preset list (left, LIST_RATIO of the width, scrolling
## inside itself when it doesn't fit) and the inspector (right - _rebuild_inspector). For a new one, the create form.
const LIST_RATIO: float = 1.25
const INSPECTOR_RATIO: float = 1.0


func _rebuild_promotion_body() -> void:
	for child in _promotion_body.get_children():
		_promotion_body.remove_child(child)
		child.queue_free()
	_preset_cards.clear()
	_preset_scroll = null
	_customizer_slot = null

	if _promotion_mode == "existing":
		_promotion_caption.text = "Established promotions come with a roster, championships and a reputation to live up to - and you can run one under a new name."
		var panes := HBoxContainer.new()
		panes.add_theme_constant_override("separation", 24)
		UITheme.fill(panes)

		var list_column := VBoxContainer.new()
		list_column.add_theme_constant_override("separation", 10)
		UITheme.fill(list_column)
		list_column.size_flags_stretch_ratio = LIST_RATIO
		list_column.add_child(UITheme.caption("%d promotions" % _presets.size()))
		_preset_scroll = ScrollContainer.new()
		_preset_scroll.name = "PresetScroll"
		_preset_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		UITheme.fill(_preset_scroll)
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 8)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_preset_scroll.add_child(list)
		for i in range(_presets.size()):
			var card: PanelContainer = _build_preset_card(i)
			_preset_cards.append(card)
			list.add_child(card)
		list_column.add_child(_preset_scroll)
		panes.add_child(list_column)

		# The inspector: its details scroll (if they must - a big promotion has many titles); "Make it yours" is pinned at its foot so
		# the name, abbreviation and colour are always in view.
		var inspector: PanelContainer = UITheme.card("CardAlt")
		inspector.name = "PresetInspector"
		UITheme.fill(inspector)
		inspector.size_flags_stretch_ratio = INSPECTOR_RATIO
		var inspector_column := VBoxContainer.new()
		inspector_column.add_theme_constant_override("separation", 14)
		inspector.add_child(inspector_column)
		_customizer_slot = UITheme.scroll_body(inspector_column)
		_customizer_slot.add_theme_constant_override("separation", 14)
		_identity_slot = VBoxContainer.new()
		_identity_slot.add_theme_constant_override("separation", 10)
		inspector_column.add_child(_identity_slot)
		panes.add_child(inspector)
		_promotion_body.add_child(panes)
		_rebuild_inspector()
		# Bring the selected card into view once the list is laid out.
		_scroll_to_selected.call_deferred()
	else:
		_promotion_caption.text = "Start from nothing: your name, your style, your colours."
		_promotion_body.add_child(_build_custom_form())


func _scroll_to_selected() -> void:
	if _preset_scroll != null and is_instance_valid(_preset_scroll) and _selected_preset < _preset_cards.size():
		_preset_scroll.ensure_control_visible(_preset_cards[_selected_preset])


## (Phase 98, reworked) One preset as a compact list row: a small framed monogram, the name (heading font at body size) with its tier
## badge, a one-line description, and three quiet columns on the right - roster, titles, standing - each a small caption over a value
## at body size (no big numbers). Everything else (brands, the full description, reputation, titles) lives in the inspector. The whole
## row is the click target.
const ROW_STAT_WIDTHS: Array[int] = [110, 64, 130]


func _build_preset_card(index: int) -> PanelContainer:
	var promo: Promotion = _presets[index]
	var card: PanelContainer = UITheme.card("CardSelected" if index == _selected_preset else "Card")
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)
	row.add_child(_framed_monogram(promo.abbreviation, promo.accent_color, 52))

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	var title := UITheme.label(promo.promotion_name)
	title.add_theme_font_override("font", UITheme.heading_font())
	name_row.add_child(title)
	name_row.add_child(UITheme.badge(promo.tier, promo.get_tier_color()))
	if not promo.start_brands.is_empty():
		name_row.add_child(UITheme.badge("%d brands" % promo.start_brands.size(), UITheme.TEXT_DIM))
	info.add_child(name_row)
	var description := UITheme.label(promo.description, "Small")
	description.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	description.max_lines_visible = 1
	description.autowrap_mode = TextServer.AUTOWRAP_OFF
	description.clip_text = true
	description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(description)
	row.add_child(info)

	var standing: int = _get_standing(promo)
	var stats: Array = [
		["Roster", _get_roster_range(promo), UITheme.TEXT],
		["Titles", str(promo.starter_titles.size()), UITheme.TEXT],
		["Standing", GameState.get_reputation_tier(standing), UITheme.stat_color(standing)],
	]
	for i in range(stats.size()):
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 2)
		column.custom_minimum_size.x = ROW_STAT_WIDTHS[i]
		column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		column.add_child(UITheme.caption(String(stats[i][0])))
		var value := UITheme.label(String(stats[i][1]))
		value.add_theme_color_override("font_color", stats[i][2])
		column.add_child(value)
		row.add_child(column)

	# Clicking anywhere on the card selects it. The card's contents ignore the
	# mouse so the click reaches the card itself.
	for child in card.get_children():
		UITheme.ignore_mouse(child)
	card.gui_input.connect(_on_preset_card_input.bind(index))
	return card


## A monogram in a thin frame of its own colour (the list rows and the inspector's header).
func _framed_monogram(initials: String, color: Color, side: float) -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG_APP, int(side * 0.28), color, 2, 4, 4))
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_child(UITheme.monogram(initials if initials != "" else "?", color, side))
	return frame


## The average of a preset's three starting reputations (shown as a tier word, never the number).
func _get_standing(promo: Promotion) -> int:
	return int(round((promo.start_fan_reputation + promo.start_tv_reputation + promo.start_venue_reputation) / 3.0))


## "93-107" - the roster a preset can start with (Promotion.get_roster_text without the words, for the narrow columns).
func _get_roster_range(promo: Promotion) -> String:
	var range_for_tier: Array = Promotion.ROSTER_RANGES.get(promo.tier, Promotion.ROSTER_RANGES["National"])
	var low: int = maxi(promo.roster_size - promo.get_roster_variation(), int(range_for_tier[0]))
	var high: int = mini(promo.roster_size + promo.get_roster_variation(), int(range_for_tier[1]))
	return "%d-%d" % [low, high]


## (Phase 98) The selected preset's identity, as the customiser holds it (its own until edited).
func _get_preset_custom() -> Dictionary:
	if int(_preset_custom.get("index", -1)) != _selected_preset:
		var promo: Promotion = _presets[_selected_preset]
		_preset_custom = {"index": _selected_preset, "name": promo.promotion_name, "abbreviation": promo.abbreviation, "color": promo.accent_color}
	return _preset_custom


## (Phase 98, reworked) The INSPECTOR for the selected preset (the right pane, scrolling inside itself if it must): a header (framed
## monogram, name, abbreviation and badges - all following the edits below live), the full description, AT A GLANCE (roster, titles,
## home territory, house style, weekly TV, brands), STARTING REPUTATION (a bar and a tier word each for fans, TV and venues - never the
## number), CHAMPIONSHIPS (renamed live as you edit), and MAKE IT YOURS: the name and abbreviation (LineEdits) and the accent colour
## (a ColorPickerButton - a button showing a colour that opens Godot's colour picker), with Reset back to the preset's own identity.
## Typing only refreshes the header and the titles (_refresh_inspector_identity), so the text box keeps its focus.
func _rebuild_inspector() -> void:
	if _customizer_slot == null:
		return
	for slot in [_customizer_slot, _identity_slot]:
		for child in slot.get_children():
			slot.remove_child(child)
			child.queue_free()
	var promo: Promotion = _presets[_selected_preset]
	var custom: Dictionary = _get_preset_custom()

	# Header.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	_customizer_preview = HBoxContainer.new()
	header.add_child(_customizer_preview)
	var heading := VBoxContainer.new()
	heading.add_theme_constant_override("separation", 6)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_inspector_name = UITheme.label("", "H3")
	_inspector_name.add_theme_font_override("font", UITheme.heading_font())
	heading.add_child(_inspector_name)
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 8)
	badges.add_child(UITheme.badge(promo.tier, promo.get_tier_color()))
	if _selected_preset == _default_preset_index() and not _presets_from_mod():
		badges.add_child(UITheme.badge("Good for a first game", UITheme.GREEN))
	for brand in promo.start_brands:
		badges.add_child(UITheme.badge(String(brand["name"]), brand.get("color", UITheme.TEAL)))
	heading.add_child(badges)
	header.add_child(heading)
	_customizer_slot.add_child(header)
	var description := UITheme.label(promo.description, "Dim")
	description.autowrap_mode = TextServer.AUTOWRAP_WORD
	_customizer_slot.add_child(description)

	# At a glance.
	_customizer_slot.add_child(_inspector_section("At a glance"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	var tv_deals: int = promo.start_tv_deals if promo.start_tv_deals > 0 else (1 if bool(Finances.get_tier(promo.tier)["start_tv"]) else 0)
	var brand_names: Array[String] = []
	for brand in promo.start_brands:
		brand_names.append(String(brand["name"]))
	var facts: Array = [
		["Roster", "%s wrestlers" % _get_roster_range(promo)], ["Championships", str(promo.starter_titles.size())],
		["Home territory", promo.home_region if promo.home_region != "" else "Chosen at start"], ["House style", promo.style],
		["Weekly TV", "None yet" if tv_deals == 0 else ("1 show" if tv_deals == 1 else "%d shows" % tv_deals)],
		["Brands", "One roster" if brand_names.is_empty() else " & ".join(PackedStringArray(brand_names))],
	]
	for fact in facts:
		var key := UITheme.label(String(fact[0]), "Small")
		key.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		key.custom_minimum_size.x = 130
		grid.add_child(key)
		var value := UITheme.label(String(fact[1]))
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(value)
	_customizer_slot.add_child(grid)

	# Starting reputation.
	_customizer_slot.add_child(_inspector_section("Starting reputation"))
	for entry in [["Fans", promo.start_fan_reputation], ["Television", promo.start_tv_reputation], ["Venues", promo.start_venue_reputation]]:
		var rep_row := HBoxContainer.new()
		rep_row.add_theme_constant_override("separation", 14)
		var rep_label := UITheme.label(String(entry[0]), "Small")
		rep_label.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		rep_label.custom_minimum_size.x = 150
		rep_row.add_child(rep_label)
		rep_row.add_child(UITheme.stat_bar(float(entry[1]), 260.0))
		var word := UITheme.label(GameState.get_reputation_tier(int(entry[1])), "Small")
		word.add_theme_color_override("font_color", UITheme.stat_color(int(entry[1])))
		rep_row.add_child(word)
		_customizer_slot.add_child(rep_row)

	# Championships (renamed live).
	_customizer_slot.add_child(_inspector_section("Championships"))
	_inspector_titles = VBoxContainer.new()
	_inspector_titles.add_theme_constant_override("separation", 4)
	_customizer_slot.add_child(_inspector_titles)

	# Make it yours (pinned at the inspector's foot): name, abbreviation, colour and Reset on one row.
	_identity_slot.add_child(_inspector_section("Make it yours"))
	var identity_row := HBoxContainer.new()
	identity_row.add_theme_constant_override("separation", 16)
	var name_edit := LineEdit.new()
	name_edit.name = "PresetName"
	name_edit.text = String(custom["name"])
	name_edit.max_length = 40
	name_edit.text_changed.connect(func(text: String):
		_preset_custom["name"] = text
		_warn(" ")
		_refresh_inspector_identity()
	)
	var name_field: Control = _field("Promotion name", name_edit)
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity_row.add_child(name_field)
	var abbreviation_edit := LineEdit.new()
	abbreviation_edit.name = "PresetAbbreviation"
	abbreviation_edit.text = String(custom["abbreviation"])
	abbreviation_edit.max_length = PromotionPresets.MAX_ABBREVIATION
	abbreviation_edit.custom_minimum_size = Vector2(160, 0)
	abbreviation_edit.text_changed.connect(func(text: String):
		_preset_custom["abbreviation"] = text.to_upper()
		_warn(" ")
		_refresh_inspector_identity()
	)
	identity_row.add_child(_field("Abbreviation", abbreviation_edit))
	var color_button := ColorPickerButton.new()
	color_button.name = "PresetColor"
	color_button.color = custom["color"]
	color_button.edit_alpha = false
	color_button.custom_minimum_size = Vector2(120, 40)
	color_button.color_changed.connect(func(color: Color):
		_preset_custom["color"] = color
		_refresh_inspector_identity()
	)
	identity_row.add_child(_field("Colour", color_button))
	var reset := Button.new()
	reset.text = "Reset"
	reset.tooltip_text = "Back to the promotion's own name, abbreviation and colour."
	reset.size_flags_vertical = Control.SIZE_SHRINK_END
	reset.pressed.connect(func():
		_preset_custom = {"index": -1}
		_rebuild_inspector()
	)
	identity_row.add_child(reset)
	_identity_slot.add_child(identity_row)
	var note := UITheme.label("The championships follow a new name or abbreviation. Everything else - the roster, the tier, the reputation - stays the promotion's.", "Small")
	note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	_identity_slot.add_child(note)
	_refresh_inspector_identity()


## A section heading in the inspector: a small caption with a hairline under it.
func _inspector_section(caption_text: String) -> Control:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 4)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	section.add_child(gap)
	section.add_child(UITheme.caption(caption_text))
	section.add_child(HSeparator.new())
	return section


## The parts of the inspector that follow the edits: the header's monogram and name ("ACW - American Championship Wrestling") and the
## championship names (PromotionPresets.customize on a fresh copy of the preset).
func _refresh_inspector_identity() -> void:
	if _customizer_preview == null or not is_instance_valid(_customizer_preview):
		return
	var custom: Dictionary = _get_preset_custom()
	for child in _customizer_preview.get_children():
		_customizer_preview.remove_child(child)
		child.queue_free()
	var initials: String = String(custom["abbreviation"]).strip_edges().to_upper()
	_customizer_preview.add_child(_framed_monogram(initials, custom["color"], 84))
	var shown_name: String = String(custom["name"]).strip_edges()
	_inspector_name.text = shown_name if shown_name != "" else "(unnamed)"
	for child in _inspector_titles.get_children():
		_inspector_titles.remove_child(child)
		child.queue_free()
	var renamed: Promotion = PromotionPresets.customize(_fresh_presets()[_selected_preset], shown_name, initials, custom["color"])
	for spec in renamed.starter_titles:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var title_name := UITheme.label(String(spec["name"]))
		title_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_name.clip_text = true
		line.add_child(title_name)
		var kind_label := UITheme.label(String(spec.get("brand", spec.get("type", ""))), "Small")
		kind_label.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		line.add_child(kind_label)
		# Room for the inspector's scrollbar, so the right-hand words aren't clipped under it.
		var gutter := Control.new()
		gutter.custom_minimum_size = Vector2(18, 0)
		line.add_child(gutter)
		_inspector_titles.add_child(line)


## The index of PromotionPresets.get_default() in the list (the one marked "Good for a first game").
func _default_preset_index() -> int:
	if _presets_from_mod():
		return 0
	var default_name: String = PromotionPresets.get_default().promotion_name
	for i in range(_presets.size()):
		if _presets[i].promotion_name == default_name:
			return i
	return 0


## (Phase 98) Selecting a card restyles the cards in place (the list keeps its scroll) and rebuilds only the customiser.
func _on_preset_card_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		select_preset(index)


func select_preset(index: int) -> void:
	_selected_preset = index
	for i in range(_preset_cards.size()):
		_preset_cards[i].theme_type_variation = "CardSelected" if i == index else "Card"
	_warn(" ")
	_rebuild_inspector()


func _build_custom_form() -> Control:
	var wrapper := HBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 50)

	# Live logo preview
	var preview_column := VBoxContainer.new()
	preview_column.add_theme_constant_override("separation", 8)
	preview_column.add_child(UITheme.caption("Logo preview"))
	_custom_monogram_slot = HBoxContainer.new()
	preview_column.add_child(_custom_monogram_slot)
	_refresh_custom_monogram()
	wrapper.add_child(preview_column)

	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 18)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "e.g. Thunder City Wrestling"
	name_edit.text = _custom_name
	name_edit.max_length = 40
	name_edit.text_changed.connect(_on_custom_name_changed)
	form.add_child(_field("Promotion name", name_edit))

	var style_option := OptionButton.new()
	var style_names: Array = PromotionPresets.STYLES.keys()
	for style_name in style_names:
		style_option.add_item(style_name)
	style_option.select(maxi(style_names.find(_custom_style), 0))
	var style_note := UITheme.label(PromotionPresets.STYLES[_custom_style]["description"], "Small")
	style_option.item_selected.connect(_on_custom_style_selected.bind(style_names, style_note))
	var style_column := VBoxContainer.new()
	style_column.add_theme_constant_override("separation", 6)
	style_column.add_child(style_option)
	style_column.add_child(style_note)
	form.add_child(_field("Wrestling style", style_column))

	var size_option := OptionButton.new()
	for size in PromotionPresets.CUSTOM_ROSTER_SIZES:
		size_option.add_item("%d wrestlers" % size)
	size_option.select(_custom_size_index)
	size_option.item_selected.connect(func(index: int): _custom_size_index = index)
	form.add_child(_field("Starting roster", size_option))

	var swatch_row := HBoxContainer.new()
	swatch_row.add_theme_constant_override("separation", 12)
	var swatch_group := ButtonGroup.new()
	for i in range(PromotionPresets.CUSTOM_COLORS.size()):
		var color: Color = PromotionPresets.CUSTOM_COLORS[i]
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(56, 56)
		swatch.toggle_mode = true
		swatch.button_group = swatch_group
		swatch.add_theme_stylebox_override("normal", UITheme.box(color, UITheme.RADIUS_CONTROL, UITheme.BORDER, 1))
		swatch.add_theme_stylebox_override("hover", UITheme.box(color.lightened(0.15), UITheme.RADIUS_CONTROL, UITheme.TEXT_DIM, 2))
		swatch.add_theme_stylebox_override("pressed", UITheme.box(color, UITheme.RADIUS_CONTROL, UITheme.TEXT, 4))
		swatch.add_theme_stylebox_override("hover_pressed", UITheme.box(color, UITheme.RADIUS_CONTROL, UITheme.TEXT, 4))
		swatch.button_pressed = i == _custom_color_index
		swatch.pressed.connect(_on_custom_color_chosen.bind(i))
		swatch_row.add_child(swatch)
	form.add_child(_field("Colour", swatch_row))

	var note := UITheme.label(
		"You'll start small: a modest roster, one championship and a low reputation. It's the hardest road - and the most rewarding.",
		"Dim"
	)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(700, 0)
	form.add_child(note)

	wrapper.add_child(form)
	return wrapper


func _on_custom_name_changed(text: String) -> void:
	_custom_name = text
	_warn(" ")
	_refresh_custom_monogram()


func _on_custom_style_selected(index: int, style_names: Array, note_label: Label) -> void:
	_custom_style = style_names[index]
	note_label.text = PromotionPresets.STYLES[_custom_style]["description"]


func _on_custom_color_chosen(index: int) -> void:
	_custom_color_index = index
	_refresh_custom_monogram()


func _refresh_custom_monogram() -> void:
	if _custom_monogram_slot == null:
		return
	for child in _custom_monogram_slot.get_children():
		_custom_monogram_slot.remove_child(child)
		child.queue_free()
	var initials: String = Promotion.make_abbreviation(_custom_name)
	if initials == "":
		initials = "?"
	_custom_monogram_slot.add_child(UITheme.monogram(
		initials, PromotionPresets.CUSTOM_COLORS[_custom_color_index], 120
	))


## The promotion the wizard currently describes.
func _get_chosen_promotion() -> Promotion:
	if _promotion_mode == "create":
		return PromotionPresets.create_custom(
			_custom_name, _custom_style,
			PromotionPresets.CUSTOM_ROSTER_SIZES[_custom_size_index],
			PromotionPresets.CUSTOM_COLORS[_custom_color_index]
		)
	# (Phase 98) A fresh copy of the preset (the wizard's list stays untouched), under the customiser's name, abbreviation and colour -
	# its starter titles renamed to match (PromotionPresets.customize).
	var promo: Promotion = _fresh_presets()[_selected_preset]
	var custom: Dictionary = _get_preset_custom()
	return PromotionPresets.customize(promo, String(custom["name"]), String(custom["abbreviation"]), custom["color"])


func _promotion_next() -> void:
	if _promotion_mode == "create" and _custom_name.strip_edges().length() < 3:
		_warn("Give your promotion a name (at least 3 characters).")
		return
	if _promotion_mode == "existing":
		var custom: Dictionary = _get_preset_custom()
		var problem: String = PromotionPresets.check_customization(String(custom["name"]), String(custom["abbreviation"]))
		if problem != "":
			_warn(problem)
			return
	_show_confirm_step()


# =========================================================================
# STEP 3 - CONFIRM
# =========================================================================

func _show_confirm_step() -> void:
	var promo: Promotion = _get_chosen_promotion()

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 30)

	# --- You ---
	var you_card: PanelContainer = UITheme.card("CardAlt")
	you_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var you := HBoxContainer.new()
	you.add_theme_constant_override("separation", 26)
	you_card.add_child(you)
	var portrait := PortraitView.new()
	portrait.custom_minimum_size = Vector2(150, 150)
	portrait.show_profile(_profile)
	portrait.selected = true
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	you.add_child(portrait)
	var you_info := VBoxContainer.new()
	you_info.add_theme_constant_override("separation", 6)
	you_info.add_child(UITheme.caption("Booker"))
	you_info.add_child(UITheme.label(_profile.get_full_name(), "H1"))
	you_info.add_child(UITheme.kv("Age", str(_profile.get_age_on(GameState.EPOCH_YEAR, 1, 1))))
	you_info.add_child(UITheme.kv("Born", _profile.get_birthday_display()))
	you_info.add_child(UITheme.kv("Gender", _profile.gender))
	you_info.add_child(UITheme.kv("Nationality", _profile.nationality))
	you_info.add_child(UITheme.kv("Scouting", "Fog of War" if _profile.fog_of_war else "Full information"))
	you_info.add_child(UITheme.kv("Starting budget", _profile.starting_budget))
	you_info.add_child(UITheme.kv("Talent market", "%s (%s)" % [_profile.talent_market_size, UITheme.number(int(TalentMarket.WORLD_SIZES.get(_profile.talent_market_size, TalentMarket.WORLD_SIZES["Regular"])["total"]))]))
	you.add_child(you_info)
	body.add_child(you_card)

	# --- Your promotion ---
	var promo_card: PanelContainer = UITheme.card("CardAlt")
	promo_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var promo_row := HBoxContainer.new()
	promo_row.add_theme_constant_override("separation", 26)
	promo_card.add_child(promo_row)
	promo_row.add_child(UITheme.monogram(promo.abbreviation, promo.accent_color, 130))
	var promo_info := VBoxContainer.new()
	promo_info.add_theme_constant_override("separation", 6)
	promo_info.add_child(UITheme.caption("Promotion"))
	promo_info.add_child(UITheme.label(promo.promotion_name, "H1"))
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 10)
	badges.add_child(UITheme.badge(promo.tier, promo.get_tier_color()))
	if promo.is_custom:
		badges.add_child(UITheme.badge("Created by you", UITheme.PURPLE))
	promo_info.add_child(badges)
	var standing: int = int(round((promo.start_fan_reputation + promo.start_tv_reputation + promo.start_venue_reputation) / 3.0))
	promo_info.add_child(UITheme.kv("Roster", promo.get_roster_text()))
	promo_info.add_child(UITheme.kv("Championships", str(promo.starter_titles.size())))
	promo_info.add_child(UITheme.kv("Standing", GameState.get_reputation_tier(standing), UITheme.stat_color(standing)))
	promo_row.add_child(promo_info)
	body.add_child(promo_card)

	var wrapper := VBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 20)
	wrapper.add_child(body)
	var replace_note := "Your current game will be replaced." if GameState.game_active else "Your first show is up to you - schedule one from the Events page and start booking."
	wrapper.add_child(UITheme.label(replace_note, "Dim"))

	_set_view(_build_wizard_view(
		2 + _step_offset(), "Ready to Go?", "Check everything looks right.", wrapper,
		"Start Game", _confirm_start, _show_promotion_step, "BigPrimary"
	))


func _confirm_start() -> void:
	if GameState.game_active:
		_open_replace_game_popup()
	else:
		_start_game()


func _start_game() -> void:
	var promo: Promotion = _get_chosen_promotion()
	GameState.start_new_game(_profile, promo, _selected_mod)
	UIManager.show_toast("Welcome to %s, %s" % [promo.promotion_name, _profile.first_name])


## "This replaces your current game" - shown when starting a new game
## while another is still running.
func _open_replace_game_popup() -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.custom_minimum_size = Vector2(420, 0)
	popup.add_child(vbox)

	vbox.add_child(UITheme.label("Start a New Game?", "H2"))
	var message := UITheme.label(
		"This replaces your current game with a brand new one. Anything you haven't saved will be lost."
	)
	message.custom_minimum_size = Vector2(400, 0)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	vbox.add_child(message)

	var confirm_button := Button.new()
	confirm_button.text = "Start New Game"
	UITheme.make_danger(confirm_button)
	confirm_button.pressed.connect(func():
		popup.hide()
		popup.queue_free()
		_start_game()
	)
	vbox.add_child(confirm_button)

	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(func():
		popup.hide()
		popup.queue_free()
	)
	vbox.add_child(cancel_button)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)
