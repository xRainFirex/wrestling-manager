extends Control

## Attach to FactionDetailScreen root. Reads GameState.selected_faction (a Tag
## Team, Trio or Stable) and shows its members, chemistry, record and news, with
## actions to rename it, add or remove members, change the leader and disband. (Phase 92/93: "Edit Group..." opens the Group Builder page -
## name, members, leader and manager.)
## Rebuilt from scratch by _build_screen() (the ContentVBox pattern).

@onready var page: VBoxContainer = $Page
var content: VBoxContainer = null    # the scrolling column inside the locked frame (rebuilt with the page)


func _ready() -> void:
	_build_screen()


func _build_screen() -> void:
	var frame: Dictionary = UITheme.scroll_frame(page, "")
	content = frame["content"]

	var faction: Faction = GameState.selected_faction
	if faction == null:
		content.add_child(UITheme.label("This group no longer exists.", "Dim"))
		return

	UIManager.set_crumb(Breadcrumb.for_faction(faction))
	_fill_strip(faction, frame)

	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 24)
	var members: Control = _build_members_card(faction)
	members.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	members.size_flags_stretch_ratio = 1.6
	middle.add_child(members)
	var stats: Control = _build_stats_card(faction)
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(stats)
	content.add_child(middle)

	content.add_child(_build_actions(faction))
	content.add_child(_build_log_card(faction))


# --- Hero -------------------------------------------------------------------------------

## (Phase 66) The old hero card restated the group's name (now the top bar's context): its badges go into the frame's meta strip, the
## chemistry gauge into its action strip. (The members are listed in the Members card.)
func _fill_strip(faction: Faction, frame: Dictionary) -> void:
	var meta: HBoxContainer = frame["meta"]
	meta.add_child(UITheme.badge(faction.kind, UITheme.TEAL if faction.kind != "Stable" else UITheme.PURPLE))
	var alignment: String = Factions.get_alignment(faction)
	meta.add_child(UITheme.badge(alignment, UITheme.disposition_color(alignment) if alignment != "Mixed" else UITheme.ORANGE))
	for title_name in Factions.get_titles_held(faction):
		meta.add_child(UITheme.badge("Champions - " + title_name, UITheme.GOLD))
	var index: int = Factions.get_chemistry_index(faction.chemistry)
	frame["actions"].add_child(UITheme.meta_gauge("Chemistry", Factions.get_chemistry_label(faction.chemistry), UITheme.tier_color(index), UITheme.pip_meter(index, UITheme.tier_color(index))))


# --- Members ------------------------------------------------------------------------------------

func _build_members_card(faction: Faction) -> Control:
	var card: PanelContainer = UITheme.titled_card("Members")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)

	for member in faction.members:
		var w: Wrestler = GameState.get_wrestler_by_name(member)
		var row_card: PanelContainer = UITheme.card("CardAlt")
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		row_card.add_child(row)

		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", 6)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UITheme.label(member, "H3"))
		var badges := HFlowContainer.new()
		badges.add_theme_constant_override("h_separation", 8)
		if faction.leader == member:
			badges.add_child(UITheme.badge("Leader", UITheme.GOLD))
		if w != null:
			badges.add_child(UITheme.badge(w.disposition, UITheme.disposition_color(w.disposition)))
			if w.is_injured:
				badges.add_child(UITheme.badge("Injured - %dw" % w.injury_weeks_remaining, UITheme.RED))
		info.add_child(badges)
		if w != null:
			info.add_child(UITheme.kv("Popularity", GameState.get_reputation_tier(w.popularity), UITheme.tier_color(GameState.get_tier_index(w.popularity))))
			info.add_child(UITheme.kv("Time with company", Contracts.describe_tenure(Contracts.get_tenure_days(w))))
		row.add_child(info)

		var buttons := VBoxContainer.new()
		buttons.add_theme_constant_override("separation", 6)
		buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if w != null:
			var view_button := Button.new()
			view_button.text = "View profile"
			view_button.pressed.connect(_open_profile.bind(w))
			buttons.add_child(view_button)
		if faction.kind == "Stable" and faction.leader != member:
			var leader_button := Button.new()
			leader_button.text = "Make leader"
			leader_button.pressed.connect(_make_leader.bind(faction, member))
			buttons.add_child(leader_button)
		var remove_button := Button.new()
		remove_button.text = "Remove"
		UITheme.make_danger(remove_button)
		remove_button.pressed.connect(_confirm_remove.bind(faction, member))
		buttons.add_child(remove_button)
		row.add_child(buttons)
		body.add_child(row_card)
	return card


func _open_profile(w: Wrestler) -> void:
	GameState.selected_wrestler = w
	UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")


func _make_leader(faction: Faction, member: String) -> void:
	Factions.set_leader(faction, member)
	_build_screen()


func _confirm_remove(faction: Faction, member: String) -> void:
	var message: String = "Remove %s from %s?" % [member, faction.faction_name]
	if faction.members.size() - 1 < int(Factions.KINDS[faction.kind]["min"]):
		message += " That leaves too few members, so the %s will break up." % faction.kind.to_lower()
	_confirm(message, "Remove", true, func():
		var still_exists: bool = Factions.remove_member(faction, member, "was removed")
		if not still_exists:
			GameState.selected_faction = null
	)


# --- Stats -------------------------------------------------------------------------------------------

func _build_stats_card(faction: Faction) -> Control:
	var card: PanelContainer = UITheme.titled_card("How They're Doing")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)

	var today: int = GameState.get_total_days_elapsed()
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 40)
	stats.add_child(UITheme.stat_tile("Matches", str(faction.matches)))
	stats.add_child(UITheme.stat_tile("Wins", str(faction.wins), UITheme.GREEN))
	stats.add_child(UITheme.stat_tile("Losses", str(faction.losses), UITheme.RED))
	if faction.draws > 0:
		stats.add_child(UITheme.stat_tile("Draws", str(faction.draws), UITheme.TEXT_DIM))
	body.add_child(stats)

	body.add_child(UITheme.kv("Together for", UITheme.plural(today - faction.created_total_days, "day")))
	var apart: int = today - faction.last_together_day
	body.add_child(UITheme.kv("Last worked together", "%s ago" % UITheme.plural(apart, "day") if faction.matches > 0 else "Not yet", UITheme.ORANGE if apart >= Factions.DECAY_AFTER_DAYS else UITheme.TEXT))
	body.add_child(UITheme.kv("Popularity", GameState.get_reputation_tier(Factions.get_popularity(faction)), UITheme.tier_color(GameState.get_tier_index(Factions.get_popularity(faction)))))
	# (Phase 93) Its manager (set on Edit Group).
	var manager_text: String = "None"
	if faction.manager != "":
		manager_text = "%s  (%s)" % [faction.manager, "staff Manager" if Staff.is_staff_manager(faction.manager) else "on screen only"]
	body.add_child(UITheme.kv("Manager", manager_text, UITheme.PURPLE if faction.manager != "" else UITheme.TEXT))
	# (Phase 110) The group's own standing and its double-team finisher.
	body.add_child(UITheme.kv("Standing", Factions.get_standing_label(faction.standing), UITheme.tier_color(GameState.get_tier_index(faction.standing))))
	var finisher_ready: bool = faction.chemistry >= Factions.FINISHER_CHEMISTRY
	body.add_child(UITheme.kv("Team finisher", "%s%s" % [Factions.get_finisher(faction), "" if finisher_ready else "  (not polished yet)"], UITheme.GOLD if finisher_ready else UITheme.TEXT_DIM))

	var note := UITheme.label(
		"Chemistry grows every time two or more of them work a match on the same side, and fades if they go a month without (unless one of your Managers keeps them together on the road). Mixing faces and heels in one group hurts it. High chemistry makes their side better in the ring, and once it is Good the whole group can hit its team finisher. Standing is how the fans rate the group itself: it rises with wins together and titles, and makes them a bigger draw.",
		"Small"
	)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(360, 0)
	body.add_child(note)
	return card


# --- Actions ----------------------------------------------------------------------------------------------

func _build_actions(faction: Faction) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)

	var rename_button := Button.new()
	rename_button.text = "Rename"
	rename_button.pressed.connect(_open_rename.bind(faction))
	row.add_child(rename_button)

	# (Phase 92) Members are changed on the full-page Group Builder (the roster, chemistry and how they get on), not a list pop-up.
	var edit_button := Button.new()
	edit_button.text = "Edit Group..."
	edit_button.tooltip_text = "Name, members, leader and manager, with chemistry and how they get on"
	edit_button.pressed.connect(UIManager.open_group_builder.bind([faction.kind], faction))
	row.add_child(edit_button)

	var disband_button := Button.new()
	disband_button.text = "Disband"
	UITheme.make_danger(disband_button)
	disband_button.pressed.connect(_confirm.bind(
		"Disband %s? The wrestlers stay on your roster, but the group and its chemistry are gone." % faction.faction_name,
		"Disband", true, func():
			Factions.disband(faction, "")
			GameState.selected_faction = null
	))
	row.add_child(disband_button)
	return row


func _open_rename(faction: Faction) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.custom_minimum_size = Vector2(380, 0)
	popup.add_child(vbox)
	vbox.add_child(UITheme.label("Rename", "H2"))
	var edit := LineEdit.new()
	edit.text = faction.faction_name
	vbox.add_child(edit)
	var warning := UITheme.label(" ")
	warning.add_theme_color_override("font_color", UITheme.RED)
	vbox.add_child(warning)
	var save_button := Button.new()
	save_button.text = "Save"
	UITheme.make_primary(save_button)
	save_button.pressed.connect(func():
		var error: String = Factions.rename(faction, edit.text)
		if error != "":
			warning.text = error
			return
		popup.hide()
		_build_screen()
	)
	vbox.add_child(save_button)
	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(popup.hide)
	vbox.add_child(cancel_button)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)


## A small "are you sure?" popup. `action` runs when confirmed, then the page
## rebuilds (or, if the group no longer exists, goes back).
func _confirm(message: String, confirm_text: String, danger: bool, action: Callable) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.custom_minimum_size = Vector2(460, 0)
	popup.add_child(vbox)

	var message_label := UITheme.label(message)
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	message_label.custom_minimum_size = Vector2(420, 0)
	vbox.add_child(message_label)

	var confirm_button := Button.new()
	confirm_button.text = confirm_text
	if danger:
		UITheme.make_danger(confirm_button)
	else:
		UITheme.make_primary(confirm_button)
	confirm_button.pressed.connect(func():
		action.call()
		popup.hide()
		if GameState.selected_faction == null:
			UIManager.go_back()
		else:
			_build_screen()
	)
	vbox.add_child(confirm_button)

	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(popup.hide)
	vbox.add_child(cancel_button)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)


# --- News ----------------------------------------------------------------------------------------------------

func _build_log_card(faction: Faction) -> Control:
	var card: PanelContainer = UITheme.titled_card("Group News")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)

	if faction.log.is_empty():
		body.add_child(UITheme.label("Nothing yet.", "Dim"))
		return card
	for i in range(faction.log.size() - 1, -1, -1):
		var entry: Dictionary = faction.log[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		var text := UITheme.label(entry["text"])
		text.add_theme_color_override("font_color", UITheme.GREEN if entry["good"] else UITheme.ORANGE)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		row.add_child(UITheme.label(entry["date"], "Small"))
		body.add_child(row)
	return card
