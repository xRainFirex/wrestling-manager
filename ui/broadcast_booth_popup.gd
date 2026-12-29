extends OverlayPanel
class_name BroadcastBoothPopup

## (Phase 78) Setting up a show's BROADCAST BOOTH (see Broadcast): a seat each - Play-by-play (your Announcers), then two
## Colour analysts (Announcers, Managers, retired legends or wrestlers) - and, for an episode of a weekly series, "Make this the default
## for every episode". Match-by-match, a guest commentator is set in the Match Builder. Built in code like every popup.
## (Phase 88) Each seat is a button that opens a StaffPickerModal (its staff with their full profile; legends and wrestlers as plain
## extra entries; "Nobody" first) instead of a drop-down.
##
## Usage:
##   var popup := BroadcastBoothPopup.new()
##   add_child(popup)
##   popup.saved.connect(_rebuild)
##   popup.open(show)

signal saved

const WIDTH: float = 640.0

var _show: Show = null
var _pickers: Dictionary = {}       # seat -> its Button (opens the StaffPickerModal)
var _chosen: Dictionary = {}        # seat -> who sits in it ("" = nobody)
var _series_check: CheckBox = null
var _problem_label: Label = null


func open(target_show: Show) -> void:
	_show = target_show
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(WIDTH, 0)
	root.add_theme_constant_override("separation", 12)
	root.add_child(UITheme.label("Broadcast Booth", "H1"))
	var intro := UITheme.label("Who calls %s. A good lead announcer and colourful analysts make every match a little hotter for the crowd. For a single match, add a guest commentator in the Match Builder." % target_show.show_name, "Dim")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	intro.custom_minimum_size = Vector2(WIDTH - 20, 0)
	root.add_child(intro)
	var booth: Dictionary = Broadcast.get_booth(target_show)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 10)
	root.add_child(grid)
	for seat in Broadcast.SEATS:
		grid.add_child(UITheme.label(String(Broadcast.SEAT_NAMES[seat]), "H3"))
		var picker := Button.new()
		picker.custom_minimum_size = Vector2(360, 0)
		picker.clip_text = true
		picker.alignment = HORIZONTAL_ALIGNMENT_LEFT
		picker.pressed.connect(_open_seat_picker.bind(seat))
		_pickers[seat] = picker
		# (Someone no longer able to sit there shows as nobody, as the drop-down did.)
		var current: String = String(booth[seat])
		_chosen[seat] = current if _find_candidate(seat, current) else ""
		_refresh_seat(seat)
		grid.add_child(picker)
	if Broadcast.get_candidates("lead").is_empty():
		var hire := UITheme.label("You have no Announcers: hire one in Staff to put someone on play-by-play.", "Small")
		hire.add_theme_color_override("font_color", UITheme.ORANGE)
		root.add_child(hire)
	var series: ShowSeries = Shows.find_series(target_show.series_name) if target_show.series_name != "" else null
	_series_check = CheckBox.new()
	_series_check.text = "Make this the default for every %s episode" % (series.series_name if series != null else "")
	_series_check.visible = series != null
	_series_check.button_pressed = series != null
	root.add_child(_series_check)
	_problem_label = UITheme.label("", "Small")
	_problem_label.add_theme_color_override("font_color", UITheme.RED)
	root.add_child(_problem_label)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	var save := Button.new()
	save.text = "Save Booth"
	UITheme.make_primary(save)
	save.pressed.connect(_save)
	buttons.add_child(save)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(close)
	buttons.add_child(cancel)
	root.add_child(buttons)
	present(root)


func _find_candidate(seat: String, person: String) -> bool:
	for candidate in Broadcast.get_candidates(seat):
		if String(candidate["name"]) == person:
			return true
	return false


func _refresh_seat(seat: String) -> void:
	var person: String = String(_chosen.get(seat, ""))
	(_pickers[seat] as Button).text = "Nobody..." if person == "" else "%s  (%s)..." % [person, Broadcast.get_kind(person)]


## (Phase 88) A seat's StaffPickerModal: the Announcers / Managers who can sit there as staff (the full inspector), everyone else who can
## (legends, wrestlers) as extra entries.
func _open_seat_picker(seat: String) -> void:
	var staff: Array[StaffMember] = []
	var others: Array[Dictionary] = []
	for candidate in Broadcast.get_candidates(seat):
		var member: StaffMember = null
		for person in Staff.get_staff():
			if person.staff_name == String(candidate["name"]):
				member = person
		if member != null:
			staff.append(member)
		else:
			others.append(candidate)
	var picker := StaffPickerModal.new()
	add_child(picker)
	picker.action_text = "Assign Staff Member"
	picker.allow_none = true
	picker.extra_entries = others
	picker.staff_chosen.connect(func(member: StaffMember): _on_seat_chosen(seat, member.staff_name))
	picker.entry_chosen.connect(func(entry_name: String): _on_seat_chosen(seat, entry_name))
	picker.open(staff, String(_chosen.get(seat, "")), "%s - %s" % [Broadcast.SEAT_NAMES[seat], _show.show_name])


func _on_seat_chosen(seat: String, person: String) -> void:
	_chosen[seat] = person
	_refresh_seat(seat)
	_problem_label.text = ""


func _save() -> void:
	# The same person can't sit in two seats.
	var chosen: Array[String] = []
	for seat in Broadcast.SEATS:
		var person: String = String(_chosen.get(seat, ""))
		if person != "" and chosen.has(person):
			_problem_label.text = "%s can't sit in two seats." % person
			return
		chosen.append(person)
	for i in range(Broadcast.SEATS.size()):
		var problem: String = Broadcast.set_seat(_show, Broadcast.SEATS[i], chosen[i], _series_check.visible and _series_check.button_pressed)
		if problem != "":
			_problem_label.text = problem
			return
	saved.emit()
	close()
