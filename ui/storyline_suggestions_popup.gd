extends OverlayPanel
class_name StorylineSuggestionsPopup

## (Phase 76) SUGGEST STORYLINE CARD: the assistant's suggestions for a show (Storylines.get_card_suggestions) - the next beat of every
## running storyline that isn't on the card, defences for champions who aren't booked, and grudge matches - each with a tick box, why it is
## suggested, and (for a match) a drop-down for the winner: the suggestion never decides who wins, the booker does. "Add Selected to Card"
## puts the ticked ones at the end of the running order (Storylines.apply_card_suggestion). Built in code like every popup.
##
## Usage:
##   var popup := StorylineSuggestionsPopup.new()
##   add_child(popup)
##   popup.added.connect(_rebuild_card)
##   popup.open(show)

## Emitted after suggestions were added to the card.
signal added

const WIDTH: float = 900.0

var _show: Show = null
## One per suggestion: {"suggestion", "check": CheckBox, "winner": OptionButton (null for a segment)}.
var _rows: Array[Dictionary] = []


func open(target_show: Show) -> void:
	_show = target_show
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(WIDTH, 0)
	root.add_theme_constant_override("separation", 12)
	root.add_child(UITheme.label("Suggest Storyline Card", "H1"))
	var suggestions: Array[Dictionary] = Storylines.get_card_suggestions(target_show)
	var intro := UITheme.label("What %s could use, most pressing first. Tick what you want and pick the winners - nothing is decided for you. Everything goes at the end of the running order; reorder it on the event page." % target_show.show_name, "Dim")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	intro.custom_minimum_size = Vector2(WIDTH - 20, 0)
	root.add_child(intro)
	if suggestions.is_empty():
		root.add_child(UITheme.label("Nothing to suggest: every running storyline is already on this card (or its people can't appear), and the card has no room left.", "H3"))
	for suggestion in suggestions:
		root.add_child(_build_row(suggestion))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	var add_button := Button.new()
	add_button.text = "Add Selected to Card"
	UITheme.make_primary(add_button)
	add_button.disabled = suggestions.is_empty()
	add_button.pressed.connect(_add_selected)
	buttons.add_child(add_button)
	var cancel := Button.new()
	cancel.text = "Close"
	cancel.pressed.connect(close)
	buttons.add_child(cancel)
	root.add_child(buttons)
	present(root)


func _build_row(suggestion: Dictionary) -> Control:
	var card: PanelContainer = UITheme.card("CardRow")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var check := CheckBox.new()
	check.button_pressed = true
	check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(check)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var is_match: bool = suggestion["type"] == "match"
	head.add_child(UITheme.badge("Match" if is_match else "Segment", UITheme.BLUE if is_match else UITheme.PURPLE))
	head.add_child(UITheme.label(String(suggestion["label"]), "H3"))
	head.add_child(UITheme.label("%d min" % int(suggestion.get("minutes", 0)), "Small"))
	info.add_child(head)
	var why := UITheme.label(String(suggestion["reason"]), "Small")
	why.autowrap_mode = TextServer.AUTOWRAP_WORD
	why.custom_minimum_size = Vector2(WIDTH - 360, 0)
	info.add_child(why)
	row.add_child(info)
	var winner: OptionButton = null
	if is_match:
		var sides: Array = suggestion["match"]["sides"]
		winner = OptionButton.new()
		winner.add_item("Pick the winner")
		for side in sides:
			winner.add_item("%s wins" % " & ".join(PackedStringArray(side)))
		winner.select(0)
		winner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		winner.tooltip_text = "Who wins is your call."
		row.add_child(winner)
	_rows.append({"suggestion": suggestion, "check": check, "winner": winner})
	return card


func _add_selected() -> void:
	# Every ticked match needs a winner first: the booker decides, never the assistant.
	for entry in _rows:
		if (entry["check"] as CheckBox).button_pressed and entry["winner"] != null and (entry["winner"] as OptionButton).selected <= 0:
			UIManager.show_toast("Pick a winner for %s." % entry["suggestion"]["label"], true)
			return
	var count: int = 0
	var problems: Array[String] = []
	for entry in _rows:
		if not (entry["check"] as CheckBox).button_pressed:
			continue
		var winner_side: int = (entry["winner"] as OptionButton).selected - 1 if entry["winner"] != null else -1
		var problem: String = Storylines.apply_card_suggestion(_show, entry["suggestion"], winner_side)
		if problem == "":
			count += 1
		else:
			problems.append(problem)
	if count > 0:
		UIManager.show_toast("Added %s to the card." % UITheme.plural(count, "item"))
		added.emit()
	if not problems.is_empty():
		UIManager.show_toast(problems[0], true)
	close()
