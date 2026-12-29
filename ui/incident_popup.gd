extends PopupPanel
class_name IncidentPopup

## A wrestler has gone online and caused trouble (see simulation/social.gd). Shows what they posted, how they feel about you, and the four
## answers: channel it into a storyline, fine them, give an official warning, or ignore it - each with what it will do. "Decide later" leaves
## it open (it is ignored for you after a week). Built in code like every popup.
##
## Usage:
##   var popup := IncidentPopup.new()
##   add_child(popup)
##   popup.closed.connect(func(): ...)
##   popup.open(incident)

## Emitted when the popup is gone, whether or not you decided.
signal closed

var _incident: Dictionary = {}
var _body: VBoxContainer = null


func open(incident: Dictionary) -> void:
	_incident = incident
	exclusive = true
	popup_hide.connect(_on_hidden)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	_body.custom_minimum_size = Vector2(620, 0)
	add_child(_body)
	_build()
	await get_tree().process_frame
	var fit: Vector2 = _body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)


func _build() -> void:
	var w: Wrestler = GameState.get_wrestler_by_name(_incident["wrestler"])
	_body.add_child(UITheme.label("%s is making noise online" % _incident["wrestler"], "H1"))
	_body.add_child(UITheme.label("%s  -  %s" % [Social.KIND_LABELS[_incident["kind"]], _incident["date"]], "Dim"))

	var quote := UITheme.label("%s  %s" % [Social.get_handle(w) if w != null else "", _incident["text"]], "H3")
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD
	quote.custom_minimum_size = Vector2(600, 56)
	quote.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	_body.add_child(quote)

	if w != null:
		var feelings := HFlowContainer.new()
		feelings.add_theme_constant_override("h_separation", 10)
		feelings.add_child(UITheme.badge(Contracts.get_influence_word(Contracts.get_influence(w)), UITheme.GOLD))
		feelings.add_child(UITheme.badge("Opinion of you: %s" % Contracts.get_opinion_word(w.opinion_of_you), UITheme.tier_color(clampi(int(w.opinion_of_you / 20.0), 0, 4))))
		feelings.add_child(UITheme.badge("Morale: %s" % GameState.get_reputation_tier(w.morale), UITheme.tier_color(GameState.get_tier_index(w.morale))))
		if w.warnings > 0:
			feelings.add_child(UITheme.badge(UITheme.plural(w.warnings, "warning"), UITheme.ORANGE))
		_body.add_child(feelings)

	for option in Social.get_options(_incident):
		var button := Button.new()
		button.text = String(option["label"])
		if option["id"] == "storyline":
			UITheme.make_primary(button)
		elif option["id"] == "fine":
			UITheme.make_danger(button)
		button.disabled = not bool(option["enabled"])
		button.pressed.connect(_answer.bind(String(option["id"])))
		_body.add_child(button)
		var hint := UITheme.label(String(option["hint"]) if bool(option["enabled"]) else String(option["reason"]), "Small")
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		hint.custom_minimum_size = Vector2(600, 34)
		if not bool(option["enabled"]):
			hint.add_theme_color_override("font_color", UITheme.ORANGE)
		_body.add_child(hint)

	var later := Button.new()
	later.text = "Decide later"
	later.pressed.connect(hide)
	_body.add_child(later)


func _answer(response: String) -> void:
	var result: Dictionary = Social.respond(_incident, response)
	UIManager.show_toast(String(result["text"]), not bool(result["ok"]))
	if bool(result["ok"]):
		UIManager.request_topbar_refresh()
		hide()


func _on_hidden() -> void:
	closed.emit()
	queue_free()
