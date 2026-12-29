extends Control

## (Phase 92) The GROUP BUILDER - forming a tag team, trio or stable, or editing one's name, members and leader - as a full page, laid out
## like the Match and Segment Builders (UIManager.open_group_builder; the request is {"kinds", "faction"} in UIManager.booking_request).
##   - LEFT: the kind, the name (suggested from the members until you type your own) and, for a stable, the leader; the members as cards
##     (each with a × to drop them, and a "Tick a name" card for each place still to fill - names can be dragged here too); then the
##     CHEMISTRY card and HOW THEY GET ON beside it, both from Factions.forecast_group - where the chemistry starts (or stands) and what it
##     buys in the ring, teamwork, languages, faces and heels, unhappy members, brands, the draw, and every pair's feelings (with why);
##     the live warning (Factions' own check) and the buttons at the foot.
##   - RIGHT: the profile of whoever the pointer rests on (its Relationships tab lists bonds with the members first) over the roster as a
##     TICK LIST of everyone who could join - click a name to put them in or take them out.
## Form Team makes it (Factions.create); Save Changes renames it, applies the member list in one go (Factions.set_members) and sets the
## leader. Either way the page goes Back.
## (Phase 93) One Kind drop-down for all three (Tag Team, Trio, Stable - Tag Teams & Stables has one list and one "Form a Team" button
## now), and a MANAGER in the top bar: a staff Manager (free of any other client) or a wrestler outside the group, picked in a
## StaffPickerModal (Factions.check_manager / set_manager); the Chemistry card says what they add, How They Get On how each member feels
## about them.

@onready var page: VBoxContainer = $Page

var _kinds: Array[String] = []
var _faction: Faction = null           # the group being edited (null = forming a new one)
var _members: Array[String] = []
var _leader: String = ""
var _manager: String = ""              # (phase 93) who manages it ("" = nobody)
var _manager_button: Button = null
var _name_was_edited: bool = false
var _setting_name: bool = false

var _kind_dropdown: OptionButton = null
var _name_edit: LineEdit = null
var _leader_column: VBoxContainer = null
var _leader_dropdown: OptionButton = null
var _blurb: Label = null
var _count_label: Label = null
var _members_box: HFlowContainer = null
var _chemistry_body: VBoxContainer = null
var _pairs_body: VBoxContainer = null
var _warning: Label = null
var _save_button: Button = null
var _selector: RosterSelectorPanel = null
var _preview: WrestlerPreviewPanel = null
var _finished: bool = false

const MEMBER_CARD_WIDTH: float = 330.0


func _ready() -> void:
	var request: Dictionary = UIManager.booking_request
	_faction = request.get("faction") as Faction
	for kind in request.get("kinds", []):
		_kinds.append(String(kind))
	if _faction != null:
		_kinds = [_faction.kind]
		_members = _faction.members.duplicate()
		_leader = _faction.leader
		_manager = _faction.manager
		_name_was_edited = true
	var title_text: String = ("Edit %s" % _faction.faction_name) if _faction != null else "Form a Team"
	var frame: Dictionary = UITheme.rebuild_frame(page, title_text, "Tag Teams & Stables", [], "", Callable())
	var body: VBoxContainer = frame["body"]
	if _kinds.is_empty() or String(request.get("path", "")) != UIManager.GROUP_BUILDER_PATH:
		body.add_child(UITheme.label("Nothing to form here: open the Group Builder from Tag Teams & Stables.", "Dim"))
		return
	_build(body)
	var start_kind: String = String(request.get("start_kind", ""))
	if _faction == null and _kinds.has(start_kind):
		_kind_dropdown.select(_kinds.find(start_kind))
	_refresh()


func _build(body: VBoxContainer) -> void:
	var workspace := HBoxContainer.new()
	workspace.add_theme_constant_override("separation", 16)
	UITheme.fill(workspace)
	body.add_child(workspace)

	var left_column := VBoxContainer.new()
	left_column.add_theme_constant_override("separation", 14)
	UITheme.fill(left_column)
	left_column.size_flags_stretch_ratio = 3.0
	workspace.add_child(left_column)

	# The configuration bar: kind, name, leader.
	var config: PanelContainer = UITheme.card("CardRow")
	var config_row := HBoxContainer.new()
	config_row.add_theme_constant_override("separation", 16)
	config.add_child(config_row)
	_kind_dropdown = OptionButton.new()
	for kind in _kinds:
		_kind_dropdown.add_item(kind)
	_kind_dropdown.disabled = _kinds.size() <= 1
	_kind_dropdown.item_selected.connect(func(_index: int): _on_kind_changed())
	config_row.add_child(_labelled("Kind", _kind_dropdown))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Name the group"
	_name_edit.text = _faction.faction_name if _faction != null else ""
	_name_edit.text_changed.connect(func(_text: String):
		if not _setting_name:
			_name_was_edited = true
		_refresh_warning()
	)
	var name_column: VBoxContainer = _labelled("Name", _name_edit)
	name_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	config_row.add_child(name_column)
	_leader_dropdown = OptionButton.new()
	_leader_dropdown.custom_minimum_size.x = 280
	_leader_dropdown.item_selected.connect(func(index: int):
		if index >= 0 and index < _members.size():
			_leader = _members[index]
	)
	_leader_column = _labelled("Leader", _leader_dropdown)
	config_row.add_child(_leader_column)
	# (Phase 93) The manager - a StaffPickerModal of the free staff Managers, and wrestlers outside the group.
	_manager_button = Button.new()
	_manager_button.custom_minimum_size.x = 320
	_manager_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_manager_button.clip_text = true
	_manager_button.pressed.connect(_open_manager_picker)
	config_row.add_child(_labelled("Manager", _manager_button))
	left_column.add_child(config)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.fill(scroll)
	left_column.add_child(scroll)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 16)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(left)

	_blurb = UITheme.label("", "Dim")
	_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	_blurb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_blurb)
	var members_head := HBoxContainer.new()
	members_head.add_theme_constant_override("separation", 12)
	members_head.add_child(UITheme.caption("Members"))
	_count_label = UITheme.label("", "Small")
	_count_label.add_theme_color_override("font_color", UITheme.TEAL)
	members_head.add_child(_count_label)
	left.add_child(members_head)
	# The members' cards - a drop target for names dragged from the roster.
	var members_panel := PanelContainer.new()
	members_panel.add_theme_stylebox_override("panel", UITheme.box(Color(0, 0, 0, 0), 12, UITheme.BORDER, 1, 12, 12))
	members_panel.set_drag_forwarding(Callable(), _can_drop_member, _drop_member)
	_members_box = HFlowContainer.new()
	_members_box.add_theme_constant_override("h_separation", 12)
	_members_box.add_theme_constant_override("v_separation", 12)
	members_panel.add_child(_members_box)
	left.add_child(members_panel)

	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 16)
	info_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var chemistry_card: PanelContainer = UITheme.titled_card("Chemistry", "CardAlt")
	chemistry_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chemistry_body = UITheme.card_body(chemistry_card)
	_chemistry_body.add_theme_constant_override("separation", 8)
	info_row.add_child(chemistry_card)
	var pairs_card: PanelContainer = UITheme.titled_card("How They Get On", "CardAlt")
	pairs_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pairs_body = UITheme.card_body(pairs_card)
	_pairs_body.add_theme_constant_override("separation", 8)
	info_row.add_child(pairs_card)
	left.add_child(info_row)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	_warning = UITheme.label("", "")
	_warning.add_theme_color_override("font_color", UITheme.RED)
	_warning.autowrap_mode = TextServer.AUTOWRAP_WORD
	_warning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_warning.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(_warning)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.custom_minimum_size = Vector2(160, 0)
	cancel.pressed.connect(_finish)
	footer.add_child(cancel)
	_save_button = Button.new()
	_save_button.text = "Save Changes" if _faction != null else "Form Team"
	_save_button.custom_minimum_size = Vector2(200, 0)
	UITheme.make_primary(_save_button)
	_save_button.pressed.connect(_save)
	footer.add_child(_save_button)
	left_column.add_child(footer)

	var right_column := VBoxContainer.new()
	right_column.add_theme_constant_override("separation", 12)
	UITheme.fill(right_column)
	right_column.size_flags_stretch_ratio = 2.0
	workspace.add_child(right_column)
	_preview = WrestlerPreviewPanel.new()
	right_column.add_child(_preview)
	_selector = RosterSelectorPanel.new()
	_selector.champions = _champions()
	_selector.draggable = true
	_selector.drag_hint = "Tick a name to put them in (tick again to take them out) - or drag a name onto the members."
	UITheme.fill(_selector)
	_selector.worker_picked.connect(_toggle_member)
	_selector.worker_hovered.connect(_preview_worker)
	right_column.add_child(_selector)


func _labelled(caption_text: String, control: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.add_child(UITheme.caption(caption_text))
	column.add_child(control)
	return column


func _champions() -> Dictionary:
	var found: Dictionary = {}
	for title in GameState.titles:
		if title.is_active and not title.is_vacant:
			for holder in title.holder_names:
				found[holder] = true
	return found


func _kind() -> String:
	return _kinds[maxi(_kind_dropdown.selected, 0)]


func _on_kind_changed() -> void:
	# Keep whoever can still be in this kind of group, up to its size.
	var available: Array[Wrestler] = _candidates()
	var kept: Array[String] = []
	for member in _members:
		var w: Wrestler = GameState.get_wrestler_by_name(member)
		if available.has(w) and kept.size() < int(Factions.KINDS[_kind()]["max"]):
			kept.append(member)
	_members = kept
	_refresh()


## Who could be in the group: everyone not already in this kind of group - and, editing, its own members.
func _candidates() -> Array[Wrestler]:
	var found: Array[Wrestler] = Factions.get_available(_kind())
	if _faction != null:
		for member in _faction.members:
			var w: Wrestler = GameState.get_wrestler_by_name(member)
			if w != null and not found.has(w):
				found.append(w)
	return found


## (Phase 93) Picks the manager: your staff Managers who aren't looking after anyone else (with their profiles), then every wrestler
## outside the group as plain entries (an on-screen mouthpiece); "Nobody" first.
func _open_manager_picker() -> void:
	var staff: Array[StaffMember] = []
	for member in Staff.get_members("Manager"):
		if Staff.get_manager_client(member.staff_name, _faction) == "":
			staff.append(member)
	var others: Array[Dictionary] = []
	for w in GameState.roster:
		if not _members.has(w.wrestler_name):
			others.append({"name": w.wrestler_name, "kind": "Wrestler (on screen only)"})
	var picker := StaffPickerModal.new()
	add_child(picker)
	picker.action_text = "Make Manager"
	picker.allow_none = true
	picker.extra_entries = others
	picker.staff_chosen.connect(func(member: StaffMember): _set_manager(member.staff_name))
	picker.entry_chosen.connect(_set_manager)
	picker.open(staff, _manager, "Manager - %s" % (_name_edit.text if _name_edit.text != "" else _kind()))


func _set_manager(person: String) -> void:
	_manager = person
	_refresh()


## A roster row was clicked: in or out (a full group says so instead of taking a sixth wrestler).
func _toggle_member(w: Wrestler) -> void:
	if _members.has(w.wrestler_name):
		_members.erase(w.wrestler_name)
	elif _members.size() >= int(Factions.KINDS[_kind()]["max"]):
		UIManager.show_toast("A %s can have at most %d members - take someone out first." % [_kind(), int(Factions.KINDS[_kind()]["max"])], true)
		return
	else:
		_members.append(w.wrestler_name)
	_preview_worker(w)
	_refresh()


func _can_drop_member(_at_position: Vector2, data: Variant) -> bool:
	var w: Wrestler = RosterSelectorPanel.dragged_wrestler(data)
	return w != null and not _members.has(w.wrestler_name) and _candidates().has(w) and _members.size() < int(Factions.KINDS[_kind()]["max"])


func _drop_member(at_position: Vector2, data: Variant) -> void:
	if _can_drop_member(at_position, data):
		_toggle_member(RosterSelectorPanel.dragged_wrestler(data))


func _preview_worker(w: Wrestler) -> void:
	if _preview == null or w == null:
		return
	var others: Array[String] = _members.duplicate()
	others.erase(w.wrestler_name)
	_preview.match_names = others
	_preview.set_wrestler(w)


## Redraws everything that follows the members: the blurb and count, the suggested name, the leader, the member cards, the roster's
## ticks, both cards and the warning.
func _refresh() -> void:
	var kind: String = _kind()
	var info: Dictionary = Factions.KINDS[kind]
	_blurb.text = String(info["blurb"])
	var need: String = UITheme.plural(int(info["min"]), "wrestler") if int(info["min"]) == int(info["max"]) else "%d to %d wrestlers" % [int(info["min"]), int(info["max"])]
	_count_label.text = "%d in  -  a %s needs %s" % [_members.size(), kind, need]
	if not _name_was_edited:
		_setting_name = true
		_name_edit.text = Factions.default_name(kind, _members)
		_setting_name = false
	# The leader: a stable's, one of its members.
	_leader_column.visible = kind == "Stable"
	if not _members.has(_leader):
		_leader = _members[0] if not _members.is_empty() else ""
	_leader_dropdown.clear()
	for member in _members:
		_leader_dropdown.add_item(member)
	if not _members.is_empty():
		_leader_dropdown.select(maxi(_members.find(_leader), 0))
	# (Phase 93) A member can't manage their own group.
	if _members.has(_manager):
		_manager = ""
	if _manager == "":
		_manager_button.text = "Nobody..."
	else:
		_manager_button.text = "%s  (%s)..." % [_manager, "Manager" if Staff.is_staff_manager(_manager) else "wrestler"]
	_fill_members(int(info["min"]))
	var ticked: Array[Wrestler] = []
	for member in _members:
		var w: Wrestler = GameState.get_wrestler_by_name(member)
		if w != null:
			ticked.append(w)
	_selector.set_target("Choosing the %s's members" % kind.to_lower(), _candidates(), null, ticked, true)
	_fill_forecast()
	_refresh_warning()


func _fill_members(minimum: int) -> void:
	for child in _members_box.get_children():
		_members_box.remove_child(child)
		child.queue_free()
	for member in _members:
		var w: Wrestler = GameState.get_wrestler_by_name(member)
		if w != null:
			_members_box.add_child(_member_card(w))
	for i in range(maxi(minimum - _members.size(), 0)):
		var empty := PanelContainer.new()
		empty.custom_minimum_size = Vector2(MEMBER_CARD_WIDTH, 96)
		empty.add_theme_stylebox_override("panel", UITheme.box(Color(0, 0, 0, 0), 10, UITheme.BORDER, 1, 16, 12))
		var prompt := UITheme.label("Tick a name in the roster, or drag one here", "Dim")
		prompt.autowrap_mode = TextServer.AUTOWRAP_WORD
		prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.add_child(prompt)
		_members_box.add_child(empty)


## A member's card: their name (★ for a champion), gimmick, side, division, popularity and teamwork, their current other group, and a ×.
func _member_card(w: Wrestler) -> Control:
	var card: PanelContainer = UITheme.card("CardAlt")
	card.custom_minimum_size = Vector2(MEMBER_CARD_WIDTH, 96)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	var name_label := UITheme.label(("★ " if _champions().has(w.wrestler_name) else "") + w.get_display_name(), "H3")
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	if _kind() == "Stable" and w.wrestler_name == _leader:
		top.add_child(UITheme.badge("Leader", UITheme.GOLD))
	var remove := Button.new()
	remove.text = "×"
	remove.flat = true
	remove.tooltip_text = "Take %s out" % w.get_display_name()
	remove.pressed.connect(_toggle_member.bind(w))
	top.add_child(remove)
	column.add_child(top)
	var sub := UITheme.label(w.get_active_gimmick(), "Small")
	sub.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	column.add_child(sub)
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 6)
	badges.add_theme_constant_override("v_separation", 4)
	badges.add_child(UITheme.badge(w.get_active_disposition(), UITheme.disposition_color(w.get_active_disposition())))
	badges.add_child(UITheme.badge("Pop %d" % w.popularity, UITheme.stat_color(w.popularity)))
	badges.add_child(UITheme.badge("Teamwork %d" % w.teamwork, UITheme.stat_color(w.teamwork)))
	var other: Faction = Factions.get_stable_of(w.wrestler_name) if Factions.KINDS[_kind()]["slot"] == "team" else Factions.get_team_of(w.wrestler_name)
	if other != null:
		badges.add_child(UITheme.badge(other.faction_name, UITheme.PURPLE))
	column.add_child(badges)
	return card


## The Chemistry card and How They Get On, from Factions.forecast_group.
func _fill_forecast() -> void:
	for box in [_chemistry_body, _pairs_body]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	if _members.size() < 2:
		_chemistry_body.add_child(_line("Put two or more wrestlers in to see how they would gel.", UITheme.TEXT_DIM))
		_pairs_body.add_child(_line("Their feelings about each other show here.", UITheme.TEXT_DIM))
		return
	var forecast: Dictionary = Factions.forecast_group(_kind(), _members, _faction, _manager)
	var chemistry: int = int(forecast["chemistry"])
	var index: int = Factions.get_chemistry_index(chemistry)
	_chemistry_body.add_child(UITheme.meta_gauge("Now" if _faction != null else "Starts at", "%s (%d)" % [forecast["label"], chemistry], UITheme.tier_color(index), UITheme.pip_meter(index, UITheme.tier_color(index))))
	var bonus := UITheme.label("+%.1f match quality when they team  (up to +%d)" % [float(forecast["match_bonus"]), int(forecast["max_bonus"])], "H3")
	bonus.add_theme_color_override("font_color", UITheme.GOLD)
	_chemistry_body.add_child(bonus)
	for note in forecast["notes"]:
		var tone: String = String(note["tone"])
		_chemistry_body.add_child(_line(String(note["text"]), UITheme.GREEN if tone == "good" else (UITheme.ORANGE if tone == "warn" else UITheme.RED)))
	# Every pair, strongest feeling first.
	for pair in forecast["pairs"]:
		var value: int = int(pair["v"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var names := UITheme.label("%s  &  %s" % [Personas.display(String(pair["a"])), Personas.display(String(pair["b"]))], "")
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(names)
		row.add_child(UITheme.badge(String(pair["word"]), Relationships.get_tier_color(value)))
		_pairs_body.add_child(row)
		if String(pair["why"]) != "":
			_pairs_body.add_child(_line(String(pair["why"]), UITheme.TEXT_DIM))
		if value <= Relationships.ENEMY:
			_pairs_body.add_child(_line("They refuse to work together.", UITheme.RED))
	var barrier: Array = forecast["barrier"]
	if not barrier.is_empty():
		_pairs_body.add_child(_line("%s and %s can't talk to each other." % [(barrier[0] as Wrestler).wrestler_name, (barrier[1] as Wrestler).wrestler_name], UITheme.ORANGE))
	# (Phase 93) How each member feels about the manager.
	var manager_pairs: Array = forecast.get("manager_pairs", [])
	if not manager_pairs.is_empty():
		_pairs_body.add_child(UITheme.caption("With %s" % _manager))
		for pair in manager_pairs:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			var who := UITheme.label(Personas.display(String(pair["a"])), "")
			who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(who)
			row.add_child(UITheme.badge(String(pair["word"]), Relationships.get_tier_color(int(pair["v"]))))
			_pairs_body.add_child(row)


func _line(text: String, color: Color) -> Label:
	var label := UITheme.label(text, "Small")
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


## Why the group can't be saved as it stands ("" if it can): the members (Factions' own check), then the name.
func _problem() -> String:
	var problem: String = Factions.check_members(_kind(), _members, _faction)
	if problem != "":
		return problem
	var group_name: String = _name_edit.text.strip_edges()
	if group_name == "":
		return "Give it a name."
	var existing: Faction = Factions.find_by_name(group_name)
	if existing != null and existing != _faction:
		return "There is already a group called %s." % group_name
	return Factions.check_manager(_faction, _manager, _members)


func _refresh_warning() -> void:
	if _warning == null:
		return
	var problem: String = _problem()
	_warning.text = problem
	_save_button.disabled = problem != ""


func _save() -> void:
	var problem: String = _problem()
	if problem != "":
		_warning.text = problem
		return
	var group_name: String = _name_edit.text.strip_edges()
	if _faction == null:
		var created: Faction = Factions.create(_kind(), group_name, _members, _leader)
		Factions.set_manager(created, _manager)
		UIManager.show_toast("%s formed" % created.faction_name)
	else:
		if group_name != _faction.faction_name:
			var renamed: String = Factions.rename(_faction, group_name)
			if renamed != "":
				_warning.text = renamed
				return
		var applied: String = Factions.set_members(_faction, _members)
		if applied != "":
			_warning.text = applied
			return
		if _faction.kind == "Stable" and _leader != "":
			Factions.set_leader(_faction, _leader)
		Factions.set_manager(_faction, _manager)
		UIManager.show_toast("%s saved" % _faction.faction_name)
	_finish()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	UIManager.finish_booking_page.call_deferred({})
