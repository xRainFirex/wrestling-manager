extends Control
class_name WorldMapView

## (Phase 95) The world map of the Events screen's Market tab: the fourteen Market territories (Market.REGIONS) drawn in code from
## real coastlines and borders (WorldMapData, phase 119) - no image files - each filled with the colour of the promotion that owns the most of it (Market.get_market_share): your
## Promotion.accent_color, a rival's colour, or navy (UITheme.MAP_NEUTRAL) where the local independents still hold the most. The stronger its
## hold, the brighter the fill. Your home territory carries a gold dot.
##
## Hovering a territory outlines it in gold and floats an inspector card beside the cursor (who owns it, the shares, its appetite and
## saturation, the styles its crowd loves, its named venues). Clicking one selects it (a light gold outline) and emits region_selected.
##
## Usage:
##   var map := WorldMapView.new()
##   map.region_selected.connect(_on_region_selected)
##   map.refresh()          # after anything that changes the market
##   map.set_selected("Japan")
##
## Godot concepts: _draw() paints the control (queue_redraw asks for a repaint); a SIGNAL (region_selected) lets the screen react to a click
## without the map knowing about the screen; the hover card is an ordinary child PanelContainer with mouse_filter IGNORE, so it never steals
## the mouse from the map underneath.

signal region_selected(region_key: String)

## (Phase 119) The outlines. preload()ed rather than given a class_name, so the project needs no rescan to find it.
const MAP_DATA = preload("res://ui/world_map_data.gd")
## The map is laid out in a MAP_SIZE box and scaled to fit the control, centred. This is the DRAWING's own space: Market.REGIONS "at", which
## sets travel distances, is a separate flat map and is never drawn - so redrawing the world didn't change what a trip costs.
const MAP_SIZE: Vector2 = MAP_DATA.MAP_SIZE
## Short names drawn on the map itself.
const SHORT_NAMES: Dictionary = {
	"US East Coast": "US EAST", "US Midwest": "MIDWEST", "US South": "US SOUTH", "US West Coast": "US WEST", "Canada": "CANADA",
	"Mexico & Central America": "MEXICO", "UK & Ireland": "UK & IRE", "Continental Europe": "EUROPE", "Middle East & North Africa": "MENA",
	"Sub-Saharan Africa": "AFRICA", "Japan": "JAPAN", "Rest of Asia": "ASIA", "Australia & New Zealand": "AUS & NZ",
	"South America": "S. AMERICA",
}
## (Phase 119) Where each territory's name is centred, in map space. Placed by hand: a real coastline's middle is often a bad spot (or, for the
## small ones - Britain, Japan, the US East Coast - too narrow for the word, so it sits in the sea beside them).
const LABEL_POINTS: Dictionary = {
	"Canada": Vector2(186, 135), "US West Coast": Vector2(156, 194), "US Midwest": Vector2(210, 189), "US South": Vector2(219, 217),
	"US East Coast": Vector2(287, 198), "Mexico & Central America": Vector2(158, 247), "South America": Vector2(314, 343),
	"UK & Ireland": Vector2(415, 145), "Continental Europe": Vector2(546, 153), "Middle East & North Africa": Vector2(532, 239),
	"Sub-Saharan Africa": Vector2(531, 306), "Rest of Asia": Vector2(750, 183), "Japan": Vector2(893, 209),
	"Australia & New Zealand": Vector2(843, 386),
}
## How far outside a coastline (canvas pixels) still counts as pointing at it, so the small islands aren't a pixel hunt.
const HIT_MARGIN: float = 14.0
## The hover card's width (canvas pixels) and its gap from the cursor.
const CARD_WIDTH: float = 440.0
const CARD_GAP: float = 24.0
## How many named venues the hover card lists.
const CARD_VENUES: int = 4

var _shapes: Dictionary = {}    # region -> Array of PackedVector2Array, in map space
var _triangles: Dictionary = {} # region -> Array of PackedInt32Array: each shape cut into triangles once, as cutting a coastline up is the slow part of drawing it
var _bounds: Dictionary = {}    # region -> Array of Rect2: each shape's box, so finding what is under the mouse skips most shapes
var _other_land: Array = []     # land that is nobody's market (Greenland)
var _other_triangles: Array = []
var _borders: Array = []        # country borders inside the territories, as open lines
var _shares: Dictionary = {}    # region -> Market.get_market_share(region), worked out in refresh()
var _hovered: String = ""
var _selected: String = ""
var _card: PanelContainer = null
var _card_box: VBoxContainer = null


func _init() -> void:
	custom_minimum_size = Vector2(600, 300)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_load_shapes()
	_card = UITheme.card("Card")
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	_card.visible = false
	_card_box = VBoxContainer.new()
	_card_box.add_theme_constant_override("separation", 6)
	_card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_box)
	add_child(_card)
	mouse_exited.connect(func():
		_hovered = ""
		_card.visible = false
		queue_redraw()
	)
	resized.connect(queue_redraw)


## Works out every territory's market share again and repaints.
func refresh() -> void:
	_shares = {}
	for region in Market.REGIONS:
		_shares[region] = Market.get_market_share(region)
	if _hovered != "":
		_fill_card(_hovered)
	queue_redraw()


func set_selected(region: String) -> void:
	_selected = region if Market.REGIONS.has(region) else ""
	queue_redraw()


func get_selected() -> String:
	return _selected


## Every territory's key, for checks: the ones the map can draw.
func get_region_keys() -> Array:
	return _shapes.keys()


## The territory under a point of the control ("" if none - the sea). Just off a coast still counts (HIT_MARGIN): the nearest one wins.
func get_region_at(at_position: Vector2) -> String:
	var local: Vector2 = (at_position - _offset()) / _scale()
	var margin: float = HIT_MARGIN / _scale()
	var nearest: String = ""
	var nearest_distance: float = margin
	for region in _shapes:
		for i in range(_shapes[region].size()):
			if not _bounds[region][i].grow(margin).has_point(local):
				continue
			var polygon: PackedVector2Array = _shapes[region][i]
			if Geometry2D.is_point_in_polygon(local, polygon):
				return region
			for j in range(polygon.size()):
				var closest: Vector2 = Geometry2D.get_closest_point_to_segment(local, polygon[j], polygon[(j + 1) % polygon.size()])
				var distance: float = closest.distance_to(local)
				if distance < nearest_distance:
					nearest_distance = distance
					nearest = region
	return nearest


## A point inside a territory, in control space (the middle of its biggest triangle, which is always on land) - for tests and for placing
## things on the map.
func get_region_point(region: String) -> Vector2:
	if not _shapes.has(region):
		return Vector2.ZERO
	var polygon: PackedVector2Array = _shapes[region][0]
	var indices: PackedInt32Array = _triangles[region][0]
	var best: Vector2 = polygon[0]
	var best_area: float = 0.0
	for i in range(0, indices.size(), 3):
		var a: Vector2 = polygon[indices[i]]
		var b: Vector2 = polygon[indices[i + 1]]
		var c: Vector2 = polygon[indices[i + 2]]
		var area: float = absf((b - a).cross(c - a))
		if area > best_area:
			best_area = area
			best = (a + b + c) / 3.0
	return _offset() + best * _scale()


## The hover card, for checks (visible while a territory is hovered).
func get_hover_card() -> PanelContainer:
	return _card


func get_hovered() -> String:
	return _hovered


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var region: String = get_region_at(event.position)
		if region != "":
			_selected = region
			queue_redraw()
			region_selected.emit(region)
			accept_event()


## Hovering `at_position`: outline the territory there and float the card beside the cursor (kept inside the map).
func _hover_at(at_position: Vector2) -> void:
	var region: String = get_region_at(at_position)
	if region != _hovered:
		_hovered = region
		if region != "":
			_fill_card(region)
		queue_redraw()
	_card.visible = region != ""
	if region == "":
		return
	_card.reset_size()
	var card_size: Vector2 = _card.get_combined_minimum_size()
	var spot: Vector2 = at_position + Vector2(CARD_GAP, CARD_GAP)
	if spot.x + card_size.x > size.x:
		spot.x = at_position.x - CARD_GAP - card_size.x
	if spot.y + card_size.y > size.y:
		spot.y = size.y - card_size.y
	_card.position = Vector2(maxf(spot.x, 0.0), maxf(spot.y, 0.0))


## The hover card's rows for a territory: who owns it and by how much, its appetite and saturation, its taste and its buildings.
func _fill_card(region: String) -> void:
	for child in _card_box.get_children():
		_card_box.remove_child(child)
		child.queue_free()
	var share: Dictionary = _shares.get(region, Market.get_market_share(region))
	var info: Dictionary = Market.REGIONS[region]
	var title := UITheme.label(region + ("  (home)" if region == Market.get_home_region() else ""), "H3")
	_card_box.add_child(title)
	_card_box.add_child(UITheme.label(String(info["group"]), "Dim"))
	var dominant: Dictionary = share["dominant"]
	_card_box.add_child(UITheme.kv("Dominant", "%s (%d%%)" % [dominant["name"], _percent(float(dominant["share"]))], _entry_color(dominant)))
	_card_box.add_child(UITheme.kv("Your share", "%d%%" % _percent(float(share["you"])), GameState.promotion.accent_color if GameState.promotion != null else UITheme.GOLD))
	_card_box.add_child(UITheme.kv("Rivals", "%d%%" % _percent(float(share["rivals"])), UITheme.TEXT))
	_card_box.add_child(UITheme.kv("Local indies", "%d%%" % _percent(float(share["indies"])), UITheme.TEXT_DIM))
	var today: int = GameState.get_total_days_elapsed()
	var level: String = Market.get_level(Market.get_ratio(region, today + 1))
	_card_box.add_child(UITheme.kv("Fan appetite", "%s market - %s" % [Market.get_size_word(region), level], Market.get_level_color(level)))
	_card_box.add_child(UITheme.kv("Crowd loves", Market.describe_region_styles(region), UITheme.GOLD_LIGHT))
	var flavour := UITheme.label(String(info["flavour"]), "Small")
	flavour.autowrap_mode = TextServer.AUTOWRAP_WORD
	flavour.custom_minimum_size = Vector2(CARD_WIDTH - 40.0, 0)
	_card_box.add_child(flavour)
	var venues: Array[Dictionary] = Market.get_named_venues_in(region)
	var names: Array[String] = []
	for i in range(mini(venues.size(), CARD_VENUES)):
		names.append(String(venues[i]["name"]))
	if venues.size() > CARD_VENUES:
		names.append("+%d more" % (venues.size() - CARD_VENUES))
	var venue_line := UITheme.label("Venues: " + (", ".join(PackedStringArray(names)) if not names.is_empty() else "none named"), "Small")
	venue_line.autowrap_mode = TextServer.AUTOWRAP_WORD
	venue_line.custom_minimum_size = Vector2(CARD_WIDTH - 40.0, 0)
	_card_box.add_child(venue_line)
	for child in _card_box.get_children():
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		for grandchild in child.get_children():
			(grandchild as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var scale_factor: float = _scale()
	var offset: Vector2 = _offset()
	# The sea, with a faint grid of latitude and longitude lines every 30 degrees, right to the control's edges.
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.MAP_OCEAN)
	for longitude in range(-180, 211, 30):
		var x: float = offset.x + _to_map(longitude, 0.0).x * scale_factor
		draw_line(Vector2(x, 0), Vector2(x, size.y), UITheme.MAP_GRID, 1.0)
	for latitude in range(-60, 61, 30):
		var y: float = offset.y + _to_map(0.0, latitude).y * scale_factor
		draw_line(Vector2(0, y), Vector2(size.x, y), UITheme.MAP_GRID, 1.0)
	# Everything after this is drawn in map space; the transform scales and centres it (so line widths are divided by the scale).
	draw_set_transform(offset, 0.0, Vector2(scale_factor, scale_factor))
	for i in range(_other_land.size()):
		_draw_shape(_other_land[i], _other_triangles[i], UITheme.MAP_OCEAN.lerp(UITheme.MAP_NEUTRAL, 0.6), UITheme.MAP_GRID, 1.0 / scale_factor)
	# The territories: the hovered and selected ones last, so their outlines sit on top - and the country borders under those outlines.
	var order: Array = _shapes.keys()
	for special in [_selected, _hovered]:
		if special != "" and order.has(special):
			order.erase(special)
			order.append(special)
	for region in order:
		var fill: Color = _fill_color(region)
		var edge: Color = UITheme.MAP_OCEAN
		var width: float = 1.5
		if region == _hovered:
			edge = UITheme.GOLD
			width = 3.0
		elif region == _selected:
			edge = UITheme.GOLD_LIGHT
			width = 2.5
		for i in range(_shapes[region].size()):
			_draw_shape(_shapes[region][i], _triangles[region][i], fill.lightened(0.12) if region == _hovered else fill, edge, width / scale_factor)
	var border_color := Color(UITheme.MAP_OCEAN, 0.45)
	for line in _borders:
		draw_polyline(line, border_color, 1.0 / scale_factor, true)
	draw_set_transform(Vector2.ZERO)
	# Short names, each with a dark edge so it reads on any owner's colour, and a gold dot on home.
	var font: Font = UITheme.heading_font()
	var font_size: int = maxi(int(11 * scale_factor), 11)
	var home: String = Market.get_home_region()
	for region in _shapes:
		var at: Vector2 = offset + LABEL_POINTS[region] * scale_factor
		var text: String = String(SHORT_NAMES.get(region, region))
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var spot: Vector2 = at - Vector2(width / 2.0, -font_size * 0.35)
		draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(UITheme.MAP_OCEAN, 0.75))
		draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UITheme.GOLD_LIGHT if region == _hovered or region == _selected else UITheme.TEXT)
		if region == home:
			draw_circle(at - Vector2(0, font_size * 1.0), maxf(4.0 * scale_factor, 4.0), UITheme.GOLD)


## One piece of land in map space: its fill (from the triangles cut in _load_shapes) and its outline.
func _draw_shape(polygon: PackedVector2Array, indices: PackedInt32Array, fill: Color, edge: Color, width: float) -> void:
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, polygon, PackedColorArray([fill]))
	var outline := polygon.duplicate()
	outline.append(polygon[0])
	draw_polyline(outline, edge, width, true)


## A territory's fill: navy blended towards the owner's colour, brighter the bigger its share (plain navy where the indies lead).
func _fill_color(region: String) -> Color:
	var share: Dictionary = _shares.get(region, {})
	if share.is_empty():
		return UITheme.MAP_NEUTRAL
	var dominant: Dictionary = share["dominant"]
	if String(dominant["kind"]) == "indies":
		return UITheme.MAP_NEUTRAL
	return UITheme.MAP_NEUTRAL.lerp(_entry_color(dominant), clampf(0.3 + 0.9 * float(dominant["share"]), 0.3, 0.95))


func _entry_color(entry: Dictionary) -> Color:
	return entry["color"] if String(entry["kind"]) != "indies" else UITheme.TEXT_DIM


func _percent(share: float) -> int:
	return int(round(share * 100.0))


func _scale() -> float:
	return minf(size.x / MAP_SIZE.x, size.y / MAP_SIZE.y)


func _offset() -> Vector2:
	return (size - MAP_SIZE * _scale()) / 2.0


## A longitude and latitude (degrees) in map space: the Miller projection WorldMapData's outlines were made with.
static func _to_map(longitude: float, latitude: float) -> Vector2:
	var radius: float = MAP_SIZE.x / TAU
	return Vector2((longitude - MAP_DATA.LEFT_LONGITUDE) * MAP_SIZE.x / 360.0, (_miller(MAP_DATA.TOP_LATITUDE) - _miller(latitude)) * radius)


static func _miller(latitude: float) -> float:
	return 1.25 * log(tan(PI / 4.0 + 0.4 * deg_to_rad(latitude)))


## Turns WorldMapData's flat number lists into points, triangles and boxes, once. A shape that can't be cut into triangles is left out.
func _load_shapes() -> void:
	for region in MAP_DATA.SHAPES:
		_shapes[region] = []
		_triangles[region] = []
		_bounds[region] = []
		for flat in MAP_DATA.SHAPES[region]:
			var points: PackedVector2Array = _to_points(flat)
			var indices: PackedInt32Array = Geometry2D.triangulate_polygon(points)
			if indices.is_empty():
				continue
			var bounds := Rect2(points[0], Vector2.ZERO)
			for point in points:
				bounds = bounds.expand(point)
			_shapes[region].append(points)
			_triangles[region].append(indices)
			_bounds[region].append(bounds)
	for flat in MAP_DATA.OTHER_LAND:
		var points: PackedVector2Array = _to_points(flat)
		var indices: PackedInt32Array = Geometry2D.triangulate_polygon(points)
		if not indices.is_empty():
			_other_land.append(points)
			_other_triangles.append(indices)
	for flat in MAP_DATA.BORDERS:
		_borders.append(_to_points(flat))


static func _to_points(flat: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		points.append(Vector2(flat[i], flat[i + 1]))
	return points
