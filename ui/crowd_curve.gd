extends Control
class_name CrowdCurve

## How the crowd reacted across a night, drawn in code like FinanceChart and RatingsChart: one point per match or post-match angle in card order, joined by a line, on a
## 0-5 star scale. Matches are dots (coloured by how hot the crowd was), angles are purple diamonds and the main event has a gold ring. The peak and the low are
## labelled, and each point has its crowd rating over it and its name (Match 1, Main event, angle kind) under it.
##
## Usage:
##   var curve := CrowdCurve.new()
##   curve.custom_minimum_size = Vector2(0, 220)
##   curve.set_data(show.report["curve"])      # [{"label", "crowd", "kind", "main"}, ...]

const LEFT_MARGIN: float = 34.0
const TOP_MARGIN: float = 26.0
const BOTTOM_MARGIN: float = 34.0

var _points: Array[Dictionary] = []


func set_data(points: Array) -> void:
	_points = []
	for point in points:
		_points.append(point)
	queue_redraw()


func _draw() -> void:
	var font: Font = UITheme.body_font()
	if _points.is_empty():
		draw_string(font, Vector2(0.0, size.y / 2.0), "The crowd's reaction is recorded when a show is run.", HORIZONTAL_ALIGNMENT_LEFT, size.x, UITheme.SIZE_BODY, UITheme.TEXT_MUTED)
		return
	var plot := Rect2(LEFT_MARGIN, TOP_MARGIN, size.x - LEFT_MARGIN - 20.0, size.y - TOP_MARGIN - BOTTOM_MARGIN)
	for stars in range(6):
		var y: float = plot.end.y - plot.size.y * float(stars) / 5.0
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), UITheme.BORDER, 1.0)
		draw_string(font, Vector2(0.0, y + 5.0), str(stars), HORIZONTAL_ALIGNMENT_RIGHT, LEFT_MARGIN - 8.0, UITheme.SIZE_SMALL, UITheme.TEXT_DIM)

	var count: int = _points.size()
	var positions: Array[Vector2] = []
	var peak_index: int = 0
	var low_index: int = 0
	for i in range(count):
		var x: float = plot.position.x + (plot.size.x * (float(i) + 0.5) / float(count))
		var value: float = clampf(float(_points[i]["crowd"]), 0.0, 5.0)
		positions.append(Vector2(x, plot.end.y - plot.size.y * value / 5.0))
		if float(_points[i]["crowd"]) > float(_points[peak_index]["crowd"]):
			peak_index = i
		if float(_points[i]["crowd"]) < float(_points[low_index]["crowd"]):
			low_index = i
	for i in range(1, count):
		draw_line(positions[i - 1], positions[i], UITheme.GOLD_DARK, 3.0, true)

	for i in range(count):
		var point: Dictionary = _points[i]
		var value: float = float(point["crowd"])
		var color: Color = UITheme.tier_color(clampi(int(round(value)) - 1, 0, 4))
		var at: Vector2 = positions[i]
		if String(point["kind"]) == "angle":
			var diamond := PackedVector2Array([at + Vector2(0, -8), at + Vector2(8, 0), at + Vector2(0, 8), at + Vector2(-8, 0)])
			draw_colored_polygon(diamond, UITheme.PURPLE)
		else:
			draw_circle(at, 7.0, color)
			if bool(point["main"]):
				draw_arc(at, 11.0, 0.0, TAU, 24, UITheme.GOLD, 2.0)
		# The rating over the point (the peak and the low in a stronger colour), the name under the axis.
		var emphasise: bool = count > 2 and (i == peak_index or i == low_index) and float(_points[peak_index]["crowd"]) != float(_points[low_index]["crowd"])
		draw_string(font, Vector2(at.x - 30.0, at.y - 14.0), "%.2f" % value, HORIZONTAL_ALIGNMENT_CENTER, 60.0, UITheme.SIZE_SMALL, UITheme.TEXT if emphasise else UITheme.TEXT_DIM)
		var label: String = String(point["label"])
		draw_string(font, Vector2(at.x - 60.0, size.y - 8.0), label, HORIZONTAL_ALIGNMENT_CENTER, 120.0, UITheme.SIZE_SMALL, UITheme.GOLD_LIGHT if bool(point["main"]) else UITheme.TEXT_DIM)
