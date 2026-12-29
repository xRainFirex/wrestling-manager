extends Control

## Attach to StaffDetailScreen root. Reads GameState.selected_staff and shows a full
## profile, Football Manager style: who they are, how good they are, their attributes
## in four groups (Coaching, Scouting, Mental, Knowledge - the ones their role cares
## about are marked with a star), personality, contract and morale, and what they do for
## the promotion. From here you can hire a candidate, or renew / release someone on your
## staff. Rebuilt from scratch by _build_screen() (the ContentVBox pattern).

const StaffScreen = preload("res://ui/screens/staff_screen.gd")

## (A getter, not a const: the colours follow the Settings theme - UITheme.apply_palette.)
static var GROUP_COLORS: Dictionary:
	get: return {
	"Coaching": UITheme.GREEN,
	"Scouting": UITheme.BLUE,
	"Mental": UITheme.PURPLE,
	"Knowledge": UITheme.TEAL,
}

@onready var page: VBoxContainer = $Page
var content: VBoxContainer = null    # the scrolling column inside the locked frame (rebuilt with the page)


func _ready() -> void:
	_build_screen()


func _build_screen() -> void:
	var frame: Dictionary = UITheme.scroll_frame(page, "")
	content = frame["content"]

	var member: StaffMember = GameState.selected_staff
	if member == null:
		content.add_child(UITheme.label("This person is no longer here.", "Dim"))
		return

	UIManager.set_crumb(Breadcrumb.for_staff(member))
	_fill_strip(member, frame)

	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 24)
	var details: Control = _build_details_card(member)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(details)
	var notes: Control = _build_notes_card(member)
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.size_flags_stretch_ratio = 1.4
	middle.add_child(notes)
	content.add_child(middle)

	content.add_child(_build_attributes(member))
	content.add_child(_build_actions(member))


func _is_employee(member: StaffMember) -> bool:
	return Staff.get_staff().has(member)


func _is_candidate(member: StaffMember) -> bool:
	return GameState.staff_state.market.has(member)


# --- Hero -----------------------------------------------------------------------------------

## (Phase 66) The old hero card restated the person's name (now the top bar's context, with their role and age): its badges go into the
## frame's meta strip, the ability gauge into its action strip, and the nationality / experience line opens the page.
func _fill_strip(member: StaffMember, frame: Dictionary) -> void:
	var meta: HBoxContainer = frame["meta"]
	meta.add_child(UITheme.badge(member.role, StaffScreen.ROLE_COLORS.get(member.role, UITheme.TEXT)))
	meta.add_child(UITheme.badge(Staff.get_group(member.role), UITheme.TEXT_DIM))
	if _is_employee(member):
		meta.add_child(UITheme.badge("On your staff", UITheme.GREEN))
		if member.is_settling():
			meta.add_child(UITheme.badge("Settling in", UITheme.ORANGE))
	elif _is_candidate(member):
		meta.add_child(UITheme.badge("Available to hire", UITheme.TEAL))
	meta.add_child(UITheme.badge(member.personality, UITheme.PURPLE))
	if member.former_wrestler:
		meta.add_child(UITheme.badge("Ex-wrestler: %s" % member.career_note, UITheme.GOLD))
	if member.age >= 62:
		meta.add_child(UITheme.badge("Nearing retirement", UITheme.ORANGE))
	frame["actions"].add_child(UITheme.meta_gauge("Ability", "%s  %s" % [MatchEngine.format_star_rating(member.ability / 20.0, false), StaffProfile.get_level_word(member.ability)], UITheme.GOLD))
	content.add_child(UITheme.label("%s  -  about %s of experience" % [member.nationality, UITheme.plural(maxi(member.age - 22, 1), "year")], "Dim"))


# --- Contract and mood ------------------------------------------------------------------------

func _build_details_card(member: StaffMember) -> Control:
	var card: PanelContainer = UITheme.titled_card("Contract & Mood")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)

	body.add_child(UITheme.kv("Salary", "%s a month" % UITheme.money(member.salary_per_month)))
	# (Phase 113) Their name in the business, and any rival courting them.
	var reputation: int = Staff.get_reputation(member)
	body.add_child(UITheme.kv("Reputation", Staff.get_reputation_word(reputation), UITheme.tier_color(GameState.get_tier_index(reputation))))
	if not member.rival_offer.is_empty():
		var left: int = maxi(int(member.rival_offer["expires_day"]) - GameState.get_total_days_elapsed(), 0)
		body.add_child(UITheme.kv("Being courted", "%s offers %s a month - renew for at least that within %s" % [member.rival_offer["rival"], UITheme.money(int(member.rival_offer["salary"])), UITheme.plural(left, "day")], UITheme.RED))
	if _is_employee(member):
		var months: int = member.contract_months_remaining
		body.add_child(UITheme.kv("Contract", "%s left" % UITheme.plural(months, "month"), UITheme.RED if months <= 1 else (UITheme.ORANGE if months <= 3 else UITheme.TEXT)))
		body.add_child(UITheme.kv("Opinion of you", Contracts.get_opinion_word(member.opinion_of_you), UITheme.tier_color(clampi(int(member.opinion_of_you / 20.0), 0, 4))))
		body.add_child(UITheme.kv("Opinion of the company", Contracts.get_opinion_word(member.company_opinion), UITheme.tier_color(clampi(int(member.company_opinion / 20.0), 0, 4))))
		body.add_child(UITheme.kv("Time with company", Contracts.describe_tenure(Contracts.get_tenure_days(member))))
		var tier: int = GameState.get_tier_index(member.morale)
		body.add_child(UITheme.kv("Morale", GameState.get_reputation_tier(member.morale), UITheme.tier_color(tier)))
		body.add_child(UITheme.kv("In the job", UITheme.plural(member.months_in_role, "month")))
		if member.is_settling():
			var settle := UITheme.label("Still settling in: they work at %d%% for now." % int(round(member.get_effective_ability() / maxf(member.ability, 1.0) * 100.0 / _morale_part(member))), "Small")
			settle.add_theme_color_override("font_color", UITheme.ORANGE)
			body.add_child(settle)
		body.add_child(UITheme.kv("Working at", "%d%% of their ability" % int(round(member.get_effective_ability() / maxf(member.ability, 1.0) * 100.0))))
	else:
		body.add_child(UITheme.kv("Opinion of you", Contracts.get_opinion_word(member.opinion_of_you), UITheme.tier_color(clampi(int(member.opinion_of_you / 20.0), 0, 4))))
		body.add_child(UITheme.kv("Asking about", "%s a month for a year" % UITheme.money(Contracts.get_staff_ask(member, 12))))
		body.add_child(UITheme.kv("Signing fee", "one month's salary at the agreed rate"))

	var personality := UITheme.label("%s: %s" % [member.personality, StaffProfile.PERSONALITIES.get(member.personality, "")], "Small")
	personality.autowrap_mode = TextServer.AUTOWRAP_WORD
	personality.custom_minimum_size = Vector2(380, 0)
	body.add_child(personality)

	# (Phase 62) Where they have worked, and what they have won (see Staff.ensure_history).
	body.add_child(UITheme.caption("Career & Trophies"))
	var history: String = Staff.describe_history(member)
	var history_label := UITheme.label(("Before: " + history) if history != "" else "No previous jobs in the business.", "Small")
	history_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	history_label.custom_minimum_size = Vector2(380, 0)
	body.add_child(history_label)
	if member.trophies.is_empty():
		body.add_child(UITheme.label("No trophies yet.", "Dim"))
	for trophy in member.trophies:
		var line := UITheme.label("★ " + trophy, "Small")
		line.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.custom_minimum_size = Vector2(380, 0)
		body.add_child(line)
	return card


## The morale part of the effective-ability ratio, so the "settling" line can show only
## the effect of being new.
func _morale_part(member: StaffMember) -> float:
	var factor: float = 0.7 + 0.3 * member.morale / 100.0
	var discipline: float = float(member.attributes.get("discipline", 0))
	return maxf(1.0 - (1.0 - factor) * (1.0 - 0.5 * discipline / 100.0), 0.01)


# --- What they do -------------------------------------------------------------------------------

func _build_notes_card(member: StaffMember) -> Control:
	var card: PanelContainer = UITheme.titled_card("What They Bring")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)

	var blurb := UITheme.label(Staff.ROLE_INFO[member.role]["blurb"])
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	blurb.custom_minimum_size = Vector2(520, 0)
	body.add_child(blurb)

	if _is_employee(member):
		var effect := UITheme.label("Your %s department: %s" % [member.role.to_lower(), Staff.describe_effect(member.role)], "H3")
		effect.add_theme_color_override("font_color", UITheme.GOLD)
		body.add_child(effect)

	for line in _profile_notes(member):
		var label := UITheme.label("-  " + line, "Dim")
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		label.custom_minimum_size = Vector2(520, 0)
		body.add_child(label)
	return card


## Plain-English observations drawn from the profile: what kind of coach, scout ...
## this person is.
func _profile_notes(member: StaffMember) -> Array[String]:
	var notes: Array[String] = []
	var role: String = member.role
	var a: Dictionary = member.attributes

	var style_keys: Array = Staff.get_role_keys(role).keys().filter(func(k): return StaffProfile.STYLES.has(k))
	if not style_keys.is_empty():
		var ranked: Array[String] = StaffProfile.STYLES.duplicate()
		ranked.sort_custom(func(x: String, y: String) -> bool: return int(a.get(x, 0)) > int(a.get(y, 0)))
		notes.append("Knows %s best, and %s least - a trainer is likelier to develop the styles they know." % [
			StaffProfile.NAMES[ranked[0]].to_lower(), StaffProfile.NAMES[ranked[-1]].to_lower()
		])
	if Staff.is_judged_on(role, "young") or Staff.is_judged_on(role, "veterans"):
		var young: int = int(a.get("young", 50))
		var veterans: int = int(a.get("veterans", 50))
		if young - veterans >= 10:
			notes.append("Better with youngsters (%s) than veterans (%s)." % [StaffProfile.get_level_word(young).to_lower(), StaffProfile.get_level_word(veterans).to_lower()])
		elif veterans - young >= 10:
			notes.append("Better with veterans (%s) than youngsters (%s)." % [StaffProfile.get_level_word(veterans).to_lower(), StaffProfile.get_level_word(young).to_lower()])
		else:
			notes.append("Works equally well with youngsters and veterans.")
	if role == "Scout" or role == "Development Coach":
		notes.append("Judges current ability %s and potential %s." % [
			StaffProfile.get_level_word(int(a.get("judging_ability", 0))).to_lower(), StaffProfile.get_level_word(int(a.get("judging_potential", 0))).to_lower()
		])
	if int(a.get("motivating", 0)) >= 65 and ["Head Trainer", "Strength Coach", "Promo Coach", "Development Coach"].has(role):
		notes.append("A motivating coach: wrestlers work harder for them.")
	if int(a.get("adaptability", 0)) >= 65:
		notes.append("Adaptable: settles into a new job quickly.")
	elif int(a.get("adaptability", 100)) < 35:
		notes.append("Slow to adapt: expect a rusty first few months.")
	if int(a.get("discipline", 0)) >= 65:
		notes.append("Disciplined: low morale hurts their work less.")
	if int(a.get("determination", 0)) >= 65:
		notes.append("Determined: bad times don't get them down as much.")
	return notes


# --- Attributes ---------------------------------------------------------------------------------

func _build_attributes(member: StaffMember) -> Control:
	var wrapper := PanelContainer.new()
	wrapper.theme_type_variation = "Card"
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	wrapper.add_child(body)
	body.add_child(UITheme.section_title("Attributes"))
	var key_note := UITheme.label("A gold star marks what a %s is judged on; the rest are their general skills." % member.role.to_lower(), "Dim")
	body.add_child(key_note)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 44)
	for group in StaffProfile.GROUPS:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var caption := UITheme.caption(group)
		caption.add_theme_color_override("font_color", GROUP_COLORS.get(group, UITheme.TEXT))
		column.add_child(caption)
		var divider := HSeparator.new()
		column.add_child(divider)
		for key in StaffProfile.GROUPS[group]:
			column.add_child(_build_attribute_row(member, key, GROUP_COLORS.get(group, UITheme.TEXT)))
		columns.add_child(column)
	body.add_child(columns)
	return wrapper


func _build_attribute_row(member: StaffMember, key: String, group_color: Color) -> Control:
	var value: int = int(member.attributes.get(key, 0))
	var key_attribute: bool = Staff.is_judged_on(member.role, key)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.tooltip_text = StaffProfile.BLURBS.get(key, "")

	var name_label := UITheme.label(("★ " if key_attribute else "") + String(StaffProfile.NAMES[key]), "" if key_attribute else "Dim")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	if key_attribute:
		name_label.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	row.add_child(name_label)

	var bar: ProgressBar = UITheme.stat_bar(float(value), 90.0, UITheme.GOLD if key_attribute else group_color.darkened(0.25))
	row.add_child(bar)
	var number := UITheme.label(str(value))
	number.custom_minimum_size = Vector2(30, 0)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.add_theme_color_override("font_color", UITheme.stat_color(float(value)) if key_attribute else UITheme.TEXT_DIM)
	row.add_child(number)
	return row


# --- Actions ---------------------------------------------------------------------------------------

func _build_actions(member: StaffMember) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	if _is_candidate(member):
		var slots_left: int = Staff.get_slots() - Staff.get_staff().size()
		var hire_button := Button.new()
		hire_button.text = "Negotiate a contract"
		UITheme.make_primary(hire_button)
		hire_button.disabled = slots_left <= 0
		hire_button.pressed.connect(_open_negotiation.bind(member, true))
		row.add_child(hire_button)
		var note: String = "%s free." % UITheme.plural(slots_left, "staff slot") if slots_left > 0 else "You have no free staff slots - release someone first."
		var note_label := UITheme.label(note, "Small")
		note_label.add_theme_color_override("font_color", UITheme.TEXT_DIM if slots_left > 0 else UITheme.ORANGE)
		note_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(note_label)
	elif _is_employee(member):
		var renew_button := Button.new()
		renew_button.text = "Negotiate a new contract"
		UITheme.make_primary(renew_button)
		renew_button.pressed.connect(_open_negotiation.bind(member, false))
		row.add_child(renew_button)
		var release_button := Button.new()
		release_button.text = "Release"
		UITheme.make_danger(release_button)
		release_button.pressed.connect(_confirm_release.bind(member))
		row.add_child(release_button)
	else:
		row.add_child(UITheme.label("They are no longer available.", "Dim"))
	column.add_child(row)

	if member.role == "Manager" and _is_employee(member):
		# (Phase 93) A wrestler, or a tag team or stable.
		var managed: String = Staff.get_manager_client(member.staff_name)
		if managed == "":
			managed = "nobody yet - assign them on a wrestler's profile or a group's Edit Group page"
		column.add_child(UITheme.kv("Managing", managed))
	if member.role == "Scout" and _is_employee(member):
		column.add_child(_build_territory_row(member))
		column.add_child(_build_focus_row(member))
	if StaffMember.COACHING_ROLES.has(member.role) and _is_employee(member):
		column.add_child(_build_trainees(member))
	return column


## What a coach's one-on-one work develops (see Staff.ONE_ON_ONE_TRACKS).
const TRACK_WORDS: Dictionary = {
	"head": "ring skill and ring psychology",
	"physical": "physical attributes",
	"character": "charisma, mic skills and star power",
}


## A coach's one-on-one trainees (StaffMember.assigned_wrestlers): who, and buttons to add and remove them.
func _build_trainees(member: StaffMember) -> Control:
	var card: PanelContainer = UITheme.titled_card("One-on-One Coaching (%d of %d)" % [member.assigned_wrestlers.size(), StaffMember.MAX_TRAINEES])
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	var hint := UITheme.label("Wrestlers %s coaches personally get 1.5x the chance to improve their %s each week, and grow closer to their coach every month." % [
		member.staff_name, TRACK_WORDS.get(Staff.ONE_ON_ONE_TRACKS.get(member.role, ""), "attributes")
	], "Dim")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.custom_minimum_size = Vector2(520, 0)
	body.add_child(hint)

	if member.assigned_wrestlers.is_empty():
		body.add_child(UITheme.label("Nobody yet.", "Small"))
	for wrestler_name in member.assigned_wrestlers:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var name_label := UITheme.label(wrestler_name, "H3")
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w != null:
			var bond: int = Relationships.get_bond(w, member.staff_name)
			var bond_label := UITheme.label(Relationships.get_word(bond), "Small")
			bond_label.add_theme_color_override("font_color", Relationships.get_tier_color(bond))
			bond_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(bond_label)
			if w.is_injured:
				var injured := UITheme.label("Injured - not training", "Small")
				injured.add_theme_color_override("font_color", UITheme.ORANGE)
				injured.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(injured)
		var remove_button := Button.new()
		remove_button.text = "Unassign"
		remove_button.pressed.connect(_on_unassign.bind(member, wrestler_name))
		row.add_child(remove_button)
		body.add_child(row)

	var assign_button := Button.new()
	assign_button.text = "Assign Worker (1-on-1)"
	UITheme.make_primary(assign_button)
	assign_button.disabled = not member.can_assign_wrestler()
	if assign_button.disabled:
		assign_button.tooltip_text = "They already coach %s one-on-one - unassign one first." % UITheme.plural(StaffMember.MAX_TRAINEES, "wrestler")
	assign_button.pressed.connect(_open_trainee_picker.bind(member))
	assign_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(assign_button)
	return card


## A list of the healthy wrestlers on the roster: pick one to coach one-on-one. Anyone this coach
## can't take (another coach in the department already has them) is shown greyed out with the reason.
func _open_trainee_picker(member: StaffMember) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.custom_minimum_size = Vector2(520, 0)
	popup.add_child(vbox)
	vbox.add_child(UITheme.label("Assign a wrestler to %s" % member.staff_name, "H2"))

	# The most room to grow first.
	var wrestlers: Array[Wrestler] = []
	for w in GameState.roster:
		if not w.is_injured and not member.assigned_wrestlers.has(w.wrestler_name):
			wrestlers.append(w)
	wrestlers.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return Training.get_potential_gap(a) > Training.get_potential_gap(b))

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(500, 360)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	if wrestlers.is_empty():
		list.add_child(UITheme.label("Nobody healthy is available.", "Dim"))
	for w in wrestlers:
		var pick := Button.new()
		pick.text = "%s  -  age %d, rating %d of a possible %d" % [w.wrestler_name, w.age, int(round(w.get_overall_rating())), int(w.potential_rating)]
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var error: String = Staff.check_assign_wrestler(member, w)
		pick.disabled = error != ""
		pick.tooltip_text = error
		pick.pressed.connect(_on_trainee_picked.bind(member, w, popup))
		list.add_child(pick)
	vbox.add_child(scroll)

	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(popup.hide)
	vbox.add_child(cancel_button)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)


func _on_trainee_picked(member: StaffMember, w: Wrestler, popup: PopupPanel) -> void:
	var result: String = Staff.assign_wrestler(member, w)
	popup.hide()
	UIManager.show_toast(result if result != "" else "%s is coaching %s one-on-one" % [member.staff_name, w.wrestler_name])
	_build_screen()


func _on_unassign(member: StaffMember, wrestler_name: String) -> void:
	Staff.unassign_wrestler(member, wrestler_name)
	_build_screen()


## A Scout's territory (StaffMember.scout_region) - see Scouting.TERRITORY_LABELS.
func _build_territory_row(member: StaffMember) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(UITheme.label("Scouting territory", "Dim"))
	var keys: Array[String] = []
	for k in Scouting.TERRITORY_LABELS:
		keys.append(k)
	var dropdown := OptionButton.new()
	dropdown.add_item("Not assigned - adds to the general pool")
	for k in keys:
		dropdown.add_item(Scouting.get_territory_label(k))
	var current_index: int = 0
	var found_index: int = keys.find(member.scout_region)
	if member.scout_region != "" and found_index >= 0:
		current_index = found_index + 1
	dropdown.select(current_index)
	dropdown.item_selected.connect(func(i: int):
		member.scout_region = "" if i == 0 else keys[i - 1]
		_build_screen()
	)
	row.add_child(dropdown)
	return row


## (Phase 115) A Scout's brief: the style to look for (StaffMember.scout_focus - FreeAgency._refill favours arrivals who work it).
func _build_focus_row(member: StaffMember) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(UITheme.label("Looking for", "Dim"))
	var dropdown := OptionButton.new()
	dropdown.add_item("The best talent, whatever the style")
	for style in MatchEngine.STYLES:
		dropdown.add_item("%s wrestlers" % String(FreeAgencyFilters.STYLE_LABELS.get(style, style.capitalize())))
	dropdown.select(MatchEngine.STYLES.find(member.scout_focus) + 1)
	dropdown.item_selected.connect(func(i: int):
		member.scout_focus = "" if i == 0 else MatchEngine.STYLES[i - 1]
		_build_screen()
	)
	row.add_child(dropdown)
	return row


func _open_negotiation(member: StaffMember, is_hiring: bool) -> void:
	var popup := ContractPopup.new()
	add_child(popup)
	popup.agreed.connect(_build_screen)
	popup.open_staff(member, is_hiring)


func _confirm_release(member: StaffMember) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.custom_minimum_size = Vector2(480, 0)
	popup.add_child(vbox)

	var impact: Dictionary = Contracts.get_staff_release_impact(member)
	vbox.add_child(UITheme.label("Release %s?" % member.staff_name, "H2"))
	var message := UITheme.label("They'll be paid %s in severance and the job will be vacant. They go back on the job market, remembering how you treated them." % UITheme.money(int(impact["severance"])))
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.custom_minimum_size = Vector2(440, 0)
	vbox.add_child(message)
	var level_color: Color = {"Low": UITheme.GREEN, "Moderate": UITheme.YELLOW, "High": UITheme.ORANGE}[impact["level"]]
	vbox.add_child(UITheme.badge("Reputation damage: %s" % impact["level"], level_color))
	var effects := UITheme.label("-  The rest of the crew lose morale.\n-  They may refuse to work for you again.", "Dim")
	vbox.add_child(effects)

	var confirm_button := Button.new()
	confirm_button.text = "Release"
	UITheme.make_danger(confirm_button)
	confirm_button.pressed.connect(func():
		Staff.release(member)
		UIManager.show_toast("%s released" % member.staff_name)
		popup.hide()
		GameState.selected_staff = null
		UIManager.go_back()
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
