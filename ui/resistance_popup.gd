extends PopupPanel
class_name ResistancePopup

## Backstage trouble before a show: one or more stars object to how they are booked (see simulation/resistance.gd). The
## popup goes through the objections one at a time, each with the same four answers: change the finish so they win,
## promise them something (they do the job on your word), force it through (they are furious - and may walk out), or scrap
## the match. You can also back out and not run the show yet. When every objection has been answered it emits
## finished(true), and the event page runs the show. Built in code like every popup.
##
## Usage:
##   var popup := ResistancePopup.new()
##   add_child(popup)
##   popup.finished.connect(func(proceed: bool): ...)
##   popup.open(show, Resistance.find_objections(show))

## Emitted once: true when every objection has been dealt with (run the show), false if you backed out.
signal finished(proceed: bool)

var _show: Show = null
var _objections: Array[Dictionary] = []
var _index: int = 0
var _done: bool = false
var _notes: Array[String] = []           # what has been decided so far
var _body: VBoxContainer = null
var _promise_dropdown: OptionButton = null


func open(target_show: Show, objections: Array[Dictionary]) -> void:
	_show = target_show
	_objections = objections
	exclusive = true
	popup_hide.connect(_on_hidden)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	_body.custom_minimum_size = Vector2(600, 0)
	add_child(_body)
	_build()
	await get_tree().process_frame
	_fit()
	popup_centered(size)


func _fit() -> void:
	var fit: Vector2 = _body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)


## One objection's page.
func _build() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var objection: Dictionary = _objections[_index]
	var w: Wrestler = GameState.get_wrestler_by_name(objection["wrestler"])

	_body.add_child(UITheme.label("Backstage: %s is not happy" % objection["wrestler"], "H1"))
	_body.add_child(UITheme.label("Concern %d of %d" % [_index + 1, _objections.size()], "Dim"))
	var text := UITheme.label(Resistance.describe(objection), "")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size = Vector2(580, 48)
	_body.add_child(text)

	# How they feel.
	var feelings := HFlowContainer.new()
	feelings.add_theme_constant_override("h_separation", 10)
	feelings.add_child(UITheme.badge(Contracts.get_influence_word(int(objection["influence"])), UITheme.GOLD))
	feelings.add_child(UITheme.badge("Opinion of you: %s" % Contracts.get_opinion_word(w.opinion_of_you), UITheme.tier_color(clampi(int(w.opinion_of_you / 20.0), 0, 4))))
	feelings.add_child(UITheme.badge("Morale: %s" % GameState.get_reputation_tier(w.morale), UITheme.tier_color(GameState.get_tier_index(w.morale))))
	if w.creative_control:
		feelings.add_child(UITheme.badge("Creative control", UITheme.ORANGE))
	if Resistance.get_attitude(w) == Resistance.SELFISH:
		feelings.add_child(UITheme.badge(Resistance.SELFISH, UITheme.RED))
	_body.add_child(feelings)

	# (Phase 84) A boundary: no finish change or promise will do - force it (at a steep price) or scrap it.
	if objection["kind"] == "boundary":
		_build_boundary_answers(w, objection)
		return

	# 1. Change the finish.
	var alter := Button.new()
	alter.text = "Change the finish: %s goes over" % w.wrestler_name
	UITheme.make_primary(alter)
	alter.pressed.connect(_answer.bind("alter"))
	_body.add_child(alter)
	_body.add_child(_hint("%s is left disappointed, but nobody walks out." % MatchTypes.join_names(objection["opponents"])))

	# 2. Promise something.
	var promise_row := HBoxContainer.new()
	promise_row.add_theme_constant_override("separation", 12)
	_promise_dropdown = OptionButton.new()
	var kinds: Array[String] = Promises.get_offerable_kinds()
	for kind in kinds:
		_promise_dropdown.add_item("%s (%s)" % [Promises.KINDS[kind]["label"], Promises.KINDS[kind]["text"]])
	_promise_dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	promise_row.add_child(_promise_dropdown)
	var promise := Button.new()
	promise.text = "Promise it"
	promise.pressed.connect(_on_promise)
	promise_row.add_child(promise)
	_body.add_child(promise_row)
	_body.add_child(_hint("They do the job on your word. Keep the promise and they are delighted; break it and their morale and opinion of you collapse."))

	# 3. Force it through.
	var preview: Dictionary = Resistance.preview_force(w)
	var force := Button.new()
	force.text = "Force it through" if not bool(preview["breach"]) else "Override their creative control (breach of contract)"
	UITheme.make_danger(force)
	force.pressed.connect(_answer.bind("force"))
	_body.add_child(force)
	var consequence: String = "They will be furious: morale and opinion of you fall hard."
	if bool(preview["breach"]):
		consequence = "A breach of contract: morale and opinion fall very hard, and the locker room notices."
	if bool(preview["walkout"]):
		consequence += " They are likely to walk out for a few weeks."
	var force_hint: Label = _hint(consequence)
	force_hint.add_theme_color_override("font_color", UITheme.ORANGE)
	_body.add_child(force_hint)

	# 4 and 5.
	var scrap := Button.new()
	scrap.text = "Scrap the match"
	scrap.pressed.connect(_answer.bind("scrap"))
	_body.add_child(scrap)
	var back := Button.new()
	back.text = "Don't run the show yet"
	back.pressed.connect(_back_out)
	_body.add_child(back)
	if _notes.size() > 0:
		_body.add_child(_hint("So far: %s" % " ".join(_notes)))

	await get_tree().process_frame
	_fit()
	popup_centered(size)


## (Phase 84) The two answers to a boundary objection, with what forcing it costs.
func _build_boundary_answers(w: Wrestler, objection: Dictionary) -> void:
	var preview: Dictionary = Resistance.preview_force(w, objection)
	var force := Button.new()
	force.text = "Force them into it (override their boundary)"
	UITheme.make_danger(force)
	force.pressed.connect(_answer.bind("force"))
	_body.add_child(force)
	var consequence: String = "Morale -%d and opinion of you -%d, and the rest of the locker room is unsettled." % [int(preview["morale"]), int(preview["opinion"])]
	if bool(preview["walkout"]):
		consequence += " They will walk out for a few weeks."
	var force_hint: Label = _hint(consequence)
	force_hint.add_theme_color_override("font_color", UITheme.RED)
	_body.add_child(force_hint)
	var scrap := Button.new()
	scrap.text = "Scrap the match"
	UITheme.make_primary(scrap)
	scrap.pressed.connect(_answer.bind("scrap"))
	_body.add_child(scrap)
	var back := Button.new()
	back.text = "Don't run the show yet"
	back.pressed.connect(_back_out)
	_body.add_child(back)
	if _notes.size() > 0:
		_body.add_child(_hint("So far: %s" % " ".join(_notes)))
	await get_tree().process_frame
	_fit()
	popup_centered(size)


func _hint(text: String) -> Label:
	var label := UITheme.label(text, "Small")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.custom_minimum_size = Vector2(580, 34)
	return label


func _on_promise() -> void:
	var kinds: Array[String] = Promises.get_offerable_kinds()
	_answer("promise", kinds[_promise_dropdown.get_selected()])


func _answer(response: String, promise_kind: String = "") -> void:
	var result: Dictionary = Resistance.respond(_show, _objections[_index], response, promise_kind)
	if not bool(result["ok"]):
		UIManager.show_toast(String(result["text"]), true)
		return
	_notes.append(String(result["text"]))
	_index += 1
	# (Phase 84) Objections about a match that has just been scrapped are moot.
	while _index < _objections.size() and not _show.matches.has(_objections[_index]["match"]):
		_index += 1
	if _index >= _objections.size():
		_finish(true)
	else:
		_build()


func _back_out() -> void:
	_finish(false)


func _finish(proceed: bool) -> void:
	if _done:
		return
	_done = true
	if proceed and not _notes.is_empty():
		UIManager.show_toast(_notes[-1])
	finished.emit(proceed)
	hide()


## Closed some other way: that is backing out.
func _on_hidden() -> void:
	if not _done:
		_done = true
		finished.emit(false)
	queue_free()
