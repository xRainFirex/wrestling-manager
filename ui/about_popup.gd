extends OverlayPanel
class_name AboutPopup

## "About..." (hamburger menu - phase 59): who made the game and who inspired it, and a "Send a Message" button that opens the
## FeedbackPopup (a note to the developer, posted to their Discord like a bug report).
##
## Usage:
##   var popup := AboutPopup.new()
##   add_child(popup)
##   popup.open()

const WIDTH: float = 560.0
## Who the game tips its hat to, and why.
const SHOUTOUTS: Array = [
	["Adam Ryland", "for Extreme Warfare Revenge and Total Extreme Wrestling - the booking sims this one grew out of"],
	["The Collyer brothers", "for Championship Manager, where the whole idea of a management sim you can't put down began"],
	["Miles Jacobson", "for Football Manager, the look and the feel this game borrows from"],
]


func open() -> void:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.custom_minimum_size = Vector2(WIDTH, 0)

	body.add_child(UITheme.label("About Wrestling Manager", "H2"))
	var intro := UITheme.label("Developed by RainFire - made out of a love of Football Manager and Extreme Warfare Revenge, and the hours lost to both.")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	intro.custom_minimum_size = Vector2(WIDTH, 0)
	body.add_child(intro)

	body.add_child(UITheme.caption("Shoutouts"))
	for shoutout in SHOUTOUTS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var who := UITheme.label(String(shoutout[0]), "H3")
		who.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
		who.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(who)
		var why := UITheme.label(String(shoutout[1]), "Small")
		why.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD
		why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		why.custom_minimum_size = Vector2(300, 0)
		line.add_child(why)
		body.add_child(line)

	var version := UITheme.label("Alpha v%s  -  Save format v%d  -  Godot %s" % [String(ProjectSettings.get_setting("application/config/version", "0.0")), SaveGame.CURRENT_VERSION, String(Engine.get_version_info()["string"])], "Small")
	version.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	body.add_child(version)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	actions.alignment = BoxContainer.ALIGNMENT_END
	var message_button := Button.new()
	message_button.text = "Send a Message"
	message_button.tooltip_text = "Say hello, suggest something, or tell the developer what you think."
	message_button.pressed.connect(_open_feedback)
	actions.add_child(message_button)
	var close_button := Button.new()
	close_button.text = "Close"
	UITheme.make_primary(close_button)
	close_button.pressed.connect(close)
	actions.add_child(close_button)
	body.add_child(actions)

	present(body)


## Swaps this card for the message form (one overlay at a time).
func _open_feedback() -> void:
	var host: Node = get_parent()
	var feedback := FeedbackPopup.new()
	host.add_child(feedback)
	feedback.open()
	close()
