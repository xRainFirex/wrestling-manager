extends OverlayPanel
class_name PressConferenceModal

## (Phase 79) THE POST-SHOW MEDIA SCRUM: after a PPV, a flagship or a big TV night, the booker faces the dirt sheets (see Media's scrum
## section). A header with the show, its date and the outlets in the room, then one question at a time: the outlet's badge, the question,
## three answers (Candid / Diplomatic / Confrontational / Deflect) and, once one is picked, the immediate fallout. After the last question
## a summary of it all. Leaving early (Escape, or the button) still counts what was said - Media.finish_scrum runs on close either way.
##
## Usage:
##   var modal := PressConferenceModal.new()
##   add_child(modal)
##   modal.open(show)            # Media.check_can_hold_scrum(show) must be ""
##   modal.closed.connect(_build_profile)   # after open, so the scrum is wrapped up first

const WIDTH: float = 960.0
## The outlets' own colours (the same as Internet.OUTLETS'), as theme tokens.
## (A getter, not a const: the colours follow the Settings theme - UITheme.apply_palette.)
static var OUTLET_COLORS: Dictionary:
	get: return {"Ringside Report": UITheme.BLUE, "The Mat Insider": UITheme.RED, "Backstage Whispers": UITheme.PURPLE}

var _show: Show = null
var _questions: Array[Dictionary] = []
var _index: int = 0
var _progress: Label = null
var _stage: VBoxContainer = null
var _finished: bool = false


func open(target_show: Show) -> void:
	_show = target_show
	_questions = Media.begin_scrum(target_show)
	closed.connect(_on_closed)

	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(WIDTH, 0)
	root.add_theme_constant_override("separation", 14)
	root.add_child(UITheme.label("Post-Show Media Scrum", "H1"))
	root.add_child(UITheme.label("%s  -  %s" % [target_show.show_name, target_show.get_scheduled_display()], "Dim"))
	var outlets := HFlowContainer.new()
	outlets.add_theme_constant_override("h_separation", 10)
	outlets.add_child(UITheme.label("In the room:", "Small"))
	for outlet in Media.SCRUM_OUTLETS:
		outlets.add_child(UITheme.badge(outlet, OUTLET_COLORS.get(outlet, UITheme.TEXT_DIM)))
	root.add_child(outlets)
	_progress = UITheme.label("", "H3")
	_progress.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	root.add_child(_progress)
	_stage = VBoxContainer.new()
	_stage.add_theme_constant_override("separation", 12)
	root.add_child(_stage)
	_show_question()
	present(root)


func _clear_stage() -> void:
	for child in _stage.get_children():
		child.queue_free()


func _wrapped(text: String, variation: String = "") -> Label:
	var label := UITheme.label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.custom_minimum_size = Vector2(WIDTH - 20, 0)
	return label


## The current question: the outlet's badge, the question and the three answers.
func _show_question() -> void:
	_clear_stage()
	if _index >= _questions.size():
		_show_summary()
		return
	var question: Dictionary = _questions[_index]
	_progress.text = "Question %d of %d" % [_index + 1, _questions.size()]
	var badge: PanelContainer = UITheme.badge(String(question["outlet"]), OUTLET_COLORS.get(question["outlet"], UITheme.TEXT_DIM))
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_stage.add_child(badge)
	_stage.add_child(_wrapped("\"%s\"" % question["question"], "H2"))
	var buttons: Array[Button] = []
	var answers_box := VBoxContainer.new()
	answers_box.add_theme_constant_override("separation", 8)
	for answer in question["answers"]:
		var button := Button.new()
		button.text = "%s:  \"%s\"" % [answer["label"], answer["text"]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD
		button.custom_minimum_size = Vector2(WIDTH - 20, 0)
		answers_box.add_child(button)
		buttons.append(button)
	for i in range(buttons.size()):
		buttons[i].pressed.connect(_on_answer.bind(i, buttons))
	_stage.add_child(answers_box)
	refit()


## An answer is given: the buttons lock (the chosen one stays lit) and the fallout shows under them, with the way on.
func _on_answer(index: int, buttons: Array[Button]) -> void:
	var result: Dictionary = Media.answer_scrum(_show, _questions[_index], index)
	for i in range(buttons.size()):
		buttons[i].disabled = true
		if i == index:
			UITheme.make_primary(buttons[i])
	var tone: int = int(result["tone"])
	var note := _wrapped(String(result["note"]), "H3")
	note.add_theme_color_override("font_color", UITheme.GREEN if tone > 0 else (UITheme.RED if tone < 0 else UITheme.YELLOW))
	_stage.add_child(note)
	if not (result["changes"] as Array).is_empty():
		_stage.add_child(_wrapped(", ".join(PackedStringArray(result["changes"])), "Small"))
	if String(result["rival"]) != "":
		var rival := _wrapped(String(result["rival"]), "Small")
		rival.add_theme_color_override("font_color", UITheme.ORANGE)
		_stage.add_child(rival)
	var next := Button.new()
	next.text = "Next Question" if _index + 1 < _questions.size() else "See the Fallout"
	UITheme.make_primary(next)
	next.size_flags_horizontal = Control.SIZE_SHRINK_END
	next.pressed.connect(func():
		_index += 1
		_show_question())
	_stage.add_child(next)
	refit()


## After the last question: what it all added up to.
func _show_summary() -> void:
	_progress.text = "The fallout"
	_finished = true
	var summary: Array[String] = Media.finish_scrum(_show)
	for line in summary:
		_stage.add_child(_wrapped("-  " + line))
	var scrum: Dictionary = _show.report.get("scrum", {})
	for bite in scrum.get("answers", []):
		if bool(bite["memorable"]):
			var quote := _wrapped("Quote of the night: \"%s\"" % bite["quote"], "H3")
			quote.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
			_stage.add_child(quote)
			break
	_stage.add_child(_wrapped("The soundbites will run in Monday's dirt sheets, and the fans are already talking.", "Dim"))
	var leave := Button.new()
	leave.text = "Leave the Podium"
	UITheme.make_primary(leave)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_END
	leave.pressed.connect(close)
	_stage.add_child(leave)
	refit()


## Walked out early (Escape): whatever was said still counts.
func _on_closed() -> void:
	if not _finished:
		_finished = true
		Media.finish_scrum(_show)
