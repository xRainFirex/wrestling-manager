extends RefCounted
class_name FreeAgencyFilters

## (Phase 99) Filtering and sorting the Free Agency screen's rows - pure logic over TalentMarket.get_entries' view entries, so the screen
## only draws. A filter set is a Dictionary like DEFAULTS ("" / 0 / false = any); saved views (Settings "fa_saved_views") are named copies.
## Ratings filter on what the player can SEE (the fog-of-war band's middle - a "???" never passes a minimum), and style on the shown style
## (hidden until scouted), so filtering never gives away what the scouts don't know.

const DEFAULTS: Dictionary = {
	"search": "", "territory": "", "nationality": "", "gender": "", "age_min": 0, "age_max": 0, "height_min": 0, "height_max": 0,
	"weight_min": 0, "weight_max": 0, "style": "", "gimmick": "", "disposition": "", "pay_max": 0, "ability_min": 0.0, "potential_min": 0.0,
	"interest_min": 0, "visa": "", "known_only": false, "new_only": false,
}
const STYLE_LABELS: Dictionary = {
	"brawling": "Brawler", "technical": "Technician", "submission": "Submission", "high_flying": "High Flyer", "hardcore": "Hardcore",
	"powerhouse": "Powerhouse",
}
## The drop-downs' steps.
const AGE_STEPS: Array[int] = [18, 21, 24, 27, 30, 33, 36, 40, 45]
const HEIGHT_STEPS: Array[int] = [60, 63, 66, 68, 70, 72, 74, 76, 78, 80]
const WEIGHT_STEPS: Array[int] = [120, 150, 180, 200, 220, 240, 260, 280, 300, 340]
const PAY_STEPS: Array[int] = [250, 500, 1000, 2000, 3500, 5000, 10000, 25000]
const STAR_STEPS: Array[float] = [1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 4.5]
const INTEREST_STEPS: Array = [[30, "Lukewarm or better"], [50, "Open or better"], [70, "Keen only"]]
## Sortable columns: key -> how to read it.
const SORT_KEYS: Array[String] = ["name", "territory", "nationality", "gender", "age", "height", "weight", "style", "gimmick", "ability", "potential", "interest", "wage", "status"]


static func make_default() -> Dictionary:
	return DEFAULTS.duplicate()


## "5'10\"".
static func format_height(inches: int) -> String:
	@warning_ignore("integer_division")
	return "%d'%d\"" % [inches / 12, inches % 12]


## "Technician" ("???" for a style the scouts haven't seen yet - "").
static func style_label(style: String) -> String:
	return String(STYLE_LABELS.get(style, Scouting.UNKNOWN))


## Does `entry` pass `filters`?
static func matches(entry: Dictionary, filters: Dictionary) -> bool:
	var search: String = String(filters.get("search", "")).strip_edges().to_lower()
	if search != "":
		var haystack: String = ("%s %s %s %s" % [entry["name"], entry["gimmick"], entry["nationality"], entry["territory"]]).to_lower()
		if not haystack.contains(search):
			return false
	for key in ["territory", "nationality", "gender", "style", "gimmick", "disposition"]:
		var wanted: String = String(filters.get(key, ""))
		if wanted != "" and String(entry[key]) != wanted:
			return false
	if not _in_range(int(entry["age"]), int(filters.get("age_min", 0)), int(filters.get("age_max", 0))):
		return false
	if not _in_range(int(entry["height"]), int(filters.get("height_min", 0)), int(filters.get("height_max", 0))):
		return false
	if not _in_range(int(entry["weight"]), int(filters.get("weight_min", 0)), int(filters.get("weight_max", 0))):
		return false
	var pay_max: int = int(filters.get("pay_max", 0))
	if pay_max > 0 and int(entry["wage"]) > pay_max:
		return false
	if float(filters.get("ability_min", 0.0)) > 0.0 and float(entry["ability"].get("stars", -1.0)) < float(filters["ability_min"]):
		return false
	if float(filters.get("potential_min", 0.0)) > 0.0 and float(entry["potential"].get("stars", -1.0)) < float(filters["potential_min"]):
		return false
	if int(entry["interest"]) < int(filters.get("interest_min", 0)):
		return false
	match String(filters.get("visa", "")):
		"no":
			if bool(entry["visa"]):
				return false
		"yes":
			if not bool(entry["visa"]):
				return false
	if bool(filters.get("known_only", false)) and String(entry["ability"]["display"]) == Scouting.UNKNOWN:
		return false
	if bool(filters.get("new_only", false)) and not bool(entry.get("new", false)):
		return false
	return true


static func _in_range(value: int, low: int, high: int) -> bool:
	return (low <= 0 or value >= low) and (high <= 0 or value <= high)


static func filter(entries: Array[Dictionary], filters: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for entry in entries:
		if matches(entry, filters):
			found.append(entry)
	return found


## The value a column sorts on (a band's middle for ratings - unknown last - and the label for text).
static func sort_value(entry: Dictionary, key: String) -> Variant:
	match key:
		"ability", "potential":
			return float(entry[key].get("stars", -1.0))
		"age", "height", "weight", "interest", "wage":
			return int(entry[key])
		"style":
			return style_label(String(entry["style"]))
	return String(entry.get(key, "")).to_lower()


static func sort(entries: Array[Dictionary], key: String, ascending: bool) -> void:
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var va: Variant = sort_value(a, key)
		var vb: Variant = sort_value(b, key)
		if va == vb:
			return String(a["name"]) < String(b["name"])
		return va < vb if ascending else va > vb
	)


## The distinct values of a text field among `entries`, sorted (for a drop-down's choices).
static func get_values(entries: Array[Dictionary], key: String) -> Array[String]:
	var seen: Dictionary = {}
	for entry in entries:
		var value: String = String(entry[key])
		if value != "":
			seen[value] = true
	var values: Array[String] = []
	values.assign(seen.keys())
	values.sort()
	return values


# --- Saved views (Settings "fa_saved_views") ---------------------------------------------------------------

static func get_saved_views() -> Array:
	return (Settings.get_value("fa_saved_views") as Array).duplicate(true)


## Saves (or replaces) a named view of `filters`.
static func save_view(view_name: String, filters: Dictionary) -> void:
	var clean: String = view_name.strip_edges()
	if clean == "":
		return
	var views: Array = get_saved_views()
	for view in views.duplicate():
		if String(view["name"]) == clean:
			views.erase(view)
	views.append({"name": clean, "filters": filters.duplicate()})
	Settings.set_value("fa_saved_views", views)


static func delete_view(view_name: String) -> void:
	var views: Array = get_saved_views()
	for view in views.duplicate():
		if String(view["name"]) == view_name:
			views.erase(view)
	Settings.set_value("fa_saved_views", views)
