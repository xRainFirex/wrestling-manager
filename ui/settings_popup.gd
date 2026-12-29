extends PopupPanel
class_name SettingsPopup

## The Settings window (the top bar's gear button, or hamburger menu -> Settings): the display mode (windowed or fullscreen -
## phase 59), interface size, autosave and the keybindings. Each change is applied and saved straight away (see the Settings
## logic class). Built in code like every popup.
##
## Usage:
##   var popup := SettingsPopup.new()
##   add_child(popup)
##   popup.open()
##
## (Phase 73) A WIDE window (WIDTH) with three tabs (UITheme.tab_bar - TABS) over a body of fixed height (BODY_HEIGHT), so switching tabs
## never resizes the window: General & Display (display mode, interface size, saving), Gameplay & Booking (audibles, the women's
## division) and Keybindings. Each group is a compact card - a caption, then label / control rows in two aligned columns (_card, _row),
## then a dim note.
##
## (Phase 65) KEYBINDINGS: one button per shortcut (Settings.HOTKEY_ACTIONS) showing its key; click it and press a key to rebind it
## (Settings.set_hotkey - Escape cancels). The key press is caught on the button's own gui_input and accepted there, so Space or
## Enter rebinds rather than pressing the button again.

const WIDTH: int = 820
const BODY_HEIGHT: int = 500
const LABEL_WIDTH: int = 210
const TAB_GENERAL: String = "General & Display"
const TAB_GAMEPLAY: String = "Gameplay & Booking"
const TAB_KEYS: String = "Keybindings"
## (Phase 97) Audio: a volume slider (0-100%) and a mute box per bus (SoundManager.BUSES), applied as they move, and a test sound.
const TAB_AUDIO: String = "Audio"
const TABS: Array[String] = [TAB_GENERAL, TAB_AUDIO, TAB_GAMEPLAY, TAB_KEYS]
const AUDIO_LABELS: Dictionary = {"Master": "Master volume", "Music": "Music volume", "SFX": "Sound effects volume", "Crowd": "Crowd atmosphere"}
const SLIDER_WIDTH: int = 320

var _key_buttons: Dictionary = {}   # action -> its button
var _listening: String = ""         # the action waiting for a key ("" = none)
var _key_note: Label = null
var _tab: String = TAB_GENERAL
var _tab_body: VBoxContainer = null


func open() -> void:
	exclusive = true
	popup_hide.connect(queue_free)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(body)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	var heading := UITheme.label("Settings", "H1")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	body.add_child(header)
	# Folder tabs (UITheme.folder_tabs) joined to one panel. The tab's cards sit in a fixed-height scroll area inside it, so a tab with more in
	# it (Gameplay & Booking) scrolls instead of resizing the window.
	var folder: Dictionary = UITheme.folder_tabs(TABS, _tab, _on_tab_chosen, false)
	body.add_child(folder["root"])
	var tab_scroll := ScrollContainer.new()
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.custom_minimum_size = Vector2(0, BODY_HEIGHT)
	_tab_body = VBoxContainer.new()
	_tab_body.add_theme_constant_override("separation", 14)
	_tab_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_scroll.add_child(_tab_body)
	(folder["body"] as VBoxContainer).add_child(tab_scroll)
	_show_tab()

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	var close_button := Button.new()
	close_button.text = "Done"
	close_button.custom_minimum_size = Vector2(180, 0)
	UITheme.make_primary(close_button)
	close_button.pressed.connect(hide)
	footer.add_child(close_button)
	body.add_child(footer)

	await get_tree().process_frame
	var fit: Vector2 = body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	_listening = ""
	_show_tab()


func _show_tab() -> void:
	for child in _tab_body.get_children():
		_tab_body.remove_child(child)
		child.queue_free()
	_key_buttons.clear()
	_key_note = null
	match _tab:
		TAB_GAMEPLAY:
			_build_gameplay_tab()
		TAB_KEYS:
			_build_keys_tab()
		TAB_AUDIO:
			_build_audio_tab()
		_:
			_build_general_tab()


# --- General & Display -----------------------------------------------------------------------------

func _build_general_tab() -> void:
	var display: Dictionary = _card("Display")
	var mode_option := OptionButton.new()
	for display_mode in Settings.DISPLAY_MODES:
		mode_option.add_item(display_mode)
	mode_option.select(maxi(Settings.DISPLAY_MODES.find(String(Settings.get_value("display_mode"))), 0))
	mode_option.item_selected.connect(func(index): Settings.set_value("display_mode", Settings.DISPLAY_MODES[index]))
	_row(display, "Display mode", mode_option)
	var scale_option := OptionButton.new()
	for scale in Settings.UI_SCALES:
		scale_option.add_item("%d%%" % int(round(scale * 100.0)))
	var current_scale: float = float(Settings.get_value("ui_scale"))
	for i in range(Settings.UI_SCALES.size()):
		if is_equal_approx(Settings.UI_SCALES[i], current_scale):
			scale_option.select(i)
	scale_option.item_selected.connect(func(index): Settings.set_value("ui_scale", Settings.UI_SCALES[index]))
	_row(display, "Interface size", scale_option)
	# (After phase 103) The colour theme - the interface is rebuilt in it straight away (UIManager.theme_changed), keeping your page.
	var theme_option := OptionButton.new()
	var theme_names: Array = UITheme.THEMES.keys()
	for theme_name in theme_names:
		theme_option.add_item(String(theme_name))
	theme_option.select(maxi(theme_names.find(String(Settings.get_value("theme"))), 0))
	theme_option.item_selected.connect(func(index):
		Settings.set_value("theme", String(theme_names[index]))
		UIManager.theme_changed.emit()
	)
	_row(display, "Theme", theme_option)
	_note(display, "Fullscreen uses your desktop's resolution and stretches the layout to fill any screen shape. The colour-blind safe theme shows good and bad as blue and orange instead of green and red. Interface size scales everything, text included.")

	# (After phase 89) Top bar (the default) or the original sidebar - switched straight away.
	var navigation: Dictionary = _card("Navigation")
	var nav_option := OptionButton.new()
	for nav_style in Settings.NAV_STYLES:
		nav_option.add_item(nav_style)
	nav_option.select(maxi(Settings.NAV_STYLES.find(String(Settings.get_value("nav_style"))), 0))
	nav_option.item_selected.connect(func(index):
		Settings.set_value("nav_style", Settings.NAV_STYLES[index])
		UIManager.navigation_style_changed.emit()
	)
	_row(navigation, "Menus", nav_option)
	_note(navigation, "Top bar: Home, Inbox, Events and a drop-down for each group along the top, leaving the page its full width. Sidebar: every screen listed down the left.")

	var saving: Dictionary = _card("Saving")
	var autosave := CheckButton.new()
	autosave.text = "On" if bool(Settings.get_value("autosave")) else "Off"
	autosave.button_pressed = bool(Settings.get_value("autosave"))
	autosave.toggled.connect(func(pressed):
		Settings.set_value("autosave", pressed)
		autosave.text = "On" if pressed else "Off"
	)
	_row(saving, "Autosave", autosave)
	var interval_option := OptionButton.new()
	for interval in Settings.AUTOSAVE_INTERVALS:
		interval_option.add_item(interval)
	interval_option.select(Settings.AUTOSAVE_INTERVALS.find(str(Settings.get_value("autosave_interval"))))
	interval_option.item_selected.connect(func(index): Settings.set_value("autosave_interval", Settings.AUTOSAVE_INTERVALS[index]))
	_row(saving, "Autosave every", interval_option)
	_note(saving, "Autosaves go to their own slot (\"Autosave\" in the Load Game list), so they never overwrite your own saves.")


# --- Audio (phase 97) -------------------------------------------------------------------------------------

func _build_audio_tab() -> void:
	var audio: Dictionary = _card("Audio")
	for bus_name in SoundManager.BUSES:
		var key: String = String(SoundManager.BUS_KEYS[bus_name])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var slider := HSlider.new()
		slider.name = "Volume%s" % bus_name
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 1
		slider.value = float(Settings.get_value("volume_" + key))
		slider.custom_minimum_size = Vector2(SLIDER_WIDTH, 0)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var percent := UITheme.label("%d%%" % int(slider.value))
		percent.custom_minimum_size = Vector2(64, 0)
		slider.value_changed.connect(func(value: float):
			percent.text = "%d%%" % int(value)
			Settings.set_value("volume_" + key, int(value))
		)
		row.add_child(slider)
		row.add_child(percent)
		var mute := CheckBox.new()
		mute.name = "Mute%s" % bus_name
		mute.text = "Mute"
		mute.button_pressed = bool(Settings.get_value("mute_" + key))
		mute.toggled.connect(func(pressed: bool): Settings.set_value("mute_" + key, pressed))
		row.add_child(mute)
		_row(audio, String(AUDIO_LABELS[bus_name]), row)
	var test := Button.new()
	test.text = "Play Test Sound"
	test.pressed.connect(SoundManager.play_test)
	_row(audio, "Check the levels", test)
	_note(audio, "Every sound is made by the game itself: button clicks, the bell as each match starts, and the crowd after a show - louder the hotter it was (flat, warm, hot or electric). There is no music yet; its slider is ready for it." + ("" if SoundManager.is_available() else " No audio device was found, so nothing will play."))


# --- Gameplay & Booking --------------------------------------------------------------------------------

func _build_gameplay_tab() -> void:
	# The game's starting budget (chosen when it was started - PlayerProfile.starting_budget; it replaced the phase-97 difficulty) and the
	# "are you sure?" checks.
	var gameplay: Dictionary = _card("Gameplay")
	var budget: String = Career.get_starting_budget() if GameState.game_active else "No game in progress"
	_row(gameplay, "Starting budget", UITheme.label(budget, "H3"))
	if GameState.game_active:
		_note(gameplay, String(Career.STARTING_BUDGETS[budget]["blurb"]) + " (Chosen when the game was started.)")
		var world: String = TalentMarket.get_size_name()
		_row(gameplay, "Talent market", UITheme.label("%s (%s)" % [world, UITheme.number(int(TalentMarket.WORLD_SIZES[world]["total"]))], "H3"))
		_note(gameplay, String(TalentMarket.WORLD_SIZES[world]["blurb"]) + " (Chosen when the game was started.)")
	for entry in [["confirm_injured_booking", "Confirm when booking injured / compromised workers"],
			["confirm_card_warnings", "Confirm when running a show with card warnings"],
			["confirm_release", "Confirm before releasing talent"]]:
		var check := CheckBox.new()
		check.name = String(entry[0])
		check.text = String(entry[1])
		check.button_pressed = bool(Settings.get_value(String(entry[0])))
		check.toggled.connect(func(pressed: bool): Settings.set_value(String(entry[0]), pressed))
		(gameplay["column"] as VBoxContainer).add_child(check)

	var booking: Dictionary = _card("Booking")
	var audibles := CheckButton.new()
	audibles.text = "On" if bool(Settings.get_value("audibles")) else "Off"
	audibles.button_pressed = bool(Settings.get_value("audibles"))
	audibles.toggled.connect(func(pressed):
		Settings.set_value("audibles", pressed)
		audibles.text = "On" if pressed else "Off"
	)
	_row(booking, "Matches can go off script", audibles)
	_note(booking, "Now and then an injury, a botch or a miscommunication changes a finish on the night - title matches included. Tired, shaky workers and a poor referee make it likelier. Book a match with \"Protect the finish\" to stop the winner being overturned.")

	var womens_card: Dictionary = _card("Women's division")
	var womens := CheckButton.new()
	womens.text = "On" if bool(Settings.get_value("womens_division")) else "Off"
	womens.button_pressed = bool(Settings.get_value("womens_division"))
	womens.toggled.connect(func(pressed):
		Settings.set_value("womens_division", pressed)
		womens.text = "On" if pressed else "Off"
	)
	_row(womens_card, "Include women wrestlers", womens)
	_note(womens_card, "Applies to new games and to every new wrestler who turns up (free agents, prospects). Wrestlers already in your game stay as they are. Whether men and women work matches together is set on the Titles screen (Divisions).")

	var backstage: Dictionary = _card("Backstage")
	_row(backstage, "Backstage incidents", _setting_toggle("discipline_incidents"))
	_note(backstage, "A booked wrestler can no-show, an aggressive worker can be caught working someone over, and enemies can come to blows backstage - each one a decision for you. Off, none of that happens at random.")

	# The fog of war: the default for new games is a Setting; the running game's own choice lives on your profile (Scouting.is_fog_active).
	var scouting: Dictionary = _card("Scouting")
	_row(scouting, "Fog of war for new games", _setting_toggle("fog_of_war"))
	if GameState.game_active and GameState.player != null:
		var current := CheckButton.new()
		current.text = "On" if GameState.player.fog_of_war else "Off"
		current.button_pressed = GameState.player.fog_of_war
		current.toggled.connect(func(pressed):
			GameState.player.fog_of_war = pressed
			current.text = "On" if pressed else "Off"
		)
		_row(scouting, "Fog of war in this game", current)
	_note(scouting, "With the fog on, the ratings of wrestlers you haven't signed are hidden or shown as a rough band until your scouts (or a tryout) find out more. Turning it off in a running game reveals everything; turning it back on hides whatever your scouts don't know yet.")


## An On / Off switch for a boolean Setting, saved as soon as it is flipped.
func _setting_toggle(key: String) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = "On" if bool(Settings.get_value(key)) else "Off"
	toggle.button_pressed = bool(Settings.get_value(key))
	toggle.toggled.connect(func(pressed):
		Settings.set_value(key, pressed)
		toggle.text = "On" if pressed else "Off"
	)
	return toggle


# --- Keybindings (phase 65: the rebindable shortcuts; F5 / F9 stay fixed) -------------------------------

func _build_keys_tab() -> void:
	var keys: Dictionary = _card("Shortcuts")
	for action in Settings.HOTKEY_ACTIONS:
		var key_button := Button.new()
		key_button.custom_minimum_size = Vector2(200, 0)
		key_button.tooltip_text = "Click, then press the new key (Escape cancels)."
		key_button.pressed.connect(_on_rebind_pressed.bind(action, key_button))
		key_button.gui_input.connect(_on_rebind_input.bind(action, key_button))
		_key_buttons[action] = key_button
		_row(keys, String(Settings.HOTKEY_LABELS[action]), key_button)
	_row(keys, "Quick save", UITheme.label("F5  (fixed)", "Dim"))
	_row(keys, "Quick load", UITheme.label("F9  (fixed)", "Dim"))
	_refresh_key_buttons()
	_key_note = _note(keys, "A key already in use swaps with the one you're changing. Shortcuts work anywhere in the game except inside a text box or an open window.")
	var reset_keys := Button.new()
	reset_keys.text = "Reset shortcuts to default"
	reset_keys.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset_keys.pressed.connect(func():
		Settings.reset_hotkeys()
		_listening = ""
		_refresh_key_buttons()
	)
	(keys["column"] as VBoxContainer).add_child(reset_keys)


# --- Card helpers ---------------------------------------------------------------------------------------

## A compact settings card: a caption, then a two-column grid of rows (see _row), then notes. Returns {"column", "grid"}.
func _card(caption: String) -> Dictionary:
	var card: PanelContainer = UITheme.card("CardAlt")
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	column.add_child(UITheme.caption(caption))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	_tab_body.add_child(card)
	return {"column": column, "grid": grid}


## One setting: its name (dim, a fixed-width left column) and its control.
func _row(card: Dictionary, label_text: String, control: Control) -> void:
	var name_label := UITheme.label(label_text, "Dim")
	name_label.custom_minimum_size = Vector2(LABEL_WIDTH, 0)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	(card["grid"] as GridContainer).add_child(name_label)
	control.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	(card["grid"] as GridContainer).add_child(control)


## A dim explanatory line under a card's rows.
func _note(card: Dictionary, text: String) -> Label:
	var note := UITheme.label(text, "Small")
	note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(WIDTH - 60, 0)
	(card["column"] as VBoxContainer).add_child(note)
	return note


func _refresh_key_buttons() -> void:
	for action in _key_buttons:
		(_key_buttons[action] as Button).text = "Press a key..." if action == _listening else Settings.describe_key(Settings.get_hotkey(action))


func _on_rebind_pressed(action: String, button: Button) -> void:
	_listening = action
	_refresh_key_buttons()
	button.grab_focus()


## While a button is listening, the next key press is its new key (Escape cancels). Accepting the event stops it doing anything else.
func _on_rebind_input(event: InputEvent, action: String, button: Button) -> void:
	if _listening != action or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	button.accept_event()
	_listening = ""
	if event.keycode != KEY_ESCAPE:
		var problem: String = Settings.set_hotkey(action, event.keycode)
		if problem != "" and _key_note != null:
			_key_note.text = problem
			_key_note.add_theme_color_override("font_color", UITheme.ORANGE)
	_refresh_key_buttons()
