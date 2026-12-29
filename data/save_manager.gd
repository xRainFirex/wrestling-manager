extends RefCounted
class_name SaveManager

## Reads and writes save files. Static functions only - no state, no UI.
## Saves live in Godot's per-user data folder ("user://"), which on Windows
## is %APPDATA%\Godot\app_userdata\Wrestling Manager\saves\.
##
## A "slot" is just a name: QUICK_SLOT, or "slot_1" .. "slot_5". Each slot is
## one file, <slot>.res - Godot's compressed binary resource format (since 2026-10-11; a two-year Global game was an 8 MB text
## <slot>.tres before, and loading took over a second). A slot still holding an older .tres loads from it, and the next save to that
## slot replaces it with a .res.

const SAVE_DIR: String = "user://saves/"
const SAVE_EXTENSION: String = ".res"
const OLD_EXTENSION: String = ".tres"
const QUICK_SLOT: String = "quicksave"
const AUTOSAVE_SLOT: String = "autosave"
const MANUAL_SLOT_COUNT: int = 5


## The manual slot names, in order: ["slot_1", ..., "slot_5"].
static func get_manual_slots() -> Array[String]:
	var slots: Array[String] = []
	for i in range(1, MANUAL_SLOT_COUNT + 1):
		slots.append("slot_%d" % i)
	return slots


## Human-friendly name for a slot: "Quick Save" or "Slot 3".
static func get_slot_label(slot: String) -> String:
	if slot == QUICK_SLOT:
		return "Quick Save"
	if slot == AUTOSAVE_SLOT:
		return "Autosave"
	return "Slot %s" % slot.trim_prefix("slot_")


## The slot's save file: its .res, or an older .tres if that is all it has.
static func get_slot_path(slot: String) -> String:
	var path: String = SAVE_DIR + slot + SAVE_EXTENSION
	if not FileAccess.file_exists(path) and FileAccess.file_exists(SAVE_DIR + slot + OLD_EXTENSION):
		return SAVE_DIR + slot + OLD_EXTENSION
	return path


static func has_save(slot: String) -> bool:
	return FileAccess.file_exists(get_slot_path(slot))


## True if any slot (including quick save) has a save file.
static func has_any_save() -> bool:
	if has_save(QUICK_SLOT) or has_save(AUTOSAVE_SLOT):
		return true
	for slot in get_manual_slots():
		if has_save(slot):
			return true
	return false


## Writes the current game to a slot. Returns OK, or an Error code.
## Writes to a temporary file first and then swaps it in, so a crash halfway
## through saving can't destroy the previous save in that slot.
static func save_to_slot(slot: String) -> Error:
	var dir_error: Error = DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	if dir_error != OK:
		return dir_error

	var temp_path: String = SAVE_DIR + slot + ".tmp" + SAVE_EXTENSION
	var save_error: Error = ResourceSaver.save(GameState.create_save(), temp_path, ResourceSaver.FLAG_COMPRESS)
	if save_error != OK:
		return save_error

	var rename_error: Error = DirAccess.rename_absolute(temp_path, SAVE_DIR + slot + SAVE_EXTENSION)
	# The slot's older text save (if any) is now out of date: remove it so the slot has one file.
	if rename_error == OK and FileAccess.file_exists(SAVE_DIR + slot + OLD_EXTENSION):
		DirAccess.remove_absolute(SAVE_DIR + slot + OLD_EXTENSION)
	return rename_error


## The slot holding the most recently made save ("" if there are none) - what
## the start screen's Continue button loads.
static func get_latest_slot() -> String:
	var latest_slot: String = ""
	var latest_time: String = ""
	var slots: Array[String] = [QUICK_SLOT, AUTOSAVE_SLOT]
	slots.append_array(get_manual_slots())
	for slot in slots:
		var save: SaveGame = peek_slot(slot)
		# saved_at is "2026-09-20T14:32:10", which sorts correctly as plain text.
		if save != null and save.saved_at > latest_time:
			latest_time = save.saved_at
			latest_slot = slot
	return latest_slot


## Reads a slot's save file WITHOUT applying it - used by the slot picker to
## show what's in each slot. Returns null if the slot is empty, unreadable,
## or from a different version of the game (old saves are not migrated).
static func peek_slot(slot: String) -> SaveGame:
	if not has_save(slot):
		return null
	# CACHE_MODE_IGNORE: always re-read the file from disk. Without it Godot
	# could hand back an old copy of a file it loaded earlier this session.
	var loaded: Resource = ResourceLoader.load(
		get_slot_path(slot), "", ResourceLoader.CACHE_MODE_IGNORE
	)
	var save := loaded as SaveGame
	if save == null or save.save_version != SaveGame.CURRENT_VERSION:
		return null
	return save


## Loads a slot into the running game. Returns true on success; on failure
## the current game is left untouched.
static func load_from_slot(slot: String) -> bool:
	var save: SaveGame = peek_slot(slot)
	if save == null:
		return false
	GameState.load_from_save(save)
	return true
