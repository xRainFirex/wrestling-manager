extends RefCounted
class_name Settings

## The player's preferences (not part of a save - they belong to the computer, not
## the game). Stored in user://settings.cfg with Godot's ConfigFile. Pure logic:
## the Settings popup edits them, MainLayout applies them at start-up.
##
## - display_mode (phase 59): one of DISPLAY_MODES - "Windowed" or "Fullscreen" (the desktop's own resolution; the canvas widens or
##   heightens to fill a screen that isn't 16:9). The old "Fullscreen 2560x1440 (2K)" mode was removed; a settings file with it loads as
##   Fullscreen.
## - fullscreen: kept in step with display_mode (true for either fullscreen mode) for anything that still reads it; an old settings file
##   with only `fullscreen` becomes "Fullscreen".
## - ui_scale: scale of the whole interface (0.85 to 1.3).
## - autosave: save the game automatically (to its own "Autosave" slot).
## - autosave_interval: "Weekly" or "Monthly".
## - audibles: matches can go off script (an injury, a botch, a miscommunication changes the planned finish - see Audibles). Title
##   matches are NOT exempt. Off means every finish goes exactly as booked; each match can also be booked with "Protect the finish".
## - womens_division: new games (and the new wrestlers who appear) include women. Off = an all-male world. Headless test runs default to off.
## - discipline_incidents: a booked wrestler can no-show, an aggressive worker can be caught working someone over, and enemies can come to blows
##   backstage (see Discipline). Off means none of that happens at random - matches only fail to run for the usual reasons. Headless test runs default off.
## - fog_of_war: the default for a new game's "Scouting Fog of War" (the game's own choice is PlayerProfile.fog_of_war - see Scouting.is_fog_active).
##   On, unsigned talent's ratings and attributes are hidden or banded until scouted. Headless test runs default off.
## - nav_style (after phase 89): how the screens are reached - NAV_TOP_BAR (the default: Home, Inbox and Events plus a drop-down per group
##   in the top bar, and your name's menu for profile / save / load / quit) or NAV_SIDEBAR (the original left-hand list). MainLayout
##   switches between them at once (UIManager.navigation_style_changed).
## - confirm_sim: (reserved) nothing needs confirming yet.
## - (Phase 97) AUDIO: volume_master / volume_music / volume_sfx / volume_crowd (0-100, linear - SoundManager turns them into decibels with
##   linear_to_db) and mute_master / mute_music / mute_sfx / mute_crowd, one per bus (SoundManager.BUSES). SoundManager.apply_volumes reads
##   them at start-up and whenever the Settings popup changes one.
## - (Phase 97) CONFIRMATIONS: confirm_injured_booking (ask before a match with an injured or worn-out worker goes on the card),
##   confirm_card_warnings (ask before running a show that still has Card Warnings) and confirm_release (the release window - on by
##   default; off releases at once).
## - (After phase 103) theme: the colour theme, a key of UITheme.THEMES ("Dark", "Dark (colour-blind safe)"). MainLayout applies it
##   (UITheme.apply_palette) before it builds the interface, and rebuilds the interface when the Settings popup changes it
##   (UIManager.theme_changed).
## - (Phase 99) fa_saved_views: the Free Agency screen's saved filter setups, [{"name", "filters": Dictionary}] - the player's, kept
##   across games.
## - hotkeys (phase 65): the player's rebound global shortcuts, {action: keycode} - only the ones changed from HOTKEY_DEFAULTS (F1 Inbox,
##   F2 Roster, F3 Events, F4 Storylines, Space Sim / Go to Show). MainLayout reads get_hotkey; the Settings popup rebinds with
##   set_hotkey (a key already used by another action swaps with it; F5 / F9 and Escape are reserved).

const PATH: String = "user://settings.cfg"
const SECTION: String = "game"

const DEFAULTS: Dictionary = {
	"display_mode": "Windowed",
	"fullscreen": false,
	"ui_scale": 1.0,
	"autosave": true,
	"autosave_interval": "Monthly",
	"audibles": true,
	"womens_division": true,
	"discipline_incidents": true,
	"fog_of_war": true,
	"hotkeys": {},
	"nav_style": "Top bar",
	"volume_master": 80, "volume_music": 60, "volume_sfx": 70, "volume_crowd": 60,
	"mute_master": false, "mute_music": false, "mute_sfx": false, "mute_crowd": false,
	"confirm_injured_booking": true,
	"confirm_card_warnings": false,
	"confirm_release": true,
	"fa_saved_views": [],
	"theme": "Dark",
}
const NAV_TOP_BAR: String = "Top bar"
const NAV_SIDEBAR: String = "Sidebar"
const NAV_STYLES: Array[String] = [NAV_TOP_BAR, NAV_SIDEBAR]
## Phase 65 - the global shortcuts, in the order the Settings popup lists them: action -> default key, and what each does.
const HOTKEY_ACTIONS: Array[String] = ["inbox", "roster", "events", "storylines", "sim"]
const HOTKEY_DEFAULTS: Dictionary = {"inbox": KEY_F1, "roster": KEY_F2, "events": KEY_F3, "storylines": KEY_F4, "sim": KEY_SPACE}
const HOTKEY_LABELS: Dictionary = {
	"inbox": "Open the Inbox", "roster": "Open the Roster", "events": "Open Events", "storylines": "Open Storylines",
	"sim": "Sim to next day / Go to show",
}
## Keys that can't be bound (quick save, quick load, closing a window).
const RESERVED_KEYS: Array[int] = [KEY_F5, KEY_F9, KEY_ESCAPE]
const UI_SCALES: Array[float] = [0.85, 1.0, 1.15, 1.3]
const WINDOWED: String = "Windowed"
const FULLSCREEN: String = "Fullscreen"
## The old locked-2560x1440 mode (removed - a settings file that still has it becomes plain Fullscreen).
const FULLSCREEN_2K: String = "Fullscreen 2560x1440 (2K)"
const DISPLAY_MODES: Array[String] = [WINDOWED, FULLSCREEN]
## The game's base canvas (project.godot's viewport size).
const BASE_SIZE: Vector2i = Vector2i(2560, 1440)
const AUTOSAVE_INTERVALS: Array[String] = ["Weekly", "Monthly"]

static var _values: Dictionary = {}
static var _loaded: bool = false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_values = DEFAULTS.duplicate()
	# A headless run (the automated tests) has no player, so it must never autosave
	# over a real save. (A saved setting still wins below.)
	# Nor should it have matches go off script at random: tests that want audibles switch them on with override_for_tests.
	if DisplayServer.get_name() == "headless":
		_values["autosave"] = false
		_values["audibles"] = false
		_values["discipline_incidents"] = false
		# ...and rosters are all men unless a test asks for women (the older tests book any two wrestlers together).
		_values["womens_division"] = false
		# ...and every rating is known exactly unless a test switches the fog on.
		_values["fog_of_war"] = false
		# (Phase 97) ...and nothing stops a scripted run to ask for confirmation.
		_values["confirm_injured_booking"] = false
		_values["confirm_card_warnings"] = false
		_values["confirm_release"] = false
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		for key in DEFAULTS:
			if config.has_section_key(SECTION, key):
				_values[key] = config.get_value(SECTION, key, DEFAULTS[key])
		# A settings file from before display modes: its fullscreen switch picks the mode.
		if not config.has_section_key(SECTION, "display_mode") and bool(_values["fullscreen"]):
			_values["display_mode"] = FULLSCREEN
	if String(_values["display_mode"]) == FULLSCREEN_2K:
		_values["display_mode"] = FULLSCREEN
	if not DISPLAY_MODES.has(String(_values["display_mode"])):
		_values["display_mode"] = WINDOWED
	if not NAV_STYLES.has(String(_values["nav_style"])):
		_values["nav_style"] = NAV_TOP_BAR
	if not UITheme.THEMES.has(String(_values["theme"])):
		_values["theme"] = UITheme.THEME_DARK


static func get_value(key: String) -> Variant:
	_ensure_loaded()
	return _values.get(key, DEFAULTS.get(key))


## Changes a setting, saves the file and applies it.
static func set_value(key: String, value: Variant) -> void:
	_ensure_loaded()
	_values[key] = value
	# The old fullscreen switch and the display mode stay in step.
	if key == "display_mode":
		_values["fullscreen"] = String(value) != WINDOWED
	elif key == "fullscreen":
		_values["display_mode"] = FULLSCREEN if bool(value) else WINDOWED
	var config := ConfigFile.new()
	for k in _values:
		config.set_value(SECTION, k, _values[k])
	config.save(PATH)
	apply()
	# (Phase 97) A volume or mute change is heard at once.
	if key.begins_with("volume_") or key.begins_with("mute_"):
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		var sound: Node = tree.root.get_node_or_null("SoundManager") if tree != null else null
		if sound != null:
			sound.apply_volumes()


## Puts the window and interface into the state the settings ask for.
static func apply() -> void:
	_ensure_loaded()
	var display_mode: String = String(_values["display_mode"])
	# Headless runs (tests) have no window to change.
	if DisplayServer.get_name() != "headless":
		var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_WINDOWED if display_mode == WINDOWED else DisplayServer.WINDOW_MODE_FULLSCREEN
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		# The canvas: always the 2560x1440 base; "expand" lets it grow to fill a non-16:9 screen. The interface size multiplies on top.
		tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		tree.root.content_scale_size = BASE_SIZE
		tree.root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		tree.root.content_scale_factor = float(_values["ui_scale"])


## The key bound to a shortcut `action` (a Key keycode): the player's choice, else the default.
static func get_hotkey(action: String) -> int:
	var bound: Dictionary = get_value("hotkeys")
	return int(bound.get(action, HOTKEY_DEFAULTS.get(action, KEY_NONE)))


## The action bound to `keycode`, or "".
static func get_hotkey_action(keycode: int) -> String:
	for action in HOTKEY_ACTIONS:
		if get_hotkey(action) == keycode:
			return action
	return ""


## Binds `keycode` to `action`. A key another action already uses swaps with it. Returns "" or why not (a reserved key).
static func set_hotkey(action: String, keycode: int) -> String:
	if not HOTKEY_DEFAULTS.has(action):
		return "Unknown shortcut."
	if RESERVED_KEYS.has(keycode) or keycode == KEY_NONE:
		return "%s is reserved." % describe_key(keycode)
	var bound: Dictionary = (get_value("hotkeys") as Dictionary).duplicate()
	var other: String = get_hotkey_action(keycode)
	if other != "" and other != action:
		bound[other] = get_hotkey(action)
	bound[action] = keycode
	set_value("hotkeys", bound)
	return ""


## Every shortcut back to its default key.
static func reset_hotkeys() -> void:
	set_value("hotkeys", {})


## "F1", "Space"... for a keycode.
static func describe_key(keycode: int) -> String:
	return OS.get_keycode_string(keycode) if keycode != KEY_NONE else "-"


## Should the game autosave right now? `weekly` is true on a Monday and
## `monthly` on the 1st (see GameState.advance_day).
static func should_autosave(weekly: bool, monthly: bool) -> bool:
	if not bool(get_value("autosave")):
		return false
	return monthly if get_value("autosave_interval") == "Monthly" else weekly


## Test helper: change a setting for this run only (nothing is written to disk).
static func override_for_tests(key: String, value: Variant) -> void:
	_ensure_loaded()
	_values[key] = value


## Test helper: forget what was loaded and go back to the defaults.
static func reset_for_tests() -> void:
	_values = DEFAULTS.duplicate()
	_loaded = true
