extends Control
class_name RosterScreen

## Attach this to the RosterScreen root node.
## Displays GameState.roster as an FM-style squad table using Tree, which
## gives us resizable columns and built-in scrolling for free. Five TABS pick which
## columns the table shows (the page itself never scrolls - only the table does):
##   Overview   - the usual squad view (ability, age, condition, morale, wage, status)
##   Contracts  - wage, what they're worth, when it ends, how they feel about you, promises
##   Condition  - condition, morale, injuries, when they last worked, their training
##   Character  - gimmick, how well it suits them, what the fans and they think, groups, friends
##   Career     - matches, record, titles, popularity, momentum
## Switching tab only rebuilds the table's columns and rows, and the tab is remembered with
## UIManager.set_tab(). Click a row to open that wrestler's profile.
## (Phase 89) Click a column title to sort by it (again to reverse; " ▲" / " ▼" marks it): text columns A-Z first, numbers highest first
## (NUMERIC_KEYS - each sorts on its underlying number, e.g. Expiry on weeks left, Fans on gimmick_over). The sort is kept (session-only,
## in static vars) across tabs, the division filter and leaving the page - a tab without that column keeps the order, it just shows no
## arrow - and the order the rows end up in is `profile_sequence`, which the profile's Previous / Next buttons walk (get_profile_sequence).

## The columns that sort as numbers (the rest sort as text, ignoring case).
const NUMERIC_KEYS: Array[String] = [
	"ca", "pa", "height", "weight", "age", "condition", "morale", "wage", "expiry", "tenure", "worth", "opinion", "promises", "injury",
	"last_match", "suits", "fans", "view", "bonds", "matches", "wins", "losses", "win_rate", "reigns", "popularity", "momentum",
]

## (Phase 89) The sort ("" = roster order) and its direction, kept for the session.
static var sort_key: String = ""
static var sort_ascending: bool = true
## (Phase 89) The wrestlers in the order the table last showed them (after the division filter): the profile's Previous / Next sequence.
static var profile_sequence: Array[Wrestler] = []

const TABS: Array[String] = ["Overview", "Contracts", "Condition", "Character", "Career"]

## Which columns each tab shows, in order (keys of COLUMN_INFO).
const COLUMN_SETS: Dictionary = {
	"Overview": ["name", "nat", "alias", "role", "ca", "pa", "height", "weight", "age", "condition", "morale", "wage", "expiry", "status"],
	"Contracts": ["name", "age", "wage", "worth", "type", "expiry", "tenure", "opinion", "promises", "status"],
	"Condition": ["name", "age", "condition", "morale", "injury", "last_match", "training", "status"],
	"Character": ["name", "nat", "ring", "role", "gimmick", "suits", "fans", "view", "tag_team", "stable", "bonds", "hair"],
	"Career": ["name", "tenure", "matches", "wins", "losses", "win_rate", "reigns", "popularity", "momentum", "status"],
}

## title and default width (px) of every column. Widths are only starting points: the user
## can drag-resize any of them since columns don't auto-expand.
const COLUMN_INFO: Dictionary = {
	"name": {"title": "Name", "width": 250}, "nat": {"title": "Nat", "width": 70}, "alias": {"title": "Alias", "width": 200}, "ring": {"title": "Ring Name / Personas", "width": 250}, "brand": {"title": "Brand", "width": 130}, "division": {"title": "Division", "width": 110},
	"role": {"title": "Role", "width": 110}, "ca": {"title": "CA", "width": 120}, "pa": {"title": "PA", "width": 120},
	"height": {"title": "Height", "width": 100}, "weight": {"title": "Weight", "width": 120}, "age": {"title": "Age", "width": 80},
	"condition": {"title": "Condition", "width": 130}, "morale": {"title": "Morale", "width": 110},
	"wage": {"title": "Wage", "width": 120}, "expiry": {"title": "Contract Expiry", "width": 230},
	"status": {"title": "Status", "width": 170},
	"type": {"title": "Deal", "width": 190}, "tenure": {"title": "Time with Company", "width": 180},
	"worth": {"title": "Worth", "width": 120}, "opinion": {"title": "Opinion: You / Company", "width": 210},
	"promises": {"title": "Open Promises", "width": 160},
	"injury": {"title": "Injury", "width": 190}, "last_match": {"title": "Last Match", "width": 170},
	"training": {"title": "Training", "width": 240},
	"gimmick": {"title": "Gimmick", "width": 240}, "suits": {"title": "Suits Them", "width": 140},
	"fans": {"title": "Fans", "width": 130}, "view": {"title": "Their View", "width": 140},
	"tag_team": {"title": "Tag Team", "width": 230}, "stable": {"title": "Stable", "width": 230},
	"bonds": {"title": "Friends / Enemies", "width": 200}, "hair": {"title": "Hair", "width": 130},
	"matches": {"title": "Matches", "width": 120}, "wins": {"title": "Wins", "width": 100},
	"losses": {"title": "Losses", "width": 100}, "win_rate": {"title": "Win Rate", "width": 130},
	"reigns": {"title": "Title Reigns", "width": 140}, "popularity": {"title": "Popularity", "width": 160},
	"momentum": {"title": "Momentum", "width": 140},
}

# Alternating row stripe colors.
## (Getters, not consts: the colours follow the Settings theme - UITheme.apply_palette.)
static var ROW_COLOR_A: Color:
	get: return UITheme.BG_CARD
static var ROW_COLOR_B: Color:
	get: return UITheme.BG_ROW_STRIPE

@onready var tree: Tree = $VBoxContainer/WrestlerTree
@onready var page_box: VBoxContainer = $VBoxContainer

var _tab: String = TABS[0]
var _keys: Array = []      # the columns currently showing
var _division_filter: String = "All"   # "All", "Men's" or "Women's" (only offered when there are women on the roster)


func _ready() -> void:
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	_set_context()
	# Folder tabs round the table (UITheme.folder_wrap), the division filter at the right end of the tab strip.
	var folder: Dictionary = UITheme.folder_wrap(page_box, TABS, _tab, _on_tab_chosen)
	_add_division_filter(folder["filters"])

	tree.column_titles_visible = true
	tree.hide_root = true
	tree.item_selected.connect(_on_row_selected)
	tree.column_title_clicked.connect(_on_column_title_clicked)
	_show_tab()


## (Phase 89) A column title was clicked: sort by it, or reverse it if it is already the sort.
func _on_column_title_clicked(column: int, mouse_button_index: int) -> void:
	if mouse_button_index != MOUSE_BUTTON_LEFT or column < 0 or column >= _keys.size():
		return
	var key: String = String(_keys[column])
	if key == sort_key:
		sort_ascending = not sort_ascending
	else:
		sort_key = key
		# Names A-Z first, numbers highest first.
		sort_ascending = not NUMERIC_KEYS.has(key)
	_show_tab()


## (Phase 89) What a column sorts on for a wrestler: a lower-case String for a text column, a float for a numeric one (NUMERIC_KEYS).
static func get_sort_value(key: String, w: Wrestler) -> Variant:
	match key:
		"name":
			return w.wrestler_name.to_lower()
		"nat":
			return Languages.get_code(w.nationality).to_lower()
		"alias":
			return w.nickname.to_lower()
		"ring":
			return w.get_display_name().to_lower()
		"brand":
			return w.brand.to_lower()
		"division":
			return Divisions.get_division_of(w).to_lower()
		"role":
			return w.disposition.to_lower()
		"status":
			return _status_word(w).to_lower()
		"type":
			return w.contract_type.to_lower()
		"training":
			return ("%s / %s" % [w.training_focus, w.training_intensity]).to_lower()
		"gimmick":
			return w.gimmick.to_lower()
		"tag_team":
			return w.tag_team_name.to_lower()
		"stable":
			return w.stable_name.to_lower()
		"hair":
			return ("bald (natural)" if w.is_naturally_bald else w.hair_style).to_lower()
		"ca":
			return w.get_overall_rating()
		"pa":
			return float(w.potential_rating)
		"height":
			return float(w.height_inches)
		"weight":
			return float(w.weight_lbs)
		"age":
			return float(w.age)
		"condition":
			return float(w.condition)
		"morale":
			return float(w.morale)
		"wage":
			return float(w.salary_per_show)
		"expiry":
			return float(w.contract_weeks_remaining)
		"tenure":
			return float(Contracts.get_tenure_days(w))
		"worth":
			return float(Contracts.get_market_wage(w))
		"opinion":
			return float(Contracts.get_loyalty(w))
		"promises":
			return float(Promises.get_open(w).size())
		"injury":
			return float(w.injury_weeks_remaining) if w.is_injured else (0.5 if w.is_resting else 0.0)
		"last_match":
			# Days since their last match (never = the longest).
			return float(GameState.get_total_days_elapsed() - w.last_match_day) if w.career_matches > 0 else 1.0e9
		"suits":
			return float(Gimmicks.get_fit(w, w.gimmick))
		"fans":
			return float(w.gimmick_over)
		"view":
			return float(w.gimmick_liking)
		"bonds":
			var net: int = 0
			for entry in Relationships.get_bonds(w, Relationships.FRIEND):
				if int(entry["v"]) >= Relationships.FRIEND:
					net += 1
				elif GameState.get_wrestler_by_name(entry["name"]) != null and int(entry["v"]) <= Relationships.DISLIKE:
					net -= 1
			return float(net)
		"matches":
			return float(w.career_matches)
		"wins":
			return float(w.career_wins)
		"losses":
			return float(w.career_losses)
		"win_rate":
			return 100.0 * w.career_wins / w.career_matches if w.career_matches > 0 else -1.0
		"reigns":
			return float(w.title_reigns.size())
		"popularity":
			return float(w.popularity)
		"momentum":
			return float(w.momentum)
	return w.wrestler_name.to_lower()


## (Phase 89) `wrestlers` in the stored sort (sort_key / sort_ascending; roster order when there is none). Ties go by name, A-Z.
static func sort_wrestlers(wrestlers: Array[Wrestler]) -> Array[Wrestler]:
	var sorted: Array[Wrestler] = wrestlers.duplicate()
	if sort_key == "":
		return sorted
	var key: String = sort_key
	var ascending: bool = sort_ascending
	var values: Dictionary = {}
	for w in sorted:
		values[w] = get_sort_value(key, w)
	sorted.sort_custom(func(a: Wrestler, b: Wrestler) -> bool:
		var va: Variant = values[a]
		var vb: Variant = values[b]
		if va == vb:
			return a.wrestler_name.naturalnocasecmp_to(b.wrestler_name) < 0
		return (va < vb) if ascending else (va > vb)
	)
	return sorted


## (Phase 89) The profile's Previous / Next sequence: the table's last order, without anyone who has left the roster since. When the
## wrestler isn't in it (the roster was never opened this session, or they are filtered out of it) it is the whole roster in the stored sort.
static func get_profile_sequence(w: Wrestler = null) -> Array[Wrestler]:
	var sequence: Array[Wrestler] = []
	for member in profile_sequence:
		if GameState.roster.has(member):
			sequence.append(member)
	if sequence.is_empty() or (w != null and not sequence.has(w)):
		sequence = sort_wrestlers(GameState.roster)
	return sequence


## The status column's word, without its countdown (for sorting).
static func _status_word(w: Wrestler) -> String:
	if w.is_injured:
		return "Injured"
	if Resistance.is_walked_out(w):
		return "Walked out"
	if Discipline.is_suspended(w):
		return "Suspended"
	if Alignment.is_repackaging(w):
		return "Repackaging"
	if w.hair_style == "Bald / Shaved" and w.shaved_until_day > GameState.get_total_days_elapsed():
		return "Shaved"
	if w.retire_on_day >= 0:
		return "Retiring soon"
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and title.holder_names.has(w.wrestler_name):
			return "Champion"
	return "Available"


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_show_tab()


## The one-line summary (counts of champions, injured wrestlers and contracts ending), for the top bar's context.
func _set_context() -> void:
	var injured_count: int = 0
	var champion_count: int = 0
	var expiring: int = 0
	for w in GameState.roster:
		if w.is_injured:
			injured_count += 1
		if _is_champion(w.wrestler_name):
			champion_count += 1
		if w.contract_weeks_remaining <= 12:
			expiring += 1

	var women_count: int = Divisions.get_women().size()
	var subtitle: String = "%s%s  -  %s  -  %d injured  -  %d contract%s ending within 12 weeks" % [
		UITheme.plural(GameState.roster.size(), "wrestler"), "" if women_count == 0 else " (%d women)" % women_count, UITheme.plural(champion_count, "champion"), injured_count, expiring, "" if expiring == 1 else "s"
	]
	# (Phase 66) No in-page header: "ROSTER  Overview  •  32 wrestlers - ..." is the top bar's context.
	UIManager.set_context("Roster", subtitle)


## With women on the roster, a filter tab at the right end of the tab strip (UITheme.filter_tab) shows everyone, only the men or only the women.
func _add_division_filter(bar: HBoxContainer) -> void:
	if Divisions.get_women().is_empty():
		return
	_division_filter = UIManager.get_tab(scene_file_path + "#division", "All")
	if not ["All", Divisions.MEN, Divisions.WOMEN].has(_division_filter):
		_division_filter = "All"
	var dropdown := OptionButton.new()
	dropdown.add_item("Everyone")
	dropdown.add_item("Men's division")
	dropdown.add_item("Women's division")
	dropdown.select(["All", Divisions.MEN, Divisions.WOMEN].find(_division_filter))
	dropdown.item_selected.connect(_on_division_chosen)
	bar.add_child(UITheme.filter_tab("Showing", dropdown))


func _on_division_chosen(index: int) -> void:
	_division_filter = ["All", Divisions.MEN, Divisions.WOMEN][index]
	UIManager.set_tab(scene_file_path + "#division", _division_filter)
	_show_tab()


## Sets up the columns for the current tab and fills the rows.
func _show_tab() -> void:
	_keys = COLUMN_SETS[_tab].duplicate()
	# A split roster shows which brand each wrestler is on, right after their name.
	if Brands.is_split() and _tab in ["Overview", "Character"]:
		_keys.insert(1, "brand")
	# ...and with women on it, which division each wrestler works in.
	if not Divisions.get_women().is_empty() and _tab in ["Overview", "Character"]:
		_keys.insert(1, "division")
	tree.clear()
	# (Phase 119) Down to one column first, so every other one is made afresh: a Tree column remembers the width it was last drawn at, and a
	# longer title in it ("Time with Company" where "Division" was) wrapped onto two lines - a tall header row until the next repaint.
	tree.columns = 1
	tree.columns = _keys.size()
	for i in range(_keys.size()):
		var info: Dictionary = COLUMN_INFO[_keys[i]]
		# (Phase 89) The sorted column carries an arrow.
		var arrow: String = (" ▲" if sort_ascending else " ▼") if _keys[i] == sort_key else ""
		tree.set_column_title(i, String(info["title"]) + arrow)
		tree.set_column_title_tooltip_text(i, "Sort by %s (click again to reverse)" % String(info["title"]).to_lower())
		tree.set_column_custom_minimum_width(i, int(info["width"]))
		# Letting columns NOT auto-expand is what makes them user-resizable
		# by dragging the header dividers, rather than auto-fitting.
		tree.set_column_expand(i, false)
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
	# ...except the last one, which soaks up any spare width so the table
	# always fills the screen.
	tree.set_column_expand(_keys.size() - 1, true)
	_populate_roster()


func _populate_roster() -> void:
	var root: TreeItem = tree.create_item()
	var shown: int = 0
	# (Phase 89) In the stored sort; the order shown is the profile's Previous / Next sequence.
	var listed: Array[Wrestler] = []
	for w in GameState.roster:
		if _division_filter == "All" or Divisions.get_division_of(w) == _division_filter:
			listed.append(w)
	listed = sort_wrestlers(listed)
	profile_sequence = listed.duplicate()
	for w in listed:
		var item: TreeItem = tree.create_item(root)
		for col in range(_keys.size()):
			_set_cell(item, col, String(_keys[col]), w)
		# Stash the actual Wrestler resource on the row so we can retrieve
		# it later when the row is clicked, without searching by name.
		item.set_metadata(0, w)
		var row_color: Color = ROW_COLOR_A if shown % 2 == 0 else ROW_COLOR_B
		shown += 1
		for col in range(_keys.size()):
			# (The flat restyle) The nationality code is coloured text on the row's own stripe - no tinted block behind it.
			item.set_custom_bg_color(col, row_color)


## Fills one cell. Every column is a `key` from COLUMN_INFO.
func _set_cell(item: TreeItem, col: int, key: String, w: Wrestler) -> void:
	var text: String = ""
	var color: Color = UITheme.TEXT
	var bold: bool = false
	match key:
		"name":
			text = w.wrestler_name
			bold = true
			# Bold heading font, gold for champions.
			item.set_custom_font_size(col, UITheme.SIZE_H3)
			if _is_champion(w.wrestler_name):
				color = UITheme.GOLD
		"nat":
			# (Phase 64) A country-code pill ("USA", "JPN", "MEX"...): bold, on a tinted cell, with the nationality and
			# languages in the tooltip.
			text = Languages.get_code(w.nationality)
			color = UITheme.TEAL
			bold = true
			item.set_text_alignment(col, HORIZONTAL_ALIGNMENT_CENTER)
			item.set_tooltip_text(col, "%s - speaks %s" % [w.nationality, Languages.describe(w)])
		"brand":
			text = w.brand if Brands.get_brand(w.brand) != null else "-"
			color = Brands.get_color(w.brand)
			bold = true
		"division":
			text = Divisions.get_division_of(w)
			color = UITheme.PINK if w.is_female() else UITheme.BLUE
		"alias":
			text = w.nickname
			color = UITheme.TEXT_DIM
		"ring":
			# What the fans call them, and how many characters they work.
			text = w.get_display_name() if w.get_display_name() != w.wrestler_name else "-"
			if Personas.has_alternates(w):
				text = "%s  (%d personas)" % [w.get_display_name(), Personas.get_count(w)]
			color = UITheme.GOLD_LIGHT if text != "-" else UITheme.TEXT_MUTED
		"role":
			# Face = blue, Heel = red, Tweener = purple.
			text = w.disposition
			color = UITheme.disposition_color(w.disposition)
			bold = true
		"ca":
			text = MatchEngine.format_star_rating(w.get_overall_rating() / 20.0, false)
			color = UITheme.GOLD
		"pa":
			text = MatchEngine.format_star_rating(w.potential_rating / 20.0, false)
			color = UITheme.GOLD_LIGHT
		"height":
			text = w.get_height_display()
			color = UITheme.TEXT_DIM
		"weight":
			text = "%d lbs" % w.weight_lbs
			color = UITheme.TEXT_DIM
		"age":
			text = str(w.age)
			color = UITheme.TEXT_DIM
		"condition":
			# Condition and morale: red (poor) -> green (great) by tier.
			text = "%d%%" % w.condition
			color = UITheme.stat_color(w.condition)
		"morale":
			text = str(w.morale)
			color = UITheme.stat_color(w.morale)
		"wage":
			text = "$%d" % w.salary_per_show
		"expiry":
			text = "%s  (%s)" % [GameState.get_date_after_weeks_short(w.contract_weeks_remaining), Contracts.describe_weeks_short(w.contract_weeks_remaining)]
			color = UITheme.RED if w.contract_weeks_remaining <= 4 else (UITheme.ORANGE if w.contract_weeks_remaining <= 12 else UITheme.TEXT_DIM)
		"status":
			text = _status_text(w)
			color = _status_color(w)
		"worth":
			var worth: int = Contracts.get_market_wage(w)
			text = "$%d" % worth
			# Worth much more than they are paid: they will ask for a raise.
			color = UITheme.ORANGE if worth >= w.salary_per_show * Requests.RAISE_RATIO else UITheme.TEXT_DIM
		"opinion":
			text = "%s / %s" % [Contracts.get_opinion_word(w.opinion_of_you), Contracts.get_opinion_word(w.company_opinion)]
			color = UITheme.tier_color(clampi(int(Contracts.get_loyalty(w) / 20.0), 0, 4))
		"type":
			text = w.contract_type + (" - %d%% merch" % w.merch_cut if w.merch_cut > 0 else "")
			color = UITheme.GOLD_LIGHT if w.contract_type == "Exclusive" else (UITheme.ORANGE if w.contract_type == "Verbal" else UITheme.TEXT_DIM)
		"tenure":
			text = Contracts.describe_tenure_short(Contracts.get_tenure_days(w))
			color = UITheme.TEXT_DIM
		"promises":
			var open: int = Promises.get_open(w).size()
			text = str(open) if open > 0 else "-"
			color = UITheme.GOLD_LIGHT if open > 0 else UITheme.TEXT_MUTED
		"injury":
			text = "Out %d weeks" % w.injury_weeks_remaining if w.is_injured else ("Resting" if w.is_resting else "Fit")
			color = UITheme.RED if w.is_injured else (UITheme.YELLOW if w.is_resting else UITheme.GREEN)
		"last_match":
			if w.career_matches == 0:
				text = "Not yet"
				color = UITheme.TEXT_MUTED
			else:
				var days: int = GameState.get_total_days_elapsed() - w.last_match_day
				text = "Today" if days <= 0 else "%d days ago" % days
				color = UITheme.ORANGE if days > LockerRoom.get_idle_limit(w) else UITheme.TEXT_DIM
		"training":
			text = "%s / %s" % [w.training_focus, w.training_intensity]
			color = UITheme.TEXT_DIM
		"gimmick":
			text = w.gimmick
			color = UITheme.GOLD_LIGHT
		"suits":
			var fit: int = Gimmicks.get_fit(w, w.gimmick)
			text = Gimmicks.get_fit_word(fit)
			color = UITheme.tier_color(Gimmicks.get_fit_index(fit))
		"fans":
			text = Gimmicks.get_fans_word(w.gimmick_over)
			color = UITheme.tier_color(Gimmicks.get_fans_index(w.gimmick_over))
		"view":
			text = Gimmicks.get_liking_word(w.gimmick_liking)
			color = UITheme.tier_color(Gimmicks.get_liking_index(w.gimmick_liking))
			bold = true
		"tag_team":
			text = w.tag_team_name if w.tag_team_name != "" else "-"
			color = UITheme.TEXT_DIM
		"stable":
			text = w.stable_name if w.stable_name != "" else "-"
			color = UITheme.TEXT_DIM
		"bonds":
			var friends: int = 0
			var enemies: int = 0
			for entry in Relationships.get_bonds(w, Relationships.FRIEND):
				if int(entry["v"]) >= Relationships.FRIEND:
					friends += 1
				elif GameState.get_wrestler_by_name(entry["name"]) != null and int(entry["v"]) <= Relationships.DISLIKE:
					enemies += 1
			text = "%d / %d" % [friends, enemies]
			color = UITheme.RED if enemies > 0 and enemies >= friends else UITheme.TEXT_DIM
		"hair":
			# See Wrestler.hair_style: a head shaved by a hair match is gold (it's a story), a natural one muted.
			if w.is_naturally_bald:
				text = "Bald (Natural)"
				color = UITheme.TEXT_MUTED
			elif w.hair_style == "Bald / Shaved":
				text = "Shaved Head"
				color = UITheme.GOLD
			else:
				text = w.hair_style
		"matches":
			text = str(w.career_matches)
		"wins":
			text = str(w.career_wins)
			color = UITheme.GREEN
		"losses":
			text = str(w.career_losses)
			color = UITheme.RED
		"win_rate":
			if w.career_matches > 0:
				var rate: float = 100.0 * w.career_wins / w.career_matches
				text = "%d%%" % int(round(rate))
				color = UITheme.stat_color(rate)
			else:
				text = "-"
				color = UITheme.TEXT_MUTED
		"reigns":
			text = str(w.title_reigns.size())
			color = UITheme.GOLD if not w.title_reigns.is_empty() else UITheme.TEXT_MUTED
		"popularity":
			text = GameState.get_reputation_tier(w.popularity)
			color = UITheme.tier_color(GameState.get_tier_index(w.popularity))
		"momentum":
			text = "%+d" % w.momentum
			color = UITheme.GREEN if w.momentum > 0 else (UITheme.RED if w.momentum < 0 else UITheme.TEXT_DIM)
	item.set_text(col, text)
	item.set_custom_color(col, color)
	if bold:
		item.set_custom_font(col, UITheme.heading_font())


func _status_text(w: Wrestler) -> String:
	if w.is_injured:
		return "Injured - %dw" % w.injury_weeks_remaining
	if Resistance.is_walked_out(w):
		return "Walked out - %dd" % Resistance.get_walkout_days_left(w)
	if Discipline.is_suspended(w):
		return "Suspended - %dd" % Discipline.get_suspension_days_left(w)
	if Alignment.is_repackaging(w):
		return "Repackaging - %dd" % Alignment.get_repackage_days_left(w)
	if _shaved_days_left(w) > 0:
		return "Shaved - %dd" % _shaved_days_left(w)
	if w.retire_on_day >= 0:
		return "Retiring soon"
	if _is_champion(w.wrestler_name):
		return "Champion"
	return "Available"


func _status_color(w: Wrestler) -> Color:
	if w.is_injured:
		return UITheme.RED
	if Resistance.is_walked_out(w):
		return UITheme.RED
	if Discipline.is_suspended(w):
		return UITheme.RED
	if Alignment.is_repackaging(w):
		return UITheme.TEAL
	if _shaved_days_left(w) > 0:
		return UITheme.ORANGE
	if w.retire_on_day >= 0:
		return UITheme.ORANGE
	if _is_champion(w.wrestler_name):
		return UITheme.GOLD
	return UITheme.TEXT_MUTED


## Days until a head shaved by a hair match starts growing back (Wrestler.shaved_until_day); 0 if it isn't shaved. The style is checked
## too: once it grows back to Short, shaved_until_day is reused as the date it reaches Medium (see GameState._update_hair).
func _shaved_days_left(w: Wrestler) -> int:
	if w.hair_style != "Bald / Shaved":
		return 0
	return maxi(w.shaved_until_day - GameState.get_total_days_elapsed(), 0)


## True if this wrestler currently holds any active, non-vacant title.
func _is_champion(wrestler_name: String) -> bool:
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and title.holder_names.has(wrestler_name):
			return true
	return false


func _on_row_selected() -> void:
	var item: TreeItem = tree.get_selected()
	if item == null:
		return

	var w: Wrestler = item.get_metadata(0)
	GameState.selected_wrestler = w
	UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")
