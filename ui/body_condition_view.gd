extends Control
class_name BodyConditionView

## (Phase 74, redrawn in phase 121) A 2D anatomical chart of one wrestler's body health (Wrestler.body_health), drawn in code - no image
## files. The same person from the front and from behind, a man's figure or a woman's by Wrestler.gender (the shapes are BodyFigure's), each
## zone in a colour from the tier palette by how sound it is (zone_color: teal when healthy, through yellow and orange, down to dark red when
## critical). The torso shows on the front figure and the back on the one from behind; every other zone shows on both. Hovering a zone
## outlines it on both and shows a tooltip - "Left Leg: 22% - Torn ACL", or the zone's condition in a word.
##
## Arms and legs are one zone each in the data ("arms", "legs"): both sides show that value. An injury to an arm or a leg is pinned to one
## side (fixed per wrestler, see _injured_side) so the chart shows where it is.
##
## Usage:
##   var view := BodyConditionView.new()
##   view.custom_minimum_size = Vector2(300, 320)
##   view.set_wrestler(w)
##
## Godot concepts: _draw() is called whenever the control needs repainting (queue_redraw asks for it); _get_tooltip() lets a control give
## a different tooltip for each point under the mouse.

## The two figures are laid out side by side in a CHART_SIZE box, with a line of captions under them, and scaled to fit the control, centred.
const CHART_SIZE: Vector2 = Vector2(BodyFigure.WIDTH * 2.0 + 14.0, BodyFigure.HEIGHT + 14.0)
## Where each figure's middle line is in that box, front then back.
const MIDDLES: Array[float] = [BodyFigure.WIDTH / 2.0, BodyFigure.WIDTH * 1.5 + 14.0]
## Display zones: name -> the body_health key it reads.
const ZONE_KEYS: Dictionary = {
	"head": "head", "neck": "neck", "torso": "torso", "left_arm": "arms", "right_arm": "arms",
	"left_leg": "legs", "right_leg": "legs", "back": "back",
}
const ZONE_LABELS: Dictionary = {
	"head": "Head", "neck": "Neck", "torso": "Torso", "left_arm": "Left Arm", "right_arm": "Right Arm",
	"left_leg": "Left Leg", "right_leg": "Right Leg", "back": "Back",
}

var _wrestler: Wrestler = null
var _hovered: String = ""


func _init() -> void:
	custom_minimum_size = Vector2(200, 260)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():
		_hovered = ""
		queue_redraw()
	)
	resized.connect(queue_redraw)


func set_wrestler(w: Wrestler) -> void:
	_wrestler = w
	if w != null:
		w.ensure_body_health()
	queue_redraw()


## The tier palette for a zone: teal at 85+, green 80+, yellow 70+, orange 50+, red 30+, dark red below.
static func zone_color(value: int) -> Color:
	if value >= 85:
		return UITheme.TEAL
	if value >= 80:
		return UITheme.GREEN
	if value >= 70:
		return UITheme.YELLOW
	if value >= 50:
		return UITheme.ORANGE
	if value >= 30:
		return UITheme.RED
	return UITheme.RED_DARK


## The same bands in words.
static func zone_word(value: int) -> String:
	if value >= 85:
		return "Healthy"
	if value >= 70:
		return "Fatigued"
	if value >= 50:
		return "Bruised"
	if value >= 30:
		return "Battered"
	return "Critical"


## The zone's health (100 with no wrestler).
func get_zone_value(zone: String) -> int:
	if _wrestler == null:
		return 100
	return _wrestler.get_body_part_condition(String(ZONE_KEYS[zone]))


## The injury in this display zone ("" if none): the wrestler's injury when it is in this zone's body part - and, for an arm or a leg,
## on this side.
func get_zone_injury(zone: String) -> String:
	if _wrestler == null or not _wrestler.is_injured or _wrestler.injury_name == "":
		return ""
	if _wrestler.injury_part != String(ZONE_KEYS[zone]):
		return ""
	if zone.ends_with("_arm") or zone.ends_with("_leg"):
		if not zone.begins_with(_injured_side()):
			return ""
	return _wrestler.injury_name


## "Left Leg: 22% - Torn ACL" / "Torso: 75% - Fatigued".
func describe_zone(zone: String) -> String:
	var value: int = get_zone_value(zone)
	var injury: String = get_zone_injury(zone)
	return "%s: %d%% - %s" % [ZONE_LABELS[zone], value, injury if injury != "" else zone_word(value)]


## The display zone under a point of the control ("" if none).
func get_zone_at(at_position: Vector2) -> String:
	var local: Vector2 = (at_position - _offset()) / _scale()
	for side in range(MIDDLES.size()):
		var parts: Array = BodyFigure.get_parts(_gender(), side == 1)
		# Last painted is on top, so look from the end. Hair has no zone of its own.
		for i in range(parts.size() - 1, -1, -1):
			if parts[i]["zone"] != "" and Geometry2D.is_point_in_polygon(local - Vector2(MIDDLES[side], 0), parts[i]["outline"]):
				return parts[i]["zone"]
	return ""


func _get_tooltip(at_position: Vector2) -> String:
	var zone: String = get_zone_at(at_position)
	return describe_zone(zone) if zone != "" else ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var zone: String = get_zone_at(event.position)
		if zone != _hovered:
			_hovered = zone
			queue_redraw()


func _draw() -> void:
	var scale_factor: float = _scale()
	for side in range(MIDDLES.size()):
		var origin: Vector2 = _offset() + Vector2(MIDDLES[side], 0) * scale_factor
		var parts: Array = BodyFigure.get_parts(_gender(), side == 1)
		for part in parts:
			_draw_part(part, origin, scale_factor)
		# The injury crosses go on top of the whole figure.
		for part in parts:
			if part["zone"] != "" and get_zone_injury(part["zone"]) != "":
				_draw_cross(_centre_of(_placed(part["outline"], origin, scale_factor)), maxf(9.0 * scale_factor, 6.0))
		var font: Font = get_theme_default_font()
		var font_size: int = maxi(int(11 * scale_factor), 9)
		var caption: String = "BACK" if side == 1 else "FRONT"
		# Centred under the figure by its real width (the minimum font size can be wider than the scaled one).
		var caption_width: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, origin + Vector2(-caption_width / 2.0, (CHART_SIZE.y - 2.0) * scale_factor), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UITheme.TEXT_DIM)


## One part of a figure: its health colour (a plain slate for hair) times the light on each point, then its outline - white while hovered, red
## when injured. The outline is drawn with the part, not on top of the figure, so the trunk still covers the top of a thigh.
func _draw_part(part: Dictionary, origin: Vector2, scale_factor: float) -> void:
	var zone: String = part["zone"]
	var base: Color = zone_color(get_zone_value(zone)) if zone != "" else UITheme.TEXT_MUTED.darkened(0.35)
	var colors := PackedColorArray()
	for light in part["light"]:
		# Past full brightness it goes towards white, like a highlight on skin.
		colors.append(base.darkened(1.0 - light) if light <= 1.0 else base.lightened(light - 1.0))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), part["indices"], _placed(part["points"], origin, scale_factor), colors)
	var outline: PackedVector2Array = _closed(_placed(part["outline"], origin, scale_factor))
	if zone != "" and zone == _hovered:
		draw_polyline(outline, UITheme.TEXT, 2.5, true)
	elif zone != "" and get_zone_injury(zone) != "":
		draw_polyline(outline, UITheme.RED, 2.5, true)
	else:
		# A thin darker edge smooths the mesh's jagged border and separates an arm from the ribs behind it.
		draw_polyline(outline, base.darkened(0.55), 1.0, true)


## A white cross in a dark red disc: where the injury is. White in the light theme too, whose text colour would vanish on the red.
func _draw_cross(centre: Vector2, radius: float) -> void:
	draw_circle(centre, radius, UITheme.RED_DARK, true, -1.0, true)
	draw_circle(centre, radius, Color.WHITE, false, 1.5, true)
	var arm: float = radius * 0.45
	draw_line(centre - Vector2(arm, arm), centre + Vector2(arm, arm), Color.WHITE, 2.0, true)
	draw_line(centre - Vector2(arm, -arm), centre + Vector2(arm, -arm), Color.WHITE, 2.0, true)


## Points from a figure's own space, scaled and moved to where it stands in the control.
func _placed(points: PackedVector2Array, origin: Vector2, scale_factor: float) -> PackedVector2Array:
	return Transform2D(0.0, Vector2(scale_factor, scale_factor), 0.0, origin) * points


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	points.append(points[0])
	return points


func _gender() -> String:
	return _wrestler.gender if _wrestler != null else "Male"


func _scale() -> float:
	return minf(size.x / CHART_SIZE.x, size.y / CHART_SIZE.y)


func _offset() -> Vector2:
	return (size - CHART_SIZE * _scale()) / 2.0


func _centre_of(points: PackedVector2Array) -> Vector2:
	var total := Vector2.ZERO
	for point in points:
		total += point
	return total / points.size()


## The side an arm or leg injury is shown on - fixed per wrestler, so it doesn't jump about between redraws.
func _injured_side() -> String:
	return "left" if hash(_wrestler.wrestler_name) % 2 == 0 else "right"

