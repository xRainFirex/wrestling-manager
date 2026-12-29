extends Control

## Attach to TournamentsScreen root (phase 55). Knockout tournaments and round-robin leagues (rules in simulation/tournaments.gd), on a locked
## frame with the standard tab bar (phase 68 - UITheme.tab_bar, remembered with UIManager.set_tab; the sidebar's Creative group links here)
## over a scrolling column:
##  - Active Tournaments: pick a running tournament; its bracket tree (knockout) or points tables and fixtures (league), the bouts still to
##    book and where the booked ones are, walkovers, and abandoning it.
##  - New Tournament: name, format, size (and a league's blocks), prize and entrants (seeded by popularity), then Start.
##  - Tournament History: finished and abandoned tournaments, each opening the same read-out, read-only.
## Bouts themselves are booked from the Match Builder's Tournament Bout picker, on whichever show you want them on.
## (If the scene has no "Page" VBoxContainer, one is made - so the script also works attached to a bare Control.)

const TAB_ACTIVE: String = "Active Tournaments"
const TAB_NEW: String = "New Tournament"
const TAB_HISTORY: String = "Tournament History"
const TABS: Array[String] = [TAB_ACTIVE, TAB_NEW, TAB_HISTORY]
## The points table's columns: [heading, key into a Tournaments.get_table row ("position" is the place in the official order), tooltip].
const TABLE_COLUMNS: Array = [
	["#", "position", "Place in the table: points, then wins, then head-to-head, then fewer losses."],
	["Wrestler", "name", "Wrestler"],
	["P", "played", "Played"],
	["W", "wins", "Won"],
	["L", "losses", "Lost"],
	["D", "draws", "Drawn (time-limit draws)"],
	["PTS", "points", "Points (a win, a draw, a loss: see the league's rules)"],
]

var page: VBoxContainer = null
var _tab: String = TAB_ACTIVE
## The points tables' sort (click a heading): a TABLE_COLUMNS key, and whether it runs high to low.
var _sort_key: String = "position"
var _sort_desc: bool = false
## Tournament History: the tournament being read (null = the list).
var _history_open: Tournament = null
## Abandoning takes a second click (see _build_actions).
var _abandon_armed: bool = false

# The New Tournament form (kept across rebuilds; cleared once a tournament starts).
var _new_name: String = ""
var _new_format: String = Tournament.SINGLE_ELIMINATION
var _new_size: int = 8
var _new_blocks: int = 1
var _new_reward: String = Tournaments.REWARD_NONE
var _new_entrants: Array[String] = []
var _new_warning: Label = null
var _new_start: Button = null


func _ready() -> void:
	page = get_node_or_null("Page") as VBoxContainer
	if page == null:
		page = VBoxContainer.new()
		page.name = "Page"
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(page)
	# (Phase 68) The open tab is remembered like every other screen's (UIManager.get_tab / set_tab).
	_tab = UIManager.get_tab(scene_file_path, TAB_ACTIVE)
	if not TABS.has(_tab):
		_tab = TAB_ACTIVE
	_build()


func _build() -> void:
	# (Phase 68) The standard locked frame and tab bar (UITheme.tab_bar); no in-scene title - "TOURNAMENTS  <tab>  •  summary" is the
	# top bar's context (the open tab becomes the heading, see UIManager.get_context).
	var frame: Dictionary = UITheme.rebuild_frame(page, "Tournaments", _subtitle(), TABS, _tab, _on_tab_pressed)
	UIManager.set_context("TOURNAMENTS", _subtitle(), "TOURNAMENTS")
	var body: VBoxContainer = frame["body"]
	var holder := HBoxContainer.new()
	UITheme.fill(holder)
	body.add_child(holder)
	var content: VBoxContainer = UITheme.scroll_body(holder)
	content.add_theme_constant_override("separation", 16)
	_new_warning = null
	_new_start = null
	if _tab == TAB_NEW:
		_build_new_tab(content)
	elif _tab == TAB_HISTORY:
		_build_history_tab(content)
	else:
		_build_active_tab(content)


func _subtitle() -> String:
	return "%s running  -  %d finished" % [UITheme.plural(Tournaments.get_active().size(), "tournament"), Tournaments.get_finished().size()]


func _on_tab_pressed(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_history_open = null
	_abandon_armed = false
	_build()


# --- Active Tournaments ---------------------------------------------------------------------------------

func _build_active_tab(content: VBoxContainer) -> void:
	var running: Array[Tournament] = Tournaments.get_active()
	if running.is_empty():
		content.add_child(_dim("No tournament is running. Start a knockout cup or a round-robin league on the New Tournament tab; its bouts are then booked from the Match Builder's Tournament Bout list, on whichever shows you like."))
		return
	var shown: Tournament = GameState.selected_tournament if running.has(GameState.selected_tournament) else running[0]
	if running.size() > 1:
		var picker := HFlowContainer.new()
		picker.add_theme_constant_override("h_separation", 10)
		picker.add_theme_constant_override("v_separation", 8)
		for t in running:
			var button := Button.new()
			button.text = "%s  (%s)" % [t.tournament_name, Tournaments.get_stage_text(t)]
			if t == shown:
				UITheme.make_primary(button)
			button.pressed.connect(_on_tournament_picked.bind(t))
			picker.add_child(button)
		content.add_child(picker)
	_build_detail(content, shown, true)


func _on_tournament_picked(t: Tournament) -> void:
	GameState.selected_tournament = t
	_abandon_armed = false
	_build()


## The read-out of one tournament: the summary, then the bracket or the tables and fixtures - and, while it is running (`live`), the bouts
## to book and the Abandon button.
func _build_detail(content: VBoxContainer, t: Tournament, live: bool) -> void:
	content.add_child(_build_summary(t))
	if t.is_league():
		for b in range(t.block_count):
			content.add_child(_build_table_card(t, Tournaments.BLOCK_NAMES[b]))
		var final_card: Control = _build_league_final(t)
		if final_card != null:
			content.add_child(final_card)
		content.add_child(_build_fixtures_card(t))
	else:
		content.add_child(_build_bracket_card(t))
	if live:
		content.add_child(_build_bouts_card(t))
		content.add_child(_build_actions(t))


func _build_summary(t: Tournament) -> Control:
	# (Phase 66) The tournament's name is the top bar's heading while it is being read, not a title on this card.
	# (Phase 68: the open tab is added to the subtitle by UIManager.get_context, from set_tab.)
	UIManager.set_context(t.tournament_name, _subtitle(), "Tournament")
	var hero: PanelContainer = UITheme.card("Hero")
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	hero.add_child(column)
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 10)
	badges.add_child(UITheme.badge(t.format, UITheme.TEAL))
	badges.add_child(UITheme.badge(t.status, _status_color(t.status)))
	if t.is_active():
		badges.add_child(UITheme.badge(Tournaments.get_stage_text(t), UITheme.BLUE))
	column.add_child(badges)
	column.add_child(UITheme.kv("Entrants", _describe_size(t)))
	column.add_child(UITheme.kv("Prize", Tournaments.describe_reward(t.title_reward)))
	column.add_child(UITheme.kv("Began", GameState.get_date_from_total_days(t.created_day)))
	if not t.is_active() and t.completed_day >= 0:
		column.add_child(UITheme.kv("Finished" if t.status == Tournament.COMPLETED else "Abandoned", GameState.get_date_from_total_days(t.completed_day)))
	if t.status == Tournament.COMPLETED:
		column.add_child(UITheme.kv("Winner", Personas.display(t.winner), UITheme.GOLD))
	return hero


func _describe_size(t: Tournament) -> String:
	if not t.is_league():
		return "%d, a knockout bracket of %s" % [t.size, UITheme.plural(Tournaments.get_round_count(t), "round")]
	if t.block_count == 1:
		return "%d in one block - everyone meets everyone once" % t.size
	var sizes: Array[String] = []
	for b in range(t.block_count):
		sizes.append(str(Tournaments.get_table(t, Tournaments.BLOCK_NAMES[b]).size()))
	return "%d in %d blocks (%s) - the block winners meet in a final" % [t.size, t.block_count, " and ".join(sizes)]


func _status_color(status: String) -> Color:
	if status == Tournament.COMPLETED:
		return UITheme.GREEN
	if status == Tournament.ABANDONED:
		return UITheme.RED
	return UITheme.GOLD


# --- The bracket ------------------------------------------------------------------------------------------

## One column per round, each bout centred against the two it is fed by (every column shares the first round's height and spreads its
## bouts evenly over it), then the winner.
func _build_bracket_card(t: Tournament) -> Control:
	var card: PanelContainer = UITheme.titled_card("Bracket")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var tree := HBoxContainer.new()
	tree.add_theme_constant_override("separation", 18)
	for round_index in range(Tournaments.get_round_count(t)):
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.custom_minimum_size = Vector2(210, 0)
		column.add_theme_constant_override("separation", 8)
		column.add_child(UITheme.caption(Tournaments.get_round_name(t, round_index)))
		for index in _bouts_in_round(t, round_index):
			var cell := VBoxContainer.new()
			cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
			cell.alignment = BoxContainer.ALIGNMENT_CENTER
			cell.add_child(_build_bout_box(t, index))
			column.add_child(cell)
		tree.add_child(column)
	var winner_column := VBoxContainer.new()
	winner_column.custom_minimum_size = Vector2(170, 0)
	winner_column.add_child(UITheme.caption("Winner"))
	var winner_cell := VBoxContainer.new()
	winner_cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	winner_cell.alignment = BoxContainer.ALIGNMENT_CENTER
	var winner_label := UITheme.label(Personas.display(t.winner) if t.winner != "" else "TBD", "H2")
	winner_label.add_theme_color_override("font_color", UITheme.GOLD if t.winner != "" else UITheme.TEXT_MUTED)
	winner_cell.add_child(winner_label)
	winner_column.add_child(winner_cell)
	tree.add_child(winner_column)
	body.add_child(tree)
	return card


func _bouts_in_round(t: Tournament, round_index: int) -> Array[int]:
	var found: Array[int] = []
	for i in range(t.bracket_matches.size()):
		var bout: Dictionary = t.bracket_matches[i]
		if String(bout["stage"]) == Tournaments.STAGE_BRACKET and int(bout["round"]) == round_index:
			found.append(i)
	found.sort_custom(func(a: int, b: int) -> bool: return int(t.bracket_matches[a]["slot"]) < int(t.bracket_matches[b]["slot"]))
	return found


## A bout as a small box: both names (the winner gold, the loser muted, "TBD" for a side still to be decided) and how it stands.
func _build_bout_box(t: Tournament, index: int) -> Control:
	var bout: Dictionary = t.bracket_matches[index]
	var box: PanelContainer = UITheme.card("CardAlt")
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	box.add_child(column)
	var done: bool = String(bout["status"]) == Tournaments.DONE
	for side in range(bout["sides"].size()):
		var entrant: String = String(bout["sides"][side])
		# (Phase 68) An undecided side names the bout that decides it ("Winner of Quarter Final 2").
		var line := UITheme.label(Personas.display(entrant) if entrant != "" else Tournaments.describe_bout_side(t, index, side), "H3" if entrant != "" else "Small")
		var color: Color = UITheme.TEXT
		if entrant == "":
			color = UITheme.TEXT_MUTED
		elif done:
			color = UITheme.GOLD if entrant == String(bout["winner"]) else UITheme.TEXT_MUTED
		line.add_theme_color_override("font_color", color)
		line.clip_text = true
		column.add_child(line)
	var status := UITheme.label(_bout_status(t, index), "Small")
	status.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD
	column.add_child(status)
	return box


## How a bout stands: decided (walkover, draw, rating, the show), booked (on which show), or not booked yet.
func _bout_status(t: Tournament, index: int) -> String:
	var bout: Dictionary = t.bracket_matches[index]
	if String(bout["status"]) == Tournaments.DONE:
		if bool(bout.get("walkover", false)):
			return "Walkover"
		var parts: Array[String] = []
		if bool(bout.get("draw", false)):
			parts.append("Draw")
		if float(bout.get("rating", 0.0)) > 0.0:
			parts.append(MatchEngine.format_star_rating(float(bout["rating"])))
		if String(bout.get("show_name", "")) != "":
			parts.append(String(bout["show_name"]))
		return "  -  ".join(parts) if not parts.is_empty() else "Decided"
	if not t.is_active():
		return "Never fought"
	# (Phase 68) A later round can be booked before its line-up is known (a one-night tournament).
	var booked: Show = Tournaments.find_booking(t, index)
	if booked != null:
		return "Booked: %s (%s)" % [booked.show_name, booked.get_scheduled_display()]
	if Array(bout["sides"]).has(""):
		return "Waiting on the round before"
	return "Not booked yet"


# --- League tables and fixtures -----------------------------------------------------------------------------

## A block's points table (P, W, L, D, PTS), sortable by clicking a heading; the official leader is in gold.
func _build_table_card(t: Tournament, block: String) -> Control:
	var card: PanelContainer = UITheme.titled_card("Points Table" if t.block_count == 1 else "Block %s - Points Table" % block)
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var official: Array[Dictionary] = Tournaments.get_table(t, block)
	var rows: Array[Dictionary] = []
	for i in range(official.size()):
		var row: Dictionary = official[i].duplicate()
		row["position"] = i + 1
		rows.append(row)
	if _sort_key != "position" or _sort_desc:
		rows.sort_custom(_compare_rows)
	var grid := GridContainer.new()
	grid.columns = TABLE_COLUMNS.size()
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 6)
	for column in TABLE_COLUMNS:
		var key: String = String(column[1])
		var heading := Button.new()
		heading.flat = true
		heading.alignment = HORIZONTAL_ALIGNMENT_LEFT
		heading.text = String(column[0]) + ((" v" if _sort_desc else " ^") if key == _sort_key else "")
		var meaning: String = String(column[2])
		if key == "points":
			meaning = "Points: %s for a win, %s for a draw" % [UITheme.plural(Tournaments.WIN_POINTS, "point"), UITheme.plural(Tournaments.DRAW_POINTS, "point")]
		heading.tooltip_text = "%s. Click to sort by it (again to reverse)." % meaning
		if key == _sort_key:
			heading.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
		heading.pressed.connect(_on_sort_pressed.bind(key))
		grid.add_child(heading)
	for row in rows:
		var leader: bool = int(row["position"]) == 1
		for column in TABLE_COLUMNS:
			var key: String = String(column[1])
			var cell: Label
			if key == "name":
				cell = UITheme.label(Personas.display(String(row["name"])), "H3")
			elif key == "points":
				cell = UITheme.label(str(row[key]), "H3")
			else:
				cell = UITheme.label(str(row[key]))
			if leader:
				cell.add_theme_color_override("font_color", UITheme.GOLD)
			grid.add_child(cell)
	body.add_child(grid)
	if t.is_active():
		body.add_child(_dim("The top of each block goes through to the final." if t.block_count > 1 else "The leader when every fixture is done wins it - level on points at the top means a tiebreak final between the top two."))
	return card


func _compare_rows(a: Dictionary, b: Dictionary) -> bool:
	if a[_sort_key] == b[_sort_key]:
		return int(a["position"]) < int(b["position"])
	if _sort_key == "name":
		return String(a["name"]) > String(b["name"]) if _sort_desc else String(a["name"]) < String(b["name"])
	return int(a[_sort_key]) > int(b[_sort_key]) if _sort_desc else int(a[_sort_key]) < int(b[_sort_key])


func _on_sort_pressed(key: String) -> void:
	if key == _sort_key:
		_sort_desc = not _sort_desc
	else:
		_sort_key = key
		# Numbers read best high to low (losses and the position low to high).
		_sort_desc = key != "name" and key != "position" and key != "losses"
	_build()


## A league's final (block winners, or a tiebreak), once it has one. Null otherwise.
func _build_league_final(t: Tournament) -> Control:
	for i in range(t.bracket_matches.size()):
		var bout: Dictionary = t.bracket_matches[i]
		if String(bout["stage"]) != Tournaments.STAGE_FINAL:
			continue
		var card: PanelContainer = UITheme.titled_card(String(bout.get("label", "Final")))
		var body: VBoxContainer = UITheme.card_body(card)
		var box: Control = _build_bout_box(t, i)
		box.custom_minimum_size = Vector2(320, 0)
		box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		body.add_child(box)
		return card
	return null


## Every league fixture, matchday by matchday, with its result or where it is booked.
func _build_fixtures_card(t: Tournament) -> Control:
	var card: PanelContainer = UITheme.titled_card("Fixtures")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 6)
	for round_index in range(Tournaments.get_round_count(t)):
		body.add_child(UITheme.caption(Tournaments.get_round_name(t, round_index)))
		for i in range(t.bracket_matches.size()):
			var bout: Dictionary = t.bracket_matches[i]
			if String(bout["stage"]) != Tournaments.STAGE_LEAGUE or int(bout["round"]) != round_index:
				continue
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			if t.block_count > 1:
				row.add_child(UITheme.badge("Block %s" % String(bout["block"]), UITheme.TEAL))
			var names := UITheme.label(Tournaments.describe_sides(bout), "H3")
			names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(names)
			var outcome: String = _bout_status(t, i)
			var done: bool = String(bout["status"]) == Tournaments.DONE
			if done and String(bout["winner"]) != "":
				outcome = "%s won  -  %s" % [Personas.display(String(bout["winner"])), outcome]
			var outcome_label := UITheme.label(outcome, "Small")
			outcome_label.add_theme_color_override("font_color", UITheme.GOLD_LIGHT if done else UITheme.TEXT_DIM)
			row.add_child(outcome_label)
			body.add_child(row)
	return card


# --- Bouts to book, walkovers and abandoning ------------------------------------------------------------------

func _build_bouts_card(t: Tournament) -> Control:
	var card: PanelContainer = UITheme.titled_card("Bouts to Book")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var pending: Array[int] = Tournaments.get_pending_matches(t)
	# (Phase 72) ...and any later bout still waiting on its line-up whose known wrestler can't go - they can be substituted already.
	for i in range(t.bracket_matches.size()):
		var sides: Array = t.bracket_matches[i]["sides"]
		if pending.has(i) or String(t.bracket_matches[i]["status"]) != Tournaments.PENDING or not sides.has(""):
			continue
		for side_name in sides:
			if Tournaments.is_unfit(String(side_name)):
				pending.append(i)
				break
	if pending.is_empty():
		body.add_child(_dim("Nothing to book until the bouts before are decided."))
		return card
	body.add_child(_dim("Book a bout on any upcoming show: open the show, Add Match to Card, and pick it from the Tournament Bout list at the top of the Match Builder. If one of them can't wrestle, substitute them or give the other a bye (or award a walkover by hand). For a one-night tournament, book the later rounds on the same card after the bouts that decide them - they show as \"Winner of ...\" and are filled in as the night goes."))
	for index in pending:
		body.add_child(_build_pending_row(t, index))
	return card


func _build_pending_row(t: Tournament, index: int) -> Control:
	var bout: Dictionary = t.bracket_matches[index]
	var row_card: PanelContainer = UITheme.card("CardAlt")
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	row_card.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	top.add_child(UITheme.badge(Tournaments.get_bout_label(t, index), UITheme.GOLD_LIGHT))
	var names := UITheme.label(Tournaments.describe_bout_sides(t, index), "H3")
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	var booked: bool = Tournaments.find_booking(t, index) != null
	var status := UITheme.label(_bout_status(t, index), "Small")
	status.add_theme_color_override("font_color", UITheme.GREEN if booked else UITheme.TEXT_DIM)
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(status)
	var walkover_link := LinkButton.new()
	walkover_link.text = "Award a walkover..."
	walkover_link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	walkover_link.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# (A walkover needs both wrestlers known.)
	walkover_link.visible = not Array(bout["sides"]).has("")
	top.add_child(walkover_link)
	column.add_child(top)
	# (Phase 72) Someone in it can't wrestle: substitute them, or give the other a bye.
	for side_name in bout["sides"]:
		var entrant: String = String(side_name)
		if not Tournaments.is_unfit(entrant):
			continue
		var emergency := HBoxContainer.new()
		emergency.add_theme_constant_override("separation", 12)
		var warning := UITheme.label("%s %s." % [Personas.display(entrant), Tournaments.describe_unfit(entrant)], "Small")
		warning.add_theme_color_override("font_color", UITheme.ORANGE)
		warning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		warning.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		emergency.add_child(warning)
		var substitute := Button.new()
		substitute.text = "Substitute..."
		substitute.tooltip_text = "Put someone fit in %s's place for the rest of the tournament (their bookings on upcoming shows follow)." % Personas.display(entrant)
		substitute.pressed.connect(_open_substitute_picker.bind(t, entrant))
		emergency.add_child(substitute)
		if Tournaments.check_bye(t, index) == "":
			var bye := Button.new()
			bye.text = "Grant Bye"
			bye.tooltip_text = "The other wrestler %s without a match; the booking comes off the card." % ("takes the points" if String(bout["stage"]) == Tournaments.STAGE_LEAGUE else "goes through")
			bye.pressed.connect(_on_bye_pressed.bind(t, index))
			emergency.add_child(bye)
		column.add_child(emergency)
	var walkover_row := HBoxContainer.new()
	walkover_row.add_theme_constant_override("separation", 10)
	walkover_row.visible = false
	for side_name in bout["sides"]:
		var button := Button.new()
		button.text = ("%s takes the points" if String(bout["stage"]) == Tournaments.STAGE_LEAGUE else "%s goes through") % Personas.display(String(side_name))
		button.tooltip_text = "Decide the bout without a match - for when the other can't wrestle (hurt, suspended, gone). A booking of it on an upcoming show becomes an ordinary match."
		button.pressed.connect(_on_walkover_pressed.bind(t, index, String(side_name)))
		walkover_row.add_child(button)
	column.add_child(walkover_row)
	walkover_link.pressed.connect(func(): walkover_row.visible = not walkover_row.visible)
	return row_card


## (Phase 72) The worker picker for a substitute: everyone Tournaments.check_substitute allows, opened against the one being replaced.
func _open_substitute_picker(t: Tournament, old_worker: String) -> void:
	var candidates: Array[Wrestler] = []
	for w in GameState.roster:
		if Tournaments.check_substitute(t, old_worker, w.wrestler_name) == "":
			candidates.append(w)
	if candidates.is_empty():
		UIManager.show_toast("Nobody on the roster is fit and eligible to step in.", true)
		return
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.worker_chosen.connect(_on_substitute_chosen.bind(t, old_worker))
	picker.open(candidates, null, "Substitute for %s in %s" % [Personas.display(old_worker), t.tournament_name], GameState.find_wrestler_anywhere(old_worker))


func _on_substitute_chosen(w: Wrestler, t: Tournament, old_worker: String) -> void:
	if w == null:
		return
	var problem: String = Tournaments.substitute_participant(t, old_worker, w.wrestler_name)
	if problem != "":
		UIManager.show_toast(problem, true)
		return
	UIManager.show_toast("%s replaces %s in %s." % [w.get_display_name(), Personas.display(old_worker), t.tournament_name])
	_build()


func _on_bye_pressed(t: Tournament, index: int) -> void:
	var problem: String = Tournaments.award_bye(t, index)
	if problem != "":
		UIManager.show_toast(problem, true)
		return
	UIManager.show_toast("Bye granted in the %s of %s." % [Tournaments.get_bout_label(t, index), t.tournament_name])
	_build()


func _on_walkover_pressed(t: Tournament, index: int, winner_name: String) -> void:
	var notes: Array[String] = Tournaments.record_walkover(t, index, winner_name)
	if notes.is_empty():
		var problem: String = Tournaments.check_walkover(t, index)
		UIManager.show_toast(problem if problem != "" else "That walkover can't be given.", true)
		return
	UIManager.show_toast(notes[-1].trim_prefix("Tournament: "))
	_build()


func _build_actions(t: Tournament) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var abandon := Button.new()
	abandon.text = ("Click again to abandon %s" % t.tournament_name) if _abandon_armed else "Abandon Tournament"
	abandon.tooltip_text = "Call the tournament off: nobody wins it, and its bouts still booked on upcoming shows become ordinary matches."
	UITheme.make_danger(abandon)
	abandon.pressed.connect(_on_abandon_pressed.bind(t))
	row.add_child(abandon)
	return row


func _on_abandon_pressed(t: Tournament) -> void:
	if not _abandon_armed:
		_abandon_armed = true
		_build()
		return
	_abandon_armed = false
	Tournaments.abandon(t)
	UIManager.show_toast("%s has been abandoned." % t.tournament_name)
	_build()


# --- Tournament History ------------------------------------------------------------------------------------

func _build_history_tab(content: VBoxContainer) -> void:
	if _history_open != null:
		var back := Button.new()
		back.text = "Back to the list"
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		back.pressed.connect(_close_history)
		content.add_child(back)
		_build_detail(content, _history_open, false)
		return
	var finished: Array[Tournament] = Tournaments.get_finished()
	if finished.is_empty():
		content.add_child(_dim("No tournament has finished yet. Completed and abandoned tournaments are kept here, brackets and tables and all."))
		return
	for t in finished:
		var row_card: PanelContainer = UITheme.card("CardAlt")
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		row_card.add_child(row)
		var left := VBoxContainer.new()
		left.add_theme_constant_override("separation", 4)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.add_child(UITheme.label(t.tournament_name, "H2"))
		var badges := HFlowContainer.new()
		badges.add_theme_constant_override("h_separation", 10)
		badges.add_child(UITheme.badge(t.status, _status_color(t.status)))
		badges.add_child(UITheme.badge(t.format, UITheme.TEAL))
		left.add_child(badges)
		var outcome: String = ("Won by %s" % Personas.display(t.winner)) if t.status == Tournament.COMPLETED else "Abandoned"
		left.add_child(UITheme.label("%s  -  %d entrants  -  %s to %s" % [
			outcome, t.size, GameState.get_date_from_total_days(t.created_day), GameState.get_date_from_total_days(t.completed_day)], "Dim"))
		row.add_child(left)
		var view := Button.new()
		view.text = "View"
		view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		view.pressed.connect(_open_history.bind(t))
		row.add_child(view)
		content.add_child(row_card)


func _open_history(t: Tournament) -> void:
	_history_open = t
	GameState.selected_tournament = t
	_build()


func _close_history() -> void:
	_history_open = null
	_build()


# --- New Tournament ------------------------------------------------------------------------------------------

func _build_new_tab(content: VBoxContainer) -> void:
	var card: PanelContainer = UITheme.titled_card("Start a Tournament")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	content.add_child(card)

	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "e.g. King of the Ring, G1 Climax"
	name_edit.text = _new_name
	name_edit.custom_minimum_size = Vector2(420, 0)
	name_edit.text_changed.connect(_on_name_changed)
	body.add_child(_labelled("Name", name_edit))

	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 14)
	var format_dropdown := OptionButton.new()
	for format_name in Tournament.FORMATS:
		format_dropdown.add_item(format_name)
	format_dropdown.select(maxi(Tournament.FORMATS.find(_new_format), 0))
	format_dropdown.item_selected.connect(_on_format_chosen)
	choices.add_child(_labelled("Format", format_dropdown))
	if _new_format == Tournament.SINGLE_ELIMINATION:
		var size_dropdown := OptionButton.new()
		for bracket_size in Tournaments.BRACKET_SIZES:
			size_dropdown.add_item("%d entrants" % bracket_size)
		size_dropdown.select(maxi(Tournaments.BRACKET_SIZES.find(_new_size), 0))
		size_dropdown.item_selected.connect(_on_bracket_size_chosen)
		choices.add_child(_labelled("Bracket", size_dropdown))
	else:
		var blocks_dropdown := OptionButton.new()
		blocks_dropdown.add_item("One block")
		blocks_dropdown.add_item("Two blocks (the block winners meet in a final)")
		blocks_dropdown.select(_new_blocks - 1)
		blocks_dropdown.item_selected.connect(_on_blocks_chosen)
		choices.add_child(_labelled("Blocks", blocks_dropdown))
		var size_spin := SpinBox.new()
		size_spin.min_value = Tournaments.BLOCK_MIN * _new_blocks
		size_spin.max_value = Tournaments.BLOCK_MAX * _new_blocks
		size_spin.value = _new_size
		size_spin.suffix = "entrants"
		size_spin.value_changed.connect(_on_league_size_changed)
		choices.add_child(_labelled("Field", size_spin))
	var rewards: Array[String] = _reward_options()
	var reward_dropdown := OptionButton.new()
	for reward in rewards:
		reward_dropdown.add_item(_reward_option_text(reward))
	reward_dropdown.select(maxi(rewards.find(_new_reward), 0))
	reward_dropdown.item_selected.connect(_on_reward_chosen.bind(rewards))
	choices.add_child(_labelled("Prize", reward_dropdown))
	body.add_child(choices)
	if _new_format == Tournament.SINGLE_ELIMINATION:
		body.add_child(_dim("A knockout bracket: lose once and you're out; the final's winner takes the prize. A knockout bout needs a winner - no time-limit draws."))
	else:
		body.add_child(_dim("A round-robin league: everyone in a block meets everyone else once - %s for a win, %s each for a time-limit draw. %s" % [
			UITheme.plural(Tournaments.WIN_POINTS, "point"), UITheme.plural(Tournaments.DRAW_POINTS, "point"),
			"The two block winners meet in a final." if _new_blocks > 1 else "The leader wins it; level on points at the top means a tiebreak final."]))

	var entrants_card: PanelContainer = UITheme.titled_card("Entrants")
	var entrants_body: VBoxContainer = UITheme.card_body(entrants_card)
	entrants_body.add_theme_constant_override("separation", 10)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	var count_label := UITheme.label("%d of %d chosen, seeded by popularity - the biggest names are kept apart as long as possible." % [_new_entrants.size(), _wanted_count()], "Dim")
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	header.add_child(count_label)
	var add_button := Button.new()
	add_button.text = "Add Entrant..."
	add_button.tooltip_text = "Pick entrants one at a time from the worker picker; it reopens after each pick until you press Back or the field is full."
	add_button.pressed.connect(_open_entrant_picker)
	header.add_child(add_button)
	var fill_button := Button.new()
	fill_button.text = "Fill with Top Stars"
	fill_button.tooltip_text = "Top the field up with your most popular wrestlers (fit ones first)."
	fill_button.pressed.connect(_fill_entrants)
	header.add_child(fill_button)
	var clear_button := Button.new()
	clear_button.text = "Clear"
	clear_button.pressed.connect(_clear_entrants)
	header.add_child(clear_button)
	entrants_body.add_child(header)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	var seeded: Array[String] = _seeded_entrants()
	for i in range(seeded.size()):
		var chip := Button.new()
		chip.text = "%d. %s  ×" % [i + 1, Personas.display(seeded[i])]
		var problem: String = MatchTypes.get_ringside_problem(GameState.get_wrestler_by_name(seeded[i]))
		chip.tooltip_text = ("Currently %s. " % problem if problem != "" else "") + "Click to take them out of the field."
		if problem != "":
			chip.add_theme_color_override("font_color", UITheme.ORANGE)
		chip.pressed.connect(_remove_entrant.bind(seeded[i]))
		flow.add_child(chip)
	if seeded.is_empty():
		flow.add_child(_dim("Nobody entered yet."))
	entrants_body.add_child(flow)
	content.add_child(entrants_card)

	_new_warning = UITheme.label(" ", "Small")
	_new_warning.autowrap_mode = TextServer.AUTOWRAP_WORD
	content.add_child(_new_warning)
	_new_start = Button.new()
	_new_start.text = "Start Tournament"
	_new_start.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UITheme.make_primary(_new_start)
	_new_start.pressed.connect(_start_tournament)
	content.add_child(_new_start)
	_refresh_new_state()


## The Start button and the line above it: what's still missing, or "Ready to start."
func _refresh_new_state() -> void:
	if _new_warning == null or _new_start == null:
		return
	var problem: String = _new_problem()
	_new_warning.text = problem if problem != "" else "Ready to start."
	_new_warning.add_theme_color_override("font_color", UITheme.RED if problem != "" else UITheme.GREEN)
	_new_start.disabled = problem != ""


func _new_problem() -> String:
	if _new_name.strip_edges() == "":
		return "Give the tournament a name."
	if _new_entrants.size() != _wanted_count():
		return "Pick %d entrants (you have %d)." % [_wanted_count(), _new_entrants.size()]
	return Tournaments.check_can_create(_new_name, _new_format, _seeded_entrants(), _new_reward, _blocks_for_format())


func _wanted_count() -> int:
	return _new_size


func _blocks_for_format() -> int:
	return _new_blocks if _new_format == Tournament.ROUND_ROBIN else 1


## The entrants in seed order: most popular first (then by name).
func _seeded_entrants() -> Array[String]:
	var seeded: Array[String] = _new_entrants.duplicate()
	seeded.sort_custom(func(a: String, b: String) -> bool:
		var wa: Wrestler = GameState.get_wrestler_by_name(a)
		var wb: Wrestler = GameState.get_wrestler_by_name(b)
		var pa: int = wa.popularity if wa != null else 0
		var pb: int = wb.popularity if wb != null else 0
		return pa > pb if pa != pb else a < b
	)
	return seeded


## "" (no prize), the briefcase, then every active singles title.
func _reward_options() -> Array[String]:
	var options: Array[String] = [Tournaments.REWARD_NONE, Tournaments.REWARD_BRIEFCASE]
	for title in GameState.titles:
		if title.is_active and not title.is_team_title():
			options.append(title.title_name)
	return options


func _reward_option_text(reward: String) -> String:
	if reward == Tournaments.REWARD_NONE:
		return "No prize - just the glory"
	if reward == Tournaments.REWARD_BRIEFCASE:
		return "A title-shot briefcase (any singles title)"
	for title in GameState.titles:
		if title.title_name == reward:
			return ("%s - crown a new champion (vacant)" % reward) if title.is_vacant else ("%s - a shot at the champion (%s)" % [reward, title.get_holder_display()])
	return reward


## Can this wrestler enter for the chosen prize? (A title prize needs everyone able to hold it.)
func _can_enter(w: Wrestler) -> bool:
	if _new_reward == Tournaments.REWARD_NONE or _new_reward == Tournaments.REWARD_BRIEFCASE:
		return true
	for title in GameState.titles:
		if title.title_name == _new_reward:
			return Divisions.can_hold(w, title)
	return true


func _on_name_changed(text: String) -> void:
	_new_name = text
	_refresh_new_state()


func _on_format_chosen(index: int) -> void:
	_new_format = Tournament.FORMATS[index]
	if _new_format == Tournament.SINGLE_ELIMINATION:
		if not Tournaments.BRACKET_SIZES.has(_new_size):
			_new_size = 8
	else:
		_new_size = clampi(_new_size, Tournaments.BLOCK_MIN * _new_blocks, Tournaments.BLOCK_MAX * _new_blocks)
	_trim_entrants()
	_build()


func _on_bracket_size_chosen(index: int) -> void:
	_new_size = Tournaments.BRACKET_SIZES[index]
	_trim_entrants()
	_build()


func _on_blocks_chosen(index: int) -> void:
	_new_blocks = index + 1
	_new_size = clampi(_new_size, Tournaments.BLOCK_MIN * _new_blocks, Tournaments.BLOCK_MAX * _new_blocks)
	_trim_entrants()
	_build()


func _on_league_size_changed(value: float) -> void:
	_new_size = int(value)
	_trim_entrants()
	_build()


func _on_reward_chosen(index: int, rewards: Array[String]) -> void:
	_new_reward = rewards[index]
	# Anyone who couldn't hold the prize title drops out of the field.
	var kept: Array[String] = []
	for entrant in _new_entrants:
		var w: Wrestler = GameState.get_wrestler_by_name(entrant)
		if w != null and _can_enter(w):
			kept.append(entrant)
	_new_entrants = kept
	_build()


## A smaller field drops the lowest seeds.
func _trim_entrants() -> void:
	if _new_entrants.size() <= _wanted_count():
		return
	var seeded: Array[String] = _seeded_entrants()
	_new_entrants = []
	for i in range(_wanted_count()):
		_new_entrants.append(seeded[i])


func _entrant_candidates() -> Array[Wrestler]:
	var candidates: Array[Wrestler] = []
	for w in GameState.roster:
		if not _new_entrants.has(w.wrestler_name) and _can_enter(w):
			candidates.append(w)
	return candidates


## "Add Entrant...": a worker picker of who could still enter. Each pick adds them and reopens it (quietly, `reopening`); Back stops, and so
## does a full field.
func _open_entrant_picker(reopening: bool = false) -> void:
	if _new_entrants.size() >= _wanted_count():
		if not reopening:
			UIManager.show_toast("The field is full (%d entrants). Click an entrant to take them out first." % _wanted_count())
		return
	var candidates: Array[Wrestler] = _entrant_candidates()
	if candidates.is_empty():
		if not reopening:
			UIManager.show_toast("Nobody else can enter.")
		return
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.worker_chosen.connect(_on_entrant_chosen)
	picker.open(candidates, null, "Add Entrant %d of %d" % [_new_entrants.size() + 1, _wanted_count()])


func _on_entrant_chosen(w: Wrestler) -> void:
	if w == null or _new_entrants.has(w.wrestler_name):
		return
	_new_entrants.append(w.wrestler_name)
	_build()
	_open_entrant_picker.call_deferred(true)


## "Fill with Top Stars": tops the field up with the most popular wrestlers who could enter - the fit ones first.
func _fill_entrants() -> void:
	var candidates: Array[Wrestler] = _entrant_candidates()
	candidates.sort_custom(func(a: Wrestler, b: Wrestler) -> bool:
		var a_fit: bool = MatchTypes.get_ringside_problem(a) == ""
		var b_fit: bool = MatchTypes.get_ringside_problem(b) == ""
		if a_fit != b_fit:
			return a_fit
		return a.popularity > b.popularity
	)
	for w in candidates:
		if _new_entrants.size() >= _wanted_count():
			break
		_new_entrants.append(w.wrestler_name)
	if candidates.is_empty():
		UIManager.show_toast("Nobody else can enter.")
	_build()


func _clear_entrants() -> void:
	_new_entrants.clear()
	_build()


func _remove_entrant(entrant: String) -> void:
	_new_entrants.erase(entrant)
	_build()


func _start_tournament() -> void:
	if _new_problem() != "":
		_refresh_new_state()
		return
	var entrants: Array[String] = _seeded_entrants()
	var t: Tournament = null
	if _new_format == Tournament.SINGLE_ELIMINATION:
		t = Tournaments.create_single_elimination(_new_name, entrants, _new_reward)
	else:
		t = Tournaments.create_round_robin(_new_name, entrants, _new_reward, _new_blocks)
	if t == null:
		UIManager.show_toast("The tournament couldn't be started.", true)
		return
	GameState.selected_tournament = t
	UIManager.show_toast("%s is under way: book its bouts from the Match Builder's Tournament Bout list." % t.tournament_name)
	_new_name = ""
	_new_entrants = []
	_new_reward = Tournaments.REWARD_NONE
	_tab = TAB_ACTIVE
	UIManager.set_tab(scene_file_path, _tab)
	_build()


# --- Helpers ------------------------------------------------------------------------------------------------

## A dim caption over a control, in a column that shares the row.
func _labelled(caption: String, control: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_child(UITheme.label(caption, "Dim"))
	column.add_child(control)
	return column


func _dim(text: String) -> Label:
	var line := UITheme.label(text, "Dim")
	line.autowrap_mode = TextServer.AUTOWRAP_WORD
	line.custom_minimum_size = Vector2(700, 0)
	return line
