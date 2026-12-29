extends Control
class_name BodyConditionView

## (Phase 74) A 2D anatomical chart of one wrestler's body health (Wrestler.body_health), drawn in code - no image files. A front-facing
## figure made of seven zones (head, neck, torso, both arms, both legs) plus a separate strip for the back, each filled with a colour from
## the tier palette by how sound it is (zone_color: teal when healthy, through yellow and orange, down to dark red when critical). Hovering a
## zone outlines it and shows a tooltip - "Left Leg: 22% - Torn ACL", or the zone's condition in a word.
##
## Arms and legs are one zone each in the data ("arms", "legs"): both sides show that value. An injury to an arm or a leg is pinned to one
## side (fixed per wrestler, see _injured_side) so the chart shows where it is.
##
## Usage:
##   var view := BodyConditionView.new()
##   view.custom_minimum_size = Vector2(200, 320)
##   view.set_wrestler(w)
##
## Godot concepts: _draw() is called whenever the control needs repainting (queue_redraw asks for it); _get_tooltip() lets a control give
## a different tooltip for each point under the mouse.

## The figure is laid out in a FIGURE_SIZE box and scaled to fit the control, centred.
const FIGURE_SIZE: Vector2 = Vector2(210, 340)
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
var _shapes: Dictionary = {}   # zone -> PackedVector2Array in figure space


func _init() -> void:
	custom_minimum_size = Vector2(160, 260)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_shapes = _build_shapes()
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
	# The head is drawn over the neck, and the arms over nothing else, so the order only matters for the head.
	for zone in ["head", "neck", "torso", "left_arm", "right_arm", "left_leg", "right_leg", "back"]:
		if Geometry2D.is_point_in_polygon(local, _shapes[zone]):
			return zone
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
	var offset: Vector2 = _offset()
	for zone in ["back", "left_leg", "right_leg", "torso", "left_arm", "right_arm", "neck", "head"]:
		var points := PackedVector2Array()
		for point in _shapes[zone]:
			points.append(offset + point * scale_factor)
		draw_colored_polygon(points, zone_color(get_zone_value(zone)))
		var outline := points.duplicate()
		outline.append(points[0])
		var injured: bool = get_zone_injury(zone) != ""
		var edge: Color = UITheme.TEXT if zone == _hovered else (UITheme.RED if injured else UITheme.BG_APP)
		draw_polyline(outline, edge, 2.5 if (zone == _hovered or injured) else 1.5, true)
		if injured:
			# A cross marks where the injury is.
			var centre: Vector2 = _centre_of(points)
			var arm: float = 6.0 * scale_factor
			draw_line(centre - Vector2(arm, arm), centre + Vector2(arm, arm), UITheme.TEXT, 2.0)
			draw_line(centre - Vector2(arm, -arm), centre + Vector2(arm, -arm), UITheme.TEXT, 2.0)
	# The back strip's caption.
	var font: Font = get_theme_default_font()
	var font_size: int = maxi(int(11 * scale_factor), 9)
	# Centred over the strip by its real width (the minimum font size can be wider than the scaled strip).
	var caption_width: float = font.get_string_size("BACK", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, offset + Vector2(186, 64) * scale_factor - Vector2(caption_width / 2.0, 0), "BACK", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UITheme.TEXT_DIM)
	draw_string(font, offset + Vector2(36, 338) * scale_factor, "R", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UITheme.TEXT_MUTED)
	draw_string(font, offset + Vector2(114, 338) * scale_factor, "L", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UITheme.TEXT_MUTED)


func _scale() -> float:
	return minf(size.x / FIGURE_SIZE.x, size.y / FIGURE_SIZE.y)


func _offset() -> Vector2:
	return (size - FIGURE_SIZE * _scale()) / 2.0


func _centre_of(points: PackedVector2Array) -> Vector2:
	var total := Vector2.ZERO
	for point in points:
		total += point
	return total / points.size()


## The side an arm or leg injury is shown on - fixed per wrestler, so it doesn't jump about between redraws.
func _injured_side() -> String:
	return "left" if hash(_wrestler.wrestler_name) % 2 == 0 else "right"


## The zones as polygons in figure space. The figure faces you, so their left arm and leg are on your right.
static func _build_shapes() -> Dictionary:
	var head := PackedVector2Array()
	for i in range(20):
		var angle: float = TAU * i / 20.0
		head.append(Vector2(80, 30) + Vector2(cos(angle) * 21, sin(angle) * 24))
	return {
		"head": head,
		"neck": PackedVector2Array([Vector2(71, 50), Vector2(89, 50), Vector2(91, 68), Vector2(69, 68)]),
		"torso": PackedVector2Array([Vector2(46, 70), Vector2(114, 70), Vector2(108, 130), Vector2(104, 178), Vector2(56, 178), Vector2(52, 130)]),
		"right_arm": PackedVector2Array([Vector2(26, 74), Vector2(44, 72), Vector2(48, 128), Vector2(38, 182), Vector2(22, 180), Vector2(26, 128)]),
		"left_arm": PackedVector2Array([Vector2(116, 72), Vector2(134, 74), Vector2(134, 128), Vector2(138, 180), Vector2(122, 182), Vector2(112, 128)]),
		"right_leg": PackedVector2Array([Vector2(56, 182), Vector2(78, 182), Vector2(76, 260), Vector2(74, 328), Vector2(54, 328), Vector2(54, 260)]),
		"left_leg": PackedVector2Array([Vector2(82, 182), Vector2(104, 182), Vector2(106, 260), Vector2(106, 328), Vector2(86, 328), Vector2(84, 260)]),
		"back": PackedVector2Array([Vector2(168, 70), Vector2(204, 70), Vector2(202, 178), Vector2(170, 178)]),
	}
