extends Control

## Attach to StorylineDetailScreen root. Reads GameState.selected_storyline and
## shows how it is going: stage tracker, heat, who is in it, what to do next and
## its news feed, with actions to wrap it up early or drop it. Rebuilt from
## scratch by _build_screen() (the ContentVBox pattern).

@onready var page: VBoxContainer = $Page
var content: VBoxContainer = null    # the scrolling column inside the locked frame (rebuilt with the page)


func _ready() -> void:
	_build_screen()


func _build_screen() -> void:
	var frame: Dictionary = UITheme.scroll_frame(page, "")
	content = frame["content"]

	var story: Storyline = GameState.selected_storyline
	if story == null:
		content.add_child(UITheme.label("No storyline selected.", "Dim"))
		return

	UIManager.set_crumb(Breadcrumb.for_storyline(story))
	_fill_strip(story, frame)
	# Who is in it (unless the name already says so), and how it ended - the one line of the old hero card the top bar doesn't carry.
	var lines: Array[String] = []
	if story.get_participants_text() != story.storyline_name:
		lines.append(story.get_participants_text())
	if not story.is_active() and story.outcome != "":
		lines.append(story.outcome)
	if not lines.is_empty():
		var summary := UITheme.label("  -  ".join(PackedStringArray(lines)), "H3")
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD
		content.add_child(summary)

	# (Phase 72) Someone in it can't carry on: an amber card offering an emergency replacement.
	if story.is_active():
		var warning: Control = _build_replacement_card(story)
		if warning != null:
			content.add_child(warning)

	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 24)
	var progress: Control = _build_progress_card(story)
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress.size_flags_stretch_ratio = 1.6
	middle.add_child(progress)
	var people: Control = _build_people_card(story)
	people.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(people)
	content.add_child(middle)

	if story.is_active():
		content.add_child(_build_actions(story))
	content.add_child(_build_log_card(story))


# --- Hero ------------------------------------------------------------------------------

## (Phase 66) The old hero card restated the storyline's name (now the top bar's context): its badges go into the frame's meta strip,
## the heat gauge into its action strip.
func _fill_strip(story: Storyline, frame: Dictionary) -> void:
	var meta: HBoxContainer = frame["meta"]
	meta.add_child(UITheme.badge(story.kind, UITheme.storyline_color(story.kind)))
	if story.is_active():
		meta.add_child(UITheme.badge("Running", UITheme.GREEN))
	elif story.status == "Completed":
		meta.add_child(UITheme.badge("Completed - %s" % story.grade, UITheme.grade_color(story.grade)))
	else:
		meta.add_child(UITheme.badge("Cancelled", UITheme.TEXT_MUTED))
	if story.title_name != "":
		meta.add_child(UITheme.badge(story.title_name, UITheme.GOLD))
	var heat_index: int = Storylines.get_heat_index(story.heat)
	frame["actions"].add_child(UITheme.meta_gauge("Heat", Storylines.get_heat_label(story.heat), UITheme.tier_color(heat_index), UITheme.pip_meter(heat_index, UITheme.tier_color(heat_index))))


# --- Progress --------------------------------------------------------------------------------

func _build_progress_card(story: Storyline) -> Control:
	var card: PanelContainer = UITheme.titled_card("Progress")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 14)

	# The stage tracker: done stages green, the current one gold, the rest muted.
	var stages: Array = Storylines.get_stages(story)
	var tracker := HFlowContainer.new()
	tracker.add_theme_constant_override("h_separation", 10)
	tracker.add_theme_constant_override("v_separation", 8)
	for i in range(stages.size()):
		var color: Color = UITheme.TEXT_MUTED
		var prefix: String = ""
		if story.status == "Completed" or i < story.stage:
			color = UITheme.GREEN
			prefix = "Done: "
		elif i == story.stage and story.is_active():
			color = UITheme.GOLD
		tracker.add_child(UITheme.badge(prefix + String(stages[i]["name"]), color))
	body.add_child(tracker)

	if story.is_active():
		var stage: Dictionary = Storylines.get_stage(story)
		var is_payoff: bool = bool(stage.get("payoff", false))
		var stage_title := UITheme.label("Now: %s" % stage["name"], "H3")
		stage_title.add_theme_color_override("font_color", UITheme.GOLD)
		body.add_child(stage_title)
		if is_payoff:
			body.add_child(UITheme.label("Ready for the payoff.", "Dim"))
		else:
			body.add_child(UITheme.label("%d of %d beats done" % [story.beats_in_stage, int(stage["beats"])], "Dim"))
		var hint := UITheme.label(stage["hint"])
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		hint.custom_minimum_size = Vector2(420, 0)
		body.add_child(hint)

		var tip := UITheme.label("Book segments with Add Segment on a show's page; matches between the participants count automatically.", "Small")
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD
		tip.custom_minimum_size = Vector2(420, 0)
		body.add_child(tip)

	var today: int = GameState.get_total_days_elapsed()
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 40)
	stats.add_child(UITheme.stat_tile("Segments", str(story.total_segments)))
	stats.add_child(UITheme.stat_tile("Matches", str(story.total_matches)))
	var end_day: int = today if story.is_active() else story.end_total_days
	stats.add_child(UITheme.stat_tile("Days running", str(end_day - story.start_total_days)))
	if story.is_active():
		var unfed: int = today - story.last_beat_day
		stats.add_child(UITheme.stat_tile("Days since last beat", str(unfed), UITheme.ORANGE if unfed >= 14 else UITheme.TEXT))
	body.add_child(stats)
	return card


func _build_people_card(story: Storyline) -> Control:
	var card: PanelContainer = UITheme.titled_card("Who's Involved")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)

	var roles: Array = Storylines.KINDS[story.kind]["roles"]
	for i in range(story.participants.size()):
		var participant: String = story.participants[i]
		var w: Wrestler = GameState.get_wrestler_by_name(participant)

		var row_card: PanelContainer = UITheme.card("CardAlt")
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		row_card.add_child(column)

		# (Phase 67) In a group storyline each person is captioned with their side (a Mutiny's two principals by their role).
		var role_text: String = roles[i] if i < roles.size() else "Wrestler"
		if Storylines.GROUP_KINDS.has(story.kind):
			role_text = Storylines.get_war_group(story, participant)
			if story.kind == Storylines.MUTINY and (i == 0 or i == story.split):
				role_text = "Challenger" if i == 0 else "Leader"
		column.add_child(UITheme.caption(role_text))
		column.add_child(UITheme.label(participant, "H2"))
		if w == null:
			column.add_child(UITheme.label("No longer on the roster.", "Dim"))
		else:
			var badges := HFlowContainer.new()
			badges.add_theme_constant_override("h_separation", 8)
			badges.add_child(UITheme.badge(w.disposition, UITheme.disposition_color(w.disposition)))
			if w.is_injured:
				badges.add_child(UITheme.badge("Injured - %dw" % w.injury_weeks_remaining, UITheme.RED))
			column.add_child(badges)
			column.add_child(UITheme.kv("Popularity", GameState.get_reputation_tier(w.popularity), UITheme.tier_color(GameState.get_tier_index(w.popularity))))
			var profile_button := Button.new()
			profile_button.text = "View profile"
			profile_button.pressed.connect(_open_profile.bind(w))
			column.add_child(profile_button)
		body.add_child(row_card)
	return card


## (Phase 72) An amber card for each participant who can't carry on (Storylines.is_participant_unavailable - injured, walked out,
## suspended, repackaging or gone), with why, and "Replace Worker..." - a worker picker of everyone Storylines.check_replacement allows.
## Null when everyone is fine.
func _build_replacement_card(story: Storyline) -> Control:
	var missing: Array[String] = []
	for participant in story.participants:
		if Storylines.is_participant_unavailable(participant):
			missing.append(participant)
	if missing.is_empty():
		return null
	var card: PanelContainer = UITheme.card()
	card.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG_CARD, UITheme.RADIUS_PANEL, UITheme.ORANGE, 2, 24, 16))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var heading := UITheme.label("Emergency: the storyline is missing someone", "H3")
	heading.add_theme_color_override("font_color", UITheme.ORANGE)
	column.add_child(heading)
	var blurb := UITheme.label("A replacement keeps the stage and the beats so far. A star of similar standing costs %d heat; a big step down costs %d and confuses the fans." % [
		Storylines.REPLACE_HEAT_ACCEPTED, Storylines.REPLACE_HEAT_CONFUSED], "Small")
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	blurb.custom_minimum_size = Vector2(600, 0)
	column.add_child(blurb)
	for participant in missing:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var line := UITheme.label("%s %s." % [Personas.display(participant), Storylines.describe_unavailable(participant)])
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(line)
		var replace_button := Button.new()
		replace_button.text = "Replace Worker..."
		replace_button.pressed.connect(_open_replacement_picker.bind(story, participant))
		row.add_child(replace_button)
		column.add_child(row)
	return card


## The worker picker for a replacement: everyone who could step in (Storylines.check_replacement), opened against the person being replaced.
func _open_replacement_picker(story: Storyline, old_name: String) -> void:
	var candidates: Array[Wrestler] = []
	for w in GameState.roster:
		if Storylines.check_replacement(story, old_name, w.wrestler_name) == "":
			candidates.append(w)
	if candidates.is_empty():
		UIManager.show_toast("Nobody on the roster can step into %s's place in this storyline." % Personas.display(old_name), true)
		return
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.worker_chosen.connect(_on_replacement_chosen.bind(story, old_name))
	picker.open(candidates, null, "Replace %s in %s" % [Personas.display(old_name), story.storyline_name], GameState.find_wrestler_anywhere(old_name))


func _on_replacement_chosen(w: Wrestler, story: Storyline, old_name: String) -> void:
	if w == null:
		return
	var outcome: Dictionary = Storylines.replace_participant(story, old_name, w.wrestler_name)
	if not bool(outcome["ok"]):
		UIManager.show_toast(String(outcome["error"]), true)
		return
	UIManager.show_toast("%s (-%d heat)" % [String(outcome["text"]), int(outcome["heat_lost"])])
	_build_screen()


func _open_profile(w: Wrestler) -> void:
	GameState.selected_wrestler = w
	UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")


# --- Actions ----------------------------------------------------------------------------------

func _build_actions(story: Storyline) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)

	var wrap_button := Button.new()
	wrap_button.text = "Wrap Up Early"
	wrap_button.pressed.connect(_confirm.bind(
		"Wrap up \"%s\" now? It ends without a payoff match and only counts for 60%% of its heat, so the result will be weaker." % story.storyline_name,
		"Wrap Up", false, func(): Storylines.wrap_up(story)
	))
	row.add_child(wrap_button)

	var drop_button := Button.new()
	drop_button.text = "Drop Storyline"
	UITheme.make_danger(drop_button)
	var drop_message: String = "Drop \"%s\"? It ends immediately with no payoff." % story.storyline_name
	if story.heat >= 50:
		drop_message += " The fans are into this one, so they won't like it."
	drop_button.pressed.connect(_confirm.bind(drop_message, "Drop", true, func(): Storylines.abandon(story)))
	row.add_child(drop_button)
	return row


## A small "are you sure?" popup. `action` runs when confirmed, then the page rebuilds.
func _confirm(message: String, confirm_text: String, danger: bool, action: Callable) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.custom_minimum_size = Vector2(460, 0)
	popup.add_child(vbox)

	var message_label := UITheme.label(message)
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	message_label.custom_minimum_size = Vector2(420, 0)
	vbox.add_child(message_label)

	var confirm_button := Button.new()
	confirm_button.text = confirm_text
	if danger:
		UITheme.make_danger(confirm_button)
	else:
		UITheme.make_primary(confirm_button)
	confirm_button.pressed.connect(func():
		action.call()
		popup.hide()
		_build_screen()
		UIManager.request_topbar_refresh()
	)
	vbox.add_child(confirm_button)

	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(popup.hide)
	vbox.add_child(cancel_button)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)


# --- Log ----------------------------------------------------------------------------------------

func _build_log_card(story: Storyline) -> Control:
	var card: PanelContainer = UITheme.titled_card("Storyline News")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)

	if story.log.is_empty():
		body.add_child(UITheme.label("Nothing yet.", "Dim"))
		return card

	for i in range(story.log.size() - 1, -1, -1):
		var entry: Dictionary = story.log[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		var text := UITheme.label(entry["text"])
		text.add_theme_color_override("font_color", UITheme.GREEN if entry["good"] else UITheme.ORANGE)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		row.add_child(UITheme.label(entry["date"], "Small"))
		body.add_child(row)
	return card
