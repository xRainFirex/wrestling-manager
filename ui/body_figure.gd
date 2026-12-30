class_name BodyFigure
extends RefCounted

## (Phase 121) The human figures BodyConditionView draws: a man's and a woman's, each seen from the front and from behind. Shapes only - it knows
## nothing about wrestlers or colours.
##
## A part (an arm, the torso...) is a list of slices down the body, [y, left edge, right edge], measured from the middle of the figure. The
## slices are smoothed into a grid of points, each point is given a height towards you (round like a limb, plus MUSCLES raised or pressed in
## as soft bumps), and the light falling on that surface becomes one brightness per point. The view multiplies the health colour by it, so the
## figure looks solid at any size with no image files.
##
## Godot concept: a grid of triangles with one colour per corner is a mesh; the graphics card blends the colours in between.

## One figure's space; the middle line is at x = 0, so it runs from -WIDTH / 2 to WIDTH / 2.
const WIDTH: float = 134.0
const HEIGHT: float = 340.0
## Where the light comes from: up, to the left, and towards you.
const LIGHT: Vector3 = Vector3(-0.34, -0.46, 0.82)
## Points between two slices, and across a slice.
const STEPS: int = 5
const COLUMNS: int = 22

## The slices. Torso, neck, head and hair give half-widths ([y, half]); an arm or leg gives its inner and outer edge ([y, inner, outer])
## and is mirrored for the other side.
const OUTLINES: Dictionary = {
	"Male": {
		"head": [[13, 7], [14.5, 11.5], [18, 14.6], [24, 16.2], [32, 16], [39, 14.6], [45, 11.8], [50, 7.8], [52.5, 3]],
		"hair_front": [[4, 5], [6, 11.5], [10.5, 16.2], [17, 18.4], [24, 18.6], [29, 17.6], [32, 15]],
		"hair_back": [[4, 5], [6, 11.5], [10.5, 16.2], [18, 18.4], [27, 18.4], [35, 16.4], [41, 12.5], [44, 9]],
		"neck": [[42, 10.5], [52, 10.8], [59, 13], [65, 16], [70, 9], [72, 3]],
		"torso": [[54, 11], [59, 17], [64, 26], [69, 34], [77, 39], [90, 40.5], [104, 38], [119, 32.5], [134, 28.6], [147, 28.2], [160, 30.4], [171, 31], [179, 21], [187, 8], [190, 3]],
		"back": [[52, 11], [58, 17], [64, 26], [69, 34], [77, 39], [90, 41.5], [104, 39.5], [119, 33], [134, 28.6], [147, 28.2], [160, 31], [172, 32], [182, 31], [189, 26], [193.5, 14]],
		"arm": [[66.5, 36, 40], [67.7, 33, 44.6], [70.5, 31.4, 49], [77, 31.4, 53.6], [88, 33.6, 56], [98, 36, 55.6], [109, 37.4, 56], [120, 39.2, 56], [130, 41.4, 55.2], [138, 42.2, 56.4], [147, 43, 59.4], [157, 44.6, 60], [169, 47.4, 59.6], [180, 50, 58.8], [186, 50.8, 59], [193, 49.6, 61], [203, 50, 62.4], [212, 51.6, 62], [217.5, 53, 61], [220.5, 55.4, 59]],
		"leg": [[158, 1, 29], [175, 1.2, 32.4], [190, 1.8, 33.4], [206, 3, 32.6], [221, 5, 30.6], [235, 7.4, 28.2], [246, 9, 26.8], [256, 9.4, 26.6], [266, 8.4, 28.6], [278, 8.4, 29], [290, 10, 26.8], [302, 12, 23.8], [312, 12.6, 22.8], [320, 12, 25], [328, 11.2, 29.6], [333, 13.5, 28.5]],
	},
	"Female": {
		"head": [[14.5, 6.5], [16, 10.4], [19.5, 13.2], [26, 14.8], [34, 14.2], [41, 11.8], [47, 8.2], [51.5, 4.8], [53.5, 2]],
		"hair_front": [[5, 5], [7, 11.5], [12, 16.4], [20, 18.6], [32, 18.8], [44, 19.6], [56, 20], [65, 17.5], [70, 12], [72, 7]],
		"hair_back": [[5, 5], [7, 11.5], [12, 16.4], [20, 18.6], [32, 18.8], [44, 19.4], [57, 19.4], [68, 17], [75, 12], [78, 7]],
		"neck": [[43, 7.2], [53, 7.2], [60, 8.8], [66, 11], [70.5, 7], [73, 2]],
		"torso": [[57, 7], [62, 13], [67, 22], [72, 27.6], [79, 29.6], [89, 30], [99, 29.4], [109, 26], [120, 22], [130, 20.8], [141, 23.6], [153, 29], [165, 32.8], [172, 32.6], [180, 21], [188, 8], [191, 3]],
		"back": [[56, 7], [62, 13], [67, 22], [72, 27.6], [79, 29.6], [89, 30], [99, 28.4], [109, 25.4], [120, 22], [130, 20.8], [141, 23.6], [153, 29.2], [165, 33.4], [176, 34.6], [185, 32.6], [191, 26], [195.5, 13]],
		"arm": [[68.5, 28.6, 32], [69.8, 26, 35.4], [72.5, 24.6, 38.6], [79, 24.4, 41.6], [88, 26, 42.2], [98, 28.4, 41.8], [110, 31, 42.4], [122, 33.6, 43.6], [133, 36.2, 45.2], [143, 38.2, 47.8], [153, 40.2, 49.8], [166, 43.2, 51.4], [177, 45.6, 51.8], [183, 46.6, 52.4], [190, 46.2, 54.2], [200, 47, 55.8], [209, 48.4, 55.8], [214.5, 50, 55], [217.5, 51.8, 53.8]],
		"leg": [[158, 1, 30.5], [175, 1, 34.4], [190, 1.6, 34], [206, 3, 31.8], [221, 5, 28.8], [235, 7.4, 25.8], [246, 8.9, 23.9], [256, 9.2, 23.8], [266, 8.6, 25.6], [278, 8.8, 25.6], [290, 10.4, 23], [302, 12.4, 20.8], [312, 12.8, 20.4], [320, 12.2, 22.4], [328, 11.6, 26], [333, 13.6, 25]],
	},
}

## Soft bumps on the surface: [x, y, width, height, how far it stands out (minus = pressed in)]. Everything off the middle line is mirrored.
const MUSCLES: Dictionary = {
	"Male": {
		"head_front": [[6.4, 28.5, 3.6, 2.6, -2.4], [0, 34, 2.2, 5, 3.2], [0, 24, 10, 2.4, 1.2], [0, 42.4, 5, 1.1, -1.3], [0, 47.5, 4.5, 2.6, 1.4], [11, 37, 4, 7, -1.2]],
		"neck_front": [[6, 58, 2.4, 11, 2.2], [0, 60, 2.4, 6, -1.6]],
		"torso_front": [[18, 88, 14, 10.5, 5.4], [0, 90, 2, 13, -3], [17, 71.5, 13, 1.8, 1.8], [6.6, 112, 5, 4.6, 2.4], [6.6, 123.5, 5, 4.6, 2.4], [6.4, 135, 5, 5, 2.2], [6, 150, 5, 8, 1.4], [0, 126, 1.4, 22, -1.6], [0, 143, 1.6, 1.8, -2], [25, 130, 5, 13, 2.2], [30, 104, 5, 10, 2.2], [20, 166, 3, 10, -1.6]],
		"arm_front": [[42, 81, 7, 10, 3.6], [44, 108, 5, 12, 3.4], [41, 96, 5, 2.6, -1.6], [47, 132, 5, 3, -1.4], [52.5, 150, 3.6, 13, 2.4], [47, 153, 3, 11, 1.6], [59, 209, 0.8, 8, -0.9], [56.4, 210, 0.8, 8, -0.9], [53.8, 209, 0.8, 7, -0.9]],
		"leg_front": [[20, 204, 8, 28, 3.8], [28, 212, 4, 22, 2], [11, 229, 4.4, 9, 3.2], [25, 230, 3.6, 9, 2.2], [17.8, 248.5, 5, 6, 3.2], [17.8, 257, 5, 2, -1.4], [12.4, 272, 3.4, 14, 2], [25, 272, 3.2, 14, 1.8], [18.4, 285, 2, 24, 1.4]],
		"back": [[9, 73, 8, 11, 3.6], [19, 86, 9, 9, 3.8], [13, 97, 9, 3, -1.8], [26, 108, 8, 15, 4], [0, 112, 2.4, 40, -4.6], [6.5, 138, 4, 17, 2.8], [15.5, 173, 11.5, 12, 6], [0, 176, 1.8, 13, -5], [15, 157, 7, 3, -1.8]],
		"arm_back": [[43, 81, 7, 10, 3.6], [48, 104, 4, 12, 3], [41.5, 106, 3.6, 13, 2.6], [47, 135, 3, 3.4, 2], [51.5, 151, 4, 13, 2.4]],
		"leg_back": [[11.5, 218, 6, 24, 3.4], [23.5, 218, 6, 24, 3.4], [17.6, 250, 6, 5, -2.2], [12.8, 270, 4.8, 13, 4], [23.4, 268, 4.8, 13, 4], [18, 303, 2.2, 14, 2.6]],
	},
	"Female": {
		"head_front": [[5.8, 29.5, 3.4, 2.4, -2], [0, 35, 1.8, 4.6, 2.6], [0, 43, 4, 1.1, -1], [0, 48.6, 3.6, 2.4, 1]],
		"neck_front": [[4, 58, 1.8, 10, 1.2], [0, 61, 2, 5, -1.2]],
		"torso_front": [[13.4, 94, 10, 9.5, 6.6], [0, 96, 2.6, 10, -1.8], [13, 72.5, 11, 1.6, 1.5], [4.6, 122, 4, 13, 1.2], [0, 126, 1.2, 18, -1.3], [0, 144, 1.5, 1.7, -1.8], [17, 126, 4, 12, 1.2], [21, 165, 2.6, 10, -1.2]],
		"arm_front": [[33, 80, 5.6, 9, 2.4], [35, 107, 4, 12, 1.6], [40, 133, 4, 3, -1], [44.4, 150, 3.4, 12, 1.5], [53.4, 207, 0.7, 7, -0.7], [51.2, 207, 0.7, 7, -0.7]],
		"leg_front": [[20, 202, 9, 28, 3], [11, 230, 4, 9, 1.8], [16.4, 248.5, 4.6, 6, 2.6], [16.4, 257, 4.6, 2, -1], [12.4, 272, 3.4, 14, 1.2], [21.6, 272, 3, 14, 1.2], [16.4, 285, 1.8, 24, 1.1]],
		"back": [[13.5, 86, 7, 10, 2.8], [10, 97, 7, 3, -1.2], [0, 114, 2.2, 36, -3.8], [5.4, 138, 3.4, 15, 1.8], [16, 174, 12, 13, 8], [0, 178, 1.8, 13, -5.5], [9, 153, 1.8, 1.8, -1.4]],
		"arm_back": [[34, 80, 5.6, 9, 2.4], [35, 106, 4, 13, 1.8], [40, 135, 2.4, 3, 1.4], [44.6, 150, 3.4, 12, 1.4]],
		"leg_back": [[12, 218, 6, 24, 2.4], [22.5, 216, 6, 24, 2.4], [16.4, 250, 5, 5, -1.8], [12.8, 270, 4.2, 13, 3], [21.4, 268, 4.2, 13, 3], [16.6, 303, 1.8, 14, 2]],
	},
}

## How far a part bulges towards you for its width: a limb is nearly round, a chest much flatter.
const DEPTHS: Dictionary = {"head": 0.95, "hair": 0.95, "neck": 0.8, "torso": 0.5, "back": 0.42, "arm": 0.9, "leg": 0.85}

## Built once per gender and side, then shared by every chart on screen.
static var _cache: Dictionary = {}


## The parts of one figure in the order they are painted. Each is {"zone" (BodyConditionView's display zone, "" for hair), "outline"
## (PackedVector2Array), "points", "indices", "light" (one brightness per point)}. Anything but "Female" gets the man's figure.
static func get_parts(gender: String, from_behind: bool) -> Array:
	var body: String = "Female" if gender == "Female" else "Male"
	var key: String = body + ("|back" if from_behind else "|front")
	if not _cache.has(key):
		_cache[key] = _build(body, from_behind)
	return _cache[key]


static func _build(body: String, from_behind: bool) -> Array:
	var outlines: Dictionary = OUTLINES[body]
	var muscles: Dictionary = MUSCLES[body]
	var side: String = "_back" if from_behind else "_front"
	# The front figure faces you, so their left is on your right; seen from behind it is on your left.
	var right_side: String = "right_" if from_behind else "left_"
	var left_side: String = "left_" if from_behind else "right_"
	var parts: Array = []
	# From the front the hair is behind everything, and the head's rounded top makes the hairline; from behind it covers the head.
	if not from_behind:
		parts.append(_make_part("", _both_edges(outlines["hair_front"]), [], DEPTHS["hair"]))
	for limb in ["leg", "arm"]:
		var bumps: Array = muscles[limb + side]
		for mirrored in [false, true]:
			parts.append(_make_part((left_side if mirrored else right_side) + limb, _limb_edges(outlines[limb], mirrored), _mirror(bumps) if mirrored else bumps, DEPTHS[limb]))
	# The trunk goes over the thighs and under the shoulders, so it is painted between the legs and the arms.
	var trunk: String = "back" if from_behind else "torso"
	var trunk_bumps: Array = _both_sides(muscles["back"] if from_behind else muscles["torso_front"])
	parts.insert(parts.size() - 2, _make_part(trunk, _both_edges(outlines[trunk]), trunk_bumps, DEPTHS[trunk]))
	parts.append(_make_part("neck", _both_edges(outlines["neck"]), [] if from_behind else _both_sides(muscles["neck_front"]), DEPTHS["neck"]))
	parts.append(_make_part("head", _both_edges(outlines["head"]), [] if from_behind else _both_sides(muscles["head_front"]), DEPTHS["head"]))
	if from_behind:
		parts.append(_make_part("", _both_edges(outlines["hair_back"]), [], DEPTHS["hair"]))
	return parts


static func _both_edges(slices: Array) -> Array:
	return slices.map(func(s): return Vector3(s[0], -s[1], s[1]))


static func _limb_edges(slices: Array, mirrored: bool) -> Array:
	return slices.map(func(s): return Vector3(s[0], -s[2], -s[1]) if mirrored else Vector3(s[0], s[1], s[2]))


static func _mirror(bumps: Array) -> Array:
	return bumps.map(func(b): return [-b[0], b[1], b[2], b[3], b[4]])


static func _both_sides(bumps: Array) -> Array:
	return bumps + _mirror(bumps.filter(func(b): return b[0] != 0))


## One part from its slices (Vector3: y, left edge, right edge).
static func _make_part(zone: String, slices: Array, bumps: Array, depth: float) -> Dictionary:
	var rows: Array[Vector3] = []
	for i in range(slices.size() - 1):
		for step in range(STEPS):
			rows.append(_between(slices, i, float(step) / STEPS))
	rows.append(slices[-1])
	var points := PackedVector2Array()
	var heights := PackedFloat32Array()
	for row in rows:
		var half: float = (row.z - row.y) / 2.0
		for column in range(COLUMNS + 1):
			# Evenly spaced angles rather than distances, so there are more points at the edges, where the surface turns away fastest.
			var across: float = -cos(PI * column / COLUMNS)
			var point := Vector2((row.y + row.z) / 2.0 + across * half, row.x)
			points.append(point)
			var height: float = half * depth * sqrt(maxf(1.0 - across * across, 0.0))
			for bump in bumps:
				var away := Vector2((point.x - bump[0]) / bump[2], (point.y - bump[1]) / bump[3])
				# Bumps fade out towards the edge, or the outline itself would look dented.
				height += bump[4] * exp(-away.length_squared()) * (1.0 - pow(absf(across), 6.0))
			heights.append(height)
	var light := PackedFloat32Array()
	var stride: int = COLUMNS + 1
	for r in range(rows.size()):
		for c in range(stride):
			light.append(_light_at(points, heights, r, c, rows.size(), stride))
	if zone.ends_with("_arm"):
		_blend_shoulder(light, rows, stride)
	var indices := PackedInt32Array()
	for r in range(rows.size() - 1):
		for c in range(COLUMNS):
			var at: int = r * stride + c
			indices.append_array([at, at + 1, at + stride, at + 1, at + stride + 1, at + stride])
	var outline := PackedVector2Array()
	for row in rows:
		outline.append(Vector2(row.z, row.x))
	for i in range(rows.size() - 1, -1, -1):
		outline.append(Vector2(rows[i].y, rows[i].x))
	return {"zone": zone, "outline": outline, "points": points, "indices": indices, "light": light}


## An arm is round, so its inner edge falls into shadow - right for the forearm, but at the shoulder it made the arm look bolted on. Up there the
## inner half keeps the brightness of the arm's middle, fading back to normal by the armpit.
static func _blend_shoulder(light: PackedFloat32Array, rows: Array[Vector3], stride: int) -> void:
	var middle: int = stride / 2
	for r in range(rows.size()):
		var share: float = 1.0 - smoothstep(84.0, 104.0, rows[r].x)
		for c in range(stride):
			var is_inner: bool = c < middle if rows[r].y > 0.0 else c > middle
			if is_inner:
				var at: int = r * stride + c
				light[at] = lerpf(light[at], light[r * stride + middle], share)


## A smooth curve through the slices (a Catmull-Rom spline), `t` of the way from slice i to the next.
static func _between(slices: Array, i: int, t: float) -> Vector3:
	var before: Vector3 = slices[maxi(i - 1, 0)]
	var after: Vector3 = slices[mini(i + 2, slices.size() - 1)]
	return (slices[i] as Vector3).cubic_interpolate(slices[i + 1], before, after, t)


## How brightly this point is lit, about 0.35 (turned away) to 1.15 (facing the light): the slope of the surface around it against LIGHT.
static func _light_at(points: PackedVector2Array, heights: PackedFloat32Array, r: int, c: int, row_count: int, stride: int) -> float:
	var left: int = r * stride + maxi(c - 1, 0)
	var right: int = r * stride + mini(c + 1, stride - 1)
	var up: int = maxi(r - 1, 0) * stride + c
	var down: int = mini(r + 1, row_count - 1) * stride + c
	var along := Vector3(points[right].x - points[left].x, points[right].y - points[left].y, heights[right] - heights[left])
	var downward := Vector3(points[down].x - points[up].x, points[down].y - points[up].y, heights[down] - heights[up])
	var normal: Vector3 = along.cross(downward).normalized()
	return 0.36 + 0.79 * maxf(normal.dot(LIGHT.normalized()), 0.0)
