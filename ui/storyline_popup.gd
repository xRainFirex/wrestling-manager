extends OverlayPanel
class_name StorylinePopup

## The "New Storyline" form: pick a kind, the wrestlers (or, for a Title Chase, the
## title and the challenger; for a Tag / Faction War, two groups; for a Triangle Feud, three contenders and an optional title - phase 62;
## for a Hostile Takeover / Invasion, the invading group and who defends - another group or the locker room's top stars; for an Internal
## Mutiny / Coup, the stable and the member challenging its leader - phase 67),
## and optionally rename it. Built in code like every
## popup. Each participant is a slot card that opens a WorkerPickerModal loaded with
## only the wrestlers who could fill it (see _get_eligible_candidates); a slot nobody
## can fill is disabled and says why. Slots are pre-filled with the most popular
## eligible wrestler, and re-checked whenever the kind, title or first slot changes.
##
## Usage:
##   var popup := StorylinePopup.new()
##   add_child(popup)
##   popup.created.connect(_build_screen)
##   popup.open()

## Emitted after a storyline has been started - the screen should rebuild.
signal created

var _kinds: Array[String] = []
var _titles: Array[Title] = []
## Cross-Promotional Invasion only (phase 56): the rivals the title drop-down lists instead of titles.
var _rival_names: Array[String] = []
var _title_caption: Label = null
## The wrestler in each participant slot (null = nobody yet / not needed). Three slots since phase 62 (a Triangle Feud).
var _picked: Array[Wrestler] = [null, null, null]
## (Phase 62) Tag / Faction War only: the groups the two drop-downs list (the title drop-down is the first group, _group_b_dropdown the second).
## (Phase 67) An Invasion uses both too (the invaders, then the defenders - _defender_names, which starts with Storylines.LOCKER_ROOM); a
## Mutiny only the first (the stables that can have one), with the challenger in slot 0.
var _group_names: Array[String] = []
var _defender_names: Array[String] = []
var _group_b_caption: Label = null
var _group_b_dropdown: OptionButton = null

var _kind_dropdown: OptionButton = null
var _blurb_label: Label = null
var _title_box: VBoxContainer = null
var _title_dropdown: OptionButton = null
var _slot_boxes: Array[VBoxContainer] = []
var _slot_labels: Array[Label] = []
var _slot_buttons: Array[Button] = []
var _slot_names: Array[Label] = []
var _slot_subs: Array[Label] = []
var _slot_badges: Array[HBoxContainer] = []
var _slot_actions: Array[Label] = []
var _name_edit: LineEdit = null
var _warning_label: Label = null


func open() -> void:
	for kind in Storylines.KINDS:
		_kinds.append(kind)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.custom_minimum_size = Vector2(560, 0)

	body.add_child(UITheme.label("New Storyline", "H2"))

	body.add_child(UITheme.label("Kind", "Dim"))
	_kind_dropdown = OptionButton.new()
	for kind in _kinds:
		_kind_dropdown.add_item(kind)
	_kind_dropdown.item_selected.connect(func(_i): _refresh_form())
	body.add_child(_kind_dropdown)

	# Three lines reserved for the description.
	_blurb_label = UITheme.label("", "Small")
	_blurb_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_blurb_label.custom_minimum_size = Vector2(540, 62)
	body.add_child(_blurb_label)

	# Title Chase only: which belt. Picked before the challenger, who depends on it. (A Cross-Promotional Invasion reuses it for the rival.)
	_title_box = VBoxContainer.new()
	_title_box.add_theme_constant_override("separation", 4)
	_title_caption = UITheme.label("Title to chase", "Dim")
	_title_box.add_child(_title_caption)
	_title_dropdown = OptionButton.new()
	_title_dropdown.item_selected.connect(func(_i): _on_picks_changed())
	_title_box.add_child(_title_dropdown)
	_group_b_caption = UITheme.label("Second group", "Dim")
	_title_box.add_child(_group_b_caption)
	_group_b_dropdown = OptionButton.new()
	_group_b_dropdown.item_selected.connect(func(_i): _on_picks_changed())
	_title_box.add_child(_group_b_dropdown)
	body.add_child(_title_box)

	for i in range(_picked.size()):
		body.add_child(_make_slot(i))

	body.add_child(UITheme.label("Name", "Dim"))
	_name_edit = LineEdit.new()
	body.add_child(_name_edit)

	_warning_label = UITheme.label(" ")
	_warning_label.add_theme_color_override("font_color", UITheme.RED)
	_warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_warning_label.custom_minimum_size = Vector2(540, 44)
	body.add_child(_warning_label)

	var start_button := Button.new()
	start_button.text = "Start Storyline"
	UITheme.make_primary(start_button)
	start_button.pressed.connect(_do_start)
	body.add_child(start_button)

	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(close)
	body.add_child(cancel_button)

	_refresh_form()
	present(body)


func _selected_kind() -> String:
	return _kinds[_kind_dropdown.get_selected()]


## The chosen title - or, for a Cross-Promotional Invasion, the chosen rival (Storylines.start takes it in the same argument).
## (Phase 62) A Triangle Feud's title drop-down starts with "no title - a personal prize"; a Faction War's lists the first group.
func _selected_title_name() -> String:
	if _selected_kind() == Storylines.CROSS_PROMO:
		var index: int = _title_dropdown.get_selected()
		return _rival_names[index] if index >= 0 and index < _rival_names.size() else ""
	# (Phase 86: a Co-Exist's drop-down is the same shape - "no title", then the tag titles.)
	if _selected_kind() == Storylines.TRIANGLE or _selected_kind() == Storylines.COEXIST:
		var prize: int = _title_dropdown.get_selected() - 1
		return _titles[prize].title_name if prize >= 0 and prize < _titles.size() else ""
	if _selected_kind() != "Title Chase" or _titles.is_empty() or _title_dropdown.get_selected() < 0:
		return ""
	return _titles[_title_dropdown.get_selected()].title_name


## (Phase 62) The two groups picked for a Faction War ("" for one not picked). (Phase 67) For an Invasion the second is the defenders
## (a group or Storylines.LOCKER_ROOM); for a Mutiny only the first (the stable) matters.
func _selected_groups() -> Array[String]:
	var first: int = _title_dropdown.get_selected()
	var second: int = _group_b_dropdown.get_selected()
	var first_name: String = _group_names[first] if first >= 0 and first < _group_names.size() else ""
	if _selected_kind() == Storylines.INVASION:
		return [first_name, _defender_names[second] if second >= 0 and second < _defender_names.size() else ""] as Array[String]
	return [first_name, _group_names[second] if second >= 0 and second < _group_names.size() else ""] as Array[String]


## How many wrestlers the player picks: a Title Chase's champion comes with the title; a Faction War's (or an Invasion's) come with the
## groups; a Mutiny's challenger is picked from the stable (phase 67).
func _slot_count(kind: String) -> int:
	# (Phase 86: a Mole's infiltrator likewise; a Corporate Mandate's people come with its two groups.)
	if kind == Storylines.MUTINY or kind == Storylines.MOLE:
		return 1
	if kind == Storylines.CORPORATE:
		return 0
	return 1 if kind == "Title Chase" else int(Storylines.KINDS[kind]["people"])


func _role(kind: String, slot_index: int) -> String:
	var roles: Array = Storylines.KINDS[kind]["roles"]
	return String(roles[slot_index]) if slot_index < roles.size() else "Wrestler"


# --- Eligibility -----------------------------------------------------------------------------------

## The roster members who could fill this slot, most popular first. Mirrors Storylines.check_can_start so
## the picker never offers someone the start would refuse:
## - everyone: fewer than Storylines.MAX_PER_WRESTLER active storylines, not walked out, not off TV being repackaged;
## - Who's Behind the Mask?: masked, and not already in a masked storyline;
## - Mask vs. Hair: slot 0 as above; slot 1 unmasked;
## - Title Chase: can hold the title (division), isn't its champion, isn't already chasing it;
## - Push: not already being pushed;
## - a second slot: not the first wrestler, willing to work with them, no storyline with them already.
func _get_eligible_candidates(kind: String, slot_index: int, title_name: String = "") -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	if slot_index >= _slot_count(kind):
		return found
	# (Phase 67) A Mutiny's challenger: any member of the chosen stable but its leader, with room for another storyline.
	if kind == Storylines.MUTINY:
		var stable: Faction = Factions.find_by_name(_selected_groups()[0])
		if stable == null:
			return found
		for member in stable.members:
			var w: Wrestler = GameState.get_wrestler_by_name(member)
			if w == null or member == stable.leader or not GameState.roster.has(w):
				continue
			if Storylines.get_for_wrestler(member).size() >= Storylines.MAX_PER_WRESTLER or WorkerPickerModal.is_walked_out(w):
				continue
			found.append(w)
		found.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
		return found
	# (Phase 86) A Mole's infiltrator: a face from outside the chosen stable, with room for another storyline.
	if kind == Storylines.MOLE:
		var target: Faction = Factions.find_by_name(_selected_groups()[0])
		if target == null:
			return found
		for w in GameState.roster:
			if w.disposition != "Face" or target.members.has(w.wrestler_name) or WorkerPickerModal.is_walked_out(w):
				continue
			if Storylines.get_for_wrestler(w.wrestler_name).size() >= Storylines.MAX_PER_WRESTLER:
				continue
			found.append(w)
		found.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
		return found
	var title: Title = null
	if kind == "Title Chase":
		title = _find_title(title_name)
		if title == null:
			return found
	var first: Wrestler = _picked[0] if slot_index == 1 else null
	if slot_index == 1 and first == null:
		return found
	# (Phase 62) A Triangle's third slot needs the first two, and must work with both.
	var earlier: Array[Wrestler] = []
	if slot_index == 2:
		if _picked[0] == null or _picked[1] == null:
			return found
		earlier = [_picked[0], _picked[1]]
	var today: int = GameState.get_total_days_elapsed()
	for w in GameState.roster:
		if Storylines.get_for_wrestler(w.wrestler_name).size() >= Storylines.MAX_PER_WRESTLER:
			continue
		if WorkerPickerModal.is_walked_out(w) or w.repackaged_until_day > today:
			continue
		if kind == Storylines.MYSTERY or (kind == Storylines.UNMASKING and slot_index == 0):
			if not w.masked or _in_story_of_kind(w, [Storylines.MYSTERY, Storylines.UNMASKING]):
				continue
		elif kind == Storylines.UNMASKING and slot_index == 1:
			if w.masked:
				continue
		elif kind == "Title Chase":
			if title.holder_names.has(w.wrestler_name) or not Divisions.can_hold(w, title) or _is_chasing(w, title_name):
				continue
		elif kind == "Push":
			if _in_story_of_kind(w, ["Push"]):
				continue
		elif kind == Storylines.CROSS_PROMO:
			if _in_story_of_kind(w, [Storylines.CROSS_PROMO]):
				continue
		elif kind == Storylines.REDEMPTION:
			if not Storylines.is_redemption_candidate(w) or _in_story_of_kind(w, Storylines.STREAK_KINDS):
				continue
		elif kind == Storylines.TRIANGLE and title_name != "":
			var prize: Title = _find_title(title_name)
			if prize != null and not Divisions.can_hold(w, prize):
				continue
		elif kind == Storylines.COEXIST:
			# (Phase 86) Forced partners have to be fit and on TV, and not a team already - and able to face each other at the end.
			if w.is_injured or Storylines.is_written_off(w) or (first != null and Storylines.are_tag_partners(first, w)):
				continue
			if first != null and Storylines.check_intergender_pair([first.wrestler_name, w.wrestler_name]) != "":
				continue
		elif kind == Storylines.MENTOR and first != null:
			# (Phase 86) The mentor has to be a veteran or above the protégé, who has to be younger or below them - and able to face them.
			if Storylines.check_mentor_pair(first, w) != "" or Storylines.check_intergender_pair([first.wrestler_name, w.wrestler_name]) != "":
				continue
		if first != null:
			if w == first:
				continue
			var pair: Array[String] = [first.wrestler_name, w.wrestler_name]
			# (A Triangle doesn't mind that two of them already feud with each other.)
			if Relationships.get_refusal(pair) != "" or (kind != Storylines.TRIANGLE and _share_story(first, w)):
				continue
		if not earlier.is_empty():
			if earlier.has(w) or Relationships.get_refusal([earlier[0].wrestler_name, earlier[1].wrestler_name, w.wrestler_name] as Array[String]) != "":
				continue
		found.append(w)
	found.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
	return found


func _in_story_of_kind(w: Wrestler, kinds: Array) -> bool:
	for story in Storylines.get_for_wrestler(w.wrestler_name):
		if kinds.has(story.kind):
			return true
	return false


func _share_story(a: Wrestler, b: Wrestler) -> bool:
	for story in Storylines.get_for_wrestler(a.wrestler_name):
		if story.participants.has(b.wrestler_name):
			return true
	return false


func _is_chasing(w: Wrestler, title_name: String) -> bool:
	for story in Storylines.get_for_wrestler(w.wrestler_name):
		if story.kind == "Title Chase" and story.title_name == title_name and story.participants[0] == w.wrestler_name:
			return true
	return false


func _find_title(title_name: String) -> Title:
	for title in _titles:
		if title.title_name == title_name:
			return title
	return null


## Why a slot has nobody to offer.
func _empty_prompt(kind: String, slot_index: int) -> String:
	if slot_index == 1 and _picked[0] == null:
		return "Choose the %s first" % _role(kind, 0).to_lower()
	if slot_index == 2 and (_picked[0] == null or _picked[1] == null):
		return "Choose the first two contenders first"
	if kind == Storylines.REDEMPTION:
		return "Nobody is back from a long injury or in a slump"
	if kind == Storylines.MUTINY:
		return "No member of the stable can challenge its leader" if _selected_groups()[0] != "" else "No stable has a leader and enough members"
	if kind == Storylines.MOLE:
		return "No face outside the stable is free to infiltrate it" if _selected_groups()[0] != "" else "No heel stable of %d or more to infiltrate" % Storylines.MOLE_MIN_STABLE
	if kind == Storylines.MENTOR and slot_index == 1:
		return "Nobody is a veteran or above %s on the card" % _picked[0].get_display_name()
	if kind == "Title Chase":
		if _titles.is_empty():
			return "No singles title has a champion"
		return "No eligible challengers for the %s" % _selected_title_name()
	if kind == Storylines.MYSTERY or (kind == Storylines.UNMASKING and slot_index == 0):
		return "No masked wrestlers available on roster"
	if kind == Storylines.UNMASKING:
		return "No unmasked wrestlers available to face %s" % _picked[0].get_display_name()
	if kind == "Push":
		return "Nobody available for a push"
	if slot_index == 1:
		return "Nobody available to work with %s" % _picked[0].get_display_name()
	return "No available wrestlers on roster"


## Keeps each slot's pick only while it is still eligible; otherwise pre-fills the most popular eligible wrestler (or nobody).
func _sync_picks() -> void:
	var kind: String = _selected_kind()
	var title_name: String = _selected_title_name()
	for i in range(_picked.size()):
		if i >= _slot_count(kind):
			_picked[i] = null
			continue
		var candidates: Array[Wrestler] = _get_eligible_candidates(kind, i, title_name)
		if not candidates.has(_picked[i]):
			_picked[i] = candidates[0] if not candidates.is_empty() else null


# --- Slots -----------------------------------------------------------------------------------------

func _make_slot(index: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var label := UITheme.label("", "Dim")
	box.add_child(label)

	var button := Button.new()
	button.custom_minimum_size = Vector2(540, 60)
	button.clip_contents = true
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", UITheme.box(UITheme.BG_CARD, UITheme.RADIUS_CONTROL, UITheme.BORDER, 1))
	button.add_theme_stylebox_override("hover", UITheme.box(UITheme.BG_CARD_ALT, UITheme.RADIUS_CONTROL, UITheme.GOLD, 1))
	button.add_theme_stylebox_override("pressed", UITheme.box(UITheme.BG_CARD_ALT, UITheme.RADIUS_CONTROL, UITheme.GOLD, 2))
	button.add_theme_stylebox_override("disabled", UITheme.box(UITheme.BG_APP, UITheme.RADIUS_CONTROL, UITheme.BORDER, 1))
	button.pressed.connect(_open_picker.bind(index))

	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 14
	line.offset_right = -14
	line.add_theme_constant_override("separation", 10)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_label := UITheme.label("", "H3")
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(name_label)
	var sub := UITheme.label("", "Small")
	sub.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(sub)
	line.add_child(names)
	var badges := HBoxContainer.new()
	badges.add_theme_constant_override("separation", 6)
	badges.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(badges)
	var action := UITheme.label("", "Small")
	action.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(action)
	_ignore_mouse(line)
	button.add_child(line)
	box.add_child(button)

	_slot_boxes.append(box)
	_slot_labels.append(label)
	_slot_buttons.append(button)
	_slot_names.append(name_label)
	_slot_subs.append(sub)
	_slot_badges.append(badges)
	_slot_actions.append(action)
	return box


func _update_slot(index: int) -> void:
	var kind: String = _selected_kind()
	var candidates: Array[Wrestler] = _get_eligible_candidates(kind, index, _selected_title_name())
	var w: Wrestler = _picked[index]
	var name_label: Label = _slot_names[index]
	var badges: HBoxContainer = _slot_badges[index]
	for child in badges.get_children():
		badges.remove_child(child)
		child.queue_free()
	_slot_buttons[index].disabled = candidates.is_empty()
	if candidates.is_empty():
		name_label.text = _empty_prompt(kind, index)
		name_label.add_theme_color_override("font_color", UITheme.ORANGE)
		_slot_subs[index].text = "Wrestlers in %d storylines, walked out or being repackaged can't be picked." % Storylines.MAX_PER_WRESTLER
		_slot_actions[index].text = ""
		return
	name_label.remove_theme_color_override("font_color")
	_slot_actions[index].text = "Change (%d)" % candidates.size() if w != null else "Choose"
	if w == null:
		name_label.text = "Choose %s..." % _role(kind, index).to_lower()
		_slot_subs[index].text = UITheme.plural(candidates.size(), "eligible wrestler")
		return
	name_label.text = w.get_display_name()
	var stories: int = Storylines.get_for_wrestler(w.wrestler_name).size()
	_slot_subs[index].text = "%s  -  %s  -  %d/%d storylines" % [w.get_active_gimmick(), w.get_weight_class(), stories, Storylines.MAX_PER_WRESTLER]
	badges.add_child(UITheme.badge(w.get_active_disposition(), UITheme.disposition_color(w.get_active_disposition())))
	if w.masked:
		badges.add_child(UITheme.badge("Masked", UITheme.GOLD_LIGHT))
	if w.is_injured:
		badges.add_child(UITheme.badge("Injured", UITheme.RED))
	_ignore_mouse(badges)


func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)


func _open_picker(slot_index: int) -> void:
	var kind: String = _selected_kind()
	var candidates: Array[Wrestler] = _get_eligible_candidates(kind, slot_index, _selected_title_name())
	if candidates.is_empty():
		return
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.worker_chosen.connect(_on_worker_chosen.bind(slot_index))
	picker.open(candidates, _picked[slot_index], "Choose %s" % _role(kind, slot_index), _picker_target(kind, slot_index))


## Who the slot's pick is made against, for the picker's warnings: the first wrestler, or a Title Chase's champion.
func _picker_target(kind: String, slot_index: int) -> Wrestler:
	if slot_index == 1 or slot_index == 2:
		return _picked[0]
	if kind == "Title Chase":
		var title: Title = _find_title(_selected_title_name())
		if title != null and not title.holder_names.is_empty():
			for w in GameState.roster:
				if w.wrestler_name == title.holder_names[0]:
					return w
	return null


func _on_worker_chosen(w: Wrestler, slot_index: int) -> void:
	_picked[slot_index] = w
	_on_picks_changed()


## A slot or the title changed: re-check the later slots, then redraw.
func _on_picks_changed() -> void:
	_sync_picks()
	for i in range(_slot_buttons.size()):
		_update_slot(i)
	_update_default_name()
	_warning_label.text = " "


# --- Form ------------------------------------------------------------------------------------------

## The kind changed: relabel the slots, refill the title list and re-check the picks.
func _refresh_form() -> void:
	var kind: String = _selected_kind()
	var info: Dictionary = Storylines.KINDS[kind]
	_blurb_label.text = info["blurb"]

	_titles = []
	_rival_names = []
	_group_names = []
	_defender_names = []
	_title_dropdown.clear()
	_title_dropdown.disabled = false
	_group_b_dropdown.clear()
	# (Phase 86) A Corporate Mandate picks two groups like a war; a Mole its target stable like a mutiny; a Co-Exist an optional tag title.
	var war: bool = kind == Storylines.FACTION_WAR or kind == Storylines.CORPORATE
	var invasion: bool = kind == Storylines.INVASION
	var mutiny: bool = kind == Storylines.MUTINY
	var mole: bool = kind == Storylines.MOLE
	_group_b_caption.visible = war or invasion
	_group_b_dropdown.visible = war or invasion
	_group_b_caption.text = "Defending the promotion" if invasion else ("The rebels (a face group)" if kind == Storylines.CORPORATE else "Second group")
	_title_box.visible = kind == "Title Chase" or kind == Storylines.CROSS_PROMO or kind == Storylines.TRIANGLE or kind == Storylines.COEXIST or war or invasion or mutiny or mole
	_title_caption.text = {Storylines.CROSS_PROMO: "Promotion to go to war with", Storylines.TRIANGLE: "What they're fighting over", Storylines.FACTION_WAR: "First group",
		Storylines.INVASION: "The invading group", Storylines.MUTINY: "The stable", Storylines.MOLE: "The target stable (heel, %d+ members)" % Storylines.MOLE_MIN_STABLE,
		Storylines.CORPORATE: "The authority (a heel group)", Storylines.COEXIST: "Tag title they hold or chase"}.get(kind, "Title to chase")
	if mole:
		for faction in Storylines.get_mole_targets():
			_group_names.append(faction.faction_name)
			_title_dropdown.add_item("%s  (%s)" % [faction.faction_name, UITheme.plural(faction.members.size(), "member")])
		if _group_names.is_empty():
			_title_dropdown.add_item("No heel stable of %d or more" % Storylines.MOLE_MIN_STABLE)
			_title_dropdown.disabled = true
		else:
			_title_dropdown.select(0)
	elif kind == Storylines.COEXIST:
		_title_dropdown.add_item("No title - just forced to team")
		for title in GameState.titles:
			if title.is_active and title.is_team_title():
				_titles.append(title)
				_title_dropdown.add_item("%s  (%s)" % [title.title_name, title.get_holder_display() if not title.is_vacant else "vacant"])
		_title_dropdown.select(0)
	elif invasion:
		# (Phase 67) Any group can invade; the promotion is defended by your top stars or by another group.
		_defender_names.append(Storylines.LOCKER_ROOM)
		_group_b_dropdown.add_item("%s (your top stars)" % Storylines.LOCKER_ROOM)
		for faction in GameState.factions:
			_group_names.append(faction.faction_name)
			_defender_names.append(faction.faction_name)
			var label: String = "%s  (%s, %s)" % [faction.faction_name, faction.kind, UITheme.plural(faction.members.size(), "member")]
			_title_dropdown.add_item(label)
			_group_b_dropdown.add_item(label)
		_group_b_dropdown.select(0)
		if _group_names.is_empty():
			_title_dropdown.add_item("No tag teams or stables to invade with")
			_title_dropdown.disabled = true
		else:
			_title_dropdown.select(0)
	elif mutiny:
		# (Phase 67) Only a stable with a leader and at least three members can have a mutiny.
		for faction in GameState.factions:
			if faction.kind == "Stable" and faction.leader != "" and faction.members.size() >= 3:
				_group_names.append(faction.faction_name)
				_title_dropdown.add_item("%s  (led by %s, %s)" % [faction.faction_name, faction.leader, UITheme.plural(faction.members.size(), "member")])
		if _group_names.is_empty():
			_title_dropdown.add_item("No stable with a leader and three or more members")
			_title_dropdown.disabled = true
		else:
			_title_dropdown.select(0)
	elif war:
		# (Phase 62) the two groups: every tag team, trio and stable, the second defaulting to a different one.
		for faction in GameState.factions:
			_group_names.append(faction.faction_name)
			var label: String = "%s  (%s, %s)" % [faction.faction_name, faction.kind, UITheme.plural(faction.members.size(), "member")]
			_title_dropdown.add_item(label)
			_group_b_dropdown.add_item(label)
		if _group_names.size() < 2:
			_title_dropdown.disabled = true
			_group_b_dropdown.disabled = true
		else:
			_title_dropdown.select(0)
			_group_b_dropdown.select(1)
	elif kind == Storylines.TRIANGLE:
		_title_dropdown.add_item("No title - a personal prize")
		for title in GameState.titles:
			if title.is_active and not title.is_team_title():
				_titles.append(title)
				_title_dropdown.add_item("%s  (%s)" % [title.title_name, title.get_holder_display() if not title.is_vacant else "vacant"])
		_title_dropdown.select(0)
	elif kind == Storylines.CROSS_PROMO:
		for rival in Rivals.get_active():
			_rival_names.append(rival.rival_name)
			_title_dropdown.add_item("%s  (%s)" % [rival.rival_name, rival.tier])
		if _rival_names.is_empty():
			_title_dropdown.add_item("No rival promotions")
			_title_dropdown.disabled = true
		else:
			_title_dropdown.select(0)
	elif kind == "Title Chase":
		for title in GameState.titles:
			if title.is_active and not title.is_vacant and not title.is_team_title():
				_titles.append(title)
				_title_dropdown.add_item("%s  (held by %s)" % [title.title_name, title.get_holder_display()])
		if _titles.is_empty():
			_title_dropdown.add_item("No singles title has a champion")
			_title_dropdown.disabled = true
		else:
			_title_dropdown.select(0)

	var count: int = _slot_count(kind)
	for i in range(_slot_boxes.size()):
		_slot_boxes[i].visible = i < count
		_slot_labels[i].text = _role(kind, i)
	_on_picks_changed()
	refit()


## The chosen people and title, as Storylines wants them. Empty participants
## if the form isn't complete.
func _current_choice() -> Dictionary:
	var kind: String = _selected_kind()
	var first: Wrestler = _picked[0]
	var participants: Array[String] = []
	var title_name: String = ""
	# (Phase 62) A Faction War is started from the two groups' names (Storylines.start expands them into their members).
	if kind == Storylines.FACTION_WAR or kind == Storylines.INVASION or kind == Storylines.CORPORATE:
		var groups: Array[String] = _selected_groups()
		return {"participants": groups if not groups.has("") else ([] as Array[String]), "title_name": ""}
	# (Phase 67) A Mutiny: the stable, then the challenger. (Phase 86: a Mole the stable, then the infiltrator.)
	if kind == Storylines.MUTINY or kind == Storylines.MOLE:
		var stable: String = _selected_groups()[0]
		if stable == "" or first == null:
			return {"participants": [] as Array[String], "title_name": ""}
		return {"participants": [stable, first.wrestler_name] as Array[String], "title_name": ""}
	if first == null:
		return {"participants": participants, "title_name": title_name}
	participants.append(first.wrestler_name)
	if kind == Storylines.COEXIST:
		title_name = _selected_title_name()
	if kind == Storylines.TRIANGLE:
		title_name = _selected_title_name()
		for i in range(1, 3):
			if _picked[i] != null:
				participants.append(_picked[i].wrestler_name)
		return {"participants": participants, "title_name": title_name}
	if kind == "Title Chase":
		var title: Title = _find_title(_selected_title_name())
		if title != null:
			title_name = title.title_name
			participants.append(title.holder_names[0] if not title.holder_names.is_empty() else "")
	elif kind == Storylines.CROSS_PROMO:
		title_name = _selected_title_name()
	elif _slot_count(kind) > 1:
		# (Phase 76: a Love Triangle has three slots.)
		for i in range(1, _slot_count(kind)):
			if _picked[i] != null:
				participants.append(_picked[i].wrestler_name)
	return {"participants": participants, "title_name": title_name}


func _update_default_name() -> void:
	var choice: Dictionary = _current_choice()
	var participants: Array[String] = choice["participants"]
	var kind: String = _selected_kind()
	var wanted: int = 2 if Storylines.GROUP_KINDS.has(kind) else int(Storylines.KINDS[kind]["people"])
	if participants.size() == wanted and not participants.has("") and not ((kind == Storylines.FACTION_WAR or kind == Storylines.CORPORATE) and participants[0] == participants[1]):
		_name_edit.text = Storylines.default_name(kind, participants, choice["title_name"])
	else:
		_name_edit.text = ""


func _do_start() -> void:
	var kind: String = _selected_kind()
	var choice: Dictionary = _current_choice()
	var participants: Array[String] = choice["participants"]
	var error: String = Storylines.check_can_start(kind, participants, choice["title_name"])
	if error != "":
		_warning_label.text = error
		return
	var story: Storyline = Storylines.start(kind, participants, choice["title_name"], _name_edit.text)
	UIManager.show_toast("Storyline started: %s" % story.storyline_name)
	created.emit()
	close()
