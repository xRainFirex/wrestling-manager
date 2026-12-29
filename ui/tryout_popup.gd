extends PopupPanel
class_name TryoutPopup

## Books a free agent a tryout dark match (see simulation/tryouts.gd) - a show, a roster
## opponent, and who the booker wants to win. Built in code like every popup.
##
## Usage:
##   var popup := TryoutPopup.new()
##   add_child(popup)
##   popup.booked.connect(_rebuild_screen)
##   popup.open(wrestler)

## Emitted after a tryout is booked - the screen should rebuild.
signal booked

const WIDTH: int = 460

var _wrestler: Wrestler = null
var _show_dropdown: OptionButton = null
var _opponent_dropdown: OptionButton = null
var _winner_check: CheckBox = null
var _shows: Array[Show] = []
var _opponents: Array[Wrestler] = []
var _warning_label: Label = null


func open(w: Wrestler) -> void:
	_wrestler = w
	exclusive = true
	popup_hide.connect(queue_free)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(body)

	body.add_child(UITheme.label("Book a Tryout for %s" % w.wrestler_name, "H2"))
	body.add_child(_wrapped("A one-off dark match on the pre-show, paid at their usual rate: a look at them in the ring before you sign anything. They stay a free agent either way, and a little better scouted for having been seen work."))

	body.add_child(UITheme.label("Show", "Dim"))
	_show_dropdown = OptionButton.new()
	for show in GameState.events:
		if not show.is_completed and CardFlow.allows_dark(show):
			_shows.append(show)
			_show_dropdown.add_item("%s (%s)" % [show.show_name, show.show_type])
	body.add_child(_show_dropdown)

	body.add_child(UITheme.label("Opponent", "Dim"))
	_opponent_dropdown = OptionButton.new()
	for candidate in GameState.roster:
		if not candidate.is_injured and not Resistance.is_walked_out(candidate) and not Discipline.is_suspended(candidate) and not Alignment.is_repackaging(candidate):
			_opponents.append(candidate)
			_opponent_dropdown.add_item(candidate.wrestler_name)
	body.add_child(_opponent_dropdown)

	_winner_check = CheckBox.new()
	_winner_check.text = "Let them win"
	body.add_child(_winner_check)

	_warning_label = UITheme.label(" ")
	_warning_label.add_theme_color_override("font_color", UITheme.RED)
	_warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_warning_label.custom_minimum_size = Vector2(WIDTH - 20, 0)
	body.add_child(_warning_label)
	var prestige: String = Tryouts.get_prestige_refusal(w)
	if prestige != "":
		_warning_label.text = prestige
	elif _shows.is_empty():
		_warning_label.text = "No upcoming TV Show or PPV has a pre-show slot right now."
	elif _opponents.is_empty():
		_warning_label.text = "Nobody healthy and available on your roster right now."

	var go := Button.new()
	go.text = "Book the tryout"
	UITheme.make_primary(go)
	go.disabled = _shows.is_empty() or _opponents.is_empty() or prestige != ""
	go.pressed.connect(_do_it)
	body.add_child(go)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(hide)
	body.add_child(cancel)

	await get_tree().process_frame
	var fit: Vector2 = body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)


func _wrapped(text: String) -> Label:
	var label := UITheme.label(text, "Dim")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.custom_minimum_size = Vector2(WIDTH - 20, 0)
	return label


func _do_it() -> void:
	var show: Show = _shows[_show_dropdown.get_selected()]
	var opponent: Wrestler = _opponents[_opponent_dropdown.get_selected()]
	var result: Dictionary = Tryouts.book(_wrestler, opponent, show, _winner_check.button_pressed)
	if not bool(result["ok"]):
		_warning_label.text = String(result["text"])
		return
	UIManager.show_toast(String(result["text"]))
	booked.emit()
	hide()
