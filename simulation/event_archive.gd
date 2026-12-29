extends RefCounted
class_name EventArchive

## THE EVENT ARCHIVE - pure logic, no UI, nothing extra is saved. Every completed show (not a cancelled one) as a row for the Events screen's Archive tab, with the filters
## and sorting it offers. A row is {"show": Show, "day": int, "year": int, "name", "type", "region", "attendance": int, "rating": float (TV rating, 0 = none), "stars": float, "mvp": String}.
## Clicking a row opens the full historical record: the event page of a completed show already shows the running order with every match's result, the show report (narrative,
## crowd curve, MVP) and the finances.

## Sortable columns: key -> the row field it sorts on.
const COLUMN_KEYS: Array[String] = ["day", "name", "type", "region", "attendance", "rating", "stars", "mvp"]
const ALL: String = "All"


## Every completed show as a row, newest first.
static func get_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for show in GameState.events:
		if not show.is_completed or show.is_cancelled:
			continue
		var mvp: String = ""
		if not show.report.is_empty() and not show.report.get("mvp", {}).is_empty():
			mvp = String(show.report["mvp"].get("name", ""))
		rows.append({
			"show": show, "day": show.scheduled_total_days, "year": get_year(show.scheduled_total_days), "name": show.show_name, "type": show.show_type,
			"region": Market.get_region(show), "attendance": int(show.finance_report.get("attendance", 0)), "rating": show.rating, "stars": show.stars, "mvp": mvp,
		})
	return sort_rows(rows, "day", false)


static func get_year(day: int) -> int:
	@warning_ignore("integer_division")
	return GameState.EPOCH_YEAR + day / 360


## The years there are completed shows in, newest first.
static func get_years(rows: Array[Dictionary]) -> Array[int]:
	var years: Array[int] = []
	for row in rows:
		if not years.has(int(row["year"])):
			years.append(int(row["year"]))
	years.sort()
	years.reverse()
	return years


## The distinct values of a text field (`type` or `region`) among the rows, sorted.
static func get_values(rows: Array[Dictionary], key: String) -> Array[String]:
	var values: Array[String] = []
	for row in rows:
		if not values.has(String(row[key])):
			values.append(String(row[key]))
	values.sort()
	return values


## The rows that pass the filters: `show_type` and `region` (ALL = any), `year` (0 = any) and `text` (part of the show's name or its MVP, any case).
static func filter_rows(rows: Array[Dictionary], show_type: String = ALL, region: String = ALL, year: int = 0, text: String = "") -> Array[Dictionary]:
	var needle: String = text.strip_edges().to_lower()
	var kept: Array[Dictionary] = []
	for row in rows:
		if show_type != ALL and row["type"] != show_type:
			continue
		if region != ALL and row["region"] != region:
			continue
		if year != 0 and int(row["year"]) != year:
			continue
		if needle != "" and not String(row["name"]).to_lower().contains(needle) and not String(row["mvp"]).to_lower().contains(needle):
			continue
		kept.append(row)
	return kept


## The rows sorted on a column key (see COLUMN_KEYS); ties go to the newer show, so the order is stable and predictable.
static func sort_rows(rows: Array[Dictionary], key: String, ascending: bool) -> Array[Dictionary]:
	var sorted: Array[Dictionary] = rows.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var value_a: Variant = a[key]
		var value_b: Variant = b[key]
		if value_a != value_b:
			return value_a < value_b if ascending else value_a > value_b
		if a["day"] != b["day"]:
			return a["day"] > b["day"]
		return String(a["name"]) < String(b["name"]))
	return sorted


## The averages across the rows shown, for the line under the filters: {"count", "attendance", "stars"}.
static func summarise(rows: Array[Dictionary]) -> Dictionary:
	var attendance: float = 0.0
	var stars: float = 0.0
	for row in rows:
		attendance += float(row["attendance"])
		stars += float(row["stars"])
	var count: int = rows.size()
	return {"count": count, "attendance": attendance / count if count > 0 else 0.0, "stars": stars / count if count > 0 else 0.0}
