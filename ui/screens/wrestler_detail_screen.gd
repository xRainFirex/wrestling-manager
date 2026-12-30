extends Control

## Attach to WrestlerDetailScreen root. Reads GameState.selected_wrestler and builds a LOCKED-FRAME profile (see UITheme.locked_page): a fixed profile strip
## (the name - the one page that repeats the top bar's heading -, portrait, badges, ratings, quick facts) over FOLDER TABS joined to one large panel
## (UITheme.folder_tabs), whose content scrolls on its own. The tabs (TABS_YOURS for your own wrestlers):
##   Overview             - the attributes and status, moves, recent matches, affiliations; a banner for someone not on your roster
##   Gimmick & Personas   - the character, ring name and alter-egos
##   Contract & Promises  - the deal, how they feel about you, promises, negotiating, release
##   Relationships        - friends and enemies, mentorship, family
##   Career History       - matches, record and title reigns
## Anyone not on your roster (an alumnus, a relative elsewhere) is shown read-only with TABS_OTHERS. The whole page is rebuilt by _build_profile() (after a
## button changes something); switching tab rebuilds only the body (_show_tab). The top bar shows who this is (Breadcrumb).

## (After phase 99) REPORT: the written report (Reports.write) - your Head Trainer's on one of yours, your Scout's on anyone else. For
## someone you haven't signed, the header's ratings and the Overview's attributes show what the scouts know (Scouting - bands or "???" with the
## fog on; the physical side is always visible), the Overview adds Scouting and Deal cards, and the top strip has their actions
## (Talk Terms / Book Tryout for a free agent, Approach for a rival's wrestler, Shortlist for either) - so this page is also the free
## agent's scouting page.
const TABS_YOURS: Array[String] = ["Overview", "Report", "Gimmick & Personas", "Contract & Promises", "Relationships", "Career History"]
const TABS_OTHERS: Array[String] = ["Overview", "Report", "Relationships", "Career History"]
const PATH: String = "res://ui/screens/wrestler_detail_screen.tscn"

@onready var page: VBoxContainer = $Page

var _tab: String = "Overview"
var _body: VBoxContainer = null      # the tab body, rebuilt on a tab change


func _ready() -> void:
	_build_profile()


func _get_tabs(w: Wrestler) -> Array[String]:
	return TABS_YOURS if GameState.roster.has(w) else TABS_OTHERS


## Rebuilds the whole page (the hero card, the tab bar and the current tab).
func _build_profile() -> void:
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()

	var w: Wrestler = GameState.selected_wrestler
	if w == null:
		page.add_child(UITheme.label("No wrestler selected.", "Dim"))
		return

	var tabs: Array[String] = _get_tabs(w)
	_tab = UIManager.get_tab(scene_file_path, tabs[0])
	if not tabs.has(_tab):
		_tab = tabs[0]
	# The top bar says who this is (see Breadcrumb) - and, unlike other pages, the profile card names them too (it's their page). Below it,
	# FOLDER TABS (UITheme.folder_tabs): the tabs are joined to one large panel, and switching swaps only the panel's content.
	var crumb: Dictionary = Breadcrumb.for_wrestler(w)
	var frame: Dictionary = UITheme.locked_page(crumb["title"], crumb["subtitle"], [], "", Callable(), crumb["category"])
	var frame_page: VBoxContainer = frame["page"]
	frame_page.add_child(_build_header(w))
	frame_page.move_child(frame_page.get_child(frame_page.get_child_count() - 1), 0)
	page.add_child(frame_page)
	var folder: Dictionary = UITheme.folder_tabs(tabs, _tab, _on_tab_chosen)
	(frame["body"] as VBoxContainer).add_child(folder["root"])
	# (Step 4) The page's buttons sit at the right end of the tab strip, not on a row of their own: (phase 89) Previous / Next through the
	# Roster table's order, and (after phase 99) what you can do about someone who isn't yours.
	_add_sequence_nav(folder["trailing"], w)
	_add_outsider_actions(folder["trailing"], w)
	_body = folder["body"]
	_show_tab()


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_show_tab()


# --- Previous / Next (phase 89) ---------------------------------------------------------------------------

## "‹  7 of 32  ›" in the top strip, for one of your own wrestlers: the Roster table's current order (RosterScreen.get_profile_sequence -
## its sort and division filter), wrapping round at both ends. The arrow keys do the same (_unhandled_key_input).
func _add_sequence_nav(actions: HBoxContainer, w: Wrestler) -> void:
	var sequence: Array[Wrestler] = RosterScreen.get_profile_sequence(w)
	var index: int = sequence.find(w)
	if index < 0 or sequence.size() < 2:
		return
	var previous: Wrestler = sequence[(index - 1 + sequence.size()) % sequence.size()]
	var following: Wrestler = sequence[(index + 1) % sequence.size()]
	var back_button := Button.new()
	back_button.text = "‹  Previous"
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.tooltip_text = "Previous: %s  (Up / Left arrow)" % previous.get_display_name()
	back_button.pressed.connect(_step.bind(-1))
	actions.add_child(back_button)
	var position_label := UITheme.label("%d of %d" % [index + 1, sequence.size()], "Dim")
	position_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	position_label.tooltip_text = "Their place in the Roster table's order (sort it there by clicking a column)."
	position_label.mouse_filter = Control.MOUSE_FILTER_PASS
	actions.add_child(position_label)
	var next_button := Button.new()
	next_button.text = "Next  ›"
	next_button.focus_mode = Control.FOCUS_NONE
	next_button.tooltip_text = "Next: %s  (Down / Right arrow)" % following.get_display_name()
	next_button.pressed.connect(_step.bind(1))
	actions.add_child(next_button)


## Moves `delta` places through the sequence (wrapping round), keeps the tab (UIManager's remembered tab), and rebuilds in place - the
## history entry follows (UIManager.retarget_current), so Back still leaves the profile rather than stepping through everyone seen.
func _step(delta: int) -> void:
	var w: Wrestler = GameState.selected_wrestler
	var sequence: Array[Wrestler] = RosterScreen.get_profile_sequence(w)
	var index: int = sequence.find(w)
	if index < 0 or sequence.size() < 2:
		return
	GameState.selected_wrestler = sequence[(index + delta + sequence.size()) % sequence.size()]
	UIManager.retarget_current()
	_build_profile()


## Arrow keys step through the sequence - unless something is typing or picking (a LineEdit, TextEdit, list or drop-down has focus) or an
## overlay (a modal, a popup window) is open over the page.
func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or not is_visible_in_tree():
		return
	var key: Key = (event as InputEventKey).keycode
	var delta: int = -1 if key in [KEY_UP, KEY_LEFT] else (1 if key in [KEY_DOWN, KEY_RIGHT] else 0)
	if delta == 0 or not GameState.roster.has(GameState.selected_wrestler):
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit or focus is Tree or focus is ItemList or focus is OptionButton or focus is SpinBox:
		return
	if _overlay_open():
		return
	get_viewport().set_input_as_handled()
	_step(delta)


func _overlay_open() -> bool:
	var host: Control = UIManager.overlay_host
	if is_instance_valid(host):
		for child in host.get_children():
			if child is OverlayPanel and (child as Control).visible:
				return true
	for window in get_tree().root.get_children():
		if window is Window and (window as Window).visible:
			return true
	for child in get_children():
		if child is Window and (child as Window).visible:
			return true
	return false


func _show_tab() -> void:
	var w: Wrestler = GameState.selected_wrestler
	if w == null or _body == null:
		return
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var inner: VBoxContainer = UITheme.scroll_body(_body)
	inner.add_theme_constant_override("separation", 24)
	match _tab:
		"Overview":
			_build_overview_tab(inner, w)
		"Report":
			inner.add_child(_build_report(w))
		"Gimmick & Personas":
			inner.add_child(_columns([_build_character_card(w), _build_personas_card(w)]))
			# (Phase 84) What they will and won't do in the ring.
			inner.add_child(_build_boundaries_card(w))
		"Contract & Promises":
			inner.add_child(_columns([_build_contract_card(w), _build_feelings_card(w), _build_promises_card(w)]))
			inner.add_child(_build_release_row(w))
		"Relationships":
			_build_relationships_tab(inner, w)
		"Career History":
			inner.add_child(_columns([_build_career_history_section(w), _build_title_history_section(w)]))


## Cards side by side, sharing the width equally.
func _columns(cards: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for card in cards:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(card)
	return row


## (Step 4 of the look-and-feel plan) The attribute block across the top (the user: attributes are "something the player wants to see
## as soon as they see a wrestler"), with Status beside it for one of yours, then THREE COLUMNS beneath: their moves and title history;
## their recent matches; their affiliations and strongest bonds. Someone not on your roster: where they are and what your scouts know;
## the deal and their moves; their recent matches and affiliations. Fog of war masks the attributes for someone not fully scouted.
func _build_overview_tab(inner: VBoxContainer, w: Wrestler) -> void:
	inner.add_child(_build_attributes_section(w))
	var left: Array = []
	var middle: Array = []
	var right: Array = []
	if not GameState.roster.has(w):
		left.append(_build_where_banner(w))
		# (Phase 61) one of yours away on loan, or a rival's wrestler you could borrow.
		if w.loan_direction == "out":
			left.append(UITheme.label("%s. They come back to your roster when it ends." % Contracts.describe_loan(w), "H3"))
		elif Bidding.is_rival_talent(w) and not w.retired:
			var borrow := Button.new()
			borrow.text = "Ask to borrow them on loan..."
			borrow.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			borrow.pressed.connect(_open_loan.bind(w, "in"))
			left.append(borrow)
		# (After phase 99) A free agent or a rival's wrestler: what your scouts know, and what it would take to sign them.
		if not w.retired and (GameState.free_agents.has(w) or Bidding.is_rival_talent(w)):
			left.append(_build_scouting_card(w))
			middle.append(_build_deal_card(w))
		middle.append(_build_moves_card(w))
		right.append(_build_recent_matches_card(w))
		right.append(_build_affiliations_card(w))
	else:
		left.append(_build_moves_card(w))
		left.append(_build_title_history_section(w))
		middle.append(_build_recent_matches_card(w))
		right.append(_build_affiliations_card(w))
		var bonds: Control = _build_bonds_summary(w)
		if bonds != null:
			right.append(bonds)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for stack in [left, middle, right]:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 20)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for item in stack:
			column.add_child(item)
		columns.add_child(column)
	inner.add_child(columns)


## (Step 4) Their last few matches on your shows (and the record overall): when, the result, who against, and the rating.
const RECENT_MATCHES_SHOWN: int = 6


func _build_recent_matches_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("Recent Matches")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	body.add_child(UITheme.kv("Record", "%d wins, %d losses, %d draws in %s" % [w.career_wins, w.career_losses, w.career_draws, UITheme.plural(w.career_matches, "match")]))
	var shown: int = 0
	for i in range(GameState.events.size() - 1, -1, -1):
		var show_entry: Show = GameState.events[i]
		if not show_entry.is_completed:
			continue
		for match_entry in show_entry.matches:
			if shown >= RECENT_MATCHES_SHOWN:
				break
			var sides: Array = match_entry.get("sides", [])
			var mine: int = -1
			for s in range(sides.size()):
				if (sides[s] as Array).has(w.wrestler_name):
					mine = s
			if mine < 0 or not match_entry.has("rating"):
				continue
			var winner: int = int(match_entry.get("winner_side", -1))
			var outcome: String = "Draw" if winner < 0 else ("Won" if winner == mine else "Lost")
			var opponents: Array[String] = []
			for s in range(sides.size()):
				if s != mine:
					for opponent in sides[s]:
						opponents.append(String(opponent))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			var result_label := UITheme.label(outcome, "H3")
			result_label.add_theme_color_override("font_color", UITheme.GREEN if outcome == "Won" else (UITheme.RED if outcome == "Lost" else UITheme.TEXT_DIM))
			result_label.custom_minimum_size.x = 70
			row.add_child(result_label)
			var line := UITheme.label("vs %s" % ", ".join(PackedStringArray(opponents)))
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			line.clip_text = true
			line.tooltip_text = "%s - %s" % [show_entry.show_name, show_entry.get_scheduled_display()]
			line.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_child(line)
			row.add_child(UITheme.label(MatchEngine.format_star_rating(float(match_entry["rating"]), false), "Small"))
			body.add_child(row)
			shown += 1
		if shown >= RECENT_MATCHES_SHOWN:
			break
	if shown == 0:
		body.add_child(UITheme.label("No matches on your shows yet.", "Dim"))
	return card


## (Step 4) Their strongest friendships and feuds at a glance (the Relationships tab has them all); null when they have none.
func _build_bonds_summary(w: Wrestler) -> Control:
	var bonds: Array[Dictionary] = Relationships.get_bonds(w, 1)
	if bonds.is_empty():
		return null
	var card: PanelContainer = UITheme.titled_card("Closest Bonds")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 6)
	for entry in bonds.slice(0, 4):
		var value: int = int(entry["v"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var who := UITheme.label(String(entry["name"]))
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(who)
		var word := UITheme.label(Relationships.get_word(value), "Small")
		word.add_theme_color_override("font_color", Relationships.get_tier_color(value))
		row.add_child(word)
		body.add_child(row)
	var all_link := LinkButton.new()
	all_link.text = "All relationships"
	all_link.pressed.connect(_jump_to_tab.bind("Relationships"))
	body.add_child(all_link)
	return card


## Opens another tab from a link on this page - the whole page is rebuilt so the folder tab lights up too.
func _jump_to_tab(tab_name: String) -> void:
	UIManager.set_tab(scene_file_path, tab_name)
	_build_profile()


func _build_relationships_tab(inner: VBoxContainer, w: Wrestler) -> void:
	var yours: bool = GameState.roster.has(w)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 24)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 24)
	if not Relationships.get_bonds(w, 1).is_empty():
		left.add_child(_build_relationships_card(w, yours))
	if yours:
		var mentor_card: Control = _build_mentor_card(w)
		if mentor_card != null:
			left.add_child(mentor_card)
	if Families.has_relatives(w):
		right.add_child(_build_family_card(w))
	if left.get_child_count() == 0 and right.get_child_count() == 0:
		inner.add_child(UITheme.label("No known friends, enemies or relatives.", "Dim"))
		return
	inner.add_child(_columns([left, right]))

# --- Someone who isn't yours: actions, scouting and the deal (after phase 99) -------------------------------------

## Top-strip actions: Talk Terms and Book Tryout for a free agent, Approach for a rival's wrestler, and Shortlist for either.
func _add_outsider_actions(actions: HBoxContainer, w: Wrestler) -> void:
	if w.retired or GameState.roster.has(w):
		return
	var free: bool = GameState.free_agents.has(w)
	var rival: bool = Bidding.is_rival_talent(w)
	if not free and not rival:
		return
	var key: String = "w:%s" % w.wrestler_name
	var star := Button.new()
	star.name = "Shortlist"
	star.focus_mode = Control.FOCUS_NONE
	star.text = "★ Shortlisted" if TalentMarket.is_shortlisted(key) else "☆ Shortlist"
	star.pressed.connect(func():
		if TalentMarket.toggle_shortlist(key) == "full":
			UIManager.show_toast("Your shortlist is full (%d) - take someone off first." % TalentMarket.SHORTLIST_MAX, true)
		_build_profile()
	)
	actions.add_child(star)
	if free:
		var tryout := Button.new()
		tryout.name = "BookTryout"
		tryout.text = "Book Tryout"
		tryout.focus_mode = Control.FOCUS_NONE
		var prestige: String = Tryouts.get_prestige_refusal(w)
		tryout.disabled = prestige != ""
		tryout.tooltip_text = prestige if prestige != "" else "A one-off dark match, paid at their usual rate, to see them work before you sign anything."
		tryout.pressed.connect(_open_tryout.bind(w))
		actions.add_child(tryout)
		var talk := Button.new()
		talk.name = "TalkTerms"
		talk.text = "Talk Terms"
		talk.focus_mode = Control.FOCUS_NONE
		UITheme.make_primary(talk)
		var problem: String = _signing_problem(w)
		talk.disabled = problem != ""
		talk.tooltip_text = problem if problem != "" else "Open contract talks."
		talk.pressed.connect(_open_signing.bind(w))
		actions.add_child(talk)
	else:
		var approach := Button.new()
		approach.name = "Approach"
		approach.text = "Approach"
		approach.focus_mode = Control.FOCUS_NONE
		UITheme.make_primary(approach)
		var poach_problem: String = Bidding.check_can_poach(w)
		approach.disabled = poach_problem != ""
		approach.tooltip_text = poach_problem if poach_problem != "" else "%s. Buyout to %s: %s." % [Bidding.describe_poach_window(w), w.employer, UITheme.money(Bidding.get_buyout_fee(w))]
		approach.pressed.connect(func():
			var popup := ContractPopup.new()
			add_child(popup)
			popup.agreed.connect(_build_profile)
			popup.open_poach(w)
		)
		actions.add_child(approach)
		# (Phase 114) Or swap one of yours for them (Bidding.trade).
		var trade := Button.new()
		trade.name = "OfferTrade"
		trade.text = "Offer a Trade..."
		trade.focus_mode = Control.FOCUS_NONE
		trade.tooltip_text = "One of yours for %s, straight up - %s wants about %d%% of their value back." % [w.wrestler_name, w.employer, int(round(Bidding.TRADE_PREMIUM * 100.0))]
		trade.pressed.connect(_open_trade.bind(w))
		actions.add_child(trade)


## (Phase 114) Picks one of yours to trade for a rival's wrestler: your roster, best value first, each marked with whether the rival
## would take them (Bidding.check_trade - the reason in the tooltip).
func _open_trade(theirs: Wrestler) -> void:
	var popup := PopupPanel.new()
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(640, 0)
	popup.add_child(box)
	box.add_child(UITheme.label("Trade for %s" % theirs.wrestler_name, "H2"))
	box.add_child(UITheme.label("Who would you give %s for them? They keep their deal; yours leaves on theirs." % theirs.employer, "Dim"))
	var tree := Tree.new()
	tree.columns = 3
	tree.hide_root = true
	tree.column_titles_visible = true
	for i in range(3):
		tree.set_column_title(i, ["Wrestler", "Popularity", "Would they accept?"][i])
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
	tree.set_column_custom_minimum_width(0, 260)
	tree.custom_minimum_size = Vector2(0, 380)
	var root: TreeItem = tree.create_item()
	var ranked: Array[Wrestler] = GameState.roster.duplicate()
	ranked.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return Bidding.get_value(a) > Bidding.get_value(b))
	for mine in ranked:
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, mine)
		item.set_text(0, mine.wrestler_name)
		item.set_text(1, GameState.get_reputation_tier(mine.popularity))
		var problem: String = Bidding.check_trade(theirs, mine)
		item.set_text(2, "Yes" if problem == "" else "No")
		item.set_custom_color(2, UITheme.GREEN if problem == "" else UITheme.TEXT_DIM)
		item.set_tooltip_text(2, problem if problem != "" else "%s would take this deal." % theirs.employer)
	box.add_child(tree)
	var note := UITheme.label("Pick someone.", "Small")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(note)
	var go := Button.new()
	go.text = "Make the trade"
	UITheme.make_primary(go)
	go.disabled = true
	box.add_child(go)
	tree.item_selected.connect(func() -> void:
		var mine: Wrestler = tree.get_selected().get_metadata(0)
		var problem: String = Bidding.check_trade(theirs, mine)
		note.text = problem if problem != "" else "%s for %s: %s agrees." % [mine.wrestler_name, theirs.wrestler_name, theirs.employer]
		go.disabled = problem != ""
	)
	go.pressed.connect(func() -> void:
		var mine: Wrestler = tree.get_selected().get_metadata(0)
		var error: String = Bidding.trade(theirs, mine)
		if error != "":
			note.text = error
			return
		popup.hide()
		UIManager.show_toast("%s joins you; %s goes to %s." % [theirs.wrestler_name, mine.wrestler_name, Rivals.find(mine.employer).rival_name if Rivals.find(mine.employer) != null else "them"], false)
		GameState.selected_wrestler = theirs
		_build_profile()
	)
	add_child(popup)
	popup.popup_centered()


## Why a free agent can't be signed right now ("" if they can).
func _signing_problem(w: Wrestler) -> String:
	var refusal: String = Contracts.get_refusal(w)
	if refusal != "":
		return refusal
	if not FreeAgency.has_free_spot():
		return "Your roster is full - release someone first."
	if GameState.finances.balance < FreeAgency.get_signing_fee(w, Contracts.get_floor(w, 2)):
		return "You can't afford the signing fee."
	return ""


## Contract talks with a free agent; signed, the page becomes their (now your) profile.
func _open_signing(w: Wrestler) -> void:
	var popup := ContractPopup.new()
	add_child(popup)
	popup.agreed.connect(_build_profile)
	popup.open_wrestler(w, true)


func _open_tryout(w: Wrestler) -> void:
	var popup := TryoutPopup.new()
	add_child(popup)
	popup.booked.connect(func():
		Scouting.on_tryout_booked(w)
		_build_profile()
	)
	popup.open(w)


## How much your scouts know (a depth badge and bar), who is on it, and Assign Scout (free agents only - Scouting's rule).
func _build_scouting_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("Scouting")
	var body: VBoxContainer = UITheme.card_body(card)
	var known: int = Scouting.get_knowledge(w)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var depth: String = Scouting.get_depth_label(known)
	var depth_colors: Dictionary = {"None": UITheme.TEXT_MUTED, "Rumoured": UITheme.ORANGE, "Scouted": UITheme.BLUE, "Verified": UITheme.GREEN}
	var badge: Control = UITheme.badge(depth if Scouting.is_fog_active() else "Fog off", depth_colors.get(depth, UITheme.GREEN) if Scouting.is_fog_active() else UITheme.GREEN)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var bar: Control = UITheme.stat_bar(float(known), 240.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	body.add_child(row)
	if GameState.free_agents.has(w):
		var assign := Button.new()
		assign.name = "AssignScout"
		assign.text = "Assign Scout"
		assign.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var problem: String = Scouting.get_assign_problem(w)
		assign.disabled = problem != ""
		assign.tooltip_text = problem if problem != "" else "Put a free Scout on them: %d-%d%% more is learnt each week." % [Scouting.WEEKLY_MIN, Scouting.WEEKLY_MAX]
		assign.pressed.connect(func():
			var scout: String = Scouting.assign_scout(w)
			if scout != "":
				UIManager.show_toast("%s is now scouting %s." % [scout, w.wrestler_name])
				_build_profile()
		)
		body.add_child(assign)
		var scout_name: String = Scouting.get_assigned_scout(w)
		var line: String = "%s is scouting them - more each week." % scout_name if scout_name != "" else problem
		if line != "":
			var note := UITheme.label(line, "Small")
			note.add_theme_color_override("font_color", UITheme.TEAL if scout_name != "" else UITheme.TEXT_DIM)
			note.autowrap_mode = TextServer.AUTOWRAP_WORD
			body.add_child(note)
	else:
		var note := UITheme.label("Scouts are only sent after free agents; an open tryout camp or a territory scout can't see a rival's contracted talent either.", "Small")
		note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		body.add_child(note)
	return card


## What signing them would take: interest, opinion, the ask (or their deal and buyout with a rival), any rival bid, the work visa.
func _build_deal_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("The Deal")
	var body: VBoxContainer = UITheme.card_body(card)
	var interest: int = TalentMarket.get_wrestler_interest(w)
	if GameState.free_agents.has(w):
		body.add_child(UITheme.kv("Interest in you", TalentMarket.get_interest_word(interest), TalentMarket.get_interest_color(interest)))
		body.add_child(UITheme.kv("Asking about", "%s a show for a 2-year deal" % UITheme.money(Contracts.get_ask(w, 2))))
		var bid: Dictionary = Bidding.get_best(w)
		if not bid.is_empty():
			body.add_child(UITheme.kv("Rival bid", Bidding.describe(bid), UITheme.ORANGE))
		if Contracts.get_refusal(w) == "":
			body.add_child(UITheme.kv("Talks", Contracts.get_negotiation_mood_text(w)))
	else:
		body.add_child(UITheme.kv("Under contract", "%s - %s deal, ends in %s" % [w.employer, w.contract_type.to_lower(), Contracts.describe_weeks(w.contract_weeks_remaining)]))
		var window: String = Bidding.describe_poach_window(w)
		body.add_child(UITheme.kv("Approach", window if Bidding.is_poachable(w) else "Not yet", UITheme.GREEN if Bidding.is_poachable(w) else UITheme.TEXT_DIM))
		body.add_child(UITheme.kv("Buyout", UITheme.money(Bidding.get_buyout_fee(w))))
		# (Phase 120) How they are used there, and how they feel about it (if your scouts know them).
		var employer: Rival = Bidding.get_employer(w)
		if employer != null and w.loan_direction != "out":
			var mood: String = RivalLife.describe_mood(employer, w)
			body.add_child(UITheme.kv("Used there", RivalLife.describe_work(employer, w)))
			body.add_child(UITheme.kv("Mood there", mood if mood != "?" else "Your scouts don't know", RivalLife.get_mood_color(mood)))
	body.add_child(UITheme.kv("Opinion of you", Contracts.get_opinion_word(w.opinion_of_you), UITheme.tier_color(clampi(int(w.opinion_of_you / 20.0), 0, 4))))
	if TalentMarket.needs_visa(w.nationality):
		body.add_child(UITheme.kv("Work visa", "Needed - %s, about %d days" % [UITheme.money(TalentMarket.get_visa_fee()), TalentMarket.get_visa_days(w.nationality)], UITheme.ORANGE))
	body.add_child(UITheme.kv("Lives in", Contracts.get_home_region(w)))
	return card


## The Report tab: the written report (Reports.write) as a document - title, who filed it and how sure they are, a summary, then a section
## per heading in two columns, and the verdict at the foot.
func _build_report(w: Wrestler) -> Control:
	var report: Dictionary = Reports.write(w)
	var card: PanelContainer = UITheme.card()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	card.add_child(body)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 2)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(UITheme.caption(String(report["title"])))
	titles.add_child(UITheme.label(String(report["author_line"]), "Dim"))
	head.add_child(titles)
	if String(report["confidence"]) != "":
		var confidence := UITheme.label(String(report["confidence"]), "Small")
		confidence.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		confidence.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(confidence)
	body.add_child(head)
	body.add_child(HSeparator.new())
	var summary := UITheme.label(String(report["summary"]))
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(summary)

	var sections: Array = report["sections"]
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 40)
	var halves: Array[VBoxContainer] = [VBoxContainer.new(), VBoxContainer.new()]
	for half in halves:
		half.add_theme_constant_override("separation", 18)
		half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(half)
	for i in range(sections.size()):
		var section: Dictionary = sections[i]
		var block := VBoxContainer.new()
		block.add_theme_constant_override("separation", 6)
		var heading := UITheme.caption(String(section["title"]))
		var heading_color: Color = UITheme.GREEN if section["title"] == "Strengths" else (UITheme.ORANGE if section["title"] == "Weaknesses" else UITheme.GOLD_LIGHT)
		heading.add_theme_color_override("font_color", heading_color)
		block.add_child(heading)
		for line_text in section["lines"]:
			var line := UITheme.label("•  " + String(line_text))
			line.autowrap_mode = TextServer.AUTOWRAP_WORD
			block.add_child(line)
		halves[i % 2].add_child(block)
	body.add_child(columns)
	body.add_child(HSeparator.new())
	var verdict_box := VBoxContainer.new()
	verdict_box.add_theme_constant_override("separation", 4)
	verdict_box.add_child(UITheme.caption("Recommendation" if report["kind"] == "scout" else "Card position"))
	var verdict := UITheme.label(String(report["verdict"]), "H3")
	verdict.add_theme_color_override("font_color", UITheme.GOLD)
	verdict.autowrap_mode = TextServer.AUTOWRAP_WORD
	verdict_box.add_child(verdict)
	body.add_child(verdict_box)
	return card


# --- Hero card -----------------------------------------------------------------

## (Step 4 of the look-and-feel plan, from the user: "a lot of empty space not being used") A COMPACT HEADER: a smaller portrait, the
## name block (name, real name, nickname, tags, gimmick and nationality) and, filling the rest of the width, a grid of the facts that
## matter at a glance (_build_fact_grid) - where the old hero card had a void between the name and the ratings.
func _build_header(w: Wrestler) -> Control:
	var hero: PanelContainer = UITheme.card("Card")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	hero.add_child(row)

	row.add_child(_build_portrait(w))

	# --- Name, nickname, badges, gimmick ---
	var name_column := VBoxContainer.new()
	name_column.add_theme_constant_override("separation", 6)
	name_column.custom_minimum_size.x = 520
	name_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# What the fans call them - the one page that repeats the top bar's heading (other pages leave it to the top bar since phase 66);
	# then their real name when it is different (see Personas).
	var name_label := UITheme.label(w.get_display_name(), "H1")
	name_column.add_child(name_label)
	if w.get_display_name() != w.wrestler_name:
		name_column.add_child(UITheme.label("Real name: %s" % w.wrestler_name, "Dim"))
	if w.nickname != "":
		var nickname_label := UITheme.label("\"%s\"" % w.nickname.replace("\"", ""), "H3")
		nickname_label.add_theme_color_override("font_color", UITheme.GOLD)
		name_column.add_child(nickname_label)

	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 10)
	badges.add_theme_constant_override("v_separation", 8)
	badges.add_child(UITheme.badge(w.disposition, UITheme.disposition_color(w.disposition)))
	badges.add_child(UITheme.badge(w.get_weight_class(), UITheme.TEXT_DIM))
	if Brands.is_split() and GameState.roster.has(w) and Brands.get_brand(w.brand) != null:
		badges.add_child(UITheme.badge(w.brand, Brands.get_color(w.brand)))
	if Resistance.is_walked_out(w):
		badges.add_child(UITheme.badge("Walked out - %s left" % UITheme.plural(Resistance.get_walkout_days_left(w), "day"), UITheme.RED))
	if Discipline.is_suspended(w):
		badges.add_child(UITheme.badge("Suspended - %s left" % UITheme.plural(Discipline.get_suspension_days_left(w), "day"), UITheme.RED))
	if LockerRoom.is_leader(w):
		badges.add_child(UITheme.badge("Locker Room Leader", UITheme.GOLD))
	if Alignment.is_repackaging(w):
		badges.add_child(UITheme.badge("Repackaging - %s left" % UITheme.plural(Alignment.get_repackage_days_left(w), "day"), UITheme.TEAL))
	elif Alignment.get_confusion(w) >= 1.0:
		badges.add_child(UITheme.badge("Fans confused by the turn", UITheme.ORANGE))
	for held_title in _get_titles_held(w):
		badges.add_child(UITheme.badge("Champion - " + held_title, UITheme.GOLD))
	if w.retired:
		badges.add_child(UITheme.badge("Retired", UITheme.TEXT_DIM))
		if HallOfFame.is_member(w):
			badges.add_child(UITheme.badge("Hall of Fame %d" % w.hall_of_fame_year, UITheme.GOLD_LIGHT))
	elif Lifecycle.is_on_retirement_tour(w):
		badges.add_child(UITheme.badge("Retirement Tour", UITheme.GOLD))
	elif w.retire_on_day >= 0 and GameState.roster.has(w):
		badges.add_child(UITheme.badge("Retiring soon", UITheme.ORANGE))
	if Contracts.is_on_loan(w):
		badges.add_child(UITheme.badge(Contracts.describe_loan(w), UITheme.TEAL))
	if w.is_injured and not w.retired:
		badges.add_child(UITheme.badge("Injured - %d weeks" % w.injury_weeks_remaining, UITheme.RED))
	elif w.condition < 50:
		badges.add_child(UITheme.badge("Fatigued", UITheme.ORANGE))
	# Shaved by a hair match (still growing back) - not a naturally bald head or a chosen look.
	if w.hair_style == "Bald / Shaved" and w.shaved_until_day != -1:
		badges.add_child(UITheme.badge("Shaved Head", UITheme.TEXT_DIM))
	name_column.add_child(badges)

	name_column.add_child(UITheme.label("%s  -  %s" % [w.gimmick, w.nationality], "Dim"))
	row.add_child(name_column)

	# A hairline between who they are and the facts.
	var divider := VSeparator.new()
	divider.add_theme_stylebox_override("separator", _vertical_line())
	row.add_child(divider)

	var facts: GridContainer = _build_fact_grid(w)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(facts)
	return hero


func _vertical_line() -> StyleBoxLine:
	var line := StyleBoxLine.new()
	line.vertical = true
	line.color = UITheme.BORDER
	line.thickness = 1
	return line


## The header's facts as a grid of small cells (a caption over a value), five across in THREE THEMED ROWS so the columns read as a
## table rather than scattered values (the user found the two loose rows "doesn't look great"):
##   standing - the two ratings ((after phase 99) as the scouts see them for someone not fully known), popularity, record, personality;
##   body     - age, division and weight class, height / weight, hair, where they live;
##   business - for one of yours the deal (wage, contract end, contract type, time with you) and, on a brand split, the brand as a
##              drop-down that moves them at once; otherwise who they work for, that they're a free agent, or when and why they retired.
func _build_fact_grid(w: Wrestler) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 34)
	grid.add_theme_constant_override("v_separation", 12)
	if _is_masked(w):
		grid.add_child(_rating_cell("Current ability", Scouting.get_scouted_display_ca(w)))
		grid.add_child(_rating_cell("Potential", Scouting.get_scouted_display_pa(w)))
	else:
		grid.add_child(_rating_cell("Current ability", {"banded": false, "display": MatchEngine.format_star_rating(w.get_overall_rating() / 20.0, false)}, w.get_overall_rating()))
		grid.add_child(_rating_cell("Potential", {"banded": false, "display": MatchEngine.format_star_rating(w.potential_rating / 20.0, false)}, w.potential_rating))
	grid.add_child(_fact_cell("Popularity", GameState.get_reputation_tier(w.popularity), UITheme.tier_color(GameState.get_tier_index(w.popularity))))
	var record: Control = _fact_cell("Record (W-L-D)", "%d - %d - %d" % [w.career_wins, w.career_losses, w.career_draws])
	record.tooltip_text = "%d %s in their career (Career History has the detail)." % [w.career_matches, "match" if w.career_matches == 1 else "matches"]
	grid.add_child(record)
	# Who they are backstage (it decides how they get on with a mentor or a mentee) - moved up from the old Status card.
	var personality: Control = _fact_cell("Personality", w.personality, UITheme.PURPLE)
	personality.tooltip_text = Personalities.get_description(w.personality)
	grid.add_child(personality)

	grid.add_child(_fact_cell("Age", str(w.age)))
	grid.add_child(_fact_cell("Division", "%s %s" % [Physique.get_division_word(w).capitalize(), w.get_weight_class().to_lower()], UITheme.PINK if w.is_female() else UITheme.TEXT))
	grid.add_child(_fact_cell("Height / weight", "%s, %d lbs" % [w.get_height_display(), w.weight_lbs]))
	grid.add_child(_fact_cell("Hair", _hair_text(w)))
	grid.add_child(_fact_cell("Lives in", Contracts.get_home_region(w)))

	if GameState.roster.has(w):
		grid.add_child(_fact_cell("Wage", "$%s / show" % UITheme.number(w.salary_per_show)))
		var weeks_color: Color = UITheme.RED if w.contract_weeks_remaining <= 4 else (UITheme.ORANGE if w.contract_weeks_remaining <= 12 else UITheme.TEXT)
		grid.add_child(_fact_cell("Contract ends", "%s (%s)" % [GameState.get_date_after_weeks_short(w.contract_weeks_remaining), Contracts.describe_weeks(w.contract_weeks_remaining)], weeks_color))
		grid.add_child(_fact_cell("Contract type", w.contract_type))
		grid.add_child(_fact_cell("With you", Contracts.describe_tenure(Contracts.get_tenure_days(w))))
		if Brands.is_split():
			var brand_cell := VBoxContainer.new()
			brand_cell.add_theme_constant_override("separation", 2)
			brand_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			brand_cell.add_child(UITheme.caption("Brand"))
			var brand_names: Array[String] = Brands.get_names()
			var brand_dropdown := OptionButton.new()
			for brand_name in brand_names:
				brand_dropdown.add_item(brand_name)
			brand_dropdown.select(maxi(brand_names.find(w.brand), 0))
			brand_dropdown.item_selected.connect(_on_brand_chosen.bind(w, brand_names))
			brand_cell.add_child(brand_dropdown)
			grid.add_child(brand_cell)
	elif w.retired:
		grid.add_child(_fact_cell("Retired", w.retired_on))
		grid.add_child(_fact_cell("Why", w.retirement_reason))
	elif w.employer != "":
		grid.add_child(_fact_cell("Works for", w.employer))
	elif GameState.free_agents.has(w):
		grid.add_child(_fact_cell("Works for", "Nobody - a free agent", UITheme.GREEN))
	return grid


## One header fact: a small caption over its value.
func _fact_cell(caption_text: String, value_text: String, color: Color = UITheme.TEXT) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	# (Every cell expands, so the grid's columns share the header's whole width.)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(UITheme.caption(caption_text))
	var value := UITheme.label(value_text, "H3")
	value.add_theme_color_override("font_color", color)
	cell.add_child(value)
	return cell


## A rating cell: the stars (or a scouting band / "???") and, when it is known exactly, the 0-100 number in its tier colour.
func _rating_cell(caption_text: String, shown: Dictionary, exact: float = -1.0) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(UITheme.caption(caption_text))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	var unknown: bool = String(shown["display"]) == Scouting.UNKNOWN
	var stars := UITheme.label(String(shown["display"]), "H3")
	stars.add_theme_color_override("font_color", UITheme.TEXT_MUTED if unknown else UITheme.GOLD)
	line.add_child(stars)
	if exact >= 0.0:
		var number := UITheme.label(str(int(round(exact))), "H3")
		number.add_theme_color_override("font_color", UITheme.stat_color(exact))
		line.add_child(number)
	elif not unknown and bool(shown.get("banded", false)):
		line.add_child(UITheme.label("(scouting band)", "Small"))
	cell.add_child(line)
	return cell


## The Hair fact as words: the style, naturally bald, or a shaved head with how long it has left to grow back (see "Hair vs. Hair").
func _hair_text(w: Wrestler) -> String:
	if w.is_naturally_bald:
		return "Naturally bald"
	if w.hair_style != "Bald / Shaved":
		return w.hair_style
	var days_left: int = w.shaved_until_day - GameState.get_total_days_elapsed()
	return "Shaved (%s to regrow)" % UITheme.plural(days_left, "day") if days_left > 0 else "Shaved"


## The Hair line of the profile facts (see Wrestler.hair_style and the "Hair vs. Hair" stipulation): the style, or a badge for a
## naturally bald or shaved head - with how long a shaved head has left to grow back.
func _build_hair_row(w: Wrestler) -> Control:
	if not w.is_naturally_bald and w.hair_style != "Bald / Shaved":
		return UITheme.kv("Hair", w.hair_style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.add_child(UITheme.label("Hair:", "Dim"))
	if w.is_naturally_bald:
		line.add_child(UITheme.badge("Naturally Bald", UITheme.TEXT_MUTED))
	else:
		line.add_child(UITheme.badge("Shaved Head", UITheme.ORANGE))
	column.add_child(line)
	var days_left: int = w.shaved_until_day - GameState.get_total_days_elapsed()
	if not w.is_naturally_bald and days_left > 0:
		var note := UITheme.label("Regrowing (approx. %s remaining)" % UITheme.plural(days_left, "day"), "Small")
		note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		column.add_child(note)
	return column


## A red "Release" button at the bottom of the page, with a confirmation
## popup that spells out the cost (severance) and consequences first.
func _build_release_row(w: Wrestler) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	var release_button := Button.new()
	release_button.text = "Release Wrestler"
	UITheme.make_danger(release_button)
	release_button.pressed.connect(_confirm_release.bind(w))
	row.add_child(release_button)
	return row


## A banner for a wrestler who isn't on your roster: retired (with what became of them),
## a free agent, or working for a rival.
func _build_where_banner(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.card("CardAlt")
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	card.add_child(body)
	if w.retired:
		body.add_child(UITheme.label("Retired", "H2"))
		var line: String = "Retired on %s, aged %d, after %s: %d wins, %d losses." % [
			w.retired_on, w.age, UITheme.plural(w.career_matches, "match"), w.career_wins, w.career_losses
		]
		if w.retirement_reason == "Injury":
			line += " A career-ending injury forced them out."
		elif w.retirement_reason == "Left the business":
			line += " They gave up on the business."
		var text := UITheme.label(line, "Dim")
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		text.custom_minimum_size = Vector2(900, 0)
		body.add_child(text)
		var after: String = _after_career_text(w)
		if after != "":
			body.add_child(UITheme.label(after, "H3"))
		if w.ever_yours:
			body.add_child(UITheme.label("Worked for your promotion.", "Dim"))
		if HallOfFame.is_member(w):
			body.add_child(UITheme.label("Inducted into the Hall of Fame in %d." % w.hall_of_fame_year, "H3"))
	else:
		body.add_child(UITheme.label(Families.where_is(w), "H2"))
		# (Phase 102) Working for a rival: their promotion's profile is a click away.
		var employer: Rival = Bidding.get_employer(w)
		if employer != null:
			var open := Button.new()
			open.text = "View %s" % employer.rival_name
			open.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			open.pressed.connect(func():
				GameState.selected_rival = employer
				UIManager.show_screen("res://ui/screens/promotion_detail_screen.tscn")
			)
			body.add_child(open)
		if Scouting.is_fog_active() and Scouting.get_knowledge(w) < Scouting.MAX_KNOWLEDGE:
			body.add_child(UITheme.label("Their ratings show what your scouts know (%s) - the Report tab has the full write-up." % Scouting.get_depth_label(Scouting.get_knowledge(w)).to_lower(), "Dim"))
	return card


## What became of a retired wrestler: on your staff, on the job market, or nothing.
func _after_career_text(w: Wrestler) -> String:
	for member in Staff.get_staff():
		if member.former_wrestler and member.staff_name == w.wrestler_name:
			return "Now working for you as %s." % member.role
	for candidate in GameState.staff_state.market:
		if candidate.former_wrestler and candidate.staff_name == w.wrestler_name:
			return "Looking for backstage work as a %s (on the Staff job market)." % candidate.role.to_lower()
	return ""


## (After step 4, from the user: the tab was one card beside an empty half) THE CONTRACT TAB as three cards across the page: the deal and
## what you can do with it (_build_contract_card), how they feel (_build_feelings_card) and the promises you have made
## (_build_promises_card).
func _build_contract_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("The Deal")
	var body: VBoxContainer = UITheme.card_body(card)
	var weeks_color: Color = UITheme.RED if w.contract_weeks_remaining <= 4 else (UITheme.ORANGE if w.contract_weeks_remaining <= 12 else UITheme.TEXT)
	body.add_child(UITheme.kv("Wage", "%s a show" % UITheme.money(w.salary_per_show)))
	body.add_child(UITheme.kv("Runs for", Contracts.describe_weeks(w.contract_weeks_remaining), weeks_color))
	body.add_child(UITheme.kv("Deal", w.contract_type, UITheme.GOLD_LIGHT if w.contract_type == "Exclusive" else (UITheme.ORANGE if w.contract_type == "Verbal" else UITheme.TEXT)))
	if w.merch_cut > 0:
		body.add_child(UITheme.kv("Merch cut", "%d%%  (about %s a show they work)" % [w.merch_cut, UITheme.money(Contracts.estimate_merch_payout(w, w.merch_cut))]))
	body.add_child(UITheme.kv("Time with company", Contracts.describe_tenure(Contracts.get_tenure_days(w))))
	for offer in Bidding.get_offers(w):
		var courted := UITheme.label("Courted: %s" % Bidding.describe(offer), "Small")
		courted.add_theme_color_override("font_color", UITheme.ORANGE)
		courted.autowrap_mode = TextServer.AUTOWRAP_WORD
		courted.custom_minimum_size = Vector2(340, 0)
		body.add_child(courted)
	body.add_child(UITheme.kv("Worth about", "%s a show" % UITheme.money(Contracts.get_market_wage(w))))
	if w.loan_direction == "in":
		body.add_child(UITheme.kv("Loan", Contracts.describe_loan(w), UITheme.TEAL))
	var negotiate := Button.new()
	negotiate.text = "Negotiate a new contract"
	UITheme.make_primary(negotiate)
	negotiate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	negotiate.pressed.connect(_open_negotiation.bind(w))
	# (A rival's wrestler here on loan isn't yours to sign - phase 61.)
	negotiate.disabled = w.loan_direction == "in"
	body.add_child(negotiate)
	# (Phase 61) Loans and brand trades.
	if w.loan_direction == "":
		var moves := HBoxContainer.new()
		moves.add_theme_constant_override("separation", 10)
		var loan_button := Button.new()
		loan_button.text = "Loan to a rival..."
		loan_button.disabled = Rivals.get_active().is_empty()
		loan_button.pressed.connect(_open_loan.bind(w, "out"))
		moves.add_child(loan_button)
		if Brands.is_split():
			var trade_button := Button.new()
			trade_button.text = "Trade to another brand..."
			trade_button.pressed.connect(_open_loan.bind(w, "trade"))
			moves.add_child(trade_button)
		body.add_child(moves)
	return card


## How they feel about you and the company, their pull backstage and attitude, creative control, and any plans to retire (with the one
## chance to talk them out of a retirement tour).
func _build_feelings_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("How They Feel")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_child(UITheme.kv("Opinion of you", Contracts.get_opinion_word(w.opinion_of_you), UITheme.tier_color(clampi(int(w.opinion_of_you / 20.0), 0, 4))))
	body.add_child(UITheme.kv("Opinion of the company", Contracts.get_opinion_word(w.company_opinion), UITheme.tier_color(clampi(int(w.company_opinion / 20.0), 0, 4))))
	body.add_child(UITheme.kv("Influence", Contracts.get_influence_word(Contracts.get_influence(w))))
	var attitude: String = Resistance.get_attitude(w)
	if attitude != "":
		body.add_child(UITheme.kv("Attitude", attitude, UITheme.GREEN if attitude == Resistance.SELFLESS else UITheme.RED))
	if w.creative_control:
		body.add_child(UITheme.kv("Creative control", "Yes - can refuse to lose", UITheme.GOLD_LIGHT))
	if w.retire_on_day >= 0:
		body.add_child(UITheme.kv("Plans", "Retiring around %s" % GameState.get_date_from_total_days(w.retire_on_day), UITheme.ORANGE))
	# (Phase 61) The retirement tour: one try at talking them into one more run. (Book their final match as a Retirement Match in the match builder.)
	if Lifecycle.is_on_retirement_tour(w):
		body.add_child(UITheme.kv("Retirement tour", "Their last few weeks - book their farewell as a Retirement Match", UITheme.GOLD))
		var talk := Button.new()
		talk.text = "Talk out of retirement"
		var talk_problem: String = Lifecycle.check_can_talk_out(w)
		talk.disabled = talk_problem != ""
		talk.tooltip_text = talk_problem if talk_problem != "" else "Ask them for one more run (6-12 months). You get one try: they are likelier to agree the more they like you, the happier they are and the more they have achieved."
		talk.pressed.connect(func():
			var outcome: Dictionary = Lifecycle.talk_out_of_retirement(w)
			UIManager.show_toast(String(outcome["text"]), not bool(outcome["persuaded"]))
			_build_profile()
		)
		body.add_child(talk)
	if not Requests.find_open_for(w.wrestler_name).is_empty():
		var asked := UITheme.label("They have asked you for something: check your inbox.", "Small")
		asked.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
		body.add_child(asked)
	return card


## Every promise made to them, open, kept or broken (see Promises) - or a note that there are none.
func _build_promises_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("Promises")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	if w.promises.is_empty():
		var none := UITheme.label("No promises made. They come up in contract talks and when a wrestler asks you for something - keep them, and they trust you more.", "Dim")
		none.autowrap_mode = TextServer.AUTOWRAP_WORD
		none.custom_minimum_size = Vector2(300, 0)
		body.add_child(none)
	for promise in w.promises:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var status: String = String(promise["status"])
		var color: Color = {"open": UITheme.GOLD_LIGHT, "kept": UITheme.GREEN, "broken": UITheme.RED}[status]
		var status_label := UITheme.label(status.capitalize(), "H3")
		status_label.add_theme_color_override("font_color", color)
		status_label.custom_minimum_size.x = 80
		row.add_child(status_label)
		var promise_label := UITheme.label(Promises.describe(promise))
		promise_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		promise_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(promise_label)
		body.add_child(row)
	return card


## (Phase 61) The loan / trade popup: "out" (loan one of yours to a rival), "in" (borrow a rival's wrestler) or "trade" (swap brands).
func _open_loan(w: Wrestler, mode: String) -> void:
	var popup := LoanPopup.new()
	add_child(popup)
	popup.done.connect(_build_profile)
	match mode:
		"out":
			popup.open_out(w)
		"in":
			popup.open_in(w)
		"trade":
			popup.open_trade(w)


func _open_negotiation(w: Wrestler) -> void:
	var popup := ContractPopup.new()
	add_child(popup)
	popup.agreed.connect(_build_profile)
	popup.open_wrestler(w, false)


## Their character: the gimmick, how well it suits them, how the fans and the wrestler feel
## about it, and a button to change it.
func _build_character_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("Gimmick")
	var body: VBoxContainer = UITheme.card_body(card)
	var fit: int = Gimmicks.get_fit(w, w.gimmick)
	body.add_child(UITheme.kv("Gimmick", w.gimmick, UITheme.GOLD))
	var blurb := UITheme.label(Gimmicks.get_blurb(w.gimmick), "Small")
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	blurb.custom_minimum_size = Vector2(340, 0)
	body.add_child(blurb)
	body.add_child(UITheme.kv("Suits them", Gimmicks.get_fit_word(fit), UITheme.tier_color(Gimmicks.get_fit_index(fit))))
	body.add_child(UITheme.kv("Fans", Gimmicks.get_fans_word(w.gimmick_over), UITheme.tier_color(Gimmicks.get_fans_index(w.gimmick_over))))
	body.add_child(UITheme.kv("Their view", Gimmicks.get_liking_word(w.gimmick_liking), UITheme.tier_color(Gimmicks.get_liking_index(w.gimmick_liking))))
	if w.gimmick != "None":
		body.add_child(UITheme.kv("This character is", Gimmicks.get_trend_word(Gimmicks.get_trend(w.gimmick)).to_lower() + " with the fans right now"))
		var months: int = Gimmicks.get_months_in_gimmick(w)
		body.add_child(UITheme.kv("In the gimmick", UITheme.plural(months, "month"), UITheme.ORANGE if months >= Gimmicks.STALE_AFTER_MONTHS else UITheme.TEXT))
		# (Phase 112) The roster's fatigue with the character, and their catchphrase.
		var others: int = Gimmicks.get_roster_count(w.gimmick) - 1
		if others > 0 and GameState.roster.has(w):
			var tired: bool = Gimmicks.get_saturation_penalty(w) > 0.0
			body.add_child(UITheme.kv("Also working it", "%d other%s on your roster%s" % [others, "" if others == 1 else "s", " - the fans are tiring of it" if tired else ""], UITheme.ORANGE if tired else UITheme.TEXT_DIM))
	body.add_child(UITheme.kv("Catchphrase", ("\"%s\"" % w.catchphrase) if w.catchphrase != "" else "None", UITheme.TEXT if w.catchphrase != "" else UITheme.TEXT_DIM))
	var change := Button.new()
	change.text = "Change, evolve or catchphrase..."
	UITheme.make_primary(change)
	change.pressed.connect(_open_gimmick_popup.bind(w))
	body.add_child(change)

	# Turning face or heel on purpose (see simulation/alignment.gd).
	if Alignment.is_repackaging(w):
		body.add_child(UITheme.label("Being repackaged: back on %s." % GameState.get_date_from_total_days(w.repackaged_until_day), "Small"))
	elif Alignment.get_confusion(w) >= 1.0:
		body.add_child(UITheme.label("The fans are still confused by their turn.", "Small"))
	var turn_button := Button.new()
	turn_button.text = "Turn %s" % ("heel or tweener" if w.disposition == "Face" else ("face or tweener" if w.disposition == "Heel" else "face or heel"))
	turn_button.pressed.connect(_open_turn_popup.bind(w))
	body.add_child(turn_button)
	return card


## (Phase 84) "Personal Boundaries & Willingness": a badge per boundary (Wrestler.get_boundary_summary - Bra & Panties only for women), a
## green ✔ for what they will do and a red ✘ for a hard refusal, each with its meaning in the tooltip.
func _build_boundaries_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("Personal Boundaries & Willingness")
	var body: VBoxContainer = UITheme.card_body(card)
	var intro := UITheme.label("What %s will and won't do in the ring. Booking them across a line is refused - unless you override it in the Match Builder, and then they object before the show." % w.get_display_name(), "Small")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	intro.custom_minimum_size = Vector2(700, 0)
	body.add_child(intro)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 8)
	var summary: Dictionary = w.get_boundary_summary()
	for key in summary:
		var willing: bool = bool(summary[key])
		var badge: Control = UITheme.badge("%s %s" % ["✔" if willing else "✘", Wrestler.BOUNDARY_LABELS[key]], UITheme.GREEN if willing else UITheme.RED)
		badge.tooltip_text = "%s %s %s." % [w.get_display_name(), "will" if willing else "will not", Wrestler.BOUNDARY_ACTIONS[key]]
		badge.mouse_filter = Control.MOUSE_FILTER_PASS
		flow.add_child(badge)
	body.add_child(flow)
	return card


## Their ring name and any alter-egos (see Personas): every persona with its gimmick, side, fans and how their own view of it is, which one they work as by default,
## and buttons to add a character, change the ring name, make another persona the default or retire one.
func _build_personas_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("Ring Name and Personas")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	if not Personas.has_alternates(w):
		body.add_child(UITheme.kv("Known as", w.get_display_name(), UITheme.GOLD))
		if w.masked:
			body.add_child(UITheme.kv("Mask", "Works under a mask", UITheme.PURPLE))
		var single := UITheme.label("One character. Give them an alter-ego to use the same worker as a second act: each persona has its own name, gimmick, side and fans.", "Small")
		single.autowrap_mode = TextServer.AUTOWRAP_WORD
		single.custom_minimum_size = Vector2(340, 0)
		body.add_child(single)
	for persona in Personas.get_all(w):
		if not Personas.has_alternates(w):
			break
		var row_card: PanelContainer = UITheme.card("CardAlt")
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 4)
		row_card.add_child(column)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		var name_label := UITheme.label(String(persona["name"]), "H3")
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_label)
		if persona["active"]:
			top.add_child(UITheme.badge("Default", UITheme.GOLD))
		top.add_child(UITheme.badge(String(persona["disposition"]), UITheme.disposition_color(String(persona["disposition"]))))
		if bool(persona.get("masked", false)):
			top.add_child(UITheme.badge("Masked", UITheme.PURPLE))
		column.add_child(top)
		column.add_child(UITheme.label("%s  -  fans: %s  -  their view: %s" % [persona["gimmick"], Gimmicks.get_fans_word(int(persona["over"])).to_lower(), Gimmicks.get_liking_word(int(persona["liking"])).to_lower()], "Small"))
		var used: int = Personas.get_days_since_used(persona)
		column.add_child(UITheme.label("Worked a show %s ago" % UITheme.plural(used, "day") if used < 400 and not persona["active"] else ("Working as this now" if persona["active"] else "Resting: the fans are forgetting it"), "Small"))
		var buttons := HBoxContainer.new()
		buttons.add_theme_constant_override("separation", 10)
		if not persona["active"]:
			var make_default := Button.new()
			make_default.text = "Make default"
			make_default.pressed.connect(_on_persona_default.bind(w, int(persona["index"])))
			buttons.add_child(make_default)
		var retire := Button.new()
		retire.text = "Retire"
		UITheme.make_danger(retire)
		retire.pressed.connect(_on_persona_retired.bind(w, int(persona["index"])))
		buttons.add_child(retire)
		column.add_child(buttons)
		body.add_child(row_card)

	var add_error: String = Personas.check_can_add(w)
	var add_button := Button.new()
	add_button.text = "Add an alter-ego"
	UITheme.make_primary(add_button)
	add_button.disabled = add_error != ""
	add_button.tooltip_text = add_error
	add_button.pressed.connect(_open_persona_popup.bind(w, true))
	body.add_child(add_button)
	var mask_error: String = Personas.check_can_mask(w, not w.masked)
	var mask_button := Button.new()
	mask_button.text = "Take off the mask" if w.masked else "Put on a mask"
	mask_button.disabled = mask_error != ""
	mask_button.tooltip_text = mask_error if mask_error != "" else "The persona they are working as now goes under a mask (or comes out from under it). Free."
	mask_button.pressed.connect(_on_mask_toggled.bind(w))
	body.add_child(mask_button)
	var rename_error: String = Personas.check_can_rename(w)
	var rename_button := Button.new()
	rename_button.text = "Change ring name"
	rename_button.disabled = rename_error != ""
	rename_button.tooltip_text = rename_error
	rename_button.pressed.connect(_open_persona_popup.bind(w, false))
	body.add_child(rename_button)
	if rename_error != "":
		var wait := UITheme.label(rename_error, "Small")
		wait.autowrap_mode = TextServer.AUTOWRAP_WORD
		wait.custom_minimum_size = Vector2(340, 0)
		body.add_child(wait)
	return card


## Mentorship (see Mentorship): who mentors this youngster, or which youngsters this veteran mentors, with buttons to pair and to end it. Not shown for a wrestler
## who is neither a youngster nor able to mentor.
func _build_mentor_card(w: Wrestler) -> Control:
	var mentor: Wrestler = Mentorship.get_mentor(w)
	var mentees: Array[Wrestler] = Mentorship.get_mentees(w)
	var young: bool = w.age <= Mentorship.MENTEE_MAX_AGE
	var can_mentor: bool = Mentorship.check_mentor(w) == "" or not mentees.is_empty()
	if not young and not can_mentor and mentor == null:
		return null
	var card: PanelContainer = UITheme.titled_card("Mentorship")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	if mentor != null:
		body.add_child(UITheme.kv("Mentor", mentor.wrestler_name, UITheme.GOLD))
		body.add_child(UITheme.kv("As a teacher", Mentorship.get_quality_word(mentor)))
		body.add_child(UITheme.kv("Together for", Contracts.describe_tenure(GameState.get_total_days_elapsed() - w.mentor_since_day)))
		var compat: Dictionary = Mentorship.get_compatibility(mentor, w)
		body.add_child(UITheme.kv("Get on", String(compat["word"]), _compat_color(int(compat["tier"]))))
		var training_change: int = int(round((Mentorship.get_training_bonus(w) - 1.0) * 100.0))
		body.add_child(UITheme.kv("Training", ("%+d%% and ring psychology lessons" % training_change) if training_change >= 0 else ("%d%%: the lessons are doing harm" % training_change), UITheme.RED if training_change < 0 else UITheme.TEXT))
		body.add_child(_compat_reasons(compat))
		var end_button := Button.new()
		end_button.text = "End the mentorship"
		end_button.pressed.connect(_on_mentorship_ended.bind(w))
		body.add_child(end_button)
	elif Mentorship.check_mentee(w) == "":
		var options: Array[Wrestler] = Mentorship.get_eligible_mentors(w)
		if options.is_empty():
			var none := UITheme.label("No veteran is free to mentor them: a mentor is 34 or older with strong ring psychology and leadership.", "Small")
			none.autowrap_mode = TextServer.AUTOWRAP_WORD
			none.custom_minimum_size = Vector2(340, 0)
			body.add_child(none)
		else:
			body.add_child(UITheme.label("A veteran could teach them: they would train better and pick up ring psychology.", "Small"))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			var dropdown := OptionButton.new()
			dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for m in options:
				dropdown.add_item("%s  (%s teacher, %s fit)" % [m.wrestler_name, Mentorship.get_quality_word(m).to_lower(), Mentorship.get_compatibility_word(m, w).to_lower()])
			var compat_note := UITheme.label("", "Small")
			compat_note.autowrap_mode = TextServer.AUTOWRAP_WORD
			compat_note.custom_minimum_size = Vector2(340, 0)
			dropdown.item_selected.connect(func(_i): _refresh_compat_note(compat_note, options[dropdown.get_selected()], w))
			row.add_child(dropdown)
			var assign := Button.new()
			assign.text = "Assign"
			UITheme.make_primary(assign)
			assign.pressed.connect(func(): _on_mentor_assigned(options[dropdown.get_selected()], w))
			row.add_child(assign)
			body.add_child(row)
			body.add_child(compat_note)
			_refresh_compat_note(compat_note, options[0], w)
	if can_mentor:
		body.add_child(UITheme.kv("As a mentor", Mentorship.get_quality_word(w)))
		for mentee in mentees:
			var mentee_row := HBoxContainer.new()
			mentee_row.add_theme_constant_override("separation", 10)
			var mentee_label := UITheme.label("Mentoring %s  (%s)" % [mentee.wrestler_name, Mentorship.get_compatibility_word(w, mentee).to_lower()])
			mentee_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mentee_row.add_child(mentee_label)
			var stop := Button.new()
			stop.text = "End"
			stop.pressed.connect(_on_mentorship_ended.bind(mentee))
			mentee_row.add_child(stop)
			body.add_child(mentee_row)
		var candidates: Array[Wrestler] = Mentorship.get_eligible_mentees(w)
		if not candidates.is_empty():
			var take_row := HBoxContainer.new()
			take_row.add_theme_constant_override("separation", 10)
			var take_dropdown := OptionButton.new()
			take_dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for c in candidates:
				take_dropdown.add_item("%s  (%s, %s fit)" % [c.wrestler_name, Training.get_gap_label(c).to_lower(), Mentorship.get_compatibility_word(w, c).to_lower()])
			var take_note := UITheme.label("", "Small")
			take_note.autowrap_mode = TextServer.AUTOWRAP_WORD
			take_note.custom_minimum_size = Vector2(340, 0)
			take_dropdown.item_selected.connect(func(_i): _refresh_compat_note(take_note, w, candidates[take_dropdown.get_selected()]))
			take_row.add_child(take_dropdown)
			var take := Button.new()
			take.text = "Take on"
			take.pressed.connect(func(): _on_mentor_assigned(w, candidates[take_dropdown.get_selected()]))
			take_row.add_child(take)
			body.add_child(take_row)
			body.add_child(take_note)
			_refresh_compat_note(take_note, w, candidates[0])
		elif mentees.is_empty():
			body.add_child(UITheme.label("No youngster needs a mentor right now.", "Small"))
	return card


## Colour of a compatibility tier (0 Clashing .. 4 Excellent).
func _compat_color(tier: int) -> Color:
	return [UITheme.RED, UITheme.ORANGE, UITheme.TEXT, UITheme.LIME, UITheme.GREEN][clampi(tier, 0, 4)]


## The reasons behind a compatibility rating, one small paragraph.
func _compat_reasons(compat: Dictionary) -> Label:
	var reasons := UITheme.label("  ".join(PackedStringArray(compat["reasons"])), "Small")
	reasons.autowrap_mode = TextServer.AUTOWRAP_WORD
	reasons.custom_minimum_size = Vector2(340, 0)
	return reasons


## Under the pick-list: how the pair would get on, and a warning if it would go badly.
func _refresh_compat_note(note: Label, mentor: Wrestler, mentee: Wrestler) -> void:
	var compat: Dictionary = Mentorship.get_compatibility(mentor, mentee)
	var text: String = "%s fit. %s" % [compat["word"], "  ".join(PackedStringArray(compat["reasons"]))]
	if int(compat["tier"]) <= 1:
		text += "  Warning: they are likely to clash - stunted training, bad habits and rows."
	note.text = text
	note.add_theme_color_override("font_color", _compat_color(int(compat["tier"])) if int(compat["tier"]) != 2 else UITheme.TEXT_DIM)


func _on_mentor_assigned(mentor: Wrestler, mentee: Wrestler) -> void:
	var problem: String = Mentorship.assign(mentor, mentee)
	if problem != "":
		UIManager.show_toast(problem, true)
	elif Mentorship.is_troubled(mentor, mentee):
		UIManager.show_toast("%s is now mentoring %s - but they are a poor fit" % [mentor.wrestler_name, mentee.wrestler_name], true)
	else:
		UIManager.show_toast("%s is now mentoring %s" % [mentor.wrestler_name, mentee.wrestler_name])
	_build_profile()


func _on_mentorship_ended(mentee: Wrestler) -> void:
	Mentorship.end(mentee)
	_build_profile()


func _open_persona_popup(w: Wrestler, adding: bool) -> void:
	var popup := PersonaPopup.new()
	add_child(popup)
	popup.changed.connect(_build_profile)
	if adding:
		popup.open_add(w)
	else:
		popup.open_rename(w)


func _on_persona_default(w: Wrestler, index: int) -> void:
	Personas.switch(w, index)
	UIManager.show_toast("%s now works as %s by default" % [w.wrestler_name, w.get_display_name()])
	_build_profile()


func _on_mask_toggled(w: Wrestler) -> void:
	var error: String = Personas.set_masked(w, not w.masked)
	if error != "":
		UIManager.show_toast(error, true)
	else:
		UIManager.show_toast("%s %s" % [w.get_display_name(), "now works under a mask" if w.masked else "has taken the mask off"])
	_build_profile()


func _on_persona_retired(w: Wrestler, index: int) -> void:
	var error: String = Personas.remove_persona(w, index)
	if error != "":
		UIManager.show_toast(error, true)
	_build_profile()


func _on_brand_chosen(index: int, w: Wrestler, brand_names: Array[String]) -> void:
	Brands.assign(w, brand_names[index])
	UIManager.show_toast("%s moved to %s" % [w.wrestler_name, brand_names[index]])
	_build_profile()


func _open_turn_popup(w: Wrestler) -> void:
	var popup := TurnPopup.new()
	add_child(popup)
	popup.changed.connect(_build_profile)
	popup.open(w)


func _open_gimmick_popup(w: Wrestler) -> void:
	var popup := GimmickPopup.new()
	add_child(popup)
	popup.changed.connect(_build_profile)
	popup.open(w)


## Friends and enemies (and staff they are fond of or clash with). Bad feeling between two of
## your wrestlers has a **Sit them down** button.
func _build_relationships_card(w: Wrestler, yours: bool) -> Control:
	var card: PanelContainer = UITheme.titled_card("Friends and Enemies")
	var body: VBoxContainer = UITheme.card_body(card)
	var bonds: Array[Dictionary] = Relationships.get_bonds(w, 1)
	for entry in bonds.slice(0, 6):
		var value: int = int(entry["v"])
		var other: Wrestler = GameState.find_wrestler_anywhere(entry["name"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		if other != null and (GameState.roster.has(other) or other.retired):
			var link := LinkButton.new()
			link.text = entry["name"]
			link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
			link.pressed.connect(_open_relative.bind(other))
			row.add_child(link)
		else:
			row.add_child(UITheme.label(entry["name"] + ("  (staff)" if other == null else "")))
		var word := UITheme.label(Relationships.get_word(value), "Small")
		word.add_theme_color_override("font_color", Relationships.get_tier_color(value))
		row.add_child(word)
		if entry["why"] != "":
			row.add_child(UITheme.label("(%s)" % entry["why"], "Dim"))
		if yours and other != null and value <= Relationships.DISLIKE and GameState.roster.has(other):
			var talk := Button.new()
			talk.text = "Sit them down"
			talk.pressed.connect(_mediate.bind(w, other))
			row.add_child(talk)
		body.add_child(row)
	var refusers: Array[String] = []
	for entry in bonds:
		if int(entry["v"]) <= Relationships.ENEMY:
			refusers.append(entry["name"])
	if not refusers.is_empty():
		var warning := UITheme.label("Refuses to work with: %s" % ", ".join(refusers), "Small")
		warning.add_theme_color_override("font_color", UITheme.RED)
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD
		warning.custom_minimum_size = Vector2(340, 0)
		body.add_child(warning)
	return card


func _mediate(a: Wrestler, b: Wrestler) -> void:
	var result: Dictionary = Relationships.mediate(a, b)
	UIManager.show_toast(String(result["text"]), not bool(result["ok"]))
	_build_profile()


## Relatives, and where each one is now. Anyone on your roster or retired can be opened.
func _build_family_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("Family")
	var body: VBoxContainer = UITheme.card_body(card)
	for entry in Families.get_relatives(w):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(UITheme.label("%s:" % entry["relation"], "Dim"))
		var person: Wrestler = entry["person"]
		if person != null and (GameState.roster.has(person) or person.retired):
			var link := LinkButton.new()
			link.text = entry["name"]
			link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
			link.pressed.connect(_open_relative.bind(person))
			row.add_child(link)
		else:
			row.add_child(UITheme.label(entry["name"]))
		row.add_child(UITheme.label("(%s)" % String(entry["where"]).to_lower(), "Dim"))
		body.add_child(row)
	return card


func _open_relative(person: Wrestler) -> void:
	# A page in the history like any other, so Back returns to the wrestler you came from.
	GameState.selected_wrestler = person
	UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")


## (Phase 97) With "Confirm before releasing talent" switched off in Settings, the release goes through at once.
func _confirm_release(w: Wrestler) -> void:
	if not bool(Settings.get_value("confirm_release")):
		FreeAgency.release(w)
		UIManager.show_toast("%s released" % w.wrestler_name)
		UIManager.show_section("res://ui/screens/roster_screen.tscn")
		return
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.custom_minimum_size = Vector2(520, 0)
	popup.add_child(vbox)

	var impact: Dictionary = Contracts.get_release_impact(w)
	var held: Array[String] = _get_titles_held(w)
	vbox.add_child(UITheme.label("Release %s?" % w.wrestler_name, "H2"))
	var message: String = "They'll be paid %s in severance and go back to the free-agent pool. Their upcoming matches are cancelled." % UITheme.money(int(impact["severance"]))
	if not held.is_empty():
		message += " They hold %s, which will be vacated." % ", ".join(held)
	var message_label := UITheme.label(message)
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	message_label.custom_minimum_size = Vector2(480, 0)
	vbox.add_child(message_label)

	# How much it will hurt: the more influential they are, the more the locker room, the
	# talent market and the fans notice.
	var level: String = impact["level"]
	var level_color: Color = {"Low": UITheme.GREEN, "Moderate": UITheme.YELLOW, "High": UITheme.ORANGE, "Severe": UITheme.RED}[level]
	var fallout := HFlowContainer.new()
	fallout.add_theme_constant_override("h_separation", 10)
	fallout.add_child(UITheme.badge("%s" % impact["tier"], UITheme.TEXT_DIM))
	fallout.add_child(UITheme.badge("Reputation damage: %s" % level, level_color))
	vbox.add_child(fallout)
	var effects: Array[String] = ["Everyone else in the locker room loses morale%s." % (" (a lot)" if int(impact["locker_room"]) >= 5 else "")]
	if int(impact["talent_rep"]) >= 3:
		effects.append("Other wrestlers will think twice about working for you.")
	if int(impact["fans"]) > 0:
		effects.append("Fans will be angry to lose a favourite.")
	if not (impact["relatives"] as Array).is_empty():
		effects.append("Their relatives (%s) will take it personally." % ", ".join(impact["relatives"]))
	effects.append("%s won't forget it: they may refuse to sign for you again." % w.wrestler_name.split(" ")[0])
	for effect in effects:
		var line := UITheme.label("-  " + effect, "Dim")
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.custom_minimum_size = Vector2(480, 0)
		vbox.add_child(line)
	if w.contract_weeks_remaining <= 4:
		var soon := UITheme.label("Their contract is nearly up, so this hurts much less than it would.", "Small")
		soon.autowrap_mode = TextServer.AUTOWRAP_WORD
		soon.custom_minimum_size = Vector2(480, 0)
		vbox.add_child(soon)

	var confirm_button := Button.new()
	confirm_button.text = "Release"
	UITheme.make_danger(confirm_button)
	vbox.add_child(confirm_button)
	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(popup.hide)
	vbox.add_child(cancel_button)

	confirm_button.pressed.connect(func():
		FreeAgency.release(w)
		UIManager.show_toast("%s released" % w.wrestler_name)
		popup.hide()
		UIManager.show_section("res://ui/screens/roster_screen.tscn")
	)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)


## Names of every active title this wrestler currently holds.
func _get_titles_held(w: Wrestler) -> Array[String]:
	var held: Array[String] = []
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and title.holder_names.has(w.wrestler_name):
			held.append(title.title_name)
	# (Phase 104) A rival's champion (singles or tag) shows their belt too.
	if w.employer != "" and not GameState.roster.has(w):
		var rival: Rival = Rivals.find(w.employer)
		if rival != null:
			held.append_array(Rivals.get_titles_held(rival, w.wrestler_name))
	return held


## Placeholder profile image - Godot's default icon.svg, framed like a
## portrait box. Every project has this file, so it works without needing
## any actual artwork yet. Swap the load() path once real portraits exist.
## The frame is tinted by the wrestler's role (Face blue, Heel red...).
func _build_portrait(w: Wrestler) -> Control:
	var frame := PanelContainer.new()
	var frame_color: Color = UITheme.disposition_color(w.disposition)
	frame.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG_APP, UITheme.RADIUS_PANEL, frame_color, 3, 10, 10))

	var texture_rect := TextureRect.new()
	# A mod's picture (Importer's "portrait" field), if this wrestler has one - otherwise the
	# generic placeholder every generated wrestler uses.
	texture_rect.texture = w.get_portrait_texture() if w.get_portrait_texture() != null else load("res://icon.svg")
	texture_rect.custom_minimum_size = Vector2(150, 150)
	texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(texture_rect)

	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return frame


## (After phase 99) Does the fog hide this wrestler's true ratings from you? (Your own, past employees and the retired are known.)
func _is_masked(w: Wrestler) -> bool:
	return Scouting.is_fog_active() and Scouting.get_knowledge(w) < Scouting.MAX_KNOWLEDGE


## (After phase 99) The rating as the scouts see it: a band ("2.5★ – 3.5★"), exact stars, or "???" - never the number.
func _build_scouted_block(label_text: String, shown: Dictionary, star_color: Color) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.add_child(UITheme.caption(label_text))
	var unknown: bool = String(shown["display"]) == Scouting.UNKNOWN
	var stars := UITheme.label(String(shown["display"]), "H2")
	stars.add_theme_color_override("font_color", UITheme.TEXT_MUTED if unknown else star_color)
	column.add_child(stars)
	var note := UITheme.label("Unscouted" if unknown else ("Scouting band" if bool(shown["banded"]) else "Scouted"), "Small")
	note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	column.add_child(note)
	return column


## Caption, the rating as gold stars, and the raw 0-100 number in its tier colour.
func _build_rating_block(label_text: String, rating_0_to_100: float, star_color: Color) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.add_child(UITheme.caption(label_text))

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	var stars := UITheme.label(MatchEngine.format_star_rating(rating_0_to_100 / 20.0, false), "Stars")
	stars.add_theme_color_override("font_color", star_color)
	line.add_child(stars)
	var number := UITheme.label(str(int(round(rating_0_to_100))), "H2")
	number.add_theme_color_override("font_color", UITheme.stat_color(rating_0_to_100))
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(number)
	column.add_child(line)
	return column


# --- Affiliations & moves ------------------------------------------------------

## Tag Team / Stable / Manager. Manager is clickable, opening a small popup
## to edit it. Tag Team/Stable aren't editable yet - no management screens
## exist for those.
func _build_affiliations_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("Affiliations")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_child(_build_group_row("Tag Team", w.tag_team_name))
	body.add_child(_build_group_row("Stable", w.stable_name))

	var manager_row := HBoxContainer.new()
	manager_row.add_theme_constant_override("separation", 8)
	manager_row.add_child(UITheme.label("Manager:", "Dim"))
	var manager_link := LinkButton.new()
	manager_link.text = w.manager_name if w.manager_name != "" else _group_manager_text(w)
	manager_link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	manager_link.pressed.connect(_open_manager_editor.bind(w, manager_link))
	manager_row.add_child(manager_link)
	body.add_child(manager_row)
	# Storylines this wrestler is part of right now.
	var story_names: Array[String] = []
	for story in Storylines.get_for_wrestler(w.wrestler_name):
		story_names.append(story.storyline_name)
	body.add_child(UITheme.kv("Storylines", ", ".join(story_names) if not story_names.is_empty() else "None", UITheme.PURPLE if not story_names.is_empty() else UITheme.TEXT))
	return card


## Finisher and signature moves. Each move is clickable, opening a popup
## to edit it.
func _build_moves_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("Moves")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_child(_build_move_row("Finisher", w.finisher, "Edit Finisher"))

	for i in range(w.signature_moves.size()):
		var move: WrestlingMove = w.signature_moves[i]
		var slot_label: String = "Signature %d" % (i + 1)
		body.add_child(_build_move_row(slot_label, move, "Edit Signature Move"))
	return card


## One row: a plain (non-clickable) label like "Finisher: ", followed by
## a LinkButton showing the move's display text - only that part
## underlines on hover, signaling it's the clickable bit.
func _build_move_row(slot_label: String, move: WrestlingMove, popup_title: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	row.add_child(UITheme.label("%s:" % slot_label, "Dim"))

	var link := LinkButton.new()
	link.text = move.get_display()
	link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	link.pressed.connect(_open_move_editor.bind(move, popup_title, link, slot_label))
	row.add_child(link)

	return row


## Opens a small popup to rename a move and pick its type from the
## MOVE_TYPES list. Updates the move in place and refreshes the button
## text on save - the underlying Wrestler resource is mutated directly.
func _open_move_editor(move: WrestlingMove, title: String, source_link: LinkButton, _slot_label: String) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.custom_minimum_size = Vector2(260, 0)
	popup.add_child(vbox)

	var title_label := Label.new()
	title_label.text = title
	title_label.theme_type_variation = "H2"
	vbox.add_child(title_label)

	var name_edit := LineEdit.new()
	name_edit.text = move.move_name
	name_edit.placeholder_text = "Move name"
	vbox.add_child(name_edit)

	var type_dropdown := OptionButton.new()
	for move_type in WrestlingMove.MOVE_TYPES:
		type_dropdown.add_item(move_type)
	var current_index: int = WrestlingMove.MOVE_TYPES.find(move.move_type)
	if current_index >= 0:
		type_dropdown.select(current_index)
	vbox.add_child(type_dropdown)

	var save_button := Button.new()
	save_button.text = "Save"
	UITheme.make_primary(save_button)
	vbox.add_child(save_button)

	save_button.pressed.connect(func():
		move.move_name = name_edit.text
		move.move_type = WrestlingMove.MOVE_TYPES[type_dropdown.get_selected()]
		source_link.text = move.get_display()
		popup.hide()
		popup.queue_free()
	)

	# Wait one frame for the layout to settle, then size the popup to fit
	# its content (the popup's own style adds 20px margins on every side).
	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 40, fit.y + 40)
	popup.popup_centered(popup.size)


## "Tag Team: The Foo Brothers" where the name opens that group's page, or a
## plain "None".
func _build_group_row(label_text: String, group_name: String) -> Control:
	var faction: Faction = Factions.find_by_name(group_name) if group_name != "" else null
	if faction == null:
		return UITheme.kv(label_text, "None")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(UITheme.label("%s:" % label_text, "Dim"))
	var link := LinkButton.new()
	link.text = group_name
	link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	link.pressed.connect(_open_group.bind(faction))
	row.add_child(link)
	return row


func _open_group(faction: Faction) -> void:
	GameState.selected_faction = faction
	UIManager.show_screen("res://ui/screens/faction_detail_screen.tscn")

## (Phase 93) With no manager of their own: their team's or stable's ("Sam Cole (manages The Enforcers)"), else "None".
func _group_manager_text(w: Wrestler) -> String:
	for group in [Factions.get_team_of(w.wrestler_name), Factions.get_stable_of(w.wrestler_name)]:
		if group != null and group.manager != "":
			return "%s (manages %s)" % [group.manager, group.faction_name]
	return "None"


## Opens a small popup to assign a manager: either one of your hired
## **Manager** staff (who boost this wrestler's draw - each can speak for only
## one wrestler) or, as before, another wrestler on the roster (no effect).
func _open_manager_editor(w: Wrestler, source_link: LinkButton) -> void:
	if not GameState.roster.has(w):
		return
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.custom_minimum_size = Vector2(380, 0)
	popup.add_child(vbox)

	var title_label := Label.new()
	title_label.text = "Assign Manager"
	title_label.theme_type_variation = "H2"
	vbox.add_child(title_label)

	# Every choice: what to store in manager_name, and what to show.
	var entries: Array[Dictionary] = [{"name": "", "label": "None"}]
	for manager in Staff.get_members("Manager"):
		# A staff manager can only look after one client - a wrestler, or (phase 93) a tag team or stable.
		if Staff.get_manager_client(manager.staff_name, null, w) == "":
			entries.append({
				"name": manager.staff_name,
				"label": "%s  (staff manager, %s)" % [manager.staff_name, MatchEngine.format_star_rating(manager.ability / 20.0, false)],
			})
	for other in GameState.roster:
		if other != w:
			entries.append({"name": other.wrestler_name, "label": other.wrestler_name})

	var dropdown := OptionButton.new()
	for i in range(entries.size()):
		dropdown.add_item(entries[i]["label"])
		if entries[i]["name"] == w.manager_name:
			dropdown.select(i)
	vbox.add_child(dropdown)

	if Staff.get_members("Manager").is_empty():
		var hint := UITheme.label("Hire a Manager on the Staff screen to give a wrestler a real boost.", "Small")
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		hint.custom_minimum_size = Vector2(340, 0)
		vbox.add_child(hint)

	var save_button := Button.new()
	save_button.text = "Save"
	UITheme.make_primary(save_button)
	vbox.add_child(save_button)

	save_button.pressed.connect(func():
		w.manager_name = entries[dropdown.get_selected()]["name"]
		source_link.text = w.manager_name if w.manager_name != "" else _group_manager_text(w)
		popup.hide()
		popup.queue_free()
	)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)

## The attribute groups - FM's Technical/Mental/Physical layout, split into Styles/Physical/Mental/Character to fit the wrestling stat set.
## Each stat is a name, a coloured bar and a number, coloured by tier (red poor -> green good -> teal elite). Since the user asked for
## attributes to be "on the overview" (they are the first thing a player looks for), this block heads the Overview and the separate
## Attributes & Styles tab is gone. Bars are fixed at COMPACT_BAR_WIDTH (about half the old stretched length) and each column is only as
## wide as its rows, so a group's underline ends with its numbers. For one of yours the freed width on the right holds their Status
## (_build_status_block - condition, morale, momentum and the body chart), with a hairline between.
const COMPACT_BAR_WIDTH: float = 170.0


func _build_attributes_section(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("Attributes")
	var body: VBoxContainer = UITheme.card_body(card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 44)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 44)
	row.add_child(columns)

	var style_stats: Array = [
		["Brawling", w.brawling], ["Technical", w.technical],
		["Submission", w.submission], ["High Flying", w.high_flying],
		["Hardcore", w.hardcore], ["Powerhouse", w.powerhouse],
	]
	var physical_stats: Array = [
		["Strength", w.strength], ["Stamina", w.stamina], ["Fitness", w.fitness],
		["Balance", w.balance], ["Aerial Ability", w.aerial_ability],
		["Speed", w.speed], ["Agility", w.agility], ["Resilience", w.resilience],
	]
	var mental_stats: Array = [
		["Teamwork", w.teamwork], ["Work Rate", w.work_rate], ["Vision", w.vision],
		["Selling", w.selling], ["Flair", w.flair], ["Leadership", w.leadership],
		["Determination", w.determination], ["Decisions", w.decisions],
		["Concentration", w.concentration], ["Composure", w.composure],
		["Bravery", w.bravery], ["Anticipation", w.anticipation],
		["Aggression", w.aggression],
	]
	var character_stats: Array = [
		["Charisma", w.charisma], ["Mic Skills", w.mic_skills],
		["Star Power", w.star_power],
	]

	# (After phase 99) For someone the scouts don't know fully, styles, the mental side and character show only what they've seen
	# (Scouting.get_scouted_style); anyone can see the physical side.
	var masked: Wrestler = w if _is_masked(w) else null
	# The 13-row Mental group would set the card's height on its own, so the columns are evened out: Character sits under Styles, and
	# Mental runs on into a fourth column under a heading-less continuation of its underline.
	var first := VBoxContainer.new()
	first.add_theme_constant_override("separation", 14)
	first.add_child(_build_stat_column("Styles", style_stats, UITheme.GOLD, masked))
	first.add_child(_build_stat_column("Character", character_stats, UITheme.TEAL, masked))
	columns.add_child(first)
	columns.add_child(_build_stat_column("Physical", physical_stats, UITheme.BLUE))
	var split: int = ceili(mental_stats.size() / 2.0)
	columns.add_child(_build_stat_column("Mental", mental_stats.slice(0, split), UITheme.PURPLE, masked))
	columns.add_child(_build_stat_column(" ", mental_stats.slice(split), UITheme.PURPLE, masked))
	if GameState.roster.has(w):
		var divider := VSeparator.new()
		divider.add_theme_stylebox_override("separator", _vertical_line())
		row.add_child(divider)
		var status: Control = _build_status_block(w)
		status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(status)
	body.add_child(row)
	# (Phase 100) What the numbers are measured against: a woman's 90 strength is 90 among women (Physique).
	var scale_note := UITheme.label(Physique.describe_scale(w), "Caption")
	scale_note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	body.add_child(scale_note)
	return card


## One attribute group: a coloured heading, then a row per stat. `masked_for` (a wrestler the scouts don't know fully): each value shows
## as the scouts see it - a range or "???" in place of the bar and number until they know it exactly.
func _build_stat_column(title: String, stats: Array, heading_color: Color, masked_for: Wrestler = null) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	_add_group_heading(column, title, heading_color)

	for stat_pair in stats:
		var stat_name: String = stat_pair[0]
		var stat_value: int = stat_pair[1]

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)

		var name_label := UITheme.label(stat_name)
		name_label.custom_minimum_size.x = 150
		row.add_child(name_label)

		if masked_for != null:
			var shown: String = Scouting.get_scouted_style(masked_for, stat_value)
			if shown != str(stat_value):
				var hidden := UITheme.label(shown, "Dim")
				hidden.add_theme_color_override("font_color", UITheme.TEXT_MUTED if shown == Scouting.UNKNOWN else UITheme.TEXT_DIM)
				# Rows are fixed-width, so the "???" sits where the number would rather than at the column's far edge.
				hidden.custom_minimum_size.x = COMPACT_BAR_WIDTH + 12 + 38
				hidden.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				row.add_child(hidden)
				column.add_child(row)
				continue

		row.add_child(UITheme.stat_bar(stat_value, COMPACT_BAR_WIDTH))

		var value_label := UITheme.label(str(stat_value), "H3")
		value_label.add_theme_color_override("font_color", UITheme.stat_color(stat_value))
		value_label.custom_minimum_size.x = 38
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value_label)

		column.add_child(row)

	return column


## (Phase 74) A small body chart (BodyConditionView - hover a zone for its health and any injury) beside the weakest zone and the injury,
## with a link to the Medical screen for the full picture.
func _build_body_preview(w: Wrestler) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var figure := BodyConditionView.new()
	figure.custom_minimum_size = Vector2(120, 190)
	figure.set_wrestler(w)
	row.add_child(figure)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(UITheme.caption("Body"))
	var weakest: String = Medical.get_weakest_part(w)
	var weakest_value: int = w.get_body_part_condition(weakest)
	var weakest_label := UITheme.label("All zones healthy" if weakest_value >= 85 else "Weakest: %s %d%% (%s)" % [Medical.get_part_label(weakest), weakest_value, BodyConditionView.zone_word(weakest_value)])
	weakest_label.add_theme_color_override("font_color", BodyConditionView.zone_color(weakest_value))
	column.add_child(weakest_label)
	if w.is_injured:
		var injury_label := UITheme.label("%s - %s" % [Medical.describe_injury(w), UITheme.plural(w.injury_weeks_remaining, "week")])
		injury_label.add_theme_color_override("font_color", UITheme.RED)
		column.add_child(injury_label)
	column.add_child(UITheme.label("Hover a zone for details.", "Small"))
	if GameState.roster.has(w):
		var medical_link := LinkButton.new()
		medical_link.text = "Open Medical"
		medical_link.pressed.connect(func(): UIManager.show_screen("res://ui/screens/medical_screen.tscn"))
		column.add_child(medical_link)
	row.add_child(column)
	return row


## A group heading as the attribute columns draw it: a small coloured caption over a 2px rule of the same colour.
func _add_group_heading(column: VBoxContainer, title: String, color: Color) -> void:
	var title_label := UITheme.label(title, "Caption")
	title_label.add_theme_color_override("font_color", color)
	column.add_child(title_label)
	var underline := ColorRect.new()
	underline.color = color
	underline.custom_minimum_size = Vector2(0, 2)
	column.add_child(underline)


## STATUS, beside the attributes (the user: fit "the status/medical window" into the space the shorter columns freed): Popularity /
## Morale / Condition as coloured bars, Momentum as a signed value, then the body chart. It is a group in the Attributes card - with
## the same heading and rule - rather than a card of its own. Personality moved up to the header's facts (its description is the tooltip).
func _build_status_block(w: Wrestler) -> Control:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	_add_group_heading(body, "Status", UITheme.GREEN)

	body.add_child(_build_status_row("Popularity", w.popularity, "%d%%" % w.popularity))
	body.add_child(_build_status_row("Morale", w.morale, str(w.morale)))
	body.add_child(_build_status_row("Condition", w.condition, "%d%%" % w.condition))

	# Momentum runs -50 (slump) to +50 (hot streak).
	var momentum_color: Color = UITheme.GREEN if w.momentum > 0 else (UITheme.RED if w.momentum < 0 else UITheme.TEXT_DIM)
	var momentum_row := HBoxContainer.new()
	momentum_row.add_theme_constant_override("separation", 12)
	var momentum_name := UITheme.label("Momentum")
	momentum_name.custom_minimum_size.x = 130
	momentum_row.add_child(momentum_name)
	var momentum_bar: ProgressBar = UITheme.stat_bar(w.momentum, 70, momentum_color, -50.0, 50.0)
	momentum_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	momentum_row.add_child(momentum_bar)
	var momentum_value := UITheme.label("%+d" % w.momentum, "H3")
	momentum_value.add_theme_color_override("font_color", momentum_color)
	momentum_value.custom_minimum_size.x = 70
	momentum_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	momentum_row.add_child(momentum_value)
	body.add_child(momentum_row)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 6
	body.add_child(spacer)
	body.add_child(_build_body_preview(w))
	# (Phase 115) Old injuries that never fully heal.
	var scars: String = Medical.describe_scars(w)
	if scars != "":
		var old := UITheme.label("Old injuries: %s" % scars, "Small")
		old.add_theme_color_override("font_color", UITheme.ORANGE)
		old.autowrap_mode = TextServer.AUTOWRAP_WORD
		body.add_child(old)
	return body


func _build_status_row(label_text: String, value_0_to_100: int, value_text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var name_label := UITheme.label(label_text)
	name_label.custom_minimum_size.x = 130
	row.add_child(name_label)

	var bar: ProgressBar = UITheme.stat_bar(value_0_to_100, 70)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bar)

	var value_label := UITheme.label(value_text, "H3")
	value_label.add_theme_color_override("font_color", UITheme.stat_color(value_0_to_100))
	value_label.custom_minimum_size.x = 70
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	return row


## Matches / Wins / Losses / Draws / DQs as big stat tiles, plus win rate.
## All start at 0 for a fresh wrestler and accumulate as matches get
## booked (MatchEngine.book_match updates these).
func _build_career_history_section(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("Career")
	var body: VBoxContainer = UITheme.card_body(card)

	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 34)
	tiles.add_child(UITheme.stat_tile("Matches", str(w.career_matches)))
	tiles.add_child(UITheme.stat_tile("Wins", str(w.career_wins), UITheme.GREEN))
	tiles.add_child(UITheme.stat_tile("Losses", str(w.career_losses), UITheme.RED))
	tiles.add_child(UITheme.stat_tile("Draws", str(w.career_draws), UITheme.TEXT_DIM))
	tiles.add_child(UITheme.stat_tile("DQs", str(w.career_dqs), UITheme.TEXT_DIM))
	body.add_child(tiles)

	if w.career_matches > 0:
		var win_rate: float = 100.0 * w.career_wins / w.career_matches
		body.add_child(UITheme.kv("Win rate", "%d%%" % int(round(win_rate)), UITheme.stat_color(win_rate)))
	return card


## Lists every completed title reign, e.g.
## "WWE Heavyweight (33 days - 1 defence - Aug 2011 - Sept 2011)".
## Filled in by Title.archive_current_reign() whenever a reign ends.
func _build_title_history_section(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.titled_card("Title History")
	var body: VBoxContainer = UITheme.card_body(card)

	if w.title_reigns.is_empty():
		body.add_child(UITheme.label("No title reigns yet.", "Dim"))
	else:
		for reign in w.title_reigns:
			var reign_label := UITheme.label(reign.get_display())
			reign_label.custom_minimum_size.x = 300
			reign_label.autowrap_mode = TextServer.AUTOWRAP_WORD
			body.add_child(reign_label)
	return card
