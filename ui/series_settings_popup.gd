extends OverlayPanel
class_name SeriesSettingsPopup

## (Phase 90) A weekly series' SETTINGS, from its row on the Events screen's Series tab. Each change is made at once through the rules in
## Shows (and, for a TV show's network terms, Finances) and the window redraws; a change that can't be made says why in red.
##   - Show: rename it (the series, its TV deal and its episodes still to come - Shows.rename_series), its brand once the roster is split,
##     and its own booker - a Head Booker or Writer whose eye shapes the advice on its episodes (Staff.get_show_booker).
##   - Schedule & length: a House or Web series moves to another night (its coming episodes and their cards move with it -
##     Shows.move_series_night) and takes a set length (Shows.SERIES_LENGTH_RANGE; a streaming show can run for hours). A TV series'
##     night, slot, length and fee are its network's: "Renegotiate with..." opens TvNegotiationPopup.open_renegotiation.
##   - Broadcast booth (a broadcast show): the default seats for every episode (Shows.set_series_seat), picked like the booth popup's.
##
## Usage:
##   var popup := SeriesSettingsPopup.new()
##   add_child(popup)
##   popup.changed.connect(_rebuild)
##   popup.open(series)

## Something about the series changed (the caller redraws its list).
signal changed

const WIDTH: float = 900.0
const LABEL_WIDTH: float = 190.0

var _series: ShowSeries = null
var _body: VBoxContainer = null
var _status: Label = null


func open(series: ShowSeries) -> void:
	_series = series
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(WIDTH, 0)
	root.add_theme_constant_override("separation", 14)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 14)
	root.add_child(_body)
	_status = UITheme.label("", "Small")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status.custom_minimum_size = Vector2(WIDTH - 20, 0)
	root.add_child(_status)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	var done := Button.new()
	done.text = "Done"
	done.custom_minimum_size = Vector2(160, 0)
	UITheme.make_primary(done)
	done.pressed.connect(close)
	buttons.add_child(done)
	root.add_child(buttons)
	_rebuild()
	present(root)


func _rebuild() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var heading := UITheme.label("%s  -  Settings" % _series.series_name, "H1")
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD
	heading.custom_minimum_size = Vector2(WIDTH - 20, 0)
	_body.add_child(heading)
	_body.add_child(_build_show_card())
	_body.add_child(_build_schedule_card())
	if Broadcast.BROADCAST_TYPES.has(_series.show_type):
		_body.add_child(_build_booth_card())
	# (Once presented: the window re-fits to its new content.)
	if _panel != null:
		refit.call_deferred()


## A change was made (or refused): the window redraws, the status line says what happened, and the caller hears of it.
func _report(problem: String, done_text: String) -> void:
	if problem != "":
		_status.text = problem
		_status.add_theme_color_override("font_color", UITheme.RED)
		return
	_status.text = done_text
	_status.add_theme_color_override("font_color", UITheme.GREEN)
	_rebuild()
	changed.emit()


## A titled card; returns its body, with the card itself in the body's "card" meta (the builders return the card to _rebuild).
func _card(title: String) -> VBoxContainer:
	var card: PanelContainer = UITheme.titled_card(title, "CardAlt")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	body.set_meta("card", card)
	return body


func _row(body: VBoxContainer, label_text: String, controls: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var label := UITheme.label(label_text, "H3")
	label.custom_minimum_size.x = LABEL_WIDTH
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	for control in controls:
		row.add_child(control)
	body.add_child(row)


func _note(body: VBoxContainer, text: String, color: Color = UITheme.TEXT_DIM) -> void:
	var note := UITheme.label(text, "Small")
	note.add_theme_color_override("font_color", color)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(WIDTH - 80, 0)
	body.add_child(note)


# --- Show: name, brand, booker -----------------------------------------------------------------------------

func _build_show_card() -> Control:
	var body: VBoxContainer = _card("Show")
	var name_edit := LineEdit.new()
	name_edit.text = _series.series_name
	name_edit.max_length = Finances.SHOW_NAME_MAX
	name_edit.custom_minimum_size = Vector2(420, 0)
	var rename := Button.new()
	rename.text = "Rename"
	rename.pressed.connect(func():
		var new_name: String = name_edit.text.strip_edges()
		_report(Shows.rename_series(_series, new_name), "Renamed to %s. Its episodes still to come carry the new name." % new_name)
	)
	name_edit.text_submitted.connect(func(_text: String): rename.pressed.emit())
	_row(body, "Name", [name_edit, rename])

	if Brands.is_split():
		var brand_names: Array[String] = ["Unassigned"]
		brand_names.append_array(Brands.get_names())
		var brand_option := OptionButton.new()
		for brand_name in brand_names:
			brand_option.add_item(brand_name)
		brand_option.select(maxi(brand_names.find(_series.brand), 0))
		brand_option.item_selected.connect(func(index: int):
			_report(Shows.set_series_brand(_series, brand_names[index]), "%s is now on %s." % [_series.series_name, brand_names[index]])
		)
		_row(body, "Brand", [brand_option])

	var booker_button := Button.new()
	booker_button.text = ("%s..." % _series.booker) if _series.booker != "" else "Nobody - the Head Booker advises..."
	booker_button.custom_minimum_size = Vector2(420, 0)
	booker_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	booker_button.pressed.connect(_open_booker_picker)
	_row(body, "Show booker", [booker_button])
	_note(body, "A Head Booker or Writer of your own for this show: their eye (creativity, psychology, wrestling knowledge) decides the advice in the Match Builder and on each episode's card.")
	return body.get_meta("card")


func _open_booker_picker() -> void:
	var candidates: Array[StaffMember] = []
	for role in Staff.SHOW_BOOKER_ROLES:
		candidates.append_array(Staff.get_members(role))
	if candidates.is_empty():
		_report("You have no Head Bookers or Writers - hire one from the Staff job market.", "")
		return
	var picker := StaffPickerModal.new()
	add_child(picker)
	picker.action_text = "Assign as Show Booker"
	picker.allow_none = true
	picker.staff_chosen.connect(func(member: StaffMember):
		_report(Shows.set_series_booker(_series, member.staff_name), "%s now books %s." % [member.staff_name, _series.series_name])
	)
	picker.entry_chosen.connect(func(_entry: String):
		_report(Shows.set_series_booker(_series, ""), "%s has no booker of its own - the Head Booker advises." % _series.series_name)
	)
	picker.open(candidates, _series.booker, "Show Booker - %s" % _series.series_name)


# --- Schedule and length -----------------------------------------------------------------------------------

func _build_schedule_card() -> Control:
	var body: VBoxContainer = _card("Schedule & Length")
	var deal: Dictionary = Finances.get_tv_deal(_series.tv_deal_id)
	if not deal.is_empty():
		_row(body, "Network", [UITheme.label("%s  -  %s left" % [deal["network"], UITheme.plural(int(deal["months_remaining"]), "month")])])
		_row(body, "Night", [UITheme.label("%ss, %s" % [_series.get_weekday_name(), Finances.get_slot(deal)])])
		_row(body, "Length", [UITheme.label(Shows.describe_series_length(_series))])
		_row(body, "Fee", [UITheme.label("%s an episode" % UITheme.money(int(deal["fee_per_episode"])))])
		var renegotiate := Button.new()
		renegotiate.text = "Renegotiate with %s..." % deal["network"]
		UITheme.make_primary(renegotiate)
		renegotiate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		renegotiate.pressed.connect(_open_renegotiation.bind(deal))
		var after: int = int(deal.get("renegotiate_after", 0))
		if GameState.get_total_days_elapsed() < after:
			renegotiate.disabled = true
			_note(body, "%s won't reopen the deal until %s." % [deal["network"], GameState.get_date_from_total_days(after)], UITheme.ORANGE)
		body.add_child(renegotiate)
		_note(body, "A TV show's night, time slot, length and fee belong to the network: put new terms to it. A longer show earns more per episode but needs a bigger card every week; the network gives a promotion your size %d to %d minutes." % [int(Finances.get_tv_length_range()["min"]), int(Finances.get_tv_length_range()["max"])])
		return body.get_meta("card")

	# A House or Web series: the night and the length are yours.
	var night := OptionButton.new()
	for day_name in GameState.WEEKDAY_NAMES:
		night.add_item(day_name)
	night.select(_series.weekday)
	var move := Button.new()
	move.text = "Move"
	var night_note := UITheme.label("", "Small")
	var update_night: Callable = func():
		var problem: String = Shows.check_series_night(_series, night.selected) if night.selected != _series.weekday else ""
		move.disabled = night.selected == _series.weekday or problem != ""
		night_note.text = problem
		night_note.add_theme_color_override("font_color", UITheme.ORANGE)
	night.item_selected.connect(func(_index: int): update_night.call())
	move.pressed.connect(func():
		var day_name: String = GameState.WEEKDAY_NAMES[night.selected]
		_report(Shows.move_series_night(_series, night.selected), "%s now runs every %s - its coming episodes moved with their cards." % [_series.series_name, day_name])
	)
	_row(body, "Night", [night, move, night_note])
	update_night.call()

	if Shows.SERIES_LENGTH_RANGE.has(_series.show_type):
		var bounds: Array = Shows.SERIES_LENGTH_RANGE[_series.show_type]
		var minutes_list: Array[int] = [0]
		for minutes in range(int(bounds[0]), int(bounds[1]) + 1, Shows.LENGTH_STEP):
			minutes_list.append(minutes)
		var length := OptionButton.new()
		var usual: Dictionary = Shows.get_runtime(_series.show_type)
		for minutes in minutes_list:
			length.add_item("Usual (%d-%d minutes)" % [int(usual["min"]), int(usual["max"])] if minutes == 0 else "%d minutes" % minutes)
		length.select(maxi(minutes_list.find(_series.runtime_minutes), 0))
		length.item_selected.connect(func(index: int):
			_report(Shows.set_series_runtime(_series, minutes_list[index]), "%s: %s." % [_series.series_name, Shows.describe_series_length(_series)])
		)
		_row(body, "Length", [length])
		_note(body, "Now: %s. %s" % [Shows.describe_series_length(_series),
			"On a streaming platform there's no slot to fill - run it as long as you like (the card has to fill it, give or take 30%)." if _series.show_type == "Web Show"
			else "A house show isn't broadcast, so it has some give either way (15%) - but the card still has to fill the night."])
	return body.get_meta("card")


func _open_renegotiation(deal: Dictionary) -> void:
	var popup := TvNegotiationPopup.new()
	add_child(popup)
	popup.renegotiated.connect(func(_terms: Dictionary):
		_report("", "%s agreed the new terms for %s." % [deal["network"], _series.series_name])
	)
	popup.open_renegotiation(deal)


# --- Broadcast booth --------------------------------------------------------------------------------------

func _build_booth_card() -> Control:
	var body: VBoxContainer = _card("Broadcast Booth")
	for seat in Broadcast.SEATS:
		var person: String = String(_series.broadcast_booth.get(seat, ""))
		var button := Button.new()
		button.text = "Nobody..." if person == "" else "%s  (%s)..." % [person, Broadcast.get_kind(person)]
		button.custom_minimum_size = Vector2(420, 0)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_open_seat_picker.bind(seat))
		_row(body, String(Broadcast.SEAT_NAMES[seat]), [button])
	if Broadcast.get_candidates("lead").is_empty():
		_note(body, "You have no Announcers: hire one in Staff to put someone on play-by-play.", UITheme.ORANGE)
	_note(body, "The default booth for every episode (an episode can still be given its own on its event page). A good lead and colourful analysts make every match a little hotter for the crowd.")
	return body.get_meta("card")


## A seat's StaffPickerModal - Announcers / Managers as staff, legends and wrestlers as plain entries (BroadcastBoothPopup's recipe).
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
	var seat_name: String = String(Broadcast.SEAT_NAMES[seat])
	picker.staff_chosen.connect(func(member: StaffMember):
		_report(Shows.set_series_seat(_series, seat, member.staff_name), "%s: %s." % [seat_name, member.staff_name])
	)
	picker.entry_chosen.connect(func(entry_name: String):
		_report(Shows.set_series_seat(_series, seat, entry_name), "%s: %s." % [seat_name, entry_name if entry_name != "" else "nobody"])
	)
	picker.open(staff, String(_series.broadcast_booth.get(seat, "")), "%s - %s" % [seat_name, _series.series_name])
