extends Control
class_name PromotionDetailScreen

## (Phase 102) A RIVAL PROMOTION'S PROFILE (GameState.selected_rival): everything the business knows about another company, on five tabs
## in a locked frame (UITheme.rebuild_frame):
##   Overview      - who they are (description, founded, home territory, tier, fan base, show quality, momentum), their TV, their
##                   flagship, their top stars and champions, and their recent news
##   Roster        - every wrestler they employ in a sortable table (ability through your scouts' eyes - Scouting.get_scouted_display_ca -
##                   popularity, best style, their deal and whether you could approach them); a row opens the wrestler's profile
##   Championships - each title: the champion, the reign, defences and the past reigns
##   Shows         - the flagship record and their latest show cards (build_show_card, also used by the Rivals screen)
##   Business      - their TV slot and its ratings over 12 weeks against yours, the ratings battles with you, their money and where
##                   their tier is heading, and the talent war (who of theirs you could approach)
## Opened from the Rivals screen (the Promotions tab's "Open Profile", or a double-click on a row) and from a rival wrestler's profile.
## (Phase 104) The Overview lists all its weekly shows and its running storylines (heat as a bar), champions include tag teams, the
## Roster says who is injured and for how long, show cards mark development shows and storyline matches, and Business lists each TV
## deal (network, fee, when it is up, last rating) and what its TV earns against its tier's usual.
## (Phase 120) The Overview has an "Inside the Company" card (its plan, booker, locker room, what it is short of, comings and goings), the
## Roster shows how each wrestler is used and how they feel - the last only for people your scouts know - and Business its wage bill (RivalLife).

const PATH: String = "res://ui/screens/promotion_detail_screen.tscn"
const TABS: Array[String] = ["Overview", "Roster", "Championships", "Shows", "Business"]
const ROSTER_COLUMNS: Array[String] = ["Name", "Gender", "Age", "Nationality", "Style", "Ability", "Popularity", "Used", "Mood", "Deal", "Champion", "Status"]
const ROSTER_WIDTHS: Array[int] = [240, 105, 60, 130, 155, 150, 175, 155, 125, 280, 330, 180]
const WEEKS_SHOWN: int = 12

@onready var page: VBoxContainer = $Page

var _tab: String = TABS[0]
var _body: VBoxContainer = null
## The Roster tab's sort: a column index and direction, kept for the session.
static var _sort_column: int = 6
static var _sort_ascending: bool = false


func _ready() -> void:
	_tab = UIManager.get_tab(PATH, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	_build()


func _build() -> void:
	var rival: Rival = GameState.selected_rival
	if rival == null or not GameState.rivals.has(rival):
		var empty: Dictionary = UITheme.scroll_frame(page, "Promotion")
		empty["content"].add_child(UITheme.label("This promotion is no longer in the game.", "Dim"))
		return
	var crumb: Dictionary = Breadcrumb.for_rival(rival)
	var frame: Dictionary = UITheme.rebuild_frame(page, String(crumb["title"]), String(crumb["subtitle"]), TABS, _tab, _on_tab_chosen, "Promotion")
	_body = frame["body"]
	var meta: HBoxContainer = frame["meta"]
	meta.add_child(UITheme.badge(rival.tier, UITheme.tier_color(Rivals.TIER_RANK.get(rival.tier, 1) + 1)))
	if rival.women_only:
		meta.add_child(UITheme.badge("Women's promotion", UITheme.PINK))
	if rival.folded:
		meta.add_child(UITheme.badge("Folded", UITheme.RED))
	var trend: String = Rivals.get_trend_word(rival)
	meta.add_child(UITheme.badge(trend, UITheme.GREEN if trend == "Rising" else (UITheme.RED if trend == "Falling" else UITheme.TEXT_DIM)))
	var back := Button.new()
	back.text = "All Promotions"
	back.pressed.connect(func():
		UIManager.set_tab("res://ui/screens/rivals_screen.tscn", "Promotions")
		UIManager.show_screen("res://ui/screens/rivals_screen.tscn")
	)
	frame["actions"].add_child(back)
	match _tab:
		"Overview":
			_build_overview(rival)
		"Roster":
			_build_roster(rival)
		"Championships":
			_build_titles(rival)
		"Shows":
			_build_shows(rival)
		"Business":
			_build_business(rival)


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(PATH, tab_name)
	_build()


# --- Overview ------------------------------------------------------------------------------------

func _build_overview(rival: Rival) -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	UITheme.fill(columns)
	_body.add_child(columns)

	# Left: who they are.
	var left: VBoxContainer = UITheme.scroll_body(columns)
	left.add_theme_constant_override("separation", 20)
	left.get_parent().size_flags_stretch_ratio = 1.3
	var identity: PanelContainer = UITheme.titled_card("The Promotion")
	var id_body: VBoxContainer = UITheme.card_body(identity)
	id_body.add_theme_constant_override("separation", 14)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 22)
	var logo: Texture2D = rival.get_logo_texture()
	if logo != null:
		var logo_rect := TextureRect.new()
		logo_rect.texture = logo
		logo_rect.custom_minimum_size = Vector2(120, 120)
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		header.add_child(logo_rect)
	else:
		header.add_child(UITheme.monogram(rival.abbreviation, rival.color, 120))
	var heading := VBoxContainer.new()
	heading.add_theme_constant_override("separation", 6)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_label := UITheme.label(rival.rival_name, "H2")
	name_label.add_theme_color_override("font_color", UITheme.readable(rival.color))
	heading.add_child(name_label)
	var blurb: String = rival.description if rival.description != "" else "A %s promotion based in %s." % [rival.tier.to_lower(), rival.home_region]
	var blurb_label := UITheme.label(blurb, "Dim")
	blurb_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	heading.add_child(blurb_label)
	header.add_child(heading)
	id_body.add_child(header)
	var roster: Array[Wrestler] = Rivals.get_roster(rival)
	var facts := GridContainer.new()
	facts.columns = 2
	facts.add_theme_constant_override("h_separation", 40)
	facts.add_theme_constant_override("v_separation", 8)
	for pair in [
		["Founded", str(Rivals.get_founded_year(rival))],
		["Home territory", rival.home_region],
		["Roster", "%d wrestlers (they aim for about %d)" % [roster.size(), Rivals.get_target_size(rival)]],
		["Fan base", GameState.get_reputation_tier(int(rival.fan_base))],
		["Show quality", GameState.get_reputation_tier(int(rival.quality))],
		["Momentum", Rivals.get_trend_word(rival)],
		["Weekly TV", _describe_tv(rival)],
		["Flagship", Rivals.get_show_name(rival, "flagship") + ((" (every %s)" % GameState.MONTH_NAMES[rival.flagship_month - 1]) if rival.flagship_month > 0 else "")],
		["Ratings battles with you", "They won %d, you won %d" % [rival.wins_vs_you, rival.losses_vs_you]],
	]:
		facts.add_child(UITheme.kv(String(pair[0]), String(pair[1])))
	id_body.add_child(facts)
	left.add_child(identity)
	left.add_child(_build_inside_card(rival))

	var news: PanelContainer = UITheme.titled_card("Recent News")
	var news_body: VBoxContainer = UITheme.card_body(news)
	news_body.add_theme_constant_override("separation", 6)
	if rival.log.is_empty():
		news_body.add_child(UITheme.label("Nothing to report yet.", "Dim"))
	for i in range(rival.log.size() - 1, -1, -1):
		var entry: Dictionary = rival.log[i]
		var line := UITheme.label("%s  -  %s" % [entry["date"], entry["text"]], "Small")
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		news_body.add_child(line)
	left.add_child(news)

	# Right: their people.
	var right: VBoxContainer = UITheme.scroll_body(columns)
	right.add_theme_constant_override("separation", 20)
	var stars_card: PanelContainer = UITheme.titled_card("Top Stars")
	var stars_body: VBoxContainer = UITheme.card_body(stars_card)
	stars_body.add_theme_constant_override("separation", 8)
	var stars: Array[Wrestler] = Rivals.get_top_stars(rival, 8)
	if stars.is_empty():
		stars_body.add_child(UITheme.label("Nobody on the books.", "Dim"))
	for w in stars:
		stars_body.add_child(_person_row(w, "%s popularity" % GameState.get_reputation_tier(w.popularity)))
	right.add_child(stars_card)
	Rivals.ensure_titles(rival)
	var champs_card: PanelContainer = UITheme.titled_card("Champions")
	var champs_body: VBoxContainer = UITheme.card_body(champs_card)
	champs_body.add_theme_constant_override("separation", 8)
	if rival.titles.is_empty():
		champs_body.add_child(UITheme.label("No championships yet.", "Dim"))
	for title in rival.titles:
		# (Phase 104) A tag title's champions are a team.
		if bool(title.get("tag", false)) and String(title["holder"]) != "":
			champs_body.add_child(UITheme.kv(String(title["name"]), "%s (%s)" % [title["holder"], " & ".join(PackedStringArray(title.get("members", [])))]))
			continue
		var holder: Wrestler = _find_member(rival, String(title["holder"]))
		if holder != null:
			champs_body.add_child(_person_row(holder, String(title["name"])))
		else:
			champs_body.add_child(UITheme.kv(String(title["name"]), "Vacant", UITheme.TEXT_MUTED))
	right.add_child(champs_card)
	right.add_child(_build_storylines_card(rival))


## (Phase 120) Inside the company: how it is run, how its people feel and who it is looking for (RivalLife).
func _build_inside_card(rival: Rival) -> Control:
	RivalLife.ensure_plan(rival)
	var card: PanelContainer = UITheme.titled_card("Inside the Company")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	body.add_child(UITheme.kv("The plan", "%s. %s" % [rival.style, RivalLife.STYLES[rival.style]["blurb"]]))
	body.add_child(UITheme.kv("The booker", "Looks after everyone" if rival.fairness >= 0.75 else ("Fair enough" if rival.fairness >= 0.5 else "Plays favourites"),
		UITheme.GREEN if rival.fairness >= 0.75 else (UITheme.TEXT if rival.fairness >= 0.5 else UITheme.ORANGE)))
	var mood: String = RivalLife.describe_locker_room(rival)
	body.add_child(UITheme.kv("Locker room", mood, {"Happy": UITheme.GREEN, "Uneasy": UITheme.ORANGE, "In trouble": UITheme.RED}.get(mood, UITheme.TEXT)))
	var needs: Array[String] = RivalLife.get_needs(rival)
	body.add_child(UITheme.kv("Looking for", ", ".join(PackedStringArray(needs)) if not needs.is_empty() else "Nothing in particular"))
	body.add_child(UITheme.kv("Comings and goings", "%d in, %d out since you started" % [int(rival.moves.get("joined", 0)), int(rival.moves.get("left", 0))]))
	return card


## (Phase 104) Its running storylines: what each is, how long it has run and how hot it is.
func _build_storylines_card(rival: Rival) -> Control:
	var card: PanelContainer = UITheme.titled_card("Storylines")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	if rival.storylines.is_empty():
		body.add_child(UITheme.label("Nothing running right now.", "Dim"))
	var today: int = GameState.get_total_days_elapsed()
	for story in rival.storylines:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var what := UITheme.label(Rivals.describe_story(story))
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(what)
		var age := UITheme.label(UITheme.plural(maxi(today - int(story["since_day"]), 0), "day"), "Small")
		age.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		row.add_child(age)
		row.add_child(UITheme.stat_bar(float(story["heat"]), 120))
		body.add_child(row)
	return card


## (Phase 104) All its weekly shows, main show first: "Uproar, Mondays on Netflix; ...".
func _describe_tv(rival: Rival) -> String:
	return "; ".join(PackedStringArray(Rivals.get_tv_shows(rival).map(func(s: Dictionary) -> String: return Rivals.describe_tv_show(s))))


## A wrestler as a clickable row: their name (opens their profile) and a note beside it.
func _person_row(w: Wrestler, note: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var open := Button.new()
	open.text = w.wrestler_name
	open.flat = true
	open.alignment = HORIZONTAL_ALIGNMENT_LEFT
	open.custom_minimum_size.x = 260
	open.pressed.connect(_open_wrestler.bind(w))
	row.add_child(open)
	var note_label := UITheme.label(note, "Small")
	note_label.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	note_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	row.add_child(note_label)
	if w.is_injured:
		row.add_child(UITheme.badge("Injured", UITheme.RED))
	return row


func _find_member(rival: Rival, wrestler_name: String) -> Wrestler:
	if wrestler_name == "":
		return null
	for w in Rivals.get_roster(rival):
		if w.wrestler_name == wrestler_name:
			return w
	return null


# --- Roster -----------------------------------------------------------------------------------------

func _build_roster(rival: Rival) -> void:
	var card: PanelContainer = UITheme.titled_card("Roster")
	var body: VBoxContainer = UITheme.card_body(card)
	var roster: Array[Wrestler] = Rivals.get_roster(rival)
	var rows: Array[Dictionary] = []
	for w in roster:
		var ability: Dictionary = Scouting.get_scouted_display_ca(w)
		rows.append({
			"w": w, "name": w.wrestler_name, "gender": "Woman" if w.is_female() else "Man", "age": w.age, "nationality": w.nationality,
			"style": _seen_style(w), "ability": String(ability["display"]), "ability_sort": float(ability.get("stars", 0.0)),
			"popularity": w.popularity, "used": RivalLife.describe_work(rival, w), "used_sort": float(rival.people.get(w.wrestler_name, {}).get("work", 0.0)),
			"mood": RivalLife.describe_mood(rival, w), "mood_sort": (w.morale - (100 if RivalLife.wants_out(rival, w) else 0)) if RivalLife.can_read(rival, w) else 1000,
			"deal": "%s, %s left" % [w.contract_type, Contracts.describe_weeks(w.contract_weeks_remaining)],
			# (Phase 104) Tag titles too, and how long an injury has left.
			"deal_sort": w.contract_weeks_remaining, "champion": ", ".join(PackedStringArray(Rivals.get_titles_held(rival, w.wrestler_name))),
			"status": ("Injured, %s" % UITheme.plural(w.injury_weeks_remaining, "week")) if w.is_injured else ("Approachable" if Bidding.is_poachable(w) else ""),
		})
	var keys: Array[String] = ["name", "gender", "age", "nationality", "style", "ability_sort", "popularity", "used_sort", "mood_sort", "deal_sort", "champion", "status"]
	var key: String = keys[_sort_column]
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a[key] == b[key]:
			return int(a["popularity"]) > int(b["popularity"])
		return (a[key] < b[key]) if _sort_ascending else (a[key] > b[key])
	)
	var tree := Tree.new()
	tree.columns = ROSTER_COLUMNS.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	for i in range(ROSTER_COLUMNS.size()):
		var arrow: String = ("  ▲" if _sort_ascending else "  ▼") if i == _sort_column else ""
		tree.set_column_title(i, ROSTER_COLUMNS[i] + arrow)
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_custom_minimum_width(i, ROSTER_WIDTHS[i])
		tree.set_column_expand(i, false)
	tree.set_column_expand(ROSTER_COLUMNS.size() - 1, true)
	var root: TreeItem = tree.create_item()
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		var w: Wrestler = row["w"]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, w)
		item.set_text(0, row["name"])
		item.set_custom_font(0, UITheme.heading_font())
		item.set_text(1, row["gender"])
		item.set_custom_color(1, UITheme.PINK if w.is_female() else UITheme.TEXT_DIM)
		item.set_text(2, str(row["age"]))
		item.set_text(3, row["nationality"])
		item.set_custom_color(3, UITheme.TEXT_DIM)
		item.set_text(4, row["style"])
		item.set_text(5, row["ability"])
		item.set_custom_color(5, UITheme.GOLD)
		item.set_text(6, GameState.get_reputation_tier(w.popularity))
		item.set_custom_color(6, UITheme.tier_color(GameState.get_tier_index(w.popularity)))
		item.set_text(7, row["used"])
		item.set_custom_color(7, UITheme.ORANGE if String(row["used"]) in ["Overworked", "Not used", "At home"] else UITheme.TEXT_DIM)
		item.set_text(8, row["mood"])
		item.set_custom_color(8, RivalLife.get_mood_color(row["mood"]))
		item.set_text(9, row["deal"])
		item.set_custom_color(9, UITheme.ORANGE if w.contract_type == "Verbal" else UITheme.TEXT_DIM)
		item.set_text(10, row["champion"])
		item.set_custom_color(10, UITheme.GOLD_LIGHT)
		item.set_text(11, row["status"])
		item.set_custom_color(11, UITheme.RED if w.is_injured else UITheme.GREEN)
		var stripe: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
		for col in range(ROSTER_COLUMNS.size()):
			item.set_custom_bg_color(col, stripe)
	tree.column_title_clicked.connect(func(column: int, _button: int):
		if column == _sort_column:
			_sort_ascending = not _sort_ascending
		else:
			_sort_column = column
			_sort_ascending = column in [0, 1, 3, 4, 8]
		_build()
	)
	tree.item_activated.connect(func():
		var picked: TreeItem = tree.get_selected()
		if picked != null:
			_open_wrestler(picked.get_metadata(0))
	)
	body.add_child(tree)
	var key_label := UITheme.label("%s. Ability and mood are what your scouts know; popularity, use and deals are public. Double-click a wrestler to open their profile. \"Approachable\" wrestlers will hear an offer now (a handshake deal, one about to run out, or unhappy where they are)." % UITheme.plural(roster.size(), "wrestler"), "Small")
	key_label.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	key_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(key_label)
	_body.add_child(card)
	UITheme.fill_tree(tree, 200)
	UITheme.fill_chain(tree, card)


## Their best style as far as your scouts can tell ("?" until they've seen enough).
func _seen_style(w: Wrestler) -> String:
	if Scouting.is_fog_active() and Scouting.get_knowledge(w) < Scouting.BAND_MIN:
		return "?"
	return String(FreeAgencyFilters.STYLE_LABELS.get(Market.get_best_style(w), "-"))


# --- Championships ------------------------------------------------------------------------------------

func _build_titles(rival: Rival) -> void:
	Rivals.ensure_titles(rival)
	var inner: VBoxContainer = UITheme.scroll_body(_body)
	inner.add_theme_constant_override("separation", 18)
	if rival.titles.is_empty():
		inner.add_child(UITheme.label("They have no championships yet.", "Dim"))
		return
	var today: int = GameState.get_total_days_elapsed()
	for title in rival.titles:
		var card: PanelContainer = UITheme.titled_card(String(title["name"]))
		var body: VBoxContainer = UITheme.card_body(card)
		body.add_theme_constant_override("separation", 8)
		var holder_name: String = String(title["holder"])
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 14)
		if String(title.get("division", "")) != "":
			top.add_child(UITheme.badge(String(title["division"]), UITheme.PINK if String(title["division"]) == Divisions.WOMEN else UITheme.BLUE))
		if bool(title.get("tag", false)):
			top.add_child(UITheme.badge("Tag team", UITheme.TEAL))
		if holder_name == "":
			top.add_child(UITheme.label("Vacant", "H3"))
		else:
			var holder: Wrestler = _find_member(rival, holder_name)
			# (Phase 104) A tag title: the team's name, then each champion's profile.
			if bool(title.get("tag", false)):
				top.add_child(UITheme.label(holder_name, "H3"))
				for member_name in title.get("members", []):
					var member: Wrestler = _find_member(rival, String(member_name))
					if member != null:
						var open_member := Button.new()
						open_member.text = member.wrestler_name
						open_member.pressed.connect(_open_wrestler.bind(member))
						top.add_child(open_member)
			elif holder != null:
				var open := Button.new()
				open.text = holder_name
				open.pressed.connect(_open_wrestler.bind(holder))
				top.add_child(open)
			else:
				top.add_child(UITheme.label(holder_name, "H3"))
			var reign := UITheme.label("Champion for %s - %s" % [UITheme.plural(maxi(today - int(title["since_day"]), 0), "day"), UITheme.plural(int(title["defences"]), "defence")], "Dim")
			reign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(reign)
		body.add_child(top)
		var history: Array = title["history"]
		if history.is_empty():
			body.add_child(UITheme.label("No past reigns on record.", "Small"))
		else:
			body.add_child(UITheme.caption("Past reigns"))
			for i in range(history.size() - 1, -1, -1):
				var past: Dictionary = history[i]
				var line := UITheme.label("%s  -  %s to %s  -  %s" % [past["holder"], GameState.get_date_from_total_days(int(past["from_day"])),
					GameState.get_date_from_total_days(int(past["to_day"])), UITheme.plural(int(past["defences"]), "defence")], "Small")
				line.add_theme_color_override("font_color", UITheme.TEXT_DIM)
				body.add_child(line)
		inner.add_child(card)


# --- Shows ------------------------------------------------------------------------------------------

func _build_shows(rival: Rival) -> void:
	var inner: VBoxContainer = UITheme.scroll_body(_body)
	inner.add_theme_constant_override("separation", 18)
	var record: PanelContainer = UITheme.titled_card("Monthly Big Shows (%s is the big one of the year)" % Rivals.get_show_name(rival, "flagship") if rival.flagship_month > 0 else "Monthly Big Shows")
	var record_body: VBoxContainer = UITheme.card_body(record)
	record_body.add_theme_constant_override("separation", 6)
	if rival.flagship_history.is_empty():
		record_body.add_child(UITheme.label("No flagships on record yet.", "Dim"))
	for i in range(rival.flagship_history.size() - 1, -1, -1):
		var past: Dictionary = rival.flagship_history[i]
		var line := UITheme.label("%s  -  %s  -  %s buys  -  %s  -  %s" % [String(past["date"]), String(past["show_name"]), UITheme.number(int(past["buys"])),
			MatchEngine.format_star_rating(float(past["stars"]), false), String(past["headline"])], "Small")
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		record_body.add_child(line)
	inner.add_child(record)
	var cards: Array[Dictionary] = Rivals.get_recent_shows(rival)
	if cards.is_empty():
		inner.add_child(UITheme.label("No shows seen yet. Their weekly card is filed every Monday with the ratings, and their flagship on the 1st of the month.", "Dim"))
	for show_card in cards:
		inner.add_child(build_show_card(show_card, rival))


## One of a rival's show cards: name, kind, date, its rating or buys and average stars, the main event headline, then every match. (Moved
## here from the Rivals screen in phase 102 - both use it.)
static func build_show_card(show_card: Dictionary, rival: Rival) -> Control:
	var panel: PanelContainer = UITheme.card("CardAlt")
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var flagship: bool = String(show_card["kind"]) == "flagship"
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	var show_name := UITheme.label(String(show_card["show_name"]), "H3")
	show_name.add_theme_color_override("font_color", UITheme.readable(rival.color))
	top.add_child(show_name)
	# (Phase 104) A development show says so.
	var development: bool = String(show_card.get("show_kind", "")) == "development"
	top.add_child(UITheme.badge("Flagship" if flagship else ("Development" if development else "Weekly TV"), UITheme.GOLD if flagship else (UITheme.TEAL if development else UITheme.BLUE)))
	var figure: String = ("%s buys" % UITheme.number(int(show_card.get("buys", 0)))) if flagship else ("%.2f rating" % float(show_card.get("rating", 0.0)))
	var facts := UITheme.label("%s  -  %s  -  %s" % [String(show_card["date"]), figure, MatchEngine.format_star_rating(float(show_card["stars"]), false)], "Small")
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(facts)
	column.add_child(top)
	var headline := UITheme.label(String(show_card["headline"]))
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD
	headline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(headline)
	var best: float = -1.0
	for card_match in show_card["matches"]:
		best = maxf(best, float(card_match["stars"]))
	for card_match in show_card["matches"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var format := UITheme.label(String(card_match["format"]), "Small")
		format.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		format.custom_minimum_size.x = 130
		row.add_child(format)
		var result := UITheme.label(Rivals.describe_result(card_match), "Small")
		result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		result.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.add_child(result)
		if bool(card_match.get("main_event", false)):
			row.add_child(UITheme.badge("Main event", UITheme.GOLD))
		# (Phase 76) A title match: retained, or a new champion.
		if card_match.has("title"):
			var note: String = String(card_match.get("result_note", ""))
			var changed: bool = note.begins_with("won")
			var badge: PanelContainer = UITheme.badge("New champion" if changed else "Title match", UITheme.PINK if changed else UITheme.GOLD_LIGHT)
			badge.tooltip_text = String(card_match["title"])
			row.add_child(badge)
		# (Phase 104) A storyline match: building it, or its payoff.
		if card_match.has("storyline"):
			var payoff: bool = bool(card_match.get("payoff", false))
			row.add_child(UITheme.badge("%s payoff" % card_match["storyline"] if payoff else String(card_match["storyline"]), UITheme.PURPLE))
		if float(card_match["stars"]) == best:
			row.add_child(UITheme.badge("Match of the night", UITheme.GREEN))
		row.add_child(UITheme.label(MatchEngine.format_star_rating(float(card_match["stars"]), false), "Small"))
		column.add_child(row)
	return panel


# --- Business -----------------------------------------------------------------------------------------

func _build_business(rival: Rival) -> void:
	var inner: VBoxContainer = UITheme.scroll_body(_body)
	inner.add_theme_constant_override("separation", 20)

	# Headline tiles.
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 24)
	var rank: int = Ratings.get_rank(rival.rival_name)
	var reserve: float = float(rival.cash) / maxf(float(Rivals.get_monthly_base(rival)), 1.0)
	var money_word: String = "Broke" if rival.cash < 0 else ("Stretched" if reserve < 2.0 else ("Comfortable" if reserve < 6.0 else "Flush"))
	for tile in [
		["Last rating", "%.2f" % rival.last_rating if rival.last_rating > 0.0 else "-", UITheme.GOLD_LIGHT],
		["Ratings rank", "#%d" % rank if rank > 0 else "-", UITheme.TEXT],
		["Money", money_word, UITheme.RED if money_word == "Broke" else (UITheme.ORANGE if money_word == "Stretched" else UITheme.GREEN)],
		["Approachable talent", str(Rivals.get_roster(rival).filter(func(w: Wrestler) -> bool: return Bidding.is_poachable(w)).size()), UITheme.TEAL],
	]:
		var tile_card: PanelContainer = UITheme.card()
		tile_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile_card.add_child(UITheme.stat_tile(String(tile[0]), String(tile[1]), tile[2]))
		tiles.add_child(tile_card)
	inner.add_child(tiles)

	# Television: their slot and their ratings against yours.
	var tv: PanelContainer = UITheme.titled_card("Television")
	var tv_body: VBoxContainer = UITheme.card_body(tv)
	tv_body.add_theme_constant_override("separation", 10)
	# (Phase 104) Every weekly show and its deal: the network, the fee, when it is up, and how it rates.
	var today: int = GameState.get_total_days_elapsed()
	var clashes: Array[String] = []
	for tv_show in Rivals.get_tv_shows(rival):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		var show_label := UITheme.label(String(tv_show["name"]), "H3")
		show_label.custom_minimum_size.x = 300
		row.add_child(show_label)
		var kind: String = String(tv_show["kind"])
		row.add_child(UITheme.badge("Main show" if kind == "main" else ("Development" if kind == "development" else "Second show"), UITheme.BLUE if kind != "development" else UITheme.TEAL))
		var deal_text: String = "%ss on %s  -  %s an episode  -  deal up in %s" % [GameState.WEEKDAY_NAMES[int(tv_show["weekday"])], tv_show["network"],
			UITheme.money(int(tv_show["fee"])), Contracts.describe_weeks(maxi(int(ceil((int(tv_show["ends_day"]) - today) / 7.0)), 0))]
		var deal_label := UITheme.label(deal_text, "Dim")
		deal_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(deal_label)
		var rating: float = float(tv_show.get("rating", 0.0))
		row.add_child(UITheme.label("%.2f last week" % rating if rating > 0.0 else "Not rated yet", "Small"))
		tv_body.add_child(row)
		for deal in GameState.finances.tv_deals:
			if int(deal["weekday"]) == int(tv_show["weekday"]):
				clashes.append("%s against your %s" % [tv_show["name"], deal["show_name"]])
	tv_body.add_child(UITheme.kv("Against you", ("; ".join(PackedStringArray(clashes)) + ", every week.") if not clashes.is_empty() else "Not on the same night as any of your shows."))
	tv_body.add_child(UITheme.kv("TV money", "About %s a month (a %s promotion usually makes %s)" % [UITheme.money(Rivals.get_monthly_tv_income(rival)), rival.tier.to_lower(), UITheme.money(Rivals.get_expected_tv_income(rival))]))
	tv_body.add_child(UITheme.kv("Ratings battles", "They won %d, you won %d" % [rival.wins_vs_you, rival.losses_vs_you]))
	var series: Dictionary = {rival.rival_name: Ratings.get_series(rival.rival_name, WEEKS_SHOWN)}
	var colors: Dictionary = {rival.rival_name: rival.color}
	if not GameState.finances.tv_deals.is_empty():
		series[GameState.promotion.promotion_name] = Ratings.get_series(GameState.promotion.promotion_name, WEEKS_SHOWN)
		colors[GameState.promotion.promotion_name] = UITheme.GOLD_LIGHT
	var labels: Array[String] = []
	for entry in GameState.ratings_history.slice(maxi(GameState.ratings_history.size() - WEEKS_SHOWN, 0)):
		var parts: PackedStringArray = String(entry["date"]).split(" ")
		labels.append("%s %s" % [parts[0], parts[1].substr(0, 3)] if parts.size() >= 2 else String(entry["date"]))
	if labels.is_empty():
		tv_body.add_child(UITheme.label("No ratings yet - the first are in after the first week.", "Dim"))
	else:
		var chart := RatingsChart.new()
		chart.custom_minimum_size = Vector2(0, 260)
		chart.set_data(series, colors, labels, rival.rival_name)
		tv_body.add_child(chart)
	inner.add_child(tv)

	# Where the company is heading.
	var outlook: PanelContainer = UITheme.titled_card("Outlook")
	var outlook_body: VBoxContainer = UITheme.card_body(outlook)
	outlook_body.add_theme_constant_override("separation", 8)
	outlook_body.add_child(UITheme.kv("Turnover", "About %s a month at their size" % UITheme.money(Rivals.get_monthly_base(rival))))
	outlook_body.add_child(UITheme.kv("Reserves", "%s (%s)" % [money_word, "%.1f months of turnover" % reserve if rival.cash >= 0 else "in debt"]))
	var pressure: float = RivalLife.get_wage_pressure(rival)
	outlook_body.add_child(UITheme.kv("Wage bill", "%s a show for %s - %s" % [UITheme.money(RivalLife.get_payroll(rival)), UITheme.plural(Rivals.get_roster(rival).size(), "wrestler"),
		"more than they can carry" if pressure > 1.12 else ("well within their means" if pressure < 0.92 else "about right for their size")],
		UITheme.ORANGE if pressure > 1.12 else UITheme.TEXT))
	var direction: String = "Holding steady at %s." % rival.tier
	if rival.fan_base >= Rivals.RISE_FAN_BASE and rival.tier != "Global":
		direction = "Big enough to move up a tier if it lasts (%d of %d months)." % [rival.tier_streak, Rivals.STREAK_TO_CHANGE]
	elif rival.fan_base <= Rivals.FALL_FAN_BASE and rival.tier != "Independent":
		direction = "Shrinking - could slip a tier (%d of %d months)." % [rival.tier_streak, Rivals.STREAK_TO_CHANGE]
	if rival.months_broke > 0:
		direction += " Broke for %s." % UITheme.plural(rival.months_broke, "month")
	outlook_body.add_child(UITheme.kv("Direction", direction))
	inner.add_child(outlook)

	# The talent war with them.
	var war: PanelContainer = UITheme.titled_card("Talent War")
	var war_body: VBoxContainer = UITheme.card_body(war)
	war_body.add_theme_constant_override("separation", 8)
	var open_to: Array[Wrestler] = []
	for w in Rivals.get_roster(rival):
		if Bidding.is_poachable(w):
			open_to.append(w)
	open_to.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
	if open_to.is_empty():
		war_body.add_child(UITheme.label("Nobody of theirs will hear an offer right now.", "Dim"))
	for w in open_to.slice(0, 10):
		war_body.add_child(_person_row(w, "%s  -  %s popularity" % [Bidding.describe_poach_window(w), GameState.get_reputation_tier(w.popularity)]))
	inner.add_child(war)


func _open_wrestler(w: Wrestler) -> void:
	if w == null:
		return
	GameState.selected_wrestler = w
	UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")
