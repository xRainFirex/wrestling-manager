extends PopupPanel
class_name SaveLoadPopup

## The slot picker shown by the hamburger menu's "Save" and "Load Game".
## Lists the slots with what's saved in each (in-game date, roster size...),
## and saves to / loads from the one you choose. Built entirely in code, same
## way as every other popup (see docs/architecture/core.md's Popups section).
##
## Usage:
##   var popup := SaveLoadPopup.new()
##   add_child(popup)
##   popup.open(SaveLoadPopup.Purpose.SAVE)   # or Purpose.LOAD

## What the popup is being used for. (Not called Mode: PopupPanel is a Window,
## and Window already has its own Mode enum, which would clash.)
enum Purpose { SAVE, LOAD }

var _purpose: Purpose = Purpose.SAVE
var _body: VBoxContainer = null


func open(purpose: Purpose) -> void:
	_purpose = purpose
	exclusive = true
	# When the popup is closed (including by clicking outside it) clean it up.
	popup_hide.connect(queue_free)

	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 12)
	_body.custom_minimum_size = Vector2(620, 0)
	add_child(_body)

	_show_slot_list()
	# First open: size it to fit, centred. Later view changes only re-fit.
	await _fit_to_content()
	popup_centered(size)


## Waits a frame for the layout to settle, then sizes the popup window to its
## content (the popup's style adds 24px side / 22px top+bottom margins).
func _fit_to_content() -> void:
	await get_tree().process_frame
	var fit: Vector2 = _body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)


## Empties the body so a different view can be built in it.
func _clear_body() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()


# --- View 1: the list of slots -------------------------------------------------

func _show_slot_list() -> void:
	_clear_body()

	var title: String = "Save Game" if _purpose == Purpose.SAVE else "Load Game"
	_body.add_child(UITheme.label(title, "H2"))
	var hint: String = (
		"Choose a slot to save into." if _purpose == Purpose.SAVE
		else "Loading replaces your current game - save first if you need to."
	)
	_body.add_child(UITheme.label(hint, "Dim"))

	var slots: Array[String] = []
	if _purpose == Purpose.LOAD:
		slots.append(SaveManager.QUICK_SLOT)
		slots.append(SaveManager.AUTOSAVE_SLOT)
	slots.append_array(SaveManager.get_manual_slots())

	for slot in slots:
		_body.add_child(_build_slot_row(slot))

	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(hide)
	_body.add_child(close_button)


func _build_slot_row(slot: String) -> Control:
	var save: SaveGame = SaveManager.peek_slot(slot)
	var is_unreadable: bool = save == null and SaveManager.has_save(slot)

	var row_card: PanelContainer = UITheme.card("CardAlt")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row_card.add_child(row)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UITheme.label(SaveManager.get_slot_label(slot), "H3"))
	if save != null:
		var headline := UITheme.label(save.get_headline())
		headline.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
		info.add_child(headline)
		info.add_child(UITheme.label(save.get_summary(), "Dim"))
		info.add_child(UITheme.label("Saved " + save.get_saved_at_text(), "Small"))
	elif is_unreadable:
		var error_label := UITheme.label("This save can't be read (damaged, or from a different version of the game).", "Dim")
		error_label.add_theme_color_override("font_color", UITheme.RED)
		info.add_child(error_label)
	else:
		info.add_child(UITheme.label("Empty", "Small"))
	row.add_child(info)

	var action_button := Button.new()
	action_button.text = "Save" if _purpose == Purpose.SAVE else "Load"
	UITheme.make_primary(action_button)
	action_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Can't load an empty or unreadable slot.
	action_button.disabled = _purpose == Purpose.LOAD and save == null
	# .bind(...) gives each button its own fixed copy of its slot (the house
	# style for per-row callbacks - see docs/architecture/godot_gotchas.md).
	action_button.pressed.connect(_on_slot_chosen.bind(slot, save != null or is_unreadable))
	row.add_child(action_button)

	return row_card


func _on_slot_chosen(slot: String, slot_in_use: bool) -> void:
	if _purpose == Purpose.LOAD:
		_do_load(slot)
	elif slot_in_use:
		_show_overwrite_confirm(slot)
	else:
		_do_save(slot)


# --- View 2: "overwrite this save?" ----------------------------------------------

func _show_overwrite_confirm(slot: String) -> void:
	_clear_body()

	var message := UITheme.label(
		"%s already has a save in it. Overwrite it? This can't be undone." % SaveManager.get_slot_label(slot)
	)
	message.custom_minimum_size = Vector2(560, 0)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(message)

	var overwrite_button := Button.new()
	overwrite_button.text = "Overwrite"
	UITheme.make_danger(overwrite_button)
	overwrite_button.pressed.connect(_do_save.bind(slot))
	_body.add_child(overwrite_button)

	var back_button := Button.new()
	back_button.text = "Cancel"
	back_button.pressed.connect(_back_to_list)
	_body.add_child(back_button)

	await _fit_to_content()


func _back_to_list() -> void:
	_show_slot_list()
	await _fit_to_content()


# --- Doing the save / load ---------------------------------------------------------

func _do_save(slot: String) -> void:
	var error: Error = SaveManager.save_to_slot(slot)
	if error == OK:
		UIManager.show_toast("Game saved to %s" % SaveManager.get_slot_label(slot))
	else:
		UIManager.show_toast("Couldn't save the game (%s)" % error_string(error), true)
	hide()


func _do_load(slot: String) -> void:
	if SaveManager.load_from_slot(slot):
		UIManager.show_toast("Loaded %s" % SaveManager.get_slot_label(slot))
	else:
		UIManager.show_toast("Couldn't load that save", true)
	hide()
