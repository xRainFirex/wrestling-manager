extends Control
class_name PortraitView

## A round profile picture, drawn in code. Shows either one of the eight
## built-in avatars (a coloured head-and-shoulders silhouette) or the player's
## uploaded image, with a ring around it - gold when `selected`.
##
## Usage:
##   var view := PortraitView.new()
##   view.custom_minimum_size = Vector2(96, 96)
##   view.show_profile(GameState.player)      # or view.show_preset(3)
##
## Click handling is left to whoever uses it: connect to `gui_input`, and turn
## on `clickable` to get the pointing-hand cursor.

const PRESET_COLORS: Array[Color] = [
	Color("#d4a017"), Color("#4aa3ff"), Color("#e5534b"), Color("#35c2b5"),
	Color("#a882ff"), Color("#4cc98a"), Color("#f0873a"), Color("#ff7eb6"),
]

var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()

var clickable: bool = false:
	set(value):
		clickable = value
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if value else Control.CURSOR_ARROW
		mouse_filter = Control.MOUSE_FILTER_STOP if value else Control.MOUSE_FILTER_IGNORE

var _preset: int = 0
var _texture: Texture2D = null
## (Phase 98) Whose silhouette a drawn avatar is (PlayerProfile.GENDERS): "Male" (short hair, broad shoulders), "Female" (long hair
## framing the face, narrower shoulders) or "Non-Binary" (a swept side fringe, in between).
var _gender: String = "Male"


## Shows whatever portrait this profile has chosen.
func show_profile(profile: PlayerProfile) -> void:
	_preset = profile.portrait_preset
	_gender = profile.gender
	_texture = profile.get_custom_texture()
	queue_redraw()


## Shows one of the drawn avatars - (phase 98) as `gender`'s silhouette ("" keeps the current one).
func show_preset(index: int, gender: String = "") -> void:
	_preset = index
	if gender != "":
		_gender = gender
	_texture = null
	queue_redraw()


func get_gender() -> String:
	return _gender


## Shows an arbitrary texture directly (a wrestler's or a promotion's picture - see
## Wrestler.get_portrait_texture / Promotion.get_logo_texture). null falls back to a drawn avatar
## using whatever preset was last set (index 0 by default).
func show_texture(tex: Texture2D) -> void:
	_texture = tex
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size / 2.0
	var radius: float = minf(size.x, size.y) / 2.0 - 4.0

	if _texture != null:
		# The uploaded image, clipped to a circle: a polygon around the circle
		# whose corners map onto the matching spot in the picture.
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in range(64):
			var angle: float = TAU * i / 64.0
			var point: Vector2 = center + Vector2(cos(angle), sin(angle)) * radius
			points.append(point)
			uvs.append((point - (center - Vector2(radius, radius))) / (radius * 2.0))
		draw_colored_polygon(points, Color.WHITE, uvs, _texture)
	else:
		var accent: Color = PRESET_COLORS[_preset % PRESET_COLORS.size()]
		draw_circle(center, radius, accent.darkened(0.6))

		var figure_color: Color = accent.lightened(0.1)
		var hair_color: Color = accent.darkened(0.25)
		var head_centre: Vector2 = center + Vector2(0.0, -radius * 0.2)
		# (Phase 98) Long hair sits behind the head and falls to the shoulders.
		if _gender == "Female":
			var hair := PackedVector2Array()
			for i in range(0, 25):
				var angle: float = PI + PI * i / 24.0
				hair.append(head_centre + Vector2(cos(angle) * radius * 0.42, sin(angle) * radius * 0.42))
			hair.append(head_centre + Vector2(radius * 0.46, radius * 0.62))
			hair.append(head_centre + Vector2(-radius * 0.46, radius * 0.62))
			draw_colored_polygon(hair, hair_color)
		# Head
		draw_circle(head_centre, radius * 0.33, figure_color)
		# Shoulders: the top half of a wide ellipse (narrower for a woman), each point pulled inside the circle so it never spills past
		# the edge.
		var shoulder_width: float = {"Female": 0.7, "Non-Binary": 0.76}.get(_gender, 0.82)
		var shoulders := PackedVector2Array()
		for i in range(0, 25):
			var angle: float = PI + PI * i / 24.0
			var point: Vector2 = center + Vector2(cos(angle) * radius * shoulder_width, sin(angle) * radius * 0.55 + radius * 0.95)
			shoulders.append(center + (point - center).limit_length(radius))
		shoulders.append(center + Vector2(radius * shoulder_width, radius * 1.2).limit_length(radius))
		shoulders.append(center + Vector2(-radius * shoulder_width, radius * 1.2).limit_length(radius))
		draw_colored_polygon(shoulders, figure_color)
		# Hair on top: a cap (the top half of the head) for short hair; for Non-Binary (a long swept fringe) and Female (a short one) the
		# cap closes through a point below its left side, so the hair sweeps across the forehead. The arc runs left to right over the top
		# and the fringe point sits under the chord, so the outline never crosses itself.
		var cap := PackedVector2Array()
		var fringe_drop: float = {"Non-Binary": 0.2, "Female": 0.08}.get(_gender, 0.0)
		for i in range(0, 17):
			var angle: float = PI + PI * i / 16.0
			cap.append(head_centre + Vector2(cos(angle) * radius * 0.35, sin(angle) * radius * 0.35))
		if fringe_drop > 0.0:
			cap.append(head_centre + Vector2(-radius * 0.08, radius * fringe_drop))
		draw_colored_polygon(cap, hair_color)

	var ring_color: Color = UITheme.GOLD if selected else UITheme.BORDER
	draw_arc(center, radius, 0.0, TAU, 96, ring_color, 5.0 if selected else 2.0, true)
