extends PopupPanel
class_name BoardOfferPopup

## The board's decision when the booker's contract has run out: an offer (longer and better
## the more they trust you), which you can accept, try to improve once, or turn down - or,
## if they have lost faith in you for good, your dismissal. Rules in simulation/career.gd.
## Built in code like every popup.
##
## Usage:
##   var popup := BoardOfferPopup.new()
##   add_child(popup)
##   popup.finished.connect(_refresh)
##   popup.open()

## Emitted when the decision has been made (a new contract, or the career ended).
signal finished(career_ended: bool)

var _offer: Dictionary = {}
var _body: VBoxContainer = null
var _terms: VBoxContainer = null
var _note: Label = null
var _more_button: Button = null


func open() -> void:
	_offer = Career.get_offer()
	exclusive = true
	popup_hide.connect(queue_free)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 12)
	_body.custom_minimum_size = Vector2(560, 0)
	add_child(_body)
	_build()
	await get_tree().process_frame
	var fit: Vector2 = _body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)


func _build() -> void:
	var player: PlayerProfile = GameState.player
	# (Phase 105) A promotion in administration (Debt) ends the career through this popup too.
	var administration: bool = GameState.finances != null and GameState.finances.in_administration
	_body.add_child(UITheme.label("Administration" if administration else "Your contract with the board", "H1"))
	var text := UITheme.label(String(_offer["text"]))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size = Vector2(520, 0)
	_body.add_child(text)

	if _offer["dismissed"]:
		var leave := Button.new()
		leave.text = "Clear your desk"
		UITheme.make_danger(leave)
		leave.pressed.connect(func():
			Career.end_career(false)
			finished.emit(true)
			hide()
		)
		_body.add_child(leave)
		return

	_terms = VBoxContainer.new()
	_terms.add_theme_constant_override("separation", 6)
	_body.add_child(_terms)
	_refresh_terms()

	_note = UITheme.label("", "Small")
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	_note.custom_minimum_size = Vector2(520, 40)
	_body.add_child(_note)

	var accept := Button.new()
	accept.text = "Accept"
	UITheme.make_primary(accept)
	accept.pressed.connect(func():
		Career.accept_offer(_offer)
		UIManager.show_toast("You signed a new contract")
		finished.emit(false)
		hide()
	)
	_body.add_child(accept)

	_more_button = Button.new()
	_more_button.text = "Ask for 10%% more (%d%% chance, one try)" % int(round(float(_offer["chance_more"]) * 100.0))
	_more_button.pressed.connect(func():
		var worked: bool = Career.ask_for_more(_offer)
		_more_button.disabled = true
		_note.text = "The board agrees to more money." if worked else "The board won't move: the offer stands."
		_note.add_theme_color_override("font_color", UITheme.GREEN if worked else UITheme.ORANGE)
		_refresh_terms()
	)
	_body.add_child(_more_button)

	var quit := Button.new()
	quit.text = "Turn it down and resign"
	UITheme.make_danger(quit)
	quit.pressed.connect(func():
		Career.end_career(true)
		finished.emit(true)
		hide()
	)
	_body.add_child(quit)
	if player != null and player.on_probation:
		var reminder := UITheme.label("You are currently on probation.", "Small")
		_body.add_child(reminder)


func _refresh_terms() -> void:
	for child in _terms.get_children():
		child.queue_free()
	_terms.add_child(UITheme.kv("Salary", "%s a month (paid by the owners)" % UITheme.money(int(_offer["salary"]))))
	_terms.add_child(UITheme.kv("Length", UITheme.plural(int(_offer["months"]), "month")))
	if _offer["probation"]:
		_terms.add_child(UITheme.kv("Conditions", "Probation: one more chance", UITheme.RED))
	var player: PlayerProfile = GameState.player
	if player != null:
		_terms.add_child(UITheme.kv("Now", "%s a month" % UITheme.money(player.salary_per_month)))
