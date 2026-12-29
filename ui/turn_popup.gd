extends PopupPanel
class_name TurnPopup

## Turning a wrestler face or heel (or to a tweener) on purpose. You choose the new alignment and how to do it - on
## the spot, or by repackaging them off TV for a few weeks - and the popup previews what it would cost before
## you commit. Rules are in simulation/alignment.gd. Built in code like every popup.
##
## Usage:
##   var popup := TurnPopup.new()
##   add_child(popup)
##   popup.changed.connect(_build_profile)
##   popup.open(wrestler)

## Emitted after the turn has been made - the screen should rebuild.
signal changed

const METHODS: Array[String] = ["Turn on the spot", "Repackage (off TV 2-4 weeks)"]

var _wrestler: Wrestler = null
var _options: Array[String] = []
var _method: String = METHODS[0]
var _alignment_dropdown: OptionButton = null
var _preview: Label = null
var _note: Label = null
var _turn_button: Button = null


func open(w: Wrestler) -> void:
	_wrestler = w
	_options = Alignment.get_options(w)
	exclusive = true
	popup_hide.connect(queue_free)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(560, 0)
	add_child(body)

	body.add_child(UITheme.label("Turn %s" % w.wrestler_name, "H1"))
	var now_row := HBoxContainer.new()
	now_row.add_theme_constant_override("separation", 10)
	now_row.add_child(UITheme.label("Now:", "Dim"))
	now_row.add_child(UITheme.badge(w.disposition, UITheme.disposition_color(w.disposition)))
	body.add_child(now_row)

	body.add_child(UITheme.label("Becomes", "Dim"))
	_alignment_dropdown = OptionButton.new()
	for option in _options:
		_alignment_dropdown.add_item(option)
	_alignment_dropdown.item_selected.connect(func(_i): _refresh())
	body.add_child(_alignment_dropdown)

	body.add_child(UITheme.label("How", "Dim"))
	body.add_child(UITheme.tab_bar(METHODS, _method, _on_method_chosen))

	# Reserved room for the preview, so the popup never has to resize.
	_preview = UITheme.label("", "Small")
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD
	_preview.custom_minimum_size = Vector2(540, 150)
	body.add_child(_preview)
	_note = UITheme.label("", "Small")
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	_note.custom_minimum_size = Vector2(540, 40)
	body.add_child(_note)

	_turn_button = Button.new()
	_turn_button.text = "Make the turn"
	UITheme.make_primary(_turn_button)
	_turn_button.pressed.connect(_on_turn)
	body.add_child(_turn_button)
	var close := Button.new()
	close.text = "Cancel"
	close.pressed.connect(hide)
	body.add_child(close)
	_refresh()

	await get_tree().process_frame
	var fit: Vector2 = body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)


func _on_method_chosen(method: String) -> void:
	_method = method
	_refresh()


func _repackage() -> bool:
	return _method == METHODS[1]


func _selected_alignment() -> String:
	return _options[_alignment_dropdown.get_selected()]


## What the turn would do, in words.
func _refresh() -> void:
	var w: Wrestler = _wrestler
	var new_side: String = _selected_alignment()
	var info: Dictionary = Alignment.get_preview(w, new_side)
	var lines: Array[String] = []

	if _repackage():
		lines.append("%s goes off TV for two to four weeks and comes back as a %s. They can't be booked in that time; the fans barely blink when they return, and you can change their gimmick without waiting." % [w.wrestler_name, new_side.to_lower()])
	else:
		lines.append("%s changes sides at once. The fans are baffled for about %d weeks: they lose popularity and momentum, the crowd cools on their gimmick, and they draw less until it settles." % [w.wrestler_name, int(Alignment.CONFUSION_DAYS / 7.0)])

	if w.gimmick != "None":
		var before: int = int(info["fit_before"])
		var after: int = int(info["fit_after"])
		var line: String = "Their gimmick, %s, suits them: %s" % [w.gimmick, Gimmicks.get_fit_word(before).to_lower()]
		if Gimmicks.get_fit_word(after) != Gimmicks.get_fit_word(before):
			line += " -> %s as a %s." % [Gimmicks.get_fit_word(after).to_lower(), new_side.to_lower()]
		else:
			line += " (no change)."
		lines.append(line)
	var stories: Array = info["storylines"]
	if not stories.is_empty():
		lines.append("Storylines that cool: %s." % ", ".join(stories))
	var groups: Array = info["groups"]
	if not groups.is_empty():
		lines.append("Team chemistry drops in %s." % ", ".join(groups))
	var booked: Array = info["booked"]
	if not booked.is_empty():
		if _repackage():
			lines.append("They are booked on %s - those matches will be called off." % UITheme.plural(booked.size(), "upcoming show"))
		else:
			lines.append("They are booked on %s." % UITheme.plural(booked.size(), "upcoming show"))
	_preview.text = "\n".join(lines)

	var error: String = Alignment.check_can_turn(w)
	if error != "":
		_note.text = error
		_note.add_theme_color_override("font_color", UITheme.ORANGE)
	else:
		_note.text = "A wrestler can only change sides once every %d days." % Alignment.COOLDOWN_DAYS
		_note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	_turn_button.disabled = error != ""


func _on_turn() -> void:
	var result: Dictionary = Alignment.turn(_wrestler, _selected_alignment(), _repackage())
	UIManager.show_toast(String(result["text"]), not bool(result["ok"]))
	if result["ok"]:
		changed.emit()
		hide()
