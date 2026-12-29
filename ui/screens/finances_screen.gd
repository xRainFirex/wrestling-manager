extends Control

## Attach to FinancesScreen root. The promotion's money at a glance: cash and
## this month's income and spending, a chart of monthly profit and loss, what
## the fixed costs are, the TV deal and sponsors (with buttons to sign new
## ones), how recent shows fared, and the latest transactions.
##
## All the data comes from GameState.finances via the Finances logic class.
## The page does not scroll: a row of TABS (Overview, Income and Spending, Deals,
## Shows, Ledger) stays put and only the tab body changes (the title is the top bar's - phase 66). The whole page is rebuilt by
## _build_finances() after signing a deal, and the tab is remembered with UIManager.set_tab(). (Phase 105) The Loans tab borrows and repays
## (Debt) and shows the road to administration.

## (A getter, not a const: the colours follow the Settings theme - UITheme.apply_palette.)
static var CATEGORY_COLORS: Dictionary:
	get: return {
	"Tickets": UITheme.TEAL,
	"Merchandise": UITheme.PURPLE,
	"TV Rights": UITheme.BLUE,
	"Streaming": UITheme.ORANGE,
	"PPV Buys": UITheme.GOLD,
	"Sponsorship": UITheme.GREEN,
	"Venue Rental": UITheme.TEAL,
	"Fines": UITheme.YELLOW,
	"Wages": UITheme.ORANGE,
	"Staff": UITheme.PURPLE,
	"Venue Hire": UITheme.RED,
	"Production": UITheme.YELLOW,
	"Overheads": UITheme.TEXT_DIM,
	"Marketing": UITheme.GREEN,
	"Merch Stock": UITheme.PURPLE,
	"Travel": UITheme.TEAL,
	"Medical": UITheme.PINK,
	"Penalties": UITheme.RED,
	"Royalties": UITheme.PURPLE,
	"Appearances": UITheme.GOLD_LIGHT,
	"Facilities": UITheme.BLUE,
	"Interest": UITheme.RED,
	"Tax": UITheme.TEXT_MUTED,
}

@onready var page: VBoxContainer = $Page

## (Phase 105) "Loans": credit, borrowing, repayments and where the promotion stands on the road to administration (Debt).
## (Phase 106) "Budgets": the board's wage budget and the four spending levers (Budgets). (Phase 107) "Merchandise": the online store's
## lines (Merch). (Phase 108) "Investments": your own arena and streaming service (Investments).
const TABS: Array[String] = ["Overview", "Income and Spending", "Deals", "Budgets", "Merchandise", "Investments", "Loans", "Production", "Shows", "Ledger"]

## The Investments tab's choices before building or launching, kept while the tab is rebuilt.
static var _arena_size: String = "Arena"
static var _stream_price: float = 7.99

## The Merchandise tab's choices for a new line, kept while the tab is rebuilt.
static var _merch_wrestler: String = ""
static var _merch_kind: String = "T-Shirt"
static var _merch_weeks: int = 8

## The Loans tab's chosen amount and term, kept while the tab is rebuilt.
static var _loan_amount: int = 0
static var _loan_term: int = 24

var _tab: String = TABS[0]
var _body: VBoxContainer = null      # the tab body, rebuilt on a tab change


func _ready() -> void:
	page.add_theme_constant_override("separation", 16)
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	_build_finances()


## The tab bar stays put; only the tab body changes (see _show_tab).
func _build_finances() -> void:
	for child in page.get_children():
		child.queue_free()

	if GameState.finances == null:
		page.add_child(UITheme.label("No game in progress.", "Dim"))
		return

	# (Phase 66) No in-page header: "FINANCES  Overview  •  Cash, income and deals..." is the top bar's context.
	UIManager.set_context("Finances", "Cash, income and deals for %s" % GameState.promotion.promotion_name)
	# Folder tabs (UITheme.folder_tabs): the tabs joined to one panel whose inside is the tab body.
	var folder: Dictionary = UITheme.folder_tabs(TABS, _tab, _on_tab_chosen)
	page.add_child(folder["root"])
	_body = folder["body"]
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
		"Overview":
			_build_overview_tab()
		"Income and Spending":
			_build_flow_tab()
		"Deals":
			_build_deals_tab()
		"Loans":
			_build_loans_tab()
		"Budgets":
			_build_budgets_tab()
		"Merchandise":
			_build_merch_tab()
		"Investments":
			_build_investments_tab()
		"Production":
			_build_production_tab()
		"Shows":
			_build_shows_tab()
		"Ledger":
			_build_ledger_tab()


## A scrolling area for tabs made of cards: only this scrolls, never the page.
func _scroll_body() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.fill(scroll)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 20)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	_body.add_child(scroll)
	return inner


func _build_overview_tab() -> void:
	_body.add_child(_build_summary_tiles())
	var chart_row := HBoxContainer.new()
	chart_row.add_theme_constant_override("separation", 24)
	UITheme.fill(chart_row)
	var chart_card: Control = _build_chart_card()
	UITheme.fill(chart_card)
	chart_card.size_flags_stretch_ratio = 1.7
	chart_row.add_child(chart_card)
	var outlook_card: Control = _build_outlook_card()
	outlook_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outlook_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	chart_row.add_child(outlook_card)
	_body.add_child(chart_row)


func _build_flow_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	inner.add_child(_build_trend_card())
	var flow_row := HBoxContainer.new()
	flow_row.add_theme_constant_override("separation", 24)
	for card in [
		_build_category_card("Income This Month", GameState.finances.month_income, Finances.INCOME_CATEGORIES),
		_build_category_card("Spending This Month", GameState.finances.month_expenses, Finances.EXPENSE_CATEGORIES),
	]:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow_row.add_child(card)
	inner.add_child(flow_row)


## Which trend lines are switched on (ids from Finances.CHART_SERIES). `static` means it belongs to the script rather than one screen, so the choice
## survives the screen being rebuilt when you change tab. It starts from each line's `on` flag the first time the card is built.
static var _trend_on: Array = []
static var _trend_started: bool = false

var _trend_chart: FinanceChart = null
var _trend_chips: Dictionary = {}      # series id -> its chip Button


## The multi-line trend graph: one chip per money stream (click to switch its line on or off), quick presets, and the chart itself.
func _build_trend_card() -> Control:
	if not _trend_started:
		_trend_started = true
		for series in Finances.CHART_SERIES:
			if bool(series["on"]):
				_trend_on.append(series["id"])
	var card: PanelContainer = UITheme.titled_card("Trends - Last 12 Months")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)

	var hint := UITheme.label("Click a chip to switch its line on or off and compare streams. Hover over the chart to read a month's exact figures.", "Dim")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(hint)

	_trend_chips = {}
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 10)
	chips.add_theme_constant_override("v_separation", 8)
	for series in Finances.CHART_SERIES:
		var chip: Button = UITheme.toggle_chip("%s" % series["name"], series["color"], _trend_on.has(series["id"]))
		# .bind gives each chip its own id (a plain closure in a loop would share one). `toggled` passes the new state first.
		chip.toggled.connect(_on_trend_chip_toggled.bind(String(series["id"])))
		chips.add_child(chip)
		_trend_chips[series["id"]] = chip
	chips.add_child(VSeparator.new())
	for preset in [["All", "all"], ["Income", "income"], ["Spending", "expense"], ["None", "none"]]:
		var button := Button.new()
		button.text = preset[0]
		button.pressed.connect(_on_trend_preset.bind(String(preset[1])))
		chips.add_child(button)
	body.add_child(chips)

	_trend_chart = FinanceChart.new()
	_trend_chart.custom_minimum_size = Vector2(0, 340)
	_trend_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_trend_chart)
	_refresh_trend_chart()
	return card


func _on_trend_chip_toggled(pressed: bool, series_id: String) -> void:
	if pressed and not _trend_on.has(series_id):
		_trend_on.append(series_id)
	elif not pressed:
		_trend_on.erase(series_id)
	_refresh_trend_chart()


## "all", "income", "expense" or "none": switches those lines on (and the rest off).
func _on_trend_preset(preset: String) -> void:
	_trend_on.clear()
	for series in Finances.CHART_SERIES:
		var wanted: bool = preset == "all" or preset == series["kind"]
		if preset == "all" and series["kind"] == "net":
			wanted = false      # the net line is its own thing: "All" means every income and spending stream
		if wanted:
			_trend_on.append(series["id"])
	for series_id in _trend_chips:
		(_trend_chips[series_id] as Button).set_pressed_no_signal(_trend_on.has(series_id))
	_refresh_trend_chart()


func _refresh_trend_chart() -> void:
	if _trend_chart == null:
		return
	var lines: Array[Dictionary] = []
	for series in Finances.CHART_SERIES:
		if _trend_on.has(series["id"]):
			lines.append({"name": series["name"], "color": series["color"], "values": Finances.get_series_values(series)})
	_trend_chart.set_series(lines, Finances.get_month_labels())


func _build_deals_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	var deals_row := HBoxContainer.new()
	deals_row.add_theme_constant_override("separation", 24)
	for card in [_build_tv_card(), _build_sponsors_card(), _build_news_card()]:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		deals_row.add_child(card)
	inner.add_child(deals_row)


## Production values (see Production): where the show's money goes to look and sound bigger, and what the TV networks expect.
# --- Budgets (phase 106) ----------------------------------------------------------------------------

## The board's wage budget against the roster's wage bill, then a card per spending lever: its level (a drop-down that takes effect at
## once and is charged from the 1st), what each level costs a month and what it does.
func _build_budgets_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	var wage_card: PanelContainer = UITheme.titled_card("Wage Budget")
	var wage_body: VBoxContainer = UITheme.card_body(wage_card)
	wage_body.add_theme_constant_override("separation", 10)
	var bill: int = Budgets.get_wage_bill()
	var budget: int = Budgets.get_wage_budget()
	var over: bool = Budgets.is_over_wage_budget()
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 40)
	tiles.add_child(UITheme.stat_tile("Board's budget (a show)", UITheme.money(budget), UITheme.GOLD))
	tiles.add_child(UITheme.stat_tile("Your wage bill (a show)", UITheme.money(bill), UITheme.RED if over else UITheme.GREEN))
	tiles.add_child(UITheme.stat_tile("Room left", UITheme.money(budget - bill), UITheme.RED if bill > budget else UITheme.TEAL))
	wage_body.add_child(tiles)
	var bar: ProgressBar = UITheme.stat_bar(100.0 * bill / maxf(float(budget), 1.0), 0.0, UITheme.RED if over else UITheme.GREEN, 0.0, 130.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wage_body.add_child(bar)
	var wage_note := UITheme.label("The wage bill is every per-show wage on the roster added up. The board resets the budget each January from its confidence in you and last year's profit; ending a month more than %d%% over it costs you the board's confidence." % int(round(Budgets.WAGE_OVER_GRACE * 100.0)), "Small")
	wage_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	wage_note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	wage_body.add_child(wage_note)
	inner.add_child(wage_card)

	var total := UITheme.label("Spending levers: %s a month in all (Standard is what your overheads always paid for; cutting saves money, spending more buys an edge). Changes are charged from the 1st." % UITheme.money(Budgets.get_monthly_total()), "Dim")
	total.autowrap_mode = TextServer.AUTOWRAP_WORD
	inner.add_child(total)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for lever in Budgets.LEVER_ORDER:
		var card: Control = _build_lever_card(lever)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
	inner.add_child(grid)


func _build_lever_card(lever: String) -> Control:
	var info: Dictionary = Budgets.LEVERS[lever]
	var card: PanelContainer = UITheme.titled_card(String(info["name"]))
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var blurb := UITheme.label(String(info["blurb"]), "Dim")
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(blurb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var pick := OptionButton.new()
	for i in range(Budgets.LEVELS.size()):
		pick.add_item("%s  -  %s a month" % [Budgets.LEVELS[i], UITheme.money(Budgets.get_cost(lever, i))])
	pick.select(Budgets.get_level(lever))
	pick.item_selected.connect(func(index: int) -> void:
		Budgets.set_level(lever, index)
		_show_tab()
	)
	row.add_child(pick)
	var level: int = Budgets.get_level(lever)
	var effect := UITheme.label(Budgets.describe_effect(lever), "H3")
	effect.add_theme_color_override("font_color", UITheme.GREEN if level > Budgets.STANDARD else (UITheme.ORANGE if level < Budgets.STANDARD else UITheme.TEXT_DIM))
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(effect)
	body.add_child(row)
	return card


# --- Investments (phase 108) ------------------------------------------------------------------------

## Two cards side by side: your own arena (build one - a size and a name, with the seats, cost, upkeep and rental shown - or, once
## built, what it costs and earns and a Sell button) and your own streaming service (launch one at a price, or run it: subscribers,
## where they are heading, revenue and costs, the price, and Close).
func _build_investments_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	for card in [_build_arena_card(), _build_streaming_card()]:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(card)
	inner.add_child(row)


func _build_arena_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Your Own Arena")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var blurb := UITheme.label("Build a home in %s: no hire fee for any show you book into it, a crowd that knows it's home, and rent from other events when you're not there." % Market.get_home_region(), "Dim")
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(blurb)
	if Investments.has_arena():
		var arena: Dictionary = GameState.finances.arena
		var tiles := HBoxContainer.new()
		tiles.add_theme_constant_override("separation", 34)
		tiles.add_child(UITheme.stat_tile(String(arena["name"]), "%s seats" % UITheme.number(int(arena["seats"])), UITheme.GOLD))
		tiles.add_child(UITheme.stat_tile("Upkeep a month", UITheme.money(Investments.get_arena_upkeep()), UITheme.ORANGE))
		tiles.add_child(UITheme.stat_tile("Rental a month", UITheme.money(Investments.get_arena_rental()), UITheme.GREEN))
		body.add_child(tiles)
		var used: int = GameState.events.filter(func(s: Show) -> bool: return s.is_completed and s.venue_name == String(arena["name"])).size()
		body.add_child(UITheme.kv("Shows held there", str(used)))
		body.add_child(UITheme.kv("Book it", "Pick it as the venue for any show in %s." % arena["region"]))
		var sell := Button.new()
		sell.text = "Sell it (%s back)" % UITheme.money(int(round(int(arena["cost"]) * Investments.ARENA_RESALE)))
		UITheme.make_danger(sell)
		sell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		sell.pressed.connect(func() -> void:
			Investments.sell_arena()
			UIManager.request_topbar_refresh()
			_show_tab()
		)
		body.add_child(sell)
		return card
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(UITheme.label("Size"))
	var size_pick := OptionButton.new()
	for size in Investments.ARENA_SIZE_ORDER:
		size_pick.add_item("%s  -  %s seats" % [size, UITheme.number(Investments.get_arena_seats(size))])
	size_pick.select(maxi(Investments.ARENA_SIZE_ORDER.find(_arena_size), 0))
	size_pick.item_selected.connect(func(index: int) -> void:
		_arena_size = Investments.ARENA_SIZE_ORDER[index]
		_show_tab()
	)
	row.add_child(size_pick)
	row.add_child(UITheme.label("Name"))
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "%s Arena" % GameState.promotion.abbreviation
	name_edit.custom_minimum_size.x = 280
	row.add_child(name_edit)
	body.add_child(row)
	var cost: int = Investments.get_arena_cost(_arena_size)
	# (Phase 119) These two cost lines must wrap: on one line, a Global promotion's bigger numbers made the cards wider than the page and pushed
	# the whole screen - tabs and all - off both edges.
	var cost_line := UITheme.label("Costs %s to build, then about %s a month in upkeep against %s a month in rent. Every show you put there saves its venue hire." % [
		UITheme.money(cost), UITheme.money(int(round(cost * Investments.ARENA_UPKEEP))), UITheme.money(int(round(cost * Investments.ARENA_RENTAL)))], "Dim")
	cost_line.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(cost_line)
	var problem: String = Investments.check_arena(_arena_size)
	var build := Button.new()
	build.text = "Build for %s" % UITheme.money(cost)
	build.disabled = problem != ""
	build.tooltip_text = problem
	build.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	build.pressed.connect(func() -> void:
		Investments.build_arena(_arena_size, name_edit.text)
		UIManager.request_topbar_refresh()
		_show_tab()
	)
	body.add_child(build)
	return card


func _build_streaming_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Your Own Streaming Service")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var blurb := UITheme.label("A subscription service of your own: the fans pay you every month. Subscribers follow the fans' confidence, how good your shows are, and the price.", "Dim")
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(blurb)
	var price_row := HBoxContainer.new()
	price_row.add_theme_constant_override("separation", 14)
	price_row.add_child(UITheme.label("Price a month"))
	var price_pick := OptionButton.new()
	var current: float = float(GameState.finances.streaming.get("price", _stream_price)) if Investments.has_streaming() else _stream_price
	for price in Investments.PRICES:
		price_pick.add_item("$%.2f  (heading for ~%s subscribers)" % [price, UITheme.number(Investments.get_subscriber_target(price))])
	price_pick.select(maxi(Investments.PRICES.find(current), 0))
	price_pick.item_selected.connect(func(index: int) -> void:
		_stream_price = Investments.PRICES[index]
		Investments.set_price(_stream_price)
		_show_tab()
	)
	price_row.add_child(price_pick)
	if Investments.has_streaming():
		var service: Dictionary = GameState.finances.streaming
		var tiles := HBoxContainer.new()
		tiles.add_theme_constant_override("separation", 34)
		tiles.add_child(UITheme.stat_tile(String(service["name"]), "%s subscribers" % UITheme.number(int(service["subscribers"])), UITheme.GOLD))
		tiles.add_child(UITheme.stat_tile("Heading for", UITheme.number(Investments.get_subscriber_target()), UITheme.TEAL))
		tiles.add_child(UITheme.stat_tile("Revenue a month", UITheme.money(Investments.get_streaming_revenue()), UITheme.GREEN))
		tiles.add_child(UITheme.stat_tile("Costs a month", UITheme.money(Investments.get_streaming_cost()), UITheme.ORANGE))
		body.add_child(tiles)
		body.add_child(price_row)
		var history: Array = service["history"]
		if history.size() >= 2:
			body.add_child(UITheme.kv("Subscribers by month", ", ".join(PackedStringArray(history.map(func(n) -> String: return UITheme.number(int(n)))))))
		var close := Button.new()
		close.text = "Close it down"
		UITheme.make_danger(close)
		close.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		close.tooltip_text = "The subscribers go, and the launch cost is gone."
		close.pressed.connect(func() -> void:
			Investments.close_streaming()
			_show_tab()
		)
		body.add_child(close)
		return card
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 14)
	name_row.add_child(UITheme.label("Name"))
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "%s Network" % GameState.promotion.abbreviation
	name_edit.custom_minimum_size.x = 280
	name_row.add_child(name_edit)
	body.add_child(name_row)
	body.add_child(price_row)
	var target: int = Investments.get_subscriber_target(_stream_price)
	var cost_line := UITheme.label("Launching costs %s. At $%.2f it should grow towards about %s subscribers (%s a month) over its first year, for about %s a month in running costs." % [
		UITheme.money(Investments.get_launch_cost()), _stream_price, UITheme.number(target), UITheme.money(int(round(target * _stream_price))),
		UITheme.money(int(Investments.STREAMING_BASE_COST.get(GameState.promotion.tier, 6000)) + int(round(target * Investments.STREAMING_COST_PER_SUB)))], "Dim")
	cost_line.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(cost_line)
	var problem: String = Investments.check_streaming()
	var launch := Button.new()
	launch.text = "Launch for %s" % UITheme.money(Investments.get_launch_cost())
	launch.disabled = problem != ""
	launch.tooltip_text = problem
	launch.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	launch.pressed.connect(func() -> void:
		Investments.launch_streaming(name_edit.text, _stream_price)
		UIManager.request_topbar_refresh()
		_show_tab()
	)
	body.add_child(launch)
	return card


# --- Merchandise (phase 107) ------------------------------------------------------------------------

## The online store: tiles, a card to launch a line (wrestler, product and batch, with the expected sales and the cost as you choose),
## and every line with its stock, last week's sales and Restock / Drop.
func _build_merch_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	var lines: Array[Dictionary] = Merch.get_lines()
	var revenue: int = 0
	for line in lines:
		revenue += int(line["revenue_total"])
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 24)
	for tile in [
		["Lines", "%d of %d" % [lines.size(), Merch.get_max_lines()], UITheme.TEXT],
		["Store sales last week", UITheme.money(Merch.get_last_week_revenue()), UITheme.GREEN],
		["Stock on the shelves", UITheme.money(Merch.get_stock_value()), UITheme.PURPLE],
		["Earned by these lines", UITheme.money(revenue), UITheme.TEAL],
	]:
		var tile_card: PanelContainer = UITheme.card()
		tile_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile_card.add_child(UITheme.stat_tile(String(tile[0]), String(tile[1]), tile[2]))
		tiles.add_child(tile_card)
	inner.add_child(tiles)
	inner.add_child(_build_new_line_card())
	inner.add_child(_build_lines_card())


func _build_new_line_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Launch a Merch Line")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	if GameState.roster.is_empty():
		body.add_child(UITheme.label("You have nobody to put on a T-shirt.", "Dim"))
		return card
	# Your roster, best sellers first.
	var ranked: Array[Wrestler] = GameState.roster.duplicate()
	ranked.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return Contracts.get_merch_appeal(a) > Contracts.get_merch_appeal(b))
	var chosen: Wrestler = ranked[0]
	for w in ranked:
		if w.wrestler_name == _merch_wrestler:
			chosen = w
	_merch_wrestler = chosen.wrestler_name
	var kinds: Array[String] = Merch.get_allowed_kinds(chosen)
	if not kinds.has(_merch_kind):
		_merch_kind = kinds[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(UITheme.label("Wrestler"))
	var who := OptionButton.new()
	for w in ranked:
		who.add_item("%s  (~%d T-shirts a week)" % [w.wrestler_name, int(round(Merch.get_weekly_demand(w, "T-Shirt")))])
	who.select(ranked.find(chosen))
	who.item_selected.connect(func(index: int) -> void:
		_merch_wrestler = ranked[index].wrestler_name
		_show_tab()
	)
	row.add_child(who)
	row.add_child(UITheme.label("Product"))
	var what := OptionButton.new()
	for kind in kinds:
		what.add_item(kind)
	what.select(kinds.find(_merch_kind))
	what.item_selected.connect(func(index: int) -> void:
		_merch_kind = kinds[index]
		_show_tab()
	)
	row.add_child(what)
	row.add_child(UITheme.label("First batch"))
	var batch := OptionButton.new()
	for weeks in Merch.BATCH_WEEKS:
		var discount: int = int(round(float(Merch.BATCH_DISCOUNT[weeks]) * 100.0))
		batch.add_item("%s of sales%s" % [UITheme.plural(weeks, "week"), (" (%d%% off)" % discount) if discount > 0 else ""])
	batch.select(maxi(Merch.BATCH_WEEKS.find(_merch_weeks), 0))
	batch.item_selected.connect(func(index: int) -> void:
		_merch_weeks = Merch.BATCH_WEEKS[index]
		_show_tab()
	)
	row.add_child(batch)
	body.add_child(row)
	var plan: Dictionary = Merch.get_batch(chosen, _merch_kind, _merch_weeks)
	var weekly: float = Merch.get_weekly_demand(chosen, _merch_kind)
	var info: Dictionary = Merch.KINDS[_merch_kind]
	body.add_child(UITheme.label("About %d a week at %s each (%s a week before royalties). The first batch: %d made for %s." % [int(round(weekly)), UITheme.money(int(info["price"])),
		UITheme.money(int(round(weekly * int(info["price"])))), int(plan["units"]), UITheme.money(int(plan["cost"]))], "Dim"))
	var problem: String = Merch.check_launch(chosen, _merch_kind, _merch_weeks)
	var launch := Button.new()
	launch.text = "Launch for %s" % UITheme.money(int(plan["cost"]))
	launch.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	launch.disabled = problem != ""
	launch.tooltip_text = problem
	launch.pressed.connect(func() -> void:
		Merch.launch(chosen, _merch_kind, _merch_weeks)
		UIManager.request_topbar_refresh()
		_show_tab()
	)
	body.add_child(launch)
	if problem != "":
		var why := UITheme.label(problem, "Small")
		why.add_theme_color_override("font_color", UITheme.ORANGE)
		body.add_child(why)
	var hint := UITheme.label("A new line sells best; after a year or so it is tired. Hot storylines and the marketing budget lift sales, and a wrestler on a merch cut takes their share. If they leave, what is left is cleared at %d%% of its cost." % int(round(Merch.CLEARANCE_VALUE * 100.0)), "Small")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	body.add_child(hint)
	return card


func _build_lines_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Your Lines")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	if Merch.get_lines().is_empty():
		body.add_child(UITheme.label("No merch lines yet.", "Dim"))
		return card
	for line in Merch.get_lines():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		var title := UITheme.label("%s  -  %s" % [line["wrestler"], line["kind"]], "H3")
		title.custom_minimum_size.x = 420
		row.add_child(title)
		var weeks_left: int = Merch.get_weeks_of_stock(line)
		var stock_text: String = "Sold out" if int(line["stock"]) == 0 else ("%d in stock%s" % [int(line["stock"]), (" (~%s)" % UITheme.plural(weeks_left, "week")) if weeks_left >= 0 else ""])
		var stock := UITheme.label(stock_text, "Dim")
		stock.custom_minimum_size.x = 260
		if int(line["stock"]) == 0 or (weeks_left >= 0 and weeks_left < 2):
			stock.add_theme_color_override("font_color", UITheme.ORANGE)
		row.add_child(stock)
		var sales := UITheme.label("%d sold last week  -  %s earned so far" % [int(line["last_week"]), UITheme.money(int(line["revenue_total"]))], "Dim")
		sales.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sales)
		var restock := Button.new()
		restock.text = "Restock (8 weeks)"
		restock.pressed.connect(func() -> void:
			Merch.restock(String(line["id"]), 8)
			UIManager.request_topbar_refresh()
			_show_tab()
		)
		row.add_child(restock)
		var drop := Button.new()
		drop.text = "Drop"
		drop.tooltip_text = "Clears what is left at %d%% of its cost." % int(round(Merch.CLEARANCE_VALUE * 100.0))
		drop.pressed.connect(func() -> void:
			Merch.discontinue(String(line["id"]))
			UIManager.request_topbar_refresh()
			_show_tab()
		)
		row.add_child(drop)
		body.add_child(row)
	return card


# --- Loans (phase 105) ------------------------------------------------------------------------------

## Credit at a glance, then: take out a loan (amount and term, with the repayment worked out as you choose), the loans you have (each
## can be paid off early), and where the promotion stands if it is in the red (Debt.get_status).
func _build_loans_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	var score: int = Debt.get_credit_score()
	var band: Dictionary = Debt.get_band(score)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 24)
	var band_color: Color = UITheme.GREEN if score >= 55 else (UITheme.YELLOW if score >= 40 else (UITheme.ORANGE if score >= 25 else UITheme.RED))
	for tile in [
		["Credit rating", "%s (%d)" % [band["name"], score], band_color],
		["Interest rate", ("%d%% a year" % int(round(float(band["rate"]) * 100.0))) if float(band["rate"]) > 0.0 else "-", UITheme.TEXT],
		["Can borrow", UITheme.money(Debt.get_borrow_limit()), UITheme.TEAL],
		["Owed", UITheme.money(Debt.get_total_owed()), UITheme.ORANGE if Debt.get_total_owed() > 0 else UITheme.TEXT_DIM],
		["Repayments a month", UITheme.money(Debt.get_monthly_repayments()), UITheme.TEXT],
	]:
		var tile_card: PanelContainer = UITheme.card()
		tile_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile_card.add_child(UITheme.stat_tile(String(tile[0]), String(tile[1]), tile[2]))
		tiles.add_child(tile_card)
	inner.add_child(tiles)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var borrow: Control = _build_borrow_card(band)
	borrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	borrow.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(borrow)
	var standing: Control = _build_debt_card()
	standing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	standing.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(standing)
	inner.add_child(row)
	inner.add_child(_build_loan_list_card())


func _build_borrow_card(band: Dictionary) -> Control:
	var card: PanelContainer = UITheme.titled_card("Take Out a Loan")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var limit: int = Debt.get_borrow_limit()
	if limit < 1000:
		var why: String = "Not even a lender of last resort will touch credit this poor. Get back in the black and keep the board happy." if String(band["name"]) == "None" else "You have borrowed all a lender will give at your credit rating."
		body.add_child(UITheme.label(why, "Dim"))
		return card
	var step: int = maxi(int(round(limit / 20.0 / 1000.0)) * 1000, 1000)
	_loan_amount = clampi(_loan_amount if _loan_amount > 0 else int(round(limit / 2.0 / step)) * step, step, limit)
	var amount_row := HBoxContainer.new()
	amount_row.add_theme_constant_override("separation", 14)
	amount_row.add_child(UITheme.label("Amount"))
	var amount := SpinBox.new()
	amount.min_value = step
	amount.max_value = limit
	amount.step = step
	amount.prefix = "$"
	amount.value = _loan_amount
	amount.custom_minimum_size.x = 240
	amount_row.add_child(amount)
	amount_row.add_child(UITheme.label("Term"))
	var term := OptionButton.new()
	for months in Debt.LOAN_TERMS:
		term.add_item(UITheme.plural(months, "month"))
	term.select(maxi(Debt.LOAN_TERMS.find(_loan_term), 0))
	amount_row.add_child(term)
	body.add_child(amount_row)
	var preview := UITheme.label("", "Dim")
	body.add_child(preview)
	var take := Button.new()
	take.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(take)
	# The repayment, the total interest and the button follow the choice as it is made.
	var refresh: Callable = func() -> void:
		_loan_amount = int(amount.value)
		_loan_term = Debt.LOAN_TERMS[term.selected]
		var payment: int = Debt.get_payment(_loan_amount, _loan_term, float(band["rate"]))
		preview.text = "%s a month for %s - %s in interest overall, from %s at %d%% a year." % [UITheme.money(payment), UITheme.plural(_loan_term, "month"),
			UITheme.money(payment * _loan_term - _loan_amount), band["lender"], int(round(float(band["rate"]) * 100.0))]
		take.text = "Borrow %s" % UITheme.money(_loan_amount)
	amount.value_changed.connect(func(_v: float) -> void: refresh.call())
	term.item_selected.connect(func(_i: int) -> void: refresh.call())
	refresh.call()
	take.pressed.connect(func() -> void:
		var problem: String = Debt.take_loan(_loan_amount, _loan_term)
		if problem != "":
			preview.text = problem
			return
		_loan_amount = 0
		UIManager.request_topbar_refresh()
		_show_tab()
	)
	var hint := UITheme.label("The cash arrives now; repayments come out on the 1st of each month. Interest counts as an expense (it lowers your taxable profit). A loan can be paid off early for a %d%% fee." % int(round(Debt.EARLY_REPAY_FEE * 100.0)), "Small")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	body.add_child(hint)
	return card


## Where the promotion stands: in the black, or how far down the road to administration it is, as a ladder of the steps.
func _build_debt_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Debt")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var status: Dictionary = Debt.get_status()
	var stage: int = int(status["stage"])
	var headline := UITheme.label(String(status["text"]), "H3")
	headline.add_theme_color_override("font_color", UITheme.GREEN if stage == 0 else (UITheme.ORANGE if stage <= 2 else UITheme.RED))
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(headline)
	var admin: int = Debt.get_admin_months()
	for step in [
		[1, "1 month-end in the red", "A warning. A negative balance costs %d%% a month in overdraft interest." % int(round(Debt.OVERDRAFT_RATE * 100.0))],
		[2, "%d month-ends" % Debt.LATE_WAGES_MONTHS, "Wages go out late: every wrestler's morale falls each month."],
		[3, "%d month-ends" % Debt.ULTIMATUM_MONTHS, "The board's ultimatum (its confidence in you drops)."],
		[4, "%d month-ends" % admin, "Administration - the promotion goes under and you are out. Also at once if a month ends more than %s in the red." % UITheme.money(Debt.get_admin_depth())],
	]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		var reached: bool = stage >= int(step[0])
		var when := UITheme.label(String(step[1]), "Small")
		when.custom_minimum_size.x = 230
		when.add_theme_color_override("font_color", UITheme.RED if reached else UITheme.TEXT_DIM)
		line.add_child(when)
		var what := UITheme.label(String(step[2]), "Small")
		what.autowrap_mode = TextServer.AUTOWRAP_WORD
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.add_theme_color_override("font_color", UITheme.TEXT if reached else UITheme.TEXT_DIM)
		line.add_child(what)
		body.add_child(line)
	body.add_child(UITheme.kv("Month-ends in the red in a row", str(GameState.finances.months_in_red)))
	return card


func _build_loan_list_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Your Loans")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	if GameState.finances.loans.is_empty():
		body.add_child(UITheme.label("No loans.", "Dim"))
		return card
	for loan in GameState.finances.loans:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 20)
		var lender := UITheme.label(String(loan["lender"]), "H3")
		lender.custom_minimum_size.x = 280
		line.add_child(lender)
		var facts := UITheme.label("%s owed of %s  -  %s a month  -  %s left  -  %d%% a year" % [UITheme.money(int(loan["owed"])), UITheme.money(int(loan["principal"])),
			UITheme.money(int(loan["payment"])), UITheme.plural(int(loan["months_left"]), "month"), int(round(float(loan["rate"]) * 100.0))], "Dim")
		facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(facts)
		var cost: int = int(loan["owed"]) + Debt.get_early_fee(loan)
		var repay := Button.new()
		repay.text = "Pay off (%s)" % UITheme.money(cost)
		repay.disabled = GameState.finances.balance < cost
		repay.tooltip_text = "Pays what is left plus a %d%% early-repayment fee." % int(round(Debt.EARLY_REPAY_FEE * 100.0))
		repay.pressed.connect(func() -> void:
			Debt.repay_loan(String(loan["id"]))
			UIManager.request_topbar_refresh()
			_show_tab()
		)
		line.add_child(repay)
		body.add_child(line)
	return card


func _build_production_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	inner.add_child(_build_production_summary())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for upgrade_id in Production.UPGRADE_ORDER:
		var card: Control = _build_upgrade_card(upgrade_id)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
	inner.add_child(grid)


func _build_production_summary() -> Control:
	var card: PanelContainer = UITheme.titled_card("Production Values")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 40)
	var score: int = Production.get_score()
	tiles.add_child(UITheme.stat_tile("Production score", "%d / %d" % [score, Production.MAX_SCORE], UITheme.GOLD))
	tiles.add_child(UITheme.stat_tile("Look", Production.get_score_word(score), UITheme.TEAL))
	tiles.add_child(UITheme.stat_tile("Upkeep per month", UITheme.money(Production.get_monthly_upkeep()), UITheme.ORANGE))
	tiles.add_child(UITheme.stat_tile("Crowd bonus", "+%.2f stars" % Production.get_crowd_bonus(_typical_show()), UITheme.GREEN))
	body.add_child(tiles)
	body.add_child(UITheme.caption("What the TV networks expect"))
	if GameState.finances.tv_deals.is_empty():
		body.add_child(UITheme.label("No TV deals: nobody is judging your production values except the crowd.", "Dim"))
	for deal in GameState.finances.tv_deals:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var name_label := UITheme.label("%s  -  %s" % [deal["network"], deal["show_name"]])
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		row.add_child(UITheme.label("Expects %d" % Production.get_required(deal), "Dim"))
		var shortfall: int = Production.get_shortfall(deal)
		if shortfall > 0:
			row.add_child(UITheme.badge("%d short: fee -%d%%" % [shortfall, int(round((1.0 - Production.get_tv_factor(deal)) * 100.0))], UITheme.RED))
		else:
			row.add_child(UITheme.badge("Standard met", UITheme.GREEN))
		body.add_child(row)
	var hint := UITheme.label("Every level adds a little crowd reaction to every match. Networks dock their fee (and lose confidence in you) when the score is below what they expect. Upgrades cost a lump sum and then upkeep every month.", "Dim")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.custom_minimum_size = Vector2(700, 0)
	body.add_child(hint)
	return card


## A stand-in TV show, for showing the crowd bonus at a typical show.
func _typical_show() -> Show:
	var show := Show.new()
	show.show_type = "TV Show"
	return show


func _build_upgrade_card(upgrade_id: String) -> Control:
	var info: Dictionary = Production.UPGRADES[upgrade_id]
	var level: int = Production.get_level(upgrade_id)
	var card: PanelContainer = UITheme.titled_card(String(info["name"]))
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	# pip_meter lights level + 1 pills (it is built for the 0-4 tiers), so pass one less: level 0 lights none.
	top.add_child(UITheme.pip_meter(level - 1, UITheme.GOLD, Production.MAX_LEVEL))
	top.add_child(UITheme.label("Level %d of %d" % [level, Production.MAX_LEVEL], "Dim"))
	body.add_child(top)
	var blurb := UITheme.label(String(info["blurb"]), "Small")
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	blurb.custom_minimum_size = Vector2(380, 0)
	body.add_child(blurb)
	body.add_child(UITheme.kv("Now", String(info["levels"][level - 1]) if level > 0 else "Nothing", UITheme.TEXT if level > 0 else UITheme.TEXT_MUTED))
	body.add_child(UITheme.kv("Upkeep", "%s a month" % UITheme.money(Production.get_upkeep(upgrade_id, level))))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	if level < Production.MAX_LEVEL:
		var next_cost: int = Production.get_setup_cost(upgrade_id, level + 1)
		body.add_child(UITheme.kv("Next level", "%s" % info["levels"][level]))
		body.add_child(UITheme.kv("Cost", "%s now, then %s a month" % [UITheme.money(next_cost), UITheme.money(Production.get_upkeep(upgrade_id, level + 1))]))
		var problem: String = Production.check_can_upgrade(upgrade_id)
		var up := Button.new()
		up.text = "Upgrade"
		UITheme.make_primary(up)
		up.disabled = problem != ""
		up.tooltip_text = problem
		up.pressed.connect(_on_upgrade_pressed.bind(upgrade_id))
		buttons.add_child(up)
	if level > 0:
		var down := Button.new()
		down.text = "Scale back"
		down.tooltip_text = "Drop a level to save the upkeep. There is no refund."
		down.pressed.connect(_on_scale_back_pressed.bind(upgrade_id))
		buttons.add_child(down)
	body.add_child(buttons)
	return card


func _on_upgrade_pressed(upgrade_id: String) -> void:
	var problem: String = Production.upgrade(upgrade_id)
	if problem != "":
		UIManager.show_toast(problem, true)
	else:
		UIManager.show_toast("%s upgraded" % Production.UPGRADES[upgrade_id]["name"])
	_build_finances()


func _on_scale_back_pressed(upgrade_id: String) -> void:
	Production.scale_back(upgrade_id)
	_build_finances()


## Every stored show report in a table (newest first).
func _build_shows_tab() -> void:
	var card: PanelContainer = UITheme.titled_card("Recent Shows")
	UITheme.fill(card)
	var body: VBoxContainer = UITheme.card_body(card)
	UITheme.fill(body)
	var reports: Array[Dictionary] = GameState.finances.show_reports
	if reports.is_empty():
		body.add_child(UITheme.label("No shows run yet. Each show's attendance and profit will appear here.", "Dim"))
		_body.add_child(card)
		return
	var tree: Tree = _make_table(["Show", "Type", "Date", "Attendance", "Profit"], [420, 170, 220, 190, 200])
	var root: TreeItem = tree.create_item()
	var row: int = 0
	for i in range(reports.size() - 1, -1, -1):
		var report: Dictionary = reports[i]
		var item: TreeItem = tree.create_item(root)
		item.set_text(0, report["name"])
		item.set_custom_font(0, UITheme.heading_font())
		item.set_text(1, report["type"])
		item.set_custom_color(1, UITheme.TEXT_DIM)
		item.set_text(2, report["date"])
		item.set_custom_color(2, UITheme.TEXT_DIM)
		item.set_text(3, UITheme.number(int(report["attendance"])))
		var profit: int = int(report["profit"])
		item.set_text(4, ("+" if profit >= 0 else "") + UITheme.money(profit))
		item.set_custom_color(4, UITheme.GREEN if profit >= 0 else UITheme.RED)
		item.set_custom_font(4, UITheme.heading_font())
		_stripe(item, row, 5)
		row += 1
	body.add_child(tree)
	_body.add_child(card)


## The latest transactions in a table (newest first).
func _build_ledger_tab() -> void:
	var card: PanelContainer = UITheme.titled_card("Recent Transactions")
	UITheme.fill(card)
	var body: VBoxContainer = UITheme.card_body(card)
	UITheme.fill(body)
	var ledger: Array[Dictionary] = GameState.finances.ledger
	if ledger.is_empty():
		body.add_child(UITheme.label("No transactions yet.", "Dim"))
		_body.add_child(card)
		return
	var tree: Tree = _make_table(["Date", "Category", "Description", "Amount"], [220, 190, 700, 200])
	var root: TreeItem = tree.create_item()
	var row: int = 0
	for i in range(ledger.size() - 1, -1, -1):
		var entry: Dictionary = ledger[i]
		var amount: int = int(entry["amount"])
		var item: TreeItem = tree.create_item(root)
		item.set_text(0, entry["date"])
		item.set_custom_color(0, UITheme.TEXT_DIM)
		item.set_text(1, entry["category"])
		item.set_custom_color(1, CATEGORY_COLORS.get(entry["category"], UITheme.TEXT_DIM))
		item.set_text(2, entry["description"])
		item.set_text(3, ("+" if amount >= 0 else "") + UITheme.money(amount))
		item.set_custom_color(3, UITheme.GREEN if amount >= 0 else UITheme.RED)
		item.set_custom_font(3, UITheme.heading_font())
		_stripe(item, row, 4)
		row += 1
	body.add_child(tree)
	_body.add_child(card)


## A Tree table that fills the space it is given and scrolls inside itself.
func _make_table(columns: Array[String], widths: Array[int]) -> Tree:
	var tree := Tree.new()
	tree.columns = columns.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	for i in range(columns.size()):
		tree.set_column_title(i, columns[i])
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_custom_minimum_width(i, widths[i])
		tree.set_column_expand(i, false)
	tree.set_column_expand(columns.size() - 1, true)
	tree.custom_minimum_size = Vector2(0, 160)
	UITheme.fill(tree)
	return tree


func _stripe(item: TreeItem, index: int, column_count: int) -> void:
	var color: Color = UITheme.BG_CARD if index % 2 == 0 else UITheme.BG_ROW_STRIPE
	for col in range(column_count):
		item.set_custom_bg_color(col, color)


# --- The headline numbers -------------------------------------------------------------

func _build_summary_tiles() -> Control:
	var balance: int = GameState.finances.balance
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)

	var tiles: Array = []
	tiles.append(["Cash", UITheme.money(balance), UITheme.GREEN if balance >= 0 else UITheme.RED])
	if Finances.has_month_history():
		var last_net: int = Finances.get_last_month_net()
		tiles.append(["Last month", ("+" if last_net >= 0 else "") + UITheme.money(last_net), UITheme.GREEN if last_net >= 0 else UITheme.RED])
	else:
		tiles.append(["Last month", "-", UITheme.TEXT_DIM])
	tiles.append(["Income this month", UITheme.money(Finances.get_income_this_month()), UITheme.TEAL])
	tiles.append(["Spending this month", UITheme.money(Finances.get_expenses_this_month()), UITheme.ORANGE])

	for tile in tiles:
		var card: PanelContainer = UITheme.card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(UITheme.stat_tile(tile[0], tile[1], tile[2]))
		row.add_child(card)
	return row


# --- Chart and outlook -------------------------------------------------------------------

func _build_chart_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Monthly Profit and Loss")
	var body: VBoxContainer = UITheme.card_body(card)

	var values: Array[int] = []
	var labels: Array[String] = []
	for month in GameState.finances.months:
		values.append(int(month["net"]))
		labels.append(String(month["label"]))

	var chart := FinanceChart.new()
	chart.custom_minimum_size = Vector2(0, 240)
	UITheme.fill(chart)
	chart.set_data(values, labels)
	body.add_child(chart)
	return card


## What the promotion costs to keep alive, and how long the cash would last if
## you stopped putting on shows.
func _build_outlook_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Cash Outlook")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)

	var fixed_costs: int = Finances.get_monthly_fixed_costs()
	var guaranteed: int = Finances.get_monthly_guaranteed_income()
	var overheads: int = Finances.get_monthly_overheads()

	body.add_child(UITheme.kv("Weekly wrestler retainers", UITheme.money(Finances.get_weekly_payroll())))
	body.add_child(UITheme.kv("Monthly overheads", UITheme.money(overheads)))
	# (Phase 106) The budget levers were part of the overheads; they are shown on their own now.
	body.add_child(UITheme.kv("Budgets per month", UITheme.money(Budgets.get_monthly_total())))
	body.add_child(UITheme.kv("Staff salaries per month", UITheme.money(Staff.get_monthly_payroll())))
	# (Phase 105) Loans are a fixed cost too.
	if Debt.get_monthly_repayments() > 0:
		body.add_child(UITheme.kv("Loan repayments per month", UITheme.money(Debt.get_monthly_repayments())))
	body.add_child(UITheme.kv("Fixed costs per month", UITheme.money(fixed_costs), UITheme.ORANGE))
	body.add_child(UITheme.kv("Sponsor income per month", UITheme.money(guaranteed), UITheme.GREEN))

	var shortfall: int = fixed_costs - guaranteed
	var verdict: Label
	if shortfall <= 0:
		verdict = UITheme.label("Sponsors cover your fixed costs - every show is profit.", "Dim")
	else:
		verdict = UITheme.label(
			"Without any shows you lose %s a month. " % UITheme.money(shortfall)
			+ ("Cash would run out in about %d months." % maxi(int(GameState.finances.balance / float(shortfall)), 0) if GameState.finances.balance > 0 else "You are already out of cash."),
			"Dim"
		)
	verdict.autowrap_mode = TextServer.AUTOWRAP_WORD
	verdict.custom_minimum_size = Vector2(380, 0)
	body.add_child(verdict)
	return card


# --- Where the money goes ------------------------------------------------------------

## One row per category: name, a bar sized against the biggest category, and
## the amount. Categories with nothing yet this month are skipped.
func _build_category_card(title: String, amounts: Dictionary, order: Array[String]) -> Control:
	var card: PanelContainer = UITheme.titled_card(title)
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)

	var biggest: int = 1
	for category in order:
		biggest = maxi(biggest, int(amounts.get(category, 0)))

	var any_rows: bool = false
	for category in order:
		var amount: int = int(amounts.get(category, 0))
		if amount <= 0:
			continue
		any_rows = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)

		var name_label := UITheme.label(category)
		name_label.custom_minimum_size.x = 150
		row.add_child(name_label)

		var bar: ProgressBar = UITheme.stat_bar(amount, 100, CATEGORY_COLORS.get(category, UITheme.TEXT_DIM), 0.0, biggest)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(bar)

		var amount_label := UITheme.label(UITheme.money(amount), "H3")
		amount_label.custom_minimum_size.x = 150
		amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(amount_label)
		body.add_child(row)

	if not any_rows:
		body.add_child(UITheme.label("Nothing yet this month.", "Dim"))
	return card


# --- Deals ---------------------------------------------------------------------------------

func _build_tv_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("TV Deals")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 14)
	var deals: Array[Dictionary] = GameState.finances.tv_deals
	var slots: int = Finances.get_tv_slots()

	# A promotion too small for TV runs Web Shows (and weekly House Shows) instead.
	if slots == 0:
		body.add_child(UITheme.label("No TV for a promotion this size", "H2"))
		var small_note := UITheme.label(
			"Networks won't touch an Independent promotion. Run Web Shows - streamed from a small venue - and weekly House Shows to build a following; a bigger promotion can sign TV deals.", "Dim"
		)
		small_note.autowrap_mode = TextServer.AUTOWRAP_WORD
		small_note.custom_minimum_size = Vector2(480, 0)
		body.add_child(small_note)
		return card

	body.add_child(UITheme.label("%d of %d TV slots filled" % [deals.size(), slots], "Dim"))
	for deal in deals:
		var deal_card: PanelContainer = UITheme.card("CardAlt")
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 8)
		deal_card.add_child(column)
		column.add_child(UITheme.label(deal["show_name"], "H3"))
		column.add_child(UITheme.label("%s  -  %s" % [deal["network"], Finances.get_deal_day_text(deal)], "Dim"))
		# (Phase 76) Its time slot.
		var slot_badge: PanelContainer = UITheme.badge(Finances.get_slot(deal), UITheme.slot_color(Finances.get_slot(deal)))
		slot_badge.tooltip_text = String(Finances.get_slot_info(deal)["blurb"])
		# (Phase 116) The network's content standard and whether it must go out live, beside the slot.
		var badges := HBoxContainer.new()
		badges.add_theme_constant_override("separation", 8)
		badges.add_child(slot_badge)
		badges.add_child(_content_badge(Finances.get_deal_content(deal)))
		if Finances.is_live_only(deal):
			var live: PanelContainer = UITheme.badge("Live only", UITheme.RED)
			live.tooltip_text = "%s won't take a taped episode." % deal["network"]
			badges.add_child(live)
		column.add_child(badges)
		var tiles := HBoxContainer.new()
		tiles.add_theme_constant_override("separation", 36)
		tiles.add_child(UITheme.stat_tile("Per episode", UITheme.money(int(deal["fee_per_episode"])), UITheme.GREEN))
		var missed: int = int(deal.get("missed", 0))
		tiles.add_child(UITheme.stat_tile("Delivered / missed", "%d / %d" % [int(deal.get("delivered", 0)), missed], UITheme.GREEN if missed == 0 else UITheme.YELLOW))
		tiles.add_child(UITheme.stat_tile("Production expected", "%d (you: %d)" % [Production.get_required(deal), Production.get_score()], UITheme.GREEN if Production.get_shortfall(deal) == 0 else UITheme.RED))
		tiles.add_child(UITheme.stat_tile("Ends in", UITheme.plural(int(deal["months_remaining"]), "month"), UITheme.TEXT_DIM))
		column.add_child(tiles)
		# (Phase 116) Skip the next episode with the network's blessing.
		var preempt := Button.new()
		preempt.text = "Pre-empt the next episode"
		var preempt_problem: String = Finances.check_preempt(deal)
		preempt.disabled = preempt_problem != ""
		preempt.tooltip_text = preempt_problem if preempt_problem != "" else "The network gives up the night: the episode comes off the calendar and nothing is docked (a little TV confidence is lost). Once every %d days." % Finances.PREEMPT_COOLDOWN_DAYS
		preempt.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		preempt.pressed.connect(func() -> void:
			Finances.preempt_next_episode(deal)
			_show_tab()
		)
		column.add_child(preempt)
		body.add_child(deal_card)

	var requirement := UITheme.label(
		"Each deal is a weekly show on its own night. The network pays per episode and docks half the fee for every episode it doesn't get.", "Dim"
	)
	requirement.autowrap_mode = TextServer.AUTOWRAP_WORD
	requirement.custom_minimum_size = Vector2(480, 0)
	body.add_child(requirement)

	if Finances.has_free_tv_slot():
		var find_button := Button.new()
		find_button.text = "Find a TV Deal"
		UITheme.make_primary(find_button)
		find_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		find_button.pressed.connect(_open_tv_offers_popup)
		body.add_child(find_button)
	else:
		body.add_child(UITheme.label("Every TV slot is taken - a bigger promotion could carry more.", "Small"))
	return card

## (Phase 116) A network's content standard as a badge, with what it means.
func _content_badge(content: String) -> Control:
	var color: Color = UITheme.TEAL if content == "Family" else (UITheme.PURPLE if content == "Edgy" else UITheme.TEXT_DIM)
	var badge: PanelContainer = UITheme.badge("%s network" % content, color)
	match content:
		"Family":
			badge.tooltip_text = "Fines you %d%% of the episode fee for every Bra & Panties or hardcore match on its show." % int(round(Finances.FAMILY_FINE * 100.0))
		"Edgy":
			badge.tooltip_text = "Pays %d%% more for every hardcore match on its show (up to %d%%)." % [int(round(Finances.EDGY_BONUS * 100.0)), int(round(Finances.EDGY_BONUS_MAX * 100.0))]
		_:
			badge.tooltip_text = "Doesn't mind what you put on."
	return badge


func _build_sponsors_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Sponsors")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)

	var deals: Array[Dictionary] = GameState.finances.sponsor_deals
	var slots: int = Finances.get_sponsor_slots()
	body.add_child(UITheme.label("%d of %d sponsor slots filled" % [deals.size(), slots], "Dim"))

	for deal in deals:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var name_label := UITheme.label(deal["name"], "H3")
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		# (Phase 87) The deal's clauses.
		if bool(deal.get("clean_content", false)):
			var clean_badge: Control = UITheme.badge("Clean content", UITheme.YELLOW)
			clean_badge.tooltip_text = "Every Bra & Panties or hardcore match on a show costs a fine of %d%% of this sponsor's monthly fee." % int(round(Finances.CLEAN_BREACH_FINE * 100.0))
			row.add_child(clean_badge)
		if String(deal.get("activation", "")) != "":
			var activation_badge: Control = UITheme.badge("Presents %s" % deal["activation"], UITheme.BLUE)
			activation_badge.tooltip_text = "Pays %s for every %s you run." % [UITheme.money(Finances.get_activation_show_fee(deal)), deal["activation"]]
			row.add_child(activation_badge)
		var fee_label := UITheme.label("%s / month" % UITheme.money(int(deal["monthly_fee"])))
		fee_label.add_theme_color_override("font_color", UITheme.GREEN)
		row.add_child(fee_label)
		var months_label := UITheme.label("%s left" % UITheme.plural(int(deal["months_remaining"]), "month"), "Dim")
		months_label.custom_minimum_size.x = 130
		months_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(months_label)
		body.add_child(row)

	if deals.size() < slots:
		var find_button := Button.new()
		find_button.text = "Find Sponsors"
		UITheme.make_primary(find_button)
		find_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		find_button.pressed.connect(_open_sponsor_offers_popup)
		body.add_child(find_button)
	else:
		body.add_child(UITheme.label("Every slot is taken - a bigger promotion could carry more sponsors.", "Small"))
	return card


# --- Recent activity -------------------------------------------------------------------------

func _build_news_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Deal News")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)

	var notices: Array[Dictionary] = GameState.finances.notices
	if notices.is_empty():
		var empty := UITheme.label("Nothing to report. Sponsors and the TV network will update you here.", "Dim")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD
		empty.custom_minimum_size = Vector2(320, 0)
		body.add_child(empty)
		return card

	for i in range(notices.size() - 1, maxi(notices.size() - 7, -1), -1):
		var notice: Dictionary = notices[i]
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 0)
		var text := UITheme.label(notice["text"])
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		text.custom_minimum_size = Vector2(320, 0)
		text.add_theme_color_override("font_color", UITheme.GREEN if notice["good"] else UITheme.ORANGE)
		column.add_child(text)
		column.add_child(UITheme.label(notice["date"], "Small"))
		body.add_child(column)
	return card


# --- Finding deals -----------------------------------------------------------------------------

func _open_tv_offers_popup() -> void:
	_open_offers_popup("TV Deal Offers", "Networks interested in broadcasting your shows.", Finances.generate_tv_offers(), true)


func _open_sponsor_offers_popup() -> void:
	_open_offers_popup("Sponsor Offers", "Brands interested in backing your promotion.", Finances.generate_sponsor_offers(), false)


## A popup listing three offers, each with an Accept button. `is_tv` picks
## which kind of deal an offer is (they have different fields).
func _open_offers_popup(title: String, subtitle: String, offers: Array[Dictionary], is_tv: bool) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.custom_minimum_size = Vector2(640, 0)
	popup.add_child(vbox)

	vbox.add_child(UITheme.label(title, "H2"))
	vbox.add_child(UITheme.label(subtitle, "Dim"))

	for offer in offers:
		var card: PanelContainer = UITheme.card("CardAlt")
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", 2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if is_tv:
			info.add_child(UITheme.label("%s - %s" % [offer["show_name"], offer["network"]], "H3"))
			var fee_line := UITheme.label("%s per episode" % UITheme.money(int(offer["fee_per_episode"])))
			fee_line.add_theme_color_override("font_color", UITheme.GREEN)
			info.add_child(fee_line)
			info.add_child(UITheme.label(
				# (Phase 90) ...and how long each episode runs.
				"A %s show every %s  -  %s" % ["%d-minute" % Finances.get_deal_runtime(offer) if Finances.get_deal_runtime(offer) > 0 else "weekly", GameState.WEEKDAY_NAMES[int(offer["weekday"])], UITheme.plural(int(offer["months_remaining"]), "month")], "Small"
			))
			# (Phase 76) The time slot it would air in.
			var slot_line := UITheme.label(Finances.get_slot(offer), "Small")
			slot_line.add_theme_color_override("font_color", UITheme.slot_color(Finances.get_slot(offer)))
			slot_line.tooltip_text = String(Finances.get_slot_info(offer)["blurb"])
			slot_line.mouse_filter = Control.MOUSE_FILTER_PASS
			info.add_child(slot_line)
			# (Phase 116) Its content standard, whether it must be live, and a night freed from a rival.
			var terms := HBoxContainer.new()
			terms.add_theme_constant_override("separation", 8)
			terms.add_child(_content_badge(Finances.get_deal_content(offer)))
			if Finances.is_live_only(offer):
				terms.add_child(UITheme.badge("Live only", UITheme.RED))
			if String(offer.get("vacated_from", "")) != "":
				terms.add_child(UITheme.badge("Freed up by %s" % offer["vacated_from"], UITheme.GOLD))
			info.add_child(terms)
		else:
			info.add_child(UITheme.label(offer["name"], "H3"))
			var fee_line := UITheme.label("%s a month" % UITheme.money(int(offer["monthly_fee"])))
			fee_line.add_theme_color_override("font_color", UITheme.GREEN)
			info.add_child(fee_line)
			info.add_child(UITheme.label(
				"%s  -  %s in total" % [UITheme.plural(int(offer["months_remaining"]), "month"), UITheme.money(int(offer["monthly_fee"]) * int(offer["months_remaining"]))], "Small"
			))
		row.add_child(info)

		var accept_button := Button.new()
		accept_button.text = "Negotiate..."
		UITheme.make_primary(accept_button)
		accept_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		# .bind(...) gives each button its own fixed copy of its offer (a plain
		# closure in a loop would make every button sign the LAST offer).
		# (Phase 76) A TV deal is negotiated (TvNegotiationPopup) rather than simply accepted.
		# (Phase 87) So is a sponsorship (SponsorNegotiationPopup).
		if is_tv:
			accept_button.pressed.connect(_negotiate_tv_offer.bind(offer, popup))
		else:
			accept_button.pressed.connect(_negotiate_sponsor_offer.bind(offer, popup))
		row.add_child(accept_button)
		vbox.add_child(card)

	var close_button := Button.new()
	close_button.text = "Not now"
	close_button.pressed.connect(func():
		popup.hide()
		popup.queue_free()
	)
	vbox.add_child(close_button)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)


## (Phase 76) Opens the negotiation for a TV offer (the offers list closes); the page refreshes once a deal is signed.
func _negotiate_tv_offer(offer: Dictionary, popup: PopupPanel) -> void:
	popup.hide()
	popup.queue_free()
	var negotiation := TvNegotiationPopup.new()
	add_child(negotiation)
	negotiation.signed.connect(func(_terms): _build_finances())
	negotiation.open(offer)


## (Phase 87) Opens the negotiation for a sponsor offer, the same way.
func _negotiate_sponsor_offer(offer: Dictionary, popup: PopupPanel) -> void:
	popup.hide()
	popup.queue_free()
	var negotiation := SponsorNegotiationPopup.new()
	add_child(negotiation)
	negotiation.signed.connect(func(_terms): _build_finances())
	negotiation.open(offer)
