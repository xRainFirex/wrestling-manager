extends Control

## Attach to BrandsScreen root. Splitting the roster into brands (see simulation/brands.gd). With no split it explains
## the idea and offers the Split button. Once split it is a tabbed screen (the same pattern as Staff, Roster and
## Finances: a fixed header and tab bar, only the tab body changes):
##   Overview - one card per brand: its General Manager (with a picker - phase 65), wrestlers, top stars, champions and shows
##   Roster   - every wrestler with their brand; select some and move them to another brand
##   Draft    - Draft Night (phase 65): start it (every 90 days), then pick for the brand on the clock yourself, let its GM pick, run a
##              whole segment or sim to the end, with every pick's crowd reaction; the last picks, the brand news, and how crossovers work

const TABS: Array[String] = ["Overview", "Roster", "Draft"]

@onready var page: VBoxContainer = $Page

var _tab: String = TABS[0]
var _body: VBoxContainer = null
var _last_picks: Array = []          # the picks of the most recent split or draft (not saved)
var _move_dropdown: OptionButton = null
var _roster_tree: Tree = null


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
	_set_context()
	if not Brands.is_split():
		page.add_child(_build_unsplit())
		return
	# Folder tabs (UITheme.folder_tabs): the tabs joined to one panel whose inside is the tab body.
	var folder: Dictionary = UITheme.folder_tabs(TABS, _tab, _on_tab_chosen)
	page.add_child(folder["root"])
	_body = folder["body"]
	_show_tab()


## (Phase 66) No in-page header: the brands and the head count are the top bar's context.
func _set_context() -> void:
	var subtitle: String = "One roster" if not Brands.is_split() else "%s  -  %s" % [" and ".join(Brands.get_names()), UITheme.plural(GameState.roster.size(), "wrestler")]
	UIManager.set_context("Brands", subtitle)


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
		"Roster":
			_build_roster_tab()
		"Draft":
			_build_draft_tab()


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


# --- No split yet ----------------------------------------------------------------------------------

func _build_unsplit() -> Control:
	var card: PanelContainer = UITheme.titled_card("One Roster")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	for line in [
		"Your whole roster works every show. A bigger promotion can split it into two or three brands, each with its own wrestlers, weekly shows and titles.",
		"A branded show books only its own brand's wrestlers, plus up to %d guests from another brand (a crossover). PPVs and Main Events are open to everyone." % Brands.MAX_GUESTS,
		"Each brand is its own product, so a region takes more shows before it tires of you. You can split by a draft lottery, or a balanced split, or assign everyone yourself; tag teams and stables always stay together.",
	]:
		var text := UITheme.label(line, "Dim")
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		text.custom_minimum_size = Vector2(760, 0)
		body.add_child(text)
	var split_button := Button.new()
	split_button.text = "Split the Roster"
	UITheme.make_primary(split_button)
	split_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	split_button.pressed.connect(_open_split_popup)
	body.add_child(split_button)
	return card


func _open_split_popup() -> void:
	var popup := BrandSplitPopup.new()
	add_child(popup)
	popup.done.connect(_on_split_done)
	popup.open()


func _on_split_done(picks: Array) -> void:
	_last_picks = picks
	_tab = "Overview"
	_build()
	UIManager.request_topbar_refresh()


# --- Overview ---------------------------------------------------------------------------------------

func _build_overview_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	for brand in GameState.brands:
		var card: Control = _build_brand_card(brand)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(card)
	inner.add_child(row)

	var merge := Button.new()
	merge.text = "Merge the Brands"
	UITheme.make_danger(merge)
	merge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	merge.pressed.connect(_confirm_merge)
	inner.add_child(merge)


func _build_brand_card(brand: Brand) -> Control:
	var card: PanelContainer = UITheme.titled_card("")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var title := UITheme.label(brand.brand_name, "H1")
	title.add_theme_color_override("font_color", UITheme.readable(brand.color))
	body.add_child(title)
	body.add_child(_build_gm_row(brand))

	var members: Array[Wrestler] = Brands.get_members(brand.brand_name)
	var faces: int = 0
	var heels: int = 0
	for w in members:
		if w.disposition == "Face":
			faces += 1
		elif w.disposition == "Heel":
			heels += 1
	body.add_child(UITheme.kv("Wrestlers", "%d  (%d face, %d heel)" % [members.size(), faces, heels]))

	members.sort_custom(func(a: Wrestler, b: Wrestler): return a.popularity > b.popularity)
	var stars: Array[String] = []
	for w in members.slice(0, 3):
		stars.append(w.wrestler_name)
	body.add_child(UITheme.kv("Top stars", ", ".join(stars) if not stars.is_empty() else "-"))

	var champions: Array[String] = Brands.get_champions(brand.brand_name)
	body.add_child(UITheme.kv("Champions", ", ".join(champions) if not champions.is_empty() else "None (no title belongs to this brand yet)"))

	var upcoming: int = 0
	for show in GameState.events:
		if show.brand == brand.brand_name and not show.is_completed and not show.is_cancelled:
			upcoming += 1
	var weekly: Array[String] = []
	for series in GameState.show_series:
		if series.active and series.brand == brand.brand_name:
			weekly.append(series.series_name)
	body.add_child(UITheme.kv("Weekly shows", ", ".join(weekly) if not weekly.is_empty() else "None"))
	body.add_child(UITheme.kv("Upcoming shows", str(upcoming)))
	body.add_child(_build_match_rules_row(brand))
	return card


## (Phase 111) The brand's match menu: a MenuButton listing every stipulation with a tick for the ones its shows book; unticking one
## switches it off for this brand (Brand.banned_stipulations - the Match Builder greys it out on the brand's shows).
func _build_match_rules_row(brand: Brand) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var banned: int = brand.banned_stipulations.size()
	row.add_child(UITheme.kv("Match rules", "Every stipulation" if banned == 0 else "%d stipulation%s switched off" % [banned, "" if banned == 1 else "s"],
		UITheme.TEXT if banned == 0 else UITheme.ORANGE))
	var menu := MenuButton.new()
	menu.text = "Edit..."
	menu.flat = false
	var popup: PopupMenu = menu.get_popup()
	popup.hide_on_checkable_item_selection = false
	var names: Array = MatchTypes.STIPULATIONS.keys()
	for i in range(names.size()):
		if String(names[i]) == "Standard":
			continue
		popup.add_check_item(String(names[i]), i)
		popup.set_item_checked(popup.get_item_count() - 1, not brand.banned_stipulations.has(String(names[i])))
	popup.id_pressed.connect(func(id: int) -> void:
		var stip: String = String(names[id])
		var index: int = popup.get_item_index(id)
		if brand.banned_stipulations.has(stip):
			brand.banned_stipulations.erase(stip)
			popup.set_item_checked(index, true)
		else:
			brand.banned_stipulations.append(stip)
			popup.set_item_checked(index, false)
	)
	# Rebuild once the menu closes, so the count above it is right.
	popup.popup_hide.connect(func() -> void: _show_tab())
	row.add_child(menu)
	return row


## (Phase 65) The brand's General Manager and a drop-down to change them: "No General Manager", then Brands.get_gm_candidates
## (the Anonymous GM, staff, roster, alumni). An Anonymous GM's current directive is shown under it.
func _build_gm_row(brand: Brand) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.add_child(UITheme.kv("General Manager", Brands.describe_gm(brand)))
	var candidates: Array[Dictionary] = Brands.get_gm_candidates()
	var picker := OptionButton.new()
	picker.add_item("No General Manager")
	var selected: int = 0
	for i in range(candidates.size()):
		var entry: Dictionary = candidates[i]
		picker.add_item(String(entry["name"]) if entry["kind"] == "Anonymous" else "%s (%s)" % [entry["name"], entry["kind"]])
		if String(entry["name"]) == brand.general_manager:
			selected = i + 1
	picker.select(selected)
	picker.tooltip_text = "A wrestler, a Manager or anyone on staff, an alumnus - or the Anonymous GM, who emails a new directive every Monday."
	picker.item_selected.connect(_on_gm_chosen.bind(brand, candidates))
	column.add_child(picker)
	if not brand.gm_directive.is_empty():
		var order := UITheme.label("This week's directive: %s" % String(brand.gm_directive["text"]), "Small")
		order.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
		order.autowrap_mode = TextServer.AUTOWRAP_WORD
		order.custom_minimum_size = Vector2(300, 0)
		column.add_child(order)
	return column


func _on_gm_chosen(index: int, brand: Brand, candidates: Array[Dictionary]) -> void:
	var gm_name: String = "" if index == 0 else String(candidates[index - 1]["name"])
	var problem: String = Brands.set_gm(brand, gm_name)
	if problem != "":
		UIManager.show_toast(problem, true)
	else:
		UIManager.show_toast("%s: %s" % [brand.brand_name, "no General Manager" if gm_name == "" else "%s is General Manager" % gm_name])
	_show_tab()


func _confirm_merge() -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.custom_minimum_size = Vector2(440, 0)
	popup.add_child(vbox)
	var message := UITheme.label("Merge the brands back into one roster? Every wrestler, show, weekly show and title becomes open to everyone again.", "")
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.custom_minimum_size = Vector2(440, 0)
	vbox.add_child(message)
	var confirm := Button.new()
	confirm.text = "Merge the Brands"
	UITheme.make_danger(confirm)
	confirm.pressed.connect(func():
		Brands.merge()
		popup.hide()
		popup.queue_free()
		_last_picks = []
		_build()
		UIManager.request_topbar_refresh()
	)
	vbox.add_child(confirm)
	var keep := Button.new()
	keep.text = "Keep the Brands"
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


# --- Roster -------------------------------------------------------------------------------------------

func _build_roster_tab() -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	bar.add_child(UITheme.label("Move the selected wrestlers to:", "Dim"))
	_move_dropdown = OptionButton.new()
	for brand_name in Brands.get_names():
		_move_dropdown.add_item(brand_name)
	bar.add_child(_move_dropdown)
	var move := Button.new()
	move.text = "Move"
	UITheme.make_primary(move)
	move.pressed.connect(_move_selected)
	bar.add_child(move)
	var hint := UITheme.label("Click to select, Ctrl-click for several.", "Small")
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(hint)
	_body.add_child(bar)

	_roster_tree = Tree.new()
	_roster_tree.columns = 6
	_roster_tree.column_titles_visible = true
	_roster_tree.hide_root = true
	_roster_tree.select_mode = Tree.SELECT_MULTI
	var titles: Array[String] = ["Name", "Brand", "Role", "Popularity", "Tag team / stable", "Status"]
	var widths: Array[int] = [260, 140, 110, 160, 300, 200]
	for i in range(titles.size()):
		_roster_tree.set_column_title(i, titles[i])
		_roster_tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		_roster_tree.set_column_custom_minimum_width(i, widths[i])
		_roster_tree.set_column_expand(i, false)
	_roster_tree.set_column_expand(titles.size() - 1, true)
	_roster_tree.custom_minimum_size = Vector2(0, 240)
	UITheme.fill(_roster_tree)
	var root: TreeItem = _roster_tree.create_item()
	var members: Array[Wrestler] = GameState.roster.duplicate()
	members.sort_custom(func(a: Wrestler, b: Wrestler):
		if a.brand != b.brand:
			return a.brand < b.brand
		return a.popularity > b.popularity)
	for i in range(members.size()):
		var w: Wrestler = members[i]
		var item: TreeItem = _roster_tree.create_item(root)
		item.set_metadata(0, w)
		item.set_text(0, w.wrestler_name)
		item.set_custom_font(0, UITheme.heading_font())
		item.set_text(1, w.brand if Brands.get_brand(w.brand) != null else "-")
		item.set_custom_color(1, Brands.get_color(w.brand))
		item.set_text(2, w.disposition)
		item.set_custom_color(2, UITheme.disposition_color(w.disposition))
		item.set_text(3, GameState.get_reputation_tier(w.popularity))
		item.set_custom_color(3, UITheme.TEXT_DIM)
		var groups: Array[String] = []
		if w.tag_team_name != "":
			groups.append(w.tag_team_name)
		if w.stable_name != "":
			groups.append(w.stable_name)
		item.set_text(4, ", ".join(groups))
		item.set_custom_color(4, UITheme.TEXT_DIM)
		item.set_text(5, "Injured" if w.is_injured else ("Repackaging" if Alignment.is_repackaging(w) else "Available"))
		item.set_custom_color(5, UITheme.RED if w.is_injured else (UITheme.TEAL if Alignment.is_repackaging(w) else UITheme.TEXT_MUTED))
		item.set_metadata(1, UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE)
		_paint_roster_row(item)
	## The rows' stripe colours are painted over the Tree's own "selected" style, so without this nothing showed which workers were
	## picked. `multi_selected` fires once per row that changes (deferred so a Ctrl-click's whole change lands before repainting).
	_roster_tree.multi_selected.connect(func(_item: TreeItem, _col: int, _selected: bool): _repaint_roster.call_deferred())
	_body.add_child(_roster_tree)


## Repaints every roster row, so rows that just lost their selection go back to their stripe.
func _repaint_roster() -> void:
	if _roster_tree == null or not is_instance_valid(_roster_tree):
		return
	for item in _roster_tree.get_root().get_children():
		_paint_roster_row(item)


## A selected row gets a gold tint across every cell and its name in gold; otherwise it shows its stripe (kept in column 1's
## metadata) and its name in the normal text colour. SELECT_MULTI selects the clicked cell, not the row, so any selected cell counts.
func _paint_roster_row(item: TreeItem) -> void:
	var selected: bool = false
	for col in range(_roster_tree.columns):
		selected = selected or item.is_selected(col)
	var stripe: Color = item.get_metadata(1)
	for col in range(_roster_tree.columns):
		item.set_custom_bg_color(col, UITheme.BG_ROW_SELECTED if selected else stripe)
	if selected:
		item.set_custom_color(0, UITheme.GOLD_LIGHT)
	else:
		item.clear_custom_color(0)


func _move_selected() -> void:
	var target: String = Brands.get_names()[_move_dropdown.get_selected()]
	var moved: int = 0
	var item: TreeItem = _roster_tree.get_next_selected(null)
	while item != null:
		var w: Wrestler = item.get_metadata(0)
		if w.brand != target:
			Brands.assign(w, target)
			moved += 1
		item = _roster_tree.get_next_selected(item)
	if moved > 0:
		UIManager.show_toast("%s moved to %s" % [UITheme.plural(moved, "wrestler"), target])
	_show_tab()


# --- Draft ----------------------------------------------------------------------------------------------

func _build_draft_tab() -> void:
	var inner: VBoxContainer = _scroll_body()

	if Brands.is_draft_live():
		inner.add_child(_build_live_draft_card())
	else:
		var draft_card: PanelContainer = UITheme.titled_card("Draft Night")
		var body: VBoxContainer = UITheme.card_body(draft_card)
		body.add_theme_constant_override("separation", 12)
		var blurb := UITheme.label("Draft Night is a live special: the brands take turns (a snake draft) across the show's segments, each brand's General Manager making the pick - or you making it for them. Every brand keeps the champions of its own titles, and tag teams and stables always stay together. The crowd reacts to every pick, the fans post after every segment, and the dirt sheets review the night. Early picks are flattered, the last ones left aren't. A draft can be held once every %d days." % Brands.DRAFT_COOLDOWN_DAYS, "Dim")
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
		blurb.custom_minimum_size = Vector2(760, 0)
		body.add_child(blurb)
		var problem: String = Brands.check_can_start_draft()
		var buttons := HBoxContainer.new()
		buttons.add_theme_constant_override("separation", 12)
		var draft_button := Button.new()
		draft_button.text = "Start Draft Night"
		UITheme.make_primary(draft_button)
		draft_button.disabled = problem != ""
		draft_button.pressed.connect(_start_draft_night)
		buttons.add_child(draft_button)
		var quick_button := Button.new()
		quick_button.text = "Quick Draft (GMs pick everything)"
		quick_button.disabled = problem != ""
		quick_button.pressed.connect(_hold_draft)
		buttons.add_child(quick_button)
		body.add_child(buttons)
		if problem != "":
			body.add_child(UITheme.label(problem, "Small"))
		inner.add_child(draft_card)

	var last_picks: Array = GameState.brand_state.get("last_picks", _last_picks)
	var picks_card: PanelContainer = UITheme.titled_card("Latest Picks")
	var picks_body: VBoxContainer = UITheme.card_body(picks_card)
	if last_picks.is_empty():
		picks_body.add_child(UITheme.label("Nothing to show yet. The first picks of the next draft or split appear here.", "Dim"))
	else:
		var shown: int = mini(last_picks.size(), 16)
		for i in range(shown):
			picks_body.add_child(_pick_line(last_picks[i]))
		if last_picks.size() > shown:
			picks_body.add_child(UITheme.label("...and %d more." % (last_picks.size() - shown), "Small"))
	inner.add_child(picks_card)

	var news_card: PanelContainer = UITheme.titled_card("Brand News")
	var news_body: VBoxContainer = UITheme.card_body(news_card)
	var log: Array = GameState.brand_state.get("log", [])
	if log.is_empty():
		news_body.add_child(UITheme.label("Nothing yet.", "Dim"))
	for i in range(log.size() - 1, -1, -1):
		var entry: Dictionary = log[i]
		var text := UITheme.label("%s  -  %s" % [entry["date"], entry["text"]], "Small")
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		text.custom_minimum_size = Vector2(760, 0)
		news_body.add_child(text)
	inner.add_child(news_card)

	var rules_card: PanelContainer = UITheme.titled_card("Crossovers")
	var rules_body: VBoxContainer = UITheme.card_body(rules_card)
	var rules := UITheme.label("A branded show can carry up to %d guests from other brands, so a big feud can cross over without a PPV. A PPV or Main Event is open to everyone. Wrestlers on a title's brand defend it on that brand's shows, or on an open show." % Brands.MAX_GUESTS, "Dim")
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD
	rules.custom_minimum_size = Vector2(760, 0)
	rules_body.add_child(rules)
	inner.add_child(rules_card)


func _hold_draft() -> void:
	var result: Dictionary = Brands.draft()
	UIManager.show_toast(String(result["text"]), not bool(result["ok"]))
	if result["ok"]:
		_last_picks = result["picks"]
		UIManager.request_topbar_refresh()
	_show_tab()


# --- Draft Night (phase 65) -------------------------------------------------------------------------------

## One pick: number, wrestler, brand, and (a Draft Night pick) who made it and the crowd's reaction.
func _pick_line(pick: Dictionary) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	var number := UITheme.label("#%d" % int(pick["pick"]), "Dim")
	number.custom_minimum_size.x = 46
	line.add_child(number)
	var who := UITheme.label(String(pick["wrestler"]), "H3")
	who.custom_minimum_size.x = 260
	line.add_child(who)
	var brand_label := UITheme.label(String(pick["brand"]))
	brand_label.add_theme_color_override("font_color", Brands.get_color(String(pick["brand"])))
	brand_label.custom_minimum_size.x = 120
	line.add_child(brand_label)
	if pick.has("reaction"):
		var by := UITheme.label(String(pick["by"]), "Small")
		by.custom_minimum_size.x = 70
		line.add_child(by)
		var reaction := UITheme.label(String(pick["reaction"]), "Small")
		var tone: int = int(pick["tone"])
		reaction.add_theme_color_override("font_color", UITheme.GREEN if tone > 0 else (UITheme.ORANGE if tone < 0 else UITheme.TEXT_DIM))
		reaction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reaction.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.add_child(reaction)
	return line


## The live broadcast: the segment, the brand on the clock and its GM's choice, a drop-down of the pool to pick yourself, and the
## night's picks so far (newest first).
func _build_live_draft_card() -> Control:
	var night: Dictionary = Brands.get_draft_night()
	var card: PanelContainer = UITheme.titled_card("Draft Night - LIVE")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var clock: String = Brands.get_on_the_clock()
	var brand: Brand = Brands.get_brand(clock)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(UITheme.badge(Brands.get_segment_name(int(night["segment"])), UITheme.GOLD))
	var on_clock := UITheme.label("On the clock: %s" % clock, "H2")
	on_clock.add_theme_color_override("font_color", Brands.get_color(clock))
	top.add_child(on_clock)
	top.add_child(UITheme.label("GM: %s" % (Brands.describe_gm(brand) if brand != null else "None"), "Dim"))
	top.add_child(UITheme.label("%d left in the pool" % (night["pool"] as Array).size(), "Small"))
	body.add_child(top)

	var pool: Array = night["pool"]
	var suggestion: String = Brands.get_gm_choice(clock)
	body.add_child(UITheme.label("The %s war room is leaning towards %s." % [clock, suggestion], "Small"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var pool_option := OptionButton.new()
	for i in range(pool.size()):
		var w: Wrestler = GameState.get_wrestler_by_name(String(pool[i]))
		var label: String = String(pool[i])
		if w != null:
			label = "%s  -  %s, %s" % [pool[i], MatchEngine.format_star_rating(w.get_overall_rating() / 20.0, false), GameState.get_reputation_tier(w.popularity)]
		pool_option.add_item(label)
	row.add_child(pool_option)
	var mine := Button.new()
	mine.text = "Make the Pick"
	UITheme.make_primary(mine)
	mine.disabled = pool.is_empty()
	mine.pressed.connect(func(): _draft_pick(String(pool[pool_option.get_selected()]) if not pool.is_empty() else ""))
	row.add_child(mine)
	var gm_pick := Button.new()
	gm_pick.text = "Let the GM Pick"
	gm_pick.pressed.connect(_draft_pick.bind(""))
	row.add_child(gm_pick)
	var segment := Button.new()
	segment.text = "Run the Segment"
	segment.pressed.connect(_run_draft_segment)
	row.add_child(segment)
	var finish := Button.new()
	finish.text = "Sim to the End"
	finish.pressed.connect(_sim_draft)
	row.add_child(finish)
	body.add_child(row)

	var picks: Array = night["picks"]
	if not picks.is_empty():
		body.add_child(UITheme.caption("Tonight's Picks"))
		for i in range(picks.size() - 1, maxi(picks.size() - 13, -1), -1):
			body.add_child(_pick_line(picks[i]))
	return card


func _start_draft_night() -> void:
	var result: Dictionary = Brands.start_draft_night()
	UIManager.show_toast(String(result["text"]), not bool(result["ok"]))
	_show_tab()


func _draft_pick(wrestler_name: String) -> void:
	var pick: Dictionary = Brands.make_draft_pick(wrestler_name)
	if not pick.is_empty():
		UIManager.show_toast("#%d %s: %s" % [int(pick["pick"]), pick["brand"], pick["wrestler"]])
	_after_draft_step()


func _run_draft_segment() -> void:
	var made: Array[Dictionary] = Brands.run_draft_segment()
	UIManager.show_toast("%s made" % UITheme.plural(made.size(), "pick"))
	_after_draft_step()


func _sim_draft() -> void:
	var result: Dictionary = Brands.sim_rest_of_draft()
	UIManager.show_toast(String(result.get("text", "The draft is done.")))
	_after_draft_step()


## After a pick: when the night has ended, the brands' rosters have changed (the top bar may too).
func _after_draft_step() -> void:
	if not Brands.is_draft_live():
		_last_picks = GameState.brand_state.get("last_picks", [])
		UIManager.request_topbar_refresh()
	_show_tab()
