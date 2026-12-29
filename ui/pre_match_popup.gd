extends OverlayPanel
class_name PreMatchPopup

## (Phase 80 - the task called it phase 79) Books what happens BEFORE the bell of a match (see PreMatch): an entrance ambush, a promo, a
## spectacle entrance or a code of honour (clean, or a fake-out cheap shot). The incident, who starts it (someone in the match), who it is
## aimed at (for an ambush / code of honour - "Whoever fits" lets PreMatch.get_victim choose), its minutes (the kind's own range) and a
## hint with the effects and costs. An existing incident can be edited or removed. Built in code like every popup (an OVERLAY).
##
## Usage:
##   var popup := PreMatchPopup.new()
##   add_child(popup)
##   popup.added.connect(_on_pre_match_added.bind(show, match_index))
##   popup.open(show, match_index)

## Emitted with the incident to put on the match (PreMatch.make) - or {} when the player removed it.
signal added(pre_match_data: Dictionary)

const WIDTH: float = 620.0

var _show: Show = null
var _match: Dictionary = {}
var _kinds: Array[String] = []
var _participants: Array[String] = []
var _kind_dropdown: OptionButton = null
var _instigator_dropdown: OptionButton = null
var _victim_label: Label = null
var _victim_dropdown: OptionButton = null
var _minutes_spin: SpinBox = null
var _fake_out: CheckBox = null
var _hint_label: Label = null
var _warning_label: Label = null
var _add_button: Button = null


func open(target_show: Show, match_index: int) -> void:
	_show = target_show
	_match = target_show.matches[match_index]
	_kinds = PreMatch.get_allowed_incidents(_match)
	_participants = MatchTypes.get_participants(_match)
	var existing: Dictionary = _match.get("pre_match", {})

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(WIDTH, 0)
	body.add_child(UITheme.label("Edit Pre-Match Angle" if not existing.is_empty() else "Add a Pre-Match Angle", "H2"))
	var about := UITheme.label("Before: %s" % MatchTypes.describe_match(_match), "Dim")
	about.autowrap_mode = TextServer.AUTOWRAP_WORD
	about.custom_minimum_size = Vector2(WIDTH - 20, 0)
	body.add_child(about)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)

	grid.add_child(UITheme.label("Incident", "H3"))
	_kind_dropdown = OptionButton.new()
	for kind in _kinds:
		_kind_dropdown.add_item(kind)
	_kind_dropdown.item_selected.connect(func(_i): _on_kind_changed())
	grid.add_child(_kind_dropdown)

	grid.add_child(UITheme.label("Instigator", "H3"))
	_instigator_dropdown = OptionButton.new()
	for name_text in _participants:
		_instigator_dropdown.add_item(Personas.display(name_text))
	_instigator_dropdown.item_selected.connect(_on_instigator_changed.unbind(1))
	grid.add_child(_instigator_dropdown)

	_victim_label = UITheme.label("Aimed at", "H3")
	grid.add_child(_victim_label)
	_victim_dropdown = OptionButton.new()
	_victim_dropdown.item_selected.connect(func(_i): _refresh())
	grid.add_child(_victim_dropdown)

	grid.add_child(UITheme.label("Length", "H3"))
	_minutes_spin = SpinBox.new()
	_minutes_spin.suffix = "min"
	_minutes_spin.value_changed.connect(func(_v): _refresh())
	grid.add_child(_minutes_spin)

	_fake_out = CheckBox.new()
	_fake_out.text = "Fake-out cheap shot (the instigator blindsides them as the bell rings)"
	_fake_out.toggled.connect(func(_on): _refresh())
	body.add_child(_fake_out)

	# Five lines are reserved for the hint so the popup never has to resize.
	_hint_label = UITheme.label("", "Small")
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_hint_label.custom_minimum_size = Vector2(WIDTH - 20, 110)
	body.add_child(_hint_label)
	_warning_label = UITheme.label(" ")
	_warning_label.add_theme_color_override("font_color", UITheme.RED)
	_warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_warning_label.custom_minimum_size = Vector2(WIDTH - 20, 30)
	body.add_child(_warning_label)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	if not existing.is_empty():
		var remove := Button.new()
		remove.text = "Remove"
		UITheme.make_danger(remove)
		remove.pressed.connect(func():
			added.emit({})
			close())
		buttons.add_child(remove)
	_add_button = Button.new()
	_add_button.text = "Save Changes" if not existing.is_empty() else "Add"
	UITheme.make_primary(_add_button)
	_add_button.pressed.connect(_on_add)
	buttons.add_child(_add_button)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(close)
	buttons.add_child(cancel)
	body.add_child(buttons)

	# Start from the booked incident when editing.
	if not existing.is_empty():
		_kind_dropdown.select(maxi(_kinds.find(String(existing["kind"])), 0))
		_instigator_dropdown.select(maxi(_participants.find(String(existing["instigator"])), 0))
	_on_kind_changed()
	if not existing.is_empty():
		_minutes_spin.value = int(existing.get("minutes", 1))
		_fake_out.button_pressed = bool(existing.get("fake_out", false))
		var victims: Array[String] = _victims()
		_victim_dropdown.select(victims.find(String(existing.get("victim", ""))) + 1)
	_refresh()
	present(body)


func _kind() -> String:
	return _kinds[maxi(_kind_dropdown.selected, 0)] if not _kinds.is_empty() else ""


func _instigator() -> String:
	return _participants[maxi(_instigator_dropdown.selected, 0)] if not _participants.is_empty() else ""


## The instigator's opponents (everyone on another side).
func _victims() -> Array[String]:
	var found: Array[String] = []
	for side in _match["sides"]:
		if not (side as Array).has(_instigator()):
			for name_text in side:
				found.append(String(name_text))
	return found


func _on_instigator_changed() -> void:
	_fill_victims()
	_refresh()


func _fill_victims() -> void:
	_victim_dropdown.clear()
	_victim_dropdown.add_item("Whoever fits (a storyline rival first)")
	for name_text in _victims():
		_victim_dropdown.add_item(Personas.display(name_text))
	_victim_dropdown.select(0)


## A new kind: its minutes range and default, and whether it has a victim / a fake-out.
func _on_kind_changed() -> void:
	var info: Dictionary = PreMatch.INCIDENTS.get(_kind(), {"min": 1, "max": 4, "default": 2, "target": false})
	_minutes_spin.min_value = int(info["min"])
	_minutes_spin.max_value = int(info["max"])
	_minutes_spin.value = int(info["default"])
	var targeted: bool = bool(info["target"])
	_victim_label.visible = targeted
	_victim_dropdown.visible = targeted
	_fill_victims()
	_fake_out.visible = _kind() == PreMatch.CODE_OF_HONOR
	if not _fake_out.visible:
		_fake_out.button_pressed = false
	_refresh()


func _build() -> Dictionary:
	var pre_match: Dictionary = PreMatch.make(_kind(), _instigator(), int(_minutes_spin.value), _fake_out.button_pressed)
	var victims: Array[String] = _victims()
	var pick: int = _victim_dropdown.selected - 1
	if _victim_dropdown.visible and pick >= 0 and pick < victims.size():
		pre_match["victim"] = victims[pick]
	return pre_match


## The hint (what it does and what it costs, with the running time it adds) and any problem.
func _refresh() -> void:
	if _hint_label == null or _minutes_spin == null or _add_button == null:
		return
	var pre_match: Dictionary = _build()
	var kind: String = _kind()
	var hint: String = String(PreMatch.INCIDENTS.get(kind, {}).get("blurb", ""))
	if kind == PreMatch.PROMO:
		var w: Wrestler = GameState.get_wrestler_by_name(_instigator())
		if w != null:
			hint += " %s: mic skills %d, charisma %d." % [Personas.display_of(w), w.mic_skills, w.charisma]
	elif kind == PreMatch.SPECTACLE:
		hint += " Staging: about %d%% of the show's production cost." % int(round(PreMatch.SPECTACLE_COST * 100.0))
	elif bool(PreMatch.INCIDENTS.get(kind, {}).get("target", false)):
		hint += " Aimed at: %s." % Personas.display(PreMatch.get_victim(_match, pre_match))
	hint += " Adds %s to the show's running time." % UITheme.plural(int(pre_match["minutes"]), "minute")
	_hint_label.text = hint
	var problem: String = PreMatch.check(_match, pre_match)
	_warning_label.text = problem if problem != "" else " "
	_add_button.disabled = problem != ""


func _on_add() -> void:
	var pre_match: Dictionary = _build()
	if PreMatch.check(_match, pre_match) != "":
		return
	added.emit(pre_match)
	close()
