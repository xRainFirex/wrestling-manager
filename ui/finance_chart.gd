extends Control
class_name FinanceChart

## A chart of the promotion's money, drawn in code. It has two modes:
##
## BARS (set_data): one bar per month of profit and loss, green above the zero line for a profit and red below it for a loss, with the amount
## over each bar and the month name underneath.
##
## LINES (set_series): a trend graph of several money streams over the last months - one coloured line per stream, a money scale on the left,
## month names underneath, and a tooltip listing every line's value for the month the mouse is over. Screens switch lines on and off by calling
## set_series again with fewer series.
##
## Usage:
##   var chart := FinanceChart.new()
##   chart.custom_minimum_size = Vector2(0, 300)
##   chart.set_data([12000, -3400], ["January 2026", "February 2026"])
##   chart.set_series([{"name": "Merch", "color": Color.PURPLE, "values": [800, 950]}], ["January 2026", "February 2026"])

const VALUE_ROW: float = 26.0     # room above the plot for the amount labels
const LABEL_ROW: float = 30.0     # room below for the month names
const MIN_SLOTS: int = 6          # so a single bar doesn't fill the whole width
const LEFT_MARGIN: float = 78.0   # room for the money scale (lines mode)
const TOP_MARGIN: float = 14.0
const GRID_LINES: int = 4

var _values: Array[int] = []
var _labels: Array[String] = []
var _lines_mode: bool = false
## Lines mode: [{"name": String, "color": Color, "values": Array[int]}].
var _series: Array[Dictionary] = []
var _hover: int = -1
## Lines mode: how much of each label goes under the axis ("March 2026" -> "Mar"). (Phase 77) The Home screen's weekly cash graph uses
## 6 for "8 Jan" / "Today".
var label_chars: int = 3


func set_data(values: Array[int], labels: Array[String]) -> void:
	_lines_mode = false
	_values = values
	_labels = labels
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


## Lines mode. `series` is one Dictionary per line ({"name", "color", "values"}, one value per label); pass an empty array for a chart with nothing switched on.
func set_series(series: Array[Dictionary], labels: Array[String]) -> void:
	_lines_mode = true
	_series = series
	_labels = labels
	_hover = -1
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not _lines_mode or not event is InputEventMouseMotion:
		return
	var index: int = _index_at((event as InputEventMouseMotion).position.x)
	if index != _hover:
		_hover = index
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover != -1:
		_hover = -1
		queue_redraw()


func _draw() -> void:
	if _lines_mode:
		_draw_lines()
	else:
		_draw_bars()


# --- Bars ----------------------------------------------------------------------------------------

func _draw_bars() -> void:
	var font: Font = UITheme.body_font()

	if _values.is_empty():
		draw_string(
			font, Vector2(0.0, size.y / 2.0), "No completed months yet - this fills in on the 1st of each month.",
			HORIZONTAL_ALIGNMENT_LEFT, size.x, UITheme.SIZE_BODY, UITheme.TEXT_MUTED
		)
		return

	# Room is kept both above the plot (profit labels) and below it (loss
	# labels), so the amounts never run into the month names.
	var plot := Rect2(0.0, VALUE_ROW, size.x, size.y - VALUE_ROW * 2.0 - LABEL_ROW)

	# The scale runs from the biggest loss up to the biggest profit (always
	# including zero, so the baseline is always on the chart).
	var top: int = 0
	var bottom: int = 0
	for value in _values:
		top = maxi(top, value)
		bottom = mini(bottom, value)
	var span: float = float(maxi(top - bottom, 1))
	var zero_y: float = plot.position.y + plot.size.y * float(top) / span

	var slots: int = maxi(_values.size(), MIN_SLOTS)
	var slot_width: float = plot.size.x / slots
	var bar_width: float = minf(slot_width * 0.55, 90.0)

	draw_line(Vector2(0.0, zero_y), Vector2(size.x, zero_y), UITheme.BORDER, 2.0)

	for i in range(_values.size()):
		var value: int = _values[i]
		var slot_left: float = slot_width * i
		var bar_height: float = maxf(absf(float(value)) / span * plot.size.y, 2.0 if value != 0 else 0.0)
		var color: Color = UITheme.GREEN if value >= 0 else UITheme.RED
		var bar_x: float = slot_left + (slot_width - bar_width) / 2.0

		var bar_rect: Rect2
		var label_y: float
		if value >= 0:
			bar_rect = Rect2(bar_x, zero_y - bar_height, bar_width, bar_height)
			label_y = bar_rect.position.y - 8.0
		else:
			bar_rect = Rect2(bar_x, zero_y, bar_width, bar_height)
			label_y = bar_rect.end.y + 20.0
		draw_rect(bar_rect, color)

		draw_string(
			font, Vector2(slot_left, label_y), UITheme.money_short(value),
			HORIZONTAL_ALIGNMENT_CENTER, slot_width, UITheme.SIZE_SMALL, UITheme.toward_text(color, 0.15)
		)
		# "March 2026" -> "Mar"
		var month_text: String = _labels[i].substr(0, 3) if i < _labels.size() else ""
		draw_string(
			font, Vector2(slot_left, size.y - 6.0), month_text,
			HORIZONTAL_ALIGNMENT_CENTER, slot_width, UITheme.SIZE_SMALL, UITheme.TEXT_DIM
		)


# --- Lines ---------------------------------------------------------------------------------------

## The area the lines are drawn in.
func _plot_rect() -> Rect2:
	return Rect2(LEFT_MARGIN, TOP_MARGIN, size.x - LEFT_MARGIN - 14.0, size.y - TOP_MARGIN - LABEL_ROW)


## The x position of month `i` (a single month sits in the middle).
func _x_of(i: int, plot: Rect2) -> float:
	var count: int = _labels.size()
	return plot.position.x + (plot.size.x * float(i) / float(count - 1) if count > 1 else plot.size.x / 2.0)


## Which month is nearest to an x position, or -1 if there is nothing to point at.
func _index_at(x: float) -> int:
	var count: int = _labels.size()
	if count == 0 or _series.is_empty():
		return -1
	var plot: Rect2 = _plot_rect()
	var best: int = 0
	var best_distance: float = INF
	for i in range(count):
		var distance: float = absf(_x_of(i, plot) - x)
		if distance < best_distance:
			best_distance = distance
			best = i
	return best


## A round number at or above `value` for the top of the scale: 1, 2, 2.5, 5 or 10 times a power of ten.
static func nice_ceiling(value: float) -> float:
	if value <= 0.0:
		return 1.0
	var magnitude: float = pow(10.0, floor(log(value) / log(10.0)))
	var fraction: float = value / magnitude
	for step in [1.0, 2.0, 2.5, 5.0, 10.0]:
		if fraction <= step:
			return step * magnitude
	return 10.0 * magnitude


func _draw_lines() -> void:
	var font: Font = UITheme.body_font()
	var months: int = _labels.size()
	if months == 0:
		draw_string(font, Vector2(0.0, size.y / 2.0), "No completed months yet - this fills in on the 1st of each month.", HORIZONTAL_ALIGNMENT_LEFT, size.x, UITheme.SIZE_BODY, UITheme.TEXT_MUTED)
		return
	if _series.is_empty():
		draw_string(font, Vector2(0.0, size.y / 2.0), "Switch on at least one line above to see its trend.", HORIZONTAL_ALIGNMENT_LEFT, size.x, UITheme.SIZE_BODY, UITheme.TEXT_MUTED)
		return

	# The scale: from zero (or the lowest value, if something is a loss) up to a round number above the highest.
	var high: float = 0.0
	var low: float = 0.0
	for line in _series:
		for value in line["values"]:
			high = maxf(high, float(value))
			low = minf(low, float(value))
	var top_value: float = nice_ceiling(high)
	var bottom_value: float = -nice_ceiling(-low) if low < 0.0 else 0.0
	var span: float = maxf(top_value - bottom_value, 1.0)

	var plot: Rect2 = _plot_rect()
	for i in range(GRID_LINES + 1):
		var fraction: float = float(i) / GRID_LINES
		var y: float = plot.end.y - plot.size.y * fraction
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), UITheme.BORDER, 1.0)
		draw_string(font, Vector2(0.0, y + 5.0), UITheme.money_short(int(round(bottom_value + span * fraction))), HORIZONTAL_ALIGNMENT_RIGHT, LEFT_MARGIN - 10.0, UITheme.SIZE_SMALL, UITheme.TEXT_DIM)
	if bottom_value < 0.0:
		var zero_y: float = plot.end.y - plot.size.y * (0.0 - bottom_value) / span
		draw_line(Vector2(plot.position.x, zero_y), Vector2(plot.end.x, zero_y), UITheme.TEXT_MUTED, 2.0)

	for i in range(months):
		var x: float = _x_of(i, plot)
		draw_string(font, Vector2(x - 36.0, size.y - 8.0), _labels[i].substr(0, label_chars), HORIZONTAL_ALIGNMENT_CENTER, 72.0, UITheme.SIZE_SMALL, UITheme.TEXT if i == _hover else UITheme.TEXT_DIM)

	if _hover >= 0:
		var guide_x: float = _x_of(_hover, plot)
		draw_line(Vector2(guide_x, plot.position.y), Vector2(guide_x, plot.end.y), UITheme.TEXT_MUTED, 1.0)

	for line in _series:
		var color: Color = line["color"]
		var values: Array = line["values"]
		var previous: Vector2 = Vector2.ZERO
		for i in range(mini(values.size(), months)):
			var point := Vector2(_x_of(i, plot), plot.end.y - plot.size.y * (float(values[i]) - bottom_value) / span)
			if i > 0:
				draw_line(previous, point, color, 3.0, true)
			previous = point
		for i in range(mini(values.size(), months)):
			var point := Vector2(_x_of(i, plot), plot.end.y - plot.size.y * (float(values[i]) - bottom_value) / span)
			draw_circle(point, 6.0 if i == _hover else 4.0, color)

	if _hover >= 0 and _hover < months:
		_draw_tooltip(font, plot)


## The box that follows the mouse: the month, then each line's value for it (biggest first).
func _draw_tooltip(font: Font, plot: Rect2) -> void:
	var entries: Array[Dictionary] = []
	for line in _series:
		var values: Array = line["values"]
		if _hover < values.size():
			entries.append({"name": String(line["name"]), "color": line["color"], "value": int(values[_hover])})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["value"]) > int(b["value"]))
	var row_height: float = 26.0
	var box_width: float = 250.0
	var box_height: float = 34.0 + row_height * entries.size()
	var guide_x: float = _x_of(_hover, plot)
	var box_x: float = guide_x + 16.0
	if box_x + box_width > size.x:
		box_x = guide_x - 16.0 - box_width
	var box_y: float = clampf(plot.position.y + 6.0, 0.0, maxf(size.y - box_height, 0.0))
	draw_rect(Rect2(box_x, box_y, box_width, box_height), Color(UITheme.BG_APP, 0.94))
	draw_rect(Rect2(box_x, box_y, box_width, box_height), UITheme.BORDER, false, 1.0)
	draw_string(font, Vector2(box_x + 12.0, box_y + 24.0), _labels[_hover], HORIZONTAL_ALIGNMENT_LEFT, box_width - 24.0, UITheme.SIZE_SMALL, UITheme.GOLD_LIGHT)
	for i in range(entries.size()):
		var y: float = box_y + 34.0 + row_height * i
		draw_circle(Vector2(box_x + 18.0, y + 12.0), 5.0, entries[i]["color"])
		draw_string(font, Vector2(box_x + 32.0, y + 18.0), String(entries[i]["name"]), HORIZONTAL_ALIGNMENT_LEFT, 120.0, UITheme.SIZE_SMALL, UITheme.TEXT_DIM)
		draw_string(font, Vector2(box_x + 32.0, y + 18.0), UITheme.money(int(entries[i]["value"])), HORIZONTAL_ALIGNMENT_RIGHT, box_width - 44.0, UITheme.SIZE_SMALL, UITheme.TEXT)
