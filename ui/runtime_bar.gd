extends Control
class_name RuntimeBar

## A horizontal bar showing how much airtime a card fills: the target range (the minutes a show should
## fill) as a green band, the booked minutes as a filled bar and marker, and the range's ends labelled underneath.
## Drawn in code, like FinanceChart.
##
## Usage:
##   var bar := RuntimeBar.new()
##   bar.set_timing(Shows.get_timing(show))

const BAR_HEIGHT: float = 22.0
const LABEL_ROW: float = 24.0

var _timing: Dictionary = {}


func _init() -> void:
	custom_minimum_size = Vector2(0, BAR_HEIGHT + LABEL_ROW + 8.0)


func set_timing(timing: Dictionary) -> void:
	_timing = timing
	queue_redraw()


## The colour for a timing status: good is green, light amber, short and over red.
static func status_color(status: String) -> Color:
	match status:
		"good":
			return UITheme.GREEN
		"light":
			return UITheme.YELLOW
	return UITheme.RED


func _draw() -> void:
	if _timing.is_empty():
		return
	var font: Font = UITheme.body_font()
	var booked: float = float(_timing["booked"])
	var minimum: float = float(_timing["min"])
	var maximum: float = float(_timing["max"])
	# The scale runs a little past the maximum, or as far as the card goes if it overruns.
	var scale_max: float = maxf(maximum * 1.25, booked * 1.05)
	var color: Color = status_color(String(_timing["status"]))

	var track := Rect2(0.0, 4.0, size.x, BAR_HEIGHT)
	draw_rect(track, UITheme.BG_APP)
	# The target range.
	var band_left: float = track.size.x * minimum / scale_max
	var band_right: float = track.size.x * maximum / scale_max
	draw_rect(Rect2(band_left, track.position.y, band_right - band_left, track.size.y), Color(UITheme.GREEN.r, UITheme.GREEN.g, UITheme.GREEN.b, 0.22))
	# What is booked.
	var fill_width: float = track.size.x * booked / scale_max
	if fill_width > 0.0:
		draw_rect(Rect2(0.0, track.position.y + 6.0, fill_width, track.size.y - 12.0), color)
		draw_rect(Rect2(fill_width - 2.0, track.position.y, 3.0, track.size.y), UITheme.TEXT)
	draw_rect(track, UITheme.BORDER, false, 1.0)

	# The ends of the target range, underneath.
	var label_y: float = track.end.y + 20.0
	draw_string(font, Vector2(band_left - 40.0, label_y), "%d min" % int(minimum), HORIZONTAL_ALIGNMENT_CENTER, 80.0, UITheme.SIZE_SMALL, UITheme.TEXT_DIM)
	draw_string(font, Vector2(band_right - 40.0, label_y), "%d min" % int(maximum), HORIZONTAL_ALIGNMENT_CENTER, 80.0, UITheme.SIZE_SMALL, UITheme.TEXT_DIM)
