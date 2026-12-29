extends PopupPanel
class_name AcademyPopup

## The card for one academy wrestler: either a PROSPECT you could sign (with the
## scouts' view of their potential) or a TRAINEE you have (set how they train,
## promote them to the roster, or let them go). Built in code like every popup.
##
## Usage:
##   var popup := AcademyPopup.new()
##   add_child(popup)
##   popup.changed.connect(_build_screen)
##   popup.open(wrestler, true)      # true = a prospect, false = a trainee

## Emitted after a signing, promotion, release or plan change - the screen should rebuild.
signal changed

var _wrestler: Wrestler = null
var _is_prospect: bool = false
var _body: VBoxContainer = null


func open(w: Wrestler, is_prospect: bool) -> void:
	_wrestler = w
	_is_prospect = is_prospect
	exclusive = true
	popup_hide.connect(queue_free)

	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	_body.custom_minimum_size = Vector2(740, 0)
	add_child(_body)

	_build()
	await get_tree().process_frame
	var fit: Vector2 = _body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)


func _build() -> void:
	var w: Wrestler = _wrestler
	_body.add_child(UITheme.label(w.wrestler_name, "H1"))
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 10)
	badges.add_child(UITheme.badge("Prospect" if _is_prospect else "In the academy", UITheme.TEAL if _is_prospect else UITheme.GREEN))
	badges.add_child(UITheme.badge(w.disposition, UITheme.disposition_color(w.disposition)))
	if not _is_prospect:
		var readiness: String = Development.get_readiness(w)
		badges.add_child(UITheme.badge(readiness, UITheme.GOLD if readiness == "Ready" else UITheme.TEXT_DIM))
	_body.add_child(badges)
	_body.add_child(UITheme.label("%s  -  %s  -  age %d" % [w.gimmick, w.nationality, w.age], "Dim"))

	var ratings := HBoxContainer.new()
	ratings.add_theme_constant_override("separation", 40)
	var ability_stars: float = (Development.estimate_ability(w) if _is_prospect else w.get_overall_rating()) / 20.0
	var ability_note: String = "give or take %s" % UITheme.plural(FreeAgency.get_ability_margin(), "point") if _is_prospect else ""
	ratings.add_child(_rating("Current ability (scout report)" if _is_prospect else "Current ability", ability_stars, UITheme.GOLD, ability_note))
	var potential_stars: float = (Development.estimate_potential(w) if _is_prospect else w.potential_rating) / 20.0
	var note: String = "give or take %s" % UITheme.plural(FreeAgency.get_report_margin(), "point") if _is_prospect else ""
	ratings.add_child(_rating("Potential (scout report)" if _is_prospect else "Potential", potential_stars, UITheme.GOLD_LIGHT, note))
	if not _is_prospect:
		ratings.add_child(_rating("Ready at", Development.get_ready_level() / 20.0, UITheme.TEXT_DIM, "the roster's level"))
	_body.add_child(ratings)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 36)
	columns.add_child(_stat_column("Styles", [
		["Brawling", w.brawling], ["Technical", w.technical], ["Submission", w.submission],
		["High Flying", w.high_flying], ["Hardcore", w.hardcore], ["Powerhouse", w.powerhouse],
	], UITheme.GOLD))
	columns.add_child(_stat_column("Physical", [
		["Strength", w.strength], ["Stamina", w.stamina], ["Fitness", w.fitness], ["Speed", w.speed],
		["Agility", w.agility], ["Resilience", w.resilience],
	], UITheme.BLUE))
	columns.add_child(_stat_column("Character", [
		["Charisma", w.charisma], ["Mic Skills", w.mic_skills], ["Star Power", w.star_power], ["Determination", w.determination],
	], UITheme.TEAL))
	for column in columns.get_children():
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(columns)

	# What the scouts say (more, and more detailed, with better scouts).
	var scout_notes: Array[String] = Scouting.get_notes(w, _is_prospect)
	var notes_card: PanelContainer = UITheme.titled_card("Scouting Notes", "CardAlt")
	var notes_body: VBoxContainer = UITheme.card_body(notes_card)
	notes_body.add_theme_constant_override("separation", 4)
	for scout_note in scout_notes:
		var line := UITheme.label("-  %s" % scout_note, "Small")
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.custom_minimum_size = Vector2(700, 0)
		notes_body.add_child(line)
	if Staff.get_members("Scout").is_empty():
		notes_body.add_child(UITheme.label("Hire a Scout for fuller notes, including things you can't see yourself.", "Dim"))
	_body.add_child(notes_card)

	_body.add_child(UITheme.kv("Monthly stipend", UITheme.money(Development.get_stipend(w))))
	if _is_prospect:
		_build_prospect_actions()
	else:
		_build_trainee_actions()

	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(hide)
	_body.add_child(close_button)


func _build_prospect_actions() -> void:
	var w: Wrestler = _wrestler
	_body.add_child(UITheme.kv("Signing fee", UITheme.money(Development.get_signing_fee(w))))
	var has_place: bool = Development.has_free_place()
	var can_afford: bool = GameState.finances.balance >= Development.get_signing_fee(w)
	var sign_button := Button.new()
	sign_button.text = "Sign %s to the academy" % w.wrestler_name
	UITheme.make_primary(sign_button)
	sign_button.disabled = not (has_place and can_afford)
	sign_button.pressed.connect(func():
		var error: String = Development.sign(w)
		if error == "":
			UIManager.show_toast("%s joined the academy" % w.wrestler_name)
			changed.emit()
		else:
			UIManager.show_toast(error, true)
		hide()
	)
	_body.add_child(sign_button)
	var text: String = "%d of %d academy places filled." % [GameState.trainees.size(), Development.get_places()]
	var color: Color = UITheme.TEXT_DIM
	if not has_place:
		text = "The academy is full - promote or release a trainee first."
		color = UITheme.ORANGE
	elif not can_afford:
		text = "You can't afford the signing fee."
		color = UITheme.ORANGE
	var label := UITheme.label(text, "Small")
	label.add_theme_color_override("font_color", color)
	_body.add_child(label)


func _build_trainee_actions() -> void:
	var w: Wrestler = _wrestler
	_body.add_child(UITheme.kv("In the academy", UITheme.plural(w.academy_months, "month")))
	_body.add_child(UITheme.kv("Gains this month / last", "+%d / +%d" % [w.gains_this_month, w.gains_last_month]))

	var plan := HBoxContainer.new()
	plan.add_theme_constant_override("separation", 12)
	plan.add_child(UITheme.label("Training:", "Dim"))
	var focus_option := OptionButton.new()
	for focus in Training.FOCUSES:
		focus_option.add_item(focus)
	focus_option.select(Training.FOCUSES.find(w.training_focus))
	plan.add_child(focus_option)
	var intensity_names: Array = Training.INTENSITIES.keys()
	var intensity_option := OptionButton.new()
	for intensity in intensity_names:
		intensity_option.add_item(intensity)
	# (Phase 75) Heavy needs a training facility (Training.is_intensity_allowed).
	for i in range(intensity_names.size()):
		if not Training.is_intensity_allowed(String(intensity_names[i])):
			intensity_option.set_item_disabled(i, true)
			intensity_option.set_item_tooltip(i, "Needs a better training facility - ask the board (Boardroom -> Board Requests).")
	intensity_option.select(intensity_names.find(w.training_intensity))
	plan.add_child(intensity_option)
	var save_plan := Button.new()
	save_plan.text = "Save plan"
	save_plan.pressed.connect(func():
		Training.set_focus(w, Training.FOCUSES[focus_option.get_selected()])
		Training.set_intensity(w, intensity_names[intensity_option.get_selected()])
		UIManager.show_toast("Plan saved")
		changed.emit()
	)
	plan.add_child(save_plan)
	_body.add_child(plan)

	var has_spot: bool = FreeAgency.has_free_spot()
	var promote_button := Button.new()
	promote_button.text = "Promote to the roster"
	UITheme.make_primary(promote_button)
	promote_button.disabled = not has_spot
	promote_button.pressed.connect(func():
		var error: String = Development.promote(w)
		if error == "":
			UIManager.show_toast("%s promoted to the roster" % w.wrestler_name)
			changed.emit()
		else:
			UIManager.show_toast(error, true)
		hide()
	)
	_body.add_child(promote_button)
	if not has_spot:
		var full := UITheme.label("Your roster is full - release someone first.", "Small")
		full.add_theme_color_override("font_color", UITheme.ORANGE)
		_body.add_child(full)
	elif not Development.is_ready(w):
		_body.add_child(UITheme.label("Not ready yet - they'll be under-matched on the roster.", "Small"))

	var release_button := Button.new()
	release_button.text = "Release from the academy"
	UITheme.make_danger(release_button)
	release_button.pressed.connect(func():
		Development.release(w)
		UIManager.show_toast("%s released" % w.wrestler_name)
		changed.emit()
		hide()
	)
	_body.add_child(release_button)


func _rating(caption_text: String, stars_value: float, color: Color, note: String) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.add_child(UITheme.caption(caption_text))
	var stars := UITheme.label(MatchEngine.format_star_rating(stars_value, false), "H2")
	stars.add_theme_color_override("font_color", color)
	column.add_child(stars)
	if note != "":
		column.add_child(UITheme.label(note, "Small"))
	return column


func _stat_column(title: String, stats: Array, color: Color) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	var caption := UITheme.caption(title)
	caption.add_theme_color_override("font_color", color)
	column.add_child(caption)
	for stat in stats:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_label := UITheme.label(stat[0], "Dim")
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		row.add_child(UITheme.stat_bar(float(stat[1]), 80.0))
		column.add_child(row)
	return column
