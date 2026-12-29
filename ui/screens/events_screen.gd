extends Control

## Attach to EventsScreen root. Three tabs: the CALENDAR (every scheduled/completed show - TV
## Shows, House Shows, Web Shows, PPVs... via Show.show_type - in the same Tree-table pattern as
## Roster and Titles), SERIES (the weekly shows that keep themselves on the calendar; see
## simulation/shows.gd) and MARKET (each region: how well known you are, how saturated it is; see
## simulation/market.gd). The Schedule button opens a popup for a one-off show, a weekly show, or the
## weekly show of one of your TV deals.

const TABS: Array[String] = ["Calendar", "Series", "Market", "Archive"]

## The Archive tab's table (see EventArchive): the columns, their widths and which row field each sorts on (EventArchive.COLUMN_KEYS).
const ARCHIVE_TITLES: Array[String] = ["Date", "Show", "Type", "Region", "Attendance", "TV Rating", "Stars", "MVP"]
const ARCHIVE_WIDTHS: Array[int] = [240, 360, 150, 170, 150, 130, 130, 260]

const COLUMN_TITLES: Array[String] = ["Name", "Type", "Brand", "Date", "Matches", "Time", "Status"]
const COLUMN_WIDTHS: Array[int] = [400, 170, 150, 230, 120, 130, 160]

const PRESET_TYPES: Array[String] = ["TV Show", "House Show", "Web Show", "PPV", "Main Event"]

## Colour per show type, so the table has a bit of variety at a glance.
## (A getter, not a const: the colours follow the Settings theme - UITheme.apply_palette.)
static var TYPE_COLORS: Dictionary:
	get: return {
	"TV Show": UITheme.BLUE,
	"House Show": UITheme.TEAL,
	"Web Show": UITheme.ORANGE,
	"PPV": UITheme.GOLD,
	"Main Event": UITheme.PURPLE,
}

## 7 columns x 6 rows - the most a 30-day month can need, whichever weekday
## it starts on.
const CALENDAR_CELLS: int = 42

@onready var tree: Tree = $VBoxContainer/Tree
@onready var create_button: Button = $VBoxContainer/CreateButton
@onready var page_box: VBoxContainer = $VBoxContainer

var _tab: String = TABS[0]
var _series_scroll: ScrollContainer = null   # the Series tab's body
var _series_box: VBoxContainer = null
var _market_pane: HBoxContainer = null       # (phase 95) the Market tab's body: the world map and the territory inspector
var _market_map: WorldMapView = null
var _market_detail: VBoxContainer = null     # the inspector's scrolling body (UITheme.scroll_body)
var _market_region: String = ""              # the territory the inspector shows
var _archive_box: VBoxContainer = null       # the Archive tab's body: filters, a summary line and the table
var _archive_tree: Tree = null
var _archive_type: OptionButton = null
var _archive_region: OptionButton = null
var _archive_year: OptionButton = null
var _archive_search: LineEdit = null
var _archive_summary: Label = null
var _archive_years: Array[int] = []
var _archive_sort_key: String = "day"
var _archive_sort_ascending: bool = false

# --- Calendar picker state (for the "one-time" scheduling mode) ---
var _cal_year: int = 0
var _cal_month: int = 0   # 1-12
var _cal_day: int = 0     # 1-30
var _cal_month_label: Label = null
var _cal_grid: GridContainer = null


func _ready() -> void:
	_set_context()

	tree.columns = COLUMN_TITLES.size()
	tree.column_titles_visible = true
	tree.hide_root = true

	for i in range(COLUMN_TITLES.size()):
		tree.set_column_title(i, COLUMN_TITLES[i])
		tree.set_column_custom_minimum_width(i, COLUMN_WIDTHS[i])
		tree.set_column_expand(i, false)
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
	tree.set_column_expand(COLUMN_TITLES.size() - 1, true)

	tree.item_selected.connect(_on_row_selected)
	create_button.pressed.connect(_open_create_event_popup)

	# The tab bar (with the Schedule button at its right end - phase 66) sits at the top, above the table; the Series tab's body sits after the table.
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	page_box.add_theme_constant_override("separation", 12)
	UITheme.make_primary(create_button)
	create_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_series_scroll = ScrollContainer.new()
	_series_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.fill(_series_scroll)
	_series_box = VBoxContainer.new()
	_series_box.add_theme_constant_override("separation", 12)
	_series_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_series_scroll.add_child(_series_box)
	page_box.add_child(_series_scroll)
	# (Phase 95) The Market tab is a locked two-pane body: the world map (about 65%) and a pinned territory inspector that scrolls itself.
	_market_pane = HBoxContainer.new()
	_market_pane.add_theme_constant_override("separation", 16)
	UITheme.fill(_market_pane)
	_market_map = WorldMapView.new()
	UITheme.fill(_market_map)
	_market_map.size_flags_stretch_ratio = 65.0
	_market_map.region_selected.connect(_on_market_region_selected)
	_market_pane.add_child(_market_map)
	var inspector: PanelContainer = UITheme.card()
	UITheme.fill(inspector)
	inspector.size_flags_stretch_ratio = 35.0
	_market_detail = UITheme.scroll_body(inspector)
	_market_pane.add_child(inspector)
	page_box.add_child(_market_pane)
	_archive_box = VBoxContainer.new()
	_archive_box.add_theme_constant_override("separation", 12)
	UITheme.fill(_archive_box)
	page_box.add_child(_archive_box)
	# Folder tabs round everything (UITheme.folder_wrap), with the Schedule button at the right end of the tab strip.
	var folder: Dictionary = UITheme.folder_wrap(page_box, TABS, _tab, _on_tab_chosen)
	create_button.get_parent().remove_child(create_button)
	(folder["trailing"] as HBoxContainer).add_child(create_button)

	_populate_events()
	_show_tab()


## (Phase 66) No in-page header: the show count is the top bar's context (the Schedule button lives at the end of the tab bar).
func _set_context() -> void:
	var upcoming_count: int = 0
	for scheduled_show in GameState.events:
		if not scheduled_show.is_completed and not scheduled_show.is_cancelled:
			upcoming_count += 1
	UIManager.set_context("Events", "%s  -  %d upcoming" % [UITheme.plural(GameState.events.size(), "show"), upcoming_count])


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_show_tab()


## Only the body changes: the table on the Calendar tab, the weekly shows on the Series tab.
func _show_tab() -> void:
	tree.visible = _tab == "Calendar"
	_series_scroll.visible = _tab == "Series"
	_market_pane.visible = _tab == "Market"
	_archive_box.visible = _tab == "Archive"
	create_button.visible = _tab != "Archive"
	if _tab == "Series":
		_build_series_tab()
	elif _tab == "Market":
		_build_market_tab()
	elif _tab == "Archive":
		_build_archive_tab()


# --- The Archive tab -----------------------------------------------------------------------------

## Every show that has been run, as a table: filter by type, region, year or a name; click a column title to sort on it (again to flip the order); click a row to open the whole record.
func _build_archive_tab() -> void:
	var rows: Array[Dictionary] = EventArchive.get_rows()
	if _archive_tree == null:
		_make_archive_controls()
	# The drop-downs list what there is now (and keep the choice if it is still there).
	var types: Array[String] = [EventArchive.ALL]
	types.append_array(EventArchive.get_values(rows, "type"))
	var regions: Array[String] = [EventArchive.ALL]
	regions.append_array(EventArchive.get_values(rows, "region"))
	_refill_option(_archive_type, types)
	_refill_option(_archive_region, regions)
	_archive_years = EventArchive.get_years(rows)
	var years_text: Array[String] = ["All years"]
	for year in _archive_years:
		years_text.append(str(year))
	_refill_option(_archive_year, years_text)
	_fill_archive()


func _make_archive_controls() -> void:
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 12)
	_archive_type = OptionButton.new()
	_archive_region = OptionButton.new()
	_archive_year = OptionButton.new()
	for dropdown in [_archive_type, _archive_region, _archive_year]:
		dropdown.item_selected.connect(func(_i): _fill_archive())
		filters.add_child(dropdown)
	_archive_search = LineEdit.new()
	_archive_search.placeholder_text = "Search show or MVP"
	_archive_search.custom_minimum_size = Vector2(260, 0)
	_archive_search.text_changed.connect(func(_t): _fill_archive())
	filters.add_child(_archive_search)
	_archive_summary = UITheme.label("", "Dim")
	_archive_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	filters.add_child(_archive_summary)
	_archive_box.add_child(filters)

	_archive_tree = Tree.new()
	_archive_tree.columns = ARCHIVE_TITLES.size()
	_archive_tree.column_titles_visible = true
	_archive_tree.hide_root = true
	_archive_tree.select_mode = Tree.SELECT_ROW
	UITheme.fill(_archive_tree)
	for i in range(ARCHIVE_TITLES.size()):
		_archive_tree.set_column_title(i, ARCHIVE_TITLES[i])
		_archive_tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		_archive_tree.set_column_custom_minimum_width(i, ARCHIVE_WIDTHS[i])
		_archive_tree.set_column_expand(i, false)
	_archive_tree.set_column_expand(ARCHIVE_TITLES.size() - 1, true)
	_archive_tree.column_title_clicked.connect(_on_archive_title_clicked)
	_archive_tree.item_selected.connect(_on_archive_row_selected)
	_archive_box.add_child(_archive_tree)


## Puts `choices` in a drop-down, keeping the current choice if it is still on offer.
func _refill_option(dropdown: OptionButton, choices: Array[String]) -> void:
	var previous: String = dropdown.get_item_text(dropdown.get_selected()) if dropdown.get_selected() >= 0 else ""
	dropdown.clear()
	for choice in choices:
		dropdown.add_item(choice)
	var keep: int = choices.find(previous)
	dropdown.select(keep if keep >= 0 else 0)


## The rows the filters let through, in the chosen order, and a line with what they add up to.
func _fill_archive() -> void:
	var year_index: int = _archive_year.get_selected()
	var year: int = _archive_years[year_index - 1] if year_index > 0 and year_index - 1 < _archive_years.size() else 0
	var rows: Array[Dictionary] = EventArchive.filter_rows(EventArchive.get_rows(), _archive_type.get_item_text(_archive_type.get_selected()), _archive_region.get_item_text(_archive_region.get_selected()), year, _archive_search.text)
	rows = EventArchive.sort_rows(rows, _archive_sort_key, _archive_sort_ascending)
	_archive_tree.clear()
	var root: TreeItem = _archive_tree.create_item()
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		var item: TreeItem = _archive_tree.create_item(root)
		item.set_metadata(0, row["show"])
		item.set_text(0, GameState.get_date_from_total_days(int(row["day"])))
		item.set_custom_color(0, UITheme.TEXT_DIM)
		item.set_text(1, String(row["name"]) + ("  (Flagship)" if row["show"].is_flagship else ""))
		item.set_custom_font(1, UITheme.heading_font())
		item.set_text(2, String(row["type"]))
		item.set_custom_color(2, TYPE_COLORS.get(row["type"], UITheme.TEXT))
		item.set_text(3, String(row["region"]))
		item.set_custom_color(3, UITheme.TEXT_DIM)
		item.set_text(4, UITheme.number(int(row["attendance"])))
		item.set_text(5, "%.2f" % float(row["rating"]) if float(row["rating"]) > 0.0 else "-")
		item.set_custom_color(5, UITheme.GOLD_LIGHT if float(row["rating"]) > 0.0 else UITheme.TEXT_MUTED)
		item.set_text(6, MatchEngine.format_star_rating(float(row["stars"])) if float(row["stars"]) > 0.0 else "-")
		item.set_custom_color(6, UITheme.GOLD_LIGHT)
		item.set_text(7, String(row["mvp"]) if String(row["mvp"]) != "" else "-")
		item.set_custom_color(7, UITheme.TEXT if String(row["mvp"]) != "" else UITheme.TEXT_MUTED)
		var stripe: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
		for col in range(ARCHIVE_TITLES.size()):
			item.set_custom_bg_color(col, stripe)
	# The sorted column's title shows which way it runs.
	for i in range(ARCHIVE_TITLES.size()):
		var arrow: String = ""
		if EventArchive.COLUMN_KEYS[i] == _archive_sort_key:
			arrow = " ^" if _archive_sort_ascending else " v"
		_archive_tree.set_column_title(i, ARCHIVE_TITLES[i] + arrow)
	var totals: Dictionary = EventArchive.summarise(rows)
	_archive_summary.text = "%s  -  average crowd %s, average %s" % [UITheme.plural(int(totals["count"]), "show"), UITheme.number(int(totals["attendance"])), MatchEngine.format_star_rating(float(totals["stars"]))] if int(totals["count"]) > 0 else "No completed shows match."


func _on_archive_title_clicked(column: int, mouse_button_index: int) -> void:
	if mouse_button_index != MOUSE_BUTTON_LEFT or column < 0 or column >= EventArchive.COLUMN_KEYS.size():
		return
	var key: String = EventArchive.COLUMN_KEYS[column]
	if key == _archive_sort_key:
		_archive_sort_ascending = not _archive_sort_ascending
	else:
		_archive_sort_key = key
		# Numbers and dates start with the biggest / newest; names with A.
		_archive_sort_ascending = key in ["name", "type", "region", "mvp"]
	_fill_archive()


func _on_archive_row_selected() -> void:
	var item: TreeItem = _archive_tree.get_selected()
	if item == null:
		return
	GameState.selected_event = item.get_metadata(0)
	UIManager.show_screen("res://ui/screens/event_detail_screen.tscn")


func _populate_events() -> void:
	tree.clear()
	var root: TreeItem = tree.create_item()

	var sorted_events: Array[Show] = GameState.events.duplicate()
	sorted_events.sort_custom(func(a, b): return a.scheduled_total_days < b.scheduled_total_days)

	for i in range(sorted_events.size()):
		var event_show: Show = sorted_events[i]
		var item: TreeItem = tree.create_item(root)
		item.set_text(0, event_show.show_name + ("  (Flagship)" if event_show.is_flagship else ""))
		item.set_custom_font(0, UITheme.heading_font())
		item.set_custom_font_size(0, UITheme.SIZE_H3)

		item.set_text(1, event_show.show_type)
		item.set_custom_color(1, TYPE_COLORS.get(event_show.show_type, UITheme.TEXT))
		item.set_custom_font(1, UITheme.heading_font())

		item.set_text(2, Brands.display(event_show.brand))
		item.set_custom_color(2, UITheme.TEXT_DIM)
		item.set_text(3, event_show.get_scheduled_display())
		item.set_custom_color(3, UITheme.TEXT_DIM)
		item.set_text(4, str(event_show.matches.size()))
		item.set_custom_font(4, UITheme.heading_font())

		# How much airtime the card fills (green when it is inside the show's running time).
		var timing: Dictionary = Shows.get_timing(event_show)
		if event_show.is_cancelled or int(timing["booked"]) == 0:
			item.set_text(5, "-")
			item.set_custom_color(5, UITheme.TEXT_MUTED)
		else:
			item.set_text(5, "%d min" % int(timing["booked"]))
			item.set_custom_color(5, RuntimeBar.status_color(String(timing["status"])) if not event_show.is_completed else UITheme.TEXT_DIM)

		item.set_text(6, event_show.get_status())
		item.set_custom_font(6, UITheme.heading_font())
		item.set_metadata(0, event_show)

		item.set_custom_color(6, UITheme.GREEN if event_show.is_completed else (
			UITheme.RED if event_show.is_cancelled else UITheme.GOLD
		))

		var row_color: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
		for col in range(COLUMN_TITLES.size()):
			item.set_custom_bg_color(col, row_color)


func _on_row_selected() -> void:
	var item: TreeItem = tree.get_selected()
	if item == null:
		return
	GameState.selected_event = item.get_metadata(0)
	UIManager.show_screen("res://ui/screens/event_detail_screen.tscn")


# --- The Market tab --------------------------------------------------------------------------------

## (Phase 95) The world map (WorldMapView - hover a territory for its card, click it to inspect it) beside the TERRITORY INSPECTOR: your
## standing there, its saturation, who owns how much of it, the rivals based there, its named venues, and buttons to schedule a show there
## or send a free Scout. Opens on the home territory (or the last one inspected).
func _build_market_tab() -> void:
	if not Market.REGIONS.has(_market_region):
		_market_region = Market.get_home_region()
	_market_map.refresh()
	_market_map.set_selected(_market_region)
	_build_market_inspector()


func _on_market_region_selected(region: String) -> void:
	_market_region = region
	_build_market_inspector()


## (Phase 95) The inspector's rows for _market_region.
func _build_market_inspector() -> void:
	for child in _market_detail.get_children():
		_market_detail.remove_child(child)
		child.queue_free()
	var region: String = _market_region
	var info: Dictionary = Market.REGIONS[region]
	var home: String = Market.get_home_region()
	var today: int = GameState.get_total_days_elapsed()
	var share: Dictionary = Market.get_market_share(region)

	_market_detail.add_child(UITheme.label(region + ("  (home)" if region == home else ""), "H2"))
	var flavour := UITheme.label("%s  -  %s" % [String(info["group"]), String(info["flavour"])], "Dim")
	flavour.autowrap_mode = TextServer.AUTOWRAP_WORD
	_market_detail.add_child(flavour)

	# Your standing: reputation tier (never the number), crowd pull and share.
	var standing: PanelContainer = UITheme.titled_card("Your Standing")
	var standing_body: VBoxContainer = UITheme.card_body(standing)
	standing_body.add_child(UITheme.kv("Known as", Market.get_reputation_tier(region), UITheme.tier_color(GameState.get_tier_index(Market.get_reputation(region)))))
	standing_body.add_child(UITheme.kv("Crowd pull", "%d%% of a full house's demand" % int(round(Market.get_pull(region) * 100.0))))
	standing_body.add_child(UITheme.kv("Market share", "%d%%" % int(round(float(share["you"]) * 100.0)), GameState.promotion.accent_color))
	var dominant: Dictionary = share["dominant"]
	standing_body.add_child(UITheme.kv("Biggest here", "%s (%d%%)" % [dominant["name"], int(round(float(dominant["share"]) * 100.0))]))
	var last: int = Market.get_last_show_day(region)
	standing_body.add_child(UITheme.kv("Last show", GameState.get_date_from_total_days(last) if last >= 0 else "Never"))
	standing_body.add_child(UITheme.kv("Travel", "Home" if region == home else UITheme.money(Market.get_travel_cost(region)) + " a show"))
	_market_detail.add_child(standing)

	# Saturation meter: Fresh, Healthy, Busy, Oversaturated.
	var ratio: float = Market.get_ratio(region, today + 1)
	var level: String = Market.get_level(ratio)
	var levels: Array[String] = ["Fresh", "Healthy", "Busy", "Oversaturated"]
	var saturation: PanelContainer = UITheme.titled_card("Saturation")
	var saturation_body: VBoxContainer = UITheme.card_body(saturation)
	saturation_body.add_child(UITheme.pip_meter(levels.find(level), Market.get_level_color(level), levels.size()))
	var probe := Show.new()
	probe.region = region
	probe.show_type = "House Show"
	saturation_body.add_child(UITheme.kv(level, "%s market, %s shows in 4 weeks - %s" % [Market.get_size_word(region), "%.1f" % Market.get_load(region, today + 1), Market.describe_multiplier(Market.get_saturation_multiplier(probe, today + 1))], Market.get_level_color(level)))
	_market_detail.add_child(saturation)

	# Who owns how much.
	var shares: PanelContainer = UITheme.titled_card("Market Share")
	var shares_body: VBoxContainer = UITheme.card_body(shares)
	for entry in share["entries"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var who := UITheme.label(String(entry["name"]))
		who.custom_minimum_size = Vector2(260, 0)
		who.clip_text = true
		row.add_child(who)
		var bar_color: Color = entry["color"] if String(entry["kind"]) != "indies" else UITheme.TEXT_MUTED
		row.add_child(UITheme.stat_bar(float(entry["share"]) * 100.0, 180.0, bar_color))
		row.add_child(UITheme.label("%d%%" % int(round(float(entry["share"]) * 100.0)), "Dim"))
		shares_body.add_child(row)
	_market_detail.add_child(shares)

	# Taste and residents.
	var local: PanelContainer = UITheme.titled_card("Local Scene")
	var local_body: VBoxContainer = UITheme.card_body(local)
	local_body.add_child(UITheme.kv("Crowd loves", Market.describe_region_styles(region), UITheme.GOLD_LIGHT))
	var cold: String = Market.get_cold_style(region)
	if cold != "":
		local_body.add_child(UITheme.kv("Cold to", cold.replace("_", "-"), UITheme.TEXT_DIM))
	var residents: Array[Rival] = Market.get_resident_rivals(region)
	if residents.is_empty():
		local_body.add_child(UITheme.kv("Rivals based here", "None"))
	else:
		local_body.add_child(UITheme.label("Rivals based here:", "Dim"))
		for rival in residents:
			var line := UITheme.label("  %s (%s)" % [rival.rival_name, rival.tier])
			line.add_theme_color_override("font_color", UITheme.readable(rival.color))
			local_body.add_child(line)
	_market_detail.add_child(local)

	# Named venues.
	var venues_card: PanelContainer = UITheme.titled_card("Named Venues")
	var venues_body: VBoxContainer = UITheme.card_body(venues_card)
	var venues: Array[Dictionary] = Market.get_named_venues_in(region)
	if venues.is_empty():
		venues_body.add_child(UITheme.label("No named venues - generic halls and arenas only.", "Dim"))
	for venue in venues:
		venues_body.add_child(UITheme.label(String(venue["name"])))
		var affinity: String = Market.describe_styles(venue)
		var details := UITheme.label("%s seats  -  prestige %d%s" % [UITheme.number(int(venue["capacity"])), int(venue.get("prestige", 50)), ("  -  " + affinity) if affinity != "" else ""], "Small")
		details.autowrap_mode = TextServer.AUTOWRAP_WORD
		venues_body.add_child(details)
	_market_detail.add_child(venues_card)

	# Actions.
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	var schedule := Button.new()
	schedule.text = "Schedule Show Here..."
	UITheme.make_primary(schedule)
	schedule.pressed.connect(_open_create_event_popup.bind(region))
	actions.add_child(schedule)
	var scout := Button.new()
	scout.text = "Deploy Scout..."
	var free_scouts: Array[StaffMember] = Scouting.get_unassigned_scouts()
	var territory: String = Scouting.get_territory_for_market(region)
	if territory == "":
		scout.disabled = true
		scout.tooltip_text = "No scouting network reaches %s yet." % region
	elif free_scouts.is_empty():
		scout.disabled = true
		scout.tooltip_text = "Every Scout on your staff already covers a territory (change one on their profile)."
	else:
		scout.tooltip_text = "Send a Scout with no territory to cover %s." % Scouting.get_territory_label(territory)
	scout.pressed.connect(_open_deploy_scout_menu.bind(scout, region))
	actions.add_child(scout)
	_market_detail.add_child(actions)


## (Phase 95) A menu of the Scouts with no territory; picking one sends them to cover the territory's scouting patch.
func _open_deploy_scout_menu(anchor: Button, region: String) -> void:
	var scouts: Array[StaffMember] = Scouting.get_unassigned_scouts()
	if scouts.is_empty():
		return
	var menu := PopupMenu.new()
	for i in range(scouts.size()):
		menu.add_item(scouts[i].staff_name, i)
	menu.id_pressed.connect(func(id: int):
		var label_text: String = Scouting.deploy_to_market(scouts[id], region)
		if label_text != "":
			UIManager.show_toast("%s now scouts %s." % [scouts[id].staff_name, label_text])
		_build_market_inspector()
	)
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup(Rect2i(Vector2i(anchor.get_screen_position() + Vector2(0, anchor.size.y)), Vector2i(0, 0)))


# --- The Series tab ------------------------------------------------------------------------------

## One raised row per weekly show: what it is, when it airs and what is on the calendar, with an
## End button. Ended series stay listed, dimmed, as history.
func _build_series_tab() -> void:
	for child in _series_box.get_children():
		_series_box.remove_child(child)
		child.queue_free()

	var intro := UITheme.label(
		"A weekly show keeps its next %d episodes on the calendar by itself, until you end it. A TV deal comes with its own weekly show." % Shows.EPISODES_AHEAD, "Dim"
	)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	_series_box.add_child(intro)

	if GameState.show_series.is_empty():
		_series_box.add_child(UITheme.label("No weekly shows yet. Use Schedule New Show to start one.", "Dim"))
		return

	var ordered: Array[ShowSeries] = []
	for series in GameState.show_series:
		if series.active:
			ordered.append(series)
	for series in GameState.show_series:
		if not series.active:
			ordered.append(series)
	for series in ordered:
		_series_box.add_child(_build_series_row(series))


func _build_series_row(series: ShowSeries) -> Control:
	var row_card: PanelContainer = UITheme.card("CardAlt")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row_card.add_child(row)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_label := UITheme.label(series.series_name, "H2")
	if not series.active:
		title_label.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	left.add_child(title_label)

	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 10)
	badges.add_child(UITheme.badge(series.show_type, TYPE_COLORS.get(series.show_type, UITheme.TEXT_DIM)))
	badges.add_child(UITheme.badge("Every %s" % series.get_weekday_name(), UITheme.TEXT_DIM))
	var deal: Dictionary = Finances.get_tv_deal(series.tv_deal_id)
	if not deal.is_empty():
		badges.add_child(UITheme.badge(String(deal["network"]), UITheme.BLUE))
	# (Phase 90) Its length, and its own booker.
	if series.runtime_minutes > 0:
		badges.add_child(UITheme.badge("%d minutes" % series.runtime_minutes, UITheme.TEAL))
	if series.booker != "":
		badges.add_child(UITheme.badge("Booked by %s" % series.booker, UITheme.PURPLE))
	if not series.active:
		badges.add_child(UITheme.badge("Ended", UITheme.RED))
	left.add_child(badges)

	var upcoming: Array[Show] = Shows.get_upcoming(series)
	if series.active and not upcoming.is_empty():
		left.add_child(UITheme.label("Next: %s  -  %s on the calendar" % [upcoming[0].get_scheduled_display(), UITheme.plural(upcoming.size(), "episode")], "Dim"))
	if not deal.is_empty():
		left.add_child(UITheme.label("%s per episode  -  %d delivered, %d missed" % [UITheme.money(int(deal["fee_per_episode"])), int(deal.get("delivered", 0)), int(deal.get("missed", 0))], "Small"))
	row.add_child(left)

	if series.active:
		# (Phase 90) Rename, move night, length, brand, booker, booth - and a TV show's network terms (SeriesSettingsPopup).
		var settings_button := Button.new()
		settings_button.text = "Settings..."
		settings_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		settings_button.pressed.connect(_open_series_settings.bind(series))
		row.add_child(settings_button)
		var end_button := Button.new()
		end_button.text = "End Series"
		UITheme.make_danger(end_button)
		end_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		end_button.pressed.connect(_confirm_end_series.bind(series))
		row.add_child(end_button)
	return row_card


func _open_series_settings(series: ShowSeries) -> void:
	var popup := SeriesSettingsPopup.new()
	add_child(popup)
	# (The calendar table shows episode names and dates, which a rename or a new night changes.)
	popup.changed.connect(_refresh_after_series_change)
	popup.open(series)


func _refresh_after_series_change() -> void:
	_build_series_tab()
	UIManager.request_topbar_refresh()


func _confirm_end_series(series: ShowSeries) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.custom_minimum_size = Vector2(420, 0)
	popup.add_child(vbox)

	var message := UITheme.label("", "")
	message.custom_minimum_size = Vector2(420, 0)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.text = "End %s? Its coming episodes come off the calendar." % series.series_name
	if series.tv_deal_id != "":
		message.text += " The TV deal stays in force, so the network will dock pay for every episode it doesn't get until you restart the show or the deal ends."
	vbox.add_child(message)

	var confirm := Button.new()
	confirm.text = "End Series"
	UITheme.make_danger(confirm)
	confirm.pressed.connect(func():
		Shows.end_series(series)
		popup.hide()
		popup.queue_free()
		_populate_events()
		_build_series_tab()
		UIManager.request_topbar_refresh()
	)
	vbox.add_child(confirm)

	var keep := Button.new()
	keep.text = "Keep It"
	UITheme.make_primary(keep)
	keep.pressed.connect(func():
		popup.hide()
		popup.queue_free()
	)
	vbox.add_child(keep)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)


# --- Scheduling ---------------------------------------------------------------------------------------

## `preset_region` (phase 95 - the Market tab's "Schedule Show Here...") picks the region to start with ("" = home).
func _open_create_event_popup(preset_region: String = "") -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.custom_minimum_size = Vector2(340, 0)
	popup.add_child(vbox)

	var title_label := Label.new()
	title_label.text = "Schedule New Show"
	title_label.theme_type_variation = "H2"
	vbox.add_child(title_label)

	var type_dropdown := OptionButton.new()
	for t in PRESET_TYPES:
		type_dropdown.add_item(t)
	vbox.add_child(type_dropdown)

	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "Show name"
	vbox.add_child(name_edit)

	# --- A TV Show comes from one of your TV deals that has no weekly show yet ---
	var deal_box := VBoxContainer.new()
	deal_box.add_theme_constant_override("separation", 8)
	var deals: Array[Dictionary] = []
	for deal in GameState.finances.tv_deals:
		if Shows.get_series_for_deal(deal["id"]) == null:
			deals.append(deal)
	var deal_dropdown := OptionButton.new()
	for deal in deals:
		deal_dropdown.add_item("%s - %s (%s)" % [deal["show_name"], deal["network"], Finances.get_deal_day_text(deal)])
	deal_box.add_child(deal_dropdown)
	var deal_note := UITheme.label("", "Small")
	deal_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	deal_note.custom_minimum_size = Vector2(320, 0)
	if deals.is_empty():
		if GameState.finances.tv_deals.is_empty():
			deal_note.text = "You have no TV deal. Sign one on the Finances screen (Deals tab) - its weekly show is scheduled for you. Until then, a Web Show or a weekly House Show keeps you on the calendar."
		else:
			deal_note.text = "Every one of your TV deals already has its weekly show on the calendar."
	else:
		deal_note.text = "This starts the deal's weekly show on its night; the next four episodes stay on the calendar."
	deal_box.add_child(deal_note)
	vbox.add_child(deal_box)

	# The brand a show belongs to: only a split roster has brands (Personnel > Brands), so until then this is fixed.
	var brand_choices: Array[String] = Brands.get_choices()
	var brand_dropdown := OptionButton.new()
	for b in brand_choices:
		brand_dropdown.add_item(Brands.display(b))
	brand_dropdown.disabled = not Brands.is_split()
	brand_dropdown.tooltip_text = "Split the roster into brands (Personnel > Brands) to give shows a brand." if not Brands.is_split() else "A branded show books its own brand's wrestlers (plus a couple of guests); PPVs and Main Events are open."
	vbox.add_child(brand_dropdown)

	# --- Where: a venue size and a region (the seats and the crowd depend on both) ---
	var where_row := HBoxContainer.new()
	where_row.add_theme_constant_override("separation", 8)
	var venue_names: Array = Market.VENUES.keys()
	var venue_dropdown := OptionButton.new()
	venue_dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for venue_name in venue_names:
		venue_dropdown.add_item(venue_name)
	venue_dropdown.select(venue_names.find(Market.DEFAULT_VENUE))
	where_row.add_child(venue_dropdown)
	var region_names: Array[String] = Market.get_region_names()
	var region_dropdown := OptionButton.new()
	region_dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for region_name in region_names:
		region_dropdown.add_item(region_name + (" (home)" if region_name == Market.get_home_region() else ""))
	if region_names.has(preset_region):
		region_dropdown.select(region_names.find(preset_region))
	where_row.add_child(region_dropdown)
	vbox.add_child(where_row)
	# (Phase 60) a named venue in the chosen region, for a one-off show (0 = a generic venue of the size above). The list is refilled when the
	# region changes (update_market_note) - an Array filled in place, since a lambda can't reassign a captured variable.
	var named_list: Array = []
	var named_dropdown := OptionButton.new()
	named_dropdown.tooltip_text = "A named venue has its own seats and hire cost; a famous one sells more tickets, and its crowd loves some styles more than others."
	vbox.add_child(named_dropdown)

	# --- Recurrence toggle ---
	var recurrence_dropdown := OptionButton.new()
	recurrence_dropdown.add_item("One-Time (pick a date)")
	recurrence_dropdown.add_item("Weekly, ongoing (pick a day)")
	vbox.add_child(recurrence_dropdown)

	# --- One-time date fields: a clickable calendar grid ---
	_cal_year = GameState.current_year
	_cal_month = GameState.current_month
	_cal_day = GameState.current_day

	var one_time_row := VBoxContainer.new()

	var calendar_header := HBoxContainer.new()
	var prev_button := Button.new()
	prev_button.text = "<"
	prev_button.pressed.connect(func():
		_cal_month -= 1
		if _cal_month < 1:
			_cal_month = 12
			_cal_year -= 1
		_refresh_calendar_grid()
	)
	calendar_header.add_child(prev_button)

	_cal_month_label = Label.new()
	_cal_month_label.custom_minimum_size.x = 160
	_cal_month_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	calendar_header.add_child(_cal_month_label)

	var next_button := Button.new()
	next_button.text = ">"
	next_button.pressed.connect(func():
		_cal_month += 1
		if _cal_month > 12:
			_cal_month = 1
			_cal_year += 1
		_refresh_calendar_grid()
	)
	calendar_header.add_child(next_button)
	one_time_row.add_child(calendar_header)

	# Weekday header row - matches our fictional calendar's Monday-Sunday
	# week (see GameState.WEEKDAY_NAMES), built once since it never changes.
	var weekday_header := GridContainer.new()
	weekday_header.columns = 7
	for wd in GameState.WEEKDAY_NAMES:
		var wd_label := Label.new()
		wd_label.text = wd.substr(0, 3)
		wd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wd_label.custom_minimum_size.x = 36
		wd_label.add_theme_font_size_override("font_size", 12)
		weekday_header.add_child(wd_label)
	one_time_row.add_child(weekday_header)

	_cal_grid = GridContainer.new()
	_cal_grid.columns = 7
	one_time_row.add_child(_cal_grid)

	vbox.add_child(one_time_row)
	_refresh_calendar_grid()

	# --- Weekly, ongoing fields ---
	var recurring_box := VBoxContainer.new()
	recurring_box.visible = false
	var weekday_dropdown := OptionButton.new()
	for wd in GameState.WEEKDAY_NAMES:
		weekday_dropdown.add_item(wd)
	recurring_box.add_child(weekday_dropdown)
	var recurring_note := UITheme.label("It repeats every week until you end it on the Series tab. The next four episodes are always kept on the calendar.", "Small")
	recurring_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	recurring_note.custom_minimum_size = Vector2(320, 0)
	recurring_box.add_child(recurring_note)
	vbox.add_child(recurring_box)

	# --- Flagship (a one-off PPV or Main Event only) and what the chosen place means for the crowd ---
	var flagship_check := CheckBox.new()
	flagship_check.text = "Flagship event"
	flagship_check.tooltip_text = "Your big event: it sells more and pays more, but your top stars must be on it and it must deliver."
	vbox.add_child(flagship_check)
	var market_note := UITheme.label(" ", "Small")
	market_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	market_note.custom_minimum_size = Vector2(320, 62)
	vbox.add_child(market_note)

	# A line is reserved for the reason a show can't be scheduled, so the popup doesn't jump.
	var error_label := UITheme.label(" ")
	error_label.add_theme_color_override("font_color", UITheme.RED)
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	error_label.custom_minimum_size = Vector2(320, 44)
	vbox.add_child(error_label)

	var save_button := Button.new()
	save_button.text = "Schedule"
	UITheme.make_primary(save_button)
	vbox.add_child(save_button)

	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(func():
		popup.hide()
		popup.queue_free()
	)
	vbox.add_child(cancel_button)

	# Waits a frame for the layout to settle, then sizes the popup to fit its currently-visible
	# content (the popup's own style adds margins on every side). Called once when opening, and
	# again whenever the show type or the recurrence changes what is visible.
	var fit_popup := func():
		await get_tree().process_frame
		var fit: Vector2 = vbox.get_combined_minimum_size()
		popup.size = Vector2(fit.x + 48, fit.y + 44)

	# What the chosen venue and region mean for the crowd (as things stand today).
	var update_market_note := func():
		var probe := Show.new()
		probe.show_type = PRESET_TYPES[type_dropdown.get_selected()]
		probe.venue = venue_names[venue_dropdown.get_selected()]
		probe.region = region_names[region_dropdown.get_selected()]
		probe.is_flagship = flagship_check.button_pressed and flagship_check.visible
		# The region's named venues (keeping the one picked if it is still there).
		var picked: String = String(named_list[named_dropdown.get_selected() - 1]["name"]) if named_dropdown.get_selected() >= 1 and named_dropdown.get_selected() - 1 < named_list.size() else ""
		named_list.clear()
		named_list.append_array(Market.get_named_venues_in(probe.region))
		named_dropdown.clear()
		named_dropdown.add_item("Any %s in %s" % [String(probe.venue).to_lower(), probe.region])
		var keep: int = 0
		for i in range(named_list.size()):
			var affinity: String = Market.describe_styles(named_list[i])
			named_dropdown.add_item("%s  (%s seats%s)" % [named_list[i]["name"], UITheme.number(int(named_list[i]["capacity"])), (" - " + affinity) if affinity != "" else ""])
			if String(named_list[i]["name"]) == picked:
				keep = i + 1
		named_dropdown.select(keep)
		var day: int = GameState.get_total_days_elapsed() + 1
		var ratio: float = Market.get_ratio(probe.region, day, probe)
		var level: String = Market.get_level(ratio)
		for i in range(venue_names.size()):
			venue_dropdown.set_item_text(i, "%s (%s seats)" % [venue_names[i], UITheme.number(Market.get_venue_capacity(probe.show_type, venue_names[i]))])
		var lines: Array[String] = ["%s: you are known as %s here. The market is %s: %s." % [
			probe.region, Market.get_reputation_tier(probe.region).to_lower(), level.to_lower(),
			Market.describe_multiplier(Market.get_saturation_multiplier(probe, day))]]
		if probe.region != Market.get_home_region():
			lines.append("Travel costs %s a show." % UITheme.money(Market.get_travel_cost(probe.region)))
		market_note.text = " ".join(lines)
		market_note.add_theme_color_override("font_color", Market.get_level_color(level))

	# Shows only the fields the chosen type needs.
	var refresh_mode := func():
		var show_type: String = PRESET_TYPES[type_dropdown.get_selected()]
		var is_tv: bool = show_type == "TV Show"
		var can_repeat: bool = Shows.WEEKLY_TYPES.has(show_type)
		name_edit.visible = not is_tv
		deal_box.visible = is_tv
		recurrence_dropdown.visible = not is_tv
		recurrence_dropdown.set_item_disabled(1, not can_repeat)
		if not can_repeat and recurrence_dropdown.get_selected() == 1:
			recurrence_dropdown.select(0)
		var weekly: bool = recurrence_dropdown.get_selected() == 1
		one_time_row.visible = not is_tv and not weekly
		recurring_box.visible = not is_tv and weekly
		named_dropdown.visible = not is_tv and not weekly
		var can_flag: bool = Market.FLAGSHIP_TYPES.has(show_type) and not weekly
		flagship_check.visible = can_flag
		if not can_flag:
			flagship_check.button_pressed = false
		save_button.disabled = is_tv and deals.is_empty()
		error_label.text = " "
		update_market_note.call()
		fit_popup.call()

	type_dropdown.item_selected.connect(func(_i): refresh_mode.call())
	recurrence_dropdown.item_selected.connect(func(_i): refresh_mode.call())
	venue_dropdown.item_selected.connect(func(_i): update_market_note.call())
	region_dropdown.item_selected.connect(func(_i): update_market_note.call())
	flagship_check.toggled.connect(func(_p): update_market_note.call())

	save_button.pressed.connect(func():
		var show_type: String = PRESET_TYPES[type_dropdown.get_selected()]
		var brand: String = brand_choices[brand_dropdown.get_selected()]
		var venue_choice: String = venue_names[venue_dropdown.get_selected()]
		var region_choice: String = region_names[region_dropdown.get_selected()]
		var problem: String = ""
		# (Phase 70) A failed Venue Blacklist Warning keeps you out of the big buildings for a while.
		if Boardroom.is_large_venue_banned():
			var named_capacity: int = int(named_list[named_dropdown.get_selected() - 1]["capacity"]) if named_dropdown.get_selected() >= 1 and named_dropdown.get_selected() - 1 < named_list.size() else 0
			if Boardroom.is_large_venue(show_type, venue_choice, named_capacity):
				problem = "The big venues have blacklisted you for %s more: pick an Arena or smaller." % UITheme.plural(Boardroom.get_penalty_days_left("venues"), "day")

		if problem != "":
			pass
		elif show_type == "TV Show":
			var deal: Dictionary = deals[deal_dropdown.get_selected()]
			problem = Shows.check_series("TV Show", int(deal["weekday"]), String(deal["id"]))
			if problem == "":
				Shows.create_series(String(deal["show_name"]), "TV Show", int(deal["weekday"]), brand, String(deal["id"]), venue_choice, region_choice)
		else:
			var show_name: String = name_edit.text.strip_edges()
			if show_name == "":
				problem = "Give the show a name."
			elif recurrence_dropdown.get_selected() == 0:
				# One-time show on a specific picked date.
				var day: int = GameState.get_total_days_from_date(_cal_year, _cal_month, _cal_day)
				problem = Shows.check_one_time(show_type, day)
				if problem == "":
					var new_show := Show.new()
					new_show.show_name = show_name
					new_show.show_type = show_type
					new_show.brand = brand
					new_show.scheduled_total_days = day
					new_show.venue = venue_choice
					new_show.region = region_choice
					if named_dropdown.get_selected() >= 1 and named_dropdown.get_selected() - 1 < named_list.size():
						new_show.venue_name = String(named_list[named_dropdown.get_selected() - 1]["name"])
					new_show.is_flagship = flagship_check.button_pressed and flagship_check.visible
					if new_show.is_flagship:
						problem = Market.check_flagship(new_show)
					if problem == "":
						GameState.events.append(new_show)
			else:
				# Weekly, ongoing: a series that keeps its next episodes on the calendar.
				var weekday_index: int = weekday_dropdown.get_selected()
				problem = Shows.check_series(show_type, weekday_index)
				if problem == "" and Shows.find_series(show_name) != null:
					problem = "You already have a weekly show called %s." % show_name
				if problem == "":
					Shows.create_series(show_name, show_type, weekday_index, brand, "", venue_choice, region_choice)

		if problem != "":
			error_label.text = problem
			return
		popup.hide()
		popup.queue_free()
		_populate_events()
		if _tab == "Series":
			_build_series_tab()
		UIManager.request_topbar_refresh()
	)

	# A TV Show is the first choice, but with no free TV deal the useful default is a House Show.
	if deals.is_empty():
		type_dropdown.select(PRESET_TYPES.find("House Show"))
	refresh_mode.call()
	await fit_popup.call()
	popup.popup_centered(popup.size)


## Rebuilds the calendar grid for _cal_year/_cal_month: a blank cell for
## each weekday before day 1, then one button per day (fixed 30-day
## months, so always exactly 30 day cells - no variable month lengths to
## account for). Uses toggle_mode + a ButtonGroup so only one day stays
## visually selected, matching the sidebar nav pattern.
func _refresh_calendar_grid() -> void:
	_cal_month_label.text = "%s %d" % [GameState.MONTH_NAMES[_cal_month - 1], _cal_year]

	for child in _cal_grid.get_children():
		child.queue_free()

	var first_day_total: int = GameState.get_total_days_from_date(_cal_year, _cal_month, 1)
	var leading_blanks: int = first_day_total % 7
	if leading_blanks < 0:
		leading_blanks += 7

	for i in range(leading_blanks):
		_cal_grid.add_child(_make_blank_cell())

	var day_button_group := ButtonGroup.new()

	for day in range(1, GameState.DAYS_PER_MONTH + 1):
		var day_button := Button.new()
		day_button.text = str(day)
		day_button.custom_minimum_size = Vector2(36, 36)
		day_button.toggle_mode = true
		day_button.button_group = day_button_group
		# .bind(day) gives each button its own fixed copy of "day" (the house
		# style for per-row callbacks - see docs/architecture/godot_gotchas.md).
		day_button.pressed.connect(_on_calendar_day_pressed.bind(day))
		if day == _cal_day:
			day_button.button_pressed = true
		_cal_grid.add_child(day_button)

	# Pad out to a full 6 rows (42 cells) so the grid is always the same
	# height - otherwise months that need 5 rows vs 6 would change the
	# popup's content height after it's been sized.
	for i in range(CALENDAR_CELLS - leading_blanks - GameState.DAYS_PER_MONTH):
		_cal_grid.add_child(_make_blank_cell())


## An empty, day-button-sized cell for the calendar grid's padding.
func _make_blank_cell() -> Control:
	var cell := Control.new()
	cell.custom_minimum_size = Vector2(36, 36)
	return cell


func _on_calendar_day_pressed(day: int) -> void:
	_cal_day = day
