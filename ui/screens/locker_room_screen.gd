extends Control

## Attach to LockerRoomScreen root. The backstage picture: who gets on with whom, who can't
## stand each other (and who refuses to work together), and how every wrestler feels about -
## and how the fans are reacting to - their gimmick. Two tables:
## - **Relationships**: every notable pair on your roster (friends and enemies). Click a row to
##   see why and to sit them down, if they don't get on.
## - **Gimmicks**: every wrestler's character. Click a row to change it.
## Rules are in simulation/relationships.gd and simulation/gimmicks.gd. A LOCKED-FRAME screen (see UITheme.locked_page): each table is a tab, with the summary
## tiles above it. Rebuilt by _build_screen(); a tab change rebuilds only the body.

## (Phase 109) "Politics": who is lobbying you for what, and the roster's cliques (Politics).
const TABS: Array[String] = ["Relationships & Grudges", "Gimmick Satisfaction", "Leadership & Discipline", "Politics"]
const PAIR_COLUMNS: Array[String] = ["Wrestler", "With", "Relationship", "Why", "Together"]
const PAIR_WIDTHS: Array[int] = [240, 240, 210, 330, 200]
const GIMMICK_COLUMNS: Array[String] = ["Wrestler", "Gimmick", "Suits them", "Fans", "Their view", "In it for"]
const GIMMICK_WIDTHS: Array[int] = [240, 240, 140, 150, 150, 160]

@onready var page: VBoxContainer = $Page

var _tab: String = TABS[0]
var _body: VBoxContainer = null
var _bad_only: bool = false
var _pair_slot: VBoxContainer = null
var _pair_card: PanelContainer = null


func _ready() -> void:
	_build_screen()


func _build_screen() -> void:
	if GameState.promotion == null:
		var empty: Dictionary = UITheme.scroll_frame(page, "Locker Room")
		empty["content"].add_child(UITheme.label("No game in progress.", "Dim"))
		return
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	var frame: Dictionary = UITheme.rebuild_frame(page, "Locker Room", "Who gets on, who doesn't, and how everyone feels about their gimmick", TABS, _tab, _on_tab_chosen)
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
	_body.add_child(_build_tiles())
	if _tab == TABS[2]:
		# (Phase 65) With brand leaders as well, the tab can outgrow the frame: it scrolls.
		var inner: VBoxContainer = UITheme.scroll_body(_body)
		inner.add_theme_constant_override("separation", 20)
		inner.add_child(_build_leadership_card())
		if Brands.is_split():
			inner.add_child(_build_brand_leaders_card())
		inner.add_child(_build_discipline_card())
		return
	if _tab == TABS[3]:
		var politics: VBoxContainer = UITheme.scroll_body(_body)
		politics.add_theme_constant_override("separation", 20)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		for side in [_build_agendas_card(), _build_cliques_card()]:
			side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			row.add_child(side)
		politics.add_child(row)
		return
	var card: Control = _build_pairs_card() if _tab == TABS[0] else _build_gimmicks_card()
	UITheme.fill(card)
	_body.add_child(card)

func _build_tiles() -> Control:
	var friends: int = 0
	var tense: int = 0
	var refusing: int = 0
	for pair in Relationships.get_roster_pairs(Relationships.FRIEND):
		var value: int = int(pair["v"])
		if value >= Relationships.FRIEND:
			friends += 1
		elif value <= Relationships.ENEMY:
			refusing += 1
			tense += 1
		elif value <= Relationships.DISLIKE:
			tense += 1
	var unhappy: int = 0
	for w in GameState.roster:
		if w.gimmick_liking < 45:
			unhappy += 1
	var tiles: Array = [
		["Friendships", str(friends), UITheme.GREEN],
		["Bad feeling", str(tense), UITheme.ORANGE if tense > 0 else UITheme.GREEN],
		["Won't work together", str(refusing), UITheme.RED if refusing > 0 else UITheme.GREEN],
		["Unhappy with gimmick", str(unhappy), UITheme.ORANGE if unhappy > 0 else UITheme.GREEN],
	]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	for tile in tiles:
		var card: PanelContainer = UITheme.card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(UITheme.stat_tile(tile[0], tile[1], tile[2]))
		row.add_child(card)
	return row


# --- Politics (phase 109) ---------------------------------------------------------------------------

## Who is lobbying you: each politician, what they want and how your booking is answering it so far.
func _build_agendas_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Lobbying")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var agendas: Array[Dictionary] = Politics.get_agendas()
	if agendas.is_empty():
		body.add_child(UITheme.label("Nobody is lobbying you right now.", "Dim"))
	for entry in agendas:
		var w: Wrestler = entry["politician"]
		var agenda: Dictionary = entry["agenda"]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		var who := UITheme.label(w.wrestler_name, "H3")
		who.custom_minimum_size.x = 260
		line.add_child(who)
		var push: bool = String(agenda["kind"]) == "push"
		line.add_child(UITheme.badge("Push a friend" if push else "Bury a rival", UITheme.GREEN if push else UITheme.RED))
		var what := UITheme.label(Politics.describe_agenda(agenda), "Dim")
		what.autowrap_mode = TextServer.AUTOWRAP_WORD
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(what)
		body.add_child(line)
	var hint := UITheme.label("Influential wrestlers (influence %d+) lobby now and then - for a friend's push, or against someone they can't stand. Your booking is the answer: give them the results and they're grateful; ignore them and they (and their clique) resent it." % Politics.POLITICS_MIN, "Small")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	body.add_child(hint)
	return card


## The roster's cliques: the leader and everyone in it.
func _build_cliques_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Cliques")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var cliques: Array[Dictionary] = Politics.get_cliques()
	if cliques.is_empty():
		body.add_child(UITheme.label("No cliques: nobody influential has a circle of friends around them.", "Dim"))
	for clique in cliques:
		var leader: Wrestler = clique["leader"]
		var others: PackedStringArray = []
		for member: Wrestler in clique["members"]:
			if member != leader:
				others.append(member.wrestler_name)
		body.add_child(UITheme.kv("%s's clique" % leader.wrestler_name, ", ".join(others)))
	var hint := UITheme.label("A clique is an influential leader (%d+) and friends who are all friends with each other. Its morale moves together, letting one of them go upsets the rest, and the leader's lobbying carries the whole clique." % Politics.CLIQUE_LEADER_MIN, "Small")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	body.add_child(hint)
	return card


# --- Relationships ---------------------------------------------------------------------------------

func _build_pairs_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Relationships")
	_pair_card = card
	var body: VBoxContainer = UITheme.card_body(card)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	var hint := UITheme.label("Wrestlers who can't stand each other still work together, but the matches are stiffer and riskier. Bitter enemies refuse to work together at all: you can't book them in the same match, team or storyline. Time heals, a Talent Relations department helps, and you can sit them down.", "Dim")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	top_row.add_child(hint)
	var toggle := CheckButton.new()
	toggle.text = "Only problems"
	toggle.button_pressed = _bad_only
	toggle.toggled.connect(func(pressed: bool):
		_bad_only = pressed
		_refresh_pairs()
	)
	top_row.add_child(toggle)
	body.add_child(top_row)
	_pair_slot = VBoxContainer.new()
	UITheme.fill(_pair_slot)
	body.add_child(_pair_slot)
	_refresh_pairs()
	return card


func _refresh_pairs() -> void:
	for child in _pair_slot.get_children():
		_pair_slot.remove_child(child)
		child.queue_free()
	var pairs: Array[Dictionary] = []
	for pair in Relationships.get_roster_pairs(Relationships.FRIEND):
		if not _bad_only or int(pair["v"]) <= Relationships.DISLIKE:
			pairs.append(pair)
	if pairs.is_empty():
		_pair_slot.add_child(UITheme.label("Nothing to report." if _bad_only else "Nobody on the roster has formed a strong friendship or grudge yet.", "Dim"))
		return
	var tree: Tree = _make_tree(PAIR_COLUMNS, PAIR_WIDTHS, mini(pairs.size(), 14))
	var root: TreeItem = tree.create_item()
	for i in range(pairs.size()):
		var pair: Dictionary = pairs[i]
		var value: int = int(pair["v"])
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, pair)
		item.set_text(0, pair["a"].wrestler_name)
		item.set_custom_font(0, UITheme.heading_font())
		item.set_text(1, pair["b"].wrestler_name)
		item.set_custom_font(1, UITheme.heading_font())
		item.set_text(2, Relationships.get_word(value))
		item.set_custom_color(2, Relationships.get_tier_color(value))
		item.set_custom_font(2, UITheme.heading_font())
		item.set_text(3, String(pair["why"]))
		item.set_custom_color(3, UITheme.TEXT_DIM)
		var together: String = ""
		if Relationships._share_group(pair["a"], pair["b"]):
			together = "Same group"
		if value <= Relationships.ENEMY:
			together = "Refuse to work together" if together == "" else "Same group - refuse"
		item.set_text(4, together)
		item.set_custom_color(4, UITheme.RED if value <= Relationships.ENEMY else UITheme.TEXT_DIM)
		_stripe(item, i, PAIR_COLUMNS.size())
	tree.item_selected.connect(_on_pair_selected.bind(tree))
	_pair_slot.add_child(tree)
	UITheme.fill_chain(tree, _pair_card)


func _on_pair_selected(tree: Tree) -> void:
	var item: TreeItem = tree.get_selected()
	if item == null:
		return
	var pair: Dictionary = item.get_metadata(0)
	# Clear the row so clicking the same pair again after closing re-opens it.
	tree.deselect_all()
	_open_pair_popup(pair["a"], pair["b"])


## A small card for one pair: how they feel, why, and a Sit Them Down button. A modal OverlayPanel: the dimmed
## backdrop swallows outside clicks, so only Close (or Escape) dismisses it.
func _open_pair_popup(a: Wrestler, b: Wrestler) -> void:
	var popup := OverlayPanel.new()
	add_child(popup)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.custom_minimum_size = Vector2(520, 0)
	var value: int = Relationships.get_bond(a, b.wrestler_name)
	vbox.add_child(UITheme.label("%s and %s" % [a.wrestler_name, b.wrestler_name], "H2"))
	var word := UITheme.badge(Relationships.get_word(value), Relationships.get_tier_color(value))
	vbox.add_child(word)
	var why: String = Relationships.get_why(a, b.wrestler_name)
	if why != "":
		vbox.add_child(UITheme.label("Reason: %s." % why, "Dim"))
	var effect: String = "They work well together."
	if value <= Relationships.ENEMY:
		effect = "They refuse to work together: you can't book them in the same match, team or storyline."
	elif value <= Relationships.DISLIKE:
		effect = "They will work together, but expect stiff, riskier matches."
	elif value >= Relationships.FRIEND:
		effect = "Friends make each other better as partners, and look after each other as opponents."
	var effect_label := UITheme.label(effect)
	effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	effect_label.custom_minimum_size = Vector2(480, 0)
	vbox.add_child(effect_label)
	if value <= Relationships.DISLIKE:
		var error: String = Relationships.check_can_mediate(a, b)
		var chance: float = Relationships.get_mediate_chance(a, b)
		var chance_word: String = "a poor" if chance < 0.25 else ("a fair" if chance < 0.45 else "a good")
		var talk := Button.new()
		talk.text = "Sit them down (%s chance)" % chance_word.replace("a ", "")
		UITheme.make_primary(talk)
		talk.disabled = error != ""
		talk.pressed.connect(func():
			var result: Dictionary = Relationships.mediate(a, b)
			UIManager.show_toast(String(result["text"]), not bool(result["ok"]))
			popup.close()
			_build_screen()
		)
		vbox.add_child(talk)
		if error != "":
			var note := UITheme.label(error, "Small")
			note.add_theme_color_override("font_color", UITheme.ORANGE)
			vbox.add_child(note)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(popup.close)
	vbox.add_child(close)
	popup.present(vbox)


# --- Gimmicks ----------------------------------------------------------------------------------------------

func _build_gimmicks_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Gimmicks")
	var body: VBoxContainer = UITheme.card_body(card)
	var hint := UITheme.label("A gimmick that suits a wrestler and is hot with the fans makes them a bigger draw and speeds their rise. A wrestler unhappy with their character loses morale and will eventually ask to change it. Click a row to change a gimmick.", "Dim")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(hint)
	if GameState.roster.is_empty():
		body.add_child(UITheme.label("Nobody on the roster.", "Dim"))
		return card
	var list: Array[Wrestler] = GameState.roster.duplicate()
	list.sort_custom(func(x: Wrestler, y: Wrestler) -> bool: return x.gimmick_liking < y.gimmick_liking)
	var tree: Tree = _make_tree(GIMMICK_COLUMNS, GIMMICK_WIDTHS, list.size())
	var root: TreeItem = tree.create_item()
	for i in range(list.size()):
		var w: Wrestler = list[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, w)
		item.set_text(0, w.wrestler_name)
		item.set_custom_font(0, UITheme.heading_font())
		item.set_text(1, w.gimmick)
		item.set_custom_color(1, UITheme.GOLD_LIGHT)
		var fit: int = Gimmicks.get_fit(w, w.gimmick)
		item.set_text(2, Gimmicks.get_fit_word(fit))
		item.set_custom_color(2, UITheme.tier_color(Gimmicks.get_fit_index(fit)))
		item.set_text(3, Gimmicks.get_fans_word(w.gimmick_over))
		item.set_custom_color(3, UITheme.tier_color(Gimmicks.get_fans_index(w.gimmick_over)))
		item.set_text(4, Gimmicks.get_liking_word(w.gimmick_liking))
		item.set_custom_color(4, UITheme.tier_color(Gimmicks.get_liking_index(w.gimmick_liking)))
		item.set_custom_font(4, UITheme.heading_font())
		var months: int = Gimmicks.get_months_in_gimmick(w)
		item.set_text(5, UITheme.plural(months, "month"))
		item.set_custom_color(5, UITheme.ORANGE if months >= Gimmicks.STALE_AFTER_MONTHS else UITheme.TEXT_DIM)
		_stripe(item, i, GIMMICK_COLUMNS.size())
	tree.item_selected.connect(_on_gimmick_row.bind(tree))
	body.add_child(tree)
	UITheme.fill_chain(tree, card)
	return card


func _on_gimmick_row(tree: Tree) -> void:
	var item: TreeItem = tree.get_selected()
	if item == null:
		return
	var popup := GimmickPopup.new()
	add_child(popup)
	popup.changed.connect(_build_screen)
	popup.open(item.get_metadata(0))


# --- Leadership --------------------------------------------------------------------------------------------

## Who the roster looks to backstage (see LockerRoom): the current leader and what they do for you, or - with none - who is eligible.
func _build_leadership_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Locker Room Leader")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var leader: Wrestler = LockerRoom.get_leader()
	if leader != null:
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		top.add_child(UITheme.label(leader.wrestler_name, "H2"))
		top.add_child(UITheme.badge(LockerRoom.get_effectiveness_word(leader), UITheme.tier_color(clampi(int(LockerRoom.get_effectiveness(leader) * 4.0), 0, 4))))
		body.add_child(top)
		var effect := UITheme.label(
			"Softens the roster's mood when the promotion is losing money, cools backstage arguments before they boil over, and keeps talent under %d less likely to blow up online." % LockerRoom.YOUNG_MAX_AGE,
			"Small")
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD
		effect.custom_minimum_size = Vector2(760, 0)
		body.add_child(effect)
		var end_button := Button.new()
		end_button.text = "Stand them down"
		end_button.pressed.connect(func():
			LockerRoom.clear_leader()
			_build_screen()
		)
		body.add_child(end_button)
		return card

	var hint := UITheme.label(
		"A respected veteran (%d or older, a real leader (%d+ leadership) and a name in their own right) can be pointed to as the room's own leader - it costs nothing, but who you pick matters." % [LockerRoom.MIN_AGE, LockerRoom.MIN_LEADERSHIP],
		"Dim")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.custom_minimum_size = Vector2(760, 0)
	body.add_child(hint)
	var eligible: Array[Wrestler] = LockerRoom.get_eligible()
	if eligible.is_empty():
		body.add_child(UITheme.label("Nobody on your roster fits the bill yet.", "Small"))
		return card
	for w in eligible.slice(0, 6):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var name_label := UITheme.label(w.wrestler_name, "H3")
		name_label.custom_minimum_size = Vector2(240, 0)
		row.add_child(name_label)
		var word := UITheme.label(LockerRoom.get_effectiveness_word(w), "Small")
		word.custom_minimum_size = Vector2(140, 0)
		row.add_child(word)
		var make_button := Button.new()
		make_button.text = "Make Leader"
		make_button.pressed.connect(func():
			var problem: String = LockerRoom.set_leader(w)
			if problem != "":
				UIManager.show_toast(problem, true)
			else:
				UIManager.show_toast("%s is now your Locker Room Leader" % w.wrestler_name)
			_build_screen()
		)
		row.add_child(make_button)
		body.add_child(row)
	return card


# --- Brand leaders (phase 65) ----------------------------------------------------------------------------------

## With a split roster: one row per brand - its own Locker Room Leader (with Stand Down) or a drop-down of who on that brand could lead
## it and a Make Leader button. Each brand leader sends a monthly report (LockerRoom.monthly_brand_reports).
func _build_brand_leaders_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Brand Locker Room Leaders")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var hint := UITheme.label("Each brand can have its own leader: its wrestlers look to them rather than the promotion-wide leader, and on the 1st of every month they report on their room - bubbling feuds, who is down, and who they would sit down.", "Dim")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.custom_minimum_size = Vector2(760, 0)
	body.add_child(hint)
	for brand in GameState.brands:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var brand_label := UITheme.label(brand.brand_name, "H3")
		brand_label.add_theme_color_override("font_color", UITheme.readable(brand.color))
		brand_label.custom_minimum_size = Vector2(160, 0)
		row.add_child(brand_label)
		var leader: Wrestler = LockerRoom.get_brand_leader(brand)
		if leader != null:
			var name_label := UITheme.label(leader.wrestler_name, "H3")
			name_label.custom_minimum_size = Vector2(240, 0)
			row.add_child(name_label)
			row.add_child(UITheme.badge(LockerRoom.get_effectiveness_word(leader), UITheme.tier_color(clampi(int(LockerRoom.get_effectiveness(leader) * 4.0), 0, 4))))
			var stand_down := Button.new()
			stand_down.text = "Stand them down"
			stand_down.pressed.connect(_on_brand_leader_cleared.bind(brand))
			row.add_child(stand_down)
		else:
			var eligible: Array[Wrestler] = LockerRoom.get_brand_eligible(brand)
			if eligible.is_empty():
				row.add_child(UITheme.label("Nobody on %s fits the bill yet." % brand.brand_name, "Small"))
			else:
				var picker := OptionButton.new()
				for w in eligible:
					picker.add_item("%s (%s)" % [w.wrestler_name, LockerRoom.get_effectiveness_word(w)])
				row.add_child(picker)
				var make_button := Button.new()
				make_button.text = "Make Leader"
				make_button.pressed.connect(_on_brand_leader_chosen.bind(brand, picker, eligible))
				row.add_child(make_button)
		body.add_child(row)
	return card


func _on_brand_leader_chosen(brand: Brand, picker: OptionButton, eligible: Array[Wrestler]) -> void:
	var w: Wrestler = eligible[picker.get_selected()]
	var problem: String = LockerRoom.set_brand_leader(brand, w)
	if problem != "":
		UIManager.show_toast(problem, true)
	else:
		UIManager.show_toast("%s now leads the %s locker room" % [w.wrestler_name, brand.brand_name])
	_build_screen()


func _on_brand_leader_cleared(brand: Brand) -> void:
	LockerRoom.clear_brand_leader(brand)
	_build_screen()


# --- Discipline ----------------------------------------------------------------------------------------------

## Unexcused no-shows, working stiff and backstage brawls you have to answer for (see Discipline): what's waiting for a decision, and how past ones
## were handled.
func _build_discipline_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Backstage Discipline")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var open: Array[Dictionary] = Discipline.get_open()
	if open.is_empty():
		body.add_child(UITheme.label("Nothing waiting for a decision. A no-show, working stiff or a backstage brawl appears here (and pops up) when it happens.", "Dim"))
	for incident in open:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var text := UITheme.label("%s  -  %s" % [String(Discipline.KIND_LABELS[incident["kind"]]), String(incident["text"])])
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var decide := Button.new()
		decide.text = "Decide"
		UITheme.make_primary(decide)
		decide.pressed.connect(func():
			var popup := DisciplinePopup.new()
			add_child(popup)
			popup.closed.connect(_build_screen)
			popup.open(incident)
		)
		row.add_child(decide)
		body.add_child(row)

	var history: Array[Dictionary] = []
	for i in range(GameState.discipline_incidents.size() - 1, -1, -1):
		var incident: Dictionary = GameState.discipline_incidents[i]
		if incident["status"] == "resolved":
			history.append(incident)
		if history.size() >= 8:
			break
	if not history.is_empty():
		body.add_child(UITheme.caption("How It Was Handled"))
		for incident in history:
			var line := UITheme.label("%s  -  %s: %s" % [String(incident["date"]), String(incident["wrestler"]), String(incident["outcome"])], "Small")
			line.autowrap_mode = TextServer.AUTOWRAP_WORD
			line.custom_minimum_size = Vector2(760, 0)
			line.add_theme_color_override("font_color", UITheme.TEXT_DIM)
			body.add_child(line)
	return card


# --- Shared -----------------------------------------------------------------------------------------------

func _make_tree(columns: Array[String], widths: Array[int], row_count: int) -> Tree:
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
	UITheme.fill_tree(tree)
	return tree


func _stripe(item: TreeItem, index: int, column_count: int) -> void:
	var color: Color = UITheme.BG_CARD if index % 2 == 0 else UITheme.BG_ROW_STRIPE
	for col in range(column_count):
		item.set_custom_bg_color(col, color)
