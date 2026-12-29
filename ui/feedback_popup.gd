extends OverlayPanel
class_name FeedbackPopup

## "Send a Message" (from AboutPopup - phase 59): a short note to the developer - a name to sign it with (optional), what it's about and
## the message - sent as one embed to the developer's Discord through the feedback relay (FeedbackRelay), like BugReportPopup. If sending
## fails, or no relay is set up, the message is copied to the clipboard so nothing typed is lost.
##
## Usage:
##   var popup := FeedbackPopup.new()
##   add_child(popup)
##   popup.open()

const TOPICS: Array[String] = ["Just saying hello", "A suggestion", "Something I loved", "Something that bugged me", "Other"]
## Embed colour (Discord wants an integer RGB): the game's gold.
const EMBED_COLOR: int = 0xD4A017
## Discord's embed limits (title 256, description 4096, author name 256), with a little room to spare.
const MAX_TITLE: int = 240
const MAX_DESCRIPTION: int = 3900
const MAX_NAME: int = 60

var _name_edit: LineEdit = null
var _topic_dropdown: OptionButton = null
var _message_edit: TextEdit = null
var _error_label: Label = null
var _send_button: Button = null
var _http: HTTPRequest = null


func open() -> void:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(520, 0)

	body.add_child(UITheme.label("Send a Message", "H2"))
	var note := UITheme.label("Goes straight to the developer. No account needed; add a name if you'd like a reply to have someone to go to.", "Small")
	note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(500, 0)
	body.add_child(note)

	body.add_child(UITheme.label("Your name (optional)", "Dim"))
	_name_edit = LineEdit.new()
	_name_edit.max_length = MAX_NAME
	_name_edit.placeholder_text = "Anonymous"
	body.add_child(_name_edit)

	body.add_child(UITheme.label("What it's about", "Dim"))
	_topic_dropdown = OptionButton.new()
	for topic in TOPICS:
		_topic_dropdown.add_item(topic)
	body.add_child(_topic_dropdown)

	body.add_child(UITheme.label("Message", "Dim"))
	_message_edit = TextEdit.new()
	_message_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_message_edit.custom_minimum_size = Vector2(0, 150)
	_message_edit.text_changed.connect(func(): _error_label.text = " ")
	body.add_child(_message_edit)

	_error_label = UITheme.label(" ", "Small")
	_error_label.add_theme_color_override("font_color", UITheme.RED)
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(_error_label)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	actions.alignment = BoxContainer.ALIGNMENT_END
	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(close)
	actions.add_child(cancel_button)
	_send_button = Button.new()
	_send_button.text = "Send"
	UITheme.make_primary(_send_button)
	_send_button.pressed.connect(_send)
	actions.add_child(_send_button)
	body.add_child(actions)

	_http = HTTPRequest.new()
	_http.timeout = 15.0
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)

	present(body)
	_message_edit.grab_focus.call_deferred()


func _send() -> void:
	var message: String = _message_edit.text.strip_edges()
	if message == "":
		_error_label.text = "Write a message first."
		return
	_error_label.text = " "
	_send_button.disabled = true
	_send_button.text = "Sending..."
	var error: Error = FeedbackRelay.post(_http, "message", _build_payload(message))
	if error == ERR_UNCONFIGURED:
		_fail("Sending messages isn't set up in this build yet.")
	elif error != OK:
		_fail("Couldn't start sending (%s)." % error_string(error))


## A Discord webhook body: one embed. Mentions are switched off so "@everyone" in a message can't ping anyone.
func _build_payload(message: String) -> Dictionary:
	return {
		"username": "Wrestling Manager Messages",
		"allowed_mentions": {"parse": []},
		"embeds": [{
			"title": TOPICS[_topic_dropdown.get_selected()].left(MAX_TITLE),
			"description": message.left(MAX_DESCRIPTION),
			"color": EMBED_COLOR,
			"author": {"name": _sender_name()},
			"footer": {"text": "Save format v%d - %s" % [SaveGame.CURRENT_VERSION, OS.get_name()]},
			"timestamp": Time.get_datetime_string_from_system(true) + "Z",
		}],
	}


func _sender_name() -> String:
	var typed: String = _name_edit.text.strip_edges()
	return typed.left(MAX_NAME) if typed != "" else "Anonymous"


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and (response_code == 200 or response_code == 204):
		UIManager.show_toast("Message sent. Thank you!")
		close()
		return
	_fail(FeedbackRelay.describe_failure(result, response_code, body))


## Sending failed: let them try again, and put the message on the clipboard so nothing is lost.
func _fail(reason: String) -> void:
	_send_button.disabled = false
	_send_button.text = "Send"
	DisplayServer.clipboard_set("%s - %s\n\n%s" % [TOPICS[_topic_dropdown.get_selected()], _sender_name(), _message_edit.text.strip_edges()])
	_error_label.text = "%s Your message has been copied to the clipboard." % reason
