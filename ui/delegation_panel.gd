extends VBoxContainer
class_name DelegationPanel

## (Phase 117) The Staff screen's Delegation tab: every job the player can hand to their staff (Delegation.AREAS), a drop-down of who
## does it - the player first, then everyone on the staff whose role can (Delegation.get_candidates, best first) - and the decisions the
## staff have taken. Nothing is saved here: a pick calls Delegation.set_delegate (Hand Everything Over: set_delegated, the best of each),
## and the panel rebuilds itself (deferred - the drop-down that changed is one of the children it frees).

const NOTE_COLUMNS: Array[String] = ["Date", "Job", "Decision"]
const NOTE_WIDTHS: Array[int] = [220, 240, 900]


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	rebuild()


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if GameState.promotion == null or GameState.staff_state == null:
		add_child(UITheme.label("No game in progress.", "Dim"))
		return
	add_child(_build_jobs_card())
	add_child(_build_notes_card())


# --- The jobs ---------------------------------------------------------------------------------------------------

func _build_jobs_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Who Does What  -  %d of %d jobs handed to your staff" % [Delegation.count_delegated(), Delegation.AREA_ORDER.size()])
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 14)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	var hint := UITheme.label("Pick who does each job: you, or anyone on the staff whose role can do it - they'll do it as well as their ability allows. A job comes back to you by itself if the person doing it leaves. Their decisions are listed below and summed up in the Inbox every month.", "Dim")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	top_row.add_child(hint)
	var all_button := Button.new()
	all_button.text = "Hand Everything Over"
	all_button.tooltip_text = "Each job to the best person on the staff who can do it."
	UITheme.make_primary(all_button)
	all_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	all_button.pressed.connect(_set_all.bind(true))
	top_row.add_child(all_button)
	var none_button := Button.new()
	none_button.text = "Do It All Myself"
	none_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	none_button.pressed.connect(_set_all.bind(false))
	top_row.add_child(none_button)
	body.add_child(top_row)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 16)
	for heading in ["Job", "Who does it", "Latest"]:
		grid.add_child(UITheme.caption(heading))
	for area in Delegation.AREA_ORDER:
		_add_job_row(grid, area)
	body.add_child(grid)
	return card


func _add_job_row(grid: GridContainer, area: String) -> void:
	var info: Dictionary = Delegation.AREAS[area]
	var delegate: StaffMember = Delegation.get_delegate(area)

	var job := VBoxContainer.new()
	job.add_theme_constant_override("separation", 2)
	job.custom_minimum_size = Vector2(620, 0)
	job.add_child(UITheme.label(String(info["name"]), "H3"))
	var blurb := UITheme.label(String(info["blurb"]), "Small")
	blurb.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	blurb.custom_minimum_size = Vector2(620, 0)
	job.add_child(blurb)
	grid.add_child(job)

	# Who does it: you, or anyone on the staff whose role can (best first) - "Name (Role) ★★★".
	var who := VBoxContainer.new()
	who.add_theme_constant_override("separation", 4)
	who.custom_minimum_size = Vector2(520, 0)
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var candidates: Array[StaffMember] = Delegation.get_candidates(area)
	var picker := OptionButton.new()
	picker.custom_minimum_size = Vector2(520, 0)
	picker.add_item("%s (you)" % _player_name())
	picker.set_item_metadata(0, "")
	for i in range(candidates.size()):
		var member: StaffMember = candidates[i]
		picker.add_item("%s (%s)  %s" % [member.staff_name, member.role, MatchEngine.format_star_rating(member.ability / 20.0, false)])
		picker.set_item_metadata(i + 1, member.staff_name)
		if member == delegate:
			picker.select(i + 1)
	if delegate == null:
		picker.select(0)
	picker.item_selected.connect(func(index: int): _set_delegate(area, String(picker.get_item_metadata(index))))
	who.add_child(picker)
	if candidates.is_empty():
		picker.disabled = true
		picker.tooltip_text = Delegation.check_delegate(area)
		var missing := UITheme.label("No %s on the staff - hire one in the Job Market." % " or ".join(PackedStringArray(Delegation.get_roles(area))), "Small")
		missing.add_theme_color_override("font_color", UITheme.RED)
		who.add_child(missing)
	elif delegate != null:
		var profile := Button.new()
		profile.text = "View %s's profile" % delegate.staff_name
		profile.flat = true
		profile.alignment = HORIZONTAL_ALIGNMENT_LEFT
		profile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		profile.pressed.connect(_open_staff.bind(delegate))
		who.add_child(profile)
	# (Phase 118) The job's instructions - how the delegate should do it (Delegation.INSTRUCTIONS). Settable any time; they only matter
	# while someone on the staff does the job, so they are dimmed while it's yours.
	for setting in Delegation.INSTRUCTIONS.get(area, []):
		var key: String = String(setting["key"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var caption := UITheme.label(String(setting["label"]), "Small")
		caption.custom_minimum_size = Vector2(170, 0)
		caption.add_theme_color_override("font_color", UITheme.TEXT_DIM if delegate != null else UITheme.TEXT_MUTED)
		caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(caption)
		var choice := OptionButton.new()
		choice.custom_minimum_size = Vector2(340, 0)
		choice.add_theme_font_size_override("font_size", UITheme.SIZE_SMALL)
		var current: String = Delegation.get_instruction(area, key)
		var options: Array = Delegation.get_instruction_options(area, key)
		for i in range(options.size()):
			choice.add_item(String(options[i][1]))
			choice.set_item_metadata(i, String(options[i][0]))
			choice.set_item_tooltip(i, String(options[i][2]))
			if String(options[i][0]) == current:
				choice.select(i)
				choice.tooltip_text = String(options[i][2])
		choice.modulate.a = 1.0 if delegate != null else 0.6
		choice.item_selected.connect(func(index: int): _set_instruction(area, key, String(choice.get_item_metadata(index))))
		row.add_child(choice)
		who.add_child(row)
	grid.add_child(who)

	# The staff's latest decision (not the player's own instruction changes, which are only in the full list below).
	var latest: Array[Dictionary] = Delegation.get_notes(area, 1, false)
	var last_text: String = "-"
	if not latest.is_empty():
		last_text = "%s: %s" % [GameState.get_date_from_total_days(int(latest[0]["day"])), latest[0]["text"]]
	var last := UITheme.label(last_text, "Small")
	last.add_theme_color_override("font_color", UITheme.TEXT_DIM if delegate != null else UITheme.TEXT_MUTED)
	last.autowrap_mode = TextServer.AUTOWRAP_WORD
	last.custom_minimum_size = Vector2(520, 0)
	last.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(last)


func _set_delegate(area: String, staff_name: String) -> void:
	var problem: String = Delegation.set_delegate(area, staff_name)
	if problem != "":
		UIManager.show_toast(problem, true)
	# (Running Shows changes whether today's main button says "Go to Show".)
	UIManager.request_topbar_refresh()
	rebuild.call_deferred()


func _set_instruction(area: String, key: String, value: String) -> void:
	Delegation.set_instruction(area, key, value)
	rebuild.call_deferred()


## "Alex Booker" - the player as the drop-downs list them.
func _player_name() -> String:
	if GameState.player != null and GameState.player.get_full_name().strip_edges() != "":
		return GameState.player.get_full_name()
	return "You"


func _set_all(on: bool) -> void:
	var skipped: Array[String] = []
	for area in Delegation.AREA_ORDER:
		if on and Delegation.is_delegated(area) or not on and not Delegation.is_delegated(area):
			continue
		if Delegation.set_delegated(area, on) != "":
			skipped.append(String(Delegation.AREAS[area]["name"]))
	if on and not skipped.is_empty():
		UIManager.show_toast("Kept by you - nobody on the staff can do it: %s." % ", ".join(PackedStringArray(skipped)), true)
	UIManager.request_topbar_refresh()
	rebuild.call_deferred()


func _open_staff(member: StaffMember) -> void:
	GameState.selected_staff = member
	UIManager.show_screen("res://ui/screens/staff_detail_screen.tscn")


# --- The decisions ----------------------------------------------------------------------------------------------

func _build_notes_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Recent Staff Decisions")
	var body: VBoxContainer = UITheme.card_body(card)
	var notes: Array[Dictionary] = Delegation.get_notes()
	if notes.is_empty():
		body.add_child(UITheme.label("Nothing yet. Hand a job over above, and what your staff decide will appear here.", "Dim"))
		return card
	var tree := Tree.new()
	tree.columns = NOTE_COLUMNS.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	tree.select_mode = Tree.SELECT_ROW
	for i in range(NOTE_COLUMNS.size()):
		tree.set_column_title(i, NOTE_COLUMNS[i])
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_custom_minimum_width(i, NOTE_WIDTHS[i])
		tree.set_column_expand(i, i == NOTE_COLUMNS.size() - 1)
	tree.custom_minimum_size = Vector2(0, 76 + mini(notes.size(), 14) * 40)
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var root: TreeItem = tree.create_item()
	for i in range(notes.size()):
		var note: Dictionary = notes[i]
		var item: TreeItem = tree.create_item(root)
		item.set_text(0, GameState.get_date_from_total_days(int(note["day"])))
		item.set_custom_color(0, UITheme.TEXT_DIM)
		item.set_text(1, String(Delegation.AREAS.get(String(note["area"]), {"name": note["area"]})["name"]))
		item.set_custom_color(1, UITheme.GOLD)
		item.set_text(2, String(note["text"]))
		var color: Color = UITheme.BG_CARD if i % 2 == 0 else UITheme.BG_ROW_STRIPE
		for col in range(NOTE_COLUMNS.size()):
			item.set_custom_bg_color(col, color)
	body.add_child(tree)
	return card
