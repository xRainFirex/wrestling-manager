extends Control

## Attach to StaffScreen root. The backstage crew: an Overview tab, one TAB per group of roles (In the Ring, Creative, Talent
## Development, Support, Business), the Job Market and Delegation. The page itself never scrolls: a header and a tab bar stay put, and
## only the tables inside a tab scroll.
##
## - (2026-10-11) The Overview tab (first): every role, grouped - how many you have, the best of them, whether the role is vacant or a
##   contract is running out, and who - beside the Staff News feed. Clicking a role opens its group's tab.
## - A group tab: a row of department cards (what each role is doing for you, and a "Find a ..." button that opens the Job Market
##   filtered to that role), then Your Staff in that group. (Until 2026-10-11 each group tab had its own Available to Hire table too.)
## - The Job Market tab: every candidate, beside a filter panel (role, minimum ability, maximum salary, nationality, former wrestlers,
##   a name search). (The Staff News feed it had moved to the Overview on 2026-10-11.)
## - (Phase 117) The Delegation tab: who does which job - you or a member of staff (DelegationPanel).
## Click a person in either table to open their full profile (attributes, personality,
## contract) where you can negotiate, renew or release them.
##
## Data comes from GameState.staff_state via the Staff logic class. Switching tabs rebuilds
## only the tab body (UITheme.tab_bar), and the tab is remembered with UIManager.set_tab().

const OVERVIEW_TAB: String = "Overview"
const TABS: Array[String] = ["Overview", "In the Ring", "Creative", "Talent Development", "Support", "Business", "Job Market", "Delegation"]
const MARKET_TAB: String = "Job Market"
## (Phase 117) Who does which job (DelegationPanel) - an Inbox link "staff_tab:Delegation" opens it.
const DELEGATION_TAB: String = "Delegation"

const STAFF_COLUMNS: Array[String] = ["Name", "Role", "Ability", "Best At", "Age", "Salary", "Contract", "Morale", "Time with Company"]
const STAFF_WIDTHS: Array[int] = [280, 200, 120, 300, 70, 150, 130, 130, 180]
const MARKET_COLUMNS: Array[String] = ["Name", "Role", "Ability", "Best At", "Age", "Nationality", "Asking Salary"]
const MARKET_WIDTHS: Array[int] = [280, 210, 120, 300, 70, 180, 170]
## The Overview's table: one row per role.
const OVERVIEW_COLUMNS: Array[String] = ["Role", "Staff", "Capacity", "Best", "Status", "Who"]
const OVERVIEW_WIDTHS: Array[int] = [260, 90, 110, 130, 230, 400]
## The Job Market's "Minimum ability" choices: [label, ability] (ability / 20 = stars).
const MIN_ABILITY_CHOICES: Array = [["Any ability", 0], ["2 stars or better", 40], ["2.5 stars or better", 50], ["3 stars or better", 60],
	["3.5 stars or better", 70], ["4 stars or better", 80]]

## (Phase 88: the one list now lives on StaffPickerModal, which colours its role badges the same way.)
## (Getters, not consts: the colours follow the Settings theme - UITheme.apply_palette.)
static var ROLE_COLORS: Dictionary:
	get: return StaffPickerModal.ROLE_COLORS

const VACANT_BOOKER: String = "No Head Booker hired — creative suggestions and match pacing receive no staff bonus."

static var GROUP_COLORS: Dictionary:
	get: return {
	"In the Ring": UITheme.BLUE,
	"Creative": UITheme.PURPLE,
	"Talent Development": UITheme.GREEN,
	"Support": UITheme.TEAL,
	"Business": UITheme.ORANGE,
}

@onready var page: VBoxContainer = $Page

var _tab: String = TABS[0]
var _body: VBoxContainer = null          # the tab body, rebuilt on a tab change
var _market_slot: VBoxContainer = null   # the Job Market's table, rebuilt on its own when a filter changes
var _market_count: Label = null          # "Showing N of M"
## The Job Market's filters (kept while the screen is open; "" / 0 = any): role, minimum ability, maximum asking salary a month,
## nationality, former wrestlers only, and a name search.
var _market_filter: String = ""
var _market_min_ability: int = 0
var _market_max_salary: int = 0
var _market_nationality: String = ""
var _market_former_only: bool = false
var _market_search: String = ""


func _ready() -> void:
	page.add_theme_constant_override("separation", 16)
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	_build_staff()


func _build_staff() -> void:
	for child in page.get_children():
		child.queue_free()
	if GameState.staff_state == null:
		page.add_child(UITheme.label("No game in progress.", "Dim"))
		return
	_set_context()
	# Folder tabs (UITheme.folder_tabs): the tabs joined to one panel whose inside is the tab body.
	var folder: Dictionary = UITheme.folder_tabs(TABS, _tab, _on_tab_chosen)
	page.add_child(folder["root"])
	_body = folder["body"]
	_body.add_theme_constant_override("separation", 16)
	_show_tab()


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_show_tab()


## Switches to a tab from inside the page (an Overview row, a "Find a ..." button): the whole frame is rebuilt so the tab bar shows it.
func _go_to_tab(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_build_staff()


## Rebuilds just the tab body, leaving the tab bar alone.
func _show_tab() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	if _tab == OVERVIEW_TAB:
		_build_overview_tab()
	elif _tab == MARKET_TAB:
		_build_market_tab()
	elif _tab == DELEGATION_TAB:
		# The one tab that scrolls as a whole (UITheme.scroll_body): twelve jobs (Show Schedule since 2026-10-12) and the decisions don't fit the frame.
		UITheme.scroll_body(_body).add_child(DelegationPanel.new())
	else:
		_build_group_tab(_tab)


## (Phase 66) No in-page header: the crew summary is the top bar's context.
func _set_context() -> void:
	var staff: Array[StaffMember] = Staff.get_staff()
	var expiring: int = 0
	for member in staff:
		if member.contract_months_remaining <= 3:
			expiring += 1
	var morale_text: String = "no crew"
	var average_morale: float = Staff.get_average_morale()
	if average_morale >= 0.0:
		morale_text = "morale %s" % GameState.get_reputation_tier(int(round(average_morale))).to_lower()
	var subtitle: String = "%d of %d places filled  -  %s a month  -  %s  -  %s" % [
		staff.size(), Staff.get_slots(), UITheme.money(Staff.get_monthly_payroll()), morale_text,
		"%s ending soon" % UITheme.plural(expiring, "contract") if expiring > 0 else "no contracts ending soon"
	]
	UIManager.set_context("Staff", subtitle)


# --- The Overview tab -------------------------------------------------------------------------------

## Every role at a glance (grouped like the tabs), beside the Staff News feed.
func _build_overview_tab() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	UITheme.fill(row)

	var short: int = 0
	var ending: int = 0
	for group in Staff.ROLE_GROUPS:
		for role in Staff.ROLE_GROUPS[group]:
			var members: Array[StaffMember] = Staff.get_members(role)
			if members.size() < Staff.get_capacity(role):
				short += 1
			for member in members:
				if member.contract_months_remaining <= 3:
					ending += 1
	var surplus: int = Staff.get_overstaffing()
	var staff_count: int = Staff.get_staff().size()
	var crew: PanelContainer = UITheme.titled_card("Your Crew  -  %d of %d places filled" % [staff_count, Staff.get_slots()])
	UITheme.fill(crew)
	crew.size_flags_stretch_ratio = 3.0
	var body: VBoxContainer = UITheme.card_body(crew)
	UITheme.fill(body)
	var summary := UITheme.label("%s a month in salaries  -  %s  -  %s  -  %s. Capacity is what your shows and roster call for: a role short of it does its job less well, and staff over it add little while the board watches the wage bill. Click a role to see its department." % [
		UITheme.money(Staff.get_monthly_payroll()),
		"every role staffed to capacity" if short == 0 else "%s short-staffed" % UITheme.plural(short, "role"),
		"nobody over capacity" if surplus == 0 else "%d over capacity" % surplus,
		"no contracts ending soon" if ending == 0 else "%s ending within three months" % UITheme.plural(ending, "contract")], "Dim")
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(summary)

	var tree: Tree = _make_tree(OVERVIEW_COLUMNS, OVERVIEW_WIDTHS)
	var root: TreeItem = tree.create_item()
	var row_index: int = 0
	for group in Staff.ROLE_GROUPS:
		_add_group_row(tree, root, group, OVERVIEW_COLUMNS.size())
		for role in Staff.ROLE_GROUPS[group]:
			_add_overview_row(tree, root, role, row_index)
			row_index += 1
	tree.item_selected.connect(_on_overview_row_selected.bind(tree))
	body.add_child(tree)
	row.add_child(crew)

	var news: PanelContainer = _build_news_card()
	UITheme.fill(news)
	row.add_child(news)
	_body.add_child(row)


## One role's row: how many, the best of them, a status (vacant / a contract running out / fine) and their names.
func _add_overview_row(tree: Tree, root: TreeItem, role: String, row_index: int) -> void:
	var members: Array[StaffMember] = Staff.get_members(role)
	members.sort_custom(func(a: StaffMember, b: StaffMember) -> bool: return a.ability > b.ability)
	var item: TreeItem = tree.create_item(root)
	item.set_metadata(0, role)
	item.set_text(0, role)
	item.set_custom_color(0, ROLE_COLORS.get(role, UITheme.TEXT))
	item.set_custom_font(0, UITheme.heading_font())
	item.set_tooltip_text(0, String(Staff.ROLE_INFO[role]["blurb"]))
	var capacity: int = Staff.get_capacity(role)
	item.set_text(1, str(members.size()))
	item.set_custom_color(1, UITheme.TEXT if not members.is_empty() else UITheme.TEXT_MUTED)
	item.set_text(2, str(capacity) if capacity > 0 else "-")
	item.set_custom_color(2, UITheme.TEXT_DIM)
	item.set_tooltip_text(2, Staff.describe_capacity(role))
	item.set_text(3, MatchEngine.format_star_rating(members[0].ability / 20.0, false) if not members.is_empty() else "-")
	item.set_custom_color(3, UITheme.GOLD if not members.is_empty() else UITheme.TEXT_MUTED)
	var soonest: int = 999
	for member in members:
		soonest = mini(soonest, member.contract_months_remaining)
	# Staffing first (short / over capacity), then contracts.
	var status: String = "Staffed"
	var status_color: Color = UITheme.TEXT_DIM
	if members.is_empty() and capacity == 0:
		status = "Not needed yet"
		status_color = UITheme.TEXT_MUTED
	elif members.is_empty():
		status = "Vacant - need %d" % capacity
		status_color = UITheme.ORANGE
		if role == "Head Booker":
			item.set_tooltip_text(4, VACANT_BOOKER)
	elif members.size() < capacity:
		status = "Short %d" % (capacity - members.size())
		status_color = UITheme.ORANGE
	elif members.size() > maxi(capacity, 1):
		status = "Over capacity by %d" % (members.size() - maxi(capacity, 1))
		status_color = UITheme.YELLOW
	elif soonest <= 1:
		status = "Contract ending"
		status_color = UITheme.RED
	elif soonest <= 3:
		status = "Contract ending soon"
		status_color = UITheme.ORANGE
	item.set_text(4, status)
	item.set_custom_color(4, status_color)
	var names: Array[String] = []
	for member in members:
		names.append(member.staff_name)
	item.set_text(5, ", ".join(PackedStringArray(names)) if not names.is_empty() else "-")
	item.set_custom_color(5, UITheme.TEXT_DIM)
	_stripe(item, row_index, OVERVIEW_COLUMNS.size())


func _on_overview_row_selected(tree: Tree) -> void:
	var item: TreeItem = tree.get_selected()
	if item == null or not (item.get_metadata(0) is String):
		return
	_go_to_tab(Staff.get_group(String(item.get_metadata(0))))


# --- A group's tab -------------------------------------------------------------------------------

func _build_group_tab(group: String) -> void:
	# The departments: one compact card per role, side by side.
	var departments := HBoxContainer.new()
	departments.add_theme_constant_override("separation", 16)
	for role in Staff.ROLE_GROUPS[group]:
		var card: Control = _build_department_card(role)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		departments.add_child(card)
	_body.add_child(departments)

	var yours: PanelContainer = _build_group_staff_card(group)
	UITheme.fill(yours)
	_body.add_child(yours)


## One department: what it is doing for you and who works in it. (The role's blurb is the tooltip.)
func _build_department_card(role: String) -> Control:
	var members: Array[StaffMember] = Staff.get_members(role)
	var color: Color = ROLE_COLORS.get(role, UITheme.TEXT)

	var card: PanelContainer = UITheme.card("Card")
	card.tooltip_text = Staff.ROLE_INFO[role]["blurb"]
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	card.add_child(body)

	var title := UITheme.label(role, "H3")
	title.add_theme_color_override("font_color", color)
	body.add_child(title)
	var effect := UITheme.label(Staff.describe_effect(role), "Small")
	effect.add_theme_color_override("font_color", UITheme.GOLD if not members.is_empty() else UITheme.TEXT_MUTED)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD
	effect.custom_minimum_size = Vector2(240, 0)
	body.add_child(effect)
	# (2026-10-11) How many the workload calls for (Staff.get_capacity), with why as the tooltip.
	var capacity: int = Staff.get_capacity(role)
	var need := UITheme.label("%d of %d needed" % [members.size(), capacity] if capacity > 0 else "None needed yet (%d)" % members.size(), "Small")
	need.add_theme_color_override("font_color", UITheme.ORANGE if members.size() < capacity else (UITheme.YELLOW if members.size() > maxi(capacity, 1) else UITheme.TEXT_DIM))
	need.tooltip_text = Staff.describe_capacity(role)
	need.mouse_filter = Control.MOUSE_FILTER_STOP
	body.add_child(need)

	if members.is_empty():
		var vacant := UITheme.label(VACANT_BOOKER if role == "Head Booker" else "Vacant", "Small")
		vacant.add_theme_color_override("font_color", UITheme.ORANGE)
		vacant.autowrap_mode = TextServer.AUTOWRAP_WORD
		vacant.custom_minimum_size = Vector2(240, 0)
		body.add_child(vacant)
	else:
		for member in members:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var name_label := UITheme.label(member.staff_name, "Small")
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_label)
			var stars := UITheme.label(MatchEngine.format_star_rating(member.ability / 20.0, false), "Small")
			stars.add_theme_color_override("font_color", UITheme.GOLD)
			row.add_child(stars)
			body.add_child(row)

	# (2026-10-11) Into the Job Market, filtered to this role - the group tabs no longer list candidates themselves.
	var find_button := Button.new()
	# "Find a Referee", "Find an Announcer" - but "Find Talent Relations" (a department, not a job title).
	find_button.text = "Find Talent Relations" if role == "Talent Relations" else "Find %s %s" % ["an" if "AEIOU".contains(role.left(1)) else "a", role]
	# .bind(role) gives each button its own fixed role (the house style for
	# per-row callbacks - see docs/architecture/godot_gotchas.md).
	find_button.pressed.connect(_find_in_market.bind(role))
	body.add_child(find_button)
	return card


## Opens the Job Market showing only `role` (the other filters cleared).
func _find_in_market(role: String) -> void:
	_clear_market_filters()
	_market_filter = role
	_go_to_tab(MARKET_TAB)


func _build_group_staff_card(group: String) -> PanelContainer:
	var card: PanelContainer = UITheme.titled_card("Your Staff: %s" % group)
	var body: VBoxContainer = UITheme.card_body(card)
	UITheme.fill(body)
	var members: Array[StaffMember] = []
	for member in Staff.get_staff():
		if Staff.get_group(member.role) == group:
			members.append(member)
	if members.is_empty():
		body.add_child(UITheme.label("Nobody in this group yet. Use a department's Find button above to look in the Job Market.", "Dim"))
		return card
	members.sort_custom(func(a: StaffMember, b: StaffMember) -> bool: return a.ability > b.ability)
	var tree: Tree = _make_tree(STAFF_COLUMNS, STAFF_WIDTHS)
	var root: TreeItem = tree.create_item()
	for i in range(members.size()):
		var member: StaffMember = members[i]
		var item: TreeItem = tree.create_item(root)
		item.set_metadata(0, member)
		_style_common(item, member)
		item.set_text(4, str(member.age))
		item.set_custom_color(4, UITheme.TEXT_DIM)
		item.set_text(5, UITheme.money(member.salary_per_month))
		item.set_text(6, UITheme.plural(member.contract_months_remaining, "month"))
		item.set_custom_color(6, UITheme.RED if member.contract_months_remaining <= 1 else (UITheme.ORANGE if member.contract_months_remaining <= 3 else UITheme.TEXT_DIM))
		item.set_text(7, GameState.get_reputation_tier(member.morale))
		item.set_custom_color(7, UITheme.tier_color(GameState.get_tier_index(member.morale)))
		item.set_custom_font(7, UITheme.heading_font())
		item.set_text(8, Contracts.describe_tenure_short(Contracts.get_tenure_days(member)))
		item.set_custom_color(8, UITheme.TEXT_DIM)
		_stripe(item, i, STAFF_COLUMNS.size())
	tree.item_selected.connect(_on_tree_row_selected.bind(tree))
	body.add_child(tree)
	return card


# --- The Job Market tab -------------------------------------------------------------------------------

func _build_market_tab() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	UITheme.fill(row)

	var market: PanelContainer = UITheme.titled_card("Job Market")
	UITheme.fill(market)
	market.size_flags_stretch_ratio = 3.0
	var body: VBoxContainer = UITheme.card_body(market)
	UITheme.fill(body)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	var hint := UITheme.label("People looking for work: new faces arrive every month, and retired wrestlers sometimes move into backstage jobs. Anyone you have treated badly may refuse to talk to you.", "Dim")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	top_row.add_child(hint)
	# (Phase 88) The role drop-down gave way to the StaffPickerModal: search, filter by group / role, sort by any attribute, inspect, hire.
	var browse := Button.new()
	browse.text = "Browse & Hire Candidates..."
	UITheme.make_primary(browse)
	browse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	browse.disabled = GameState.staff_state.market.is_empty()
	browse.pressed.connect(func(): _open_hire_picker(_market_filter))
	top_row.add_child(browse)
	body.add_child(top_row)
	body.add_child(_build_roster_hire_row())
	_market_count = UITheme.label("", "Small")
	_market_count.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	body.add_child(_market_count)
	_market_slot = VBoxContainer.new()
	UITheme.fill(_market_slot)
	body.add_child(_market_slot)
	row.add_child(market)

	var filters: PanelContainer = _build_market_filters()
	UITheme.fill(filters)
	row.add_child(filters)
	_body.add_child(row)
	_refresh_market()


## (2026-10-11) The filter panel beside the market (in place of the Staff News feed, now on the Overview). Each control narrows the
## table at once (_refresh_market rebuilds only the table, so the search box keeps its focus).
func _build_market_filters() -> PanelContainer:
	var card: PanelContainer = UITheme.titled_card("Filter")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)

	body.add_child(UITheme.caption("Name"))
	var search := LineEdit.new()
	search.placeholder_text = "Search by name..."
	search.clear_button_enabled = true
	search.text = _market_search
	search.text_changed.connect(func(text: String):
		_market_search = text.strip_edges()
		_refresh_market()
	)
	body.add_child(search)

	# Role: every role, under its group's heading (a separator with the group's name).
	body.add_child(UITheme.caption("Role"))
	var role_option := OptionButton.new()
	role_option.add_item("All roles")
	role_option.set_item_metadata(0, "")
	for group in Staff.ROLE_GROUPS:
		role_option.add_separator(group)
		for role in Staff.ROLE_GROUPS[group]:
			role_option.add_item(role)
			role_option.set_item_metadata(role_option.item_count - 1, role)
			if role == _market_filter:
				role_option.select(role_option.item_count - 1)
	role_option.item_selected.connect(func(index: int):
		_market_filter = String(role_option.get_item_metadata(index))
		_refresh_market()
	)
	body.add_child(role_option)

	body.add_child(UITheme.caption("Minimum ability"))
	var ability_option := OptionButton.new()
	for i in range(MIN_ABILITY_CHOICES.size()):
		ability_option.add_item(String(MIN_ABILITY_CHOICES[i][0]))
		if int(MIN_ABILITY_CHOICES[i][1]) == _market_min_ability:
			ability_option.select(i)
	ability_option.item_selected.connect(func(index: int):
		_market_min_ability = int(MIN_ABILITY_CHOICES[index][1])
		_refresh_market()
	)
	body.add_child(ability_option)

	# Maximum salary: the market's own quarter points, rounded, so the choices always split today's candidates.
	body.add_child(UITheme.caption("Maximum salary"))
	var salary_option := OptionButton.new()
	var salary_steps: Array[int] = [0]
	var salaries: Array[int] = []
	for candidate in GameState.staff_state.market:
		salaries.append(candidate.salary_per_month)
	salaries.sort()
	if not salaries.is_empty():
		for share in [0.25, 0.5, 0.75]:
			var step: int = int(round(salaries[int(salaries.size() * share)] / 100.0) * 100)
			if step > 0 and not salary_steps.has(step):
				salary_steps.append(step)
	for i in range(salary_steps.size()):
		salary_option.add_item("Any salary" if salary_steps[i] == 0 else "Up to %s a month" % UITheme.money(salary_steps[i]))
		if salary_steps[i] == _market_max_salary:
			salary_option.select(i)
	salary_option.item_selected.connect(func(index: int):
		_market_max_salary = salary_steps[index]
		_refresh_market()
	)
	body.add_child(salary_option)

	body.add_child(UITheme.caption("Nationality"))
	var nation_option := OptionButton.new()
	var nations: Array[String] = []
	for candidate in GameState.staff_state.market:
		if candidate.nationality != "" and not nations.has(candidate.nationality):
			nations.append(candidate.nationality)
	nations.sort()
	nation_option.add_item("Any nationality")
	for nation in nations:
		nation_option.add_item(nation)
		if nation == _market_nationality:
			nation_option.select(nation_option.item_count - 1)
	nation_option.item_selected.connect(func(index: int):
		_market_nationality = "" if index == 0 else nations[index - 1]
		_refresh_market()
	)
	body.add_child(nation_option)

	var former := CheckBox.new()
	former.text = "Former wrestlers only"
	former.button_pressed = _market_former_only
	former.toggled.connect(func(on: bool):
		_market_former_only = on
		_refresh_market()
	)
	body.add_child(former)

	var clear := Button.new()
	clear.text = "Clear Filters"
	clear.pressed.connect(func():
		_clear_market_filters()
		_show_tab()
	)
	body.add_child(clear)
	return card


func _clear_market_filters() -> void:
	_market_filter = ""
	_market_min_ability = 0
	_market_max_salary = 0
	_market_nationality = ""
	_market_former_only = false
	_market_search = ""


## Does a candidate pass every Job Market filter?
func _passes_market_filters(candidate: StaffMember) -> bool:
	if _market_filter != "" and candidate.role != _market_filter:
		return false
	if candidate.ability < _market_min_ability:
		return false
	if _market_max_salary > 0 and candidate.salary_per_month > _market_max_salary:
		return false
	if _market_nationality != "" and candidate.nationality != _market_nationality:
		return false
	if _market_former_only and not candidate.former_wrestler:
		return false
	if _market_search != "" and not candidate.staff_name.containsn(_market_search):
		return false
	return true


## (Phase 88) The job market in a StaffPickerModal ("Hire Candidate" opens the contract talks - ContractPopup). `role` narrows it to one
## role ("" = everyone).
func _open_hire_picker(role: String) -> void:
	var candidates: Array[StaffMember] = []
	for candidate in GameState.staff_state.market:
		if role == "" or candidate.role == role:
			candidates.append(candidate)
	var picker := StaffPickerModal.new()
	add_child(picker)
	picker.action_text = "Hire Candidate"
	picker.eligibility = func(member: StaffMember) -> String:
		if Staff.get_staff().size() >= Staff.get_slots():
			return "You have no free staff slots."
		if member.no_deal_until_day > GameState.get_total_days_elapsed():
			return "%s won't talk to you yet." % member.staff_name
		return ""
	picker.staff_chosen.connect(func(member: StaffMember):
		var talks := ContractPopup.new()
		add_child(talks)
		talks.agreed.connect(_build_staff)
		talks.open_staff(member, true)
	)
	picker.open(candidates, "", "Hire Staff" if role == "" else "Hire a %s" % role)


## Rebuilds just the candidate table (so the page doesn't jump when filtering).
func _refresh_market() -> void:
	for child in _market_slot.get_children():
		_market_slot.remove_child(child)
		child.queue_free()
	var candidates: Array[StaffMember] = []
	for candidate in GameState.staff_state.market:
		if _passes_market_filters(candidate):
			candidates.append(candidate)
	_market_count.text = "Showing %d of %d candidates." % [candidates.size(), GameState.staff_state.market.size()]
	if candidates.is_empty():
		_market_slot.add_child(UITheme.label("Nobody matches those filters right now. New candidates arrive every month.", "Dim"))
		return

	# Grouped, best first inside each group, with a heading row per group.
	var tree: Tree = _make_tree(MARKET_COLUMNS, MARKET_WIDTHS)
	var root: TreeItem = tree.create_item()
	var row_index: int = 0
	for group in Staff.ROLE_GROUPS:
		var members: Array[StaffMember] = []
		for candidate in candidates:
			if Staff.get_group(candidate.role) == group:
				members.append(candidate)
		if members.is_empty():
			continue
		members.sort_custom(func(a: StaffMember, b: StaffMember) -> bool: return a.ability > b.ability)
		_add_group_row(tree, root, group, MARKET_COLUMNS.size())
		for candidate in members:
			_add_candidate_row(tree, root, candidate, row_index)
			row_index += 1
	tree.item_selected.connect(_on_tree_row_selected.bind(tree))
	_market_slot.add_child(tree)


# --- Hiring from your own roster -------------------------------------------------------------------------

## A button that opens the "backstage job for a wrestler" popup (Staff.hire_from_roster), and a note.
func _build_roster_hire_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var button := Button.new()
	button.text = "Offer a wrestler a backstage job"
	button.disabled = GameState.roster.is_empty()
	button.pressed.connect(_open_roster_hire)
	row.add_child(button)
	var note := UITheme.label("A veteran on your roster can hang up their boots and join the staff, keeping their time with the company and their friendships.", "Small")
	note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(note)
	return row


func _open_roster_hire() -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.custom_minimum_size = Vector2(520, 0)
	popup.add_child(vbox)
	vbox.add_child(UITheme.label("Offer a Backstage Job", "H2"))

	# Those about to retire first, then the oldest.
	var wrestlers: Array[Wrestler] = GameState.roster.duplicate()
	wrestlers.sort_custom(func(a: Wrestler, b: Wrestler) -> bool:
		if (a.retire_on_day >= 0) != (b.retire_on_day >= 0):
			return a.retire_on_day >= 0
		return a.age > b.age
	)
	var wrestler_row := HBoxContainer.new()
	wrestler_row.add_theme_constant_override("separation", 10)
	wrestler_row.add_child(UITheme.label("Wrestler", "Dim"))
	var wrestler_option := OptionButton.new()
	wrestler_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for w in wrestlers:
		wrestler_option.add_item("%s (%d)%s" % [w.wrestler_name, w.age, "  -  retiring" if w.retire_on_day >= 0 else ""])
	wrestler_row.add_child(wrestler_option)
	vbox.add_child(wrestler_row)

	var role_row := HBoxContainer.new()
	role_row.add_theme_constant_override("separation", 10)
	role_row.add_child(UITheme.label("Role", "Dim"))
	var role_option := OptionButton.new()
	role_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	role_row.add_child(role_option)
	vbox.add_child(role_row)

	var message := UITheme.label("They retire from the ring and join the staff on a 12-month deal at the going rate for their ability - no signing fee. Any title they hold is vacated and their booked matches are cancelled. They keep their time with the company, their opinion of you and their friendships in the locker room.", "Dim")
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.custom_minimum_size = Vector2(480, 0)
	vbox.add_child(message)
	var problem := UITheme.label("", "Small")
	problem.add_theme_color_override("font_color", UITheme.ORANGE)
	vbox.add_child(problem)

	var confirm_button := Button.new()
	confirm_button.text = "Hire"
	UITheme.make_primary(confirm_button)
	vbox.add_child(confirm_button)
	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(popup.hide)
	vbox.add_child(cancel_button)

	# Picking a wrestler suggests the role that suits them best.
	var refresh := func(index: int):
		var w: Wrestler = wrestlers[index]
		var best: String = Staff.get_best_role_for(w)
		role_option.clear()
		for role in Staff.INTERNAL_HIRE_ROLES:
			role_option.add_item(role + ("  (best fit)" if role == best else ""))
		role_option.select(Staff.INTERNAL_HIRE_ROLES.find(best))
		var error: String = Staff.check_hire_from_roster(w)
		problem.text = error
		problem.visible = error != ""
		confirm_button.disabled = error != ""
	wrestler_option.item_selected.connect(refresh)
	refresh.call(0)

	confirm_button.pressed.connect(func():
		var w: Wrestler = wrestlers[wrestler_option.selected]
		var member: StaffMember = Staff.hire_from_roster(w, Staff.INTERNAL_HIRE_ROLES[role_option.selected])
		popup.hide()
		if member == null:
			return
		UIManager.show_toast("%s joins the staff as %s" % [member.staff_name, member.role])
		GameState.selected_staff = member
		UIManager.show_screen("res://ui/screens/staff_detail_screen.tscn")
	)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)


# --- News ----------------------------------------------------------------------------------------------

## The Staff News feed (since 2026-10-11 on the Overview tab, beside the crew).
func _build_news_card() -> PanelContainer:
	var card: PanelContainer = UITheme.titled_card("Staff News")
	var body: VBoxContainer = UITheme.card_body(card)
	UITheme.fill(body)
	body.add_theme_constant_override("separation", 10)

	var log: Array[Dictionary] = GameState.staff_state.log
	if log.is_empty():
		var empty := UITheme.label("Nothing yet. Contract news and wrestlers improving in training will appear here.", "Dim")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD
		empty.custom_minimum_size = Vector2(260, 0)
		body.add_child(empty)
		return card

	# The feed scrolls inside the card; the page does not.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.fill(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for i in range(log.size() - 1, -1, -1):
		var entry: Dictionary = log[i]
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 0)
		var text := UITheme.label(entry["text"])
		text.add_theme_color_override("font_color", UITheme.GREEN if entry["good"] else UITheme.ORANGE)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		text.custom_minimum_size = Vector2(260, 0)
		column.add_child(text)
		column.add_child(UITheme.label(entry["date"], "Small"))
		list.add_child(column)
	body.add_child(scroll)
	return card


# --- Shared helpers -----------------------------------------------------------------------------------

## A Tree table that fills the space it is given and scrolls inside itself.
func _make_tree(columns: Array[String], widths: Array[int]) -> Tree:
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
	tree.custom_minimum_size = Vector2(0, 140)
	UITheme.fill(tree)
	return tree


func _add_candidate_row(tree: Tree, root: TreeItem, candidate: StaffMember, row_index: int) -> void:
	var item: TreeItem = tree.create_item(root)
	item.set_metadata(0, candidate)
	_style_common(item, candidate)
	item.set_text(4, str(candidate.age))
	item.set_custom_color(4, UITheme.TEXT_DIM)
	item.set_text(5, candidate.career_note if candidate.former_wrestler else candidate.nationality)
	item.set_custom_color(5, UITheme.GOLD_LIGHT if candidate.former_wrestler else UITheme.TEXT_DIM)
	item.set_text(6, UITheme.money(candidate.salary_per_month))
	_stripe(item, row_index, MARKET_COLUMNS.size())


## A heading row for a group ("IN THE RING"): not selectable, and it has no metadata.
func _add_group_row(tree: Tree, root: TreeItem, group: String, column_count: int) -> void:
	var item: TreeItem = tree.create_item(root)
	item.set_text(0, group)
	item.set_custom_color(0, GROUP_COLORS.get(group, UITheme.TEXT))
	item.set_custom_font(0, UITheme.heading_font())
	for col in range(column_count):
		item.set_selectable(col, false)
		item.set_custom_bg_color(col, UITheme.BG_PANEL)


## The first four columns both tables share: name (bold), role (in its colour), ability
## (gold stars) and what they are best at.
func _style_common(item: TreeItem, member: StaffMember) -> void:
	item.set_text(0, member.staff_name)
	item.set_custom_font(0, UITheme.heading_font())
	item.set_custom_font_size(0, UITheme.SIZE_H3)
	item.set_text(1, member.role)
	item.set_custom_color(1, ROLE_COLORS.get(member.role, UITheme.TEXT))
	item.set_custom_font(1, UITheme.heading_font())
	item.set_text(2, MatchEngine.format_star_rating(member.ability / 20.0, false))
	item.set_custom_color(2, UITheme.GOLD)
	item.set_text(3, Staff.get_summary(member))
	item.set_custom_color(3, UITheme.TEXT_DIM)


func _stripe(item: TreeItem, index: int, column_count: int) -> void:
	var color: Color = UITheme.BG_CARD if index % 2 == 0 else UITheme.BG_ROW_STRIPE
	for col in range(column_count):
		item.set_custom_bg_color(col, color)


func _on_tree_row_selected(tree: Tree) -> void:
	var item: TreeItem = tree.get_selected()
	if item == null:
		return
	var member: StaffMember = item.get_metadata(0)
	if member == null:
		return
	GameState.selected_staff = member
	UIManager.show_screen("res://ui/screens/staff_detail_screen.tscn")
