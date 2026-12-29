extends Control

## Attach to TitleDetailScreen root. Shows full info for
## GameState.selected_title as cards, plus management actions: change brand,
## vacate, retire, delete (with a warning popup).

## (A getter, not a const: the colour follows the Settings theme - UITheme.apply_palette.)
static var COLOR_STAT_LOW: Color:
	get: return UITheme.RED

@onready var page: VBoxContainer = $Page
var content: VBoxContainer = null    # the scrolling column inside the locked frame (rebuilt with the page)


func _ready() -> void:
	_build_profile()


func _build_profile() -> void:
	var frame: Dictionary = UITheme.scroll_frame(page, "")
	content = frame["content"]

	var title: Title = GameState.selected_title
	if title == null:
		content.add_child(UITheme.label("No title selected.", "Dim"))
		return

	UIManager.set_crumb(Breadcrumb.for_title(title))
	_fill_strip(title, frame)
	content.add_child(_build_reign_info(title))

	var lower_row := HBoxContainer.new()
	lower_row.add_theme_constant_override("separation", 24)
	for card in [_build_staff_section(title), _build_history(title)]:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lower_row.add_child(card)
	content.add_child(lower_row)

	content.add_child(_build_actions(title))


## (Phase 66) The old hero card only restated the belt's name (now the top bar's context): its badges go into the frame's meta strip and
## the brand picker into its action strip, so the champion card starts at the top of the page.
func _fill_strip(title: Title, frame: Dictionary) -> void:
	var status_color: Color = UITheme.GREEN
	if title.get_status() == "Vacant":
		status_color = UITheme.RED
	elif title.get_status() == "Retired":
		status_color = UITheme.TEXT_MUTED

	var meta: HBoxContainer = frame["meta"]
	meta.add_child(UITheme.badge(title.title_type, UITheme.GOLD))
	if title.division != Divisions.MEN:
		meta.add_child(UITheme.badge("%s division" % title.division, UITheme.PINK if title.division == Divisions.WOMEN else UITheme.PURPLE))
	meta.add_child(UITheme.badge(title.get_status(), status_color))

	var brand_row := HBoxContainer.new()
	brand_row.add_theme_constant_override("separation", 8)
	brand_row.add_child(UITheme.label("Brand:", "Dim"))
	var brand_link := LinkButton.new()
	brand_link.text = Brands.display(title.brand)
	brand_link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	brand_link.pressed.connect(_open_brand_editor.bind(title, brand_link))
	# Brands only exist once the roster is split (Personnel -> Brands): until then there is nothing to choose.
	brand_link.disabled = not Brands.is_split()
	brand_link.tooltip_text = "A title can belong to a brand once you split the roster into brands (Personnel > Brands)." if not Brands.is_split() else "Choose which brand defends this title."
	brand_row.add_child(brand_link)
	frame["actions"].add_child(brand_row)


## Two cards side by side: the current champion(s) with big stat tiles, and
## the belt's prestige / fan opinion as coloured bars.
func _build_reign_info(title: Title) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)

	var reign_card: PanelContainer = UITheme.titled_card("Current Champion")
	var reign_body: VBoxContainer = UITheme.card_body(reign_card)
	reign_body.add_theme_constant_override("separation", 16)
	var holder_label := UITheme.label(title.get_holder_display(), "Display")
	holder_label.add_theme_color_override(
		"font_color", UITheme.TEXT_MUTED if title.is_vacant else UITheme.GOLD
	)
	reign_body.add_child(holder_label)

	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 44)
	tiles.add_child(UITheme.stat_tile("Days Held", str(title.get_days_held())))
	tiles.add_child(UITheme.stat_tile("Defences", str(title.defences), UITheme.GREEN))
	tiles.add_child(UITheme.stat_tile("Since", title.reign_start_display if not title.is_vacant else "-", UITheme.TEXT_DIM))
	reign_body.add_child(tiles)
	reign_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reign_card.size_flags_stretch_ratio = 1.6
	row.add_child(reign_card)

	var rating_card: PanelContainer = UITheme.titled_card("Ratings")
	var rating_body: VBoxContainer = UITheme.card_body(rating_card)
	rating_body.add_theme_constant_override("separation", 16)
	rating_body.add_child(_build_rating_row("Prestige", title.prestige))
	rating_body.add_child(_build_rating_row("Fan Opinion", title.fan_opinion))
	rating_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(rating_card)

	return row


func _build_rating_row(label_text: String, value: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var name_label := UITheme.label(label_text)
	name_label.custom_minimum_size.x = 130
	row.add_child(name_label)

	var bar: ProgressBar = UITheme.stat_bar(value, 100)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bar)

	var value_label := UITheme.label(str(value), "H3")
	value_label.add_theme_color_override("font_color", UITheme.stat_color(value))
	value_label.custom_minimum_size.x = 44
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	return row


## Staff opinion + a shortlist of who could hold the title next. (Phase 69) With a Head Booker hired, both are theirs: their advice
## (Title.get_staff_opinion -> Staff.get_head_booker_title_advice) and their ranked contenders (Staff.evaluate_title_contenders), each
## with the reason they are on the list. Without one, a vacant-role notice over the old heuristic line and the top 3 by popularity.
func _build_staff_section(title: Title) -> Control:
	var booker: StaffMember = Staff.get_head_booker()
	var card: PanelContainer = UITheme.titled_card("Head Booker's View" if booker != null else "Staff Opinion")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)

	if booker != null:
		body.add_child(UITheme.badge(Staff.get_head_booker_label(), UITheme.GOLD_LIGHT))
	else:
		var vacant := UITheme.label(Staff.NO_HEAD_BOOKER, "Small")
		vacant.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		body.add_child(vacant)

	var opinion_label := UITheme.label(title.get_staff_opinion())
	opinion_label.custom_minimum_size.x = 380
	opinion_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(opinion_label)

	if booker != null:
		body.add_child(_build_contender_list(title))
		return card

	var candidates: Array[Wrestler] = GameState.roster.duplicate()
	candidates = candidates.filter(func(w): return not title.holder_names.has(w.wrestler_name) and Divisions.can_hold(w, title))
	candidates.sort_custom(func(a, b): return a.popularity > b.popularity)

	body.add_child(UITheme.caption("Potential next champions"))
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 10)
	badges.add_theme_constant_override("v_separation", 8)
	for i in range(min(3, candidates.size())):
		badges.add_child(UITheme.badge(candidates[i].wrestler_name, UITheme.BLUE))
	body.add_child(badges)

	return card


## (Phase 69) The Head Booker's ranked contenders: rank, name, their score and why they are on the list.
func _build_contender_list(title: Title) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.add_child(UITheme.caption("Contenders, as the Head Booker ranks them"))
	var contenders: Array[Dictionary] = Staff.evaluate_title_contenders(title)
	if contenders.is_empty():
		column.add_child(UITheme.label("Nobody fit and eligible to challenge right now.", "Dim"))
		return column
	for i in range(contenders.size()):
		var entry: Dictionary = contenders[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var name_label := UITheme.label("%d. %s" % [i + 1, Personas.display(String(entry["name"]))], "H3")
		name_label.add_theme_color_override("font_color", UITheme.GOLD_LIGHT if i == 0 else UITheme.TEXT)
		name_label.custom_minimum_size.x = 190
		row.add_child(name_label)
		row.add_child(UITheme.badge(str(int(entry["score"])), UITheme.stat_color(int(entry["score"]))))
		var reason := UITheme.label(String(entry["reason"]), "Small")
		reason.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		reason.autowrap_mode = TextServer.AUTOWRAP_WORD
		reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(reason)
		column.add_child(row)
	return column


func _build_actions(title: Title) -> Control:
	var card: PanelContainer = UITheme.titled_card("Manage Title")
	var body: VBoxContainer = UITheme.card_body(card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)

	if title.is_active:
		var vacate_button := Button.new()
		vacate_button.text = "Vacate Title"
		vacate_button.disabled = title.is_vacant
		vacate_button.pressed.connect(_confirm_vacate_title.bind(title))
		row.add_child(vacate_button)

		var retire_button := Button.new()
		retire_button.text = "Retire Title"
		retire_button.pressed.connect(_retire_title.bind(title))
		row.add_child(retire_button)

	var delete_button := Button.new()
	delete_button.text = "Delete Title"
	UITheme.make_danger(delete_button)
	delete_button.pressed.connect(_confirm_delete_title.bind(title))
	row.add_child(delete_button)

	body.add_child(row)
	return card


func _build_history(title: Title) -> Control:
	var card: PanelContainer = UITheme.titled_card("Championship Lineage")
	var body: VBoxContainer = UITheme.card_body(card)

	var entries: Array[Dictionary] = Lineage.get_timeline(title)
	if entries.is_empty():
		body.add_child(UITheme.label("No champion has been crowned yet.", "Dim"))
		return card

	var timeline := LineageTimeline.new()
	timeline.set_title(title)
	body.add_child(timeline)

	# Newest first underneath the timeline, so the current reign (or the most recent one) leads.
	for i in range(entries.size() - 1, -1, -1):
		var entry: Dictionary = entries[i]
		var line_text: String = "%s: %s (%s - %s, %s)" % [
			String(entry["champion"]), "current champion" if bool(entry["current"]) else "reigned",
			UITheme.plural(int(entry["days_held"]), "day"), UITheme.plural(int(entry["defences"]), "defence"),
			String(entry["start_date"]) if bool(entry["current"]) else "%s - %s" % [entry["start_date"], entry["end_date"]],
		]
		if float(entry["won_rating"]) > 0.0:
			line_text += " - won it with %s" % MatchEngine.format_star_rating(float(entry["won_rating"]), false)
		var reign_label := UITheme.label(line_text, "H3" if bool(entry["current"]) else "")
		if bool(entry["current"]):
			reign_label.add_theme_color_override("font_color", UITheme.GOLD)
		reign_label.custom_minimum_size.x = 380
		reign_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		body.add_child(reign_label)

	return card


func _open_brand_editor(title: Title, source_link: LinkButton) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(220, 0)
	popup.add_child(vbox)

	var dropdown := OptionButton.new()
	var choices: Array[String] = Brands.get_choices()
	for b in choices:
		dropdown.add_item(Brands.display(b))
	var current_index: int = choices.find(title.brand)
	if current_index >= 0:
		dropdown.select(current_index)
	vbox.add_child(dropdown)

	var save_button := Button.new()
	save_button.text = "Save"
	UITheme.make_primary(save_button)
	vbox.add_child(save_button)

	save_button.pressed.connect(func():
		title.brand = choices[dropdown.get_selected()]
		source_link.text = Brands.display(title.brand)
		popup.hide()
		popup.queue_free()
	)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 40, fit.y + 40)
	popup.popup_centered(popup.size)


## Asks for confirmation before vacating, because Title.vacate() costs the
## title prestige - and, if the champion is healthy and available, also hurts
## their popularity and momentum. Same wording as the vacate-and-schedule
## prompt on the event detail screen.
func _confirm_vacate_title(title: Title) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.custom_minimum_size = Vector2(420, 0)
	popup.add_child(vbox)

	var reason: String = "unavailable" if title.has_unavailable_holder() else "arbitrary"

	var message := Label.new()
	message.custom_minimum_size = Vector2(400, 0)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if reason == "unavailable":
		message.text = (
			"Vacate the %s? The champion (%s) is injured or no longer on the roster, "
			+ "so this only costs the title a small amount of prestige."
		) % [title.title_name, title.get_holder_display()]
	else:
		message.text = (
			"Vacate the %s? The champion (%s) is available and not injured. "
			+ "This will cost the title significant prestige, and hurt their popularity and momentum for being stripped."
		) % [title.title_name, title.get_holder_display()]
	vbox.add_child(message)

	var button_column := VBoxContainer.new()
	button_column.add_theme_constant_override("separation", 6)

	var confirm_button := Button.new()
	confirm_button.text = "Vacate Title"
	UITheme.make_primary(confirm_button)
	confirm_button.pressed.connect(func():
		title.vacate(reason)
		popup.hide()
		popup.queue_free()
		_build_profile()
	)
	button_column.add_child(confirm_button)

	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(func():
		popup.hide()
		popup.queue_free()
	)
	button_column.add_child(cancel_button)

	vbox.add_child(button_column)

	# Wait for layout to settle, then size the popup to match real content height.
	await get_tree().process_frame
	popup.size = Vector2(460, int(vbox.size.y) + 40)
	popup.popup_centered(popup.size)


func _retire_title(title: Title) -> void:
	title.retire()
	_build_profile()


func _confirm_delete_title(title: Title) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.custom_minimum_size = Vector2(420, 0)
	popup.add_child(vbox)

	var warning := Label.new()
	warning.custom_minimum_size = Vector2(400, 0)
	warning.text = "Delete \"%s\"? This permanently erases all its history. This cannot be undone." % title.title_name
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD
	warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warning.add_theme_color_override("font_color", COLOR_STAT_LOW)
	vbox.add_child(warning)

	var button_column := VBoxContainer.new()
	button_column.add_theme_constant_override("separation", 6)

	var confirm_button := Button.new()
	confirm_button.text = "Delete Permanently"
	UITheme.make_danger(confirm_button)
	confirm_button.pressed.connect(func():
		GameState.titles.erase(title)
		GameState.selected_title = null
		popup.hide()
		popup.queue_free()
		UIManager.go_back()
	)
	button_column.add_child(confirm_button)

	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(func():
		popup.hide()
		popup.queue_free()
	)
	button_column.add_child(cancel_button)

	vbox.add_child(button_column)

	# Wait for layout to settle, then size the popup to match real content
	# height - reset_size()/popup_centered() weren't computing this correctly.
	await get_tree().process_frame
	popup.size = Vector2(460, int(vbox.size.y) + 40)
	popup.popup_centered(popup.size)
