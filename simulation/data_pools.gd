extends RefCounted
class_name DataPools

## EXTERNAL DATA POOLS (phase 83) - pure logic, no UI. The content the generators draw from - regional name banks, nicknames, move names
## and the gimmick catalogue - lives in JSON files under res://data/pools/ (POOL_FILES), not in code:
##   names_anglo.json / names_latino.json / names_japanese.json / names_german.json - {"first_names", "female_first_names", "last_names"}
##   nicknames.json - {"flavors": {flavor: [nickname, ...]}, "ring_name_words": {flavor: {"adjectives", "nouns"}}}
##   moves.json     - {"finishers": {move type: [name, ...]}, "signatures": {move type: [name, ...]}}
##   gimmicks.json  - {"gimmicks": {name: {"blurb", "side", "needs", "flavor", optional age / weight / nationality rules}}}
## A MOD (Importer, user://databases/<Mod>/) can ship its own copy of any of them: while that mod is ACTIVE (set_mod - a new game with it,
## or a save whose Promotion.data_mod names it), its file replaces the default one, file by file. Anything missing, unreadable or of the
## wrong shape falls back - the mod's file to the default, the default to the classes' own built-in lists (NamePool, Gimmicks) - so a bad
## file never stops a game starting; what went wrong is kept in `problems` (and printed once as a warning).
## NamePool and Gimmicks pull from here through their ensure_loaded(); set_mod makes them reload.

const POOL_DIR: String = "res://data/pools/"
const POOL_FILES: Array[String] = [
	"names_anglo.json", "names_latino.json", "names_japanese.json", "names_german.json", "nicknames.json", "moves.json", "gimmicks.json",
]
## Which names file each NamePool bank reads.
const NAME_FILES: Dictionary = {
	"anglo": "names_anglo.json", "latino": "names_latino.json", "japanese": "names_japanese.json", "german": "names_german.json",
}

static var _mod: String = ""
## Bumped every time the active mod changes, so the pools' ensure_loaded() knows to reload.
static var generation: int = 1
## path -> parsed data (null when the file is missing or unreadable), so each file is read once.
static var _cache: Dictionary = {}
## "file: what was wrong" lines from this session's loads.
static var problems: Array[String] = []


## The mod whose pool files are in use ("" = the defaults only).
static func get_mod() -> String:
	return _mod


## Switches the active mod (a new game with a database, or a loaded save that was started with one): the pools reload from its files.
static func set_mod(mod_name: String) -> void:
	if mod_name == _mod:
		return
	_mod = mod_name
	_cache.clear()
	generation += 1


## Whether the active mod ships its own copy of `file_name`.
static func mod_has(file_name: String) -> bool:
	return _mod != "" and FileAccess.file_exists("%s%s/%s" % [Importer.DB_DIR, _mod, file_name])


## The parsed contents of a pool file: the active mod's copy if it has a usable one, else the default; null if neither can be read.
## A file must hold a JSON object ({...}).
static func read(file_name: String) -> Variant:
	if _mod != "":
		var modded: Variant = _load("%s%s/%s" % [Importer.DB_DIR, _mod, file_name])
		if modded != null:
			return modded
	return _load(POOL_DIR + file_name)


static func _load(path: String) -> Variant:
	if _cache.has(path):
		return _cache[path]
	var data: Variant = null
	if FileAccess.file_exists(path):
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null:
			_problem(path, "can't be opened")
		else:
			var json := JSON.new()
			if json.parse(file.get_as_text()) != OK:
				_problem(path, "JSON error on line %d: %s" % [json.get_error_line(), json.get_error_message()])
			elif not (json.data is Dictionary):
				_problem(path, "expected a JSON object ({...})")
			else:
				data = json.data
	_cache[path] = data
	return data


## `outcome`: what happens instead (the default: the file falls back).
static func _problem(path: String, text: String, outcome: String = "using the built-in data instead") -> void:
	var line: String = "%s: %s - %s." % [path, text, outcome]
	if not problems.has(line):
		problems.append(line)
		push_warning(line)


## A list of non-empty strings at `key` of a pool file ([] if it isn't there - the caller falls back).
static func get_string_list(file_name: String, key: String) -> Array[String]:
	var data: Variant = read(file_name)
	if data == null:
		return []
	return to_string_list((data as Dictionary).get(key, []))


static func to_string_list(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for entry in value:
			if entry is String and String(entry).strip_edges() != "" and not result.has(String(entry).strip_edges()):
				result.append(String(entry).strip_edges())
	return result


## A Dictionary at `key` of a pool file ({} if it isn't there).
static func get_section(file_name: String, key: String) -> Dictionary:
	var data: Variant = read(file_name)
	if data == null:
		return {}
	var section: Variant = (data as Dictionary).get(key, {})
	return section if section is Dictionary else {}


## The move pools from moves.json: {"finishers": {type: [names]}, "signatures": {type: [names]}}. Also reads a mod's older flat format
## ({type: [names]}, the phase 29 moves.json) as both. Unknown move types are dropped.
static func get_move_pools() -> Dictionary:
	var data: Variant = read("moves.json")
	var pools: Dictionary = {"finishers": {}, "signatures": {}}
	if data == null:
		return pools
	var dict: Dictionary = data
	if dict.has("finishers") or dict.has("signatures"):
		for key in ["finishers", "signatures"]:
			pools[key] = _typed_moves(dict.get(key, {}))
	else:
		var flat: Dictionary = _typed_moves(dict)
		pools["finishers"] = flat
		pools["signatures"] = flat
	return pools


static func _typed_moves(value: Variant) -> Dictionary:
	var result: Dictionary = {}
	if not (value is Dictionary):
		return result
	for move_type in value:
		if WrestlingMove.MOVE_TYPES.has(String(move_type)):
			var names: Array[String] = to_string_list(value[move_type])
			if not names.is_empty():
				result[String(move_type)] = names
	return result
