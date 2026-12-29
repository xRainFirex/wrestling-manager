extends Control
class_name WorldMapView

## (Phase 95) The world map of the Events screen's Market tab: the fourteen Market territories (Market.REGIONS) drawn in code as stylised
## polygons - no image files - each filled with the colour of the promotion that owns the most of it (Market.get_market_share): your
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

## The map is laid out in a MAP_SIZE box (the same equirectangular space as Market.REGIONS "at") and scaled to fit the control, centred.
const MAP_SIZE: Vector2 = Vector2(1000, 500)
## Short names drawn on the map itself.
const SHORT_NAMES: Dictionary = {
	"US East Coast": "US EAST", "US Midwest": "MIDWEST", "US South": "US SOUTH", "US West Coast": "US WEST", "Canada": "CANADA",
	"Mexico & Central America": "MEXICO", "UK & Ireland": "UK & IRE", "Continental Europe": "EUROPE", "Middle East & North Africa": "MENA",
	"Sub-Saharan Africa": "AFRICA", "Japan": "JAPAN", "Rest of Asia": "ASIA", "Australia & New Zealand": "AUS & NZ",
	"South America": "S. AMERICA",
}
## The hover card's width (canvas pixels) and its gap from the cursor.
const CARD_WIDTH: float = 440.0
const CARD_GAP: float = 24.0
## How many named venues the hover card lists.
const CARD_VENUES: int = 4

var _shapes: Dictionary = {}    # region -> Array of PackedVector2Array, in map space
var _shares: Dictionary = {}    # region -> Market.get_market_share(region), worked out in refresh()
var _hovered: String = ""
var _selected: String = ""
var _card: PanelContainer = null
var _card_box: VBoxContainer = null


func _init() -> void:
	custom_minimum_size = Vector2(600, 300)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_shapes = _build_shapes()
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


## The territory under a point of the control ("" if none - the sea).
func get_region_at(at_position: Vector2) -> String:
	var local: Vector2 = (at_position - _offset()) / _scale()
	for region in _shapes:
		for polygon in _shapes[region]:
			if Geometry2D.is_point_in_polygon(local, polygon):
				return region
	return ""


## A point inside a territory, in control space (its largest shape's centre) - for tests and for placing things on the map.
func get_region_point(region: String) -> Vector2:
	var shapes: Array = _shapes.get(region, [])
	if shapes.is_empty():
		return Vector2.ZERO
	return _offset() + _centre_of(shapes[0]) * _scale()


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
	# The sea, with a faint grid of latitude and longitude lines every 30 degrees.
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.MAP_OCEAN)
	for i in range(1, 12):
		var x: float = offset.x + MAP_SIZE.x * i / 12.0 * scale_factor
		draw_line(Vector2(x, offset.y), Vector2(x, offset.y + MAP_SIZE.y * scale_factor), UITheme.MAP_GRID, 1.0)
	for i in range(1, 6):
		var y: float = offset.y + MAP_SIZE.y * i / 6.0 * scale_factor
		draw_line(Vector2(offset.x, y), Vector2(offset.x + MAP_SIZE.x * scale_factor, y), UITheme.MAP_GRID, 1.0)
	# The territories: the hovered and selected ones last, so their outlines sit on top.
	var order: Array = _shapes.keys()
	for special in [_selected, _hovered]:
		if special != "" and order.has(special):
			order.erase(special)
			order.append(special)
	for region in order:
		var fill: Color = _fill_color(region)
		var edge: Color = UITheme.BORDER
		var width: float = 1.5
		if region == _hovered:
			edge = UITheme.GOLD
			width = 3.5
		elif region == _selected:
			edge = UITheme.GOLD_LIGHT
			width = 3.0
		for polygon in _shapes[region]:
			var points := PackedVector2Array()
			for point in polygon:
				points.append(offset + point * scale_factor)
			draw_colored_polygon(points, fill.lightened(0.12) if region == _hovered else fill)
			var outline := points.duplicate()
			outline.append(points[0])
			draw_polyline(outline, edge, width, true)
	# Short names, and a gold dot on home.
	var font: Font = get_theme_default_font()
	var font_size: int = maxi(int(13 * scale_factor), 11)
	var home: String = Market.get_home_region()
	for region in _shapes:
		var at: Vector2 = offset + _centre_of(_shapes[region][0]) * scale_factor
		var text: String = String(SHORT_NAMES.get(region, region))
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, at - Vector2(width / 2.0, -font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UITheme.TEXT if region == _hovered or region == _selected else UITheme.TEXT_DIM)
		if region == home:
			draw_circle(at - Vector2(0, font_size * 1.1), maxf(5.0 * scale_factor, 4.0), UITheme.GOLD)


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


func _centre_of(points: PackedVector2Array) -> Vector2:
	var total := Vector2.ZERO
	for point in points:
		total += point
	return total / points.size()


## The territories as stylised polygons in map space (x from longitude, y from latitude, as Market.REGIONS "at"). Neighbours share edges;
## the first shape of each is its main one (its label goes there).
static func _build_shapes() -> Dictionary:
	return {
		"Canada": [PackedVector2Array([Vector2(118, 62), Vector2(200, 48), Vector2(282, 52), Vector2(322, 70), Vector2(312, 104), Vector2(300, 108), Vector2(270, 112), Vector2(190, 118), Vector2(130, 118), Vector2(112, 90)])],
		"US West Coast": [PackedVector2Array([Vector2(130, 118), Vector2(190, 118), Vector2(195, 178), Vector2(170, 182), Vector2(150, 168), Vector2(135, 145)])],
		"US Midwest": [PackedVector2Array([Vector2(190, 118), Vector2(270, 112), Vector2(275, 150), Vector2(195, 152)])],
		"US South": [PackedVector2Array([Vector2(195, 152), Vector2(275, 150), Vector2(285, 170), Vector2(270, 184), Vector2(240, 176), Vector2(215, 186), Vector2(195, 178)])],
		"US East Coast": [PackedVector2Array([Vector2(270, 112), Vector2(300, 108), Vector2(308, 128), Vector2(292, 152), Vector2(285, 170), Vector2(275, 150)])],
		"Mexico & Central America": [PackedVector2Array([Vector2(150, 168), Vector2(170, 182), Vector2(195, 178), Vector2(215, 186), Vector2(240, 176), Vector2(250, 192), Vector2(272, 206), Vector2(292, 226), Vector2(282, 232), Vector2(256, 216), Vector2(226, 206), Vector2(190, 196)])],
		"South America": [PackedVector2Array([Vector2(286, 234), Vector2(322, 236), Vector2(372, 266), Vector2(362, 300), Vector2(332, 340), Vector2(312, 386), Vector2(300, 382), Vector2(296, 322), Vector2(280, 270)])],
		"UK & Ireland": [
			PackedVector2Array([Vector2(480, 80), Vector2(496, 78), Vector2(504, 98), Vector2(498, 112), Vector2(482, 110), Vector2(486, 94)]),
			PackedVector2Array([Vector2(466, 92), Vector2(478, 90), Vector2(478, 106), Vector2(466, 106)]),
		],
		"Continental Europe": [PackedVector2Array([Vector2(512, 76), Vector2(560, 62), Vector2(612, 68), Vector2(622, 112), Vector2(582, 130), Vector2(540, 140), Vector2(506, 136), Vector2(504, 118), Vector2(512, 100)])],
		"Middle East & North Africa": [PackedVector2Array([Vector2(488, 146), Vector2(540, 140), Vector2(582, 130), Vector2(622, 112), Vector2(652, 150), Vector2(642, 190), Vector2(600, 186), Vector2(560, 200), Vector2(500, 200), Vector2(484, 172)])],
		"Sub-Saharan Africa": [PackedVector2Array([Vector2(500, 200), Vector2(560, 200), Vector2(600, 186), Vector2(622, 222), Vector2(610, 270), Vector2(580, 322), Vector2(556, 322), Vector2(540, 272), Vector2(516, 242), Vector2(494, 216)])],
		"Rest of Asia": [PackedVector2Array([Vector2(612, 68), Vector2(700, 58), Vector2(822, 54), Vector2(872, 90), Vector2(852, 130), Vector2(832, 160), Vector2(802, 200), Vector2(772, 232), Vector2(742, 206), Vector2(700, 190), Vector2(662, 190), Vector2(652, 150), Vector2(622, 112)])],
		"Japan": [PackedVector2Array([Vector2(872, 128), Vector2(890, 122), Vector2(900, 142), Vector2(890, 166), Vector2(872, 172), Vector2(864, 152)])],
		"Australia & New Zealand": [
			PackedVector2Array([Vector2(870, 290), Vector2(930, 284), Vector2(956, 320), Vector2(936, 356), Vector2(890, 350), Vector2(864, 320)]),
			PackedVector2Array([Vector2(976, 348), Vector2(990, 344), Vector2(986, 374), Vector2(970, 380)]),
		],
	}
