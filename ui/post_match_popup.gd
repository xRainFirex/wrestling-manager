extends OverlayPanel
class_name PostMatchPopup

## Books a post-match angle on a match (a beatdown, a run-in save or a staredown - see Angles). It runs straight after that match, counts towards the show's running
## time and builds heat between the people involved. Built in code like every popup, but an OVERLAY (see OverlayPanel). `open(show, match_index, existing)` EDITS a booked angle.
##
## Usage:
##   var popup := PostMatchPopup.new()
##   add_child(popup)
##   popup.added.connect(_build_profile)
##   popup.open(show, match_index)            # a new angle
##   popup.open(show, match_index, existing)  # edit one

## Emitted after an angle has been added to the show - the screen should rebuild.
signal added

var _show: Show = null
var _index: int = 0
var _kinds: Array[String] = []
var _helpers: Array[Wrestler] = []

var _kind_dropdown: OptionButton = null
var _helper_label: Label = null
var _helper_dropdown: OptionButton = null
var _minutes_spin: SpinBox = null
var _hint_label: Label = null
var _warning_label: Label = null
var _editing: Dictionary = {}


func open(target_show: Show, match_index: int, existing: Dictionary = {}) -> void:
	_show = target_show
	_index = match_index
	_editing = existing
	var match_data: Dictionary = _show.matches[_index]
	_kinds = Angles.get_kinds_for(match_data)
	_helpers = Angles.get_helpers(_show, match_data)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(520, 0)
	body.add_child(UITheme.label("Edit Post-Match Angle" if not existing.is_empty() else "Add a Post-Match Angle", "H2"))
	var about := UITheme.label("After: %s" % MatchTypes.describe_match(match_data), "Dim")
	about.autowrap_mode = TextServer.AUTOWRAP_WORD
	about.custom_minimum_size = Vector2(460, 0)
	body.add_child(about)

	body.add_child(UITheme.label("Angle", "Dim"))
	_kind_dropdown = OptionButton.new()
	for kind in _kinds:
		_kind_dropdown.add_item(kind)
	_kind_dropdown.item_selected.connect(func(_i): _refresh())
	body.add_child(_kind_dropdown)

	_helper_label = UITheme.label("Who", "Dim")
	body.add_child(_helper_label)
	_helper_dropdown = OptionButton.new()
	for w in _helpers:
		_helper_dropdown.add_item("%s  (%s)" % [w.wrestler_name, w.disposition])
	body.add_child(_helper_dropdown)

	var length_row := HBoxContainer.new()
	length_row.add_theme_constant_override("separation", 12)
	length_row.add_child(UITheme.label("Length", "Dim"))
	_minutes_spin = SpinBox.new()
	_minutes_spin.min_value = Shows.MIN_MINUTES
	_minutes_spin.max_value = 15
	_minutes_spin.suffix = "min"
	length_row.add_child(_minutes_spin)
	body.add_child(length_row)

	# Four lines are reserved for the hint so the popup never has to resize.
	_hint_label = UITheme.label("", "Small")
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_hint_label.custom_minimum_size = Vector2(460, 84)
	body.add_child(_hint_label)
	_warning_label = UITheme.label(" ")
	_warning_label.add_theme_color_override("font_color", UITheme.RED)
	_warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_warning_label.custom_minimum_size = Vector2(460, 30)
	body.add_child(_warning_label)

	var add_button := Button.new()
	add_button.text = "Save Changes" if not existing.is_empty() else "Add to Card"
	UITheme.make_primary(add_button)
	add_button.pressed.connect(_do_add)
	body.add_child(add_button)
	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(close)
	body.add_child(cancel_button)

	if not existing.is_empty():
		var kind_index: int = _kinds.find(String(existing["kind"]))
		if kind_index >= 0:
			_kind_dropdown.select(kind_index)
		for i in range(_helpers.size()):
			if _helpers[i].wrestler_name == String(existing.get("helper", "")):
				_helper_dropdown.select(i)
	_refresh()
	if not existing.is_empty():
		_minutes_spin.value = Shows.get_segment_minutes(existing)
	present(body)


func _selected_kind() -> String:
	return _kinds[_kind_dropdown.get_selected()] if _kind_dropdown.get_selected() >= 0 else _kinds[0]


func _selected_helper() -> String:
	if not Angles.NEEDS_HELPER.has(_selected_kind()) or _helper_dropdown.get_selected() < 0 or _helper_dropdown.get_selected() >= _helpers.size():
		return ""
	return _helpers[_helper_dropdown.get_selected()].wrestler_name


func _refresh() -> void:
	var kind: String = _selected_kind()
	var needs_helper: bool = Angles.NEEDS_HELPER.has(kind)
	_helper_label.visible = needs_helper
	_helper_dropdown.visible = needs_helper
	_helper_label.text = String(Angles.HELPER_LABELS.get(kind, "Who"))
	var match_data: Dictionary = _show.matches[_index]
	var winner_text: String = MatchTypes.describe_side(match_data["sides"][int(match_data["winner_side"])])
	var extra: String = ""
	match kind:
		"Post-Match Beatdown":
			extra = "%s attack the beaten side after the bell." % winner_text
		"Run-In Save":
			extra = "Someone from the back saves the beaten side from %s." % winner_text
		"Staredown":
			extra = "%s and the wrestler you pick stare each other down." % winner_text
	_hint_label.text = "%s\n%s\nIt runs right after the match and builds heat between the people in it (a running storyline between them counts it as a segment)." % [Storylines.SEGMENT_KINDS[kind]["blurb"], extra]
	_minutes_spin.value = Shows.default_segment_minutes(kind)
	_warning_label.text = " "
	if needs_helper and _helpers.is_empty():
		_warning_label.text = "Nobody is available to take part."


func _do_add() -> void:
	var kind: String = _selected_kind()
	var helper: String = _selected_helper()
	# An edit takes the old angle off the card while the new one is checked (a match carries only one), and puts it back if the new one is refused.
	var position: int = _show.segments.find(_editing) if not _editing.is_empty() else -1
	if position >= 0:
		_show.segments.remove_at(position)
	var problem: String = Angles.validate(_show, _index, kind, helper)
	if problem != "":
		if position >= 0:
			_show.segments.insert(position, _editing)
		_warning_label.text = problem
		return
	var angle: Dictionary = Angles.make(_show, _index, kind, helper, int(_minutes_spin.value))
	if position >= 0:
		_show.segments.insert(position, angle)
	else:
		_show.segments.append(angle)
	added.emit()
	close()
