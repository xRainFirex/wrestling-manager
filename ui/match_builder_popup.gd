extends OverlayPanel
class_name MatchBuilderPopup

## Books (or edits) a match: choose the match TYPE (Singles, Tag Team, Triple Threat, Battle Royal ...), the STIPULATION (Standard, Steel Cage, Ladder ...), fill in the sides,
## click who goes over, and, if you like, a title. Built in code like every popup, but it is an OVERLAY (see OverlayPanel), not a separate window: it stays put when the
## game window loses focus, and it is wide - the sides sit side by side, one column each (Side 1 | Side 2 | Side 3 | Side 4), each wrestler is a CARD.
##  - Click a card to make its side the WINNER (the card turns gold). In a crowd match (a battle royal) the winner is one of the entrants, picked from a row of buttons.
##  - Who fills a slot is changed with its "Change Wrestler..." button, which opens the WorkerPickerModal (as do "Add Entrants..." in a crowd match and the
##    "By" slot of an interference finish). (Phase 57 removed the old inline "Find a wrestler" roster browser: the picker is the one way in.)
##  - A crowd or timed-entry match (Battle Royal, Royal Rumble, Gauntlet, Elimination Chamber, War Games) gets a MATCH PLAN box (phase 57): entry numbers,
##    elimination goals and an Iron Man - see _refresh_crowd_plan and MatchTypes' crowd-match plans.
##  - In a MULTI-WAY match (three or more sides) each losing wrestler's card has a "Takes the fall" button: only that wrestler is pinned or submitted; the other losers were
##    never beaten (they lose less, and may ask for a rematch - see MatchEngine.book). `fall_by` in the match.
##  - A gold star marks the current champions in every pick list and on their cards.
##  - `open(show, existing)` with an existing match EDITS it (Save Changes instead of Add to Card); the screen replaces the booked match with what is emitted.
##  - When a running tournament has a bout this show could host, a "Tournament Bout" picker appears at the top (phase 55): choosing one sets up a Singles
##    match between its two wrestlers (the match type is locked, and a knockout bout can't be a time-limit draw) and the match carries the bout's keys
##    (see MatchTypes.get_tournament_id and Tournaments).
##
## Usage:
##   var popup := MatchBuilderPopup.new()
##   add_child(popup)
##   popup.built.connect(_on_match_built)
##   popup.open(show)                 # (the show is optional: it is what brands and repackaging are checked against)
##   popup.open(show, existing_match) # edit

## Emitted with the finished match (see MatchTypes.make) when the player adds it (or saves the edit).
signal built(match_data: Dictionary)

## (Phase 73) The overlay card's width; the lower info box splits it into two columns of INFO_COLUMN_WIDTH.
const MIN_WIDTH: float = 1100.0
const INFO_COLUMN_WIDTH: float = 520.0
## The gold star that marks a current champion.
const STAR: String = "\u2605"

var _format_names: Array[String] = []
var _stips: Array[String] = []
var _titles: Array[Title] = []

var _format_dropdown: OptionButton = null
var _stip_dropdown: OptionButton = null
var _briefcase_label: Label = null
var _briefcase_dropdown: OptionButton = null   # (Briefcase Ladder only) "Any Singles Championship", then the active singles titles
var _briefcase_targets: Array[String] = []     # what each _briefcase_dropdown entry stores in "briefcase_target" (MatchTypes.BRIEFCASE_ANY first)
var _description_label: Label = null
var _sides_box: VBoxContainer = null
var _winner_hint: Label = null
var _winner_hint_base: String = ""    # the winner_hint's text before a Time-Limit Draw note is appended (see _refresh_winner)
var _title_check: CheckBox = null
var _title_dropdown: OptionButton = null
var _hint_label: Label = null
var _advisory_label: Label = null
var _booker_box: VBoxContainer = null   # (phase 69) the "Head Booker Advice" block - see _refresh_booker_advice
var _forecast_box: VBoxContainer = null  # the "Crowd & Medical" block - how the fan segments will take it, and body-wear risks (_refresh_forecast)
var _warning_label: Label = null
var _minutes_spin: SpinBox = null
var _minutes_edited: bool = false     # true once the player has typed their own length
var _setting_minutes: bool = false
var _directives: Array[String] = []   # the directives this match type allows (dropdown order)
var _finishes: Array[String] = []     # the finishes this match type and stipulation allow
var _interferers: Array[String] = []  # who could get involved in an interference finish (healthy roster wrestlers not in the match)
var _interferer: String = ""          # who does ("" = an unnamed outsider)
var _directive_dropdown: OptionButton = null
var _finish_dropdown: OptionButton = null
var _interferer_column: VBoxContainer = null
var _interferer_button: Button = null  # opens a WorkerPickerModal of _interferers
var _interferer_clear: Button = null   # back to an unnamed outsider
## (Phase 78) The same slot is "Caused By" for a Distraction / Roll-up or a Backfired Interference (saved as the match's "distractor").
var _interferer_caption: Label = null
## (Phase 78) The guest commentator ("" = none): any roster wrestler in the building who isn't in the match - no wear, an appearance.
var _guest: String = ""
var _guest_button: Button = null
var _guest_clear: Button = null
## (Phase 85) The special guest referee: a wrestler (the picker) or a staff official (the drop-down), and their bias (REF_BIAS_OPTIONS;
## the first leaves "ref_bias" off so it's inferred on the night).
const REF_BIAS_OPTIONS: Array[String] = ["Their own leanings", "Impartial / Neutral", "Biased to Side 1", "Biased to Side 2"]
var _referee: String = ""
var _ref_button: Button = null
var _ref_staff: OptionButton = null
var _ref_staff_names: Array[String] = []
var _ref_bias: OptionButton = null
var _ref_clear: Button = null
var _protect_check: CheckBox = null
## (Phase 84) "Override boundaries": shown when someone in the match refuses what it asks (see _refresh_boundaries); ticked, the match is
## booked with "override_boundaries" and they object on the night.
var _override_check: CheckBox = null
var _boundary_warning_shown: bool = false
## (Phase 61) "Retirement match": shown when someone in the match is on their retirement tour (`_farewell_name` - see Lifecycle).
var _farewell_check: CheckBox = null
var _farewell_name: String = ""
var _dark_check: CheckBox = null      # only on a show with a pre-show slot (see CardFlow.allows_dark)
## (Lumberjack only, phase 54) who surrounds the ring: real names in picking order, shown as removable chips under the sides.
var _lumberjacks: Array[String] = []
var _lumberjack_box: VBoxContainer = null
var _lumberjack_caption: Label = null
var _lumberjack_flow: HFlowContainer = null
## (Phase 55) The tournament bouts this show could host (Tournaments.get_allowed_tournament_matches_for_show - the dropdown lists them after a
## "None" first item), and the one this match is ({"id", "index"}; {} = an ordinary match).
var _tournament_bouts: Array[Dictionary] = []
var _tournament_dropdown: OptionButton = null
var _tournament_bout: Dictionary = {}
var _hide_booked_check: CheckBox = null
var _booked_names: Array[String] = []  # who is already booked elsewhere on tonight's card (see _find_booked_names) - greyed out when _hide_booked_check is on
var _add_button: Button = null

## Champion status per wrestler name, built once in open() (titles don't change mid-popup) - so
## _is_champion() is a lookup, not a fresh GameState.titles scan every time a row/hover asks.
var _champion_cache: Dictionary = {}

## (Phase 57, crowd and timed-entry formats - see MatchTypes' crowd-match plans) the booked plan: entry numbers {name: number}, elimination
## goals {name: count} and the Iron Man ("" = nobody in particular), edited in the Match Plan box (see _refresh_crowd_plan).
var _entry_spots: Dictionary = {}
var _target_elims: Dictionary = {}
var _iron_man: String = ""
var _plan_box: VBoxContainer = null
var _plan_caption: Label = null
var _plan_who: OptionButton = null       # which entrant the row below edits
var _plan_names: Array[String] = []      # the entrants, in the order _plan_who and _plan_iron list them
var _plan_entry_column: VBoxContainer = null
var _plan_entry_spin: SpinBox = null     # 0 = drawn at random
var _plan_goal_column: VBoxContainer = null
var _plan_goal_spin: SpinBox = null      # 0 = no goal
var _plan_iron: OptionButton = null      # "Nobody in particular", then _plan_names
var _plan_flow: HFlowContainer = null    # a removable chip per entrant with a booked number or goal

## The hover inspector: one shared instance, shown/hidden rather than rebuilt (see
## ui/wrestler_hover_card.gd), and the ~180ms debounce timer that avoids flicker on pass-through.
var _hover_card: WrestlerHoverCard = null
var _hover_timer: Timer = null
var _hover_target: Control = null
var _hover_side: int = -1
var _hover_slot: int = -1

## For side-based formats: one array per side of who fills each slot (a Wrestler - changed through the slot's "Change Wrestler"
## button, which opens a WorkerPickerModal), the participant cards and the "Takes the fall" buttons.
var _slot_picks: Array = []
var _slot_cards: Array = []
var _fall_buttons: Array = []
## For crowd formats: the entrants list, and the row of buttons that picks the winner from the entrants.
var _royal_list: ItemList = null
var _royal_count_label: Label = null
var _royal_winner_dropdown: OptionButton = null   # who wins a crowd match: one of the entrants
var _royal_winner_names: Array[String] = []       # the entrants, in the drop-down's order
var _winner_side: int = 0         # which side goes over (side-based formats)
var _royal_winner: String = ""    # who wins a crowd match
var _fall_by: String = ""         # who takes the fall in a multi-way match
var _building: bool = false       # true while the form is being (re)filled, so change signals are ignored
var _show: Show = null            # the show the match is for (null: no brand rules apply)
var _editing: Dictionary = {}     # the match being edited ({} = a new one)
var _added: bool = false          # true once _do_add() has emitted a match (see close(): a cancelled NEW match is saved as a draft on the show instead)
## Set before open() when filling a dark-match slot: the "Dark match" box starts ticked.
var preset_dark: bool = false
## (Phase 88) Set before open() by MatchBuilderScreen: the same form laid out as a full PAGE instead of an overlay (see _present_page) - the
## configuration bar across the top, the sides on the left (~60%) with a RosterSelectorPanel on the right (~40%) that fills the ACTIVE
## slot (clicking a card's "Change" link makes it active instead of opening a picker), and the inspector and actions along the bottom.
## Escape doesn't close a page (Cancel does).
var page_mode: bool = false
var _roster_selector: RosterSelectorPanel = null
## (After phase 89) The profile above the roster selector (page mode only).
var _preview: WrestlerPreviewPanel = null
var _active_side: int = -1         # the slot the roster selector fills (-1: none; ENTRANTS_TARGET for a crowd match's field)
var _active_slot: int = -1
const ENTRANTS_TARGET: int = -2
## (After phase 89) The selector can also fill the guest commentator and the special referee (a wrestler); _return_side / _return_slot
## remember the slot to go back to afterwards.
const GUEST_TARGET: int = -3
const REFEREE_TARGET: int = -4
## (After phase 89) A Lumberjack match's ringside, ticked in the selector like a crowd match's field; it stays the target until a card
## on the left is clicked (or the "Tick Lumberjacks" button is pressed again).
const LUMBERJACK_TARGET: int = -5
var _lumberjack_add_button: Button = null
## (After phase 89) The interference / distraction "By" slot, filled from the selector like the guest commentator.
const INTERFERER_TARGET: int = -6
## (After phase 89) While a roster row is being dragged: the highlights laid over every slot that would take that wrestler.
var _drop_marks: Array[Control] = []
var _return_side: int = 0
var _return_slot: int = 0
## On the page, each side's "Winner" button (a card click selects its slot instead of sending the side over).
var _winner_buttons: Array[Button] = []


func open(target_show: Show = null, existing: Dictionary = {}) -> void:
	_show = target_show
	_editing = existing
	_format_names = MatchTypes.get_format_names()
	_booked_names = _find_booked_names()
	_champion_cache = {}
	for title in GameState.titles:
		if title.is_active and not title.is_vacant:
			for holder_name in title.holder_names:
				_champion_cache[holder_name] = true

	_hover_card = WrestlerHoverCard.new()
	add_child(_hover_card)
	_hover_timer = Timer.new()
	_hover_timer.wait_time = 0.18
	_hover_timer.one_shot = true
	_hover_timer.timeout.connect(_show_hover_now)
	add_child(_hover_timer)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(MIN_WIDTH, 0)

	var title_row := HBoxContainer.new()
	title_row.add_child(UITheme.label("Edit Match" if not existing.is_empty() else "Book a Match", "H2"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(spacer)
	var close_button := Button.new()
	close_button.text = "Cancel"
	close_button.pressed.connect(close)
	title_row.add_child(close_button)
	body.add_child(title_row)

	# A tournament bout (phase 55): only shown when a running tournament has a bout to book (or this match already is one).
	_tournament_bout = {}
	_tournament_bouts = Tournaments.get_allowed_tournament_matches_for_show(_show, existing)
	_tournament_dropdown = OptionButton.new()
	_tournament_dropdown.add_item("None - an ordinary match")
	for entry in _tournament_bouts:
		_tournament_dropdown.add_item(String(entry["label"]))
		var item: int = _tournament_dropdown.item_count - 1
		if String(entry["problem"]) != "":
			_tournament_dropdown.set_item_disabled(item, true)
			_tournament_dropdown.set_item_tooltip(item, "Can't be booked tonight: %s." % entry["problem"])
	_tournament_dropdown.tooltip_text = "Book a bout of a running tournament: the match is set up as its two wrestlers, one on one, and the result goes straight into the bracket or the league table when the show is run. A later round can be booked before its line-up is known (\"Winner of Semi Final 1\") once the bouts that decide it are booked - on this card, earlier in the running order, or on an earlier show."
	_tournament_dropdown.item_selected.connect(_on_tournament_bout_selected)
	var tournament_column: VBoxContainer = _labelled("Tournament Bout", _tournament_dropdown)
	tournament_column.visible = not _tournament_bouts.is_empty()
	body.add_child(tournament_column)

	# One row of choices: type, stipulation, how it is worked, how it ends (and who gets involved).
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 14)
	_format_dropdown = OptionButton.new()
	var last_group: String = ""
	for i in range(_format_names.size()):
		var group: String = MatchTypes.get_format(_format_names[i])["group"]
		if group != last_group:
			_format_dropdown.add_separator(group)
			last_group = group
		_format_dropdown.add_item(_format_names[i], i)
	_format_dropdown.item_selected.connect(func(_i): _on_format_changed())
	choices.add_child(_labelled("Match type", _format_dropdown))
	_stip_dropdown = OptionButton.new()
	_stip_dropdown.item_selected.connect(func(_i): _on_stip_changed())
	var stip_column: VBoxContainer = _labelled("Stipulation", _stip_dropdown)
	# A Briefcase Ladder match's prize: which title the briefcase is good for (shown only for that stipulation - see _refresh_briefcase_target).
	_briefcase_label = UITheme.label("Target Title", "Dim")
	stip_column.add_child(_briefcase_label)
	_briefcase_dropdown = OptionButton.new()
	_briefcase_dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_briefcase_dropdown.tooltip_text = "The title the winner's briefcase is good for: they can cash it in on a match for it (or, with Any, for any singles title) within a year."
	stip_column.add_child(_briefcase_dropdown)
	choices.add_child(stip_column)
	_directive_dropdown = OptionButton.new()
	_directive_dropdown.item_selected.connect(func(_i): _on_directive_changed())
	choices.add_child(_labelled("Worked as", _directive_dropdown))
	_finish_dropdown = OptionButton.new()
	_finish_dropdown.item_selected.connect(func(_i): _on_finish_changed())
	choices.add_child(_labelled("Finish", _finish_dropdown))
	var interferer_row := HBoxContainer.new()
	interferer_row.add_theme_constant_override("separation", 4)
	_interferer_button = Button.new()
	_interferer_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_interferer_button.custom_minimum_size = Vector2(190, 0)
	_interferer_button.clip_text = true
	_interferer_button.tooltip_text = "Who gets involved. Click to pick a wrestler; left unnamed, it's an outsider."
	_interferer_button.pressed.connect(_open_interferer_picker)
	interferer_row.add_child(_interferer_button)
	_interferer_clear = Button.new()
	_interferer_clear.text = "×"
	_interferer_clear.tooltip_text = "Back to an unnamed outsider"
	_interferer_clear.pressed.connect(func():
		_interferer = ""
		_refresh_interferer_button()
	)
	interferer_row.add_child(_interferer_clear)
	_interferer_column = _labelled("By", interferer_row)
	_interferer_caption = _interferer_column.get_child(0) as Label
	_interferer_column.visible = false
	choices.add_child(_interferer_column)
	body.add_child(choices)

	# (Phase 73) Row 2 of the configuration grid, straight under row 1: length, title, protected finish, the retirement / dark-match
	# options and the hide-booked toggle - one flowing row (it wraps rather than overflowing when every option is showing).
	var extras := HFlowContainer.new()
	extras.add_theme_constant_override("h_separation", 14)
	extras.add_theme_constant_override("v_separation", 8)
	body.add_child(extras)

	# (Phase 78) The Guest Commentator slot: opens the worker picker; a guest in a feud with someone in the ring stirs it up, and makes the
	# Commentary Distraction finish possible.
	_guest = ""
	var guest_row := HBoxContainer.new()
	guest_row.add_theme_constant_override("separation", 4)
	_guest_button = Button.new()
	_guest_button.custom_minimum_size = Vector2(220, 0)
	_guest_button.clip_text = true
	_guest_button.tooltip_text = "Put a wrestler on commentary for this match: an appearance (paid, no ring time, no wear). If they're feuding with someone in the ring, they needle them all match - the crowd and the feud heat up."
	_guest_button.pressed.connect(_open_guest_picker)
	guest_row.add_child(_guest_button)
	_guest_clear = Button.new()
	_guest_clear.text = "×"
	_guest_clear.tooltip_text = "No guest commentator"
	_guest_clear.pressed.connect(func():
		_guest = ""
		_on_guest_changed()
	)
	guest_row.add_child(_guest_clear)
	var guest_column: VBoxContainer = _labelled("Guest Commentator", guest_row)
	guest_column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	extras.add_child(guest_column)

	# (Phase 85) The Special Guest Referee: a wrestler (picker) or a Referee / Manager / Road Agent on staff, and which way they lean.
	_referee = ""
	var ref_row := HBoxContainer.new()
	ref_row.add_theme_constant_override("separation", 4)
	_ref_button = Button.new()
	_ref_button.custom_minimum_size = Vector2(200, 0)
	_ref_button.clip_text = true
	_ref_button.tooltip_text = "Assign a wrestler who isn't in the match as the special guest referee: an appearance (paid, no ring time, no wear). A biased referee's fast count protects the loser; in a heated or violent match the ref may get bumped."
	_ref_button.pressed.connect(_open_ref_picker)
	ref_row.add_child(_ref_button)
	_ref_staff = OptionButton.new()
	_ref_staff.custom_minimum_size = Vector2(200, 0)
	_ref_staff.clip_text = true
	_ref_staff.add_item("...or a staff official")
	_ref_staff_names = [""]
	for member in Staff.get_staff():
		if MatchTypes.GUEST_REF_ROLES.has(member.role):
			_ref_staff.add_item("%s (%s)" % [member.staff_name, member.role])
			_ref_staff_names.append(member.staff_name)
	_ref_staff.item_selected.connect(func(index: int):
		if index > 0:
			_referee = _ref_staff_names[index]
			_on_referee_changed()
	)
	ref_row.add_child(_ref_staff)
	_ref_bias = OptionButton.new()
	for option in REF_BIAS_OPTIONS:
		_ref_bias.add_item(option)
	_ref_bias.tooltip_text = "Their own leanings: a wrestler leans towards friends and away from enemies (a staff official stays impartial). Or book the bias yourself."
	_ref_bias.item_selected.connect(func(_i): _refresh_hints())
	ref_row.add_child(_ref_bias)
	_ref_clear = Button.new()
	_ref_clear.text = "×"
	_ref_clear.tooltip_text = "Back to the regular staff officiating"
	_ref_clear.pressed.connect(func():
		_referee = ""
		_on_referee_changed()
	)
	ref_row.add_child(_ref_clear)
	var ref_column: VBoxContainer = _labelled("Special Guest Referee", ref_row)
	ref_column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	extras.add_child(ref_column)

	# (The match's rules - its description - live in the info box at the bottom; see _build_info_box.)
	_description_label = UITheme.label("", "Small")
	_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_description_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_winner_hint = UITheme.label("", "Dim")
	# (Wraps: one long line set the page's minimum width and pushed the roster column off screen.)
	_winner_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	_winner_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_winner_hint)
	_sides_box = VBoxContainer.new()
	_sides_box.add_theme_constant_override("separation", 10)
	_sides_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_sides_box)

	# A Lumberjack match's lumberjacks (shown only for that stipulation - see _refresh_lumberjacks): picked through the worker picker, or filled
	# with the best available brawlers, and taken away again by clicking their chip.
	_lumberjacks = []
	_lumberjack_box = VBoxContainer.new()
	_lumberjack_box.add_theme_constant_override("separation", 6)
	var lumberjack_header := HBoxContainer.new()
	lumberjack_header.add_theme_constant_override("separation", 12)
	_lumberjack_caption = UITheme.label("", "Dim")
	_lumberjack_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lumberjack_caption.autowrap_mode = TextServer.AUTOWRAP_WORD
	lumberjack_header.add_child(_lumberjack_caption)
	var add_lumberjack_button := Button.new()
	add_lumberjack_button.text = "Add Lumberjacks..."
	add_lumberjack_button.tooltip_text = "Pick lumberjacks one at a time from the worker picker; it reopens after each pick until you press Back or ringside is full. Only wrestlers not wrestling on this card (and on its brand) can stand at ringside."
	add_lumberjack_button.pressed.connect(_on_add_lumberjacks_pressed)
	lumberjack_header.add_child(add_lumberjack_button)
	_lumberjack_add_button = add_lumberjack_button
	var fill_lumberjacks_button := Button.new()
	fill_lumberjacks_button.text = "Fill Ringside"
	fill_lumberjacks_button.tooltip_text = "Surround the ring with the best available brawlers (up to %d lumberjacks)." % MatchTypes.LUMBERJACKS_SUGGESTED
	fill_lumberjacks_button.pressed.connect(_fill_lumberjacks)
	lumberjack_header.add_child(fill_lumberjacks_button)
	var clear_lumberjacks_button := Button.new()
	clear_lumberjacks_button.text = "Clear"
	clear_lumberjacks_button.tooltip_text = "Leave the lumberjacks unnamed extras"
	clear_lumberjacks_button.pressed.connect(func():
		_lumberjacks.clear()
		_refresh_lumberjacks()
		_refresh_hints()
	)
	lumberjack_header.add_child(clear_lumberjacks_button)
	_lumberjack_box.add_child(lumberjack_header)
	_lumberjack_flow = HFlowContainer.new()
	_lumberjack_flow.add_theme_constant_override("h_separation", 8)
	_lumberjack_flow.add_theme_constant_override("v_separation", 6)
	_lumberjack_box.add_child(_lumberjack_flow)
	_lumberjack_box.visible = false
	body.add_child(_lumberjack_box)

	# (Phase 57) A crowd or timed-entry match's plan - entry numbers, elimination goals and the Iron Man (see _refresh_crowd_plan): pick an
	# entrant, set their number and goal, press Set; each booked entrant shows as a chip that clears them when clicked.
	_plan_box = VBoxContainer.new()
	_plan_box.add_theme_constant_override("separation", 6)
	_plan_caption = UITheme.label("", "Dim")
	_plan_caption.autowrap_mode = TextServer.AUTOWRAP_WORD
	_plan_caption.custom_minimum_size = Vector2(MIN_WIDTH - 20, 0)
	_plan_box.add_child(_plan_caption)
	var plan_row := HBoxContainer.new()
	plan_row.add_theme_constant_override("separation", 12)
	_plan_who = OptionButton.new()
	_plan_who.item_selected.connect(func(_index): _load_plan_row())
	plan_row.add_child(_labelled("Entrant", _plan_who))
	_plan_entry_spin = SpinBox.new()
	_plan_entry_spin.min_value = 0
	_plan_entry_spin.tooltip_text = "Which number they come out at. 0 = drawn at random when the match runs."
	_plan_entry_column = _labelled("Entry # (0 = random)", _plan_entry_spin)
	plan_row.add_child(_plan_entry_column)
	_plan_goal_spin = SpinBox.new()
	_plan_goal_spin.min_value = 0
	_plan_goal_spin.tooltip_text = "How many they are booked to throw out: they are protected until they get there, and favoured to do the eliminating. 0 = no goal."
	_plan_goal_column = _labelled("Elimination goal (0 = none)", _plan_goal_spin)
	plan_row.add_child(_plan_goal_column)
	var set_button := Button.new()
	set_button.text = "Set"
	set_button.size_flags_vertical = Control.SIZE_SHRINK_END
	set_button.pressed.connect(_set_plan_row)
	plan_row.add_child(set_button)
	_plan_iron = OptionButton.new()
	_plan_iron.tooltip_text = "Who lasts the longest stretch: they come out early (unless given a number) and, if they don't win, are the last one out."
	_plan_iron.item_selected.connect(_on_iron_man_chosen)
	plan_row.add_child(_labelled("Iron Man (lasts the longest)", _plan_iron))
	_plan_box.add_child(plan_row)
	_plan_flow = HFlowContainer.new()
	_plan_flow.add_theme_constant_override("h_separation", 8)
	_plan_flow.add_theme_constant_override("v_separation", 6)
	_plan_box.add_child(_plan_flow)
	_plan_box.visible = false
	body.add_child(_plan_box)

	# Length, title, and the protected finish (row 2 - `extras` is placed under row 1 above).
	extras.add_child(UITheme.label("Length:", "Dim"))
	_minutes_spin = SpinBox.new()
	_minutes_spin.min_value = Shows.MIN_MINUTES
	_minutes_spin.max_value = Shows.MAX_MINUTES
	_minutes_spin.suffix = "min"
	_minutes_spin.tooltip_text = "How long the match runs on air. The show should fill its running time - too little is dead air, too much is overtime."
	_minutes_spin.value_changed.connect(func(_v):
		if not _setting_minutes:
			_minutes_edited = true
		# (Phase 69) The Head Booker judges stamina against the length.
		_refresh_booker_advice()
	)
	extras.add_child(_minutes_spin)
	_title_check = CheckBox.new()
	_title_check.text = "Title Match"
	_title_check.toggled.connect(func(pressed):
		_title_dropdown.disabled = not pressed or _titles.is_empty()
		_refresh_default_minutes()
		_refresh_hints()
	)
	extras.add_child(_title_check)
	_title_dropdown = OptionButton.new()
	_title_dropdown.custom_minimum_size = Vector2(340, 0)
	_title_dropdown.clip_text = true
	_title_dropdown.disabled = true
	_title_dropdown.item_selected.connect(func(_index): _refresh_hints())
	extras.add_child(_title_dropdown)
	_protect_check = CheckBox.new()
	_protect_check.text = "Protect the finish"
	_protect_check.tooltip_text = "A tightly scripted finish: no audible can overturn the winner (an injury still can force a change - a hurt wrestler can't finish), and botches are far rarer. The price: a stiff, over-rehearsed match (a quarter of a star off its quality). Audibles can be switched off altogether in Settings."
	extras.add_child(_protect_check)
	_override_check = CheckBox.new()
	_override_check.text = "Override boundaries"
	_override_check.tooltip_text = "Book it even though someone in it refuses. They will object before the show: force them (morale -25, opinion -20, the locker room is unsettled, and they may walk out) or scrap the match. A Bra & Panties refusal can never be overridden."
	_override_check.add_theme_color_override("font_color", UITheme.RED)
	_override_check.visible = false
	_override_check.toggled.connect(func(_on): _refresh_hints())
	extras.add_child(_override_check)
	# (Phase 61) a retirement match - offered when someone in it is on their retirement tour (see _refresh_farewell).
	_farewell_check = CheckBox.new()
	_farewell_check.visible = false
	extras.add_child(_farewell_check)
	# A TV taping or a pay-per-view has a pre-show: a dark match runs before the broadcast, is left out of the running time and the rating, and is a safe place to try a prospect.
	_dark_check = CheckBox.new()
	_dark_check.text = "Dark match (pre-show)"
	_dark_check.tooltip_text = "Runs before the broadcast. It doesn't count towards the running time or the show's rating, builds almost nothing (a small popularity and chemistry effect), and can't be for a title."
	_dark_check.visible = _show != null and CardFlow.allows_dark(_show)
	_dark_check.toggled.connect(func(_pressed):
		_apply_directive()
		_refresh_hints()
	)
	extras.add_child(_dark_check)
	# A QoL toggle that doesn't belong to the match itself (phase 73: on row 2 with the rest).
	_hide_booked_check = CheckBox.new()
	_hide_booked_check.text = "Hide wrestlers already booked tonight"
	_hide_booked_check.tooltip_text = "Leave anyone already in a match or physical segment on this show's card out of the wrestler pickers (and grey them out in the entrants list), so you don't double-book them by accident. (A promo or an interview doesn't count.)"
	_hide_booked_check.visible = not _booked_names.is_empty()
	_hide_booked_check.toggled.connect(func(_pressed): _refresh_booked_filter())
	extras.add_child(_hide_booked_check)

	_hint_label = UITheme.label(" ", "Small")
	_hint_label.add_theme_color_override("font_color", UITheme.PURPLE)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# The head-to-head advisory (see Matchups): the record, when they last met and whether the crowd will want it.
	_advisory_label = UITheme.label(" ", "Small")
	_advisory_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_advisory_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# (Phase 69) The Head Booker's live read on the match (Staff.evaluate_match_setup) - only there while one is on staff.
	_booker_box = VBoxContainer.new()
	_booker_box.add_theme_constant_override("separation", 4)
	_booker_box.visible = false
	# How each part of the audience will take it, and who is too battered for it (FanSegments.forecast_match, Medical.describe_match_risks).
	_forecast_box = VBoxContainer.new()
	_forecast_box.add_theme_constant_override("separation", 4)
	_forecast_box.visible = false

	# (Phase 73) All of it in one divided info box at the bottom.
	var info_box: Control = _build_info_box()
	body.add_child(info_box)

	_warning_label = UITheme.label(" ")
	_warning_label.add_theme_color_override("font_color", UITheme.RED)
	_warning_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_warning_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_warning_label)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(close)
	buttons.add_child(cancel_button)
	_add_button = Button.new()
	_add_button.text = "Save Changes" if not existing.is_empty() else "Add to Card"
	UITheme.make_primary(_add_button)
	_add_button.pressed.connect(_do_add)
	buttons.add_child(_add_button)
	body.add_child(buttons)

	_format_dropdown.select(_format_dropdown.get_item_index(0))
	_on_format_changed()
	if not existing.is_empty():
		_load_existing(existing)
	elif _show != null and not _show.match_draft.is_empty():
		# An unfinished match from last time this popup was closed without adding (see close()): pick up where it was left.
		_load_existing(_show.match_draft)
		UIManager.show_toast("Restored your unfinished match draft.")
	elif preset_dark and _dark_check.visible:
		_dark_check.button_pressed = true
	if page_mode:
		title_row.queue_free()
		_present_page(body, [tournament_column, choices, extras], [guest_column, ref_column, _interferer_column], info_box, buttons)
		return
	present(body)


## (Phase 88) Lays the built form out as a full page inside this Control (MatchBuilderScreen puts it in its locked frame's body).
## (Reworked after phase 89, from the user's marked-up screenshot.) Two columns, top to bottom:
##  - LEFT (stretch 3): `top` (the tournament bout, the choices row - type, stipulation, worked as, finish - and the options row) as a
##    configuration card; then one scrolling area with the winner hint, the sides, `involvement` (guest commentator, special referee,
##    interferer), the lumberjacks, the crowd plan and `info` (the rules, notes, matchup and Head Booker advice); then the warning and
##    `buttons` pinned at the foot.
##  - RIGHT (stretch 2): the roster selector, the full height of the page - the only way a slot is filled (there are no "Change" links on
##    the page; clicking a card selects its slot) and, in a crowd match, a tick list of the entrants.
## Nothing outside the left column's scroll and the roster list scrolls.
func _present_page(body: VBoxContainer, top: Array, involvement: Array, info: Control, buttons: Control) -> void:
	var workspace := HBoxContainer.new()
	workspace.add_theme_constant_override("separation", 16)
	workspace.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(workspace)

	var left_column := VBoxContainer.new()
	left_column.add_theme_constant_override("separation", 12)
	UITheme.fill(left_column)
	left_column.size_flags_stretch_ratio = 3.0
	workspace.add_child(left_column)

	var config: PanelContainer = UITheme.card("CardRow")
	var config_column := VBoxContainer.new()
	config_column.add_theme_constant_override("separation", 8)
	config.add_child(config_column)
	for part in top:
		_move_to(part, config_column)
	left_column.add_child(config)

	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.fill(left_scroll)
	left_column.add_child(left_scroll)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.add_child(left)
	_move_to(_winner_hint, left)
	_move_to(_sides_box, left)
	var involved := HFlowContainer.new()
	involved.add_theme_constant_override("h_separation", 14)
	involved.add_theme_constant_override("v_separation", 8)
	for part in involvement:
		_move_to(part, involved)
	left.add_child(UITheme.caption("Around the match"))
	left.add_child(involved)
	_move_to(_lumberjack_box, left)
	_move_to(_plan_box, left)
	# The plan caption was sized for the overlay; on the page it takes the column's width.
	_plan_caption.custom_minimum_size = Vector2.ZERO
	# The match's rules, notes and the matchup read straight under the sides (the space the old page left empty).
	_move_to(info, left)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	_move_to(_warning_label, footer)
	_warning_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_move_to(buttons, footer)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_END
	left_column.add_child(footer)

	# (After phase 89) The right column: the profile of whoever the pointer rests on in the roster (WrestlerPreviewPanel, collapsible), then
	# the roster selector filling the rest.
	var right_column := VBoxContainer.new()
	right_column.add_theme_constant_override("separation", 12)
	UITheme.fill(right_column)
	right_column.size_flags_stretch_ratio = 2.0
	workspace.add_child(right_column)
	_preview = WrestlerPreviewPanel.new()
	right_column.add_child(_preview)
	_roster_selector = RosterSelectorPanel.new()
	_roster_selector.show_context = _show
	_roster_selector.champions = _champion_cache
	_roster_selector.draggable = true
	_roster_selector.drag_hint = "Click a name to fill the selected slot, or drag it onto any slot on the left - the guest commentator, referee, interferer and lumberjacks too."
	UITheme.fill(_roster_selector)
	_roster_selector.worker_picked.connect(_on_roster_picked)
	_roster_selector.worker_hovered.connect(_preview_worker)
	right_column.add_child(_roster_selector)
	# (After phase 89) The slots around the match take a dragged roster row too (the side cards set theirs in _rebuild_sides).
	_guest_button.set_drag_forwarding(Callable(), _can_drop_outsider.bind(GUEST_TARGET), _drop_outsider.bind(GUEST_TARGET))
	_ref_button.set_drag_forwarding(Callable(), _can_drop_outsider.bind(REFEREE_TARGET), _drop_outsider.bind(REFEREE_TARGET))
	# On the page these buttons size to their text (the row wraps), rather than clipping "None - drag here or click" to a fixed width.
	# (The interferer's "By" sits in the choices row, which doesn't wrap, so it keeps its fixed width and a shorter empty text.)
	for slot_button in [_guest_button, _ref_button]:
		(slot_button as Button).clip_text = false
		(slot_button as Button).custom_minimum_size = Vector2.ZERO
	_interferer_button.set_drag_forwarding(Callable(), _can_drop_outsider.bind(INTERFERER_TARGET), _drop_outsider.bind(INTERFERER_TARGET))
	_lumberjack_box.set_drag_forwarding(Callable(), _can_drop_outsider.bind(LUMBERJACK_TARGET), _drop_outsider.bind(LUMBERJACK_TARGET))
	_sides_box.set_drag_forwarding(Callable(), _can_drop_outsider.bind(ENTRANTS_TARGET), _drop_outsider.bind(ENTRANTS_TARGET))
	body.queue_free()
	_set_default_target()


func _move_to(node: Control, parent: Control) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	parent.add_child(node)


# --- The page's roster selector (phase 88) ------------------------------------------------------------

## Makes the first slot (or a crowd match's field) the active one - after the page is built or the match type changes.
func _set_default_target() -> void:
	if not page_mode:
		return
	if _royal_list != null:
		_active_side = ENTRANTS_TARGET
		_active_slot = -1
	else:
		_active_side = 0 if not _slot_picks.is_empty() else -1
		_active_slot = 0
	_refresh_roster_selector()


func _set_active_slot(side_index: int, slot: int) -> void:
	_active_side = side_index
	_active_slot = slot
	_refresh_roster_selector()
	_refresh_winner()
	# Selecting a filled slot shows who is in it (the roster's hover changes it again).
	if side_index >= 0 and side_index < _slot_picks.size() and slot >= 0 and slot < _slot_picks[side_index].size() and _slot_picks[side_index][slot] != null:
		_preview_worker(_slot_picks[side_index][slot])


## Shows `w` in the profile above the roster, with who is booked in this match so far (its Relationships tab lists bonds with them first).
func _preview_worker(w: Wrestler) -> void:
	if _preview == null or not is_instance_valid(_preview):
		return
	var names: Array[String] = []
	for side in _slot_picks:
		for pick in side:
			if pick != null:
				names.append((pick as Wrestler).wrestler_name)
	if _royal_list != null:
		for i in _royal_list.get_selected_items():
			names.append(GameState.roster[i].wrestler_name)
	names.erase(w.wrestler_name)
	_preview.match_names = names
	_preview.set_wrestler(w)


## Points the roster selector at the active target: the slot's candidates (_slot_candidates), or the free wrestlers not yet in a crowd match.
func _refresh_roster_selector() -> void:
	if _roster_selector == null or not is_instance_valid(_roster_selector):
		return
	if _lumberjack_add_button != null:
		var ticking: bool = _active_side == LUMBERJACK_TARGET
		_lumberjack_add_button.text = "Done" if ticking else "Tick Lumberjacks in the Roster"
		_lumberjack_add_button.tooltip_text = "Go back to filling the match's slots." if ticking else "Tick who stands at ringside in the roster on the right (only wrestlers not wrestling on this card, and on its brand)."
	if _active_side == GUEST_TARGET:
		_roster_selector.set_target("Choosing the Guest Commentator", _guest_candidates(), GameState.get_wrestler_by_name(_guest) if _guest != "" else null)
		return
	if _active_side == REFEREE_TARGET:
		_roster_selector.set_target("Choosing the Special Guest Referee", _referee_candidates(), GameState.get_wrestler_by_name(_referee))
		return
	if _active_side == INTERFERER_TARGET:
		_roster_selector.set_target("Choosing who %s" % ("interferes" if _selected_finish() == MatchTypes.INTERFERENCE else "causes the finish"), _interferer_candidates(), GameState.get_wrestler_by_name(_interferer) if _interferer != "" else null)
		return
	if _active_side == LUMBERJACK_TARGET:
		# A tick list: the lumberjacks so far (ticked, to take them away again) and everyone free to stand at ringside.
		var at_ringside: Array[Wrestler] = []
		for lumberjack_name in _lumberjacks:
			var lumberjack: Wrestler = GameState.get_wrestler_by_name(lumberjack_name)
			if lumberjack != null:
				at_ringside.append(lumberjack)
		var listed: Array[Wrestler] = at_ringside.duplicate()
		listed.append_array(_lumberjack_candidates())
		_roster_selector.set_target("Tick the lumberjacks: %d at ringside (up to %d)" % [at_ringside.size(), MatchTypes.LUMBERJACKS_MAX], listed, null, at_ringside, true)
		return
	if _active_side == ENTRANTS_TARGET and _royal_list != null:
		# A tick list: everyone entered (ticked, so they can be taken out again) and everyone free to enter.
		var royal: Dictionary = MatchTypes.get_format(_selected_format())["royal"]
		var entered: Array[Wrestler] = []
		var listed: Array[Wrestler] = []
		for i in range(GameState.roster.size()):
			var w: Wrestler = GameState.roster[i]
			if _royal_list.is_selected(i):
				entered.append(w)
				listed.append(w)
			elif _can_work(w) and not _hides_booked(w):
				listed.append(w)
		_roster_selector.set_target("Tick the entrants: %d of %d to %d entered" % [entered.size(), int(royal["min"]), int(royal["max"])], _guests_last(listed), null, entered, true)
		return
	if _active_side < 0 or _active_side >= _slot_picks.size() or _active_slot < 0 or _active_slot >= _slot_picks[_active_side].size():
		_roster_selector.set_target("Click a wrestler's card to fill that slot from here.", [] as Array[Wrestler])
		return
	var slot_gender: String = _slot_gender(_active_side, _active_slot)
	var caption_text: String = "Filling Side %d, Slot %d" % [_active_side + 1, _active_slot + 1]
	if slot_gender != "":
		caption_text = "Filling the %s for Side %d" % ["man" if slot_gender == "Male" else "woman", _active_side + 1]
	_roster_selector.set_target(caption_text, _slot_candidates(_active_side, _active_slot), _slot_picks[_active_side][_active_slot])


## A row of the roster selector was clicked: it fills the active slot, then the next slot becomes active - or, in a crowd match, ticks
## them into the field (or out of it again). The hidden entrants ItemList still holds the field, so the rest of the builder is unchanged.
func _on_roster_picked(w: Wrestler) -> void:
	if _active_side == GUEST_TARGET:
		_guest = w.wrestler_name
		_on_guest_changed()
		_return_to_slot()
		return
	if _active_side == REFEREE_TARGET:
		_referee = w.wrestler_name
		_on_referee_changed()
		_return_to_slot()
		return
	if _active_side == INTERFERER_TARGET:
		_set_interferer(w)
		_return_to_slot()
		return
	if _active_side == LUMBERJACK_TARGET:
		if _lumberjacks.has(w.wrestler_name):
			_remove_lumberjack(w.wrestler_name)
		elif _lumberjacks.size() >= MatchTypes.LUMBERJACKS_MAX:
			UIManager.show_toast("Ringside is full (%d lumberjacks). Untick someone first." % MatchTypes.LUMBERJACKS_MAX)
		else:
			_lumberjacks.append(w.wrestler_name)
			_refresh_lumberjacks()
			_refresh_hints()
		return
	if _active_side == ENTRANTS_TARGET:
		var roster_index: int = GameState.roster.find(w)
		if _royal_list == null or roster_index < 0:
			return
		if _royal_list.is_selected(roster_index):
			_royal_list.deselect(roster_index)
		else:
			var royal: Dictionary = MatchTypes.get_format(_selected_format())["royal"]
			if _royal_list.get_selected_items().size() >= int(royal["max"]):
				UIManager.show_toast("The field is full (%d entrants). Untick someone first." % int(royal["max"]))
				return
			_royal_list.select(roster_index, false)
		_on_selection_changed()
		return
	if _active_side < 0 or _active_side >= _slot_picks.size():
		return
	var side_index: int = _active_side
	var slot: int = _active_slot
	_on_slot_worker_chosen(w, side_index, slot)
	# Move on to the next slot (across the sides, then back round to the first).
	slot += 1
	if slot >= _slot_picks[side_index].size():
		slot = 0
		side_index = (side_index + 1) % _slot_picks.size()
	_set_active_slot(side_index, slot)


## (Phase 73) The info box under the sides: a divided panel - left, THE MATCH (its rules and effects, _description_label) over NOTES (the
## stipulation gates, storylines fed, the tournament, gender rules - _hint_label); right, MATCHUP (the head-to-head read, _advisory_label)
## over the Head Booker's advice (_booker_box, which captions itself and hides when nobody is hired).
func _build_info_box() -> Control:
	var info: PanelContainer = UITheme.card("CardRow")
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	info.add_child(columns)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.custom_minimum_size = Vector2(INFO_COLUMN_WIDTH, 0)
	left.add_child(UITheme.caption("The match"))
	left.add_child(_description_label)
	left.add_child(UITheme.caption("Notes"))
	left.add_child(_hint_label)
	columns.add_child(left)
	columns.add_child(VSeparator.new())
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size = Vector2(INFO_COLUMN_WIDTH, 0)
	right.add_child(UITheme.caption("Matchup"))
	right.add_child(_advisory_label)
	right.add_child(_forecast_box)
	right.add_child(_booker_box)
	columns.add_child(right)
	return info


## A NEW match (not an edit) that wasn't added is kept as a draft on the show, so it isn't lost; one that WAS added, or an edit (which has its own record
## already), leaves the draft alone or clears it.
func close() -> void:
	if _show != null and _editing.is_empty():
		if _added:
			_show.match_draft = {}
		else:
			_save_draft()
	super.close()


## (Phase 88) A page isn't closed by Escape (a worker picker on top of it uses Escape for itself); only the overlay is.
func _input(event: InputEvent) -> void:
	if page_mode:
		return
	super(event)


## (Phase 88) The page is being left some other way (the sidebar, Back): an unfinished new match is kept as the show's draft, as Cancel does.
func save_draft_on_leave() -> void:
	if _show != null and _editing.is_empty() and not _added:
		_save_draft()


func _save_draft() -> void:
	var sides: Array = _current_sides()
	if sides.is_empty():
		return
	var winner_index: int = _winner_index()
	if winner_index < 0 or winner_index >= sides.size():
		winner_index = 0
	var title_name: String = ""
	if _title_check.button_pressed and not _titles.is_empty():
		title_name = _titles[_title_dropdown.get_selected()].title_name
	var interferer: String = _interferer if _selected_finish() == MatchTypes.INTERFERENCE else ""
	var draft: Dictionary = MatchTypes.make(
		_selected_format(), _selected_stip(), sides, winner_index, title_name, int(_minutes_spin.value),
		_selected_directive(), _selected_finish(), interferer, _protect_check.button_pressed, _fall_by if _is_multi_way() else ""
	)
	if _dark_check.visible and _dark_check.button_pressed:
		draft["dark"] = true
	_add_booth_keys(draft)
	_add_briefcase_keys(draft)
	_add_lumberjack_keys(draft)
	_add_tournament_keys(draft)
	_add_crowd_plan_keys(draft)
	_show.match_draft = draft


## Who is already on tonight's card (any match, or a physical segment - a promo or an interview doesn't count), for the "Hide wrestlers already booked" toggle.
## The match being edited (if any) doesn't count itself.
func _find_booked_names() -> Array[String]:
	var names: Array[String] = []
	if _show == null:
		return names
	for match_data in _show.matches:
		if is_same(match_data, _editing):
			continue
		names.append_array(MatchTypes.get_participants(match_data))
	for segment in _show.segments:
		if Angles.is_angle(segment) or CardFlow.TALKING_SEGMENTS.has(String(segment["kind"])):
			continue
		for wrestler_name in segment["wrestlers"]:
			names.append(String(wrestler_name))
	return names


## Greys out (never removes - the roster index has to stay put) anyone already booked tonight in the entrants list, when the toggle is on.
## (The slot pickers leave them out altogether - see _hides_booked.)
func _refresh_booked_filter() -> void:
	if _hide_booked_check == null:
		return
	var hide: bool = _hide_booked_check.button_pressed
	if _royal_list != null:
		for i in range(GameState.roster.size()):
			_royal_list.set_item_disabled(i, hide and _booked_names.has(GameState.roster[i].wrestler_name))
	_refresh_roster_selector()


## The same "can actually work tonight" check _rebuild_sides uses to pick default wrestlers, on this show's brand.
func _is_available(w: Wrestler) -> bool:
	return _can_work(w) and _belongs(w)


## Fit to work tonight (not injured, repackaging, walked out or suspended), whatever their brand: a guest from another brand
## can be picked into a slot or a crowd match's field, and Brands.check_card limits how many are on the card when the match is added.
func _can_work(w: Wrestler) -> bool:
	# (Phase 99) ...or waiting for a work visa.
	return not w.is_injured and not Alignment.is_repackaging(w) and not Resistance.is_walked_out(w) and not Discipline.is_suspended(w) and not TalentMarket.is_awaiting_visa(w)


## The show's own brand first, then the guests from other brands (each group in roster order).
func _guests_last(wrestlers: Array[Wrestler]) -> Array[Wrestler]:
	var own: Array[Wrestler] = []
	var guests: Array[Wrestler] = []
	for w in wrestlers:
		if _belongs(w):
			own.append(w)
		else:
			guests.append(w)
	own.append_array(guests)
	return own


## A card or "Change" button was hovered or focused: starts the hover-card debounce.
func _on_slot_focus(side_index: int, slot: int, control: Control) -> void:
	_hover_target = control
	_hover_side = side_index
	_hover_slot = slot
	_hover_timer.start()


## The mouse left a slot's card/"Change" button: cancels a pending hover-card show, or hides it if it was
## already showing.
func _on_slot_unfocus(control: Control) -> void:
	if _hover_target != control:
		return
	_hover_timer.stop()
	_hover_card.hide_card()
	_hover_target = null


func _show_hover_now() -> void:
	if _hover_target == null or _hover_side < 0 or _hover_side >= _slot_picks.size():
		return
	if _hover_slot < 0 or _hover_slot >= _slot_picks[_hover_side].size():
		return
	var w: Wrestler = _slot_picks[_hover_side][_hover_slot]
	if w == null:
		return
	_hover_card.show_for(w, _hover_target, _is_champion(w))


## A dim caption over a control, in a column that shares the row.
func _labelled(caption: String, control: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# (Phase 73) A tight caption over its control, not a loose dim label.
	column.add_theme_constant_override("separation", 4)
	column.add_child(UITheme.caption(caption))
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(control)
	return column


func _selected_format() -> String:
	return _format_names[_format_dropdown.get_selected_id()]


func _selected_stip() -> String:
	return _stips[_stip_dropdown.get_selected()] if _stip_dropdown.get_selected() >= 0 and not _stips.is_empty() else "Standard"


## Champions carry a gold star in every list (see _describe). A lookup into _champion_cache
## (built once in open() - titles don't change mid-popup), not a fresh GameState.titles scan.
func _is_champion(w: Wrestler) -> bool:
	return bool(_champion_cache.get(w.wrestler_name, false))


# --- Rebuilding the form when the match type changes --------------------------------------------

func _on_format_changed() -> void:
	_building = true
	var format_name: String = _selected_format()

	# Stipulations this match type allows (keep the current one if it still fits).
	var previous: String = _selected_stip() if not _stips.is_empty() else "Standard"
	_stips = MatchTypes.get_allowed_stips(format_name)
	_stip_dropdown.clear()
	for stip_name in _stips:
		_stip_dropdown.add_item(stip_name)
	var keep: int = _stips.find(previous)
	_stip_dropdown.select(keep if keep >= 0 else 0)
	_stip_dropdown.disabled = _stips.size() <= 1

	_rebuild_sides(format_name)

	# Titles this match type could defend.
	_titles = []
	for title in MatchTypes.get_titles_for_format(format_name):
		if _show == null or Brands.title_fits_show(title, _show):
			_titles.append(title)
	_title_dropdown.clear()
	for title in _titles:
		_title_dropdown.add_item("%s  (%s%s)" % [title.title_name, "%s - " % title.division if title.division != Divisions.MEN else "", title.get_holder_display()])
	_title_check.button_pressed = false
	_title_check.disabled = _titles.is_empty()
	_title_check.text = "Title Match" if not _titles.is_empty() else "Title Match (none of your titles can be defended in this match type)"
	_title_dropdown.disabled = true

	_refresh_briefcase_target()
	_refresh_lumberjacks()
	# A new match type starts with a clean plan (a Rumble's numbers mean nothing in a Gauntlet).
	_entry_spots = {}
	_target_elims = {}
	_iron_man = ""
	_refresh_crowd_plan()
	_refresh_farewell()
	_refresh_directives()
	_refresh_finishes()
	_building = false
	_minutes_edited = false
	_refresh_default_minutes()
	_refresh_winner()
	_refresh_booked_filter()
	_refresh_description()
	_refresh_hints()
	_set_default_target()


func _rebuild_sides(format_name: String) -> void:
	for child in _sides_box.get_children():
		_sides_box.remove_child(child)
		child.queue_free()
	_slot_picks = []
	_slot_cards = []
	_fall_buttons = []
	_winner_buttons = []
	_royal_list = null
	_royal_count_label = null
	_royal_winner_dropdown = null
	# The controls the hover state points at are about to be freed.
	_hover_target = null
	if _hover_timer != null:
		_hover_timer.stop()
	if _hover_card != null:
		_hover_card.hide_card()

	# Defaults are healthy wrestlers who can work this show (on its brand, and not being repackaged) - in a Mixed Tag Team, of the slot's gender.
	var healthy: Array[int] = []
	var healthy_by_gender: Dictionary = {"": healthy, "Male": [] as Array[int], "Female": [] as Array[int]}
	for i in range(GameState.roster.size()):
		var candidate: Wrestler = GameState.roster[i]
		if not candidate.is_injured and not Alignment.is_repackaging(candidate) and not Resistance.is_walked_out(candidate) and not Discipline.is_suspended(candidate) and _belongs(candidate):
			healthy.append(i)
			if healthy_by_gender.has(candidate.gender):
				(healthy_by_gender[candidate.gender] as Array[int]).append(i)
	var next_pick: Dictionary = {}     # slot gender ("" = anyone) -> how many defaults have been taken from that pool

	if MatchTypes.is_royal(format_name):
		_winner_hint_base = "Pick the entrants (Add Entrants, or click names to add or remove them), then click the winner."
		_winner_hint.text = _winner_hint_base
		var royal: Dictionary = MatchTypes.get_format(format_name)["royal"]
		var entrants_row := HBoxContainer.new()
		entrants_row.add_theme_constant_override("separation", 12)
		_royal_count_label = UITheme.label("", "Dim")
		_royal_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_royal_count_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		entrants_row.add_child(_royal_count_label)
		var entrants_button := Button.new()
		entrants_button.text = "Add Entrants..."
		entrants_button.tooltip_text = "Pick entrants one at a time from the worker picker; it reopens after each pick until you press Back or the field is full."
		entrants_button.pressed.connect(_open_entrant_picker)
		entrants_row.add_child(entrants_button)
		_sides_box.add_child(entrants_row)
		_royal_list = ItemList.new()
		_royal_list.select_mode = ItemList.SELECT_MULTI
		_royal_list.custom_minimum_size = Vector2(0.0 if page_mode else MIN_WIDTH - 40, 200)
		_royal_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for w in GameState.roster:
			_royal_list.add_item(_describe(w))
		# Start with a full crowd of healthy wrestlers (as many as fit).
		for i in range(mini(int(royal["min"]), healthy.size())):
			_royal_list.select(healthy[i], false)
		_royal_list.multi_selected.connect(func(_i, _s): _on_selection_changed())
		_sides_box.add_child(_royal_list)
		# (On the page the field is ticked in the roster selector instead: the list stays, hidden, as the record of who is in.)
		if page_mode:
			_winner_hint_base = "Tick wrestlers in the roster on the right to enter them (tick again to take them out) - or drag names in here - then pick the winner below."
			_winner_hint.text = _winner_hint_base
			entrants_button.visible = false
			_royal_list.visible = false
		# (After phase 89: a drop-down of the entrants, not a pill per entrant - it takes one line however big the field.)
		_royal_winner_dropdown = OptionButton.new()
		_royal_winner_dropdown.custom_minimum_size = Vector2(360, 0)
		_royal_winner_dropdown.tooltip_text = "Who wins it: one of the entrants."
		_royal_winner_dropdown.item_selected.connect(func(index: int):
			if index >= 0 and index < _royal_winner_names.size():
				_royal_winner = _royal_winner_names[index]
				_refresh_hints()
		)
		var winner_column: VBoxContainer = _labelled("Winner", _royal_winner_dropdown)
		winner_column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_sides_box.add_child(winner_column)
		return

	var sizes: Array = MatchTypes.get_side_sizes(format_name)
	_winner_hint_base = "Click a wrestler's card to send their side over%s." % (" - and choose who takes the fall on a losing side" if sizes.size() >= 3 else "")
	# (On the page a card click picks the slot the roster fills; the winner is each side's Winner button.)
	if page_mode:
		_winner_hint_base = "Click a wrestler's card, then a name in the roster on the right to put them there - or drag a name from the roster straight onto any card. Press Winner on the side that goes over%s." % (" - and choose who takes the fall on a losing side" if sizes.size() >= 3 else "")
	if format_name == MatchTypes.MIXED_TAG:
		_winner_hint_base += " Each side is a man (first slot) and a woman (second slot)."
	_winner_hint.text = _winner_hint_base
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side_index in range(sizes.size()):
		var card: PanelContainer = UITheme.card("CardAlt")
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 8)
		card.add_child(column)

		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation", 8)
		var caption := UITheme.caption("Side %d" % (side_index + 1))
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(caption)
		if page_mode:
			var winner_button := Button.new()
			winner_button.text = "Winner"
			winner_button.focus_mode = Control.FOCUS_NONE
			winner_button.tooltip_text = "This side goes over."
			winner_button.pressed.connect(_on_card_pressed.bind(side_index))
			header.add_child(winner_button)
			_winner_buttons.append(winner_button)
		# A quick way to drop in a whole tag team / stable - (phase 67) or one side of a running stable storyline that isn't a group of its
		# own (an Invasion's defending locker room, a Mutiny's rebels or loyalists). Each entry: {"label", "names"}.
		var fills: Array = []
		for faction in GameState.factions:
			if faction.members.size() <= int(sizes[side_index]) and faction.members.size() >= 2:
				fills.append({"label": faction.faction_name, "names": faction.members.duplicate()})
		for story in Storylines.get_active():
			if not Storylines.GROUP_KINDS.has(story.kind):
				continue
			for war_side in [0, 1]:
				var names: Array[String] = Storylines.get_side_members(story, war_side)
				if names.is_empty() or names.size() > int(sizes[side_index]):
					continue
				var group_label: String = Storylines.get_war_group(story, names[0])
				if Factions.find_by_name(group_label) != null:
					continue
				fills.append({"label": "%s  (%s)" % [group_label, story.storyline_name], "names": names})
		if not fills.is_empty():
			var fill := OptionButton.new()
			# (Phase 119) As wide as "Fill from...", not as its longest entry: a group with a long storyline name made the page wider than the screen.
			fill.fit_to_longest_item = false
			fill.add_item("Fill from...")
			for entry in fills:
				fill.add_item(String(entry["label"]))
			fill.item_selected.connect(_on_fill_selected.bind(fill, fills, side_index))
			header.add_child(fill)
		column.add_child(header)

		var side_picks: Array = []
		var side_cards: Array = []
		var side_falls: Array = []
		for slot in range(int(sizes[side_index])):
			var slot_box := VBoxContainer.new()
			slot_box.add_theme_constant_override("separation", 4)
			var card_button := Button.new()
			# (Phase 73) A wrestler card: the name in the bold heading font over its status (WINNER / disposition).
			card_button.custom_minimum_size = Vector2(0, 58)
			card_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card_button.add_theme_font_override("font", UITheme.heading_font())
			card_button.add_theme_font_size_override("font_size", UITheme.SIZE_H3)
			# (On the page a card click selects the slot for the roster selector; the side's Winner button picks the winner.)
			if page_mode:
				card_button.pressed.connect(_set_active_slot.bind(side_index, slot))
				card_button.tooltip_text = "Select this slot, then click a name in the roster on the right - or drag a name from the roster onto it."
				# (After phase 89) A drop target for a dragged roster row (a wrestler already in the match swaps places).
				card_button.set_drag_forwarding(Callable(), _can_drop_on_slot.bind(side_index, slot), _drop_on_slot.bind(side_index, slot))
			else:
				card_button.pressed.connect(_on_card_pressed.bind(side_index))
			card_button.mouse_entered.connect(_on_slot_focus.bind(side_index, slot, card_button))
			card_button.mouse_exited.connect(_on_slot_unfocus.bind(card_button))
			slot_box.add_child(card_button)
			var slot_gender: String = _slot_gender(side_index, slot)
			var change_button := Button.new()
			# (No "Change" link on the page: the roster selector is the only way in.)
			change_button.visible = not page_mode
			change_button.text = "Change Wrestler..." if slot_gender == "" else ("Change Man..." if slot_gender == "Male" else "Change Woman...")
			# (Phase 73) A slim secondary action under the card, not a second slab.
			change_button.flat = true
			change_button.add_theme_font_size_override("font_size", UITheme.SIZE_SMALL)
			change_button.add_theme_color_override("font_color", UITheme.TEXT_DIM)
			change_button.add_theme_color_override("font_hover_color", UITheme.GOLD_LIGHT)
			change_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			change_button.tooltip_text = "Pick who fills this slot" if slot_gender == "" else "Pick the %s for this side of the mixed tag" % ("man" if slot_gender == "Male" else "woman")
			change_button.pressed.connect(_open_slot_picker.bind(side_index, slot))
			change_button.mouse_entered.connect(_on_slot_focus.bind(side_index, slot, change_button))
			change_button.mouse_exited.connect(_on_slot_unfocus.bind(change_button))
			change_button.focus_entered.connect(_on_slot_focus.bind(side_index, slot, change_button))
			slot_box.add_child(change_button)
			# Default to distinct healthy wrestlers, in roster order (or the first on the roster if nobody is healthy). A gendered slot with nobody
			# of that gender free falls back to anyone (validate then says what's missing).
			var pool_key: String = slot_gender if healthy_by_gender.has(slot_gender) and not (healthy_by_gender[slot_gender] as Array[int]).is_empty() else ""
			var pool: Array[int] = healthy_by_gender[pool_key]
			var taken_count: int = int(next_pick.get(pool_key, 0))
			if not pool.is_empty():
				side_picks.append(GameState.roster[pool[taken_count % pool.size()]])
			else:
				side_picks.append(GameState.roster[0] if not GameState.roster.is_empty() else null)
			next_pick[pool_key] = taken_count + 1
			var fall_button := Button.new()
			fall_button.text = "Takes the fall"
			fall_button.toggle_mode = true
			fall_button.visible = false
			fall_button.tooltip_text = "This wrestler is the one pinned or submitted. The other losers were never beaten."
			fall_button.pressed.connect(_on_fall_pressed.bind(side_index, slot))
			slot_box.add_child(fall_button)
			column.add_child(slot_box)
			side_cards.append(card_button)
			side_falls.append(fall_button)
		_slot_picks.append(side_picks)
		_slot_cards.append(side_cards)
		_fall_buttons.append(side_falls)
		columns.add_child(card)
	_sides_box.add_child(columns)


## Can this wrestler work the show without being a guest from another brand? (Always yes with no show or no brands.)
func _belongs(w: Wrestler) -> bool:
	return _show == null or Brands.belongs_on(w, _show)


## How a wrestler reads in a list: a gold star for a champion, name, what keeps them from working, and (on a branded show) their brand if they are a guest.
func _describe(w: Wrestler) -> String:
	var text: String = ("★ " if _is_champion(w) else "") + w.wrestler_name
	if w.is_female():
		text += " (W)"
	if w.is_injured:
		text += " (Injured)"
	elif w.is_resting:
		text += " (Resting)"
	elif Alignment.is_repackaging(w):
		text += " (Repackaging)"
	elif Resistance.is_walked_out(w):
		text += " (Walked out)"
	elif Discipline.is_suspended(w):
		text += " (Suspended)"
	if not _belongs(w):
		text += " [%s]" % w.brand
	return text


## "Fill from" a tag team / stable (or a stable storyline's side - phase 67): put its members into the side's first slots.
func _on_fill_selected(index: int, fill: OptionButton, fills: Array, side_index: int) -> void:
	if index <= 0:
		return
	var names: Array = fills[index - 1]["names"]
	var picks: Array = _slot_picks[side_index]
	for i in range(mini(names.size(), picks.size())):
		var member: Wrestler = GameState.get_wrestler_by_name(String(names[i]))
		if member != null:
			picks[i] = member
	# A mixed tag team drops into a Mixed Tag Team man first, woman second.
	if _selected_format() == MatchTypes.MIXED_TAG:
		picks.sort_custom(func(a, b): return a != null and a.gender == "Male" and (b == null or b.gender != "Male"))
	fill.select(0)
	_on_selection_changed()


func _on_selection_changed() -> void:
	if _building:
		return
	_refresh_winner()
	_refresh_interferers()
	_refresh_lumberjacks()
	_refresh_crowd_plan()
	_refresh_farewell()
	_refresh_hints()
	_refresh_roster_selector()


# --- Worker pickers -------------------------------------------------------------------------------------

## Who fills a slot, by name ("" if nobody does).
func _pick_name(side_index: int, slot: int) -> String:
	var w: Wrestler = _slot_picks[side_index][slot]
	return w.wrestler_name if w != null else ""


## Is the "Hide wrestlers already booked tonight" toggle keeping this wrestler out of the pickers?
func _hides_booked(w: Wrestler) -> bool:
	return _hide_booked_check != null and _hide_booked_check.button_pressed and _booked_names.has(w.wrestler_name)


## Who can fill a slot: wrestlers who can work tonight (see _can_work - on a branded show, guests from other brands are listed after its
## own, badged by the picker) and aren't already in another slot of this match or (with the toggle on) booked elsewhere tonight - and, in
## a Mixed Tag Team, of the slot's gender. Whoever holds the slot now is always listed, so the picker opens on them.
func _slot_candidates(side_index: int, slot: int) -> Array[Wrestler]:
	var current: Wrestler = _slot_picks[side_index][slot]
	var gender: String = _slot_gender(side_index, slot)
	var taken: Array = []
	for other_side in range(_slot_picks.size()):
		for other_slot in range(_slot_picks[other_side].size()):
			if other_side != side_index or other_slot != slot:
				taken.append(_slot_picks[other_side][other_slot])
	var candidates: Array[Wrestler] = []
	for w in GameState.roster:
		if w == current or (_can_work(w) and not taken.has(w) and not _hides_booked(w) and (gender == "" or w.gender == gender)):
			candidates.append(w)
	return _guests_last(candidates)


## Which gender a slot takes: in a Mixed Tag Team the first slot of each side is the man's and the second the woman's ("" = anyone - every
## other format, where the intergender policy is enforced by MatchTypes.validate and explained in the hints).
func _slot_gender(_side_index: int, slot: int) -> String:
	if _format_dropdown == null or _format_names.is_empty() or _selected_format() != MatchTypes.MIXED_TAG:
		return ""
	return "Male" if slot == 0 else "Female"


## A "Change Wrestler" button was clicked: opens the worker picker for that slot. The picker's warnings are made against the
## first wrestler on the opposing side (side 2 for side 1, side 1 for everyone else).
func _open_slot_picker(side_index: int, slot: int) -> void:
	if side_index < 0 or side_index >= _slot_picks.size() or slot < 0 or slot >= _slot_picks[side_index].size():
		return
	_hover_timer.stop()
	_hover_card.hide_card()
	_hover_target = null
	# (Phase 88) On the page the slot becomes the roster selector's target instead.
	if page_mode and _roster_selector != null:
		_set_active_slot(side_index, slot)
		return
	var opposing: int = 1 if side_index == 0 else 0
	var against: Wrestler = _slot_picks[opposing][0] if opposing < _slot_picks.size() and not _slot_picks[opposing].is_empty() else null
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.guest_show = _show
	# (Phase 84) Who would refuse this stipulation.
	picker.boundary_keys = MatchTypes.get_stip_boundaries(_selected_stip())
	picker.worker_chosen.connect(_on_slot_worker_chosen.bind(side_index, slot))
	var slot_gender: String = _slot_gender(side_index, slot)
	var picker_title: String = "Select Wrestler for Side %d, Slot %d" % [side_index + 1, slot + 1]
	if slot_gender != "":
		picker_title = "Select the %s for Side %d" % ["Man" if slot_gender == "Male" else "Woman", side_index + 1]
	picker.open(_slot_candidates(side_index, slot), _slot_picks[side_index][slot], picker_title, against)


func _on_slot_worker_chosen(w: Wrestler, side_index: int, slot: int) -> void:
	if side_index >= _slot_picks.size() or slot >= _slot_picks[side_index].size():
		return
	# (Phase 68) A tournament side decided on the night can't be filled by hand.
	var tbd: String = _tbd_side_text(side_index)
	if tbd != "":
		UIManager.show_toast("That side is the %s: it is decided on the night." % tbd.to_lower(), true)
		return
	_slot_picks[side_index][slot] = w
	_on_selection_changed()


## "Add Entrants..." in a crowd match: a worker picker of the free wrestlers not yet entered. Each pick adds them and reopens the
## picker (quietly, `reopening`) so a field can be filled in one go; Back stops, and so does a full field.
func _open_entrant_picker(reopening: bool = false) -> void:
	if _royal_list == null:
		return
	# (Phase 88) On the page the roster selector adds entrants.
	if page_mode and _roster_selector != null:
		_active_side = ENTRANTS_TARGET
		_refresh_roster_selector()
		return
	var royal: Dictionary = MatchTypes.get_format(_selected_format())["royal"]
	var entered: int = _royal_list.get_selected_items().size()
	if entered >= int(royal["max"]):
		if not reopening:
			UIManager.show_toast("The field is full (%d entrants). Click a name in the list to take someone out first." % int(royal["max"]))
		return
	var candidates: Array[Wrestler] = []
	for i in range(GameState.roster.size()):
		var w: Wrestler = GameState.roster[i]
		if not _royal_list.is_selected(i) and _can_work(w) and not _hides_booked(w):
			candidates.append(w)
	if candidates.is_empty():
		if not reopening:
			UIManager.show_toast("Nobody else is free to enter.")
		return
	candidates = _guests_last(candidates)
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.guest_show = _show
	picker.boundary_keys = MatchTypes.get_stip_boundaries(_selected_stip())
	picker.worker_chosen.connect(_on_entrant_chosen)
	picker.open(candidates, null, "Add Entrant %d (%d to %d)" % [entered + 1, int(royal["min"]), int(royal["max"])])


func _on_entrant_chosen(w: Wrestler) -> void:
	var roster_index: int = GameState.roster.find(w)
	if _royal_list == null or roster_index < 0:
		return
	_royal_list.select(roster_index, false)
	_on_selection_changed()
	_open_entrant_picker.call_deferred(true)


## The Interferer slot was clicked: a worker picker of who could get involved (see _refresh_interferers).
func _open_interferer_picker() -> void:
	var candidates: Array[Wrestler] = _interferer_candidates()
	if candidates.is_empty():
		return
	# (After phase 89) On the page the roster on the right lists them instead of a pop-up.
	if page_mode and _roster_selector != null:
		_target_outsider(INTERFERER_TARGET)
		return
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.worker_chosen.connect(_set_interferer)
	picker.open(candidates, GameState.get_wrestler_by_name(_interferer) if _interferer != "" else null, "Select Interferer")


func _interferer_candidates() -> Array[Wrestler]:
	var candidates: Array[Wrestler] = []
	for wrestler_name in _interferers:
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w != null:
			candidates.append(w)
	return candidates


func _set_interferer(w: Wrestler) -> void:
	_interferer = w.wrestler_name
	_refresh_interferer_button()
	_refresh_hints()


func _refresh_interferer_button() -> void:
	if _interferer_button == null:
		return
	if _interferer == "":
		if page_mode:
			_interferer_button.text = "Anyone (drag here)" if not _interferers.is_empty() else "Anyone (unnamed)"
		else:
			_interferer_button.text = "Anyone (unnamed)..." if not _interferers.is_empty() else "Anyone (unnamed)"
	else:
		var w: Wrestler = GameState.get_wrestler_by_name(_interferer)
		_interferer_button.text = ("★ " if w != null and _is_champion(w) else "") + (w.get_display_name() if w != null else _interferer)
	_interferer_button.disabled = _interferers.is_empty()
	_interferer_clear.visible = _interferer != ""


# --- Winner and fall ------------------------------------------------------------------------------------

## A card was clicked: its side goes over.
func _on_card_pressed(side_index: int) -> void:
	_winner_side = side_index
	_refresh_winner()
	_refresh_hints()


func _on_fall_pressed(side_index: int, slot: int) -> void:
	_fall_by = _pick_name(side_index, slot)
	_refresh_winner()


## Three or more sides in a match that isn't a crowd match.
func _is_multi_way() -> bool:
	return _royal_list == null and _slot_picks.size() >= 3


## Keeps the winner (and, in a multi-way match, the man who takes the fall) valid, and redraws the cards.
func _refresh_winner() -> void:
	if _royal_list != null:
		var names: Array[String] = []
		for index in _royal_list.get_selected_items():
			names.append(GameState.roster[index].wrestler_name)
		if not names.has(_royal_winner):
			_royal_winner = names[0] if not names.is_empty() else ""
		_royal_winner_names = names
		_royal_winner_dropdown.clear()
		for wrestler_name in names:
			_royal_winner_dropdown.add_item(("★ " if _is_champion(GameState.get_wrestler_by_name(wrestler_name)) else "") + Personas.display(wrestler_name))
		_royal_winner_dropdown.select(names.find(_royal_winner))
		_royal_winner_dropdown.disabled = names.is_empty()
		return
	if _slot_picks.is_empty():
		return
	_winner_side = clampi(_winner_side, 0, _slot_picks.size() - 1)
	# A Time-Limit Draw is booked deliberately to have no winner: nobody's card goes gold, and clicking one does nothing.
	var draw_finish: bool = MatchTypes.is_draw_finish(_selected_finish())
	# The man who takes the fall must be on a losing side.
	var losers: Array[String] = []
	for side_index in range(_slot_picks.size()):
		if side_index == _winner_side:
			continue
		for slot in range(_slot_picks[side_index].size()):
			losers.append(_pick_name(side_index, slot))
	if not losers.has(_fall_by):
		_fall_by = losers[0] if not losers.is_empty() else ""
	var multi_way: bool = _is_multi_way()
	for side_index in range(_slot_cards.size()):
		for slot in range(_slot_cards[side_index].size()):
			var w: Wrestler = _slot_picks[side_index][slot]
			var winner: bool = side_index == _winner_side and not draw_finish
			var button: Button = _slot_cards[side_index][slot]
			var champion: bool = w != null and _is_champion(w)
			var status: String = "DRAW" if draw_finish else ("WINNER" if winner else (w.disposition if w != null else ""))
			# (Phase 68) A one-night tournament side still to be decided reads "Winner of Semi Final 1".
			var tbd: String = _tbd_side_text(side_index)
			button.text = "%s%s\n%s" % ["★ " if champion else "", w.get_display_name() if w != null else (tbd if tbd != "" else "(nobody)"), status]
			_style_card(button, winner, champion)
			# (On the page a card still selects its slot in a draw; only the Winner buttons are off.)
			button.disabled = draw_finish and not page_mode
			# (Phase 88) The slot the page's roster selector is filling has a teal outline.
			if page_mode and side_index == _active_side and slot == _active_slot:
				button.add_theme_stylebox_override("normal", UITheme.box(Color(UITheme.TEAL.r, UITheme.TEAL.g, UITheme.TEAL.b, 0.16) if not winner else Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.20), 10, UITheme.TEAL, 3, 12, 8))
			var fall_button: Button = _fall_buttons[side_index][slot]
			fall_button.visible = multi_way and not winner
			fall_button.button_pressed = multi_way and not winner and w != null and w.wrestler_name == _fall_by
	# The page's Winner buttons: gold on the side that goes over.
	for side_index in range(_winner_buttons.size()):
		var winner_button: Button = _winner_buttons[side_index]
		var is_winner: bool = side_index == _winner_side and not draw_finish
		winner_button.text = "★ Winner" if is_winner else "Make winner"
		winner_button.disabled = draw_finish
		if is_winner:
			UITheme.make_primary(winner_button)
		else:
			winner_button.theme_type_variation = ""
	_winner_hint.text = _winner_hint_base + (" This ends in a time-limit draw: nobody is picked as the winner." if draw_finish else "")


## A card: a bordered box, gold when it is the winner, with a gold name for a champion.
func _style_card(button: Button, winner: bool, champion: bool = false) -> void:
	var fill: Color = Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.20) if winner else UITheme.BG_CARD
	var border: Color = UITheme.GOLD if winner else UITheme.BORDER
	var width: int = 2 if winner else 1
	button.add_theme_stylebox_override("normal", UITheme.box(fill, UITheme.RADIUS_CONTROL, border, width, 12, 8))
	button.add_theme_stylebox_override("hover", UITheme.box(fill.lightened(0.08), UITheme.RADIUS_CONTROL, UITheme.GOLD_LIGHT, 2, 12, 8))
	button.add_theme_stylebox_override("pressed", UITheme.box(fill, UITheme.RADIUS_CONTROL, border, width, 12, 8))
	button.add_theme_color_override("font_color", UITheme.GOLD_LIGHT if champion or winner else UITheme.TEXT)
	button.add_theme_color_override("font_hover_color", UITheme.GOLD_LIGHT)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


# --- How it is worked and how it ends ------------------------------------------------------------

func _selected_directive() -> String:
	var index: int = _directive_dropdown.get_selected() if _directive_dropdown != null else -1
	return _directives[index] if index >= 0 and index < _directives.size() else MatchTypes.DEFAULT_DIRECTIVE


func _selected_finish() -> String:
	var index: int = _finish_dropdown.get_selected() if _finish_dropdown != null else -1
	return _finishes[index] if index >= 0 and index < _finishes.size() else MatchTypes.DEFAULT_FINISH


## Fills the "Worked as" list with what this match type allows (a squash needs exactly two sides), keeping the choice if it still fits.
func _refresh_directives() -> void:
	var previous: String = _selected_directive()
	_directives = MatchTypes.get_allowed_directives(_selected_format())
	_directive_dropdown.clear()
	for directive_name in _directives:
		_directive_dropdown.add_item(directive_name)
	var keep: int = _directives.find(previous)
	_directive_dropdown.select(keep if keep >= 0 else 0)
	_directive_dropdown.disabled = _directives.size() <= 1
	_apply_directive()


## Fills the "Finish" list with the endings this match type and stipulation allow, keeping the choice if it still fits.
func _refresh_finishes() -> void:
	var previous: String = _selected_finish()
	_finishes = MatchTypes.get_allowed_finishes(_selected_format(), _selected_stip())
	# (Phase 78) A commentary distraction needs someone at the desk.
	if _guest == "":
		_finishes.erase(MatchTypes.COMMENTARY_DISTRACTION)
	# A knockout tournament bout needs a winner (phase 55): no time-limit draw.
	if not _tournament_bout.is_empty() and not Tournaments.allows_draw(Tournaments.find_by_id(String(_tournament_bout["id"])), int(_tournament_bout["index"])):
		for finish_name in _finishes.duplicate():
			if MatchTypes.is_draw_finish(finish_name):
				_finishes.erase(finish_name)
	_finish_dropdown.clear()
	for finish_name in _finishes:
		_finish_dropdown.add_item(finish_name)
	var keep: int = _finishes.find(previous)
	_finish_dropdown.select(keep if keep >= 0 else 0)
	_finish_dropdown.disabled = _finishes.size() <= 1
	_refresh_interferers()


func _on_stip_changed() -> void:
	_refresh_briefcase_target()
	_refresh_lumberjacks()
	_apply_directive()
	_refresh_finishes()
	_refresh_description()


## Shows the Target Title picker only for a Briefcase Ladder match, listing "Any Singles Championship" then every active singles title
## (keeping the choice if it's still there).
func _refresh_briefcase_target() -> void:
	if _briefcase_dropdown == null:
		return
	var wanted: bool = _selected_stip() == MatchTypes.BRIEFCASE_STIP
	_briefcase_label.visible = wanted
	_briefcase_dropdown.visible = wanted
	if not wanted:
		return
	var previous: String = _selected_briefcase_target()
	_briefcase_targets = [MatchTypes.BRIEFCASE_ANY]
	_briefcase_dropdown.clear()
	_briefcase_dropdown.add_item("Any Singles Championship")
	for title in GameState.titles:
		if title.is_active and not title.is_team_title():
			_briefcase_targets.append(title.title_name)
			_briefcase_dropdown.add_item(title.title_name)
	var keep: int = _briefcase_targets.find(previous)
	_briefcase_dropdown.select(keep if keep >= 0 else 0)


## The chosen briefcase target (MatchTypes.BRIEFCASE_ANY when nothing is chosen).
func _selected_briefcase_target() -> String:
	if _briefcase_dropdown == null or _briefcase_dropdown.get_selected() < 0 or _briefcase_dropdown.get_selected() >= _briefcase_targets.size():
		return MatchTypes.BRIEFCASE_ANY
	return _briefcase_targets[_briefcase_dropdown.get_selected()]


## Adds what a booked match carries beyond MatchTypes.make: a Briefcase Ladder's target, and (editing a briefcase cash-in) the cash-in
## keys, so the edit doesn't turn it into an ordinary title match.
func _add_briefcase_keys(match_data: Dictionary) -> void:
	if _selected_stip() == MatchTypes.BRIEFCASE_STIP:
		match_data["briefcase_target"] = _selected_briefcase_target()
	for key in ["cash_in", "cash_in_briefcase"]:
		if _editing.has(key):
			match_data[key] = _editing[key]


# --- Lumberjacks (phase 54) ------------------------------------------------------------------------------

## A Lumberjack match's lumberjacks go on the match (only when there are some: none named means unnamed extras).
func _add_lumberjack_keys(match_data: Dictionary) -> void:
	if _selected_stip() == MatchTypes.LUMBERJACK_STIP and not _lumberjacks.is_empty():
		match_data["lumberjacks"] = _lumberjacks.duplicate()


## Shows the Lumberjacks section only for a Lumberjack match, drops anyone since put in the match (or gone from the roster), and redraws the
## chips and the caption.
func _refresh_lumberjacks() -> void:
	if _lumberjack_box == null:
		return
	var wanted: bool = _selected_stip() == MatchTypes.LUMBERJACK_STIP
	_lumberjack_box.visible = wanted
	if not wanted:
		# (After phase 89) No longer a Lumberjack match: the page's selector leaves the ringside tick list.
		if _active_side == LUMBERJACK_TARGET:
			_set_default_target()
		return
	var in_match: Array[String] = MatchTypes.get_participants({"sides": _current_sides()})
	var kept: Array[String] = []
	for lumberjack_name in _lumberjacks:
		if GameState.get_wrestler_by_name(lumberjack_name) != null and not in_match.has(lumberjack_name) and not kept.has(lumberjack_name):
			kept.append(lumberjack_name)
	_lumberjacks = kept
	for child in _lumberjack_flow.get_children():
		_lumberjack_flow.remove_child(child)
		child.queue_free()
	for lumberjack_name in _lumberjacks:
		var w: Wrestler = GameState.get_wrestler_by_name(lumberjack_name)
		var chip := Button.new()
		chip.text = "%s%s  ×" % ["★ " if _is_champion(w) else "", w.get_display_name()]
		var problem: String = MatchTypes.get_ringside_problem(w)
		chip.tooltip_text = ("Can't work ringside: %s. " % problem if problem != "" else "") + "Click to take them away from ringside."
		if problem != "":
			chip.add_theme_color_override("font_color", UITheme.RED)
		chip.pressed.connect(_remove_lumberjack.bind(lumberjack_name))
		_lumberjack_flow.add_child(chip)
	if _lumberjacks.is_empty():
		_lumberjack_caption.text = "Lumberjacks: nobody named - unnamed extras will surround the ring (no ringside brawls, no extra heat)."
	else:
		_lumberjack_caption.text = "Lumberjacks: %d at ringside (up to %d). Brawlers, and anyone with a score to settle with the wrestlers, make trouble - and heat - and keep the match from running away from anyone." % [_lumberjacks.size(), MatchTypes.LUMBERJACKS_MAX]
	# (After phase 89) The page's tick list follows the chips (a chip's × or Fill Ringside changes who is ticked).
	if page_mode and _active_side == LUMBERJACK_TARGET:
		_refresh_roster_selector()


## Who could stand at ringside: fit to work (see MatchTypes.get_ringside_problem), able to work this show (its brand), not in this match, not
## already a lumberjack, and not wrestling elsewhere on this card.
func _lumberjack_candidates() -> Array[Wrestler]:
	var in_match: Array[String] = MatchTypes.get_participants({"sides": _current_sides()})
	var wrestling_tonight: Array[String] = MatchTypes.get_show_wrestlers(_show, _editing)
	var candidates: Array[Wrestler] = []
	for w in GameState.roster:
		if MatchTypes.get_ringside_problem(w) != "" or not _belongs(w):
			continue
		if in_match.has(w.wrestler_name) or _lumberjacks.has(w.wrestler_name) or wrestling_tonight.has(w.wrestler_name):
			continue
		candidates.append(w)
	return candidates


## (After phase 89) The lumberjacks button: on the page it turns the roster selector into a ringside tick list (or, pressed again - "Done" -
## goes back to the slots); in the overlay it opens the worker picker as before.
func _on_add_lumberjacks_pressed() -> void:
	if not page_mode:
		_open_lumberjack_picker()
		return
	if _active_side == LUMBERJACK_TARGET:
		_return_to_slot()
	else:
		_target_outsider(LUMBERJACK_TARGET)


## "Add Lumberjacks...": a worker picker of who could stand at ringside. Each pick adds them and reopens the picker (quietly, `reopening`); Back
## stops, and so does a full ringside.
func _open_lumberjack_picker(reopening: bool = false) -> void:
	if _lumberjacks.size() >= MatchTypes.LUMBERJACKS_MAX:
		if not reopening:
			UIManager.show_toast("Ringside is full (%d lumberjacks). Click a lumberjack to take them away first." % MatchTypes.LUMBERJACKS_MAX)
		return
	var candidates: Array[Wrestler] = _lumberjack_candidates()
	if candidates.is_empty():
		if not reopening:
			UIManager.show_toast("Nobody else is free to stand at ringside.")
		return
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.worker_chosen.connect(_on_lumberjack_chosen)
	picker.open(candidates, null, "Add Lumberjack %d (up to %d)" % [_lumberjacks.size() + 1, MatchTypes.LUMBERJACKS_MAX])


func _on_lumberjack_chosen(w: Wrestler) -> void:
	if w == null or _lumberjacks.has(w.wrestler_name):
		return
	_lumberjacks.append(w.wrestler_name)
	_refresh_lumberjacks()
	_refresh_hints()
	_open_lumberjack_picker.call_deferred(true)


## "Fill Ringside": tops ringside up to LUMBERJACKS_SUGGESTED with the best available brawlers.
func _fill_lumberjacks() -> void:
	var candidates: Array[Wrestler] = _lumberjack_candidates()
	candidates.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.brawling > b.brawling)
	for w in candidates:
		if _lumberjacks.size() >= MatchTypes.LUMBERJACKS_SUGGESTED:
			break
		_lumberjacks.append(w.wrestler_name)
	if candidates.is_empty():
		UIManager.show_toast("Nobody else is free to stand at ringside.")
	_refresh_lumberjacks()
	_refresh_hints()


func _remove_lumberjack(lumberjack_name: String) -> void:
	_lumberjacks.erase(lumberjack_name)
	_refresh_lumberjacks()
	_refresh_hints()


## The builder's word on the lumberjacks: who has a score to settle with someone in the ring, and whether ringside is a rough crowd.
func _lumberjack_hints(sides: Array) -> Array[String]:
	var hints: Array[String] = []
	if _lumberjacks.is_empty():
		return hints
	var in_match: Array[String] = MatchTypes.get_participants({"sides": sides})
	var brawlers: int = 0
	for lumberjack_name in _lumberjacks:
		var w: Wrestler = GameState.get_wrestler_by_name(lumberjack_name)
		if w == null:
			continue
		if w.brawling >= MatchEngine.LUMBERJACK_BRAWLER:
			brawlers += 1
		for wrestler_name in in_match:
			if Relationships.get_bond(w, wrestler_name) <= MatchEngine.LUMBERJACK_GRUDGE_BOND:
				hints.append("%s has a score to settle with %s - expect trouble at ringside." % [w.get_display_name(), Personas.display(wrestler_name)])
				break
	if brawlers > 0:
		hints.append("A rough crowd at ringside: the brawlers will keep the fans heated." if brawlers >= 3 else "A brawler or two at ringside will stir things up.")
	return hints


# --- Tournament bouts (phase 55) --------------------------------------------------------------------------

## A bout was picked from the Tournament Bout dropdown (item 0 is "None").
func _on_tournament_bout_selected(item: int) -> void:
	if _building:
		return
	_apply_tournament_bout(item - 1)


## Sets the match up as bout `choice` of _tournament_bouts (-1: back to an ordinary match): a Singles match of its two wrestlers under
## Standard rules, the first of them booked to win, with the match type locked.
func _apply_tournament_bout(choice: int) -> void:
	if choice < 0 or choice >= _tournament_bouts.size():
		_tournament_bout = {}
		_format_dropdown.disabled = false
		_refresh_finishes()
		_refresh_description()
		return
	var entry: Dictionary = _tournament_bouts[choice]
	var tournament: Tournament = entry["tournament"]
	var bout: Dictionary = tournament.bracket_matches[int(entry["index"])]
	_tournament_bout = {"id": tournament.tournament_id, "index": int(entry["index"])}
	var singles: int = _format_names.find("Singles")
	_format_dropdown.select(_format_dropdown.get_item_index(singles))
	_on_format_changed()
	var standard: int = _stips.find("Standard")
	if standard >= 0 and _stip_dropdown.get_selected() != standard:
		_stip_dropdown.select(standard)
		_on_stip_changed()
	_fill_bout_sides(bout)
	_winner_side = 0
	_format_dropdown.disabled = true
	_on_selection_changed()
	_refresh_description()


## Puts the bout's wrestlers in the two slots - (phase 68) and leaves a slot empty (null) where the bout's side is still to be decided, so
## it is booked as "Winner of Semi Final 1" and filled in on the night.
func _fill_bout_sides(bout: Dictionary) -> void:
	for side_index in range(mini(2, _slot_picks.size())):
		if _slot_picks[side_index].is_empty():
			continue
		var entrant: String = String(bout["sides"][side_index])
		var w: Wrestler = GameState.get_wrestler_by_name(entrant) if entrant != "" else null
		if w != null or entrant == "":
			_slot_picks[side_index][0] = w


## (Phase 68) "Winner of Semi Final 1" for a slot of the chosen tournament bout that is decided on the night ("" for any other slot).
func _tbd_side_text(side_index: int) -> String:
	if _tournament_bout.is_empty() or side_index < 0 or side_index > 1:
		return ""
	var tournament: Tournament = Tournaments.find_by_id(String(_tournament_bout["id"]))
	var index: int = int(_tournament_bout["index"])
	if tournament == null or index < 0 or index >= tournament.bracket_matches.size():
		return ""
	if String(tournament.bracket_matches[index]["sides"][side_index]) != "":
		return ""
	return Tournaments.describe_bout_side(tournament, index, side_index)


## (Phase 68) Is the chosen tournament bout's line-up still (partly) to be decided?
func _has_tbd_side() -> bool:
	return _tbd_side_text(0) != "" or _tbd_side_text(1) != ""


## The index in _tournament_bouts of the bout this match is (-1 if it isn't one, or that bout can't be booked any more).
func _find_tournament_choice(match_data: Dictionary) -> int:
	var tournament_id: String = MatchTypes.get_tournament_id(match_data)
	if tournament_id == "":
		return -1
	for i in range(_tournament_bouts.size()):
		var tournament: Tournament = _tournament_bouts[i]["tournament"]
		if tournament.tournament_id == tournament_id and int(_tournament_bouts[i]["index"]) == MatchTypes.get_tournament_match_index(match_data):
			return i
	return -1


## A tournament bout's keys go on the match (see MatchTypes.set_tournament_keys).
func _add_tournament_keys(match_data: Dictionary) -> void:
	if not _tournament_bout.is_empty():
		MatchTypes.set_tournament_keys(match_data, String(_tournament_bout["id"]), int(_tournament_bout["index"]))


## What rides on the chosen bout, for the hints ("" for an ordinary match).
func _tournament_hint() -> String:
	if _tournament_bout.is_empty():
		return ""
	var tournament: Tournament = Tournaments.find_by_id(String(_tournament_bout["id"]))
	if tournament == null:
		return ""
	return "%s. %s" % [Tournaments.describe_bout(tournament, int(_tournament_bout["index"])), Tournaments.describe_stakes(tournament, int(_tournament_bout["index"]))]


func _on_directive_changed() -> void:
	_apply_directive()
	_minutes_edited = false
	_refresh_default_minutes()
	_refresh_description()
	_refresh_forecast()


func _on_finish_changed() -> void:
	_refresh_interferers()
	_apply_finish_minutes()
	_refresh_winner()
	_refresh_description()
	_refresh_forecast()


## A directive can change what else is possible: a squash or a cool-down can't be for a title, and a squash is held to 2-4 minutes.
## (So can the stipulation: a Briefcase Ladder match is for a title SHOT, never a title.)
func _apply_directive() -> void:
	var info: Dictionary = MatchTypes.get_directive(_selected_directive())
	var no_title: bool = bool(info.get("no_title", false)) or (_dark_check != null and _dark_check.button_pressed) or bool(MatchTypes.get_stip(_selected_stip()).get("no_title", false))
	if _title_check != null:
		if no_title:
			_title_check.button_pressed = false
		_title_check.disabled = _titles.is_empty() or no_title
		_title_dropdown.disabled = not _title_check.button_pressed or _titles.is_empty()
	if _minutes_spin != null:
		_minutes_spin.min_value = int(info.get("min_minutes", Shows.MIN_MINUTES))
		_minutes_spin.max_value = int(info.get("max_minutes", Shows.MAX_MINUTES))


## Switching to a Time-Limit Draw needs at least DRAW_MIN_MINUTES: bump a too-short length up (never down - the player's own choice stands otherwise).
func _apply_finish_minutes() -> void:
	if _minutes_spin == null:
		return
	# (Phase 111: a No Contest is a "draw" too, but has no minimum.)
	if _selected_finish() == MatchTypes.TIME_LIMIT_DRAW and _minutes_spin.value < MatchTypes.DRAW_MIN_MINUTES and _minutes_spin.max_value >= MatchTypes.DRAW_MIN_MINUTES:
		_minutes_spin.value = MatchTypes.DRAW_MIN_MINUTES


## Shows the "By:" slot only for an interference finish (phase 78: "Caused By:" for a distraction or a backfired interference), and works
## out who it can be: the healthy roster wrestlers who aren't in the match (a distraction from the aisle doesn't need them fit - anyone in
## the building will do). Someone no longer eligible (they've since been put in the match) drops back to an unnamed outsider.
func _refresh_interferers() -> void:
	_refresh_guest()
	if _interferer_column == null:
		return
	var finish_name: String = _selected_finish()
	var wanted: bool = finish_name == MatchTypes.INTERFERENCE or MatchTypes.finish_has_cause(finish_name)
	_interferer_column.visible = wanted
	if not wanted:
		# (After phase 89) The finish no longer has a "By": the page's selector goes back to the slot it was on.
		if _active_side == INTERFERER_TARGET:
			_return_to_slot()
		return
	var distraction: bool = finish_name == MatchTypes.DISTRACTION
	_interferer_caption.text = "BY" if finish_name == MatchTypes.INTERFERENCE else "CAUSED BY"
	var in_match: Array[String] = MatchTypes.get_participants({"sides": _current_sides()})
	_interferers = []
	for w in GameState.roster:
		if in_match.has(w.wrestler_name) or Resistance.is_walked_out(w) or Discipline.is_suspended(w) or Alignment.is_repackaging(w) or not _belongs(w):
			continue
		if not distraction and (w.is_injured or w.is_resting or Storylines.is_written_off(w)):
			continue
		_interferers.append(w.wrestler_name)
	if not _interferers.has(_interferer):
		_interferer = ""
	_refresh_interferer_button()


## (Phase 78) Drops a guest commentator who has since been put in the match (or can't appear), and redraws the slot.
func _refresh_guest() -> void:
	if _guest_button == null:
		return
	if _guest != "" and MatchTypes.check_outsider(_guest, {"sides": _current_sides()}, "guest commentator") != "":
		_guest = ""
	var w: Wrestler = GameState.get_wrestler_by_name(_guest) if _guest != "" else null
	_guest_button.text = w.get_display_name() if w != null else ("None - drag here or click" if page_mode else "None - pick a wrestler...")
	_guest_clear.visible = _guest != ""


## (Phase 78) The Guest Commentator slot was clicked: anyone on the roster in the building who isn't in the match (and on the show's brand).
func _open_guest_picker() -> void:
	var candidates: Array[Wrestler] = _guest_candidates()
	if candidates.is_empty():
		return
	# (After phase 89) On the page the roster on the right lists them instead of a pop-up.
	if page_mode and _roster_selector != null:
		_target_outsider(GUEST_TARGET)
		return
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.worker_chosen.connect(func(w: Wrestler):
		_guest = w.wrestler_name
		_on_guest_changed()
	)
	picker.open(candidates, GameState.get_wrestler_by_name(_guest) if _guest != "" else null, "Select Guest Commentator")


## A guest commentator came or went: the Commentary Distraction finish follows them.
func _on_guest_changed() -> void:
	_refresh_guest()
	_refresh_finishes()
	_refresh_description()
	_refresh_hints()


## (Phase 78) The phase 78 keys a built match carries: who caused a distraction / backfire, and the guest commentator.
## (Phase 85: and the special guest referee, with their bias unless it's left to their own leanings.)
func _add_booth_keys(match_data: Dictionary) -> void:
	if MatchTypes.finish_has_cause(_selected_finish()) and _interferer != "":
		match_data["distractor"] = _interferer
	if _guest != "":
		match_data["guest_commentator"] = _guest
	if _referee != "":
		match_data["guest_referee"] = _referee
		match _ref_bias.selected:
			1:
				match_data["ref_bias"] = MatchTypes.REF_BIAS_NEUTRAL
			2:
				match_data["ref_bias"] = MatchTypes.REF_BIAS_SIDE_1
			3:
				match_data["ref_bias"] = MatchTypes.REF_BIAS_SIDE_2


## (Phase 85) Drops a guest referee who has since been put in the match (or can't appear) and redraws the row: the button names a
## wrestler referee, the drop-down a staff one; the bias is only offered for a two-sided match.
func _refresh_referee() -> void:
	if _ref_button == null:
		return
	var sides: Array = _current_sides()
	if _referee != "" and MatchTypes.check_guest_referee(_referee, {"sides": sides}) != "":
		_referee = ""
	var w: Wrestler = GameState.get_wrestler_by_name(_referee) if _referee != "" else null
	_ref_button.text = w.get_display_name() if w != null else ("Drag a wrestler here or click" if page_mode else "Assign Guest Ref...")
	_ref_staff.select(maxi(_ref_staff_names.find(_referee), 0))
	_ref_clear.visible = _referee != ""
	_ref_bias.visible = _referee != "" and _royal_list == null and sides.size() == 2
	if not _ref_bias.visible:
		_ref_bias.select(0)


## (Phase 85) "Assign Guest Ref...": any wrestler not in the match who can appear (and belongs on the show).
func _open_ref_picker() -> void:
	var candidates: Array[Wrestler] = _referee_candidates()
	if candidates.is_empty():
		return
	# (After phase 89) On the page the roster on the right lists them instead of a pop-up.
	if page_mode and _roster_selector != null:
		_target_outsider(REFEREE_TARGET)
		return
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.guest_show = _show
	picker.worker_chosen.connect(func(w: Wrestler):
		_referee = w.wrestler_name
		_on_referee_changed()
	)
	picker.open(candidates, GameState.get_wrestler_by_name(_referee) if _referee != "" else null, "Select Special Guest Referee")


func _on_referee_changed() -> void:
	_refresh_referee()
	_refresh_hints()


## Who can be the guest commentator: anyone on the roster in the building who isn't in the match (and on the show's brand).
func _guest_candidates() -> Array[Wrestler]:
	var sides: Array = _current_sides()
	var candidates: Array[Wrestler] = []
	for w in GameState.roster:
		if MatchTypes.check_outsider(w.wrestler_name, {"sides": sides}, "guest commentator") == "" and _belongs(w):
			candidates.append(w)
	return candidates


## Who can be the special guest referee: any wrestler not in the match who can appear (and belongs on the show).
func _referee_candidates() -> Array[Wrestler]:
	var sides: Array = _current_sides()
	var candidates: Array[Wrestler] = []
	for w in GameState.roster:
		if MatchTypes.check_guest_referee(w.wrestler_name, {"sides": sides}) == "" and _belongs(w):
			candidates.append(w)
	return candidates


## (After phase 89) Points the page's roster selector at the guest commentator or special referee slot; the slot it was filling is
## remembered and becomes active again once someone is picked.
func _target_outsider(target: int) -> void:
	if _active_side >= 0:
		_return_side = _active_side
		_return_slot = _active_slot
	elif _active_side == ENTRANTS_TARGET:
		_return_side = ENTRANTS_TARGET
	_active_side = target
	_active_slot = -1
	_refresh_roster_selector()
	_refresh_winner()


## Back to the slot (or crowd field) the selector was on before the guest commentator / referee was picked.
func _return_to_slot() -> void:
	if _return_side == ENTRANTS_TARGET and _royal_list != null:
		_active_side = ENTRANTS_TARGET
		_active_slot = -1
		_refresh_roster_selector()
	elif _return_side >= 0 and _return_side < _slot_picks.size() and _return_slot >= 0 and _return_slot < _slot_picks[_return_side].size():
		_set_active_slot(_return_side, _return_slot)
	else:
		_set_default_target()


# --- Drag and drop from the roster (after phase 89) -------------------------------------------------------

## Where a wrestler already is in this match, as (side, slot) - (-1, -1) if nowhere.
func _find_slot(w: Wrestler) -> Vector2i:
	for side_index in range(_slot_picks.size()):
		var slot: int = (_slot_picks[side_index] as Array).find(w)
		if slot >= 0:
			return Vector2i(side_index, slot)
	return Vector2i(-1, -1)


## Can a dragged roster row go into this slot? Anyone the slot's own list offers (_slot_candidates) - or someone already in the match,
## who swaps places with its holder (only between slots of the same gender in a Mixed Tag Team). Never a side decided on the night.
func _can_drop_on_slot(_at_position: Vector2, data: Variant, side_index: int, slot: int) -> bool:
	var w: Wrestler = RosterSelectorPanel.dragged_wrestler(data)
	if w == null or side_index >= _slot_picks.size() or slot >= _slot_picks[side_index].size():
		return false
	if _tbd_side_text(side_index) != "" or _slot_picks[side_index][slot] == w:
		return false
	var from: Vector2i = _find_slot(w)
	if from.x >= 0:
		return _tbd_side_text(from.x) == "" and _slot_gender(from.x, from.y) == _slot_gender(side_index, slot)
	return _slot_candidates(side_index, slot).has(w)


func _drop_on_slot(_at_position: Vector2, data: Variant, side_index: int, slot: int) -> void:
	if not _can_drop_on_slot(_at_position, data, side_index, slot):
		return
	var w: Wrestler = RosterSelectorPanel.dragged_wrestler(data)
	var from: Vector2i = _find_slot(w)
	if from.x >= 0:
		_slot_picks[from.x][from.y] = _slot_picks[side_index][slot]
	_slot_picks[side_index][slot] = w
	_on_selection_changed()
	_preview_worker(w)


## Can a dragged roster row fill one of the places around the match (`target`: the guest commentator, the special referee, the "By" of
## an interference finish, ringside in a Lumberjack match, or a crowd match's field)? The same people the selector would list for it.
func _can_drop_outsider(_at_position: Vector2, data: Variant, target: int) -> bool:
	var w: Wrestler = RosterSelectorPanel.dragged_wrestler(data)
	if w == null:
		return false
	match target:
		GUEST_TARGET:
			return _guest_button.is_visible_in_tree() and w.wrestler_name != _guest and _guest_candidates().has(w)
		REFEREE_TARGET:
			return _ref_button.is_visible_in_tree() and w.wrestler_name != _referee and _referee_candidates().has(w)
		INTERFERER_TARGET:
			return _interferer_column.is_visible_in_tree() and w.wrestler_name != _interferer and _interferers.has(w.wrestler_name)
		LUMBERJACK_TARGET:
			return _lumberjack_box.is_visible_in_tree() and _lumberjacks.size() < MatchTypes.LUMBERJACKS_MAX and _lumberjack_candidates().has(w)
		ENTRANTS_TARGET:
			if _royal_list == null:
				return false
			var roster_index: int = GameState.roster.find(w)
			var royal: Dictionary = MatchTypes.get_format(_selected_format())["royal"]
			return roster_index >= 0 and not _royal_list.is_selected(roster_index) and _can_work(w) and not _hides_booked(w) and _royal_list.get_selected_items().size() < int(royal["max"])
	return false


func _drop_outsider(_at_position: Vector2, data: Variant, target: int) -> void:
	if not _can_drop_outsider(_at_position, data, target):
		return
	var w: Wrestler = RosterSelectorPanel.dragged_wrestler(data)
	match target:
		GUEST_TARGET:
			_guest = w.wrestler_name
			_on_guest_changed()
		REFEREE_TARGET:
			_referee = w.wrestler_name
			_on_referee_changed()
		INTERFERER_TARGET:
			_set_interferer(w)
		LUMBERJACK_TARGET:
			_lumberjacks.append(w.wrestler_name)
			_refresh_lumberjacks()
			_refresh_hints()
		ENTRANTS_TARGET:
			_royal_list.select(GameState.roster.find(w), false)
			_on_selection_changed()
	# The selector was pointed at that very place: it has been filled, so back to the slot it came from.
	if _active_side == target and target != LUMBERJACK_TARGET and target != ENTRANTS_TARGET:
		_return_to_slot()
	else:
		_refresh_roster_selector()
	_preview_worker(w)


## NOTIFICATION_DRAG_BEGIN / _END reach every node while any drag is on: while a roster row is dragged, every place that would take that
## wrestler is outlined in teal, so it is plain where it can be dropped.
func _notification(what: int) -> void:
	if not page_mode:
		return
	if what == NOTIFICATION_DRAG_BEGIN:
		var data: Variant = get_viewport().gui_get_drag_data()
		if RosterSelectorPanel.dragged_wrestler(data) != null:
			_show_drop_marks(data)
	elif what == NOTIFICATION_DRAG_END:
		_clear_drop_marks()


func _show_drop_marks(data: Variant) -> void:
	_clear_drop_marks()
	for side_index in range(_slot_cards.size()):
		for slot in range(_slot_cards[side_index].size()):
			if _can_drop_on_slot(Vector2.ZERO, data, side_index, slot):
				_mark_drop_target(_slot_cards[side_index][slot])
	var outsiders: Dictionary = {GUEST_TARGET: _guest_button, REFEREE_TARGET: _ref_button, INTERFERER_TARGET: _interferer_button, LUMBERJACK_TARGET: _lumberjack_box, ENTRANTS_TARGET: _sides_box}
	for target in outsiders:
		if _can_drop_outsider(Vector2.ZERO, data, target):
			_mark_drop_target(outsiders[target])


## A teal outline laid over a drop target (a child drawn on top, ignoring the mouse so the drop still reaches the target).
func _mark_drop_target(target: Control) -> void:
	if target == null or not is_instance_valid(target):
		return
	var mark := Panel.new()
	mark.add_theme_stylebox_override("panel", UITheme.box(Color(UITheme.TEAL.r, UITheme.TEAL.g, UITheme.TEAL.b, 0.12), 8, UITheme.TEAL, 2))
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target.add_child(mark)
	# (A container would lay the mark out as one of its rows: top_level takes it out of the layout, sized over the target by hand.)
	if target is Container:
		mark.top_level = true
		_sync_mark(mark, target)
		# The container can still grow or move (a chip added, the column scrolled): the outline follows it.
		target.item_rect_changed.connect(_sync_mark.bind(mark, target))
	else:
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drop_marks.append(mark)


func _sync_mark(mark: Control, target: Control) -> void:
	if is_instance_valid(mark) and is_instance_valid(target):
		mark.global_position = target.global_position
		mark.size = target.size


func _clear_drop_marks() -> void:
	for mark in _drop_marks:
		if not is_instance_valid(mark):
			continue
		var target: Node = mark.get_parent()
		if target is Container and target.item_rect_changed.is_connected(_sync_mark.bind(mark, target)):
			target.item_rect_changed.disconnect(_sync_mark.bind(mark, target))
		mark.queue_free()
	_drop_marks.clear()


## (Phase 85) Conflicts of interest for the hints: a wrestler referee's enemies (a bad bond or a storyline) and friends in the match.
func _referee_hints(sides: Array) -> Array[String]:
	var notes: Array[String] = []
	var ref_wrestler: Wrestler = GameState.get_wrestler_by_name(_referee) if _referee != "" else null
	if ref_wrestler == null:
		return notes
	var feuding: Array[String] = []
	for story in Storylines.get_for_wrestler(_referee):
		feuding.append_array(story.participants)
	for side in sides:
		for name_text in side:
			if String(name_text) == "" or String(name_text) == _referee:
				continue
			var bond: int = Relationships.get_bond(ref_wrestler, String(name_text))
			if feuding.has(String(name_text)) or bond <= MatchEngine.REF_ENEMY_BOND:
				notes.append("Warning: %s is bitter enemies with %s!" % [ref_wrestler.get_display_name(), Personas.display(String(name_text))])
			elif bond >= MatchEngine.REF_FRIEND_BOND:
				notes.append("Note: %s is close to %s." % [ref_wrestler.get_display_name(), Personas.display(String(name_text))])
	return notes


# --- Reading the form --------------------------------------------------------------------------------

## The sides as arrays of wrestler names.
func _current_sides() -> Array:
	var sides: Array = []
	if _royal_list != null:
		for index in _royal_list.get_selected_items():
			sides.append([GameState.roster[index].wrestler_name])
	else:
		for side_index in range(_slot_picks.size()):
			var side: Array = []
			# (Phase 68) A tournament side decided on the night is booked empty (see Tournaments.is_unresolved).
			if _tbd_side_text(side_index) == "":
				for slot in range(_slot_picks[side_index].size()):
					side.append(_pick_name(side_index, slot))
			sides.append(side)
	return sides


## The index of the winning side in _current_sides().
func _winner_index() -> int:
	if _royal_list != null:
		var sides: Array = _current_sides()
		for i in range(sides.size()):
			if sides[i][0] == _royal_winner:
				return i
		return 0 if not sides.is_empty() else -1
	return _winner_side


## Puts the usual length for this format (a little longer for a title match) in the Length box,
## unless the player has already typed their own.
func _refresh_default_minutes() -> void:
	if _minutes_spin == null or _minutes_edited or _format_names.is_empty():
		return
	_setting_minutes = true
	var info: Dictionary = MatchTypes.get_directive(_selected_directive())
	_minutes_spin.value = int(info["default_minutes"]) if info.has("default_minutes") else Shows.get_default_match_minutes(MatchTypes.get_length_format(_selected_format()), _title_check.button_pressed)
	_setting_minutes = false


func _refresh_description() -> void:
	var format_name: String = _selected_format()
	var stip_name: String = _selected_stip()
	var format: Dictionary = MatchTypes.get_format(format_name)
	var lines: Array[String] = [format["blurb"]]
	if stip_name != "Standard" and not format.has("fixed_stip"):
		lines.append("%s: %s" % [stip_name, MatchTypes.get_stip(stip_name)["blurb"]])
	# (The directive's own description is the first sentence of the Effects line below.)
	var directive_name: String = _selected_directive()
	var finish_name: String = _selected_finish()
	if finish_name != MatchTypes.DEFAULT_FINISH:
		var finish_line: String = "%s: %s" % [finish_name, MatchTypes.get_finish(finish_name)["blurb"]]
		if _title_check != null and _title_check.button_pressed and not MatchTypes.finish_changes_title(finish_name):
			finish_line += " (The title won't change hands.)"
		lines.append(finish_line)
	# (describe_effects already ends its sentences with a full stop.)
	lines.append("Effects: %s" % MatchTypes.describe_effects(format_name, stip_name, directive_name, finish_name))
	_description_label.text = "\n".join(lines)
	_stip_dropdown.tooltip_text = MatchTypes.get_stip(stip_name)["blurb"]
	_refresh_hints()


## Green for a matchup the crowd will like (a first meeting, a rubber match), orange for a stale one, and dim otherwise.
func _advisory_color(sides: Array) -> Color:
	var kind: String = String(Matchups.classify(sides, _show.scheduled_total_days if _show != null else 0)["kind"])
	if kind == "first" or kind == "rubber":
		return UITheme.GREEN
	if kind == "stale":
		return UITheme.ORANGE
	return UITheme.TEXT_DIM


## The crowd's view of this matchup in plain words. First meetings, rubber matches and stale rematches get a scout's line; anything else keeps
## Matchups' head-to-head record with any star figures taken out.
func _scouting_text(sides: Array) -> String:
	var today: int = _show.scheduled_total_days if _show != null else 0
	match String(Matchups.classify(sides, today)["kind"]):
		"first":
			return "A fresh, first-time encounter that carries genuine novelty for the audience."
		"rubber":
			return "The series is level - the crowd is desperate to see this one settled once and for all."
		"stale":
			return "The crowd has seen this matchup frequently in recent weeks and may react with apathy."
	return _strip_star_figures(Matchups.head_to_head_text(sides, today))


## Removes rating figures such as "(+0.25★ crowd reaction)" or "-0.75★ crowd reaction" from a line.
func _strip_star_figures(text: String) -> String:
	var bracketed := RegEx.create_from_string("\\s*[\\(\\[][^\\)\\]]*★[^\\)\\]]*[\\)\\]]")
	text = bracketed.sub(text, "", true)
	var loose := RegEx.create_from_string("\\s*[,;:–\\-]?\\s*[+\\-−]?\\d+(\\.\\d+)?\\s*★[^.,;]*")
	text = loose.sub(text, "", true).strip_edges()
	return text if text != "" else " "


## Greys out the stipulations this show can't justify (MatchTypes.check_stipulation_allowed_for_show, phase 49), each with its reason as
## the item's tooltip, and returns the reason the SELECTED one is refused ("" if it's fine). A selected one that stops qualifying (the
## wrestlers changed) stays selected - "Add to Card" refuses it with the same reason.
func _refresh_stip_gates(sides: Array) -> String:
	if _stip_dropdown == null:
		return ""
	var selected_problem: String = ""
	for i in range(mini(_stips.size(), _stip_dropdown.item_count)):
		var problem: String = MatchTypes.check_stipulation_allowed_for_show(_stips[i], _show, sides)
		_stip_dropdown.set_item_disabled(i, problem != "")
		_stip_dropdown.set_item_tooltip(i, problem if problem != "" else String(MatchTypes.get_stip(_stips[i])["blurb"]))
		if i == _stip_dropdown.get_selected():
			selected_problem = problem
	return selected_problem


func _refresh_hints() -> void:
	if _hint_label == null or _sides_box == null:
		return
	var parts: Array[String] = []
	var sides: Array = _current_sides()
	# The spectacles' prerequisites depend on who is in the match too (a hot storyline, two stables), so they are re-checked on every change.
	var gate: String = _refresh_stip_gates(sides)
	if gate != "":
		parts.append(gate)
	var tournament_line: String = _tournament_hint()
	if tournament_line != "":
		parts.append(tournament_line)
	# (Phase 68) With the line-up still to be decided, there's no matchup to scout yet.
	if _has_tbd_side():
		parts.append("The line-up is decided on the night: the bouts before it must run earlier on the card (or on an earlier show). Clicking a card books that side's winner to go through.")
		_advisory_label.text = " "
		_hint_label.text = " ".join(parts)
		_refresh_booker_advice()
		return
	if not sides.is_empty():
		var related: Array[Storyline] = Storylines.find_related_sides(sides)
		if not related.is_empty():
			var names: Array[String] = []
			for story in related:
				names.append("%s (%s)" % [story.storyline_name, Storylines.get_stage(story)["name"]])
			parts.append("Feeds: %s." % ", ".join(names))
		var stip_name: String = _selected_stip()
		var stip: Dictionary = MatchTypes.get_stip(stip_name)
		if bool(stip["story"]) and related.is_empty():
			parts.append("A %s match with no storyline behind it won't get the full reaction." % stip_name)
		var uses: int = MatchTypes.get_recent_uses(stip_name) if stip_name != "Standard" else 0
		if uses > 0:
			parts.append("%s has been used %s recently - the crowd is getting tired of it." % [stip_name, UITheme.plural(uses, "time")])
		if _royal_list == null and MatchTypes.is_draw_finish(_selected_finish()):
			var avg_stamina: float = MatchEngine.get_average_stamina(sides)
			if avg_stamina < MatchEngine.DRAW_STAMINA_THRESHOLD:
				parts.append("These workers don't have the gas tank for a long draw: a crowd expecting a finish will feel let down.")
		if _royal_list != null:
			var royal: Dictionary = MatchTypes.get_format(_selected_format())["royal"]
			_royal_count_label.text = "Entrants: %d selected (this needs %d to %d). Click names to select more; click again to remove." % [sides.size(), int(royal["min"]), int(royal["max"])]
		elif _is_multi_way() and _fall_by != "":
			parts.append("%s takes the fall; the other losers are not pinned." % _fall_by)
		if stip_name == MatchTypes.LUMBERJACK_STIP:
			parts.append_array(_lumberjack_hints(sides))
	parts.append_array(Relationships.describe_match(sides))
	# Head to head: what the crowd will make of seeing this matchup (see Matchups) - as a scout would put it, never the rating bonus behind it.
	if _royal_list == null and not sides.is_empty():
		_advisory_label.text = _scouting_text(sides)
		_advisory_label.add_theme_color_override("font_color", _advisory_color(sides))
	else:
		_advisory_label.text = " "
	var chosen_title: Title = null
	if _title_check != null and _title_check.button_pressed and not _titles.is_empty() and _title_dropdown.get_selected() >= 0:
		chosen_title = _titles[_title_dropdown.get_selected()]
	parts.append_array(Divisions.describe_match(sides, chosen_title, _selected_format()))
	# (Phase 85) The guest referee's conflicts of interest.
	_refresh_referee()
	parts.append_array(_referee_hints(sides))
	_hint_label.text = " ".join(parts) if not parts.is_empty() else " "
	_refresh_boundaries(sides)
	_refresh_booker_advice()


## (Phase 84) Worker boundaries, live: anyone the stipulation, directive, finish or line-up asks to do something they won't
## (MatchTypes.find_boundary_breaches) is named in red on the warning line. "Override boundaries" is offered when every breach can be
## overridden - they will then object on the night (Resistance); an absolute one (Bra & Panties) can't be booked at all.
func _refresh_boundaries(sides: Array) -> void:
	if _override_check == null or _warning_label == null:
		return
	var winner: int = -1 if MatchTypes.is_draw_finish(_selected_finish()) else _winner_index()
	var breaches: Array[Dictionary] = MatchTypes.find_boundary_breaches(_selected_stip(), _selected_directive(), _selected_finish(), sides, winner)
	# (A tournament bout is never a "job" - as MatchTypes.check_boundaries has it.)
	var probe: Dictionary = {}
	_add_tournament_keys(probe)
	var tournament: bool = MatchTypes.is_tournament_match(probe)
	var lines: Array[String] = []
	var absolute: bool = false
	for breach in breaches:
		if tournament and String(breach["key"]) == "job":
			continue
		lines.append(String(breach["text"]))
		absolute = absolute or bool(breach["absolute"])
	_override_check.visible = not lines.is_empty() and not absolute
	if not _override_check.visible:
		_override_check.button_pressed = false
	if lines.is_empty():
		if _boundary_warning_shown:
			_warning_label.text = " "
		_boundary_warning_shown = false
		return
	_boundary_warning_shown = true
	var tail: String = " This can't be booked." if absolute else (" Booked anyway, they will object on the night." if _override_check.button_pressed else " Tick \"Override boundaries\" to book it anyway.")
	_warning_label.text = " ".join(lines) + tail


## (Phase 69) The "Head Booker Advice" block: the booker's signed notes on the match as it stands (Staff.evaluate_match_setup) - a gold
## line for what works, an orange one for a warning. Hidden while nobody holds the role, or when they have nothing to say.
func _refresh_booker_advice() -> void:
	if _booker_box == null or _minutes_spin == null or _format_names.is_empty() or _format_dropdown == null or _stip_dropdown == null or _sides_box == null:
		return
	_refresh_forecast()
	for child in _booker_box.get_children():
		_booker_box.remove_child(child)
		child.queue_free()
	var advice: Dictionary = Staff.evaluate_match_setup(_selected_format(), _selected_stip(), _current_sides(), int(_minutes_spin.value), _show)
	var notes: Array = advice["notes"]
	_booker_box.visible = bool(advice["available"]) and not notes.is_empty()
	if not _booker_box.visible:
		return
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(UITheme.caption("Head Booker Advice"))
	header.add_child(UITheme.badge(String(advice["booker"]), UITheme.GOLD_LIGHT))
	_booker_box.add_child(header)
	for note in notes:
		var line := UITheme.label(String(note["text"]), "Small")
		line.add_theme_color_override("font_color", UITheme.GOLD_LIGHT if String(note["tone"]) == "good" else UITheme.ORANGE)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.custom_minimum_size = Vector2(MIN_WIDTH - 20, 0)
		_booker_box.add_child(line)


## The "Crowd & Medical" block (no Head Booker needed - it is the same rules the show is judged by): a line per fan segment that will
## notice the stipulation, finish, instructions or who wins (FanSegments.forecast_match - green for what they'll like, orange for what they
## won't), then the medical risks (Medical.describe_match_risks - red). Hidden when there is nothing to say.
func _refresh_forecast() -> void:
	if _forecast_box == null:
		return
	for child in _forecast_box.get_children():
		_forecast_box.remove_child(child)
		child.queue_free()
	var sides: Array = _current_sides()
	if sides.is_empty() or _has_tbd_side():
		_forecast_box.visible = false
		return
	var winner: int = -1 if MatchTypes.is_draw_finish(_selected_finish()) else _winner_index()
	var fans: Array[Dictionary] = FanSegments.forecast_match(_selected_format(), _selected_stip(), _selected_directive(), _selected_finish(), sides, winner, int(_minutes_spin.value))
	var risks: Array[String] = Medical.describe_match_risks(MatchTypes.get_participants({"sides": sides}), _selected_stip(), _selected_directive())
	_forecast_box.visible = not fans.is_empty() or not risks.is_empty()
	if not _forecast_box.visible:
		return
	_forecast_box.add_child(UITheme.caption("Crowd & Medical"))
	for entry in fans:
		var line := UITheme.label(String(entry["text"]), "Small")
		line.add_theme_color_override("font_color", UITheme.GREEN if String(entry["tone"]) == "good" else UITheme.ORANGE)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_forecast_box.add_child(line)
	for text in risks:
		var line := UITheme.label(text, "Small")
		line.add_theme_color_override("font_color", UITheme.RED)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_forecast_box.add_child(line)


# --- The crowd-match plan (phase 57) ------------------------------------------------------------------------

## (Phase 61) Offers "Retirement match" when someone in the match is on their retirement tour (the first such, in side order); keeps it
## ticked while they are still in it.
func _refresh_farewell() -> void:
	if _farewell_check == null:
		return
	var retiring: String = ""
	for entrant in MatchTypes.get_participants({"sides": _current_sides()}):
		var w: Wrestler = GameState.get_wrestler_by_name(entrant)
		if w != null and Lifecycle.is_on_retirement_tour(w):
			retiring = entrant
			break
	if retiring != _farewell_name:
		_farewell_check.button_pressed = false
	_farewell_name = retiring
	_farewell_check.visible = retiring != ""
	if retiring != "":
		_farewell_check.text = "Retirement match: %s's farewell" % Personas.display(retiring)
		_farewell_check.tooltip_text = "The crowd will be behind it (a big lift for the crowd rating), and it is the last match of their career - they retire the night it runs, whatever the result."


## A crowd or timed-entry match's plan goes on the match (only what was booked - see MatchTypes' crowd-match plans). (Phase 61: and a
## retirement match's "retirement_match".)
func _add_crowd_plan_keys(match_data: Dictionary) -> void:
	if _farewell_check != null and _farewell_check.visible and _farewell_check.button_pressed and _farewell_name != "":
		match_data["retirement_match"] = _farewell_name
	var format_name: String = _selected_format()
	if not _entry_spots.is_empty() and MatchTypes.takes_entry_spots(format_name):
		match_data["entry_spots"] = _entry_spots.duplicate()
	if not _target_elims.is_empty() and MatchTypes.takes_elimination_goals(format_name):
		match_data["target_eliminations"] = _target_elims.duplicate()
	if _iron_man != "" and MatchTypes.takes_iron_man(format_name):
		match_data["iron_man"] = _iron_man


## Shows the Match Plan box only for a format that can have one (entry numbers only where there is an entry order, goals only where people are
## eliminated), drops anyone no longer in the match, and redraws the entrant pickers and the chips.
func _refresh_crowd_plan() -> void:
	if _plan_box == null:
		return
	var format_name: String = _selected_format()
	var wanted: bool = MatchTypes.takes_iron_man(format_name)
	_plan_box.visible = wanted
	if not wanted:
		_entry_spots = {}
		_target_elims = {}
		_iron_man = ""
		return
	var spots_ok: bool = MatchTypes.takes_entry_spots(format_name)
	var goals_ok: bool = MatchTypes.takes_elimination_goals(format_name)
	var names: Array[String] = []
	for entrant in MatchTypes.get_participants({"sides": _current_sides()}):
		if entrant != "":
			names.append(entrant)
	for plan in [_entry_spots, _target_elims]:
		for plan_name in plan.keys():
			if not names.has(String(plan_name)):
				plan.erase(plan_name)
	for spot_name in _entry_spots.keys():
		if int(_entry_spots[spot_name]) > names.size():
			_entry_spots.erase(spot_name)
	if not spots_ok:
		_entry_spots = {}
	if not goals_ok:
		_target_elims = {}
	if not names.has(_iron_man):
		_iron_man = ""
	_plan_entry_column.visible = spots_ok
	_plan_goal_column.visible = goals_ok
	_plan_entry_spin.max_value = maxi(names.size(), 1)
	_plan_goal_spin.max_value = maxi(names.size() - 1, 0)

	var previous: String = _plan_names[_plan_who.get_selected()] if _plan_who.get_selected() >= 0 and _plan_who.get_selected() < _plan_names.size() else ""
	_plan_names = names
	_plan_who.clear()
	_plan_iron.clear()
	_plan_iron.add_item("Nobody in particular")
	for entrant in names:
		_plan_who.add_item(Personas.display(entrant))
		_plan_iron.add_item(Personas.display(entrant))
	if not names.is_empty():
		_plan_who.select(maxi(names.find(previous), 0))
	_plan_iron.select(names.find(_iron_man) + 1)
	_load_plan_row()

	for child in _plan_flow.get_children():
		_plan_flow.remove_child(child)
		child.queue_free()
	for entrant in names:
		var bits: Array[String] = []
		if _entry_spots.has(entrant):
			bits.append("#%d" % int(_entry_spots[entrant]))
		if _target_elims.has(entrant):
			bits.append(UITheme.plural(int(_target_elims[entrant]), "elimination"))
		if bits.is_empty():
			continue
		var chip := Button.new()
		chip.text = "%s: %s  ×" % [Personas.display(entrant), ", ".join(PackedStringArray(bits))]
		chip.tooltip_text = "Click to clear their entry number and elimination goal."
		chip.pressed.connect(_clear_plan_for.bind(entrant))
		_plan_flow.add_child(chip)

	var what: Array[String] = []
	if spots_ok:
		what.append("who comes out at which number (the rest are drawn)")
	if goals_ok:
		what.append("how many someone throws out")
	what.append("who lasts the longest")
	_plan_caption.text = "Match plan (optional): book %s. Anything left open is decided when the match runs." % ", ".join(PackedStringArray(what))


## The entrant picked in the plan row: show their current number and goal in the spinners.
func _load_plan_row() -> void:
	var index: int = _plan_who.get_selected()
	var entrant: String = _plan_names[index] if index >= 0 and index < _plan_names.size() else ""
	_plan_entry_spin.value = int(_entry_spots.get(entrant, 0))
	_plan_goal_spin.value = int(_target_elims.get(entrant, 0))


## "Set": books the picked entrant's number and goal (0 clears either). A number someone else had moves to this entrant (they go back to the draw).
func _set_plan_row() -> void:
	var index: int = _plan_who.get_selected()
	if index < 0 or index >= _plan_names.size():
		return
	var entrant: String = _plan_names[index]
	var number: int = int(_plan_entry_spin.value)
	_entry_spots.erase(entrant)
	if number > 0 and _plan_entry_column.visible:
		for other in _entry_spots.keys():
			if int(_entry_spots[other]) == number:
				_entry_spots.erase(other)
				UIManager.show_toast("%s goes back into the draw: #%d is %s's now." % [Personas.display(String(other)), number, Personas.display(entrant)])
		_entry_spots[entrant] = number
	var goal: int = int(_plan_goal_spin.value)
	_target_elims.erase(entrant)
	if goal > 0 and _plan_goal_column.visible:
		_target_elims[entrant] = goal
	_refresh_crowd_plan()
	_refresh_hints()


func _clear_plan_for(entrant: String) -> void:
	_entry_spots.erase(entrant)
	_target_elims.erase(entrant)
	_refresh_crowd_plan()
	_refresh_hints()


func _on_iron_man_chosen(index: int) -> void:
	_iron_man = _plan_names[index - 1] if index >= 1 and index - 1 < _plan_names.size() else ""


# --- Editing an existing match -----------------------------------------------------------------------------

## Fills the form from a booked match (edit mode).
func _load_existing(match_data: Dictionary) -> void:
	_building = true
	# A tournament bout stays one (set first, so the finishes are filtered as the form is filled); one that can't be booked any more
	# (its tournament ended, or the bout was decided) is loaded as an ordinary match.
	var bout_choice: int = _find_tournament_choice(match_data)
	_tournament_bout = {}
	if bout_choice >= 0:
		var tournament: Tournament = _tournament_bouts[bout_choice]["tournament"]
		_tournament_bout = {"id": tournament.tournament_id, "index": int(_tournament_bouts[bout_choice]["index"])}
		_tournament_dropdown.select(bout_choice + 1)
	var format_index: int = _format_names.find(String(match_data["type"]))
	if format_index >= 0:
		_format_dropdown.select(_format_dropdown.get_item_index(format_index))
		_on_format_changed()
		_building = true
	var stip_index: int = _stips.find(String(match_data["stipulation"]))
	if stip_index >= 0:
		_stip_dropdown.select(stip_index)
	_refresh_briefcase_target()
	var briefcase_index: int = _briefcase_targets.find(MatchTypes.get_briefcase_target(match_data))
	if _briefcase_dropdown.visible and briefcase_index >= 0:
		_briefcase_dropdown.select(briefcase_index)
	_refresh_finishes()
	# The wrestlers.
	var sides: Array = match_data["sides"]
	if _royal_list != null:
		_royal_list.deselect_all()
		for side in sides:
			for i in range(GameState.roster.size()):
				if GameState.roster[i].wrestler_name == side[0]:
					_royal_list.select(i, false)
	else:
		for side_index in range(mini(sides.size(), _slot_picks.size())):
			for slot in range(mini(sides[side_index].size(), _slot_picks[side_index].size())):
				var w: Wrestler = GameState.get_wrestler_by_name(String(sides[side_index][slot]))
				if w != null:
					_slot_picks[side_index][slot] = w
		# (Phase 68) A tournament bout takes its line-up from the bout as it stands now: a side decided since it was booked is filled in,
		# one still to be decided stays empty.
		if not _tournament_bout.is_empty():
			var tournament: Tournament = Tournaments.find_by_id(String(_tournament_bout["id"]))
			if tournament != null:
				_fill_bout_sides(tournament.bracket_matches[int(_tournament_bout["index"])])
	# How it is worked, how it ends.
	var directive_index: int = _directives.find(MatchTypes.get_match_directive(match_data))
	if directive_index >= 0:
		_directive_dropdown.select(directive_index)
	_apply_directive()
	# (Phase 78) The guest commentator first - the Commentary Distraction finish needs them to be in the list.
	_guest = String(match_data.get("guest_commentator", ""))
	_refresh_guest()
	# (Phase 85) The guest referee and their bias (no "ref_bias" = their own leanings).
	_referee = MatchTypes.get_guest_referee(match_data)
	if match_data.has("ref_bias"):
		match MatchTypes.get_referee_bias(match_data):
			MatchTypes.REF_BIAS_SIDE_1:
				_ref_bias.select(2)
			MatchTypes.REF_BIAS_SIDE_2:
				_ref_bias.select(3)
			_:
				_ref_bias.select(1)
	_refresh_referee()
	_refresh_finishes()
	var finish_index: int = _finishes.find(MatchTypes.get_match_finish(match_data))
	if finish_index >= 0:
		_finish_dropdown.select(finish_index)
	_refresh_interferers()
	var outsider: String = String(match_data.get("distractor", "")) if MatchTypes.finish_has_cause(MatchTypes.get_match_finish(match_data)) else String(match_data.get("interferer", ""))
	if _interferers.has(outsider):
		_interferer = outsider
		_refresh_interferer_button()
	# The title.
	if bool(match_data["is_title_match"]):
		for i in range(_titles.size()):
			if _titles[i].title_name == String(match_data["title_name"]):
				_title_check.button_pressed = true
				_title_dropdown.select(i)
				_title_dropdown.disabled = false
	_protect_check.button_pressed = bool(match_data.get("protect_finish", false))
	_override_check.button_pressed = bool(match_data.get("override_boundaries", false))
	_dark_check.button_pressed = CardFlow.is_dark(match_data) and _dark_check.visible
	_lumberjacks = MatchTypes.get_lumberjacks(match_data)
	_building = false
	_minutes_edited = true
	_setting_minutes = true
	_minutes_spin.value = Shows.get_match_minutes(match_data)
	_setting_minutes = false
	# Who goes over and who takes the fall.
	if _royal_list != null:
		_royal_winner = String(sides[int(match_data["winner_side"])][0])
	else:
		_winner_side = int(match_data["winner_side"])
		_fall_by = String(match_data.get("fall_by", ""))
	_refresh_winner()
	_refresh_booked_filter()
	_refresh_lumberjacks()
	_entry_spots = MatchTypes.get_entry_spots(match_data).duplicate()
	_target_elims = MatchTypes.get_target_eliminations(match_data).duplicate()
	_iron_man = MatchTypes.get_iron_man(match_data)
	_refresh_crowd_plan()
	_refresh_farewell()
	if _farewell_check.visible and String(match_data.get("retirement_match", "")) == _farewell_name:
		_farewell_check.button_pressed = true
	_format_dropdown.disabled = not _tournament_bout.is_empty()
	_refresh_description()
	_refresh_hints()


# --- Adding ------------------------------------------------------------------------------------------

func _do_add() -> void:
	var sides: Array = _current_sides()
	var winner_index: int = _winner_index()
	if sides.is_empty() or winner_index < 0 or winner_index >= sides.size():
		_warning_label.text = "Pick the wrestlers and click who wins."
		return
	var title_name: String = ""
	if _title_check.button_pressed and not _titles.is_empty():
		title_name = _titles[_title_dropdown.get_selected()].title_name
	var interferer: String = _interferer if _selected_finish() == MatchTypes.INTERFERENCE else ""
	var match_data: Dictionary = MatchTypes.make(
		_selected_format(), _selected_stip(), sides, winner_index, title_name, int(_minutes_spin.value),
		_selected_directive(), _selected_finish(), interferer, _protect_check.button_pressed, _fall_by if _is_multi_way() else ""
	)
	if _dark_check.visible and _dark_check.button_pressed:
		if title_name != "":
			_warning_label.text = "A dark match can't be for a title."
			return
		match_data["dark"] = true
	_add_booth_keys(match_data)
	_add_briefcase_keys(match_data)
	_add_lumberjack_keys(match_data)
	_add_tournament_keys(match_data)
	_add_crowd_plan_keys(match_data)
	# (Phase 84) Booked over someone's boundary: they will object on the night.
	if _override_check.visible and _override_check.button_pressed:
		match_data["override_boundaries"] = true
	var error: String = MatchTypes.validate(match_data)
	if error == "":
		error = MatchTypes.check_stipulation_allowed_for_show(_selected_stip(), _show, sides)
	if error == "":
		error = MatchTypes.check_lumberjacks_for_show(match_data, _show, _editing)
	if error == "":
		error = Tournaments.check_booking(match_data, _show, _editing)
	if error == "" and _show != null:
		# (Phase 85: a wrestler refereeing counts towards the brand's guests too.)
		var on_card: Array[String] = MatchTypes.get_participants(match_data)
		if GameState.get_wrestler_by_name(_referee) != null:
			on_card.append(_referee)
		error = Brands.check_card(_show, on_card)
	if error != "":
		_warning_label.text = error
		return
	_added = true
	built.emit(match_data)
	close()
