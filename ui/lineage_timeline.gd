extends Control
class_name LineageTimeline

## A horizontal timeline of a title's championship history, drawn in code like RuntimeBar /
## FinanceChart: one segment per reign, its width sharing out the available space by how many
## days it lasted (with a floor, so even a short reign still shows and can be read), the champion's
## name across the top and how it ended (days, defences, the star rating of the match that won it -
## see Lineage.get_timeline) underneath. The current reign (if there is one) is gold and open-ended;
## past ones alternate blue/teal so neighbours are easy to tell apart.
##
## Usage:
##   var timeline := LineageTimeline.new()
##   timeline.set_title(title)

const SEGMENT_HEIGHT: float = 66.0
const LABEL_ROW: float = 20.0
const MIN_SEGMENT_WIDTH: float = 90.0
const GAP: float = 4.0

var _entries: Array[Dictionary] = []


func _init() -> void:
	custom_minimum_size = Vector2(0, LABEL_ROW + SEGMENT_HEIGHT + 8.0)


func set_title(title: Title) -> void:
	_entries = Lineage.get_timeline(title)
	custom_minimum_size.x = maxf(0.0, MIN_SEGMENT_WIDTH * _entries.size() + GAP * maxi(_entries.size() - 1, 0))
	queue_redraw()


## `text` clipped to fit `max_width` pixels at `size`, with an ellipsis if it had to be.
static func _fit(font: Font, text: String, size: int, max_width: float) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= max_width:
		return text
	var clipped: String = text
	while clipped.length() > 1 and font.get_string_size(clipped + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_width:
		clipped = clipped.substr(0, clipped.length() - 1)
	return clipped + "…"


func _draw() -> void:
	var font: Font = UITheme.body_font()
	if _entries.is_empty():
		draw_string(font, Vector2(4, LABEL_ROW), "No champion has been crowned yet.", HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.SIZE_SMALL, UITheme.TEXT_DIM)
		return

	var total_days: float = 0.0
	for entry in _entries:
		total_days += maxf(float(entry["days_held"]), 1.0)
	var available: float = maxf(size.x - GAP * (_entries.size() - 1), 1.0)
	var flex_total: float = maxf(available - MIN_SEGMENT_WIDTH * _entries.size(), 0.0)

	var x: float = 0.0
	for i in range(_entries.size()):
		var entry: Dictionary = _entries[i]
		var share: float = maxf(float(entry["days_held"]), 1.0) / total_days
		var width: float = MIN_SEGMENT_WIDTH + flex_total * share
		var is_current: bool = bool(entry["current"])
		var color: Color = UITheme.GOLD if is_current else (UITheme.BLUE if i % 2 == 0 else UITheme.TEAL)

		var rect := Rect2(x, LABEL_ROW, width - GAP, SEGMENT_HEIGHT)
		draw_rect(rect, Color(color.r, color.g, color.b, 0.28))
		draw_rect(rect, color, false, 2.0 if is_current else 1.0)

		var inner_width: float = rect.size.x - 12.0
		draw_string(font, Vector2(x + 6, LABEL_ROW + 18), _fit(font, String(entry["champion"]), UITheme.SIZE_SMALL, inner_width), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.SIZE_SMALL, UITheme.TEXT)
		var sub: String = "%s - %s" % [UITheme.plural(int(entry["days_held"]), "day"), UITheme.plural(int(entry["defences"]), "defence")]
		draw_string(font, Vector2(x + 6, LABEL_ROW + 36), _fit(font, sub, UITheme.SIZE_SMALL - 2, inner_width), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.SIZE_SMALL - 2, UITheme.TEXT_DIM)
		var rating: float = float(entry["won_rating"])
		var footer: String = ("Won it with %s" % MatchEngine.format_star_rating(rating, false)) if rating > 0.0 else ("Ongoing" if is_current else String(entry["start_date"]))
		draw_string(font, Vector2(x + 6, LABEL_ROW + 52), _fit(font, footer, UITheme.SIZE_SMALL - 2, inner_width), HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.SIZE_SMALL - 2, color)

		x += width
