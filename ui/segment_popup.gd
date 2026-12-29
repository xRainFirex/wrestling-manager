extends OverlayPanel
class_name SegmentPopup

## Books a segment (a promo, interview, confrontation or ambush) on a show's card. It is either part of a running
## storyline (where it builds heat) or STANDALONE, with no storyline behind it: you pick who is in it and it fills
## airtime and puts someone over, but builds nothing. Built in code like every popup, but an OVERLAY (see OverlayPanel: it stays when the window loses focus).
## `open(show, existing)` with a booked segment EDITS it (the segment keeps its place on the card).
## Who is in it (and who a promo is aimed at) are worker SLOTS, as in StorylinePopup: a card that opens a WorkerPickerModal. The Interviewer
## slot opens a short list of your employed Interviewers (they are staff, not wrestlers, so the worker picker can't show them).
##
## (Phase 91) PAGE MODE (`page_mode`, hosted by SegmentBuilderScreen - the event page opens it with UIManager.open_segment_builder), laid
## out like the Match Builder page (_present_page): the storyline, segment type and length along the top; the people slots, the aim and the
## Interviewer; a card on the storyline (its stage, heat and what this segment does for it) beside HOW IT WILL LAND (Storylines.
## forecast_segment - the expected stars and the night's range, each person's skill at this kind of segment, face-vs-heel chemistry, staff
## help); the warning (checked live) and the buttons at the foot. On the right, the Match Builder's profile panel and roster selector: a
## wrestler slot is filled by clicking it (it becomes the roster's target) and then a name, or by dragging a name onto it - no worker picker
## pop-ups. Add to Card emits `built(segment)` instead of changing the card; the event page puts it there (_take_built_segment).
##
## Usage:
##   var popup := SegmentPopup.new()
##   add_child(popup)
##   popup.added.connect(_build_profile)
##   popup.open(show)                  # a new segment
##   popup.open(show, existing_segment) # edit one

## Emitted after a segment has been added to the show - the screen should rebuild.
signal added
## (Phase 91, page mode) The segment is ready: the page hands it to the event page, which puts it on the card.
signal built(segment: Dictionary)

## The kinds a standalone segment can be (there is no Turn: that belongs to a Betrayal storyline).
const STANDALONE_KINDS: Array[String] = ["Promo", "Interview", "Confrontation", "Ambush"]
const STANDALONE_HINTS: Dictionary = {
	"Promo": "One wrestler cuts a promo. Mic skills and charisma matter most.",
	"Interview": "A backstage interview. Composure counts as well as mic skills.",
	"Confrontation": "Two wrestlers come face to face. Face vs heel makes for the best confrontations.",
	"Ambush": "A sneak attack. Aggression and star power sell it.",
}
## (Phase 91) A person's skill at the segment (0-100, Storylines.forecast_segment's "skills") at or above which they're a natural, and under
## which they'll struggle.
const NATURAL_SKILL: float = 72.0
const STRUGGLE_SKILL: float = 45.0
## (Page mode) The width of the "What is it for?" drop-down, with what that aim does beside it.
const AIM_DROPDOWN_WIDTH: float = 420.0

var _show: Show = null
var _stories: Array[Storyline] = []
var _kinds: Array[String] = []
var _pool: Array[Wrestler] = []       # who a standalone segment can use (everyone not being repackaged)

var _story_dropdown: OptionButton = null
var _kind_dropdown: OptionButton = null
var _lead_label: Label = null
var _lead_slot: Dictionary = {}        # the speaker's slot (see _make_slot)
var _second_label: Label = null
var _second_slot: Dictionary = {}      # the other wrestler in a standalone confrontation or ambush
var _lead: Wrestler = null
var _second: Wrestler = null
var _minutes_spin: SpinBox = null
var _length_row: HBoxContainer = null
var _intent_label: Label = null
var _intent_dropdown: OptionButton = null
var _intent_hint: Label = null
var _target_label: Label = null
var _target_slot: Dictionary = {}      # who an aim that needs a wrestler is pointed at
var _target_worker: Wrestler = null
var _target_match_dropdown: OptionButton = null  # (Build Upcoming Match) which upcoming match - a match, not a worker, so it stays a drop-down
var _target_names: Array[String] = []          # the opponent of each match in the match drop-down
var _target_matches: Array[Dictionary] = []    # (Build Upcoming Match) the matches listed, see Storylines.get_buildable_matches
var _interviewer_label: Label = null
var _interviewer_slot: Dictionary = {}
var _interviewer: StaffMember = null
var _interviewers: Array[StaffMember] = []
var _hint_label: Label = null
var _warning_label: Label = null
var _add_button: Button = null
var _cancel_button: Button = null
var _editing: Dictionary = {}          # the booked segment being edited ({} = a new one)
## Set before open() when filling a template slot: the kind the slot is for (a Promo slot starts on Promo).
var preferred_kind: String = ""

## (Phase 91) Page mode - see the header.
var page_mode: bool = false
var _roster_selector: RosterSelectorPanel = null
var _preview: WrestlerPreviewPanel = null
var _active_target: String = ""        # the slot the roster fills: "lead", "second", "target" or "" (nothing to pick)
var _story_body: VBoxContainer = null  # the storyline card's contents (rebuilt)
var _forecast_body: VBoxContainer = null   # How It Will Land's contents (rebuilt)
var _drop_marks: Array[Control] = []
var _aim_caption: Label = null         # "The aim" - shown only for a talking segment
var _building: bool = true             # true while the form is being put together (no page refreshes yet)


func open(target_show: Show, existing: Dictionary = {}) -> void:
	_show = target_show
	_editing = existing
	_stories = Storylines.get_active()
	for w in GameState.roster:
		# (Phase 99) Nor anyone still waiting for a work visa.
		if not Alignment.is_repackaging(w) and not Resistance.is_walked_out(w) and not Discipline.is_suspended(w) and not TalentMarket.is_awaiting_visa(w):
			_pool.append(w)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(520, 0)

	body.add_child(UITheme.label("Edit Segment" if not existing.is_empty() else "Add a Segment", "H2"))
	_build_form(body)
	if not existing.is_empty():
		_load_existing(existing)
		_add_button.text = "Save Changes"
	elif preferred_kind != "" and _kinds.has(preferred_kind):
		_kind_dropdown.select(_kinds.find(preferred_kind))
		_refresh_people()
	_building = false
	if page_mode:
		_present_page(body)
	else:
		present(body)


## Fills the form from a booked segment (edit mode).
func _load_existing(segment: Dictionary) -> void:
	var story_index: int = 0
	for i in range(_stories.size()):
		if _stories[i].storyline_name == String(segment["storyline"]):
			story_index = i + 1
	_story_dropdown.select(story_index)
	_refresh_kinds()
	var kind_index: int = _kinds.find(String(segment["kind"]))
	if kind_index >= 0:
		_kind_dropdown.select(kind_index)
	_refresh_people()
	var people: Array = segment["wrestlers"]
	var kind: String = _kinds[_kind_dropdown.get_selected()]
	if story_index == 0:
		if not people.is_empty() and GameState.get_wrestler_by_name(String(people[0])) != null:
			_lead = GameState.get_wrestler_by_name(String(people[0]))
		if people.size() > 1 and GameState.get_wrestler_by_name(String(people[1])) != null:
			_second = GameState.get_wrestler_by_name(String(people[1]))
	elif not people.is_empty() and int(Storylines.SEGMENT_KINDS[kind]["people"]) == 1:
		var story: Storyline = _stories[story_index - 1]
		if story.participants.has(people[0]) and GameState.get_wrestler_by_name(String(people[0])) != null:
			_lead = GameState.get_wrestler_by_name(String(people[0]))
	_update_people_slots()
	# What it is for, who it is aimed at and who runs it.
	_intent_dropdown.select(maxi(Storylines.INTENT_NAMES.find(String(segment.get("intent", ""))) + 1, 0))
	_refresh_intent()
	var target: String = String(segment.get("target", ""))
	if target != "":
		if _target_slot["button"].visible:
			if GameState.get_wrestler_by_name(target) != null:
				_target_worker = GameState.get_wrestler_by_name(target)
				_update_target_slot()
		else:
			for i in range(_target_names.size()):
				var same_show: bool = _target_matches[i]["show"].show_name == String(segment.get("target_show", ""))
				if _target_names[i] == target and same_show:
					_target_match_dropdown.select(i)
	for member in _interviewers:
		if member.staff_name == String(segment.get("interviewer", "")):
			_interviewer = member
	_update_interviewer_slot()
	_minutes_spin.value = Shows.get_segment_minutes(segment)


func _build_form(body: VBoxContainer) -> void:
	body.add_child(UITheme.label("Storyline", "Dim"))
	_story_dropdown = OptionButton.new()
	_story_dropdown.add_item("Standalone - no storyline")
	for story in _stories:
		_story_dropdown.add_item("%s  (%s)" % [story.storyline_name, Storylines.get_stage(story)["name"]])
	_story_dropdown.item_selected.connect(func(_i): _refresh_kinds())
	body.add_child(_story_dropdown)

	body.add_child(UITheme.label("Segment", "Dim"))
	_kind_dropdown = OptionButton.new()
	_kind_dropdown.item_selected.connect(func(_i): _refresh_people())
	body.add_child(_kind_dropdown)

	_lead_label = UITheme.label("Who", "Dim")
	body.add_child(_lead_label)
	_lead_slot = _make_slot("lead", _open_lead_picker)
	body.add_child(_lead_slot["button"])
	_second_label = UITheme.label("Against", "Dim")
	body.add_child(_second_label)
	_second_slot = _make_slot("second", _open_second_picker)
	body.add_child(_second_slot["button"])

	# A promo or an interview can have an AIM (see Storylines.INTENTS), and an interview is run by one of your Interviewers.
	_intent_label = UITheme.label("What is it for?", "Dim")
	body.add_child(_intent_label)
	_intent_dropdown = OptionButton.new()
	_intent_dropdown.add_item(Storylines.INTENT_NONE)
	for intent_name in Storylines.INTENT_NAMES:
		_intent_dropdown.add_item(intent_name)
	_intent_dropdown.item_selected.connect(func(_i): _refresh_intent())
	body.add_child(_intent_dropdown)
	_target_label = UITheme.label("Aimed at", "Dim")
	body.add_child(_target_label)
	_target_slot = _make_slot("target", _open_target_picker)
	body.add_child(_target_slot["button"])
	_target_match_dropdown = OptionButton.new()
	_target_match_dropdown.item_selected.connect(func(_i): _refresh_page())
	body.add_child(_target_match_dropdown)
	_intent_hint = UITheme.label("", "Small")
	_intent_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	_intent_hint.custom_minimum_size = Vector2(440, 0)
	body.add_child(_intent_hint)
	_interviewer_label = UITheme.label("Interviewer", "Dim")
	body.add_child(_interviewer_label)
	_interviewer_slot = _make_slot("interviewer", _open_interviewer_picker)
	_interviewers = Staff.get_members("Interviewer")
	_interviewer = _interviewers[0] if not _interviewers.is_empty() else null
	_update_interviewer_slot()
	body.add_child(_interviewer_slot["button"])

	_length_row = HBoxContainer.new()
	_length_row.add_theme_constant_override("separation", 12)
	_length_row.add_child(UITheme.label("Length", "Dim"))
	_minutes_spin = SpinBox.new()
	_minutes_spin.min_value = Shows.MIN_MINUTES
	_minutes_spin.max_value = Shows.MAX_MINUTES
	_minutes_spin.suffix = "min"
	_length_row.add_child(_minutes_spin)
	body.add_child(_length_row)

	# Three lines are reserved for the hint so the popup never has to resize.
	_hint_label = UITheme.label("", "Small")
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_hint_label.custom_minimum_size = Vector2(440, 62)
	body.add_child(_hint_label)

	_warning_label = UITheme.label(" ")
	_warning_label.add_theme_color_override("font_color", UITheme.RED)
	_warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_warning_label.custom_minimum_size = Vector2(440, 44)
	body.add_child(_warning_label)

	_add_button = Button.new()
	_add_button.text = "Add to Card"
	UITheme.make_primary(_add_button)
	_add_button.pressed.connect(_do_add)
	body.add_child(_add_button)

	_cancel_button = Button.new()
	_cancel_button.text = "Cancel"
	_cancel_button.pressed.connect(close)
	body.add_child(_cancel_button)

	_refresh_kinds()


## The selected storyline, or null for a standalone segment.
func _selected_story() -> Storyline:
	var index: int = _story_dropdown.get_selected()
	return _stories[index - 1] if index > 0 else null


func _selected_kind() -> String:
	var index: int = _kind_dropdown.get_selected()
	return _kinds[index] if index >= 0 and index < _kinds.size() else ""


## The story changed: list the segment kinds that suit it.
func _refresh_kinds() -> void:
	var story: Storyline = _selected_story()
	_kinds = STANDALONE_KINDS.duplicate() if story == null else Storylines.get_available_segment_kinds(story)
	_kind_dropdown.clear()
	for kind in _kinds:
		_kind_dropdown.add_item(kind)
	_kind_dropdown.select(0)
	_refresh_people()


## The kind changed: pick who is in it, and update the hint.
func _refresh_people() -> void:
	var story: Storyline = _selected_story()
	var kind: String = _selected_kind()
	var one_person: bool = kind in ["Promo", "Interview"]

	if story == null:
		_lead_label.text = "Who" if one_person else "Between"
		# Sensible defaults: two different people, healthy and on the show's brand where possible.
		var picks: Array[int] = _default_picks()
		_lead = _pool[picks[0]] if not _pool.is_empty() else null
		_second = _pool[picks[1]] if not _pool.is_empty() else null
		_second_label.visible = not one_person
		_second_slot["button"].visible = not one_person
		_hint_label.text = "%s\nA standalone segment builds no storyline heat, but it fills the show and puts the wrestler over." % STANDALONE_HINTS[kind]
	else:
		_lead_label.text = "Who"
		_second_label.visible = false
		_second_slot["button"].visible = false
		# The first participant speaks (in a segment for the whole storyline, they are just who the aim is taken from).
		_lead = GameState.get_wrestler_by_name(String(story.participants[0])) if not story.participants.is_empty() else null
		_second = null
		var info: Dictionary = Storylines.SEGMENT_KINDS[kind]
		var stage: Dictionary = Storylines.get_stage(story)
		_hint_label.text = "%s\n%s stage: %s" % [info["blurb"], stage["name"], stage["hint"]]
	_update_people_slots()
	_minutes_spin.value = Shows.default_segment_minutes(kind)
	_warning_label.text = " "
	_refresh_intent()
	_set_default_target()


## Who the segment's speaker is (a real name), or "".
func _speaker_name() -> String:
	var story: Storyline = _selected_story()
	if story != null and (_lead == null or not story.participants.has(_lead.wrestler_name)):
		return String(story.participants[0]) if not story.participants.is_empty() else ""
	return _lead.wrestler_name if _lead != null else ""


# --- Worker slots ------------------------------------------------------------------------------------

## A worker slot in the StorylinePopup style: a card-like button showing who fills it (name, a line under it, badges and
## a "Change" prompt) that opens a picker when clicked - or, on the page (phase 91), makes it the roster's target (`key`). Returns its
## parts, for _fill_slot.
func _make_slot(key: String, on_pressed: Callable) -> Dictionary:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 56)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_contents = true
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", UITheme.box(UITheme.BG_CARD, UITheme.RADIUS_CONTROL, UITheme.BORDER, 1))
	button.add_theme_stylebox_override("hover", UITheme.box(UITheme.BG_CARD_ALT, UITheme.RADIUS_CONTROL, UITheme.GOLD, 1))
	button.add_theme_stylebox_override("pressed", UITheme.box(UITheme.BG_CARD_ALT, UITheme.RADIUS_CONTROL, UITheme.GOLD, 2))
	button.add_theme_stylebox_override("disabled", UITheme.box(UITheme.BG_APP, UITheme.RADIUS_CONTROL, UITheme.BORDER, 1))
	button.pressed.connect(_on_slot_pressed.bind(key, on_pressed))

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
	return {"button": button, "name": name_label, "sub": sub, "badges": badges, "action": action, "key": key}


## A slot was clicked: its picker (the overlay, and the Interviewer - staff - on the page), or the roster's new target (a wrestler slot on
## the page).
func _on_slot_pressed(key: String, on_pressed: Callable) -> void:
	if page_mode and key != "interviewer":
		_set_active_target(key)
		return
	on_pressed.call()


## Redraws a slot. With a wrestler it also shows their alignment, whether they are hurt and (on a branded show) a guest's brand.
func _fill_slot(slot: Dictionary, title: String, subtitle: String, action: String, enabled: bool, w: Wrestler = null) -> void:
	var badges: HBoxContainer = slot["badges"]
	for child in badges.get_children():
		badges.remove_child(child)
		child.queue_free()
	if w != null:
		badges.add_child(UITheme.badge(w.get_active_disposition(), UITheme.disposition_color(w.get_active_disposition())))
		if w.is_injured:
			badges.add_child(UITheme.badge("Injured", UITheme.RED))
		if not Brands.belongs_on(w, _show):
			badges.add_child(UITheme.badge(w.brand, UITheme.TEAL))
		_ignore_mouse(badges)
	(slot["name"] as Label).text = title
	(slot["sub"] as Label).text = subtitle
	# (On the page a wrestler slot is filled from the roster: a short prompt, so the name keeps its room - the active slot's says it is
	# being filled, see _refresh_page.)
	if page_mode and String(slot.get("key", "")) != "interviewer" and action != "":
		action = "Click to change"
	(slot["action"] as Label).text = action
	(slot["button"] as Button).disabled = not enabled


## A wrestler slot: who fills it, or a prompt when nobody does (and "Nobody available" when there is nobody to pick).
func _show_worker_slot(slot: Dictionary, w: Wrestler, candidates: int, prompt: String) -> void:
	if w == null:
		if candidates == 0:
			_fill_slot(slot, "Nobody available", "", "", false)
		else:
			_fill_slot(slot, prompt, UITheme.plural(candidates, "eligible wrestler"), "Choose", true)
		return
	_fill_slot(slot, w.get_display_name(), "%s  -  %s" % [w.get_active_gimmick(), w.get_weight_class()], "Change (%d)" % candidates, candidates > 0, w)


func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)


## Redraws the speaker and "Against" slots. A storyline segment the whole storyline takes part in has nobody to pick.
func _update_people_slots() -> void:
	var story: Storyline = _selected_story()
	var kind: String = _selected_kind()
	if story != null and int(Storylines.SEGMENT_KINDS[kind]["people"]) != 1:
		_fill_slot(_lead_slot, story.get_participants_text(), "Everyone in the storyline takes part.", "", false)
	else:
		_show_worker_slot(_lead_slot, _lead, _lead_candidates().size(), "Choose who...")
		# (Phase 67) A Group Promo: whoever leads it brings their whole side of the stable storyline with them.
		if story != null and _lead != null and bool(Storylines.SEGMENT_KINDS[kind].get("group", false)):
			var side: Array[String] = Storylines.get_segment_people(story, kind, _lead.wrestler_name)
			(_lead_slot["sub"] as Label).text = "Leads %s: %s" % [Storylines.get_war_group(story, _lead.wrestler_name), MatchTypes.join_names(side)]
	if story == null:
		_show_worker_slot(_second_slot, _second, _second_candidates().size(), "Choose who they face...")
	_refresh_page()


func _update_target_slot() -> void:
	_show_worker_slot(_target_slot, _target_worker, _target_candidates().size(), "Choose who it is aimed at...")
	_refresh_page()


func _update_interviewer_slot() -> void:
	if _interviewers.is_empty():
		_fill_slot(_interviewer_slot, "None employed", "Hire an Interviewer in Staff.", "", false)
	elif _interviewer == null:
		_fill_slot(_interviewer_slot, "Choose an interviewer...", UITheme.plural(_interviewers.size(), "Interviewer"), "Choose", true)
	else:
		_fill_slot(_interviewer_slot, _interviewer.staff_name, "Interviewer  -  %s" % MatchEngine.format_star_rating(_interviewer.ability / 20.0, false), "Change (%d)" % _interviewers.size(), true)
	_refresh_page()


## Who can speak: anyone in the pool for a standalone segment, the storyline's own wrestlers otherwise.
func _lead_candidates() -> Array[Wrestler]:
	var story: Storyline = _selected_story()
	if story == null:
		return _pool.duplicate()
	var candidates: Array[Wrestler] = []
	for participant in story.participants:
		var w: Wrestler = GameState.get_wrestler_by_name(String(participant))
		if w != null:
			candidates.append(w)
	return candidates


## Who a standalone confrontation or ambush can be against: the pool, less the first wrestler.
func _second_candidates() -> Array[Wrestler]:
	var candidates: Array[Wrestler] = []
	for w in _pool:
		if w != _lead:
			candidates.append(w)
	return candidates


## Who an aim can be pointed at: the pool, less the speaker.
func _target_candidates() -> Array[Wrestler]:
	var speaker: String = _speaker_name()
	var candidates: Array[Wrestler] = []
	for w in _pool:
		if w.wrestler_name != speaker:
			candidates.append(w)
	return candidates


func _open_worker_picker(candidates: Array[Wrestler], current: Wrestler, title: String, against: Wrestler, on_chosen: Callable) -> void:
	if candidates.is_empty():
		return
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.guest_show = _show
	picker.worker_chosen.connect(on_chosen)
	picker.open(candidates, current, title, against)


func _open_lead_picker() -> void:
	var kind: String = _selected_kind()
	var against: Wrestler = _second if _selected_story() == null and kind not in ["Promo", "Interview"] else null
	_open_worker_picker(_lead_candidates(), _lead, "Select Speaker" if Storylines.TALKING_KINDS.has(kind) else "Select Wrestler", against, _on_lead_chosen)


func _open_second_picker() -> void:
	_open_worker_picker(_second_candidates(), _second, "Select Opponent", _lead, _on_second_chosen)


func _open_target_picker() -> void:
	_open_worker_picker(_target_candidates(), _target_worker, "Select Target", GameState.get_wrestler_by_name(_speaker_name()), _on_target_chosen)


func _on_lead_chosen(w: Wrestler) -> void:
	# Picking the other wrestler as the lead swaps the two, rather than leaving both slots on one person.
	if w == _second:
		_second = _lead
	_lead = w
	_update_people_slots()
	_warning_label.text = " "
	_refresh_intent()


func _on_second_chosen(w: Wrestler) -> void:
	# (Phase 91) ...and the other way round (a roster click or a drop can name the lead).
	if w == _lead:
		_lead = _second
	_second = w
	_update_people_slots()
	_warning_label.text = " "


func _on_target_chosen(w: Wrestler) -> void:
	_target_worker = w
	_update_target_slot()


## A short modal list of the employed Interviewers (staff, so not something the WorkerPickerModal can show).
func _open_interviewer_picker() -> void:
	if _interviewers.is_empty():
		return
	var chooser := OverlayPanel.new()
	add_child(chooser)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.custom_minimum_size = Vector2(420, 0)
	body.add_child(UITheme.label("Select Interviewer", "H2"))
	for member in _interviewers:
		var row := Button.new()
		row.text = "%s  (%s)" % [member.staff_name, MatchEngine.format_star_rating(member.ability / 20.0, false)]
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size = Vector2(0, 44)
		if member == _interviewer:
			UITheme.make_primary(row)
		row.pressed.connect(func():
			_interviewer = member
			_update_interviewer_slot()
			chooser.close()
		)
		body.add_child(row)
	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(chooser.close)
	body.add_child(cancel_button)
	chooser.present(body)


## The chosen intent ("" for none).
func _selected_intent() -> String:
	var index: int = _intent_dropdown.get_selected()
	return Storylines.INTENT_NAMES[index - 1] if index > 0 else ""


## A promo or an interview can have an aim and (an interview) an Interviewer: show only what the current choices need, and list who or what the aim can be pointed at.
func _refresh_intent() -> void:
	_refresh_intent_widgets()
	refit()
	# (Phase 91) The aim's target may have come or gone.
	if page_mode and not _building and _active_target == "target" and not _target_slot["button"].visible:
		_set_default_target()
	_refresh_page()


func _refresh_intent_widgets() -> void:
	if _intent_dropdown == null or _kind_dropdown.get_selected() < 0:
		return
	var kind: String = _selected_kind()
	var talking: bool = Storylines.TALKING_KINDS.has(kind)
	var intent: String = _selected_intent() if talking else ""
	var needs: String = String(Storylines.INTENTS[intent]["needs"]) if intent != "" else ""
	_intent_label.visible = talking
	_intent_dropdown.visible = talking
	_intent_hint.visible = talking
	_intent_hint.text = String(Storylines.INTENTS[intent]["blurb"]) if intent != "" else "No aim: it just fills the show and puts the wrestler over a little."
	_interviewer_label.visible = kind == "Interview"
	_interviewer_slot["button"].visible = kind == "Interview"
	_target_label.visible = needs != ""
	_target_slot["button"].visible = needs == "wrestler"
	_target_match_dropdown.visible = needs != "" and needs != "wrestler"
	_target_match_dropdown.clear()
	_target_names = []
	_target_matches = []
	if needs == "":
		return
	_target_label.text = String(Storylines.INTENTS[intent]["target_label"])
	if needs == "wrestler":
		# Keep the target if it still fits (it can't be the speaker); otherwise start on the first candidate.
		var candidates: Array[Wrestler] = _target_candidates()
		if not candidates.has(_target_worker):
			_target_worker = candidates[0] if not candidates.is_empty() else null
		_update_target_slot()
		return
	for entry in Storylines.get_buildable_matches(_speaker_name()):
		_target_matches.append(entry)
		_target_names.append(String(entry["opponent"]))
		_target_match_dropdown.add_item(String(entry["label"]))
	if _target_matches.is_empty():
		_target_match_dropdown.add_item("No upcoming match to build")
		_target_match_dropdown.disabled = true
		return
	_target_match_dropdown.disabled = false
	_target_match_dropdown.select(0)


## Indices into the pool for a new standalone segment: two different healthy wrestlers, preferring the show's own brand.
func _default_picks() -> Array[int]:
	var picks: Array[int] = []
	for i in range(_pool.size()):
		if not _pool[i].is_injured and Brands.belongs_on(_pool[i], _show):
			picks.append(i)
		if picks.size() == 2:
			return picks
	for i in range(_pool.size()):
		if not picks.has(i) and not _pool[i].is_injured:
			picks.append(i)
		if picks.size() == 2:
			return picks
	while picks.size() < 2:
		picks.append(mini(picks.size(), maxi(_pool.size() - 1, 0)))
	return picks


## Who is in the segment as it stands (real names): the lead (and a standalone segment's second), or the storyline's people for this kind
## - a group storyline's brawl reduced to the quorum that can take part (phase 87).
func _current_people() -> Array[String]:
	var story: Storyline = _selected_story()
	var kind: String = _selected_kind()
	var people: Array[String] = []
	if kind == "":
		return people
	if story == null:
		if _lead != null:
			people.append(_lead.wrestler_name)
		if kind not in ["Promo", "Interview"] and _second != null:
			people.append(_second.wrestler_name)
		return people
	var lead: String = _speaker_name() if int(Storylines.SEGMENT_KINDS[kind]["people"]) == 1 else ""
	people = Storylines.get_segment_people(story, kind, lead)
	# (Phase 87) A group storyline's brawl goes ahead with the majority who can take part (Storylines.get_group_segment_quorum).
	if int(Storylines.SEGMENT_KINDS[kind]["people"]) != 1:
		var physical: bool = kind != "Promo" and kind != "Interview"
		var quorum: Array[String] = Storylines.get_group_segment_quorum(story, people, func(person: String) -> bool:
			var member: Wrestler = GameState.get_wrestler_by_name(person)
			return member != null and not Alignment.is_repackaging(member) and not (physical and member.is_injured) and Brands.check_card(_show, [person]) == "")
		if not quorum.is_empty():
			people = quorum
	return people


## (Phase 91) The segment as the form stands, checked: {"segment": Dictionary} or {"problem": String}. _do_add books it; the page checks it
## live (the warning and the Add button).
func _build_segment() -> Dictionary:
	var story: Storyline = _selected_story()
	var kind: String = _selected_kind()
	if kind == "":
		return {"problem": "There's nothing this storyline can do in a segment right now."}
	if story == null:
		if _lead == null:
			return {"problem": "Nobody is available."}
		if kind not in ["Promo", "Interview"] and (_second == null or _second == _lead):
			return {"problem": "Pick two different wrestlers."}
	var people: Array[String] = _current_people()
	for participant in people:
		var w: Wrestler = GameState.get_wrestler_by_name(participant)
		if w == null:
			continue
		if Alignment.is_repackaging(w):
			return {"problem": "%s is being repackaged and can't be booked." % participant}
		# Physical segments need healthy wrestlers (anyone can talk).
		if kind != "Promo" and kind != "Interview" and w.is_injured:
			return {"problem": "%s is injured and can't take part." % participant}
	var brand_problem: String = Brands.check_card(_show, people)
	if brand_problem != "":
		return {"problem": brand_problem}

	# The aim (a promo or interview) and the Interviewer (an interview).
	var intent: String = _selected_intent() if Storylines.TALKING_KINDS.has(kind) else ""
	var target: String = ""
	var target_show: String = ""
	if intent != "" and String(Storylines.INTENTS[intent]["needs"]) == "wrestler":
		target = _target_worker.wrestler_name if _target_worker != null else ""
	elif intent != "" and String(Storylines.INTENTS[intent]["needs"]) != "":
		var chosen: int = _target_match_dropdown.get_selected()
		if chosen >= 0 and chosen < _target_names.size():
			target = _target_names[chosen]
			target_show = _target_matches[chosen]["show"].show_name
	var interviewer: String = ""
	if kind == "Interview" and _interviewer != null:
		interviewer = _interviewer.staff_name
	var aim_problem: String = Storylines.check_can_book_segment(kind, people[0] if not people.is_empty() else "", intent, target, target_show, interviewer)
	if aim_problem != "":
		return {"problem": aim_problem}

	var segment: Dictionary = {
		"storyline": story.storyline_name if story != null else "",
		"kind": kind,
		"wrestlers": people,
		"minutes": int(_minutes_spin.value),
		"result": "",
	}
	if intent != "":
		segment["intent"] = intent
		if target != "":
			segment["target"] = target
		if target_show != "":
			segment["target_show"] = target_show
	if interviewer != "":
		segment["interviewer"] = interviewer
	return {"segment": segment}


func _do_add() -> void:
	var result: Dictionary = _build_segment()
	if result.has("problem"):
		_warning_label.text = String(result["problem"])
		return
	var segment: Dictionary = result["segment"]
	# (Phase 91) On the page the event screen puts it on the card (it keeps an edited segment's place).
	if page_mode:
		built.emit(segment)
		close()
		return
	commit_segment(_show, segment, _editing)
	added.emit()
	close()


## Puts `segment` on `target_show`'s card: in place of `replacing` (an edit keeps its place and running order), or at the end. Static so the
## event page can commit what the Segment Builder page built.
static func commit_segment(target_show: Show, segment: Dictionary, replacing: Dictionary = {}) -> void:
	var position: int = target_show.segments.find(replacing) if not replacing.is_empty() else -1
	if position >= 0:
		if replacing.has("order"):
			segment["order"] = replacing["order"]
		target_show.segments[position] = segment
	else:
		CardFlow.place_at_end(target_show, segment)
		target_show.segments.append(segment)


# --- Page mode (phase 91) -----------------------------------------------------------------------------------

## A page isn't closed by Escape (the Interviewer chooser on top of it uses Escape for itself); only the overlay is.
func _input(event: InputEvent) -> void:
	if page_mode:
		return
	super(event)


## Lays the built form out as a full page inside this Control (SegmentBuilderScreen puts it in its locked frame's body). See the header.
func _present_page(body: VBoxContainer) -> void:
	var workspace := HBoxContainer.new()
	workspace.add_theme_constant_override("separation", 16)
	workspace.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(workspace)

	var left_column := VBoxContainer.new()
	left_column.add_theme_constant_override("separation", 12)
	UITheme.fill(left_column)
	left_column.size_flags_stretch_ratio = 3.0
	workspace.add_child(left_column)

	# The configuration bar: storyline, segment and length.
	var config: PanelContainer = UITheme.card("CardRow")
	var config_row := HBoxContainer.new()
	config_row.add_theme_constant_override("separation", 16)
	config.add_child(config_row)
	var story_column: VBoxContainer = _labelled("Storyline", _story_dropdown)
	story_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_column.size_flags_stretch_ratio = 2.0
	config_row.add_child(story_column)
	var kind_column: VBoxContainer = _labelled("Segment", _kind_dropdown)
	kind_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	config_row.add_child(kind_column)
	_length_row.get_child(0).queue_free()
	config_row.add_child(_labelled("Length", _length_row))
	left_column.add_child(config)

	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.fill(left_scroll)
	left_column.add_child(left_scroll)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 18)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# (Fills the scroll's height, so the two cards at the bottom can stretch into the room below.)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.add_child(left)

	# Who is in it: the lead and (a standalone confrontation or ambush) who they face, side by side.
	left.add_child(UITheme.caption("Who's in it"))
	var people_row := HBoxContainer.new()
	people_row.add_theme_constant_override("separation", 16)
	for parts in [[_lead_label, _lead_slot["button"]], [_second_label, _second_slot["button"]]]:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for part in parts:
			_move_to(part, column)
		people_row.add_child(column)
	left.add_child(people_row)

	# (Reworked from the user's screenshot - three squeezed columns cut the names off.) THE AIM on rows of its own: what it's for beside
	# what that does, then who it's aimed at and the Interviewer sharing the width equally.
	var aim_section := VBoxContainer.new()
	aim_section.add_theme_constant_override("separation", 10)
	var intent_row := HBoxContainer.new()
	intent_row.add_theme_constant_override("separation", 20)
	var intent_column := VBoxContainer.new()
	intent_column.add_theme_constant_override("separation", 6)
	intent_column.custom_minimum_size.x = AIM_DROPDOWN_WIDTH
	_move_to(_intent_label, intent_column)
	_move_to(_intent_dropdown, intent_column)
	intent_row.add_child(intent_column)
	_move_to(_intent_hint, intent_row)
	_intent_hint.custom_minimum_size = Vector2.ZERO
	_intent_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_intent_hint.size_flags_vertical = Control.SIZE_SHRINK_END
	aim_section.add_child(intent_row)
	var aim_row := HBoxContainer.new()
	aim_row.add_theme_constant_override("separation", 16)
	var target_column := VBoxContainer.new()
	target_column.add_theme_constant_override("separation", 6)
	target_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_move_to(_target_label, target_column)
	_move_to(_target_slot["button"], target_column)
	_move_to(_target_match_dropdown, target_column)
	aim_row.add_child(target_column)
	var interviewer_column := VBoxContainer.new()
	interviewer_column.add_theme_constant_override("separation", 6)
	interviewer_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_move_to(_interviewer_label, interviewer_column)
	_move_to(_interviewer_slot["button"], interviewer_column)
	aim_row.add_child(interviewer_column)
	aim_section.add_child(aim_row)
	_aim_caption = UITheme.caption("The aim")
	left.add_child(_aim_caption)
	left.add_child(aim_section)

	# The storyline beside How It Will Land - stretching down into whatever room is left.
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 16)
	info_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var story_card: PanelContainer = UITheme.titled_card("The Storyline", "CardAlt")
	story_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_card.size_flags_vertical = Control.SIZE_FILL
	_story_body = UITheme.card_body(story_card)
	_story_body.add_theme_constant_override("separation", 8)
	info_row.add_child(story_card)
	var forecast_card: PanelContainer = UITheme.titled_card("How It Will Land", "CardAlt")
	forecast_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	forecast_card.size_flags_vertical = Control.SIZE_FILL
	_forecast_body = UITheme.card_body(forecast_card)
	_forecast_body.add_theme_constant_override("separation", 8)
	info_row.add_child(forecast_card)
	left.add_child(info_row)
	# (The overlay's hint is the storyline card's text on the page - kept, hidden, out of the form's old body, which is freed below.)
	_move_to(_hint_label, left)
	_hint_label.visible = false

	# The foot: the live warning, then Cancel and Add.
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	_move_to(_warning_label, footer)
	_warning_label.custom_minimum_size = Vector2.ZERO
	_warning_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_warning_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_move_to(_cancel_button, footer)
	_move_to(_add_button, footer)
	_cancel_button.custom_minimum_size = Vector2(160, 0)
	_add_button.custom_minimum_size = Vector2(200, 0)
	left_column.add_child(footer)

	# The right column: the profile of whoever the pointer rests on, then the roster (click or drag).
	var right_column := VBoxContainer.new()
	right_column.add_theme_constant_override("separation", 12)
	UITheme.fill(right_column)
	right_column.size_flags_stretch_ratio = 2.0
	workspace.add_child(right_column)
	_preview = WrestlerPreviewPanel.new()
	right_column.add_child(_preview)
	_roster_selector = RosterSelectorPanel.new()
	_roster_selector.show_context = _show
	_roster_selector.champions = _champions()
	_roster_selector.draggable = true
	_roster_selector.drag_hint = "Click a slot on the left, then a name here - or drag a name straight onto the slot."
	UITheme.fill(_roster_selector)
	_roster_selector.worker_picked.connect(_on_roster_picked)
	_roster_selector.worker_hovered.connect(_preview_worker)
	right_column.add_child(_roster_selector)
	for slot in [_lead_slot, _second_slot, _target_slot]:
		(slot["button"] as Button).set_drag_forwarding(Callable(), _can_drop_on.bind(String(slot["key"])), _drop_on.bind(String(slot["key"])))
	# Every slot redraws with its page prompt.
	_update_people_slots()
	_update_target_slot()
	_update_interviewer_slot()
	body.queue_free()
	_set_default_target()


func _labelled(caption_text: String, control: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.add_child(UITheme.caption(caption_text))
	_move_to(control, column)
	return column


func _move_to(node: Control, parent: Control) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	parent.add_child(node)


## Champion names -> true, for the roster's gold stars.
func _champions() -> Dictionary:
	var found: Dictionary = {}
	for title in GameState.titles:
		if title.is_active and not title.is_vacant:
			for holder in title.holder_names:
				found[holder] = true
	return found


## The wrestler slot a key names ({} for none).
func _slot_for(key: String) -> Dictionary:
	match key:
		"lead":
			return _lead_slot
		"second":
			return _second_slot
		"target":
			return _target_slot
	return {}


## Can the roster fill this slot now? (It is showing and enabled - a storyline segment everyone takes part in has no lead to pick.)
func _slot_open(key: String) -> bool:
	var slot: Dictionary = _slot_for(key)
	# (Its own `visible` flag: the slot's column is always shown, so this doesn't depend on the page being on screen yet.)
	return not slot.is_empty() and (slot["button"] as Button).visible and not (slot["button"] as Button).disabled


func _candidates_for(key: String) -> Array[Wrestler]:
	match key:
		"lead":
			return _lead_candidates()
		"second":
			return _second_candidates()
		"target":
			return _target_candidates()
	return [] as Array[Wrestler]


func _current_for(key: String) -> Wrestler:
	match key:
		"lead":
			return _lead
		"second":
			return _second
		"target":
			return _target_worker
	return null


## The first slot the roster can fill: the lead, then who they face, then the aim's target ("" if none - a storyline segment everyone is in).
func _set_default_target() -> void:
	if not page_mode or _building:
		return
	for key in ["lead", "second", "target"]:
		if _slot_open(key):
			_set_active_target(key)
			return
	_set_active_target("")


func _set_active_target(key: String) -> void:
	_active_target = key
	_refresh_page()
	var current: Wrestler = _current_for(key)
	if current != null:
		_preview_worker(current)


## A roster row was clicked: it fills the active slot, then the next open slot becomes active.
func _on_roster_picked(w: Wrestler) -> void:
	var key: String = _active_target
	if key == "":
		return
	_pick_for(key, w)
	var order: Array[String] = ["lead", "second", "target"]
	for next_key in order.slice(order.find(key) + 1):
		if _slot_open(next_key):
			_set_active_target(next_key)
			return
	_refresh_page()


func _pick_for(key: String, w: Wrestler) -> void:
	match key:
		"lead":
			_on_lead_chosen(w)
		"second":
			_on_second_chosen(w)
		"target":
			_on_target_chosen(w)
	_preview_worker(w)


func _can_drop_on(_at_position: Vector2, data: Variant, key: String) -> bool:
	var w: Wrestler = RosterSelectorPanel.dragged_wrestler(data)
	if w == null or not _slot_open(key) or w == _current_for(key):
		return false
	# The lead dropped on the second slot swaps the two (_on_second_chosen), as the other way round does.
	return _candidates_for(key).has(w) or (key == "second" and w == _lead)


func _drop_on(at_position: Vector2, data: Variant, key: String) -> void:
	if not _can_drop_on(at_position, data, key):
		return
	_pick_for(key, RosterSelectorPanel.dragged_wrestler(data))
	_refresh_page()


## While a roster row is dragged, the slots that would take that wrestler are outlined (the Match Builder's recipe).
func _notification(what: int) -> void:
	if not page_mode:
		return
	if what == NOTIFICATION_DRAG_BEGIN:
		var data: Variant = get_viewport().gui_get_drag_data()
		if RosterSelectorPanel.dragged_wrestler(data) != null:
			for key in ["lead", "second", "target"]:
				if _can_drop_on(Vector2.ZERO, data, key):
					var mark := Panel.new()
					mark.add_theme_stylebox_override("panel", UITheme.box(Color(UITheme.TEAL.r, UITheme.TEAL.g, UITheme.TEAL.b, 0.12), 10, UITheme.TEAL, 2))
					mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
					(_slot_for(key)["button"] as Button).add_child(mark)
					mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
					_drop_marks.append(mark)
	elif what == NOTIFICATION_DRAG_END:
		for mark in _drop_marks:
			if is_instance_valid(mark):
				mark.queue_free()
		_drop_marks.clear()


func _preview_worker(w: Wrestler) -> void:
	if _preview == null or not is_instance_valid(_preview) or w == null:
		return
	var names: Array[String] = _current_people()
	names.erase(w.wrestler_name)
	_preview.match_names = names
	_preview.set_wrestler(w)


## Everything on the page that follows the form: the roster's target, the active slot's outline, the storyline card, How It Will Land
## and the live warning.
func _refresh_page() -> void:
	if not page_mode or _building or _roster_selector == null or not is_instance_valid(_roster_selector):
		return
	if _active_target != "" and not _slot_open(_active_target):
		_active_target = ""
	for slot in [_lead_slot, _second_slot, _target_slot]:
		var active: bool = String(slot["key"]) == _active_target
		(slot["button"] as Button).add_theme_stylebox_override("normal", UITheme.box(Color(UITheme.TEAL.r, UITheme.TEAL.g, UITheme.TEAL.b, 0.12) if active else UITheme.BG_CARD, 10, UITheme.TEAL if active else UITheme.BORDER, 2 if active else 1))
		var action: Label = slot["action"]
		if active and not (slot["button"] as Button).disabled:
			action.text = "Filling from the roster  ›"
			action.add_theme_color_override("font_color", UITheme.TEAL)
		elif action.text == "Filling from the roster  ›":
			action.text = "Click to change"
			action.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	if _aim_caption != null:
		_aim_caption.visible = Storylines.TALKING_KINDS.has(_selected_kind())
	match _active_target:
		"lead":
			_roster_selector.set_target("Choosing who %s" % ("speaks" if Storylines.TALKING_KINDS.has(_selected_kind()) else "leads it"), _lead_candidates(), _lead)
		"second":
			_roster_selector.set_target("Choosing who they face", _second_candidates(), _second)
		"target":
			_roster_selector.set_target("Choosing who it's aimed at", _target_candidates(), _target_worker)
		_:
			_roster_selector.set_target("Everyone in the storyline takes part - nobody to pick." if _selected_story() != null else "Click a slot on the left to fill it from here.", [] as Array[Wrestler])
	_refresh_story_card()
	_refresh_forecast()
	var check: Dictionary = _build_segment()
	_warning_label.text = String(check.get("problem", ""))
	_add_button.disabled = check.has("problem")


func _clear(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _small(text: String, color: Color = UITheme.TEXT) -> Label:
	var label := UITheme.label(text, "Small")
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


## The storyline card: the storyline's stage, heat and people, and what this kind of segment does - or, standalone, what that means.
func _refresh_story_card() -> void:
	if _story_body == null:
		return
	_clear(_story_body)
	var story: Storyline = _selected_story()
	var kind: String = _selected_kind()
	if story == null:
		_story_body.add_child(UITheme.label("Standalone", "H3"))
		if STANDALONE_HINTS.has(kind):
			_story_body.add_child(_small(String(STANDALONE_HINTS[kind])))
		_story_body.add_child(_small("A standalone segment builds no storyline heat, but it fills the show and puts the wrestler over.", UITheme.TEXT_DIM))
		return
	var name_label := UITheme.label(story.storyline_name, "H3")
	name_label.add_theme_color_override("font_color", UITheme.storyline_color(story.kind))
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_story_body.add_child(name_label)
	var stages: Array = Storylines.get_stages(story)
	var stage: Dictionary = Storylines.get_stage(story)
	_story_body.add_child(_small("%s  -  stage %d of %d: %s" % [story.kind, clampi(story.stage, 0, stages.size() - 1) + 1, stages.size(), stage["name"]]))
	var index: int = Storylines.get_heat_index(story.heat)
	_story_body.add_child(UITheme.meta_gauge("Heat", Storylines.get_heat_label(story.heat), UITheme.tier_color(index), UITheme.pip_meter(index, UITheme.tier_color(index))))
	_story_body.add_child(_small("With: %s" % story.get_participants_text(), UITheme.TEXT_DIM))
	_story_body.add_child(_small(String(stage["hint"]), UITheme.GOLD_LIGHT))
	if kind != "" and Storylines.SEGMENT_KINDS.has(kind):
		_story_body.add_child(_small("%s: %s" % [kind, Storylines.SEGMENT_KINDS[kind]["blurb"]]))


## HOW IT WILL LAND: the expected stars and the night's range (Storylines.forecast_segment - the same numbers the show uses, less the luck),
## each person's skill at this kind of segment, face-vs-heel chemistry and staff help.
func _refresh_forecast() -> void:
	if _forecast_body == null:
		return
	_clear(_forecast_body)
	var kind: String = _selected_kind()
	var wrestlers: Array[Wrestler] = []
	for person in _current_people():
		var w: Wrestler = GameState.get_wrestler_by_name(person)
		if w != null:
			wrestlers.append(w)
	if kind == "" or not Storylines.SEGMENT_KINDS.has(kind) or wrestlers.is_empty():
		_forecast_body.add_child(_small("Put someone in it to see how it will go.", UITheme.TEXT_DIM))
		return
	var forecast: Dictionary = Storylines.forecast_segment(kind, wrestlers, _interviewer if kind == "Interview" else null)
	var value: float = float(forecast["value"])
	var swing: float = float(forecast["swing"])
	var expected: float = MatchEngine._to_quarter_stars(clampf(value, 0.0, 100.0))
	var low: float = MatchEngine._to_quarter_stars(clampf(value - swing, 0.0, 100.0))
	var high: float = MatchEngine._to_quarter_stars(clampf(value + swing, 0.0, 100.0))
	var stars_label := UITheme.label("Expected %s" % MatchEngine.format_star_rating(expected), "H3")
	stars_label.add_theme_color_override("font_color", UITheme.GOLD)
	_forecast_body.add_child(stars_label)
	_forecast_body.add_child(_small("Anywhere from %s to %s on the night." % [MatchEngine.format_star_rating(low), MatchEngine.format_star_rating(high)], UITheme.TEXT_DIM))
	var skills: Dictionary = forecast["skills"]
	# A big group is summed up by its best and weakest; one or two people each get a line.
	var shown: Array[Wrestler] = wrestlers.duplicate()
	if shown.size() > 2:
		shown.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return float(skills[a.wrestler_name]) > float(skills[b.wrestler_name]))
		var ends: Array[Wrestler] = [shown[0], shown[shown.size() - 1]]
		shown = ends
	for w in shown:
		var skill: float = float(skills[w.wrestler_name])
		var verdict: String = "a natural at this" if skill >= NATURAL_SKILL else ("will struggle with this" if skill < STRUGGLE_SKILL else "solid at this")
		_forecast_body.add_child(_small("%s: %d - %s." % [w.get_display_name(), int(round(skill)), verdict], UITheme.stat_color(skill)))
	var chemistry: float = float(forecast["chemistry"])
	if wrestlers.size() == 2:
		if chemistry > 0.0:
			_forecast_body.add_child(_small("Face vs heel: the crowd knows who to cheer (+%d)." % int(round(chemistry)), UITheme.GREEN))
		elif chemistry < 0.0:
			_forecast_body.add_child(_small("Both on the same side: the crowd won't know who to back (%d)." % int(round(chemistry)), UITheme.ORANGE))
	if float(forecast["staff"]) > 0.0:
		_forecast_body.add_child(_small("Your writers%s add %d." % [" and interviewer" if Storylines.TALKING_KINDS.has(kind) else "", int(round(float(forecast["staff"])))], UITheme.TEAL))
