extends OverlayPanel
class_name BugReportPopup

## "Report an Issue / Bug": a short form (category, summary, steps) plus an automatic diagnostics block, sent as a rich embed to the
## developer's Discord through the feedback relay (FeedbackRelay - the Discord webhook itself is never in the game files). If sending
## fails, or no relay is set up, the report is copied to the clipboard so nothing typed is lost.
##
## Usage:
##   var popup := BugReportPopup.new()
##   add_child(popup)
##   popup.open()

const CATEGORIES: Array[String] = ["Crash / Freeze", "UI Glitch", "Match / Booking Logic", "Mod / Database Issue", "Other"]
## Embed colour per category (Discord wants an integer RGB).
const CATEGORY_COLORS: Array[int] = [0xE5484D, 0x3E8ED0, 0xD4A537, 0x8E6CD8, 0x7A8699]
## Discord's embed limits (title 256, description 4096, field value 1024), with a little room to spare.
const MAX_TITLE: int = 240
const MAX_DESCRIPTION: int = 3900
const MAX_FIELD: int = 1000

var _category_dropdown: OptionButton = null
var _summary_edit: LineEdit = null
var _description_edit: TextEdit = null
var _error_label: Label = null
var _submit_button: Button = null
var _http: HTTPRequest = null
var _diagnostics: Dictionary = {}


func open() -> void:
	_diagnostics = _collect_diagnostics()

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(520, 0)

	var header := HBoxContainer.new()
	var title_label := UITheme.label("Report an Issue / Bug", "H2")
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.tooltip_text = "Close (Esc)"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	header.add_child(close_button)
	body.add_child(header)

	body.add_child(UITheme.label("Category", "Dim"))
	_category_dropdown = OptionButton.new()
	for category in CATEGORIES:
		_category_dropdown.add_item(category)
	body.add_child(_category_dropdown)

	body.add_child(UITheme.label("Summary", "Dim"))
	_summary_edit = LineEdit.new()
	_summary_edit.placeholder_text = "One line: what went wrong?"
	_summary_edit.max_length = 120
	body.add_child(_summary_edit)

	body.add_child(UITheme.label("What happened, and how to make it happen again", "Dim"))
	_description_edit = TextEdit.new()
	_description_edit.placeholder_text = "1. I opened...\n2. I clicked...\n3. Then..."
	_description_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_description_edit.custom_minimum_size = Vector2(0, 120)
	_description_edit.text_changed.connect(func(): _error_label.text = " ")
	body.add_child(_description_edit)

	body.add_child(UITheme.caption("Sent with your report"))
	var diagnostics_label := UITheme.label(_diagnostics_text(), "Small")
	diagnostics_label.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	diagnostics_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(diagnostics_label)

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
	_submit_button = Button.new()
	_submit_button.text = "Submit Report"
	UITheme.make_primary(_submit_button)
	_submit_button.pressed.connect(_submit)
	actions.add_child(_submit_button)
	body.add_child(actions)

	_http = HTTPRequest.new()
	_http.timeout = 15.0
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)

	present(body)
	_summary_edit.grab_focus.call_deferred()


## Platform, engine, in-game date, the page being looked at and the save format - enough to place a report without asking.
func _collect_diagnostics() -> Dictionary:
	var date: String = "No game in progress"
	var screen: String = "Main menu"
	if GameState.game_active:
		date = "%d/%d/%d (%s)" % [GameState.current_day, GameState.current_month, GameState.current_year, GameState.get_date_string()]
		var context: Dictionary = UIManager.get_context()
		var bits: Array[String] = []
		for key in ["category", "title", "subtitle"]:
			if String(context.get(key, "")) != "":
				bits.append(String(context[key]))
		screen = "  -  ".join(PackedStringArray(bits)) if not bits.is_empty() else "Unknown"
	return {
		"OS": OS.get_name(),
		"Godot": String(Engine.get_version_info()["string"]),
		"Date": date,
		"Screen": screen,
		"Save Version": str(SaveGame.CURRENT_VERSION),
	}


func _diagnostics_text() -> String:
	var lines: Array[String] = []
	for key in _diagnostics:
		lines.append("%s: %s" % [key, _diagnostics[key]])
	return "\n".join(lines)


func _submit() -> void:
	var description: String = _description_edit.text.strip_edges()
	if description == "":
		_error_label.text = "Please describe what happened - a few steps to reproduce it helps most."
		return
	_error_label.text = " "
	_submit_button.disabled = true
	_submit_button.text = "Sending..."
	var error: Error = FeedbackRelay.post(_http, "bug", _build_payload(description))
	if error == ERR_UNCONFIGURED:
		_fail("Sending reports isn't set up in this build yet.")
	elif error != OK:
		_fail("Couldn't start sending (%s)." % error_string(error))


## A Discord webhook body: one rich embed. Mentions are switched off so text like "@everyone" in a report can't ping anyone.
func _build_payload(description: String) -> Dictionary:
	var index: int = _category_dropdown.get_selected()
	var summary: String = _summary_edit.text.strip_edges()
	var fields: Array = []
	for key in ["Date", "Screen", "Save Version", "OS", "Godot"]:
		fields.append({"name": key, "value": String(_diagnostics[key]).left(MAX_FIELD), "inline": true})
	return {
		"username": "Wrestling Manager Bug Reports",
		"allowed_mentions": {"parse": []},
		"embeds": [{
			"title": ("[%s] %s" % [CATEGORIES[index], summary if summary != "" else "(no summary)"]).left(MAX_TITLE),
			"description": description.left(MAX_DESCRIPTION),
			"color": CATEGORY_COLORS[index],
			"fields": fields,
			"timestamp": Time.get_datetime_string_from_system(true) + "Z",
		}],
	}


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and (response_code == 200 or response_code == 204):
		UIManager.show_toast("Bug report sent to developer. Thank you!")
		close()
		return
	_fail(FeedbackRelay.describe_failure(result, response_code, body))


## Sending failed: let them try again, and put the whole report on the clipboard so nothing is lost.
func _fail(reason: String) -> void:
	_submit_button.disabled = false
	_submit_button.text = "Submit Report"
	DisplayServer.clipboard_set(_report_as_text())
	_error_label.text = "%s Your report has been copied to the clipboard." % reason


func _report_as_text() -> String:
	var lines: Array[String] = [
		"Category: %s" % CATEGORIES[_category_dropdown.get_selected()],
		"Summary: %s" % _summary_edit.text.strip_edges(),
		"",
		_description_edit.text.strip_edges(),
		"",
		_diagnostics_text(),
	]
	return "\n".join(lines)
