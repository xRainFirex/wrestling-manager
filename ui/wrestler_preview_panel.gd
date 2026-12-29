extends PanelContainer
class_name WrestlerPreviewPanel

## (After phase 89) A read-only profile of one wrestler, in folder tabs, for booking screens: the Match Builder page puts it above its
## roster selector and shows whoever the pointer rests on (RosterSelectorPanel.worker_hovered). It repeats the facts of the full profile
## (wrestler_detail_screen.gd) that matter when booking - status, attributes, character and boundaries, friends and enemies, record -
## without its editing buttons, and points out bonds with the people already in the match (`match_names`).
##
## Usage:
##   var preview := WrestlerPreviewPanel.new()
##   parent.add_child(preview)
##   preview.set_wrestler(w)             # null = the "hover a wrestler" prompt
##   preview.match_names = [...]         # who is booked in this match (for the Relationships tab)

const TABS: Array[String] = ["Overview", "Attributes", "Character", "Relationships", "Career"]
## The panel's height (canvas px) when open; collapsed it is only the tab strip.
const OPEN_HEIGHT: float = 470.0

## The tab and the open / collapsed state carry over between wrestlers and between visits to the page (static: shared by every preview).
static var current_tab: String = "Overview"
static var collapsed: bool = false

## Names booked in this match so far (the Relationships tab lists bonds with them first).
var match_names: Array[String] = []

var _wrestler: Wrestler = null
var _body: VBoxContainer = null
var _panel: Control = null
var _tab_buttons: Array[Button] = []
var _toggle: Button = null


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_FILL
	var folder: Dictionary = UITheme.folder_tabs(TABS, current_tab, _on_tab_chosen, false)
	add_child(folder["root"])
	_body = folder["body"]
	_body.add_theme_constant_override("separation", 10)
	_panel = _body.get_parent()
	# A tighter margin than the full profile's: this panel shares the column with the roster list.
	var panel_style: StyleBoxFlat = (_panel.get_theme_stylebox("panel") as StyleBoxFlat).duplicate()
	panel_style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", panel_style)
	for child in (folder["strip"] as HBoxContainer).get_children():
		if child is Button:
			_tab_buttons.append(child)
	_toggle = Button.new()
	_toggle.focus_mode = Control.FOCUS_NONE
	_toggle.pressed.connect(_on_toggle)
	(folder["trailing"] as HBoxContainer).add_child(_toggle)
	_apply_collapsed()


## Shows `w` (null = the prompt), keeping the current tab. Always rebuilds: the same wrestler may come back with a different match around
## them (match_names).
func set_wrestler(w: Wrestler) -> void:
	_wrestler = w
	_rebuild()


func get_wrestler() -> Wrestler:
	return _wrestler


func _on_tab_chosen(tab_name: String) -> void:
	current_tab = tab_name
	_rebuild()


func _on_toggle() -> void:
	collapsed = not collapsed
	_apply_collapsed()


## Collapsed: only the strip with "Show profile" (the tabs hidden), giving the roster list the room back.
func _apply_collapsed() -> void:
	_panel.visible = not collapsed
	for tab in _tab_buttons:
		tab.visible = not collapsed
	# ("Hide", not "Hide profile": the strip shares the narrow right column with five tabs.)
	_toggle.text = "Show profile" if collapsed else "Hide"
	_toggle.tooltip_text = "Show the profile of the wrestler under the pointer." if collapsed else "Hide the profile to make the roster list longer."
	custom_minimum_size = Vector2(0, 0 if collapsed else OPEN_HEIGHT)
	_rebuild()


func _rebuild() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	if collapsed:
		return
	if _wrestler == null:
		var prompt := UITheme.label("Rest the pointer on a wrestler in the roster below to see their profile here.", "Dim")
		prompt.autowrap_mode = TextServer.AUTOWRAP_WORD
		_body.add_child(prompt)
		return
	_body.add_child(_build_name_line(_wrestler))
	var inner: VBoxContainer = UITheme.scroll_body(_body)
	inner.add_theme_constant_override("separation", 10)
	match current_tab:
		"Overview":
			_build_overview(inner, _wrestler)
		"Attributes":
			_build_attributes(inner, _wrestler)
		"Character":
			_build_character(inner, _wrestler)
		"Relationships":
			_build_relationships(inner, _wrestler)
		"Career":
			_build_career(inner, _wrestler)


## Every tab starts with who this is: the name, the nickname and the badges that change a booking (side, champion, injured...).
func _build_name_line(w: Wrestler) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	var name_label := UITheme.label(w.get_display_name(), "H2")
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	var ratings := UITheme.label("CA %d   PA %d" % [int(round(w.get_overall_rating())), int(round(w.potential_rating))], "H3")
	ratings.add_theme_color_override("font_color", UITheme.stat_color(w.get_overall_rating()))
	ratings.tooltip_text = "Current and potential ability (0-100)."
	ratings.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(ratings)
	column.add_child(top)
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 8)
	badges.add_theme_constant_override("v_separation", 6)
	var disposition: String = w.get_active_disposition()
	badges.add_child(UITheme.badge(disposition, UITheme.disposition_color(disposition)))
	badges.add_child(UITheme.badge(w.get_weight_class(), UITheme.TEXT_DIM))
	if Brands.is_split() and Brands.get_brand(w.brand) != null:
		badges.add_child(UITheme.badge(w.brand, Brands.get_color(w.brand)))
	for held_title in _titles_held(w):
		badges.add_child(UITheme.badge("Champion - " + held_title, UITheme.GOLD))
	if w.is_injured:
		badges.add_child(UITheme.badge("Injured - %s" % UITheme.plural(w.injury_weeks_remaining, "week"), UITheme.RED))
	elif w.condition < 50:
		badges.add_child(UITheme.badge("Fatigued", UITheme.ORANGE))
	if Resistance.is_walked_out(w):
		badges.add_child(UITheme.badge("Walked out", UITheme.RED))
	if Discipline.is_suspended(w):
		badges.add_child(UITheme.badge("Suspended", UITheme.RED))
	if Lifecycle.is_on_retirement_tour(w):
		badges.add_child(UITheme.badge("Retirement Tour", UITheme.GOLD))
	column.add_child(badges)
	var sub := UITheme.label(("\"%s\"  -  " % w.nickname.replace("\"", "") if w.nickname != "" else "") + "%s  -  %s" % [w.get_active_gimmick(), w.nationality], "Dim")
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(sub)
	return column


# --- Tabs --------------------------------------------------------------------------------------------------

## Status bars beside the facts a booker checks: age, size, contract, groups and storylines.
func _build_overview(inner: VBoxContainer, w: Wrestler) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var bars := VBoxContainer.new()
	bars.add_theme_constant_override("separation", 8)
	bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars.add_child(_bar_row("Popularity", w.popularity, "%d%%" % w.popularity))
	var momentum_color: Color = UITheme.GREEN if w.momentum > 0 else (UITheme.RED if w.momentum < 0 else UITheme.TEXT_DIM)
	bars.add_child(_bar_row("Momentum", w.momentum, "%+d" % w.momentum, momentum_color, -50.0, 50.0))
	bars.add_child(_bar_row("Condition", w.condition, "%d%%" % w.condition))
	bars.add_child(_bar_row("Morale", w.morale, str(w.morale)))
	bars.add_child(UITheme.kv("Personality", w.personality, UITheme.PURPLE))
	row.add_child(bars)
	var facts := VBoxContainer.new()
	facts.add_theme_constant_override("separation", 6)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.add_child(UITheme.kv("Age", str(w.age)))
	facts.add_child(UITheme.kv("Size", "%s, %d lbs" % [w.get_height_display(), w.weight_lbs]))
	if GameState.roster.has(w):
		var weeks_color: Color = UITheme.RED if w.contract_weeks_remaining <= 4 else (UITheme.ORANGE if w.contract_weeks_remaining <= 12 else UITheme.TEXT)
		facts.add_child(UITheme.kv("Contract", Contracts.describe_weeks(w.contract_weeks_remaining), weeks_color))
	facts.add_child(UITheme.kv("Tag team", w.tag_team_name if w.tag_team_name != "" else "None"))
	facts.add_child(UITheme.kv("Stable", w.stable_name if w.stable_name != "" else "None"))
	# (Phase 93) Their own manager, or their group's.
	var group_manager: String = "None"
	for group in [Factions.get_team_of(w.wrestler_name), Factions.get_stable_of(w.wrestler_name)]:
		if group != null and group.manager != "" and group_manager == "None":
			group_manager = "%s (%s)" % [group.manager, group.faction_name]
	facts.add_child(UITheme.kv("Manager", w.manager_name if w.manager_name != "" else group_manager))
	var story_names: Array[String] = []
	for story in Storylines.get_for_wrestler(w.wrestler_name):
		story_names.append(story.storyline_name)
	var stories := UITheme.label("Storylines: %s" % (", ".join(story_names) if not story_names.is_empty() else "None"), "Small")
	stories.add_theme_color_override("font_color", UITheme.PURPLE if not story_names.is_empty() else UITheme.TEXT_DIM)
	stories.autowrap_mode = TextServer.AUTOWRAP_WORD
	facts.add_child(stories)
	row.add_child(facts)
	inner.add_child(row)


## The four attribute groups side by side, as compact bars (the full profile's Overview attributes, smaller).
func _build_attributes(inner: VBoxContainer, w: Wrestler) -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	columns.add_child(_stat_column("Styles", [
		["Brawling", w.brawling], ["Technical", w.technical], ["Submission", w.submission],
		["High Flying", w.high_flying], ["Hardcore", w.hardcore], ["Powerhouse", w.powerhouse],
	], UITheme.GOLD))
	columns.add_child(_stat_column("Physical", [
		["Strength", w.strength], ["Stamina", w.stamina], ["Fitness", w.fitness], ["Balance", w.balance],
		["Aerial", w.aerial_ability], ["Speed", w.speed], ["Agility", w.agility], ["Resilience", w.resilience],
	], UITheme.BLUE))
	columns.add_child(_stat_column("Mental", [
		["Teamwork", w.teamwork], ["Work Rate", w.work_rate], ["Vision", w.vision], ["Selling", w.selling],
		["Flair", w.flair], ["Leadership", w.leadership], ["Determination", w.determination], ["Decisions", w.decisions],
		["Concentration", w.concentration], ["Composure", w.composure], ["Bravery", w.bravery],
		["Anticipation", w.anticipation], ["Aggression", w.aggression],
	], UITheme.PURPLE))
	columns.add_child(_stat_column("Character", [
		["Charisma", w.charisma], ["Mic Skills", w.mic_skills], ["Star Power", w.star_power],
	], UITheme.TEAL))
	inner.add_child(columns)


## The gimmick and how it is going, the moves, and (phase 84) the boundaries - what they will and won't do in the ring.
func _build_character(inner: VBoxContainer, w: Wrestler) -> void:
	var gimmick: String = w.get_active_gimmick()
	var fit: int = Gimmicks.get_fit(w, gimmick)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(UITheme.kv("Gimmick", gimmick, UITheme.GOLD))
	left.add_child(UITheme.kv("Suits them", Gimmicks.get_fit_word(fit), UITheme.tier_color(Gimmicks.get_fit_index(fit))))
	left.add_child(UITheme.kv("Fans", Gimmicks.get_fans_word(w.gimmick_over), UITheme.tier_color(Gimmicks.get_fans_index(w.gimmick_over))))
	left.add_child(UITheme.kv("Their view", Gimmicks.get_liking_word(w.gimmick_liking), UITheme.tier_color(Gimmicks.get_liking_index(w.gimmick_liking))))
	row.add_child(left)
	var moves := VBoxContainer.new()
	moves.add_theme_constant_override("separation", 6)
	moves.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if w.finisher != null:
		moves.add_child(UITheme.kv("Finisher", w.finisher.get_display(), UITheme.GOLD_LIGHT))
	for move in w.signature_moves:
		moves.add_child(UITheme.kv("Signature", move.get_display()))
	row.add_child(moves)
	inner.add_child(row)
	inner.add_child(UITheme.caption("Boundaries"))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	var summary: Dictionary = w.get_boundary_summary()
	for key in summary:
		var willing: bool = bool(summary[key])
		var badge: Control = UITheme.badge("%s %s" % ["✔" if willing else "✘", Wrestler.BOUNDARY_LABELS[key]], UITheme.GREEN if willing else UITheme.RED)
		badge.tooltip_text = "%s %s %s." % [w.get_display_name(), "will" if willing else "will not", Wrestler.BOUNDARY_ACTIONS[key]]
		badge.mouse_filter = Control.MOUSE_FILTER_PASS
		flow.add_child(badge)
	inner.add_child(flow)


## Friends and enemies - anyone already in this match first, since an enemy there refuses the booking - and relatives.
func _build_relationships(inner: VBoxContainer, w: Wrestler) -> void:
	var bonds: Array[Dictionary] = Relationships.get_bonds(w, 1)
	var in_match: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	for entry in bonds:
		if match_names.has(String(entry["name"])):
			in_match.append(entry)
		else:
			others.append(entry)
	if bonds.is_empty() and not Families.has_relatives(w):
		inner.add_child(UITheme.label("No known friends, enemies or relatives.", "Dim"))
		return
	if not in_match.is_empty():
		inner.add_child(UITheme.caption("In this match"))
		for entry in in_match:
			inner.add_child(_bond_row(entry))
	if not others.is_empty():
		inner.add_child(UITheme.caption("Friends and enemies"))
		for entry in others.slice(0, 6):
			inner.add_child(_bond_row(entry))
	var refusers: Array[String] = []
	for entry in bonds:
		if int(entry["v"]) <= Relationships.ENEMY:
			refusers.append(String(entry["name"]))
	if not refusers.is_empty():
		var warning := UITheme.label("Refuses to work with: %s" % ", ".join(refusers), "Small")
		warning.add_theme_color_override("font_color", UITheme.RED)
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD
		inner.add_child(warning)
	if Families.has_relatives(w):
		inner.add_child(UITheme.caption("Family"))
		for entry in Families.get_relatives(w):
			inner.add_child(UITheme.label("%s: %s (%s)" % [entry["relation"], entry["name"], String(entry["where"]).to_lower()]))


## The win / loss record and the title reigns.
func _build_career(inner: VBoxContainer, w: Wrestler) -> void:
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 28)
	tiles.add_child(UITheme.stat_tile("Matches", str(w.career_matches)))
	tiles.add_child(UITheme.stat_tile("Wins", str(w.career_wins), UITheme.GREEN))
	tiles.add_child(UITheme.stat_tile("Losses", str(w.career_losses), UITheme.RED))
	tiles.add_child(UITheme.stat_tile("Draws", str(w.career_draws), UITheme.TEXT_DIM))
	if w.career_matches > 0:
		var win_rate: float = 100.0 * w.career_wins / w.career_matches
		tiles.add_child(UITheme.stat_tile("Win rate", "%d%%" % int(round(win_rate)), UITheme.stat_color(win_rate)))
	inner.add_child(tiles)
	inner.add_child(UITheme.caption("Title reigns"))
	if w.title_reigns.is_empty():
		inner.add_child(UITheme.label("No title reigns yet.", "Dim"))
	for reign in w.title_reigns:
		var reign_label := UITheme.label(reign.get_display(), "Small")
		reign_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		inner.add_child(reign_label)


# --- Pieces ------------------------------------------------------------------------------------------------

func _bar_row(label_text: String, value: int, value_text: String, color: Color = Color(0, 0, 0, 0), min_value: float = 0.0, max_value: float = 100.0) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var name_label := UITheme.label(label_text)
	name_label.custom_minimum_size.x = 110
	row.add_child(name_label)
	var bar: ProgressBar = UITheme.stat_bar(value, 60, color, min_value, max_value)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var value_label := UITheme.label(value_text, "H3")
	value_label.add_theme_color_override("font_color", color if color.a > 0.0 else UITheme.stat_color(value))
	value_label.custom_minimum_size.x = 60
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	return row


## One attribute group: a coloured heading, then a small row per stat (name, value in its tier colour).
func _stat_column(title: String, stats: Array, heading_color: Color) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_label := UITheme.label(title, "Caption")
	title_label.add_theme_color_override("font_color", heading_color)
	column.add_child(title_label)
	var underline := ColorRect.new()
	underline.color = heading_color
	underline.custom_minimum_size = Vector2(0, 2)
	column.add_child(underline)
	for stat_pair in stats:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var name_label := UITheme.label(String(stat_pair[0]), "Small")
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(name_label)
		var value: int = int(stat_pair[1])
		var value_label := UITheme.label(str(value), "Small")
		value_label.add_theme_color_override("font_color", UITheme.stat_color(value))
		value_label.custom_minimum_size.x = 30
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value_label)
		column.add_child(row)
	return column


func _bond_row(entry: Dictionary) -> Control:
	var value: int = int(entry["v"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(UITheme.label(String(entry["name"])))
	var word := UITheme.label(Relationships.get_word(value), "Small")
	word.add_theme_color_override("font_color", Relationships.get_tier_color(value))
	row.add_child(word)
	if String(entry["why"]) != "":
		row.add_child(UITheme.label("(%s)" % entry["why"], "Dim"))
	return row


func _titles_held(w: Wrestler) -> Array[String]:
	var held: Array[String] = []
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and title.holder_names.has(w.wrestler_name):
			held.append(title.title_name)
	return held
