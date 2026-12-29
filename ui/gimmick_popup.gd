extends PopupPanel
class_name GimmickPopup

## Choosing a new gimmick for a wrestler on your roster. Every gimmick is listed with how well
## it suits them, how hot it is with the fans right now, and how they would feel about it; pick
## one and Change. It costs three shows' wages for the new look, can only be done every 90 days,
## and the fans start cold on a new character. Rules are in simulation/gimmicks.gd. Built in code
## like every popup.
##
## Usage:
##   var popup := GimmickPopup.new()
##   add_child(popup)
##   popup.changed.connect(_build_profile)
##   popup.open(wrestler)

## Emitted after the gimmick has been changed - the screen should rebuild.
signal changed

var _wrestler: Wrestler = null
var _body: VBoxContainer = null
var _tree: Tree = null
var _blurb: Label = null
var _note: Label = null
var _change_button: Button = null
var _evolve_button: Button = null
var _selected: String = ""


func open(w: Wrestler) -> void:
	_wrestler = w
	exclusive = true
	popup_hide.connect(queue_free)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	_body.custom_minimum_size = Vector2(780, 0)
	add_child(_body)
	_build()
	await get_tree().process_frame
	var fit: Vector2 = _body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)


func _build() -> void:
	var w: Wrestler = _wrestler
	_body.add_child(UITheme.label("Gimmick for %s" % w.wrestler_name, "H1"))
	var current_fit: int = Gimmicks.get_fit(w, w.gimmick)
	_body.add_child(UITheme.label("Now: %s  -  suits them: %s  -  fans: %s  -  their view: %s" % [
		w.gimmick, Gimmicks.get_fit_word(current_fit).to_lower(), Gimmicks.get_fans_word(w.gimmick_over).to_lower(), Gimmicks.get_liking_word(w.gimmick_liking).to_lower()
	], "Dim"))

	_tree = Tree.new()
	_tree.columns = 4
	_tree.column_titles_visible = true
	_tree.hide_root = true
	var titles: Array[String] = ["Gimmick", "Suits them", "Fans right now", "Their view"]
	var widths: Array[int] = [230, 110, 150, 220]
	for i in range(4):
		_tree.set_column_title(i, titles[i])
		_tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		_tree.set_column_custom_minimum_width(i, widths[i])
		_tree.set_column_expand(i, i == 3)
	_tree.custom_minimum_size = Vector2(0, 400)
	var root: TreeItem = _tree.create_item()
	var dream: String = Gimmicks.get_dream(w)
	# (Phase 112) The characters theirs could grow into (Gimmicks.get_evolutions) are marked.
	var evolutions: Array[String] = Gimmicks.get_evolutions(w)
	var index: int = 0
	for entry in Gimmicks.get_ranked(w):
		var gimmick_name: String = entry["name"]
		var item: TreeItem = _tree.create_item(root)
		item.set_metadata(0, gimmick_name)
		var is_current: bool = gimmick_name == w.gimmick
		item.set_text(0, gimmick_name + ("  (now)" if is_current else ("  (could evolve)" if evolutions.has(gimmick_name) else "")))
		item.set_custom_font(0, UITheme.heading_font())
		if is_current:
			item.set_custom_color(0, UITheme.GOLD)
		var fit: int = int(entry["fit"])
		item.set_text(1, Gimmicks.get_fit_word(fit))
		item.set_custom_color(1, UITheme.tier_color(Gimmicks.get_fit_index(fit)))
		var trend: int = Gimmicks.get_trend(gimmick_name)
		item.set_text(2, Gimmicks.get_trend_word(trend) if gimmick_name != "None" else "-")
		item.set_custom_color(2, UITheme.tier_color(Gimmicks.get_trend_index(trend)) if gimmick_name != "None" else UITheme.TEXT_DIM)
		var view: int = Gimmicks.get_predicted_liking(w, gimmick_name)
		item.set_text(3, Gimmicks.get_liking_word(view) + ("  (their dream)" if gimmick_name == dream else ""))
		item.set_custom_color(3, UITheme.tier_color(Gimmicks.get_liking_index(view)))
		var stripe: Color = UITheme.BG_CARD if index % 2 == 0 else UITheme.BG_ROW_STRIPE
		for col in range(4):
			item.set_custom_bg_color(col, stripe)
		index += 1
	_tree.item_selected.connect(_on_selected)
	_body.add_child(_tree)

	_blurb = UITheme.label("Pick a gimmick to read about it.", "Dim")
	_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	_blurb.custom_minimum_size = Vector2(740, 48)
	_body.add_child(_blurb)
	_note = UITheme.label("", "Small")
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	_note.custom_minimum_size = Vector2(740, 40)
	_body.add_child(_note)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	_change_button = Button.new()
	_change_button.text = "Change gimmick"
	UITheme.make_primary(_change_button)
	_change_button.disabled = true
	_change_button.pressed.connect(_on_change)
	buttons.add_child(_change_button)
	# (Phase 112) Grow into a related character instead: most of the fans come along (Gimmicks.evolve).
	_evolve_button = Button.new()
	_evolve_button.text = "Evolve into it"
	_evolve_button.disabled = true
	_evolve_button.pressed.connect(_on_evolve)
	buttons.add_child(_evolve_button)
	_body.add_child(buttons)
	_body.add_child(_build_catchphrase_row())
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(hide)
	_body.add_child(close)
	_refresh_note()


func _on_selected() -> void:
	var item: TreeItem = _tree.get_selected()
	if item == null:
		return
	_selected = item.get_metadata(0)
	_blurb.text = "%s: %s" % [_selected, Gimmicks.get_blurb(_selected)]
	_refresh_note()


func _refresh_note() -> void:
	var error: String = Gimmicks.check_can_change(_wrestler)
	if error != "":
		_note.text = error
		_note.add_theme_color_override("font_color", UITheme.ORANGE)
	else:
		_note.text = "A new look costs %s and the fans start cold on it. You can only change once every %d days." % [UITheme.money(Gimmicks.get_change_cost(_wrestler)), Gimmicks.CHANGE_COOLDOWN_DAYS]
		_note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	_change_button.disabled = error != "" or _selected == "" or _selected == _wrestler.gimmick
	# (Phase 112) Evolving: only into a natural next step, after a while in the current character, for half the price.
	var evolve_problem: String = Gimmicks.check_can_evolve(_wrestler, _selected) if _selected != "" else "Pick a gimmick."
	_evolve_button.disabled = evolve_problem != ""
	_evolve_button.tooltip_text = evolve_problem if evolve_problem != "" else "Keeps %d%% of the fans' reaction and costs %s - half a change." % [int(round(Gimmicks.EVOLVE_KEEP * 100.0)), UITheme.money(int(round(Gimmicks.get_change_cost(_wrestler) * Gimmicks.EVOLVE_COST)))]


func _on_change() -> void:
	var result: Dictionary = Gimmicks.change(_wrestler, _selected)
	UIManager.show_toast(String(result["text"]), not bool(result["ok"]))
	if result["ok"]:
		changed.emit()
		hide()


func _on_evolve() -> void:
	var result: Dictionary = Gimmicks.evolve(_wrestler, _selected)
	UIManager.show_toast(String(result["text"]), not bool(result["ok"]))
	if result["ok"]:
		changed.emit()
		hide()


## (Phase 112) Their catchphrase: what it is now, suggestions for their character, or your own words.
func _build_catchphrase_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(UITheme.label("Catchphrase"))
	var edit := LineEdit.new()
	edit.text = _wrestler.catchphrase
	edit.placeholder_text = "None - the crowd has nothing to chant"
	edit.max_length = 60
	edit.custom_minimum_size.x = 340
	row.add_child(edit)
	var ideas := OptionButton.new()
	ideas.add_item("Ideas...")
	for line in Gimmicks.suggest_catchphrases(_wrestler):
		ideas.add_item(line)
	ideas.item_selected.connect(func(index: int) -> void:
		if index > 0:
			edit.text = ideas.get_item_text(index)
	)
	row.add_child(ideas)
	var set_button := Button.new()
	set_button.text = "Set"
	set_button.tooltip_text = "Free. A catchphrase the crowd chants lifts the fans' reaction to the character - more with good mic skills."
	set_button.pressed.connect(func() -> void:
		Gimmicks.set_catchphrase(_wrestler, edit.text)
		UIManager.show_toast(("%s's catchphrase: \"%s\"" % [_wrestler.wrestler_name, _wrestler.catchphrase]) if _wrestler.catchphrase != "" else "%s has no catchphrase now." % _wrestler.wrestler_name, false)
		changed.emit()
	)
	row.add_child(set_button)
	return row
