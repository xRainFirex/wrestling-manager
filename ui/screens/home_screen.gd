extends Control

## Attach to HomeScreen root. (Phase 77) THE OPERATIONAL COMMAND DASHBOARD - the page you check every in-game day:
##   - THIS WEEK (top): Monday to Sunday, today in gold, with your shows, rival TV nights and contracts running out; click a show day to
##     open it. (After phase 89) Full-height arrows either side scroll it a day at a time (Shift: a week; the wheel too), "Today" returns.
##   - Three columns underneath. NEEDS YOUR ATTENTION - everything waiting on you (Boardroom.get_action_items), most pressing first,
##     each row a link to the screen that deals with it, or a green all-clear - the whole height of the first, scrolling inside itself;
##     Last Show, Fan Pulse and Hot Storylines; Finances & Board and Latest News (filling the rest of its column, scrolling inside).
## Rebuilt from scratch by _build_dashboard() when shown and again at the end of every simulated day (GameState.day_ended), so the
## Action Center and the week strip follow the calendar while the page stays open.

## (After phase 89) The Action Center's list is never shorter than this (canvas px) - about two items - even when the page is tight.
const ACTION_MIN_HEIGHT: float = 150.0
## The week strip's day cells' height (the arrows either side run the same height).
const DAY_CELL_HEIGHT: float = 128.0
const STRIP_ARROW_WIDTH: float = 72.0
## How many inbox messages the Latest News card lists (after phase 89 they scroll inside the card, which is never shorter than
## NEWS_MIN_HEIGHT canvas px - about three).
const NEWS_ROWS: int = 12
const NEWS_MIN_HEIGHT: float = 120.0
## Weeks on the cash graph.
const CASH_WEEKS: int = 12
## (Getters, not consts: the colours follow the Settings theme - UITheme.apply_palette.)
static var SEVERITY_COLORS: Dictionary:
	get: return {"urgent": UITheme.RED, "warning": UITheme.ORANGE, "info": UITheme.GOLD}
static var SHOW_TYPE_COLORS: Dictionary:
	get: return {"TV Show": UITheme.BLUE, "PPV": UITheme.GOLD, "House Show": UITheme.TEAL, "Web Show": UITheme.PURPLE}
static var INBOX_COLORS: Dictionary:
	get: return {
	"Board": UITheme.GOLD, "Shows": UITheme.BLUE, "Roster": UITheme.TEAL, "Medical": UITheme.RED, "Storylines": UITheme.PURPLE,
	"Staff": UITheme.ORANGE, "Finance": UITheme.GREEN, "Talent": UITheme.LIME, "Academy": UITheme.YELLOW, "Around the World": UITheme.PINK,
}

@onready var page: VBoxContainer = $Page
var content: VBoxContainer = null    # the scrolling column inside the locked frame (rebuilt with the page)
var _rebuild_queued: bool = false
## (After phase 89) How far the week strip has been scrolled from this week, in days (the arrows, Shift, the mouse wheel); 0 = this week.
var _day_offset: int = 0
var _week_days: HBoxContainer = null   # the strip's seven cells (refilled when it scrolls)
var _today_button: Button = null       # "Today": back to this week, shown once the strip has moved


func _ready() -> void:
	GameState.day_ended.connect(_on_day_ended)
	_build_dashboard()


## A day has been simulated while Home is open: rebuild once, after the day has fully settled (several days in a row coalesce).
func _on_day_ended() -> void:
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild_later.call_deferred()


func _rebuild_later() -> void:
	_rebuild_queued = false
	if is_inside_tree():
		_build_dashboard()


func _build_dashboard() -> void:
	# (Phase 66) No in-page greeting banner: "HOME  Welcome back, Alex  •  <date>" is the top bar's context.
	var date_text: String = GameState.get_date_string().replace("\n", " ")
	var greeting: String = "Welcome back, %s" % GameState.player.first_name if GameState.player != null else "Home"
	var frame: Dictionary = UITheme.scroll_frame(page, greeting, date_text, "Home")
	content = frame["content"]
	# (After phase 89) The column fills the page's height (a ScrollContainer stretches a child that expands), so the Action Center below
	# can take whatever room is left and scroll inside itself; the page only scrolls if the cards can't fit at all (a large interface size).
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if GameState.promotion == null:
		content.add_child(UITheme.label("No game in progress.", "Dim"))
		return

	# (Reworked after phase 89, from the user's screenshot.) The week strip on top, then three columns - the page is the full width now the
	# sidebar has gone: Needs Your Attention the whole height of the first (narrower than the old full-width bar, scrolling inside itself);
	# Last Show, Fan Pulse and Hot Storylines; Finances & Board and Latest News (which fills the rest of its column). Three columns keep
	# every column short enough that the page fits without scrolling even with a show recap, three storylines and a board with objectives
	# at risk (two columns didn't: the Finances & Board card alone grows past 580px).
	content.add_child(_build_week_strip())

	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 24)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for cards in [[_build_action_center()], [_build_last_show_card(), _build_fan_pulse_card(), _build_storylines_card()], [_build_finance_board_card(), _build_news_card()]]:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 24)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for card in cards:
			column.add_child(card)
		grid.add_child(column)
	content.add_child(grid)


# --- Needs Your Attention ------------------------------------------------------------------------------------

func _build_action_center() -> Control:
	var items: Array[Dictionary] = Boardroom.get_action_items()
	var card: PanelContainer = UITheme.card("Hero")
	# (After phase 89) The whole height of its column, even with nothing to attend to.
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	card.add_child(body)

	# Header: the caption, then a count per severity on the right.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	var caption := UITheme.section_title("Needs Your Attention")
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(caption)
	for severity in Boardroom.ACTION_SEVERITY_ORDER:
		var count: int = items.filter(func(item: Dictionary) -> bool: return item["severity"] == severity).size()
		if count > 0:
			header.add_child(UITheme.badge("%d %s" % [count, severity], SEVERITY_COLORS[severity]))
	body.add_child(header)

	if items.is_empty():
		var clear := UITheme.badge("All Systems Operational — No Immediate Issues Pending", UITheme.GREEN)
		clear.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		body.add_child(clear)
		return card

	# (After phase 89) Every item is listed in a scroll filling the card (replacing the old first-eight-and-"Show all" toggle), so a long
	# list scrolls here rather than making the whole page scroll.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = ACTION_MIN_HEIGHT
	UITheme.fill(scroll)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	body.add_child(scroll)
	for item in items:
		rows.add_child(_build_action_row(item))
	return card


## One item: a severity stripe, the category tag, the title over its detail, and "Open >" on the right. The whole row is the click target
## (UITheme.ignore_mouse on its insides, gui_input on the row - the inbox list's recipe); it lights up under the mouse.
func _build_action_row(item: Dictionary) -> Control:
	var color: Color = SEVERITY_COLORS[item["severity"]]
	var row := PanelContainer.new()
	var normal: StyleBoxFlat = UITheme.box(UITheme.BG_CARD, UITheme.RADIUS_SMALL, UITheme.BORDER, 1, 16, 10)
	normal.border_width_left = 5
	normal.border_color = color
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = UITheme.BG_CARD_ALT
	row.add_theme_stylebox_override("panel", normal)
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.mouse_entered.connect(row.add_theme_stylebox_override.bind("panel", hover))
	row.mouse_exited.connect(row.add_theme_stylebox_override.bind("panel", normal))

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	row.add_child(line)
	# (The flat restyle) The stripe already carries the colour, so the category is coloured text beside it, not a tag of its own.
	var tag := UITheme.label(String(item["category"]).capitalize())
	tag.add_theme_font_override("font", UITheme.heading_font())
	tag.add_theme_color_override("font_color", color)
	tag.custom_minimum_size.x = 120
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(tag)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(UITheme.label(String(item["title"]), "H3"))
	if String(item["subtitle"]) != "":
		var detail := UITheme.label(String(item["subtitle"]), "Dim")
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(detail)
	line.add_child(text)
	var go := UITheme.label("Open  >", "H3")
	go.add_theme_color_override("font_color", color)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(go)

	UITheme.ignore_mouse(line)
	row.gui_input.connect(_on_action_input.bind(item))
	return row


func _on_action_input(event: InputEvent, item: Dictionary) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		open_action(item)


## Routes an Action Center item: selects its object (a show, wrestler, staff member or storyline), picks the tab it belongs on, then opens
## the screen. Public so a test can walk every item.
func open_action(item: Dictionary) -> void:
	var target: String = String(item["target_screen"])
	var metadata: Variant = item.get("metadata")
	if String(item.get("tab", "")) != "":
		UIManager.set_tab(target, String(item["tab"]))
	if metadata is Show:
		GameState.selected_event = metadata
	elif metadata is Wrestler:
		GameState.selected_wrestler = metadata
	elif metadata is StaffMember:
		GameState.selected_staff = metadata
	elif metadata is Storyline:
		GameState.selected_storyline = metadata
	else:
		UIManager.show_section(target)
		return
	UIManager.show_screen(target)


# --- This Week -------------------------------------------------------------------------------------------------

## The first day (a Monday - day 0 is a Monday, see GameState.WEEKDAY_NAMES) of the week that contains `day`.
static func week_start(day: int) -> int:
	return day - posmod(day, 7)


## (Reworked after phase 89) The strip at the top of the page: a full-height arrow each side scrolls it a day at a time (Shift+click: a
## week; the mouse wheel over the days works too), and "Today" under the left arrow brings back this week once it has moved.
func _build_week_strip() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.custom_minimum_size.y = DAY_CELL_HEIGHT

	var left_column := VBoxContainer.new()
	left_column.add_theme_constant_override("separation", 6)
	var earlier: Button = _make_strip_arrow("‹", "Earlier - a day at a time (Shift+click: a week). The mouse wheel over the days scrolls too.", -1)
	left_column.add_child(earlier)
	_today_button = Button.new()
	_today_button.text = "Today"
	_today_button.focus_mode = Control.FOCUS_NONE
	_today_button.add_theme_font_size_override("font_size", UITheme.SIZE_SMALL)
	_today_button.tooltip_text = "Back to this week"
	_today_button.pressed.connect(func():
		_day_offset = 0
		_fill_week()
	)
	left_column.add_child(_today_button)
	row.add_child(left_column)

	_week_days = HBoxContainer.new()
	_week_days.add_theme_constant_override("separation", 12)
	_week_days.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_week_days.mouse_filter = Control.MOUSE_FILTER_PASS
	_week_days.gui_input.connect(_on_week_wheel)
	row.add_child(_week_days)
	row.add_child(_make_strip_arrow("›", "Later - a day at a time (Shift+click: a week). The mouse wheel over the days scrolls too.", 1))
	_fill_week()
	return row


## A full-height arrow at one end of the strip: a slim card the height of the day cells, with a large chevron.
func _make_strip_arrow(glyph: String, tip: String, direction: int) -> Button:
	var arrow := Button.new()
	arrow.text = glyph
	arrow.tooltip_text = tip
	arrow.focus_mode = Control.FOCUS_NONE
	arrow.custom_minimum_size = Vector2(STRIP_ARROW_WIDTH, 0)
	arrow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arrow.add_theme_font_size_override("font_size", UITheme.SIZE_DISPLAY)
	arrow.add_theme_stylebox_override("normal", UITheme.box(UITheme.BG_CARD, UITheme.RADIUS_PANEL, UITheme.BORDER, 1))
	arrow.add_theme_stylebox_override("hover", UITheme.box(UITheme.BG_CARD_ALT, UITheme.RADIUS_PANEL, UITheme.GOLD_DARK, 1))
	arrow.add_theme_stylebox_override("pressed", UITheme.box(UITheme.BG_CARD_ALT, UITheme.RADIUS_PANEL, UITheme.GOLD, 1))
	arrow.add_theme_color_override("font_hover_color", UITheme.GOLD_LIGHT)
	arrow.pressed.connect(func(): _scroll_days(direction * (7 if Input.is_key_pressed(KEY_SHIFT) else 1)))
	return arrow


func _scroll_days(delta: int) -> void:
	_day_offset += delta
	_fill_week()


## The mouse wheel over the days scrolls the strip a day per notch.
func _on_week_wheel(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll_days(-1)
			_week_days.accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll_days(1)
			_week_days.accept_event()


## Seven days from this week's Monday plus the scroll; "Today" shows only once the strip has moved.
func _fill_week() -> void:
	if _week_days == null:
		return
	for child in _week_days.get_children():
		_week_days.remove_child(child)
		child.queue_free()
	var today: int = GameState.get_total_days_elapsed()
	var start: int = week_start(today) + _day_offset
	for offset in range(7):
		_week_days.add_child(_build_day_cell(start + offset, today))
	_today_button.visible = _day_offset != 0


## One day of the week: its name and date, then a chip per show (coloured by type), rival TV nights, and on Sunday the contracts that run
## out when the week turns. Today has a gold frame; past days are dimmed. A day with a show opens it on a click.
func _build_day_cell(day: int, today: int) -> Control:
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var is_today: bool = day == today
	var style: StyleBoxFlat = UITheme.box(UITheme.BG_CARD, UITheme.RADIUS_PANEL, UITheme.GOLD if is_today else UITheme.BORDER, 2 if is_today else 1, 12, 10)
	cell.add_theme_stylebox_override("panel", style)
	cell.custom_minimum_size.y = DAY_CELL_HEIGHT
	# (Lets the mouse wheel through to the strip, which scrolls the days.)
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	cell.add_child(column)

	var weekday: String = GameState.get_weekday_name(day)
	var head := HBoxContainer.new()
	var name_label := UITheme.label(weekday.substr(0, 3).to_upper(), "H3")
	name_label.add_theme_color_override("font_color", UITheme.GOLD_LIGHT if is_today else (UITheme.TEXT_MUTED if day < today else UITheme.TEXT))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	head.add_child(UITheme.label("Today" if is_today else str(posmod(day, 360) % GameState.DAYS_PER_MONTH + 1), "Small"))
	column.add_child(head)

	var shows: Array[Show] = []
	for scheduled in GameState.events:
		if scheduled.scheduled_total_days == day and not scheduled.is_cancelled:
			shows.append(scheduled)
	for scheduled in shows:
		var color: Color = SHOW_TYPE_COLORS.get(scheduled.show_type, UITheme.PURPLE)
		var chip := UITheme.badge(scheduled.show_name, color if not scheduled.is_completed else UITheme.TEXT_MUTED)
		chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		chip.tooltip_text = "%s - %s" % [scheduled.show_type, scheduled.get_status()]
		column.add_child(chip)
	# (Phase 104) Every rival show on that night, not just their main one.
	for rival in Rivals.get_active():
		for rival_show in Rivals.get_shows_on(rival, posmod(day, 7)):
			var rival_label := UITheme.label("vs %s" % rival_show["name"], "Small")
			rival_label.add_theme_color_override("font_color", UITheme.TEXT_DIM)
			rival_label.tooltip_text = "%s - %s" % [rival.rival_name, Rivals.describe_tv_show(rival_show)]
			rival_label.mouse_filter = Control.MOUSE_FILTER_PASS
			column.add_child(rival_label)
	# Contracts tick down on a Monday: whoever has one week left goes when this week ends.
	if posmod(day, 7) == 6:
		var ending: int = GameState.roster.filter(func(w: Wrestler) -> bool: return w.contract_weeks_remaining <= 1).size()
		if ending > 0:
			column.add_child(UITheme.badge("%d contract%s end" % [ending, "" if ending == 1 else "s"], UITheme.ORANGE))

	if day < today:
		cell.modulate = Color(1, 1, 1, 0.6)
	if not shows.is_empty():
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		UITheme.ignore_mouse(column)
		cell.gui_input.connect(_on_day_input.bind(shows[0]))
	return cell


func _on_day_input(event: InputEvent, target_show: Show) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_open_show(target_show)


func _open_show(target_show: Show) -> void:
	GameState.selected_event = target_show
	UIManager.show_screen("res://ui/screens/event_detail_screen.tscn")


# --- Left column ---------------------------------------------------------------------------------------------------

## The most recently run show, or null.
static func get_last_show() -> Show:
	var last: Show = null
	for scheduled in GameState.events:
		if scheduled.is_completed and (last == null or scheduled.scheduled_total_days > last.scheduled_total_days):
			last = scheduled
	return last


func _build_last_show_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Last Show")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var last: Show = get_last_show()
	if last == null:
		body.add_child(UITheme.label("No show run yet - your first recap will appear here.", "Dim"))
		return card

	# The best match, and the card's average (Show.stars when the ratings have recorded it).
	var best: Dictionary = {}
	var total: float = 0.0
	var rated: int = 0
	for match_data in last.matches:
		if match_data.has("rating") and not String(match_data.get("result", "")).begins_with("Match cancelled"):
			total += float(match_data["rating"])
			rated += 1
			if best.is_empty() or float(match_data["rating"]) > float(best["rating"]):
				best = match_data
	var stars: float = last.stars if last.stars > 0.0 else (total / rated if rated > 0 else 0.0)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 14)
	var name_label := UITheme.label(last.show_name, "H2")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_row.add_child(name_label)
	var stars_label := UITheme.label(MatchEngine.format_star_rating(stars), "H2")
	stars_label.add_theme_color_override("font_color", UITheme.GOLD)
	title_row.add_child(stars_label)
	body.add_child(title_row)

	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 24)
	var report: Dictionary = last.finance_report
	if not report.is_empty():
		var fill: int = int(round(100.0 * int(report.get("attendance", 0)) / maxf(float(report.get("capacity", 0)), 1.0)))
		tiles.add_child(UITheme.stat_tile("Attendance", "%d%%" % fill, UITheme.stat_color(fill)))
		var profit: int = int(report.get("profit", 0))
		tiles.add_child(UITheme.stat_tile("Net profit", UITheme.money_short(profit), UITheme.GREEN if profit >= 0 else UITheme.RED))
	var mvp: Dictionary = last.report.get("mvp", {})
	tiles.add_child(UITheme.stat_tile("MVP", String(mvp.get("name", "-")), UITheme.TEXT))
	body.add_child(tiles)

	if not best.is_empty():
		var best_label := UITheme.label("Match of the night: %s (%s)" % [MatchTypes.describe_match(best), MatchEngine.format_star_rating(float(best["rating"]))], "Dim")
		best_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(best_label)
	var open_button := Button.new()
	open_button.text = "Open Show Report"
	open_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	open_button.pressed.connect(_open_show.bind(last))
	body.add_child(open_button)
	return card


## The four fan segments: mood word, a bar, their share of the audience and which way the last change went.
func _build_fan_pulse_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Fan Pulse")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	if GameState.boardroom == null:
		return card
	for id in FanSegments.SEGMENTS:
		var mood: int = FanSegments.get_mood(id)
		var change: int = FanSegments.get_last_change(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var name_label := UITheme.label(String(FanSegments.INFO[id]["short"]), "H3")
		name_label.custom_minimum_size.x = 130
		row.add_child(name_label)
		var bar: ProgressBar = UITheme.stat_bar(mood, 100)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(bar)
		var mood_label := UITheme.label(FanSegments.describe_mood(mood), "H3")
		mood_label.add_theme_color_override("font_color", UITheme.stat_color(mood))
		mood_label.custom_minimum_size.x = 120
		row.add_child(mood_label)
		var arrow := UITheme.label("▲" if change > 0 else ("▼" if change < 0 else "–"), "H3")
		arrow.add_theme_color_override("font_color", UITheme.GREEN if change > 0 else (UITheme.RED if change < 0 else UITheme.TEXT_MUTED))
		arrow.custom_minimum_size.x = 24
		arrow.tooltip_text = "Last change: %+d" % change
		arrow.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(arrow)
		var share := UITheme.label("%d%%" % int(round(FanSegments.get_share(id) * 100.0)), "Small")
		share.custom_minimum_size.x = 48
		share.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(share)
		body.add_child(row)
	return card


## The three hottest storylines (heat pips and stage), then any that have gone cold.
func _build_storylines_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Hot Storylines")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var active: Array[Storyline] = Storylines.get_active()
	if active.is_empty():
		body.add_child(UITheme.label("No storylines running. Start one from Creative -> Storylines.", "Dim"))
		return card
	var hot: Array[Storyline] = active.duplicate()
	hot.sort_custom(func(a: Storyline, b: Storyline) -> bool: return a.heat > b.heat)
	for i in range(mini(3, hot.size())):
		body.add_child(_build_story_row(hot[i]))
	var today: int = GameState.get_total_days_elapsed()
	var cold: Array[String] = []
	for story in active:
		if today - story.last_beat_day > Boardroom.ACTION_NEGLECT_DAYS or Storylines.get_heat_index(story.heat) == 0:
			cold.append(story.storyline_name)
	if not cold.is_empty():
		var warning := UITheme.label("Going cold: %s" % ", ".join(PackedStringArray(cold)), "Dim")
		warning.add_theme_color_override("font_color", UITheme.ORANGE)
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(warning)
	return card


func _build_story_row(story: Storyline) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var link := UITheme.link_chip(story.storyline_name, UITheme.storyline_color(story.kind))
	link.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	link.pressed.connect(_open_story.bind(story))
	text.add_child(link)
	var stages: Array = Storylines.get_stages(story)
	text.add_child(UITheme.label("Stage %d of %d: %s" % [clampi(story.stage, 0, stages.size() - 1) + 1, stages.size(), Storylines.get_stage(story)["name"]], "Small"))
	row.add_child(text)
	var index: int = Storylines.get_heat_index(story.heat)
	var heat := UITheme.meta_gauge("Heat", Storylines.get_heat_label(story.heat), UITheme.tier_color(index), UITheme.pip_meter(index, UITheme.tier_color(index)))
	heat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(heat)
	return row


func _open_story(story: Storyline) -> void:
	GameState.selected_storyline = story
	UIManager.show_screen("res://ui/screens/storyline_detail_screen.tscn")


# --- Right column -------------------------------------------------------------------------------------------------

## Cash now and over the last CASH_WEEKS Mondays, board confidence, and where the board's objectives and roster guidelines stand.
func _build_finance_board_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Finances & Board")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 14)

	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 32)
	var balance: int = GameState.finances.balance
	tiles.add_child(UITheme.stat_tile("Cash", UITheme.money_short(balance), UITheme.GREEN if balance >= 0 else UITheme.RED))
	if Finances.has_month_history():
		var net: int = Finances.get_last_month_net()
		tiles.add_child(UITheme.stat_tile("Last month", ("+" if net >= 0 else "") + UITheme.money_short(net), UITheme.GREEN if net >= 0 else UITheme.RED))
	var security: Dictionary = Boardroom.get_job_security()
	tiles.add_child(UITheme.stat_tile("Job security", String(security["label"]), security["color"]))
	body.add_child(tiles)

	# The cash graph: the Monday snapshots (Finances.weekly_update), with today's balance as the last point.
	var points: Array = GameState.finances.weekly_balances.slice(-(CASH_WEEKS - 1))
	var values: Array[int] = []
	var labels: Array[String] = []
	for point in points:
		values.append(int(point["balance"]))
		# "8 January 2026" -> "8 Jan".
		var parts: PackedStringArray = GameState.get_date_from_total_days(int(point["day"])).split(" ")
		labels.append("%s %s" % [parts[0], parts[1].substr(0, 3)] if parts.size() >= 2 else parts[0])
	values.append(balance)
	labels.append("Today")
	if values.size() >= 2:
		var chart := FinanceChart.new()
		chart.label_chars = 6
		chart.custom_minimum_size = Vector2(0, 200)
		var series: Array[Dictionary] = [{"name": "Cash", "color": UITheme.GREEN, "values": values}]
		chart.set_series(series, labels)
		body.add_child(chart)
	else:
		body.add_child(UITheme.label("The cash graph fills in week by week (every Monday).", "Small"))

	# Board confidence as a tier meter.
	var index: int = Boardroom.get_confidence_index("board")
	var confidence := UITheme.meta_gauge("Board confidence", GameState.get_confidence_tier(GameState.boardroom.confidence["board"]), UITheme.tier_color(index), UITheme.pip_meter(index, UITheme.tier_color(index)))
	body.add_child(confidence)

	# The board's standing orders: its objectives, then the roster guidelines.
	var objectives: Array[Dictionary] = Boardroom.get_objectives()
	var met: int = objectives.filter(func(o: Dictionary) -> bool: return o["status"] == "met").size()
	body.add_child(UITheme.kv("Objectives", "%d of %d met" % [met, objectives.size()], UITheme.GREEN if met == objectives.size() else UITheme.YELLOW))
	for objective in objectives:
		if objective["status"] in ["at_risk", "failed"]:
			var line := UITheme.label("%s  -  %s" % [objective["title"], objective["detail"]], "Small")
			line.add_theme_color_override("font_color", UITheme.RED if objective["status"] == "failed" else UITheme.ORANGE)
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.add_child(line)
	var breaches: int = (Boardroom.check_roster_quotas()["breaches"] as Array).size()
	body.add_child(UITheme.kv("Roster guidelines", "Within guidelines" if breaches == 0 else "%d outside" % breaches, UITheme.GREEN if breaches == 0 else UITheme.ORANGE))

	var open_button := Button.new()
	open_button.text = "Open Boardroom"
	open_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	open_button.pressed.connect(UIManager.show_section.bind("res://ui/screens/boardroom_screen.tscn"))
	body.add_child(open_button)
	return card


## The NEWS_ROWS messages most worth reading: unread first (newest first), then the newest read ones. A click opens it in the Inbox.
static func get_news(count: int = NEWS_ROWS) -> Array[Dictionary]:
	var messages: Array[Dictionary] = Inbox.get_messages()
	var picked: Array[Dictionary] = []
	for message in messages:
		if not message["read"] and picked.size() < count:
			picked.append(message)
	for message in messages:
		if picked.size() >= count:
			break
		if message["read"]:
			picked.append(message)
	return picked


func _build_news_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Latest News")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var news: Array[Dictionary] = get_news()
	if news.is_empty():
		body.add_child(UITheme.label("Your inbox is empty.", "Dim"))
		return card
	# (After phase 89) Like the Action Center: the card fills the right column's spare height and the messages scroll inside it, so a full
	# inbox never makes the page scroll. The Open Inbox button stays below the list.
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = NEWS_MIN_HEIGHT
	UITheme.fill(scroll)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 2)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	body.add_child(scroll)
	# (The flat restyle) Each message is one flat list row - a bar of its category's colour down the left edge, the category in that
	# colour, the subject, its age - and the whole row opens it. (It was a pill tag beside a pill-shaped link: two rounded shapes a line.)
	for message in news:
		var color: Color = INBOX_COLORS.get(message["category"], UITheme.TEXT_DIM)
		var row := PanelContainer.new()
		var normal: StyleBoxFlat = UITheme.box(UITheme.BG_CARD_ALT if not message["read"] else Color(0, 0, 0, 0), 0, color, 0, 12, 6)
		normal.border_width_left = 3
		var hover: StyleBoxFlat = normal.duplicate()
		hover.bg_color = UITheme.BG_ROW_OWN
		row.add_theme_stylebox_override("panel", normal)
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.tooltip_text = Inbox.get_sender(message)
		row.mouse_entered.connect(row.add_theme_stylebox_override.bind("panel", hover))
		row.mouse_exited.connect(row.add_theme_stylebox_override.bind("panel", normal))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		row.add_child(line)
		var category := UITheme.label(String(message["category"]), "Small")
		category.add_theme_color_override("font_color", color)
		category.custom_minimum_size.x = 110
		line.add_child(category)
		var subject := UITheme.label(String(message["subject"]))
		subject.add_theme_color_override("font_color", UITheme.TEXT if not message["read"] else UITheme.TEXT_DIM)
		subject.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		subject.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		subject.clip_text = true
		line.add_child(subject)
		line.add_child(UITheme.label(Inbox.get_age_text(message), "Small"))
		UITheme.ignore_mouse(line)
		row.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_open_message(message)
		)
		rows.add_child(row)
	var inbox_button := Button.new()
	inbox_button.text = "Open Inbox (%d unread)" % Inbox.get_unread_count()
	inbox_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	inbox_button.pressed.connect(UIManager.show_section.bind("res://ui/screens/inbox_screen.tscn"))
	body.add_child(inbox_button)
	return card


func _open_message(message: Dictionary) -> void:
	GameState.selected_inbox_message = message
	UIManager.show_section("res://ui/screens/inbox_screen.tscn")
