extends RefCounted
class_name Importer

## THE MODDING FRAMEWORK - pure logic, no UI. A MOD is a folder of JSON files under
## `user://databases/<Mod>/`:
##   - promotion.json (optional, one object): the promotion itself.
##   - titles.json (optional, an array): championships.
##   - wrestlers.json (optional, an array): the roster.
##   - staff.json (optional, an array): backstage staff, position-mapped onto the tier's
##     already-hired crew exactly like wrestlers.json (a staff member's ROLE is fixed by the
##     tier's starting line-up and can never be overridden - only who they are).
##   - storylines.json (optional, an array): active storylines to start the game with, applied
##     right after titles exist (so a Title Chase can name a real champion) and before anything
##     else touches GameState.storylines. Each entry is checked with the same
##     Storylines.check_can_start() the UI itself uses, and simply skipped if it fails.
##   - rivals.json (optional, an array): overrides for the 5 rival promotions, applied AT
##     CONSTRUCTION (threaded into Rivals.create_rivals/make_rival) rather than renamed after the
##     fact - Rival.employer is baked into every recruited wrestler the moment they're made, so
##     renaming a Rival object afterwards would orphan its whole roster.
##   - moves.json (optional, an object): a named pool of finisher/signature move names by type,
##     that a wrestlers.json entry's "finisher"/"signature_moves" fields can reference by name.
##     (Phase 83) Also the generator's move pool: {"finishers": {type: [names]}, "signatures": {...}} (the flat shape still works).
##   - names_anglo/latino/japanese/german.json, nicknames.json, gimmicks.json (optional, phase 83): the mod's own copies of the generator
##     pools in res://data/pools/ (see DataPools) - they replace the defaults while the mod is active (gimmicks.json merges); checked by
##     _validate_pool_files.
##   - venues.json (optional, an array - phase 60): named venues (real ones, if a modder likes) added to Market's catalogue: name, region,
##     capacity, hire_per_seat, prestige, styles. Stored on the new game's Promotion.custom_venues (build_venues); a venue with the name of
##     a built-in one replaces it.
## A mod can supply as little or as much as it likes - PARTIAL WORLDS ARE FINE. Anything a mod
## doesn't cover (a whole file missing, or a field left out of one entry) is filled in the normal
## way (WrestlerGenerator, TitleGenerator, PromotionPresets), so a mod can be as small as "just
## reskin the champion's name and picture" or as big as a whole roster.
##
## - VALIDATE first (validate()): reads the files, checks them, and reports errors (the file is
##   unusable as written) and warnings (a bad entry is skipped and generated content fills the
##   gap instead) - each with a file name and a BEST-EFFORT line number (exact for a JSON syntax
##   error; for a semantic one - a bad value in an otherwise valid file - it's the line the
##   offending text was first found on, or -1 if that couldn't be pinned down).
## - APPLY at New Game time: GameState.start_new_game(player, promotion, mod_name) calls
##   apply_wrestler_overrides() and build_titles() at exactly the point the roster/titles would
##   otherwise be generated, so every other new-game system (families, relationships, factions,
##   gimmicks) is built against the FINAL, mod-blended roster from the start - nothing is renamed
##   or replaced after the fact.
## - TEMPLATE: export_template() writes an annotated skeleton (a few example entries, and a
##   "_comment" key on each explaining the fields) so a modder has something to copy and edit.

const DB_DIR: String = "user://databases/"
## Attributes a wrestlers.json entry's "styles" can override - a deliberately small, approachable
## set (not all 30+ of Wrestler's stats).
const ALLOWED_ATTRIBUTES: Array[String] = [
	"brawling", "technical", "submission", "high_flying", "hardcore", "powerhouse",
	"charisma", "mic_skills", "star_power", "strength", "resilience", "popularity",
]
const VALID_GENDERS: Array[String] = ["Male", "Female"]
const VALID_DISPOSITIONS: Array[String] = ["Face", "Heel", "Tweener"]
const VALID_DIVISIONS: Array[String] = ["Men's", "Women's", "Open"]
const MIN_AGE: int = 18
const MAX_AGE: int = 65


# --- Finding mods ---------------------------------------------------------------------------

## Every folder under user://databases/, name only (each is a potential mod).
static func list_mods() -> Array[String]:
	var found: Array[String] = []
	for dir_name in DirAccess.get_directories_at(DB_DIR):
		found.append(dir_name)
	return found


static func _mod_dir(mod_name: String) -> String:
	return "%s%s/" % [DB_DIR, mod_name]


## Reads a mod's file as raw text, or "" if it doesn't have one.
static func _read_text(mod_name: String, file_name: String) -> String:
	var path: String = _mod_dir(mod_name) + file_name
	if not FileAccess.file_exists(path):
		return ""
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	return file.get_as_text() if file != null else ""


## Best-effort: the 1-based line `needle` first appears on in `text`, or -1 if it can't be found.
static func _find_line(text: String, needle: String) -> int:
	var index: int = text.find(needle)
	if index < 0:
		return -1
	return text.substr(0, index).count("\n") + 1


# --- Validation ------------------------------------------------------------------------------

## Reads and checks every file a mod has. Returns {"errors": [{"file","line","message"}, ...],
## "warnings": [...] (same shape), "wrestler_count", "title_count", "has_promotion": bool} -
## an error means that FILE is unusable as written (skipped entirely, generated content fills the
## gap); a warning means one ENTRY (or one field of it) was skipped, the rest of the file still
## applies.
static func validate(mod_name: String) -> Dictionary:
	var errors: Array[Dictionary] = []
	var warnings: Array[Dictionary] = []
	var wrestler_count: int = 0
	var title_count: int = 0
	var has_promotion: bool = false
	var staff_count: int = 0
	var storyline_count: int = 0
	var rival_count: int = 0
	var move_count: int = 0
	var venue_count: int = 0
	# (Phase 83) The mod's own pool files count while it is checked (its gimmicks.json can add the gimmicks its wrestlers.json uses), so
	# it is made the active mod for the duration - and the previous one put back at the end.
	var previous_mod: String = DataPools.get_mod()
	DataPools.set_mod(mod_name)
	var pool_files: Array[String] = _validate_pool_files(mod_name, errors, warnings)

	var promo_text: String = _read_text(mod_name, "promotion.json")
	if promo_text != "":
		var promo_result: Dictionary = _parse(promo_text, "promotion.json")
		if promo_result["ok"]:
			has_promotion = true
			_validate_promotion(promo_result["data"], promo_text, warnings)
		else:
			errors.append(promo_result["error"])

	var titles_text: String = _read_text(mod_name, "titles.json")
	var title_names: Array[String] = []
	if titles_text != "":
		var titles_result: Dictionary = _parse(titles_text, "titles.json")
		if titles_result["ok"] and titles_result["data"] is Array:
			for entry in titles_result["data"]:
				if entry is Dictionary and String(entry.get("name", "")).strip_edges() != "":
					title_names.append(String(entry["name"]).strip_edges())
			title_count = _validate_titles(titles_result["data"], titles_text, warnings)
		elif titles_result["ok"]:
			errors.append({"file": "titles.json", "line": 1, "message": "Expected a list of titles (a JSON array)."})
		else:
			errors.append(titles_result["error"])

	var move_pool_text: String = _read_text(mod_name, "moves.json")
	if move_pool_text != "":
		var moves_result: Dictionary = _parse(move_pool_text, "moves.json")
		if moves_result["ok"] and moves_result["data"] is Dictionary:
			move_count = _validate_moves(moves_result["data"], move_pool_text, warnings)
		elif moves_result["ok"]:
			errors.append({"file": "moves.json", "line": 1, "message": "Expected an object of move type -> list of names."})
		else:
			errors.append(moves_result["error"])

	var wrestlers_text: String = _read_text(mod_name, "wrestlers.json")
	if wrestlers_text != "":
		var wrestlers_result: Dictionary = _parse(wrestlers_text, "wrestlers.json")
		if wrestlers_result["ok"] and wrestlers_result["data"] is Array:
			wrestler_count = _validate_wrestlers(wrestlers_result["data"], wrestlers_text, title_names, warnings, mod_name)
		elif wrestlers_result["ok"]:
			errors.append({"file": "wrestlers.json", "line": 1, "message": "Expected a list of wrestlers (a JSON array)."})
		else:
			errors.append(wrestlers_result["error"])

	var staff_text: String = _read_text(mod_name, "staff.json")
	if staff_text != "":
		var staff_result: Dictionary = _parse(staff_text, "staff.json")
		if staff_result["ok"] and staff_result["data"] is Array:
			staff_count = _validate_staff(staff_result["data"], staff_text, warnings)
		elif staff_result["ok"]:
			errors.append({"file": "staff.json", "line": 1, "message": "Expected a list of staff (a JSON array)."})
		else:
			errors.append(staff_result["error"])

	var storylines_text: String = _read_text(mod_name, "storylines.json")
	if storylines_text != "":
		var storylines_result: Dictionary = _parse(storylines_text, "storylines.json")
		if storylines_result["ok"] and storylines_result["data"] is Array:
			var known_titles: Array[String] = title_names.duplicate()
			for spec in TitleGenerator.DEFAULT_SPECS:
				known_titles.append(String(spec["name"]))
			storyline_count = _validate_storylines(storylines_result["data"], storylines_text, known_titles, warnings)
		elif storylines_result["ok"]:
			errors.append({"file": "storylines.json", "line": 1, "message": "Expected a list of storylines (a JSON array)."})
		else:
			errors.append(storylines_result["error"])

	var rivals_text: String = _read_text(mod_name, "rivals.json")
	if rivals_text != "":
		var rivals_result: Dictionary = _parse(rivals_text, "rivals.json")
		if rivals_result["ok"] and rivals_result["data"] is Array:
			rival_count = _validate_rivals(rivals_result["data"], rivals_text, warnings, mod_name)
		elif rivals_result["ok"]:
			errors.append({"file": "rivals.json", "line": 1, "message": "Expected a list of rivals (a JSON array)."})
		else:
			errors.append(rivals_result["error"])

	var venues_text: String = _read_text(mod_name, "venues.json")
	if venues_text != "":
		var venues_result: Dictionary = _parse(venues_text, "venues.json")
		if venues_result["ok"] and venues_result["data"] is Array:
			venue_count = _validate_venues(venues_result["data"], venues_text, warnings).size()
		elif venues_result["ok"]:
			errors.append({"file": "venues.json", "line": 1, "message": "Expected a list of venues (a JSON array)."})
		else:
			errors.append(venues_result["error"])

	# (Phase 101) A world of promotions, and its TV networks.
	var promotion_count: int = 0
	var promotions_text: String = _read_text(mod_name, "promotions.json")
	if promotions_text != "":
		var promotions_result: Dictionary = _parse(promotions_text, "promotions.json")
		if promotions_result["ok"] and promotions_result["data"] is Array:
			promotion_count = _validate_promotions(promotions_result["data"], promotions_text, warnings)
			if promotion_count > 0 and rivals_text != "":
				warnings.append({"file": "rivals.json", "line": 1, "message": "promotions.json makes the rivals in this database, so rivals.json isn't used."})
		elif promotions_result["ok"]:
			errors.append({"file": "promotions.json", "line": 1, "message": "Expected a list of promotions (a JSON array)."})
		else:
			errors.append(promotions_result["error"])
	var network_count: int = 0
	var networks_text: String = _read_text(mod_name, "tv_networks.json")
	if networks_text != "":
		var networks_result: Dictionary = _parse(networks_text, "tv_networks.json")
		if networks_result["ok"] and networks_result["data"] is Array:
			network_count = build_networks(mod_name).size()
			if network_count == 0:
				warnings.append({"file": "tv_networks.json", "line": 1, "message": "No network names - the game's own networks are used."})
		elif networks_result["ok"]:
			errors.append({"file": "tv_networks.json", "line": 1, "message": "Expected a list of network names (a JSON array)."})
		else:
			errors.append(networks_result["error"])

	DataPools.set_mod(previous_mod)
	return {
		"errors": errors, "warnings": warnings, "wrestler_count": wrestler_count, "title_count": title_count, "has_promotion": has_promotion,
		"staff_count": staff_count, "storyline_count": storyline_count, "rival_count": rival_count, "move_count": move_count,
		"venue_count": venue_count, "pool_files": pool_files, "promotion_count": promotion_count, "network_count": network_count,
	}


## (Phase 83) Checks the mod's copies of the generator pools (DataPools.POOL_FILES other than moves.json, which validate() checks with the
## roster's move pool): each must be a JSON object; a names file needs at least one of its three lists, nicknames.json "flavors" and / or
## "ring_name_words", gimmicks.json a "gimmicks" object whose entries pass Gimmicks._valid_entry. Returns the files it will use.
static func _validate_pool_files(mod_name: String, errors: Array[Dictionary], warnings: Array[Dictionary]) -> Array[String]:
	var used: Array[String] = []
	for file_name in DataPools.POOL_FILES:
		var text: String = _read_text(mod_name, file_name)
		if text == "":
			continue
		if file_name == "moves.json":
			used.append(file_name)     # (checked with the roster's move pool in validate)
			continue
		var result: Dictionary = _parse(text, file_name)
		if not result["ok"]:
			errors.append(result["error"])
			continue
		if not (result["data"] is Dictionary):
			errors.append({"file": file_name, "line": 1, "message": "Expected one JSON object ({...}). The game's own %s is used instead." % file_name})
			continue
		var data: Dictionary = result["data"]
		if file_name.begins_with("names_"):
			var lists: int = 0
			for key in ["first_names", "female_first_names", "last_names"]:
				if data.has(key) and DataPools.to_string_list(data[key]).is_empty():
					warnings.append({"file": file_name, "line": _find_line(text, key), "message": "\"%s\" should be a list of names - the game's own list is used." % key})
				elif data.has(key):
					lists += 1
			if lists == 0:
				warnings.append({"file": file_name, "line": 1, "message": "No first_names, female_first_names or last_names list - nothing from this file is used."})
				continue
		elif file_name == "nicknames.json":
			if not (data.get("flavors", null) is Dictionary) and not (data.get("ring_name_words", null) is Dictionary):
				warnings.append({"file": file_name, "line": 1, "message": "Expected \"flavors\" (flavor -> list of nicknames) and / or \"ring_name_words\"."})
				continue
			for flavor in data.get("flavors", {}):
				if not Gimmicks.FLAVORS.has(String(flavor)):
					warnings.append({"file": file_name, "line": _find_line(text, String(flavor)), "message": "Unknown flavor \"%s\" (one of %s) - its nicknames are only used for random picks." % [flavor, Gimmicks.FLAVORS]})
		elif file_name == "gimmicks.json":
			if not (data.get("gimmicks", null) is Dictionary):
				warnings.append({"file": file_name, "line": 1, "message": "Expected a \"gimmicks\" object (name -> entry)."})
				continue
			for gimmick_name in data["gimmicks"]:
				var problem: String = Gimmicks._valid_entry(data["gimmicks"][gimmick_name])
				if problem != "":
					warnings.append({"file": file_name, "line": _find_line(text, String(gimmick_name)), "message": "Gimmick \"%s\" %s - skipped." % [gimmick_name, problem]})
		used.append(file_name)
	return used


## {"ok": true, "data": Variant} or {"ok": false, "error": {"file","line","message"}}.
static func _parse(text: String, file_name: String) -> Dictionary:
	var json := JSON.new()
	var err: Error = json.parse(text)
	if err != OK:
		return {"ok": false, "error": {"file": file_name, "line": json.get_error_line(), "message": json.get_error_message()}}
	return {"ok": true, "data": json.data}


static func _validate_promotion(data: Variant, raw: String, warnings: Array[Dictionary]) -> void:
	if not (data is Dictionary):
		warnings.append({"file": "promotion.json", "line": 1, "message": "Expected an object - ignored."})
		return
	var d: Dictionary = data
	if d.has("tier") and not Promotion.TIERS.has(String(d["tier"])):
		warnings.append({"file": "promotion.json", "line": _find_line(raw, String(d["tier"])), "message": "Unknown tier \"%s\" - one of %s. Using the default." % [d["tier"], Promotion.TIERS]})
	if d.has("style") and not PromotionPresets.STYLES.has(String(d["style"])):
		warnings.append({"file": "promotion.json", "line": _find_line(raw, String(d["style"])), "message": "Unknown style \"%s\". Using the default." % d["style"]})
	if d.has("accent_color") and not Color.html_is_valid(String(d["accent_color"])):
		warnings.append({"file": "promotion.json", "line": _find_line(raw, String(d["accent_color"])), "message": "\"%s\" isn't a colour (try a hex code like \"#e63946\"). Using the default." % d["accent_color"]})


## Returns how many entries were usable (had at least a name).
static func _validate_titles(list: Array, raw: String, warnings: Array[Dictionary]) -> int:
	var seen: Dictionary = {}
	var usable: int = 0
	for i in range(list.size()):
		var entry: Variant = list[i]
		if not (entry is Dictionary):
			warnings.append({"file": "titles.json", "line": -1, "message": "Entry %d isn't an object - skipped." % (i + 1)})
			continue
		var d: Dictionary = entry
		var name_text: String = String(d.get("name", "")).strip_edges()
		if name_text == "":
			warnings.append({"file": "titles.json", "line": -1, "message": "Entry %d has no name - skipped." % (i + 1)})
			continue
		var line: int = _find_line(raw, name_text)
		if seen.has(name_text):
			warnings.append({"file": "titles.json", "line": line, "message": "\"%s\" appears more than once - only the first is used." % name_text})
			continue
		seen[name_text] = true
		usable += 1
		if d.has("division") and not VALID_DIVISIONS.has(String(d["division"])):
			warnings.append({"file": "titles.json", "line": line, "message": "\"%s\": unknown division \"%s\" - one of %s. Using Men's." % [name_text, d["division"], VALID_DIVISIONS]})
		if d.has("prestige") and (not _is_number(d["prestige"]) or int(d["prestige"]) < 0 or int(d["prestige"]) > 100):
			warnings.append({"file": "titles.json", "line": line, "message": "\"%s\": prestige should be 0-100. Using the default." % name_text})
	return usable


## Returns how many entries were usable (had at least a name).
static func _validate_wrestlers(list: Array, raw: String, title_names: Array[String], warnings: Array[Dictionary], mod_name: String) -> int:
	var seen: Dictionary = {}
	var usable: int = 0
	var known_titles: Array[String] = title_names.duplicate()
	for spec in TitleGenerator.DEFAULT_SPECS:
		known_titles.append(String(spec["name"]))
	for i in range(list.size()):
		var entry: Variant = list[i]
		if not (entry is Dictionary):
			warnings.append({"file": "wrestlers.json", "line": -1, "message": "Entry %d isn't an object - skipped." % (i + 1)})
			continue
		var d: Dictionary = entry
		var name_text: String = String(d.get("name", "")).strip_edges()
		if name_text == "":
			warnings.append({"file": "wrestlers.json", "line": -1, "message": "Entry %d has no name - skipped." % (i + 1)})
			continue
		var line: int = _find_line(raw, name_text)
		if seen.has(name_text):
			warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\" appears more than once - only the first is used." % name_text})
			continue
		seen[name_text] = true
		usable += 1
		if d.has("gender") and not VALID_GENDERS.has(String(d["gender"])):
			warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\": unknown gender \"%s\" - Male or Female. Generated instead." % [name_text, d["gender"]]})
		if d.has("nationality") and not NamePool.nationalities.has(String(d["nationality"])):
			warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\": unknown nationality \"%s\". Generated instead." % [name_text, d["nationality"]]})
		if d.has("disposition") and not VALID_DISPOSITIONS.has(String(d["disposition"])):
			warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\": unknown disposition \"%s\" - Face, Heel or Tweener. Generated instead." % [name_text, d["disposition"]]})
		if d.has("gimmick") and not Gimmicks.has_gimmick(String(d["gimmick"])):
			warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\": unknown gimmick \"%s\". Generated instead." % [name_text, d["gimmick"]]})
		if d.has("age") and (not _is_number(d["age"]) or int(d["age"]) < MIN_AGE or int(d["age"]) > MAX_AGE):
			warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\": age should be %d-%d. Generated instead." % [name_text, MIN_AGE, MAX_AGE]})
		if d.has("styles"):
			if d["styles"] is Dictionary:
				for key in (d["styles"] as Dictionary):
					if not ALLOWED_ATTRIBUTES.has(String(key)):
						warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\": \"%s\" isn't an attribute that can be set (try one of %s)." % [name_text, key, ALLOWED_ATTRIBUTES]})
					elif not _is_number((d["styles"] as Dictionary)[key]):
						warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\": %s should be a number 0-100." % [name_text, key]})
			else:
				warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\": \"styles\" should be an object of attribute -> number." % name_text})
		if d.has("champion_of") and not known_titles.has(String(d["champion_of"])):
			warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\": \"%s\" isn't a title in this database - ignored." % [name_text, d["champion_of"]]})
		if d.has("portrait"):
			var portrait_file: String = String(d["portrait"]).strip_edges()
			if portrait_file == "":
				warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\": empty portrait filename - ignored." % name_text})
			elif not FileAccess.file_exists(_mod_dir(mod_name) + portrait_file):
				warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\": portrait file \"%s\" wasn't found in the mod folder - ignored." % [name_text, portrait_file]})
		if d.has("finisher"):
			_validate_move_entry(d["finisher"], "wrestlers.json", name_text, "finisher", line, warnings)
		if d.has("signature_moves"):
			if d["signature_moves"] is Array:
				for move_entry in (d["signature_moves"] as Array):
					_validate_move_entry(move_entry, "wrestlers.json", name_text, "signature move", line, warnings)
			else:
				warnings.append({"file": "wrestlers.json", "line": line, "message": "\"%s\": \"signature_moves\" should be a list." % name_text})
	return usable


## A "finisher" value, or one entry of a "signature_moves" list: either a plain name (String) or
## an object {"name", "type"} - `label` is "finisher" or "signature move" for the message.
static func _validate_move_entry(value: Variant, file_name: String, wrestler_name: String, label: String, line: int, warnings: Array[Dictionary]) -> void:
	if value is String:
		if String(value).strip_edges() == "":
			warnings.append({"file": file_name, "line": line, "message": "\"%s\": an empty %s name - ignored." % [wrestler_name, label]})
		return
	if value is Dictionary:
		var d: Dictionary = value
		if String(d.get("name", "")).strip_edges() == "":
			warnings.append({"file": file_name, "line": line, "message": "\"%s\": a %s needs a \"name\"." % [wrestler_name, label]})
		if d.has("type") and not WrestlingMove.MOVE_TYPES.has(String(d["type"])):
			warnings.append({"file": file_name, "line": line, "message": "\"%s\": unknown move type \"%s\" - one of %s. Picked at random." % [wrestler_name, d["type"], WrestlingMove.MOVE_TYPES]})
		return
	warnings.append({"file": file_name, "line": line, "message": "\"%s\": a %s should be a name, or {\"name\", \"type\"}." % [wrestler_name, label]})


## Returns how many entries were usable (had at least a name; role can never be set - a staff.json
## entry is mapped by POSITION onto the tier's already-hired crew, see apply_staff_overrides).
static func _validate_staff(list: Array, raw: String, warnings: Array[Dictionary]) -> int:
	var seen: Dictionary = {}
	var usable: int = 0
	for i in range(list.size()):
		var entry: Variant = list[i]
		if not (entry is Dictionary):
			warnings.append({"file": "staff.json", "line": -1, "message": "Entry %d isn't an object - skipped." % (i + 1)})
			continue
		var d: Dictionary = entry
		var name_text: String = String(d.get("name", "")).strip_edges()
		if name_text == "":
			warnings.append({"file": "staff.json", "line": -1, "message": "Entry %d has no name - skipped." % (i + 1)})
			continue
		var line: int = _find_line(raw, name_text)
		if seen.has(name_text):
			warnings.append({"file": "staff.json", "line": line, "message": "\"%s\" appears more than once - only the first is used." % name_text})
			continue
		seen[name_text] = true
		usable += 1
		if d.has("role"):
			warnings.append({"file": "staff.json", "line": line, "message": "\"%s\": \"role\" can't be set - staff.json entries are mapped onto the promotion's already-hired crew in order, and their role comes from that. Ignored." % name_text})
		if d.has("nationality") and not NamePool.nationalities.has(String(d["nationality"])):
			warnings.append({"file": "staff.json", "line": line, "message": "\"%s\": unknown nationality \"%s\". Generated instead." % [name_text, d["nationality"]]})
		if d.has("age") and (not _is_number(d["age"]) or int(d["age"]) < 18 or int(d["age"]) > 90):
			warnings.append({"file": "staff.json", "line": line, "message": "\"%s\": age should be 18-90. Generated instead." % name_text})
		if d.has("personality") and not StaffProfile.PERSONALITIES.has(String(d["personality"])):
			warnings.append({"file": "staff.json", "line": line, "message": "\"%s\": unknown personality \"%s\" - one of %s. Generated instead." % [name_text, d["personality"], StaffProfile.PERSONALITIES.keys()]})
		if d.has("specialty") and not StaffProfile.STYLES.has(String(d["specialty"])):
			warnings.append({"file": "staff.json", "line": line, "message": "\"%s\": unknown specialty \"%s\" - one of %s. Left as generated." % [name_text, d["specialty"], StaffProfile.STYLES]})
		if d.has("salary_per_month") and (not _is_number(d["salary_per_month"]) or int(d["salary_per_month"]) < 0):
			warnings.append({"file": "staff.json", "line": line, "message": "\"%s\": salary_per_month should be a positive number. Left as generated." % name_text})
		if d.has("scout_region") and String(d["scout_region"]).strip_edges() != "" and not Scouting.TERRITORY_LABELS.has(String(d["scout_region"])):
			warnings.append({"file": "staff.json", "line": line, "message": "\"%s\": unknown scouting territory \"%s\" - one of %s. Ignored." % [name_text, d["scout_region"], Scouting.TERRITORY_LABELS.keys()]})
		if d.has("ability") and (not _is_number(d["ability"]) or int(d["ability"]) < 0 or int(d["ability"]) > 100):
			warnings.append({"file": "staff.json", "line": line, "message": "\"%s\": ability should be 0-100. Left as generated." % name_text})
	return usable


## Returns how many entries were usable (a known kind with the right number of participants).
## Full eligibility (do these wrestlers/this title actually exist and qualify?) can only be
## checked at APPLY time, once a roster and titles exist - see apply_storylines.
static func _validate_storylines(list: Array, raw: String, known_titles: Array[String], warnings: Array[Dictionary]) -> int:
	var usable: int = 0
	for i in range(list.size()):
		var entry: Variant = list[i]
		if not (entry is Dictionary):
			warnings.append({"file": "storylines.json", "line": -1, "message": "Entry %d isn't an object - skipped." % (i + 1)})
			continue
		var d: Dictionary = entry
		var kind: String = String(d.get("kind", "")).strip_edges()
		var line: int = _find_line(raw, kind) if kind != "" else -1
		if not Storylines.KINDS.has(kind):
			warnings.append({"file": "storylines.json", "line": line, "message": "Entry %d: unknown kind \"%s\" - one of %s. Skipped." % [i + 1, kind, Storylines.KINDS.keys()]})
			continue
		var people: int = int(Storylines.KINDS[kind]["people"])
		var participants: Variant = d.get("participants", [])
		if not (participants is Array) or (participants as Array).size() != people:
			warnings.append({"file": "storylines.json", "line": line, "message": "\"%s\": needs exactly %s - skipped." % [kind, UITheme.plural(people, "participant")]})
			continue
		usable += 1
		if kind == "Title Chase":
			var title_name: String = String(d.get("title_name", "")).strip_edges()
			if title_name == "" or not known_titles.has(title_name):
				warnings.append({"file": "storylines.json", "line": line, "message": "\"%s\": \"title_name\" isn't a title in this database - will be skipped when the game starts." % kind})
		if d.has("heat") and (not _is_number(d["heat"]) or int(d["heat"]) < 0 or int(d["heat"]) > 100):
			warnings.append({"file": "storylines.json", "line": line, "message": "\"%s\": heat should be 0-100. Using the default." % kind})
	return usable


## Returns how many entries were usable (had a name; colour/tier/etc are all optional).
static func _validate_rivals(list: Array, raw: String, warnings: Array[Dictionary], mod_name: String) -> int:
	var seen: Dictionary = {}
	var usable: int = 0
	for i in range(list.size()):
		var entry: Variant = list[i]
		if not (entry is Dictionary):
			warnings.append({"file": "rivals.json", "line": -1, "message": "Entry %d isn't an object - skipped." % (i + 1)})
			continue
		var d: Dictionary = entry
		var name_text: String = String(d.get("name", "")).strip_edges()
		if name_text == "":
			warnings.append({"file": "rivals.json", "line": -1, "message": "Entry %d has no name - skipped." % (i + 1)})
			continue
		var line: int = _find_line(raw, name_text)
		if seen.has(name_text):
			warnings.append({"file": "rivals.json", "line": line, "message": "\"%s\" appears more than once - only the first is used." % name_text})
			continue
		seen[name_text] = true
		usable += 1
		if d.has("tier") and not Promotion.TIERS.has(String(d["tier"])):
			warnings.append({"file": "rivals.json", "line": line, "message": "\"%s\": unknown tier \"%s\" - one of %s. Using the default." % [name_text, d["tier"], Promotion.TIERS]})
		if d.has("color") and not Color.html_is_valid(String(d["color"])):
			warnings.append({"file": "rivals.json", "line": line, "message": "\"%s\": \"%s\" isn't a colour (try a hex code like \"#1d3557\"). Using the default." % [name_text, d["color"]]})
		if d.has("home_region") and Market.normalize_region(String(d["home_region"])) == "":
			warnings.append({"file": "rivals.json", "line": line, "message": "\"%s\": unknown home_region \"%s\" - one of %s. Using the default." % [name_text, d["home_region"], Market.REGIONS.keys()]})
		if d.has("tv_weekday") and (not _is_number(d["tv_weekday"]) or int(d["tv_weekday"]) < 0 or int(d["tv_weekday"]) > 6):
			warnings.append({"file": "rivals.json", "line": line, "message": "\"%s\": tv_weekday should be 0 (Monday) to 6 (Sunday). Using the default." % name_text})
		if d.has("logo"):
			var logo_file: String = String(d["logo"]).strip_edges()
			if logo_file == "":
				warnings.append({"file": "rivals.json", "line": line, "message": "\"%s\": empty logo filename - ignored." % name_text})
			elif not FileAccess.file_exists(_mod_dir(mod_name) + logo_file):
				warnings.append({"file": "rivals.json", "line": line, "message": "\"%s\": logo file \"%s\" wasn't found in the mod folder - ignored." % [name_text, logo_file]})
	return usable


## Returns how many move names the pool has in total, across every category. (Phase 83) Takes both shapes: the pool file's
## {"finishers": {type: [names]}, "signatures": {...}} and the older flat {type: [names]}; keys starting "_" are comments.
static func _validate_moves(data: Dictionary, raw: String, warnings: Array[Dictionary]) -> int:
	if data.has("finishers") or data.has("signatures"):
		var sections: int = 0
		for section in ["finishers", "signatures"]:
			if data.get(section, null) is Dictionary:
				sections += _validate_moves(data[section], raw, warnings)
			elif data.has(section):
				warnings.append({"file": "moves.json", "line": _find_line(raw, section), "message": "\"%s\" should be an object of move type -> list of names." % section})
		return sections
	var total: int = 0
	for key in data:
		if String(key).begins_with("_"):
			continue
		if not WrestlingMove.MOVE_TYPES.has(String(key)):
			warnings.append({"file": "moves.json", "line": _find_line(raw, String(key)), "message": "Unknown move type \"%s\" - one of %s. Ignored." % [key, WrestlingMove.MOVE_TYPES]})
			continue
		if not (data[key] is Array):
			warnings.append({"file": "moves.json", "line": _find_line(raw, String(key)), "message": "\"%s\" should be a list of move names." % key})
			continue
		for move_name in (data[key] as Array):
			if move_name is String and String(move_name).strip_edges() != "":
				total += 1
			else:
				warnings.append({"file": "moves.json", "line": _find_line(raw, String(key)), "message": "\"%s\" has an empty or non-text move name - ignored." % key})
	return total


## Checks a venues.json list and returns the usable venues, cleaned up (see Market.NAMED_VENUES for the shape): a name (each once), a region
## (a key of Market.REGIONS), capacity 100-150,000 seats, hire_per_seat 0.5-50 (default 5), prestige 0-100 (default 50), styles (MatchEngine.STYLES;
## unknown ones dropped). An entry without a usable name, region or capacity is skipped with a warning.
static func _validate_venues(data: Array, raw: String, warnings: Array[Dictionary]) -> Array[Dictionary]:
	var venues: Array[Dictionary] = []
	var seen: Dictionary = {}
	for i in range(data.size()):
		if not (data[i] is Dictionary):
			warnings.append({"file": "venues.json", "line": -1, "message": "Entry %d isn't an object - skipped." % (i + 1)})
			continue
		var d: Dictionary = data[i]
		var name_text: String = String(d.get("name", "")).strip_edges()
		if name_text == "":
			warnings.append({"file": "venues.json", "line": -1, "message": "Entry %d has no name - skipped." % (i + 1)})
			continue
		var line: int = _find_line(raw, name_text)
		if seen.has(name_text):
			warnings.append({"file": "venues.json", "line": line, "message": "\"%s\" appears more than once - only the first is used." % name_text})
			continue
		# (Phase 95) A mod written for the old six regions still works: "Northeast" is read as "US East Coast" and so on.
		var venue_region: String = Market.normalize_region(String(d.get("region", "")))
		if venue_region == "":
			warnings.append({"file": "venues.json", "line": line, "message": "\"%s\": unknown region \"%s\" - one of %s. Skipped." % [name_text, d.get("region", ""), Market.REGIONS.keys()]})
			continue
		if not _is_number(d.get("capacity")) or int(d["capacity"]) < 100 or int(d["capacity"]) > 150000:
			warnings.append({"file": "venues.json", "line": line, "message": "\"%s\": capacity should be 100 to 150000 seats. Skipped." % name_text})
			continue
		var hire: float = 5.0
		if d.has("hire_per_seat"):
			if _is_number(d["hire_per_seat"]) and float(d["hire_per_seat"]) >= 0.5 and float(d["hire_per_seat"]) <= 50.0:
				hire = float(d["hire_per_seat"])
			else:
				warnings.append({"file": "venues.json", "line": line, "message": "\"%s\": hire_per_seat should be 0.5 to 50. Using 5." % name_text})
		var prestige: int = 50
		if d.has("prestige"):
			if _is_number(d["prestige"]) and int(d["prestige"]) >= 0 and int(d["prestige"]) <= 100:
				prestige = int(d["prestige"])
			else:
				warnings.append({"file": "venues.json", "line": line, "message": "\"%s\": prestige should be 0 to 100. Using 50." % name_text})
		var styles: Array = []
		if d.get("styles") is Array:
			for style in (d["styles"] as Array):
				if MatchEngine.STYLES.has(String(style)):
					styles.append(String(style))
				else:
					warnings.append({"file": "venues.json", "line": line, "message": "\"%s\": unknown style \"%s\" - one of %s. Ignored." % [name_text, style, MatchEngine.STYLES]})
		seen[name_text] = true
		venues.append({"name": name_text, "region": venue_region, "capacity": int(d["capacity"]), "hire_per_seat": hire, "prestige": prestige, "styles": styles})
	return venues


## A mod's venues.json, validated and cleaned ([] if it has none, or it can't be read) - stored on the new game's Promotion.custom_venues by
## GameState.start_new_game.
static func build_venues(mod_name: String) -> Array[Dictionary]:
	var text: String = _read_text(mod_name, "venues.json")
	if text == "":
		return [] as Array[Dictionary]
	var result: Dictionary = _parse(text, "venues.json")
	if not result["ok"] or not (result["data"] is Array):
		return [] as Array[Dictionary]
	var ignored: Array[Dictionary] = []
	return _validate_venues(result["data"], text, ignored)


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


# --- Applying (see GameState.start_new_game) ----------------------------------------------------

## Overrides the identity of the first entries in an ALREADY-GENERATED roster with a mod's
## wrestlers.json (if it has one) - called from inside GameState.start_new_game, before anything
## else (families, relationships, factions) is built, so nothing has to be renamed afterwards.
## Only fields the entry actually sets are touched; everything else keeps its generated baseline.
## Extra mod entries beyond the roster's size are ignored; if the mod has fewer than the roster,
## the remaining wrestlers simply stay fully generated (a partial world).
## Returns the (possibly renamed) names of every roster member the mod touched, so
## GameState.start_new_game can keep the family generator from tangling them into a generated
## relative or renaming them out from under the mod (see Families.create_starting_families).
static func apply_wrestler_overrides(mod_name: String, roster: Array[Wrestler]) -> Array[String]:
	var protected_names: Array[String] = []
	var text: String = _read_text(mod_name, "wrestlers.json")
	if text == "":
		return protected_names
	var result: Dictionary = _parse(text, "wrestlers.json")
	if not result["ok"] or not (result["data"] is Array):
		return protected_names
	var list: Array = result["data"]
	var used_names: Dictionary = {}
	var move_pool: Dictionary = _build_move_pool(mod_name)
	for i in range(mini(list.size(), roster.size())):
		if not (list[i] is Dictionary):
			continue
		var d: Dictionary = list[i]
		var w: Wrestler = roster[i]
		var name_text: String = String(d.get("name", "")).strip_edges()
		if name_text != "" and not used_names.has(name_text):
			w.wrestler_name = name_text
			used_names[name_text] = true
		if d.has("nationality") and NamePool.nationalities.has(String(d["nationality"])):
			w.nationality = String(d["nationality"])
		if d.has("gender") and VALID_GENDERS.has(String(d["gender"])):
			w.gender = String(d["gender"])
		if d.has("disposition") and VALID_DISPOSITIONS.has(String(d["disposition"])):
			w.disposition = String(d["disposition"])
		if d.has("age") and _is_number(d["age"]) and int(d["age"]) >= MIN_AGE and int(d["age"]) <= MAX_AGE:
			w.age = int(d["age"])
		if d.has("gimmick") and Gimmicks.has_gimmick(String(d["gimmick"])):
			Gimmicks.initialize(w, String(d["gimmick"]))
		if d.has("styles") and d["styles"] is Dictionary:
			for key in (d["styles"] as Dictionary):
				if ALLOWED_ATTRIBUTES.has(String(key)) and _is_number((d["styles"] as Dictionary)[key]):
					w.set(String(key), clampi(int((d["styles"] as Dictionary)[key]), 0, 100))
		if d.has("portrait") and String(d["portrait"]).strip_edges() != "":
			var png: PackedByteArray = Portraits.load_square_png(_mod_dir(mod_name) + String(d["portrait"]).strip_edges())
			if not png.is_empty():
				w.portrait_png = png
		if d.has("finisher"):
			var finisher: WrestlingMove = _resolve_move(d["finisher"], move_pool)
			if finisher != null:
				w.finisher = finisher
		if d.has("signature_moves") and d["signature_moves"] is Array:
			var sigs: Array[WrestlingMove] = []
			for move_entry in (d["signature_moves"] as Array):
				var move: WrestlingMove = _resolve_move(move_entry, move_pool)
				if move != null:
					sigs.append(move)
			if not sigs.is_empty():
				w.signature_moves = sigs
		protected_names.append(w.wrestler_name)
	return protected_names


## A moves.json move-type pool (category -> names), "" (empty) if the mod has none.
static func _build_move_pool(mod_name: String) -> Dictionary:
	var pool: Dictionary = {}
	var text: String = _read_text(mod_name, "moves.json")
	if text == "":
		return pool
	var result: Dictionary = _parse(text, "moves.json")
	if not result["ok"] or not (result["data"] is Dictionary):
		return pool
	# (Phase 83) The pool file's shape has separate finishers and signatures: a name is looked up in both.
	var sources: Array = [result["data"]]
	if (result["data"] as Dictionary).has("finishers") or (result["data"] as Dictionary).has("signatures"):
		sources = [result["data"].get("finishers", {}), result["data"].get("signatures", {})]
	for source in sources:
		if not (source is Dictionary):
			continue
		for key in (source as Dictionary):
			if not WrestlingMove.MOVE_TYPES.has(String(key)) or not (source[key] is Array):
				continue
			var names: Array[String] = pool.get(String(key), [] as Array[String])
			for move_name in (source[key] as Array):
				if move_name is String and String(move_name).strip_edges() != "" and not names.has(String(move_name).strip_edges()):
					names.append(String(move_name).strip_edges())
			if not names.is_empty():
				pool[String(key)] = names
	return pool


## A "finisher"/"signature_moves" entry (a plain name String, or {"name","type"}) as a
## WrestlingMove - null if it names nothing usable. A plain name is matched against `pool` for
## its type; not found (or no pool at all) falls back to a random type, exactly like a generated
## wrestler's moves.
static func _resolve_move(entry: Variant, pool: Dictionary) -> WrestlingMove:
	var name_text: String = ""
	var type_text: String = ""
	if entry is String:
		name_text = String(entry).strip_edges()
	elif entry is Dictionary:
		name_text = String((entry as Dictionary).get("name", "")).strip_edges()
		var raw_type: String = String((entry as Dictionary).get("type", ""))
		if WrestlingMove.MOVE_TYPES.has(raw_type):
			type_text = raw_type
	if name_text == "":
		return null
	if type_text == "":
		for category in pool:
			if (pool[category] as Array[String]).has(name_text):
				type_text = String(category)
				break
	if type_text == "":
		type_text = WrestlingMove.MOVE_TYPES[randi() % WrestlingMove.MOVE_TYPES.size()]
	var move := WrestlingMove.new()
	move.move_name = name_text
	move.move_type = type_text
	return move


## Titles for a new game: the mod's titles.json (if it has one) filled out with the promotion's
## usual defaults for anything it doesn't cover (a partial title list is fine), then any
## "champion_of" on a wrestlers.json entry overrides who TitleGenerator picked for that belt.
static func build_titles(mod_name: String, roster: Array[Wrestler], default_specs: Array[Dictionary]) -> Array[Title]:
	var specs: Array[Dictionary] = []
	var covered_names: Dictionary = {}
	var text: String = _read_text(mod_name, "titles.json")
	if text != "":
		var result: Dictionary = _parse(text, "titles.json")
		if result["ok"] and result["data"] is Array:
			for entry in result["data"]:
				if not (entry is Dictionary):
					continue
				var d: Dictionary = entry
				var name_text: String = String(d.get("name", "")).strip_edges()
				if name_text == "" or covered_names.has(name_text):
					continue
				covered_names[name_text] = true
				specs.append({
					"name": name_text, "type": String(d.get("type", "Singles")),
					"prestige": int(d["prestige"]) if _is_number(d.get("prestige")) else 60,
					"holders": 2 if String(d.get("type", "Singles")) == "Tag Team" else 1,
					"division": String(d["division"]) if VALID_DIVISIONS.has(String(d.get("division", ""))) else "Men's",
				})
	# Fill any of the promotion's usual titles the mod didn't cover, by name.
	for spec in default_specs:
		if not covered_names.has(String(spec["name"])):
			specs.append(spec)

	var titles: Array[Title] = TitleGenerator.generate_starter_titles(roster, specs)

	# Apply explicit champions from wrestlers.json, if any.
	var wrestlers_text: String = _read_text(mod_name, "wrestlers.json")
	if wrestlers_text != "":
		var w_result: Dictionary = _parse(wrestlers_text, "wrestlers.json")
		if w_result["ok"] and w_result["data"] is Array:
			for entry in w_result["data"]:
				if not (entry is Dictionary) or not entry.has("champion_of"):
					continue
				var wrestler_name: String = String(entry.get("name", "")).strip_edges()
				var title_name: String = String(entry["champion_of"]).strip_edges()
				if wrestler_name == "" or title_name == "":
					continue
				var found_wrestler: bool = roster.any(func(w: Wrestler) -> bool: return w.wrestler_name == wrestler_name)
				if not found_wrestler:
					continue
				for title in titles:
					if title.title_name == title_name:
						title.holder_names = [wrestler_name] as Array[String]
						break
	return titles


## The Promotion a mod's promotion.json describes (built on PromotionPresets.create_custom as a
## base, so every field not mentioned still has a sane default) - null if it doesn't have one.
static func build_promotion(mod_name: String) -> Promotion:
	var text: String = _read_text(mod_name, "promotion.json")
	if text == "":
		return null
	var result: Dictionary = _parse(text, "promotion.json")
	if not result["ok"] or not (result["data"] is Dictionary):
		return null
	var d: Dictionary = result["data"]
	var name_text: String = String(d.get("name", mod_name)).strip_edges()
	if name_text == "":
		name_text = mod_name
	var style: String = String(d["style"]) if PromotionPresets.STYLES.has(String(d.get("style", ""))) else "Balanced"
	var color: Color = Color(String(d["accent_color"])) if Color.html_is_valid(String(d.get("accent_color", ""))) else PromotionPresets.CUSTOM_COLORS[0]
	var promo: Promotion = PromotionPresets.create_custom(name_text, style, PromotionPresets.CUSTOM_ROSTER_SIZES[1], color)
	if Promotion.TIERS.has(String(d.get("tier", ""))):
		promo.tier = String(d["tier"])
	if d.has("abbreviation") and String(d["abbreviation"]).strip_edges() != "":
		promo.abbreviation = String(d["abbreviation"]).strip_edges().to_upper().left(4)
	if d.has("description") and String(d["description"]).strip_edges() != "":
		promo.description = String(d["description"]).strip_edges()
	if d.has("logo") and String(d["logo"]).strip_edges() != "":
		var png: PackedByteArray = Portraits.load_square_png(_mod_dir(mod_name) + String(d["logo"]).strip_edges())
		if not png.is_empty():
			promo.logo_png = png
	return promo


# --- A world of promotions (phase 101) ----------------------------------------------------------
##
## promotions.json (an array): EVERY promotion in the database's world. At New Game the wizard lists them (get_mod_presets) and you take
## one over; all the others become your rivals (get_rival_entries / get_rival_setup - as many as the file has, not the usual five).
## An entry: name (required), abbreviation, tier, style, accent_color, description, logo, home_region, roster_size, women_only,
## playable (false = rival only), reputation {fans, tv, venues}, brands [{name, color}], titles [{name, type, division, prestige,
## brand}], tv_shows [{name, weekday (0-6 or "Monday"...), network, brand}] and flagship (its biggest annual show, a rival's monthly
## flagship). Anything left out gets the tier's usual (PROMOTION_TIER_DEFAULTS).
## tv_networks.json (an array of names, or of {"name"}): the world's TV networks, replacing the built-in ones (Promotion.custom_networks).

## A database promotion's defaults by tier, from the built-in presets: typical roster, popularity offset, wage multiplier and starting
## reputation (fans, TV, venues).
const PROMOTION_TIER_DEFAULTS: Dictionary = {
	"Global": {"roster": 150, "popularity": 12, "salary": 2.2, "reputation": [75, 80, 70]},
	"National": {"roster": 80, "popularity": 4, "salary": 1.3, "reputation": [60, 60, 55]},
	"Regional": {"roster": 36, "popularity": 0, "salary": 1.0, "reputation": [50, 48, 50]},
	"Independent": {"roster": 18, "popularity": -10, "salary": 0.5, "reputation": [30, 25, 35]},
}
## A rival keeps at most this many of its database titles (its roster is small; each title needs its own champion).
const RIVAL_TITLE_MAX: int = 6
## (Phase 104) ...and at most this many tag titles (each needs teams of its own).
const RIVAL_TAG_TITLE_MAX: int = 2
const WEEKDAY_WORDS: Array[String] = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]


## The promotions.json entries (objects with a name), raw and in file order; [] if there is no usable file.
static func get_promotion_entries(mod_name: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if mod_name == "":
		return found
	var text: String = _read_text(mod_name, "promotions.json")
	if text == "":
		return found
	var result: Dictionary = _parse(text, "promotions.json")
	if not result["ok"] or not (result["data"] is Array):
		return found
	var seen: Dictionary = {}
	for entry in (result["data"] as Array):
		if not (entry is Dictionary):
			continue
		var entry_name: String = String((entry as Dictionary).get("name", "")).strip_edges()
		if entry_name == "" or seen.has(entry_name):
			continue
		seen[entry_name] = true
		found.append(entry)
	return found


## The promotions the New Game wizard offers for a database: its playable promotions.json entries (and its promotion.json, first, if it
## has one). [] = it has neither, and the built-in presets are offered.
static func get_mod_presets(mod_name: String) -> Array[Promotion]:
	var presets: Array[Promotion] = []
	if mod_name == "":
		return presets
	var single: Promotion = build_promotion(mod_name)
	if single != null:
		presets.append(single)
	for entry in get_promotion_entries(mod_name):
		if bool(entry.get("playable", true)):
			presets.append(build_promotion_from_entry(entry, mod_name))
	return presets


## A promotions.json entry as a Promotion the player can take over (like a built-in preset).
static func build_promotion_from_entry(d: Dictionary, mod_name: String) -> Promotion:
	var promo := Promotion.new()
	promo.promotion_name = String(d["name"]).strip_edges()
	promo.mod_entry = promo.promotion_name
	promo.tier = String(d["tier"]) if Promotion.TIERS.has(String(d.get("tier", ""))) else "National"
	var defaults: Dictionary = PROMOTION_TIER_DEFAULTS[promo.tier]
	var abbreviation: String = String(d.get("abbreviation", "")).strip_edges().to_upper()
	promo.abbreviation = abbreviation.left(PromotionPresets.MAX_ABBREVIATION) if abbreviation != "" else Promotion.make_abbreviation(promo.promotion_name)
	promo.style = String(d["style"]) if PromotionPresets.STYLES.has(String(d.get("style", ""))) else "Balanced"
	promo.favoured_archetypes.assign(PromotionPresets.STYLES[promo.style]["archetypes"])
	promo.accent_color = Color(String(d["accent_color"])) if Color.html_is_valid(String(d.get("accent_color", ""))) else PromotionPresets.CUSTOM_COLORS[0]
	promo.description = String(d.get("description", "")).strip_edges()
	promo.home_region = Market.normalize_region(String(d.get("home_region", "")))
	var range_for_tier: Array = Promotion.ROSTER_RANGES[promo.tier]
	promo.roster_size = clampi(int(d["roster_size"]), int(range_for_tier[0]), int(range_for_tier[1])) if _is_number(d.get("roster_size")) else int(defaults["roster"])
	promo.women_only = bool(d.get("women_only", false))
	promo.popularity_offset = int(defaults["popularity"])
	promo.salary_multiplier = float(defaults["salary"])
	var reputation: Array = defaults["reputation"]
	var rep: Dictionary = d.get("reputation", {}) if d.get("reputation", {}) is Dictionary else {}
	promo.start_fan_reputation = clampi(int(rep.get("fans", reputation[0])), 0, 100)
	promo.start_tv_reputation = clampi(int(rep.get("tv", reputation[1])), 0, 100)
	promo.start_venue_reputation = clampi(int(rep.get("venues", reputation[2])), 0, 100)
	if d.has("logo") and String(d["logo"]).strip_edges() != "":
		var png: PackedByteArray = Portraits.load_square_png(_mod_dir(mod_name) + String(d["logo"]).strip_edges())
		if not png.is_empty():
			promo.logo_png = png
	var brand_names: Array[String] = []
	for brand in d.get("brands", []):
		if brand is Dictionary and String(brand.get("name", "")).strip_edges() != "":
			var brand_name: String = String(brand["name"]).strip_edges()
			brand_names.append(brand_name)
			var brand_color: Color = Color(String(brand["color"])) if Color.html_is_valid(String(brand.get("color", ""))) else PromotionPresets.CUSTOM_COLORS[brand_names.size() % PromotionPresets.CUSTOM_COLORS.size()]
			promo.start_brands.append({"name": brand_name, "color": brand_color})
	if promo.start_brands.size() < 2:
		promo.start_brands.clear()
		brand_names.clear()
	var titles: Array[Dictionary] = []
	for spec in d.get("titles", []):
		if not (spec is Dictionary) or String(spec.get("name", "")).strip_edges() == "":
			continue
		var title_type: String = String(spec.get("type", "Singles"))
		var title: Dictionary = {
			"name": String(spec["name"]).strip_edges(), "type": title_type,
			"prestige": clampi(int(spec["prestige"]), 0, 100) if _is_number(spec.get("prestige")) else 60,
			"holders": {"Tag Team": 2, "Trios": 3}.get(title_type, 1),
			"division": String(spec["division"]) if VALID_DIVISIONS.has(String(spec.get("division", ""))) else (Divisions.WOMEN if promo.women_only else Divisions.MEN),
		}
		if brand_names.has(String(spec.get("brand", ""))):
			title["brand"] = String(spec["brand"])
		titles.append(title)
	if titles.is_empty():
		titles.append({"name": "%s Championship" % promo.promotion_name, "type": "Singles", "prestige": 60, "holders": 1,
			"division": Divisions.WOMEN if promo.women_only else Divisions.MEN})
	promo.starter_titles = titles
	var shows: Array[Dictionary] = []
	for show_spec in d.get("tv_shows", []):
		if not (show_spec is Dictionary) or String(show_spec.get("name", "")).strip_edges() == "":
			continue
		var show_entry: Dictionary = {"name": String(show_spec["name"]).strip_edges(), "weekday": _parse_weekday(show_spec.get("weekday", -1)),
			"network": String(show_spec.get("network", "")).strip_edges()}
		if brand_names.has(String(show_spec.get("brand", ""))):
			show_entry["brand"] = String(show_spec["brand"])
		shows.append(show_entry)
	promo.start_shows = shows
	# Its shows are its TV deals (as many as the tier's TV slots allow - Finances.create_state); none listed = the tier's usual.
	promo.start_tv_deals = shows.size()
	promo.custom_networks = build_networks(mod_name)
	return promo


## The database's promotions that become rivals when you take over `player` (every entry but the one you chose).
static func get_rival_entries(mod_name: String, player: Promotion) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for entry in get_promotion_entries(mod_name):
		var entry_name: String = String(entry["name"]).strip_edges()
		if player != null and (entry_name == player.mod_entry or entry_name == player.promotion_name):
			continue
		entries.append(entry)
	return entries


## What Rivals.make_rival needs to build a rival from a promotions.json entry: name, tier, color, and the identity its `setup` reads.
static func get_rival_setup(d: Dictionary, mod_name: String) -> Dictionary:
	var setup: Dictionary = {
		"name": String(d["name"]).strip_edges(),
		"tier": String(d["tier"]) if Promotion.TIERS.has(String(d.get("tier", ""))) else "Regional",
		"color": Color(String(d["accent_color"])) if Color.html_is_valid(String(d.get("accent_color", ""))) else PromotionPresets.CUSTOM_COLORS[randi() % PromotionPresets.CUSTOM_COLORS.size()],
		"abbreviation": String(d.get("abbreviation", "")).strip_edges().to_upper().left(PromotionPresets.MAX_ABBREVIATION),
		"home_region": String(d.get("home_region", "")),
		"women_only": bool(d.get("women_only", false)),
		"flagship": String(d.get("flagship", "")).strip_edges(),
		"description": String(d.get("description", "")).strip_edges(),
		"flagship_month": int(d["flagship_month"]) if _is_number(d.get("flagship_month")) else 0,
	}
	# (Phase 104) Every show it lists (Rivals keeps the first three - main, second, development); the first is also its main show.
	var tv_shows: Array[Dictionary] = []
	for show_spec in d.get("tv_shows", []):
		if show_spec is Dictionary and String(show_spec.get("name", "")).strip_edges() != "":
			tv_shows.append({"name": String(show_spec["name"]).strip_edges(), "weekday": _parse_weekday(show_spec.get("weekday", -1)),
				"network": String(show_spec.get("network", "")).strip_edges(), "development": bool(show_spec.get("development", false))})
	if not tv_shows.is_empty():
		setup["weekly_show"] = tv_shows[0]["name"]
		setup["tv_weekday"] = tv_shows[0]["weekday"]
		setup["network"] = tv_shows[0]["network"]
		setup["tv_shows"] = tv_shows
	# Its singles titles (RIVAL_TITLE_MAX) and (phase 104) its tag titles (RIVAL_TAG_TITLE_MAX - trios belts aren't simulated).
	var titles: Array[Dictionary] = []
	var tag_titles: int = 0
	var singles_titles: int = 0
	for spec in d.get("titles", []):
		if not (spec is Dictionary) or String(spec.get("name", "")).strip_edges() == "" or String(spec.get("type", "")) == "Trios":
			continue
		var tag: bool = String(spec.get("type", "")) == "Tag Team"
		if (tag and tag_titles >= RIVAL_TAG_TITLE_MAX) or (not tag and singles_titles >= RIVAL_TITLE_MAX):
			continue
		if tag:
			tag_titles += 1
		else:
			singles_titles += 1
		titles.append({"name": String(spec["name"]).strip_edges(), "tag": tag,
			"division": String(spec["division"]) if VALID_DIVISIONS.has(String(spec.get("division", ""))) else (Divisions.WOMEN if bool(setup["women_only"]) else Divisions.MEN)})
	setup["titles"] = titles
	if d.has("logo") and String(d["logo"]).strip_edges() != "":
		var png: PackedByteArray = Portraits.load_square_png(_mod_dir(mod_name) + String(d["logo"]).strip_edges())
		if not png.is_empty():
			setup["logo"] = png
	return setup


## A database's TV networks (tv_networks.json: names, or objects with a "name"), [] if it has none.
static func build_networks(mod_name: String) -> Array[String]:
	var networks: Array[String] = []
	var text: String = _read_text(mod_name, "tv_networks.json") if mod_name != "" else ""
	if text == "":
		return networks
	var result: Dictionary = _parse(text, "tv_networks.json")
	if not result["ok"] or not (result["data"] is Array):
		return networks
	for entry in (result["data"] as Array):
		var network_name: String = (String(entry.get("name", "")) if entry is Dictionary else String(entry)).strip_edges()
		if network_name != "" and not networks.has(network_name):
			networks.append(network_name)
	return networks


## A show's night: 0 (Monday) - 6 (Sunday), or a day's name; -1 if it is neither.
static func _parse_weekday(value: Variant) -> int:
	if _is_number(value):
		return int(value) if int(value) >= 0 and int(value) <= 6 else -1
	return WEEKDAY_WORDS.find(String(value).strip_edges().to_lower())


## Checks promotions.json; returns how many promotions are usable.
static func _validate_promotions(list: Array, raw: String, warnings: Array[Dictionary]) -> int:
	var seen: Dictionary = {}
	var usable: int = 0
	var playable: int = 0
	for i in range(list.size()):
		if not (list[i] is Dictionary):
			warnings.append({"file": "promotions.json", "line": -1, "message": "Entry %d isn't an object - skipped." % (i + 1)})
			continue
		var d: Dictionary = list[i]
		var name_text: String = String(d.get("name", "")).strip_edges()
		if name_text == "":
			warnings.append({"file": "promotions.json", "line": -1, "message": "Entry %d has no name - skipped." % (i + 1)})
			continue
		var line: int = _find_line(raw, name_text)
		if seen.has(name_text):
			warnings.append({"file": "promotions.json", "line": line, "message": "\"%s\" appears more than once - only the first is used." % name_text})
			continue
		seen[name_text] = true
		usable += 1
		if bool(d.get("playable", true)):
			playable += 1
		var tier: String = String(d.get("tier", "National"))
		if not Promotion.TIERS.has(tier):
			warnings.append({"file": "promotions.json", "line": line, "message": "\"%s\": unknown tier \"%s\" - one of %s. Using National." % [name_text, tier, Promotion.TIERS]})
			tier = "National"
		if d.has("style") and not PromotionPresets.STYLES.has(String(d["style"])):
			warnings.append({"file": "promotions.json", "line": line, "message": "\"%s\": unknown style \"%s\" - one of %s. Using Balanced." % [name_text, d["style"], PromotionPresets.STYLES.keys()]})
		if d.has("accent_color") and not Color.html_is_valid(String(d["accent_color"])):
			warnings.append({"file": "promotions.json", "line": line, "message": "\"%s\": \"%s\" isn't a colour (try a hex code like \"#e63946\")." % [name_text, d["accent_color"]]})
		if d.has("home_region") and Market.normalize_region(String(d["home_region"])) == "":
			warnings.append({"file": "promotions.json", "line": line, "message": "\"%s\": unknown home_region \"%s\" - one of %s." % [name_text, d["home_region"], Market.REGIONS.keys()]})
		var brand_names: Array[String] = []
		for brand in d.get("brands", []):
			if brand is Dictionary and String(brand.get("name", "")).strip_edges() != "":
				brand_names.append(String(brand["name"]).strip_edges())
		if brand_names.size() == 1:
			warnings.append({"file": "promotions.json", "line": line, "message": "\"%s\": one brand isn't a split - it needs two or more. Ignored." % name_text})
		for spec in d.get("titles", []):
			if not (spec is Dictionary) or String(spec.get("name", "")).strip_edges() == "":
				warnings.append({"file": "promotions.json", "line": line, "message": "\"%s\": a title without a name - skipped." % name_text})
				continue
			if spec.has("division") and not VALID_DIVISIONS.has(String(spec["division"])):
				warnings.append({"file": "promotions.json", "line": line, "message": "\"%s\": %s has an unknown division \"%s\" - one of %s." % [name_text, spec["name"], spec["division"], VALID_DIVISIONS]})
			if spec.has("brand") and brand_names.size() >= 2 and not brand_names.has(String(spec["brand"])):
				warnings.append({"file": "promotions.json", "line": line, "message": "\"%s\": %s names brand \"%s\", which isn't one of its brands." % [name_text, spec["name"], spec["brand"]]})
		var shows: int = 0
		for show_spec in d.get("tv_shows", []):
			if not (show_spec is Dictionary) or String(show_spec.get("name", "")).strip_edges() == "":
				warnings.append({"file": "promotions.json", "line": line, "message": "\"%s\": a TV show without a name - skipped." % name_text})
				continue
			shows += 1
			if show_spec.has("weekday") and _parse_weekday(show_spec["weekday"]) < 0:
				warnings.append({"file": "promotions.json", "line": line, "message": "\"%s\": %s's weekday should be 0 (Monday) - 6 (Sunday) or a day's name. A night is picked." % [name_text, show_spec["name"]]})
		var slots: int = int(Finances.get_tier(tier)["tv_slots"])
		# (An Independent's one show still names it as a rival, so only more than one is worth a note.)
		if shows > maxi(slots, 1):
			warnings.append({"file": "promotions.json", "line": line, "message": "\"%s\": %d TV shows, but a %s promotion has %s - the first %d air if you play it (a rival airs only its first)." % [name_text, shows, tier, UITheme.plural(slots, "TV slot"), slots]})
	if usable > 0 and playable == 0:
		warnings.append({"file": "promotions.json", "line": 1, "message": "No promotion is playable (every one has \"playable\": false) - the built-in promotions are offered instead."})
	return usable


## Overrides the identity/profile of the first entries of an ALREADY-BUILT staff list with a
## mod's staff.json (if it has one) - POSITION-MAPPED exactly like apply_wrestler_overrides. A
## staff member's role is fixed by the tier's starting line-up (Staff.create_state) and is never
## touched here - only who they are. Called from GameState.start_new_game right after
## Staff.create_state.
static func apply_staff_overrides(mod_name: String, staff_list: Array[StaffMember]) -> void:
	var text: String = _read_text(mod_name, "staff.json")
	if text == "":
		return
	var result: Dictionary = _parse(text, "staff.json")
	if not result["ok"] or not (result["data"] is Array):
		return
	var list: Array = result["data"]
	var used_names: Dictionary = {}
	for i in range(mini(list.size(), staff_list.size())):
		if not (list[i] is Dictionary):
			continue
		var d: Dictionary = list[i]
		var member: StaffMember = staff_list[i]
		var name_text: String = String(d.get("name", "")).strip_edges()
		if name_text != "" and not used_names.has(name_text):
			member.staff_name = name_text
			used_names[name_text] = true
		if d.has("nationality") and NamePool.nationalities.has(String(d["nationality"])):
			member.nationality = String(d["nationality"])
		if d.has("age") and _is_number(d["age"]) and int(d["age"]) >= 18 and int(d["age"]) <= 90:
			member.age = int(d["age"])
		if d.has("personality") and StaffProfile.PERSONALITIES.has(String(d["personality"])):
			member.personality = String(d["personality"])
		if d.has("salary_per_month") and _is_number(d["salary_per_month"]) and int(d["salary_per_month"]) >= 0:
			member.salary_per_month = int(d["salary_per_month"])
		if d.has("scout_region") and Scouting.TERRITORY_LABELS.has(String(d["scout_region"])):
			member.scout_region = String(d["scout_region"])
		# Ability and its attribute profile are regenerated together (never patched alone - they'd
		# silently disagree with each other, and get_effective_ability()/get_style_level() read attributes, not ability).
		if d.has("ability") and _is_number(d["ability"]) and int(d["ability"]) >= 0 and int(d["ability"]) <= 100:
			member.attributes = StaffProfile.generate(member.role, int(d["ability"]))
			member.ability = clampi(StaffProfile.compute_ability(member.role, member.attributes), 15, 98)
			if member.role == "Head Trainer" or member.role == "Development Coach":
				member.specialty = StaffProfile.get_best_style(member)
		if d.has("specialty") and StaffProfile.STYLES.has(String(d["specialty"])):
			member.specialty = String(d["specialty"])


## Starts every storyline a mod's storylines.json (if it has one) describes - called from
## GameState.start_new_game right after titles exist (so a Title Chase can name a real champion)
## and before anything else touches GameState.storylines. Each entry runs through the very same
## Storylines.check_can_start() the UI itself uses and is simply skipped if it fails (an unknown
## wrestler, a title the mod didn't create, too many storylines for the tier...) - a mod is never
## allowed to create a state the UI itself could never produce. Returns the storylines started.
static func apply_storylines(mod_name: String) -> Array[Storyline]:
	var created: Array[Storyline] = []
	var text: String = _read_text(mod_name, "storylines.json")
	if text == "":
		return created
	var result: Dictionary = _parse(text, "storylines.json")
	if not result["ok"] or not (result["data"] is Array):
		return created
	for entry in (result["data"] as Array):
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry
		var kind: String = String(d.get("kind", "")).strip_edges()
		if not Storylines.KINDS.has(kind):
			continue
		var raw_participants: Variant = d.get("participants", [])
		if not (raw_participants is Array):
			continue
		var participants: Array[String] = []
		for wrestler_name in (raw_participants as Array):
			participants.append(String(wrestler_name).strip_edges())
		var title_name: String = String(d.get("title_name", "")).strip_edges()
		if Storylines.check_can_start(kind, participants, title_name) != "":
			continue
		var story_name: String = String(d.get("story_name", "")).strip_edges()
		var story: Storyline = Storylines.start(kind, participants, title_name, story_name)
		if d.has("heat") and _is_number(d["heat"]):
			story.heat = clampi(int(d["heat"]), 0, 100)
		if d.has("stage") and _is_number(d["stage"]):
			story.stage = clampi(int(d["stage"]), 0, Storylines.get_stages(story).size() - 1)
		created.append(story)
	return created


## A mod's rivals.json entries, raw and in file order (only ones with a name) - used by
## Rivals.create_rivals to substitute name/tier/color INTO each rival's construction (never
## rename a Rival after the fact: Rival.employer is baked into every one of its recruited
## wrestlers the moment they're made in Rivals._recruit_new, so a post-hoc rename would orphan
## them). "" (empty) if the mod has no rivals.json.
static func get_rival_overrides(mod_name: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var text: String = _read_text(mod_name, "rivals.json")
	if text == "":
		return found
	var result: Dictionary = _parse(text, "rivals.json")
	if not result["ok"] or not (result["data"] is Array):
		return found
	for entry in (result["data"] as Array):
		if entry is Dictionary and String((entry as Dictionary).get("name", "")).strip_edges() != "":
			found.append(entry)
	return found


## The fields of a rivals.json entry that don't feed construction (name/tier/color are threaded
## into Rivals.make_rival itself - see get_rival_overrides) - applied to the already-built Rival.
static func apply_rival_extras(entry: Dictionary, rival: Rival, mod_name: String) -> void:
	if entry.has("abbreviation") and String(entry["abbreviation"]).strip_edges() != "":
		rival.abbreviation = String(entry["abbreviation"]).strip_edges().to_upper().left(4)
	if entry.has("home_region") and Market.normalize_region(String(entry["home_region"])) != "":
		rival.home_region = Market.normalize_region(String(entry["home_region"]))
	if entry.has("tv_weekday") and _is_number(entry["tv_weekday"]) and int(entry["tv_weekday"]) >= 0 and int(entry["tv_weekday"]) <= 6:
		rival.tv_weekday = int(entry["tv_weekday"])
	if entry.has("logo") and String(entry["logo"]).strip_edges() != "":
		var png: PackedByteArray = Portraits.load_square_png(_mod_dir(mod_name) + String(entry["logo"]).strip_edges())
		if not png.is_empty():
			rival.logo_png = png


# --- Template exporter -----------------------------------------------------------------------

## Writes an annotated example database to user://databases/<name>/ - a few sample entries
## demonstrating every field (a README.txt explains them; JSON has no comment syntax, and a fake
## "_comment" entry would eat a roster slot - apply_wrestler_overrides maps entries to the roster
## by position), ready to copy and edit. Overwrites an existing folder of that name. Returns the
## folder's real path, or "" if it couldn't be written. The sample data validates clean by
## itself - it doesn't reference a portrait/logo file that isn't actually there.
static func export_template(name: String = "Template") -> String:
	var dir: String = _mod_dir(name)
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return ""

	var promotion_json := {
		"name": "Thunder City Wrestling", "abbreviation": "TCW", "tier": "National", "style": "Balanced",
		"accent_color": "#e63946", "description": "A gritty independent turned national contender.",
	}
	var titles_json := [
		{"name": "TCW World Championship", "type": "Singles", "division": "Men's", "prestige": 85},
		{"name": "TCW Women's Championship", "type": "Singles", "division": "Women's", "prestige": 70},
	]
	var wrestlers_json := [
		{"name": "Jack Steele", "gender": "Male", "nationality": "American", "age": 32, "disposition": "Face",
			"gimmick": "Fan Favourite", "styles": {"brawling": 70, "charisma": 75}, "champion_of": "TCW World Championship",
			"finisher": "The Reckoning", "signature_moves": ["Steel Driver", {"name": "Crown Breaker", "type": "Submission"}]},
		{"name": "Consuelo Cruz", "gender": "Female", "nationality": "Mexican", "age": 27, "disposition": "Heel", "gimmick": "Glamorous Diva"},
	]
	var staff_json := [
		{"name": "Marcus Webb", "nationality": "British", "personality": "Professional", "ability": 65},
		{"name": "Elena Frost", "nationality": "German", "personality": "Ambitious", "specialty": "technical", "ability": 72},
	]
	var storylines_json := [
		{"kind": "Feud", "participants": ["Jack Steele", "Consuelo Cruz"], "story_name": "Steele vs. Cruz", "heat": 40},
	]
	var rivals_json := [
		{"name": "Apex Wrestling Alliance", "tier": "National", "color": "#1d3557", "abbreviation": "AWA", "home_region": "US West Coast", "tv_weekday": 2},
	]
	# (Phase 83) The pool file's shape: finishers and signatures by move type. It replaces the game's own move pool while this mod is
	# active, and wrestlers.json's moves are looked up in it for their type.
	var moves_json := {
		"finishers": {"Impact": ["The Reckoning"], "Top Rope": ["Falcon's Descent"]},
		"signatures": {"Impact": ["Steel Driver"], "Submission": ["Crown Breaker"], "Corner": ["Thunder City Cannonball"]},
	}
	# A gimmicks.json ADDS to the game's catalogue ("replace_all": true would swap the whole thing).
	var gimmicks_json := {
		"gimmicks": {
			"Thunder City Hometown Hero": {"blurb": "Born and raised in Thunder City, and the whole town knows it.", "side": "Face", "flavor": "hero",
				"needs": {"charisma": 0.35, "determination": 0.35, "brawling": 0.3}},
		},
	}
	# Pool examples go in a subfolder so they don't replace the game's own lists until a modder moves them up (a names file REPLACES that bank).
	var example_names := {"first_names": ["Buck", "Clint"], "female_first_names": ["Dolly", "Loretta"], "last_names": ["Hollister", "McCrae"]}
	var example_nicknames := {
		"flavors": {"hero": ["The Pride of Thunder City"], "menace": ["The Thunder City Terror"]},
		"ring_name_words": {"hero": {"adjectives": ["Hometown"], "nouns": ["Hero"]}},
	}
	var venues_json := [
		{"name": "Thunder City Pavilion", "region": "US Midwest", "capacity": 9000, "hire_per_seat": 4.5, "prestige": 70, "styles": ["brawling"]},
		{"name": "The Old Mill", "region": "US Midwest", "capacity": 800, "hire_per_seat": 2.0, "prestige": 60, "styles": ["hardcore", "brawling"]},
	]
	_write_json(dir + "promotion.json", promotion_json)
	_write_json(dir + "titles.json", titles_json)
	_write_json(dir + "wrestlers.json", wrestlers_json)
	_write_json(dir + "staff.json", staff_json)
	_write_json(dir + "storylines.json", storylines_json)
	_write_json(dir + "rivals.json", rivals_json)
	_write_json(dir + "moves.json", moves_json)
	_write_json(dir + "venues.json", venues_json)
	_write_json(dir + "gimmicks.json", gimmicks_json)
	if DirAccess.make_dir_recursive_absolute(dir + "pool_examples/") == OK:
		_write_json(dir + "pool_examples/names_anglo.json", example_names)
		_write_json(dir + "pool_examples/nicknames.json", example_nicknames)

	var readme: FileAccess = FileAccess.open(dir + "README.txt", FileAccess.WRITE)
	if readme != null:
		readme.store_string(
			"WRESTLING MANAGER - MOD DATABASE\n" +
			"=================================\n" +
			"Put this folder (or a copy of it, renamed) under user://databases/ and it'll show up as a database choice when starting a new game.\n" +
			"Every file here is OPTIONAL, and so is every field within it - a partial database is fine. Anything you don't specify is generated the normal way.\n\n" +
			"promotion.json (one object): name, abbreviation, description, tier (%s), style (one of the wrestling styles - see the game's promotion presets), accent_color (a hex code like \"#e63946\"), logo (an image file in this same folder).\n\n" % [Promotion.TIERS] +
			"titles.json (a list): name (required), type (free text - Singles, Tag Team, Trios, Hardcore, ...), division (%s), prestige (0-100).\n\n" % [VALID_DIVISIONS] +
			"wrestlers.json (a list): name (required - everything else is optional and generated if left out), gender (%s), nationality (%s), age (%d-%d), disposition (%s), gimmick (one of the game's gimmicks), styles (an object overriding a handful of attributes 0-100: %s), champion_of (a title's name, from titles.json or one of the promotion's usual belts), portrait (an image file in this same folder), finisher and signature_moves (a plain move name, matched against moves.json for its type, or {\"name\", \"type\"} to say the type yourself - one of %s).\n\n" % [VALID_GENDERS, NamePool.nationalities, MIN_AGE, MAX_AGE, VALID_DISPOSITIONS, ALLOWED_ATTRIBUTES, WrestlingMove.MOVE_TYPES] +
			"staff.json (a list): name (required), nationality (%s), age (18-90), personality (one of %s), specialty (a wrestling style they coach best, if they're a trainer), salary_per_month, scout_region (a Scout's territory - one of %s), ability (0-100 - regenerates their whole attribute profile, so set it rather than trying to hand-pick individual attributes). Entries are matched onto the promotion's ALREADY-HIRED crew by POSITION, in the order Staff.TIERS lists them for the tier you pick - their ROLE can't be changed by a mod, only who they are; extra entries beyond how many staff the tier starts with are ignored.\n\n" % [NamePool.nationalities, StaffProfile.PERSONALITIES.keys(), Scouting.TERRITORY_LABELS.keys()] +
			"storylines.json (a list): kind (one of %s), participants (wrestler names - how many depends on the kind), title_name (Title Chase only - one of titles.json or the promotion's usual belts), story_name, heat (0-100), stage (0-based into that kind's stages). Applied once the roster and titles exist; an entry that could never actually start (an unknown wrestler, a title outside their division, too many storylines already...) is quietly skipped, the same way the game itself would refuse it.\n\n" % [Storylines.KINDS.keys()] +
			"rivals.json (a list, up to 5 - one per rival slot): name, tier (%s), color (a hex code), abbreviation, home_region (%s), tv_weekday (0 Monday - 6 Sunday), logo (an image file in this same folder). Overrides are applied AT CONSTRUCTION, not as a rename afterwards, so a rival's roster is never orphaned from its new name.\n\n" % [Promotion.TIERS, Market.REGIONS.keys()] +
			"moves.json (one object): \"finishers\" and \"signatures\", each move type (%s) -> a list of move names. While this database is in use it REPLACES the game's move pool for generated wrestlers, and wrestlers.json's finisher/signature_moves are looked up in it for their type. (The older shape - just move type -> names - still works, as both.)\n\n" % [WrestlingMove.MOVE_TYPES] +
			"gimmicks.json (one object): \"gimmicks\": name -> {blurb, side (Face, Heel, Tweener or Either), needs (attribute -> weight, adding up to about 1), flavor (%s - picks nicknames and ring names), optional age_min / age_max / weight_min / weight_max (lbs) / nationality (\"American\" or \"not American\")}. ADDED to the game's catalogue (same name = replaced); \"replace_all\": true swaps the whole catalogue. wrestlers.json's gimmick can name one.\n\n" % [Gimmicks.FLAVORS] +
			"names_anglo.json / names_latino.json / names_japanese.json / names_german.json (one object each): first_names, female_first_names, last_names - each list REPLACES that bank's list for generated wrestlers. nicknames.json: \"flavors\" (flavor -> nicknames) and \"ring_name_words\" (flavor -> {adjectives, nouns}) - REPLACES the game's nicknames. Examples are in pool_examples/: move one up into this folder to use it. A file you leave out uses the game's own (res://data/pools/).\n\n" +
			"venues.json (a list): named venues to add to the game's catalogue - name (required), region (%s, required), capacity (seats, 100-150000, required), hire_per_seat (dollars, 0.5-50; default 5), prestige (0-100; 50 = no effect, higher sells more tickets), styles (a list of in-ring styles the crowd there loves: %s). A venue with the same name as one of the game's own replaces it.\n\n" % [Market.REGIONS.keys(), MatchEngine.STYLES] +
			"promotions.json (a list - phase 101): a WHOLE WORLD of promotions. At New Game you pick one to run and every other one becomes a rival (as many as you list; rivals.json is then not used). Each: name (required), abbreviation, tier (%s), style, accent_color, description, logo, home_region (%s), roster_size, women_only (true = an all-women promotion), playable (false = rival only), reputation {fans, tv, venues} (0-100), brands [{name, color}] (two or more = a brand split), titles [{name, type (Singles, Tag Team, Trios, Lightweight, Hardcore...), division, prestige, brand}], tv_shows [{name, weekday (0 Monday - 6 Sunday, or the day's name), network, brand}] (as many air as the tier has TV slots; a rival airs its first), flagship (its biggest show of the year).\n\n" % [Promotion.TIERS, Market.REGIONS.keys()] +
			"tv_networks.json (a list of names): the world's TV networks - offers and deals come from these instead of the game's own.\n\n" +
			"Portraits and logos are cropped to a square and shrunk to 256x256 automatically - any reasonable image works.\n"
		)
	return ProjectSettings.globalize_path(dir)


static func _write_json(path: String, data: Variant) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "\t"))
