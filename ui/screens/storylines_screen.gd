extends Control

## Attach to StorylinesScreen root. The Creative -> Storylines section as a LOCKED-FRAME screen (see UITheme.locked_page): a tab bar (with the New Storyline
## button on its right) over a body that scrolls on its own. Data comes from GameState.storylines via the Storylines logic class; the page is rebuilt by
## _build_screen() after anything changes, and a tab change rebuilds only the body.
##   Active Storylines - the summary tiles and a table of what is running (click a row to open it)
##   Writers' Pitches  - this week's ideas from your writers, each with a Start button
##   Past Archives     - how completed and cancelled storylines ended
##   Schedule & Card Flow - (phase 50) wrestlers' open feud / push demands (answered here), the next four shows and which storylines each
##                      card feeds, and the storylines cooling off with nothing booked

const TABS: Array[String] = ["Active Storylines", "Writers' Pitches", "Past Archives", "Schedule & Card Flow"]
## The schedule's columns: show and date, featured storylines, what is booked, status.
const SCHEDULE_COLUMNS: Array[String] = ["Show & Date", "Featured Storylines", "Booked", "Status"]
const SCHEDULE_WIDTHS: Array[int] = [300, 440, 190, 220]
const SCHEDULE_SHOWS: int = 4
const ACTIVE_COLUMNS: Array[String] = ["Storyline", "Type", "Who", "Stage", "Heat", "Segments", "Matches", "Running"]
const ACTIVE_WIDTHS: Array[int] = [380, 140, 330, 190, 130, 120, 110, 140]
const HISTORY_COLUMNS: Array[String] = ["Storyline", "Type", "Who", "Result", "How it ended", "Ended"]
const HISTORY_WIDTHS: Array[int] = [380, 140, 330, 140, 400, 180]

@onready var page: VBoxContainer = $Page

var _tab: String = TABS[0]
var _body: VBoxContainer = null


func _ready() -> void:
	_build_screen()


func _build_screen() -> void:
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()

	if GameState.promotion == null:
		page.add_child(UITheme.label("No game in progress.", "Dim"))
		return

	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	var subtitle: String = "%d of %d storylines running" % [Storylines.get_active().size(), Storylines.get_max_active()]
	var frame: Dictionary = UITheme.locked_page("Storylines", subtitle, TABS, _tab, _on_tab_chosen)
	var new_button := Button.new()
	new_button.text = "New Storyline"
	UITheme.make_primary(new_button)
	new_button.pressed.connect(_open_new_storyline)
	frame["actions"].add_child(new_button)
	page.add_child(frame["page"])
	_body = frame["body"]
	_show_tab()


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_show_tab()


func _show_tab() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	match _tab:
		"Active Storylines":
			_body.add_child(_build_summary_tiles())
			_build_active_table()
		"Writers' Pitches":
			var inner: VBoxContainer = UITheme.scroll_body(_body)
			inner.add_child(_build_pitches_card())
		"Past Archives":
			_build_history_table()
		"Schedule & Card Flow":
			var schedule: VBoxContainer = UITheme.scroll_body(_body)
			schedule.add_theme_constant_override("separation", 20)
			_build_schedule(schedule)

func _build_summary_tiles() -> Control:
	var active: Array[Storyline] = Storylines.get_active()
	var hottest: Storyline = null
	for story in active:
		if hottest == null or story.heat > hottest.heat:
			hottest = story
	var completed: int = 0
	var classics: int = 0
	for story in GameState.storylines:
		if story.status == "Completed":
			completed += 1
			if story.grade == "Classic":
				classics += 1
	var pitch_count: int = Storylines.get_pitches().size()

	var tiles: Array = [
		["Running", "%d / %d" % [active.size(), Storylines.get_max_active()], UITheme.PURPLE],
		["Hottest", Storylines.get_heat_label(hottest.heat) if hottest != null else "-", UITheme.tier_color(Storylines.get_heat_index(hottest.heat)) if hottest != null else UITheme.TEXT_MUTED],
		["Completed", "%d (%d classic)" % [completed, classics], UITheme.GOLD],
		["Writers' ideas", str(pitch_count) if not Staff.get_members("Writer").is_empty() else "No writers", UITheme.TEAL if pitch_count > 0 else UITheme.TEXT_MUTED],
	]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	for tile in tiles:
		var card: PanelContainer = UITheme.card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(UITheme.stat_tile(tile[0], tile[1], tile[2]))
		row.add_child(card)
	return row


# --- Writers' pitches -------------------------------------------------------------------

func _build_pitches_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Writers' Pitches")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)

	if Staff.get_members("Writer").is_empty():
		body.add_child(UITheme.label("You have no writers. Hire one on the Staff screen and they'll pitch storyline ideas every week.", "Dim"))
		return card

	var pitches: Array[Dictionary] = Storylines.get_pitches()
	if pitches.is_empty():
		body.add_child(UITheme.label("The writers have no fresh ideas right now (you may be at your storyline limit). Check back next week.", "Dim"))
		return card

	body.add_child(UITheme.label("New ideas every week. The better your writers, the more they come up with.", "Dim"))
	for pitch in pitches:
		body.add_child(_build_pitch_row(pitch))
	return card

func _build_pitch_row(pitch: Dictionary) -> Control:
	var row_card: PanelContainer = UITheme.card("CardAlt")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row_card.add_child(row)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	top_row.add_child(UITheme.badge(pitch["kind"], UITheme.storyline_color(pitch["kind"])))
	top_row.add_child(UITheme.label(pitch["name"], "H3"))
	left.add_child(top_row)
	left.add_child(UITheme.label(pitch["reason"], "Dim"))
	row.add_child(left)

	var start_button := Button.new()
	start_button.text = "Start"
	UITheme.make_primary(start_button)
	start_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# .bind gives each button its own pitch (a plain closure in a loop would
	# share one variable).
	start_button.pressed.connect(_start_pitch.bind(pitch))
	row.add_child(start_button)
	return row_card


func _start_pitch(pitch: Dictionary) -> void:
	var participants: Array[String] = []
	for participant in pitch["participants"]:
		participants.append(participant)
	var error: String = Storylines.check_can_start(pitch["kind"], participants, pitch["title_name"])
	if error != "":
		UIManager.show_toast(error, true)
		_build_screen()
		return
	var story: Storyline = Storylines.start(pitch["kind"], participants, pitch["title_name"], pitch["name"])
	UIManager.show_toast("Storyline started: %s" % story.storyline_name)
	_build_screen()


# --- Schedule & Card Flow (phase 50) ----------------------------------------------------------------

func _build_schedule(inner: VBoxContainer) -> void:
	var upcoming: Array[Show] = Storylines.get_upcoming_shows(SCHEDULE_SHOWS)
	inner.add_child(_build_schedule_tiles(upcoming))
	var demands: Array[Dictionary] = Requests.get_open_demands()
	if not demands.is_empty():
		inner.add_child(_build_demands_card(demands))
	inner.add_child(_build_schedule_card(upcoming))
	inner.add_child(_build_cooling_card(upcoming))


## Slot load, the next PPV and TV show, and how many demands are waiting.
func _build_schedule_tiles(upcoming: Array[Show]) -> Control:
	var next_ppv: Show = null
	var next_tv: Show = null
	for show in Storylines.get_upcoming_shows(1000):
		if next_ppv == null and (show.show_type == "PPV" or show.show_type == "Main Event"):
			next_ppv = show
		if next_tv == null and show.show_type == "TV Show":
			next_tv = show
	var active: int = Storylines.get_active().size()
	var slots: int = Storylines.get_max_active()
	var demand_count: int = Requests.get_open_demands().size()
	var tiles: Array = [
		["Storyline Slots", "%d / %d Active" % [active, slots], UITheme.ORANGE if active >= slots else UITheme.PURPLE],
		["Next PPV", "%s - %s" % [next_ppv.show_name, next_ppv.get_scheduled_display()] if next_ppv != null else "None booked", UITheme.GOLD if next_ppv != null else UITheme.TEXT_MUTED],
		["Next TV Show", "%s - %s" % [next_tv.show_name, next_tv.get_scheduled_display()] if next_tv != null else "None booked", UITheme.BLUE if next_tv != null else UITheme.TEXT_MUTED],
		["Demands", str(demand_count) if demand_count > 0 else "None", UITheme.ORANGE if demand_count > 0 else UITheme.TEXT_MUTED],
	]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	for tile in tiles:
		var card: PanelContainer = UITheme.card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(UITheme.stat_tile(tile[0], tile[1], tile[2]))
		row.add_child(card)
	return row


## Open feud / push demands (see Requests), each with Grant / Refuse.
func _build_demands_card(demands: Array[Dictionary]) -> Control:
	var card: PanelContainer = UITheme.titled_card("Wrestler Demands")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	for message in demands:
		var demand: Dictionary = Requests.get_demand(message)
		var row_card: PanelContainer = UITheme.card("CardAlt")
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		row_card.add_child(row)
		var left := VBoxContainer.new()
		left.add_theme_constant_override("separation", 6)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 14)
		var is_feud: bool = demand["kind"] == "demand_feud"
		top.add_child(UITheme.badge("Feud demand" if is_feud else "Push demand", UITheme.storyline_color("Feud" if is_feud else "Push")))
		top.add_child(UITheme.label(String(message["subject"]), "H3"))
		left.add_child(top)
		var text := UITheme.label(String(message["body"]).replace(" Answer it on the Storylines screen (Schedule & Card Flow).", ""), "Dim")
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		left.add_child(text)
		var days_left: int = int(demand["expires_day"]) - GameState.get_total_days_elapsed()
		var problem: String = Requests.check_can_grant_demand(message)
		var status := UITheme.label(("Can't be granted right now: %s" % problem) if problem != "" else "Unanswered, it counts as a no in %s." % UITheme.plural(maxi(days_left, 0), "day"), "Small")
		status.add_theme_color_override("font_color", UITheme.ORANGE if problem != "" else UITheme.TEXT_DIM)
		status.autowrap_mode = TextServer.AUTOWRAP_WORD
		left.add_child(status)
		row.add_child(left)
		var buttons := VBoxContainer.new()
		buttons.add_theme_constant_override("separation", 8)
		buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var grant := Button.new()
		grant.text = "Grant: start the feud" if is_feud else "Grant: start the push"
		UITheme.make_primary(grant)
		grant.disabled = problem != ""
		grant.tooltip_text = "+8 morale and +6 opinion of you." if is_feud else "A Push storyline for them."
		grant.pressed.connect(_answer_demand.bind(message, true))
		buttons.add_child(grant)
		var refuse := Button.new()
		refuse.text = "Refuse"
		UITheme.make_danger(refuse)
		refuse.tooltip_text = "-10 morale and -8 opinion of you." if is_feud else "Their momentum is gone, and -8 morale."
		refuse.pressed.connect(_answer_demand.bind(message, false))
		buttons.add_child(refuse)
		row.add_child(buttons)
		body.add_child(row_card)
	return card


func _answer_demand(message: Dictionary, grant: bool) -> void:
	if grant:
		var result: Dictionary = Requests.grant_demand(message)
		UIManager.show_toast(String(result["text"]), not bool(result["ok"]))
	else:
		UIManager.show_toast(Requests.refuse_demand(message))
	_build_screen()


## The next four shows: which storylines each card feeds, what is booked, and an amber "No Storylines Booked" chip on a card that feeds none.
func _build_schedule_card(upcoming: Array[Show]) -> Control:
	var card: PanelContainer = UITheme.titled_card("Upcoming Shows")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	if upcoming.is_empty():
		body.add_child(UITheme.label("No shows are scheduled. Book some on the Events screen.", "Dim"))
		return card
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	for i in range(SCHEDULE_COLUMNS.size()):
		var caption: Label = UITheme.caption(SCHEDULE_COLUMNS[i])
		caption.custom_minimum_size = Vector2(SCHEDULE_WIDTHS[i], 0)
		header.add_child(caption)
	body.add_child(header)
	for show in upcoming:
		body.add_child(_build_schedule_row(show))
	return card


func _build_schedule_row(show: Show) -> Control:
	var row_card: PanelContainer = UITheme.card("CardAlt")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row_card.add_child(row)

	var who := VBoxContainer.new()
	who.custom_minimum_size = Vector2(SCHEDULE_WIDTHS[0], 0)
	var name_link := LinkButton.new()
	name_link.text = show.show_name
	name_link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	name_link.tooltip_text = "Open the show's card."
	name_link.pressed.connect(_open_show.bind(show))
	who.add_child(name_link)
	var when := HBoxContainer.new()
	when.add_theme_constant_override("separation", 8)
	when.add_child(UITheme.badge(show.show_type, UITheme.GOLD if show.show_type == "PPV" or show.show_type == "Main Event" else UITheme.BLUE))
	when.add_child(UITheme.label(show.get_scheduled_display(), "Dim"))
	who.add_child(when)
	row.add_child(who)

	var featured: Array[Storyline] = Storylines.get_featured_on(show)
	var stories := HFlowContainer.new()
	stories.custom_minimum_size = Vector2(SCHEDULE_WIDTHS[1], 0)
	stories.add_theme_constant_override("h_separation", 8)
	stories.add_theme_constant_override("v_separation", 6)
	for story in featured:
		stories.add_child(UITheme.badge(story.storyline_name, UITheme.storyline_color(story.kind)))
	if featured.is_empty():
		stories.add_child(UITheme.label("-", "Dim"))
	row.add_child(stories)

	var booked := UITheme.label("%s, %s" % [UITheme.plural(show.matches.size(), "match"), UITheme.plural(show.segments.size(), "segment")], "Dim")
	booked.custom_minimum_size = Vector2(SCHEDULE_WIDTHS[2], 0)
	row.add_child(booked)

	var status := HBoxContainer.new()
	status.custom_minimum_size = Vector2(SCHEDULE_WIDTHS[3], 0)
	if featured.is_empty():
		status.add_child(UITheme.badge("No Storylines Booked", UITheme.ORANGE))
	else:
		status.add_child(UITheme.badge(UITheme.plural(featured.size(), "storyline") + " fed", UITheme.GREEN))
	row.add_child(status)
	return row_card


## Active storylines none of the upcoming shows feed - the ones fading (a week or more without a beat) in amber.
func _build_cooling_card(upcoming: Array[Show]) -> Control:
	var card: PanelContainer = UITheme.titled_card("Storylines With Nothing Booked")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	var fed: Array[Storyline] = []
	for show in upcoming:
		for story in Storylines.get_featured_on(show):
			if not fed.has(story):
				fed.append(story)
	var idle: Array[Storyline] = []
	for story in Storylines.get_active():
		if not fed.has(story):
			idle.append(story)
	if idle.is_empty():
		body.add_child(UITheme.label("Every running storyline has something booked on the next %s." % UITheme.plural(SCHEDULE_SHOWS, "show"), "Dim"))
		return card
	idle.sort_custom(func(a: Storyline, b: Storyline) -> bool: return Storylines.get_days_unfed(a) > Storylines.get_days_unfed(b))
	for story in idle:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var name_link := LinkButton.new()
		name_link.text = story.storyline_name
		name_link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
		name_link.pressed.connect(_open_storyline.bind(story))
		row.add_child(name_link)
		row.add_child(UITheme.badge(Storylines.get_heat_label(story.heat), UITheme.tier_color(Storylines.get_heat_index(story.heat))))
		var unfed: int = Storylines.get_days_unfed(story)
		if unfed >= 7:
			row.add_child(UITheme.badge("Heat decaying - %s without a beat" % UITheme.plural(unfed, "day"), UITheme.ORANGE))
		else:
			row.add_child(UITheme.label("Fed %s ago - book its next beat before it cools." % UITheme.plural(unfed, "day"), "Dim"))
		body.add_child(row)
	return card


func _open_show(show: Show) -> void:
	GameState.selected_event = show
	UIManager.show_screen("res://ui/screens/event_detail_screen.tscn")


func _open_storyline(story: Storyline) -> void:
	GameState.selected_storyline = story
	UIManager.show_screen("res://ui/screens/storyline_detail_screen.tscn")


func _open_new_storyline() -> void:
	var popup := StorylinePopup.new()
	add_child(popup)
	popup.created.connect(_build_screen)
	popup.open()


# --- Tables ----------------------------------------------------------------------------------

## The running storylines, in a table that fills the body (and scrolls on its own).
func _build_active_table() -> void:
	var active: Array[Storyline] = Storylines.get_active()
	if active.is_empty():
		var hint := UITheme.label("Nothing is running. Start a storyline, then book segments and matches on your shows to build it.", "Dim")
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		_body.add_child(hint)
		return

	var tree: Tree = _make_tree(ACTIVE_COLUMNS, ACTIVE_WIDTHS)
	var root: TreeItem = tree.create_item()
	var today: int = GameState.get_total_days_elapsed()
	for i in range(active.size()):
		var story: Storyline = active[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, story)
		_style_name_and_kind(item, story)
		item.set_text(2, story.get_participants_text())
		var stage: Dictionary = Storylines.get_stage(story)
		item.set_text(3, "%s (%d/%d)" % [stage["name"], story.beats_in_stage, int(stage["beats"])] if not bool(stage.get("payoff", false)) else "%s - ready" % stage["name"])
		item.set_custom_color(3, UITheme.GOLD_LIGHT if bool(stage.get("payoff", false)) else UITheme.TEXT)
		item.set_text(4, Storylines.get_heat_label(story.heat))
		item.set_custom_color(4, UITheme.tier_color(Storylines.get_heat_index(story.heat)))
		item.set_custom_font(4, UITheme.heading_font())
		item.set_text(5, str(story.total_segments))
		item.set_text(6, str(story.total_matches))
		item.set_text(7, UITheme.plural(today - story.start_total_days, "day"))
		for col in [2, 5, 6, 7]:
			item.set_custom_color(col, UITheme.TEXT_DIM)
		_stripe(item, i, ACTIVE_COLUMNS.size())

	tree.item_selected.connect(_on_row_selected.bind(tree))
	_body.add_child(tree)


func _build_history_table() -> void:
	var history: Array[Storyline] = Storylines.get_history()
	if history.is_empty():
		_body.add_child(UITheme.label("No storyline has finished yet. Completed and cancelled ones are archived here.", "Dim"))
		return
	var tree: Tree = _make_tree(HISTORY_COLUMNS, HISTORY_WIDTHS)
	var root: TreeItem = tree.create_item()
	for i in range(history.size()):
		var story: Storyline = history[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, story)
		_style_name_and_kind(item, story)
		item.set_text(2, story.get_participants_text())
		item.set_custom_color(2, UITheme.TEXT_DIM)
		item.set_text(3, story.grade if story.status == "Completed" else "Cancelled")
		item.set_custom_color(3, UITheme.grade_color(story.grade) if story.status == "Completed" else UITheme.TEXT_MUTED)
		item.set_custom_font(3, UITheme.heading_font())
		item.set_text(4, story.outcome)
		item.set_custom_color(4, UITheme.TEXT_DIM)
		item.set_text(5, GameState.get_date_from_total_days(story.end_total_days))
		item.set_custom_color(5, UITheme.TEXT_DIM)
		_stripe(item, i, HISTORY_COLUMNS.size())

	tree.item_selected.connect(_on_row_selected.bind(tree))
	_body.add_child(tree)


func _make_tree(columns: Array[String], widths: Array[int]) -> Tree:
	var tree := Tree.new()
	tree.columns = columns.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	UITheme.fill(tree)
	for i in range(columns.size()):
		tree.set_column_title(i, columns[i])
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_custom_minimum_width(i, widths[i])
		tree.set_column_expand(i, false)
	tree.set_column_expand(columns.size() - 1, true)
	return tree

func _style_name_and_kind(item: TreeItem, story: Storyline) -> void:
	item.set_text(0, story.storyline_name)
	item.set_custom_font(0, UITheme.heading_font())
	item.set_custom_font_size(0, UITheme.SIZE_H3)
	item.set_text(1, story.kind)
	item.set_custom_color(1, UITheme.storyline_color(story.kind))
	item.set_custom_font(1, UITheme.heading_font())


func _stripe(item: TreeItem, index: int, column_count: int) -> void:
	var color: Color = UITheme.BG_CARD if index % 2 == 0 else UITheme.BG_ROW_STRIPE
	for col in range(column_count):
		item.set_custom_bg_color(col, color)


func _on_row_selected(tree: Tree) -> void:
	var item: TreeItem = tree.get_selected()
	if item == null:
		return
	GameState.selected_storyline = item.get_metadata(0)
	UIManager.show_screen("res://ui/screens/storyline_detail_screen.tscn")
