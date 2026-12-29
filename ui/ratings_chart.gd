extends Control
class_name RatingsChart

## A small line chart of weekly TV ratings, drawn in code: one line per promotion across the last few weeks, with the
## rating scale on the left and the week labels underneath. A week with no rating leaves a gap in that line. Your own line is
## thicker. Drawn like FinanceChart.
##
## Usage:
##   var chart := RatingsChart.new()
##   chart.custom_minimum_size = Vector2(0, 300)
##   chart.set_data({"You": [2.1, 2.3], "Rival": [1.8, -1.0]}, {"You": Color.GOLD, "Rival": Color.RED}, ["9 Feb", "16 Feb"], "You")

const LEFT_MARGIN: float = 52.0
const BOTTOM_MARGIN: float = 30.0
const TOP_MARGIN: float = 12.0
const GRID_LINES: int = 4

var _series: Dictionary = {}       # name -> Array[float] (-1 = no rating that week)
var _colors: Dictionary = {}       # name -> Color
var _labels: Array[String] = []
var _highlight: String = ""


func set_data(series: Dictionary, colors: Dictionary, labels: Array[String], highlight: String = "") -> void:
	_series = series
	_colors = colors
	_labels = labels
	_highlight = highlight
	queue_redraw()


func _draw() -> void:
	var font: Font = UITheme.body_font()
	var weeks: int = _labels.size()
	if weeks == 0 or _series.is_empty():
		draw_string(font, Vector2(0.0, size.y / 2.0), "No ratings yet - the first week is written on Monday.", HORIZONTAL_ALIGNMENT_LEFT, size.x, UITheme.SIZE_BODY, UITheme.TEXT_MUTED)
		return

	var top_value: float = 1.0
	for name in _series:
		for value in _series[name]:
			top_value = maxf(top_value, float(value))
	top_value = ceilf(top_value * 1.1 * 2.0) / 2.0

	var plot := Rect2(LEFT_MARGIN, TOP_MARGIN, size.x - LEFT_MARGIN - 8.0, size.y - TOP_MARGIN - BOTTOM_MARGIN)
	for i in range(GRID_LINES + 1):
		var fraction: float = float(i) / GRID_LINES
		var y: float = plot.end.y - plot.size.y * fraction
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), UITheme.BORDER, 1.0)
		draw_string(font, Vector2(0.0, y + 5.0), "%.1f" % (top_value * fraction), HORIZONTAL_ALIGNMENT_RIGHT, LEFT_MARGIN - 8.0, UITheme.SIZE_SMALL, UITheme.TEXT_DIM)

	var step: float = plot.size.x / maxf(weeks - 1, 1)
	for i in range(weeks):
		var x: float = plot.position.x + (step * i if weeks > 1 else plot.size.x / 2.0)
		draw_string(font, Vector2(x - 30.0, size.y - 8.0), _labels[i], HORIZONTAL_ALIGNMENT_CENTER, 60.0, UITheme.SIZE_SMALL, UITheme.TEXT_DIM)

	# Rivals first, your line last so it sits on top.
	var order: Array = _series.keys()
	order.erase(_highlight)
	order.append(_highlight)
	for name in order:
		if not _series.has(name):
			continue
		var color: Color = _colors.get(name, UITheme.TEXT_DIM)
		var width: float = 4.0 if name == _highlight else 2.0
		var values: Array = _series[name]
		var previous: Vector2 = Vector2(-1.0, -1.0)
		for i in range(mini(values.size(), weeks)):
			var value: float = float(values[i])
			if value < 0.0:
				previous = Vector2(-1.0, -1.0)
				continue
			var point := Vector2(plot.position.x + (step * i if weeks > 1 else plot.size.x / 2.0), plot.end.y - plot.size.y * minf(value / top_value, 1.0))
			if previous.x >= 0.0:
				draw_line(previous, point, color, width, true)
			draw_circle(point, width + 1.0, color)
			previous = point
