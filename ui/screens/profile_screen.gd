extends Control

## Attach to ProfileScreen root. The booker's own page: who you are, your contract with the
## board (which runs out and has to be renewed), ratings for how well you are actually doing,
## your career totals, a journal of highlights and the awards you have won. Everything comes
## from GameState.player via the Career logic class. Rebuilt by _build_screen() (the
## ContentVBox pattern).

@onready var page: VBoxContainer = $Page
var content: VBoxContainer = null    # the scrolling column inside the locked frame (rebuilt with the page)


func _ready() -> void:
	_build_screen()


func _build_screen() -> void:
	var player: PlayerProfile = GameState.player
	var has_game: bool = player != null and GameState.promotion != null
	# (Phase 66) "BOOKER  Your Name  •  Booker of ACW" is the top bar's context; the card below no longer repeats the name.
	var frame: Dictionary = UITheme.scroll_frame(page, player.get_full_name() if has_game else "Profile",
		"Booker of %s" % GameState.promotion.promotion_name if has_game else "", "Booker")
	content = frame["content"]
	if not has_game:
		content.add_child(UITheme.label("No game in progress.", "Dim"))
		return

	content.add_child(_build_hero(player))

	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 24)
	var contract: Control = _build_contract_card(player)
	contract.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(contract)
	var performance: Control = _build_performance_card()
	performance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	performance.size_flags_stretch_ratio = 1.6
	middle.add_child(performance)
	content.add_child(middle)

	content.add_child(_build_record_card(player))

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 24)
	var journal: Control = _build_journal_card(player)
	journal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal.size_flags_stretch_ratio = 1.6
	bottom.add_child(journal)
	var awards: Control = _build_awards_card(player)
	awards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(awards)
	content.add_child(bottom)


# --- Hero ---------------------------------------------------------------------------------------------

func _build_hero(player: PlayerProfile) -> Control:
	var hero: PanelContainer = UITheme.card("Hero")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	hero.add_child(row)

	var avatar := PortraitView.new()
	avatar.custom_minimum_size = Vector2(150, 150)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(avatar)
	avatar.show_profile(player)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 10)
	badges.add_child(UITheme.badge(Career.get_standing_word(), UITheme.GOLD))
	badges.add_child(UITheme.badge(Boardroom.get_job_security()["label"], Boardroom.get_job_security()["color"]))
	if player.on_probation:
		badges.add_child(UITheme.badge("On probation", UITheme.RED))
	if player.dismissed:
		badges.add_child(UITheme.badge("Out of a job", UITheme.RED))
	left.add_child(badges)
	left.add_child(UITheme.label("Age %d  -  %s  -  in the job: %s" % [player.get_age(), player.nationality, Career.get_tenure_text().to_lower()], "Dim"))
	# (Phase 79) What the booker's age, home region, standing and style do for them (Career.describe_profile_effects).
	for line in Career.describe_profile_effects():
		var effect := UITheme.label(line, "Small")
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD
		effect.custom_minimum_size = Vector2(560, 0)
		left.add_child(effect)
	row.add_child(left)

	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 34)
	tiles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tiles.add_child(UITheme.stat_tile("Shows run", str(player.shows_run), UITheme.GOLD))
	tiles.add_child(UITheme.stat_tile("Awards", str(player.awards.size()), UITheme.PURPLE))
	row.add_child(tiles)
	return hero


# --- Contract -----------------------------------------------------------------------------------------

func _build_contract_card(player: PlayerProfile) -> Control:
	var card: PanelContainer = UITheme.titled_card("Contract")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_child(UITheme.kv("Salary", "%s a month" % UITheme.money(player.salary_per_month)))
	var months: int = player.contract_months_remaining
	var color: Color = UITheme.RED if months <= 1 else (UITheme.ORANGE if months <= 6 else UITheme.TEXT)
	body.add_child(UITheme.kv("Runs for", "%s more" % UITheme.plural(months, "month") if months > 0 else "Expired: the board has an offer", color))
	body.add_child(UITheme.kv("Paid by", "the promotion's owners"))
	body.add_child(UITheme.kv("The board", GameState.get_confidence_tier(GameState.boardroom.confidence["board"]), UITheme.tier_color(Boardroom.get_confidence_index("board"))))
	var security := UITheme.label(String(Boardroom.get_job_security()["text"]), "Small")
	security.autowrap_mode = TextServer.AUTOWRAP_WORD
	security.custom_minimum_size = Vector2(380, 0)
	body.add_child(security)
	var talk := Button.new()
	talk.text = "Talk to the board about your contract"
	UITheme.make_primary(talk)
	talk.disabled = player.dismissed or months > 6
	talk.pressed.connect(_open_offer)
	body.add_child(talk)
	if months > 6 and not player.dismissed:
		body.add_child(UITheme.label("The board will talk once your contract is down to six months.", "Small"))
	return card


func _open_offer() -> void:
	var popup := BoardOfferPopup.new()
	add_child(popup)
	popup.finished.connect(_on_offer_finished)
	popup.open()


func _on_offer_finished(career_ended: bool) -> void:
	_build_screen()
	if career_ended:
		var layout: Node = get_tree().root.get_node_or_null("MainLayout")
		if layout != null and layout.has_method("show_start_screen"):
			layout.show_start_screen("menu")


# --- Performance -------------------------------------------------------------------------------------

func _build_performance_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("How You're Doing")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var intro := UITheme.label("Judged from what is really happening in the promotion.", "Dim")
	body.add_child(intro)
	for rating in Career.get_performance():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var name_label := UITheme.label(String(rating["name"]))
		name_label.custom_minimum_size.x = 190
		row.add_child(name_label)
		var value: int = int(rating["value"])
		if value >= 0:
			var bar: ProgressBar = UITheme.stat_bar(value, 200)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(bar)
			var word := UITheme.label(GameState.get_reputation_tier(value), "H3")
			word.add_theme_color_override("font_color", UITheme.tier_color(GameState.get_tier_index(value)))
			word.custom_minimum_size.x = 150
			row.add_child(word)
		else:
			var none := UITheme.label("Not enough to judge", "Dim")
			none.custom_minimum_size = Vector2(364, 0)
			row.add_child(none)
		var note := UITheme.label(String(rating["note"]), "Small")
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(note)
		body.add_child(row)
	return card


# --- Record, journal, awards ----------------------------------------------------------------------

func _build_record_card(player: PlayerProfile) -> Control:
	var card: PanelContainer = UITheme.titled_card("Career Record")
	var body: VBoxContainer = UITheme.card_body(card)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 40)
	tiles.add_child(UITheme.stat_tile("Shows run", str(player.shows_run)))
	tiles.add_child(UITheme.stat_tile("Matches booked", str(player.matches_booked)))
	tiles.add_child(UITheme.stat_tile("Wrestlers signed", str(player.wrestlers_signed), UITheme.GREEN))
	tiles.add_child(UITheme.stat_tile("Wrestlers released", str(player.wrestlers_released), UITheme.RED if player.wrestlers_released > 0 else UITheme.TEXT))
	tiles.add_child(UITheme.stat_tile("Staff hired", str(player.staff_hired)))
	tiles.add_child(UITheme.stat_tile("Title changes", str(player.titles_won), UITheme.GOLD))
	tiles.add_child(UITheme.stat_tile("Storylines finished", str(player.storylines_finished), UITheme.PURPLE))
	body.add_child(tiles)
	if player.best_show_name != "":
		body.add_child(UITheme.kv("Best show", "%s  %s" % [player.best_show_name, MatchEngine.format_star_rating(player.best_show_rating)], UITheme.GOLD))
	return card


func _build_journal_card(player: PlayerProfile) -> Control:
	var card: PanelContainer = UITheme.titled_card("Journal")
	var body: VBoxContainer = UITheme.card_body(card)
	if player.achievements.is_empty():
		body.add_child(UITheme.label("Nothing yet.", "Dim"))
		return card
	var entries: Array[Dictionary] = player.achievements.duplicate()
	entries.reverse()
	for entry in entries.slice(0, 25):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var date := UITheme.label(String(entry["date"]), "Dim")
		date.custom_minimum_size.x = 170
		row.add_child(date)
		var text := UITheme.label(String(entry["text"]))
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(text)
		body.add_child(row)
	return card


func _build_awards_card(player: PlayerProfile) -> Control:
	var card: PanelContainer = UITheme.titled_card("Awards")
	var body: VBoxContainer = UITheme.card_body(card)

	var open_categories: Dictionary = (GameState.awards_state.get("categories", {}) as Dictionary)
	var any_open := false
	for category in open_categories:
		if not bool((open_categories[category] as Dictionary).get("resolved", false)):
			any_open = true
			body.add_child(_build_ceremony_category(category, open_categories[category]))
	if any_open:
		body.add_child(HSeparator.new())

	if player.awards.is_empty():
		var none := UITheme.label("None yet. Every 1 January, awards are given for the year just finished.", "Dim")
		none.autowrap_mode = TextServer.AUTOWRAP_WORD
		none.custom_minimum_size = Vector2(320, 0)
		body.add_child(none)
	for award in player.awards:
		var line := UITheme.label("%d  -  %s" % [award["year"], award["award"]], "H3")
		line.add_theme_color_override("font_color", UITheme.GOLD)
		body.add_child(line)
		body.add_child(UITheme.label(String(award["detail"]), "Small"))

	if not GameState.awards_history.is_empty():
		body.add_child(HSeparator.new())
		body.add_child(UITheme.caption("Year-end winners"))
		var last_year: int = int(GameState.awards_history[-1]["year"])
		body.add_child(UITheme.label(str(last_year), "Dim"))
		for winner in GameState.awards_history:
			if int(winner["year"]) == last_year:
				var line := UITheme.label("%s: %s" % [winner["award"], winner["winner"]], "Small")
				line.autowrap_mode = TextServer.AUTOWRAP_WORD
				line.custom_minimum_size = Vector2(320, 0)
				body.add_child(line)
	return card


## One open award category: its nominees, each with a Choose button - see Career.choose_award.
func _build_ceremony_category(category: String, entry: Dictionary) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	var title := UITheme.label("%s: your call" % category, "H3")
	title.add_theme_color_override("font_color", UITheme.GOLD)
	column.add_child(title)
	var hint := UITheme.label("Leave it more than a month and the strongest case wins by default.", "Small")
	column.add_child(hint)
	var detail_map: Dictionary = entry.get("detail", {})
	for nominee_name in (entry["nominees"] as Array):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info := UITheme.label("%s  -  %s" % [nominee_name, String(detail_map.get(nominee_name, ""))], "Small")
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(info)
		var choose_button := Button.new()
		choose_button.text = "Choose"
		choose_button.pressed.connect(_on_award_chosen.bind(category, String(nominee_name)))
		row.add_child(choose_button)
		column.add_child(row)
	return column


func _on_award_chosen(category: String, winner_name: String) -> void:
	var result: String = Career.choose_award(category, winner_name)
	if result != "":
		UIManager.show_toast(result)
		return
	UIManager.show_toast("%s wins %s!" % [winner_name, category])
	_build_screen()
