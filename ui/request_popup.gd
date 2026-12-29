extends PopupPanel
class_name RequestPopup

## Answering a wrestler's request (see simulation/requests.gd): a wrestler who wants a new
## contract, wants out, or wants you to sign a relative. Open from the Inbox message. Built
## in code like every popup; the outcome of each choice is shown in words.
##
## Usage:
##   var popup := RequestPopup.new()
##   add_child(popup)
##   popup.answered.connect(_build_screen)
##   popup.negotiate_requested.connect(_open_negotiation)
##   popup.open(message)

## Emitted after the request has been dealt with - the screen should rebuild.
signal answered
## The player chose to negotiate: this card closes, then the screen opens a ContractPopup
## for `wrestler` (a free agent to sign when `is_signing`, or the requester for a new deal).
signal negotiate_requested(message: Dictionary, wrestler: Wrestler, is_signing: bool)

var _message: Dictionary = {}
var _wrestler: Wrestler = null
var _body: VBoxContainer = null
var _kind: String = ""
var _convince_option: OptionButton = null


func open(message: Dictionary) -> void:
	_message = message
	var request: Dictionary = message["request"]
	_kind = request["kind"]
	_wrestler = GameState.get_wrestler_by_name(request["wrestler"])
	exclusive = true
	popup_hide.connect(queue_free)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	_body.custom_minimum_size = Vector2(560, 0)
	add_child(_body)
	_build()
	await get_tree().process_frame
	var fit: Vector2 = _body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)


func _build() -> void:
	if _wrestler == null or not Requests.is_open(_message):
		_body.add_child(UITheme.label("Nothing to answer", "H2"))
		_body.add_child(UITheme.label("This request has already been dealt with, or they are no longer here.", "Dim"))
		_add_close()
		return

	var w: Wrestler = _wrestler
	_body.add_child(UITheme.label(String(_message["subject"]), "H2"))
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 10)
	badges.add_child(UITheme.badge("Morale: %s" % GameState.get_reputation_tier(w.morale), UITheme.tier_color(GameState.get_tier_index(w.morale))))
	badges.add_child(UITheme.badge("Opinion of you: %s" % Contracts.get_opinion_word(w.opinion_of_you), UITheme.tier_color(clampi(int(w.opinion_of_you / 20.0), 0, 4))))
	badges.add_child(UITheme.badge("%s" % Contracts.get_influence_word(Contracts.get_influence(w)), UITheme.TEXT_DIM))
	_body.add_child(badges)
	var text := UITheme.label(String(_message["body"]).replace(" Open this message and choose how to respond.", ""))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size = Vector2(520, 0)
	_body.add_child(text)

	match _kind:
		"raise":
			_add_button("Negotiate a new contract", UITheme.make_primary, func(): _negotiate(w, false))
			_add_convince("Or offer something instead of money:", false)
			_add_button("Refuse: they'll have to live with their contract", UITheme.make_danger, func(): _show_result(Requests.refuse(_message)))
		"leave":
			_add_button("Let them go (no severance, no hard feelings)", UITheme.make_primary, func(): _show_result(Requests.grant_release(_message)))
			_add_convince("Try to talk them round with:", true)
			_add_button("Refuse: hold them to their contract", UITheme.make_danger, func(): _show_result(Requests.refuse(_message)))
		"pitch_feud", "pitch_push", "pitch_team", "pitch_stable", "suggest_team", "suggest_stable":
			var effect := UITheme.label(Pitches.get_effect_text(_kind), "Small")
			effect.autowrap_mode = TextServer.AUTOWRAP_WORD
			effect.custom_minimum_size = Vector2(520, 0)
			_body.add_child(effect)
			var problem: String = Pitches.check_can_accept(_message["request"])
			if problem != "":
				var blocked := UITheme.label("Not possible right now: %s" % problem, "Small")
				blocked.add_theme_color_override("font_color", UITheme.ORANGE)
				blocked.autowrap_mode = TextServer.AUTOWRAP_WORD
				blocked.custom_minimum_size = Vector2(520, 0)
				_body.add_child(blocked)
			_add_button("Approve", UITheme.make_primary, func():
				var result: Dictionary = Pitches.accept(_message)
				_show_result(String(result["text"]), bool(result["ok"]))
			)
			_add_button("Turn it down", UITheme.make_danger, func(): _show_result(Requests.refuse(_message)))
		"gimmick":
			_add_button("Let them become \"%s\"" % String(_message["request"]["target"]), UITheme.make_primary, func(): _show_result(Requests.grant_gimmick(_message)))
			_add_convince("Or try to talk them into keeping it, with:", true)
			_add_button("Refuse: they'll keep the gimmick", UITheme.make_danger, func(): _show_result(Requests.refuse(_message)))
		_:
			var target: Wrestler = GameState.find_wrestler_anywhere(String(_message["request"]["target"]))
			if target != null and GameState.free_agents.has(target):
				_add_button("Open talks with %s" % target.wrestler_name, UITheme.make_primary, func(): _negotiate(target, true))
			else:
				_body.add_child(UITheme.label("%s is no longer available." % _message["request"]["target"], "Dim"))
			_add_button("Decline", UITheme.make_danger, func(): _show_result(Requests.refuse(_message)))
	_add_close("Decide later")


func _add_button(label_text: String, styler: Callable, action: Callable) -> void:
	var button := Button.new()
	button.text = label_text
	styler.call(button)
	button.pressed.connect(action)
	_body.add_child(button)


## A drop-down of things to offer, with a button to try it. `with_raise`: a 20% raise is one
## of the choices.
func _add_convince(caption_text: String, with_raise: bool) -> void:
	_body.add_child(UITheme.label(caption_text, "Dim"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_convince_option = OptionButton.new()
	_convince_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if with_raise:
		_convince_option.add_item("A 20% raise, right now", 0)
	var kinds: Array[String] = Promises.get_offerable_kinds()
	for i in range(kinds.size()):
		_convince_option.add_item("A promise: %s" % String(Promises.KINDS[kinds[i]]["label"]).to_lower(), i + 1)
	row.add_child(_convince_option)
	var go := Button.new()
	go.text = "Offer it"
	go.pressed.connect(func():
		var id: int = _convince_option.get_selected_id()
		var choice: String = "raise" if id == 0 else kinds[id - 1]
		var result: Dictionary = Requests.convince(_message, choice)
		_show_result(String(result["text"]), bool(result["ok"]))
	)
	row.add_child(go)
	_body.add_child(row)


func _add_close(label_text: String = "Close") -> void:
	var close := Button.new()
	close.text = label_text
	close.pressed.connect(hide)
	_body.add_child(close)


func _negotiate(subject: Wrestler, is_signing: bool) -> void:
	hide()
	negotiate_requested.emit(_message, subject, is_signing)


## Replaces the card's content with the outcome.
func _show_result(text: String, good: bool = true) -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var title := UITheme.label("Done" if good else "It didn't work", "H2")
	title.add_theme_color_override("font_color", UITheme.GREEN if good else UITheme.ORANGE)
	_body.add_child(title)
	var label := UITheme.label(text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.custom_minimum_size = Vector2(520, 0)
	_body.add_child(label)
	var close := Button.new()
	close.text = "Close"
	UITheme.make_primary(close)
	close.pressed.connect(func():
		answered.emit()
		hide()
	)
	_body.add_child(close)
	await get_tree().process_frame
	var fit: Vector2 = _body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)
