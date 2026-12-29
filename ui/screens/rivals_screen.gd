extends Control

## Attach to RivalsScreen root. The rest of the wrestling world: the rival promotions (simulation/rivals.gd), the weekly TV
## ratings (ratings.gd) and the fight for talent (bidding.gd). A tabbed screen (fixed header and tab bar, only the body changes):
##   Ratings      - your rating this week and where it ranks, a line chart of the last 12 weeks, and the battles with rivals
##                  who air on the same night as your shows
##   Promotions   - a full-width table of you and every rival (tier, home, fan base, show quality, momentum, roster, top star, weekly
##                  show and night, record against you). (Phase 103) A click highlights a row; a double-click, or "Open Profile", opens
##                  that promotion's profile page (promotion_detail_screen - its roster, belts, shows and business; the old "Inside X"
##                  card beside the table moved there)
##   Around the Business - (phase 103, was a box under the table) everything that has happened to the rivals, newest first
##   Talent War   - your wrestlers who are being courted, rival wrestlers you could approach (phase 53: "Approach Worker" opens the
##                  contract popup in poaching mode - Bidding.lodge_offer), deals running out, and free agents with a rival bid on them

const TABS: Array[String] = ["Ratings", "Promotions", "Around the Business", "Talent War"]
const WEEKS_SHOWN: int = 12
const PROFILE_PATH: String = "res://ui/screens/promotion_detail_screen.tscn"
const NEWS_SHOWN: int = 200

@onready var page: VBoxContainer = $Page

var _tab: String = TABS[0]
var _body: VBoxContainer = null
## (Phase 103) The Promotions table's selected rival (by name) - kept so the highlight survives a rebuild.
var _selected_rival: String = ""


func _ready() -> void:
	page.add_theme_constant_override("separation", 16)
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	_build()


func _build() -> void:
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	if GameState.promotion == null:
		page.add_child(UITheme.label("No game in progress.", "Dim"))
		return
	var active: int = Rivals.get_active().size()
	# (Phase 66) No in-page header: the summary is the top bar's context.
	UIManager.set_context("Rivals", "%s in the business  -  %s" % [UITheme.plural(active, "rival promotion"), _rank_text()])
	# Folder tabs (UITheme.folder_tabs): the tabs joined to one panel whose inside is the tab body.
	var folder: Dictionary = UITheme.folder_tabs(TABS, _tab, _on_tab_chosen)
	page.add_child(folder["root"])
	_body = folder["body"]
	_show_tab()


func _rank_text() -> String:
	var rank: int = Ratings.get_rank(GameState.promotion.promotion_name)
	if rank == 0:
		return "no TV rating yet"
	return "#%d in last week's ratings" % rank


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_show_tab()


func _show_tab() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	match _tab:
		"Ratings":
			_build_ratings_tab()
		"Promotions":
			_build_promotions_tab()
		"Around the Business":
			_build_news_tab()
		"Talent War":
			_build_war_tab()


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


func _short_date(text: String) -> String:
	var parts: PackedStringArray = text.split(" ")
	return "%s %s" % [parts[0], parts[1].substr(0, 3)] if parts.size() >= 2 else text


# --- Ratings -----------------------------------------------------------------------------------------

func _build_ratings_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	var promotion_name: String = GameState.promotion.promotion_name
	var latest: Dictionary = Ratings.get_latest()

	# The headline tiles.
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 24)
	var mine: float = float(latest["ratings"].get(promotion_name, -1.0)) if not latest.is_empty() else -1.0
	var rank: int = Ratings.get_rank(promotion_name)
	var total_rated: int = latest["ratings"].size() if not latest.is_empty() else 0
	var best_name: String = ""
	var best_value: float = -1.0
	if not latest.is_empty():
		for name in latest["ratings"]:
			if name != promotion_name and float(latest["ratings"][name]) > best_value:
				best_value = float(latest["ratings"][name])
				best_name = name
	var won: int = 0
	var lost: int = 0
	for entry in GameState.ratings_history.slice(maxi(GameState.ratings_history.size() - WEEKS_SHOWN, 0)):
		for battle in entry["battles"]:
			if battle["result"] == "won":
				won += 1
			elif battle["result"] == "lost":
				lost += 1
	for tile in [
		["Your rating", "%.2f" % mine if mine >= 0.0 else "-", UITheme.GOLD_LIGHT if mine >= 0.0 else UITheme.TEXT_MUTED],
		["Rank", "%d of %d" % [rank, total_rated] if rank > 0 else "-", UITheme.GREEN if rank == 1 else (UITheme.TEXT if rank > 0 else UITheme.TEXT_MUTED)],
		["Best rival", "%s  %.2f" % [best_name, best_value] if best_name != "" else "-", UITheme.ORANGE if best_name != "" else UITheme.TEXT_MUTED],
		["Battles (12 weeks)", "%d won / %d lost" % [won, lost], UITheme.GREEN if won >= lost else UITheme.ORANGE],
	]:
		var card: PanelContainer = UITheme.card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(UITheme.stat_tile(tile[0], tile[1], tile[2]))
		tiles.add_child(card)
	inner.add_child(tiles)

	if GameState.finances.tv_deals.is_empty():
		var note := UITheme.label("You have no TV deal, so you are not in the ratings. The rivals still are: a TV deal (Finances, Deals tab) puts your show up against theirs.", "Dim")
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		inner.add_child(note)

	# The chart.
	var chart_card: PanelContainer = UITheme.titled_card("Weekly Ratings")
	var chart_body: VBoxContainer = UITheme.card_body(chart_card)
	var series: Dictionary = {}
	var colors: Dictionary = {}
	series[promotion_name] = Ratings.get_series(promotion_name, WEEKS_SHOWN)
	colors[promotion_name] = UITheme.GOLD_LIGHT
	var legend := HFlowContainer.new()
	legend.add_theme_constant_override("h_separation", 18)
	legend.add_child(UITheme.badge(promotion_name, UITheme.GOLD_LIGHT))
	for rival in Rivals.get_active():
		series[rival.rival_name] = Ratings.get_series(rival.rival_name, WEEKS_SHOWN)
		colors[rival.rival_name] = rival.color
		legend.add_child(UITheme.badge(rival.rival_name, UITheme.readable(rival.color)))
	chart_body.add_child(legend)
	var labels: Array[String] = []
	for entry in GameState.ratings_history.slice(maxi(GameState.ratings_history.size() - WEEKS_SHOWN, 0)):
		labels.append(_short_date(String(entry["date"])))
	var chart := RatingsChart.new()
	chart.custom_minimum_size = Vector2(0, 300)
	chart.set_data(series, colors, labels, promotion_name)
	chart_body.add_child(chart)
	inner.add_child(chart_card)

	# The battles of the latest week.
	var battle_card: PanelContainer = UITheme.titled_card("Last Week's Battles")
	var battle_body: VBoxContainer = UITheme.card_body(battle_card)
	battle_body.add_theme_constant_override("separation", 8)
	var battles: Array = latest["battles"] if not latest.is_empty() else []
	if battles.is_empty():
		var hint := UITheme.label("No battles. A battle happens when a rival's show airs on the same night as one of your TV Shows: win it and the network is pleased, lose it and it is not. Battles are judged against what each promotion's size should earn, so a small promotion isn't doomed against a giant.", "Dim")
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		hint.custom_minimum_size = Vector2(760, 0)
		battle_body.add_child(hint)
	for battle in battles:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var night := UITheme.label(GameState.WEEKDAY_NAMES[int(battle["night"])], "Dim")
		night.custom_minimum_size.x = 120
		row.add_child(night)
		var edge: int = int(round((float(battle.get("index", 1.0)) - 1.0) * 100.0))
		var versus := UITheme.label("%s  %.2f   vs   %s  %.2f     (%+d%% for its size)" % [battle["show"], float(battle["you"]), battle["rival"], float(battle["theirs"]), edge])
		versus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(versus)
		var result: String = String(battle["result"])
		row.add_child(UITheme.badge(result, UITheme.GREEN if result == "won" else (UITheme.RED if result == "lost" else UITheme.TEXT_DIM)))
		battle_body.add_child(row)
	inner.add_child(battle_card)


# --- Promotions -------------------------------------------------------------------------------------

## (Phase 103) One full-width table that scrolls inside itself - nothing else on the tab. A click highlights the row (repainted by hand: a
## striped row's custom background hides the Tree's own selection - see the Brands roster); a double-click or "Open Profile" opens it.
func _build_promotions_tab() -> void:
	var card: PanelContainer = UITheme.titled_card("Promotions")
	var body: VBoxContainer = UITheme.card_body(card)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	var hint := UITheme.label("Click a promotion to pick it out; double-click, or Open Profile, for its roster, championships, shows and business.", "Small")
	hint.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions.add_child(hint)
	var open := Button.new()
	open.text = "Open Profile"
	UITheme.make_primary(open)
	open.disabled = Rivals.find(_selected_rival) == null
	open.pressed.connect(func(): _open_profile(_selected_rival))
	actions.add_child(open)
	body.add_child(actions)
	var tree := Tree.new()
	var titles: Array[String] = ["Promotion", "Tier", "Home", "Fan Base", "Show Quality", "Momentum", "Roster", "Top Star", "Weekly Show", "Vs You"]
	var widths: Array[int] = [380, 130, 260, 170, 170, 130, 100, 260, 360, 120]
	tree.columns = titles.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	for i in range(titles.size()):
		tree.set_column_title(i, titles[i])
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_custom_minimum_width(i, widths[i])
		tree.set_column_expand(i, false)
	tree.set_column_expand(titles.size() - 1, true)
	var root: TreeItem = tree.create_item()

	# You first.
	var mine: TreeItem = tree.create_item(root)
	mine.set_text(0, GameState.promotion.promotion_name)
	mine.set_custom_color(0, UITheme.GOLD_LIGHT)
	mine.set_custom_font(0, UITheme.heading_font())
	mine.set_text(1, GameState.promotion.tier)
	mine.set_text(2, Market.get_home_region())
	mine.set_text(3, GameState.get_reputation_tier(int(GameState.boardroom.confidence["fans"])))
	mine.set_text(4, "-")
	mine.set_text(5, "-")
	mine.set_text(6, str(GameState.roster.size()))
	var stars: Array[Wrestler] = GameState.roster.duplicate()
	stars.sort_custom(func(a: Wrestler, b: Wrestler): return a.popularity > b.popularity)
	mine.set_text(7, stars[0].wrestler_name if not stars.is_empty() else "-")
	var my_show: String = "-"
	if not GameState.finances.tv_deals.is_empty():
		var deal: Dictionary = GameState.finances.tv_deals[0]
		my_show = "%s, %s" % [String(deal["show_name"]), GameState.WEEKDAY_NAMES[int(deal["weekday"])].substr(0, 3)]
	mine.set_text(8, my_show)
	mine.set_text(9, "-")
	for col in range(titles.size()):
		mine.set_custom_bg_color(col, UITheme.BG_ROW_OWN)

	var rivals: Array[Rival] = []
	for rival in GameState.rivals:
		if not rival.folded:
			rivals.append(rival)
	rivals.sort_custom(func(a: Rival, b: Rival): return a.fan_base > b.fan_base)
	var items: Array[TreeItem] = []
	for rival in rivals:
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, rival.rival_name)
		item.set_text(0, rival.rival_name)
		item.set_custom_color(0, UITheme.readable(rival.color))
		item.set_custom_font(0, UITheme.heading_font())
		item.set_text(1, rival.tier)
		item.set_custom_color(1, UITheme.TEXT_DIM)
		item.set_text(2, rival.home_region)
		item.set_custom_color(2, UITheme.TEXT_DIM)
		item.set_text(3, GameState.get_reputation_tier(int(rival.fan_base)))
		item.set_custom_color(3, UITheme.tier_color(GameState.get_tier_index(int(rival.fan_base))))
		item.set_text(4, GameState.get_reputation_tier(int(rival.quality)))
		item.set_custom_color(4, UITheme.tier_color(GameState.get_tier_index(int(rival.quality))))
		var trend: String = Rivals.get_trend_word(rival)
		item.set_text(5, trend)
		item.set_custom_color(5, UITheme.GREEN if trend == "Rising" else (UITheme.RED if trend == "Falling" else UITheme.TEXT_DIM))
		item.set_text(6, str(Rivals.get_roster(rival).size()))
		var top: Array[Wrestler] = Rivals.get_top_stars(rival, 1)
		item.set_text(7, top[0].wrestler_name if not top.is_empty() else "-")
		# (Phase 104) Its main show, and how many more it runs; the tooltip lists them all.
		var tv_shows: Array[Dictionary] = Rivals.get_tv_shows(rival)
		item.set_text(8, "%s, %s%s" % [tv_shows[0]["name"], GameState.WEEKDAY_NAMES[int(tv_shows[0]["weekday"])].substr(0, 3), ("  (+%d)" % (tv_shows.size() - 1)) if tv_shows.size() > 1 else ""])
		item.set_tooltip_text(8, "\n".join(PackedStringArray(tv_shows.map(func(s: Dictionary) -> String: return Rivals.describe_tv_show(s)))))
		item.set_text(9, "%d - %d" % [rival.losses_vs_you, rival.wins_vs_you])
		item.set_custom_color(9, UITheme.TEXT_DIM)
		items.append(item)
	# Stripes, with the picked row painted over them (a row's custom background hides the Tree's own selection).
	var paint: Callable = func() -> void:
		for i in range(items.size()):
			var picked: bool = String(items[i].get_metadata(0)) == _selected_rival
			var stripe: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
			for col in range(titles.size()):
				items[i].set_custom_bg_color(col, UITheme.BG_ROW_SELECTED if picked else stripe)
	paint.call()
	tree.item_selected.connect(func():
		var picked: TreeItem = tree.get_selected()
		if picked == null or picked.get_metadata(0) == null:
			return     # (your own row has no profile page)
		_selected_rival = String(picked.get_metadata(0))
		open.disabled = false
		paint.call()
	)
	tree.item_activated.connect(func():
		var picked: TreeItem = tree.get_selected()
		if picked != null and picked.get_metadata(0) != null:
			_open_profile(String(picked.get_metadata(0)))
	)
	body.add_child(tree)
	var key := UITheme.label("Fan base and show quality are shown as tiers. \"Vs You\" is your record in the ratings battles: battles you won - battles you lost.", "Small")
	key.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	body.add_child(key)
	_body.add_child(card)
	UITheme.fill_tree(tree, 200)
	UITheme.fill_chain(tree, card)


# --- Around the business (phase 103) ---------------------------------------------------------------------

## Everything that has happened to the rivals - signings, title changes, flagships, rises, slips and folds - newest first, one row each
## with the promotion's badge; a row's "View" opens that promotion's profile.
func _build_news_tab() -> void:
	var card: PanelContainer = UITheme.titled_card("Around the Business")
	var body: VBoxContainer = UITheme.card_body(card)
	var list: VBoxContainer = UITheme.scroll_body(body)
	list.add_theme_constant_override("separation", 4)
	var entries: Array[Dictionary] = []
	for rival in GameState.rivals:
		for i in range(rival.log.size()):
			# (The log is oldest first; the index keeps same-day entries in order.)
			entries.append({"rival": rival, "entry": rival.log[i], "order": i})
	for item in entries:
		item["day"] = _day_of(String(item["entry"]["date"]))
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var day_a: int = int(a["day"])
		var day_b: int = int(b["day"])
		if day_a != day_b:
			return day_a > day_b
		return int(a["order"]) > int(b["order"])
	)
	if entries.is_empty():
		list.add_child(UITheme.label("Nothing yet. Rivals sign wrestlers, rise, slip and sometimes fold - it is reported here and in your inbox.", "Dim"))
	for item in entries.slice(0, NEWS_SHOWN):
		var rival: Rival = item["rival"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var date := UITheme.label(String(item["entry"]["date"]), "Small")
		date.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		date.custom_minimum_size.x = 190
		row.add_child(date)
		var badge: PanelContainer = UITheme.badge(rival.abbreviation, UITheme.readable(rival.color))
		badge.custom_minimum_size.x = 110
		badge.tooltip_text = rival.rival_name
		row.add_child(badge)
		var text := UITheme.label(String(item["entry"]["text"]))
		text.add_theme_color_override("font_color", UITheme.RED if rival.folded else UITheme.TEXT)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		if not rival.folded:
			var view := Button.new()
			view.text = "View"
			view.flat = true
			view.pressed.connect(_open_profile.bind(rival.rival_name))
			row.add_child(view)
		list.add_child(row)
	_body.add_child(card)
	UITheme.fill_chain(list, card)


## A log date ("1 May 2026") back to a day count, for sorting (0 if it can't be read).
func _day_of(text: String) -> int:
	var parts: PackedStringArray = text.split(" ", false)
	if parts.size() < 3:
		return 0
	var month: int = GameState.MONTH_NAMES.find(parts[1]) + 1
	return GameState.get_total_days_from_date(int(parts[2]), maxi(month, 1), int(parts[0]))


## (Phase 102) The rival's full profile page.
func _open_profile(rival_name: String) -> void:
	var rival: Rival = Rivals.find(rival_name)
	if rival == null:
		return
	GameState.selected_rival = rival
	UIManager.show_screen(PROFILE_PATH)


# --- Talent war ---------------------------------------------------------------------------------------

func _build_war_tab() -> void:
	var inner: VBoxContainer = _scroll_body()

	# Wrestlers of yours being courted.
	var courted_card: PanelContainer = UITheme.titled_card("Being Courted")
	var courted_body: VBoxContainer = UITheme.card_body(courted_card)
	courted_body.add_theme_constant_override("separation", 10)
	var courted: Array[Wrestler] = Bidding.get_courted()
	if courted.is_empty():
		courted_body.add_child(UITheme.label("None of your wrestlers has a bid on them. Rivals go after wrestlers whose deals are nearly up (%d weeks) and after the unhappy." % Bidding.POACH_WINDOW_WEEKS, "Dim"))
	for w in courted:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var name_label := UITheme.label(w.wrestler_name, "H3")
		name_label.custom_minimum_size.x = 220
		row.add_child(name_label)
		var offer_label := UITheme.label(Bidding.describe(Bidding.get_best(w)), "Small")
		offer_label.add_theme_color_override("font_color", UITheme.ORANGE)
		offer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		offer_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(offer_label)
		var open := Button.new()
		open.text = "Open profile"
		open.pressed.connect(_open_wrestler.bind(w))
		row.add_child(open)
		courted_body.add_child(row)
	inner.add_child(courted_card)

	# Rival wrestlers you could go after yourself.
	var approach_card: PanelContainer = UITheme.titled_card("Rival Talent You Could Approach")
	var approach_body: VBoxContainer = UITheme.card_body(approach_card)
	approach_body.add_theme_constant_override("separation", 10)
	var poachable: Array[Wrestler] = Bidding.get_poachable()
	if poachable.is_empty():
		var none := UITheme.label("Nobody at a rival is open to an approach. A rival's wrestler will listen once their deal there has %d weeks or less to run, or once they are unhappy." % Bidding.POACH_WINDOW_WEEKS, "Dim")
		none.autowrap_mode = TextServer.AUTOWRAP_WORD
		approach_body.add_child(none)
	for w in poachable.slice(0, 12):
		var rival: Rival = Bidding.get_employer(w)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var name_label := UITheme.label(w.wrestler_name, "H3")
		name_label.custom_minimum_size.x = 220
		row.add_child(name_label)
		row.add_child(UITheme.badge(rival.rival_name, UITheme.readable(rival.color)))
		var why := UITheme.label("%s  -  %s popularity" % [Bidding.describe_poach_window(w), GameState.get_reputation_tier(w.popularity)], "Small")
		why.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		why.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(why)
		var approach := Button.new()
		approach.text = "Approach Worker"
		var problem: String = Bidding.check_can_poach(w)
		approach.disabled = problem != ""
		approach.tooltip_text = problem if problem != "" else "Lodge an offer. If they accept, you also pay %s a buyout of %s." % [rival.rival_name, UITheme.money(Bidding.get_buyout_fee(w))]
		approach.pressed.connect(_approach.bind(w))
		row.add_child(approach)
		# (Phase 61) or just borrow them for a few weeks.
		var borrow := Button.new()
		borrow.text = "Borrow on Loan"
		var loan_problem: String = Contracts.check_can_loan_in(w, Contracts.LOAN_WEEKS_MIN)
		borrow.disabled = loan_problem != ""
		borrow.tooltip_text = loan_problem if loan_problem != "" else "Borrow them for %d-%d weeks for a fee." % [Contracts.LOAN_WEEKS_MIN, Contracts.LOAN_WEEKS_MAX]
		borrow.pressed.connect(func():
			var popup := LoanPopup.new()
			add_child(popup)
			popup.done.connect(_show_tab)
			popup.open_in(w)
		)
		row.add_child(borrow)
		approach_body.add_child(row)
	inner.add_child(approach_card)

	# Deals running out.
	var expiring_card: PanelContainer = UITheme.titled_card("Deals Running Out")
	var expiring_body: VBoxContainer = UITheme.card_body(expiring_card)
	var expiring: Array[Wrestler] = []
	for w in GameState.roster:
		if w.contract_weeks_remaining <= Bidding.POACH_WINDOW_WEEKS:
			expiring.append(w)
	expiring.sort_custom(func(a: Wrestler, b: Wrestler): return a.contract_weeks_remaining < b.contract_weeks_remaining)
	if expiring.is_empty():
		expiring_body.add_child(UITheme.label("Nobody's deal ends within %d weeks." % Bidding.POACH_WINDOW_WEEKS, "Dim"))
	for w in expiring.slice(0, 12):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var name_label := UITheme.label(w.wrestler_name, "H3")
		name_label.custom_minimum_size.x = 220
		row.add_child(name_label)
		var weeks_label := UITheme.label("Ends in %s" % Contracts.describe_weeks(w.contract_weeks_remaining))
		weeks_label.add_theme_color_override("font_color", UITheme.RED if w.contract_weeks_remaining <= 4 else UITheme.ORANGE)
		weeks_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(weeks_label)
		if Bidding.has_offers(w):
			row.add_child(UITheme.badge("Courted", UITheme.ORANGE))
		var open := Button.new()
		open.text = "Negotiate"
		open.pressed.connect(_open_wrestler.bind(w))
		row.add_child(open)
		expiring_body.add_child(row)
	inner.add_child(expiring_card)

	# Bids on free agents.
	var bids_card: PanelContainer = UITheme.titled_card("Bids on Free Agents")
	var bids_body: VBoxContainer = UITheme.card_body(bids_card)
	bids_body.add_theme_constant_override("separation", 10)
	var bid_on: Array[Wrestler] = Bidding.get_bid_on_free_agents()
	if bid_on.is_empty():
		bids_body.add_child(UITheme.label("No free agent has a rival bid on them right now. Rivals bid on the best of the pool each month; a bid stands for %d days." % Bidding.OFFER_DAYS, "Dim"))
	for w in bid_on:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var name_label := UITheme.label(w.wrestler_name, "H3")
		name_label.custom_minimum_size.x = 220
		row.add_child(name_label)
		var offer_label := UITheme.label(Bidding.describe(Bidding.get_best(w)), "Small")
		offer_label.add_theme_color_override("font_color", UITheme.ORANGE)
		offer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		offer_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(offer_label)
		bids_body.add_child(row)
	var go := Button.new()
	go.text = "Go to Free Agency"
	UITheme.make_primary(go)
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	go.pressed.connect(func(): UIManager.show_section("res://ui/screens/free_agency_screen.tscn"))
	bids_body.add_child(go)
	inner.add_child(bids_card)


## Talks with a rival's wrestler (the contract popup in poaching mode). A signing rebuilds the tab.
func _approach(w: Wrestler) -> void:
	var popup := ContractPopup.new()
	add_child(popup)
	popup.agreed.connect(_show_tab)
	popup.open_poach(w)


func _open_wrestler(w: Wrestler) -> void:
	GameState.selected_wrestler = w
	UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")
