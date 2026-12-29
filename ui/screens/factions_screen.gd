extends Control

## Personnel -> Tag Teams & Stables: every group - tag teams, trios and stables - in ONE list (phase 93: the old "Tag Teams" / "Stables"
## folder tabs are gone), with a Show filter (All, Tag Teams, Trios, Stables) and one "Form a Team" button at the right of the top strip
## (the Group Builder page, whose Kind drop-down covers all three - it starts on the filter's kind). Summary tiles over the list follow
## the filter; click a row to open the group. Data comes from GameState.factions via the Factions logic class; the page is rebuilt from
## scratch by _build_screen().
##
## Both scenes use this script: tag_teams_screen.tscn (the menu item) and stables_screen.tscn (kept so an older link - an Inbox message
## about a stable breaking up - still works). The scene's `mode` ("teams" | "stables") only picks the filter it opens on; the filter is
## remembered under TAB_KEY for both.

@export var mode: String = "teams"

const FILTERS: Array[String] = ["All", "Tag Teams", "Trios", "Stables"]
## The kinds each filter shows (and the kind Form a Team starts on).
const FILTER_KINDS: Dictionary = {"All": ["Tag Team", "Trio", "Stable"], "Tag Teams": ["Tag Team"], "Trios": ["Trio"], "Stables": ["Stable"]}
const ALL_KINDS: Array[String] = ["Tag Team", "Trio", "Stable"]
## Both scenes remember the filter under the menu item's scene.
const TAB_KEY: String = "res://ui/screens/tag_teams_screen.tscn"
const COLUMNS: Array[String] = ["Group", "Type", "Members", "Chemistry", "Record", "Popularity", "Manager", "Time with Company", "Titles"]
const WIDTHS: Array[int] = [280, 110, 440, 140, 120, 150, 220, 190, 220]

@onready var page: VBoxContainer = $Page
var content: VBoxContainer = null    # the scrolling column (rebuilt with the page)
var _filter: String = FILTERS[0]


func _ready() -> void:
	# Opened as the Stables scene (a link): show the stables.
	if mode == "stables":
		UIManager.set_tab(TAB_KEY, "Stables")
	_filter = UIManager.get_tab(TAB_KEY, FILTERS[0])
	# (A filter remembered from before phase 93 was "Tag Teams" or "Stables" - both still filters.)
	if not FILTERS.has(_filter):
		_filter = FILTERS[0]
	_build_screen()


func _set_filter(filter_name: String) -> void:
	_filter = filter_name
	UIManager.set_tab(TAB_KEY, filter_name)
	_build_screen()


func _kinds() -> Array:
	return FILTER_KINDS[_filter]


func _build_screen() -> void:
	# (Phase 66) No in-page header: the counts are the top bar's context.
	var subtitle: String = ""
	if GameState.promotion != null:
		subtitle = "%s  -  %s  -  %s" % [UITheme.plural(Factions.get_of_kinds(["Tag Team"]).size(), "tag team"), UITheme.plural(Factions.get_of_kinds(["Trio"]).size(), "trio"), UITheme.plural(Factions.get_of_kinds(["Stable"]).size(), "stable")]
	var frame: Dictionary = UITheme.rebuild_frame(page, "Tag Teams & Stables", subtitle, [], "", Callable())
	content = UITheme.scroll_body(frame["body"])
	content.add_theme_constant_override("separation", 24)

	if GameState.promotion == null:
		content.add_child(UITheme.label("No game in progress.", "Dim"))
		return

	# The Show filter and the one Form a Team button, at the right of the top strip.
	var actions: HBoxContainer = frame["actions"]
	actions.add_child(UITheme.caption("Show"))
	var filter := OptionButton.new()
	filter.focus_mode = Control.FOCUS_NONE
	for filter_name in FILTERS:
		filter.add_item(filter_name)
	filter.select(FILTERS.find(_filter))
	filter.item_selected.connect(func(index: int): _set_filter(FILTERS[index]))
	actions.add_child(filter)
	var new_button := Button.new()
	new_button.text = "Form a Team"
	new_button.tooltip_text = "A tag team, a trio or a stable"
	UITheme.make_primary(new_button)
	new_button.pressed.connect(_open_create)
	actions.add_child(new_button)
	content.add_child(_build_summary_tiles())
	content.add_child(_build_list_card())


func _build_summary_tiles() -> Control:
	var groups: Array[Faction] = Factions.get_of_kinds(_kinds())
	var members: Array[String] = []
	var chemistry_total: int = 0
	var titles: int = 0
	var managed: int = 0
	for faction in groups:
		for member in faction.members:
			if not members.has(member):
				members.append(member)
		chemistry_total += faction.chemistry
		titles += Factions.get_titles_held(faction).size()
		if faction.manager != "":
			managed += 1
	var average_chemistry: int = int(round(float(chemistry_total) / groups.size())) if not groups.is_empty() else 0

	var tiles: Array = [
		["Groups" if _filter == "All" else _filter, str(groups.size()), UITheme.PURPLE],
		["Wrestlers in them", "%d / %d" % [members.size(), GameState.roster.size()], UITheme.BLUE],
		["Average chemistry", Factions.get_chemistry_label(average_chemistry) if not groups.is_empty() else "-", UITheme.tier_color(Factions.get_chemistry_index(average_chemistry)) if not groups.is_empty() else UITheme.TEXT_MUTED],
		["Managed", str(managed), UITheme.TEAL],
		["Titles held", str(titles), UITheme.GOLD],
	]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	for tile in tiles:
		var card: PanelContainer = UITheme.card()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(UITheme.stat_tile(tile[0], tile[1], tile[2]))
		row.add_child(card)
	return row


func _build_list_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Groups" if _filter == "All" else _filter)
	var body: VBoxContainer = UITheme.card_body(card)

	var groups: Array[Faction] = Factions.get_of_kinds(_kinds())
	if groups.is_empty():
		var hint_text: String = {
			"All": "You have no tag teams, trios or stables. Form a Team: groups that work together build chemistry and get better matches, can hold team titles, and a full stable on a show sells more tickets.",
			"Tag Teams": "You have no tag teams. Form one: teams that work together build chemistry and get better matches, and can hold tag titles.",
			"Trios": "You have no trios. Form one for six-man matches and Trios titles.",
			"Stables": "You have no stables. Form one to give a group of wrestlers an identity - a full stable on a show sells more tickets.",
		}[_filter]
		var hint := UITheme.label(hint_text, "Dim")
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		body.add_child(hint)
		return card

	var tree := Tree.new()
	tree.columns = COLUMNS.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	for i in range(COLUMNS.size()):
		tree.set_column_title(i, COLUMNS[i])
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_custom_minimum_width(i, WIDTHS[i])
		tree.set_column_expand(i, false)
	tree.set_column_expand(COLUMNS.size() - 1, true)
	tree.custom_minimum_size = Vector2(0, 76 + groups.size() * 52)
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var root: TreeItem = tree.create_item()
	for i in range(groups.size()):
		var faction: Faction = groups[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, faction)
		item.set_text(0, faction.faction_name)
		item.set_custom_font(0, UITheme.heading_font())
		item.set_custom_font_size(0, UITheme.SIZE_H3)
		item.set_text(1, faction.kind)
		item.set_custom_color(1, UITheme.TEAL if faction.kind != "Stable" else UITheme.PURPLE)
		item.set_custom_font(1, UITheme.heading_font())
		item.set_text(2, faction.get_members_text())
		item.set_custom_color(2, UITheme.TEXT_DIM)
		item.set_text(3, Factions.get_chemistry_label(faction.chemistry))
		item.set_custom_color(3, UITheme.tier_color(Factions.get_chemistry_index(faction.chemistry)))
		item.set_custom_font(3, UITheme.heading_font())
		item.set_text(4, "%d - %d" % [faction.wins, faction.losses])
		item.set_custom_color(4, UITheme.TEXT_DIM)
		item.set_text(5, GameState.get_reputation_tier(Factions.get_popularity(faction)))
		item.set_custom_color(5, UITheme.tier_color(GameState.get_tier_index(Factions.get_popularity(faction))))
		item.set_text(6, faction.manager if faction.manager != "" else "-")
		item.set_custom_color(6, UITheme.PURPLE if faction.manager != "" else UITheme.TEXT_MUTED)
		# The whole group has been with you as long as its newest member (the shortest tenure).
		var shortest: int = -1
		for member_name in faction.members:
			var member: Wrestler = GameState.get_wrestler_by_name(member_name)
			if member != null:
				var days: int = Contracts.get_tenure_days(member)
				shortest = days if shortest < 0 else mini(shortest, days)
		item.set_text(7, Contracts.describe_tenure_short(shortest) if shortest >= 0 else "-")
		item.set_custom_color(7, UITheme.TEXT_DIM)
		var held: Array[String] = Factions.get_titles_held(faction)
		item.set_text(8, ", ".join(held) if not held.is_empty() else "-")
		item.set_custom_color(8, UITheme.GOLD if not held.is_empty() else UITheme.TEXT_MUTED)
		var stripe: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
		for col in range(COLUMNS.size()):
			item.set_custom_bg_color(col, stripe)

	tree.item_selected.connect(_on_row_selected.bind(tree))
	body.add_child(tree)
	return card


func _on_row_selected(tree: Tree) -> void:
	var item: TreeItem = tree.get_selected()
	if item == null:
		return
	GameState.selected_faction = item.get_metadata(0)
	UIManager.show_screen("res://ui/screens/faction_detail_screen.tscn")


## (Phase 92/93) Forming a group is the full-page Group Builder: every kind on offer, starting on the filter's (a tag team for "All").
func _open_create() -> void:
	UIManager.open_group_builder(ALL_KINDS, null, String(_kinds()[0]))
