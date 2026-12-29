extends PopupPanel
class_name PersonaPopup

## Two small forms for a wrestler's character (see simulation/personas.gd), built in code like every popup:
##   open_add(w)     - give them an ALTER-EGO: a ring name, a gimmick and a face / heel side (costs what a new gimmick costs)
##   open_rename(w)  - change the ring name of the persona they are working as now (display-only; the fans have to learn it)
##
## Usage:
##   var popup := PersonaPopup.new()
##   add_child(popup)
##   popup.changed.connect(_build_profile)
##   popup.open_add(wrestler)

## Emitted after the change has been made - the screen should rebuild.
signal changed

const WIDTH: int = 460

var _wrestler: Wrestler = null
var _adding: bool = true
var _name_edit: LineEdit = null
var _gimmick_dropdown: OptionButton = null
var _disposition_dropdown: OptionButton = null
var _mask_check: CheckBox = null
var _gimmick_names: Array[String] = []
var _info_label: Label = null
var _warning_label: Label = null
var _suggestions: Array[String] = []
var _suggestion_gimmick: String = ""
var _suggestion_index: int = 0


func open_add(w: Wrestler) -> void:
	_wrestler = w
	_adding = true
	_open()


func open_rename(w: Wrestler) -> void:
	_wrestler = w
	_adding = false
	_open()


func _open() -> void:
	exclusive = true
	popup_hide.connect(queue_free)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(body)

	if _adding:
		body.add_child(UITheme.label("A New Character for %s" % _wrestler.wrestler_name, "H2"))
		body.add_child(_wrapped("Same person, different character: its own ring name, gimmick and side, and its own fans. You choose who works each show.", "Dim"))
	else:
		body.add_child(UITheme.label("New Ring Name for %s" % _wrestler.get_display_name(), "H2"))
		body.add_child(_wrapped("Only what the fans call them changes (their real name and everything about them stays). The fans have to learn the new name.", "Dim"))

	body.add_child(UITheme.label("Ring name", "Dim"))
	_name_edit = LineEdit.new()
	_name_edit.max_length = Personas.MAX_NAME_LENGTH
	_name_edit.placeholder_text = "e.g. Dude Love" if _adding else _wrestler.get_display_name()
	_name_edit.text = "" if _adding else _wrestler.get_display_name()
	_name_edit.text_changed.connect(func(_t): _refresh())
	body.add_child(_name_edit)
	var suggest_btn := Button.new()
	suggest_btn.text = "Suggest a name"
	suggest_btn.tooltip_text = "A ring name that fits the gimmick (rolls through a few options)."
	suggest_btn.pressed.connect(_suggest_name)
	body.add_child(suggest_btn)

	if _adding:
		body.add_child(UITheme.label("Gimmick", "Dim"))
		_gimmick_dropdown = OptionButton.new()
		var ranked: Array[Dictionary] = Gimmicks.get_ranked(_wrestler)
		for entry in ranked:
			_gimmick_names.append(String(entry["name"]))
			_gimmick_dropdown.add_item("%s  (suits them: %s)" % [entry["name"], Gimmicks.get_fit_word(int(entry["fit"]))])
		_gimmick_dropdown.item_selected.connect(func(_i): _refresh())
		body.add_child(_gimmick_dropdown)
		body.add_child(UITheme.label("Side", "Dim"))
		_disposition_dropdown = OptionButton.new()
		for side in Personas.DISPOSITIONS:
			_disposition_dropdown.add_item(side)
		# The opposite of what they are now makes the best second character.
		_disposition_dropdown.select(1 if _wrestler.disposition == "Face" else 0)
		body.add_child(_disposition_dropdown)
		_mask_check = CheckBox.new()
		_mask_check.text = "Works under a mask"
		_mask_check.tooltip_text = "Nobody knows who is under the mask. It is what the masked storylines (Who's Behind the Mask?, Mask vs. Hair) are built on."
		body.add_child(_mask_check)

	_info_label = _wrapped("", "Small")
	body.add_child(_info_label)
	_warning_label = UITheme.label(" ")
	_warning_label.add_theme_color_override("font_color", UITheme.RED)
	_warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_warning_label.custom_minimum_size = Vector2(WIDTH - 20, 30)
	body.add_child(_warning_label)

	var go := Button.new()
	go.text = "Create persona" if _adding else "Change name"
	UITheme.make_primary(go)
	go.pressed.connect(_do_it)
	body.add_child(go)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(hide)
	body.add_child(cancel)

	_refresh()
	await get_tree().process_frame
	var fit: Vector2 = body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)


func _wrapped(text: String, variation: String) -> Label:
	var label := UITheme.label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.custom_minimum_size = Vector2(WIDTH - 20, 0)
	return label


## Fills the ring name field with a gimmick-aware suggestion, rolling through a fresh batch each
## time the button is pressed (re-rolling from scratch if the gimmick choice has changed since).
func _suggest_name() -> void:
	var gimmick: String = _selected_gimmick() if _adding else _wrestler.gimmick
	if _suggestions.is_empty() or _suggestion_gimmick != gimmick or _suggestion_index >= _suggestions.size():
		_suggestions = Personas.suggest_ring_names(_wrestler, gimmick, 8)
		_suggestion_gimmick = gimmick
		_suggestion_index = 0
	if _suggestions.is_empty():
		return
	_name_edit.text = _suggestions[_suggestion_index]
	_suggestion_index += 1
	_refresh()


func _selected_gimmick() -> String:
	var index: int = _gimmick_dropdown.get_selected() if _gimmick_dropdown != null else -1
	return _gimmick_names[index] if index >= 0 and index < _gimmick_names.size() else "None"


func _refresh() -> void:
	if _adding:
		var fit: int = Gimmicks.get_fit(_wrestler, _selected_gimmick())
		_info_label.text = "Costs %s (paid as Production, like a new gimmick). The fans start cold on it, %s. They can have up to %d personas." % [
			UITheme.money(Gimmicks.get_change_cost(_wrestler)), "less so as it suits them: %s" % Gimmicks.get_fit_word(fit).to_lower(), Personas.MAX_PERSONAS]
		_warning_label.text = Personas.check_can_add(_wrestler)
	else:
		_info_label.text = "Costs %s. The fans lose about %d points of their reaction while they learn the new name. A name can only be changed every %d days." % [
			UITheme.money(_wrestler.salary_per_show), Personas.NAME_CHANGE_FAN_LOSS, Personas.NAME_CHANGE_COOLDOWN_DAYS]
		_warning_label.text = Personas.check_can_rename(_wrestler)
	if _warning_label.text == "":
		_warning_label.text = " "


func _do_it() -> void:
	var result: Dictionary
	if _adding:
		result = Personas.add_persona(_wrestler, _name_edit.text, _selected_gimmick(), Personas.DISPOSITIONS[_disposition_dropdown.get_selected()], _mask_check.button_pressed)
	else:
		result = Personas.change_ring_name(_wrestler, _name_edit.text)
	if not bool(result["ok"]):
		_warning_label.text = String(result["text"])
		return
	UIManager.show_toast(String(result["text"]))
	changed.emit()
	hide()
