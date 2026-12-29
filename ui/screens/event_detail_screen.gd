extends Control

## Attach to EventDetailScreen root. Shows one Show's info and card of
## matches. Lets you add matches to the card, then "Run Show" simulates
## every un-run match via MatchEngine and applies title changes for any
## match marked as a title match.

## (Getters, not consts: the colours follow the Settings theme - UITheme.apply_palette.)
static var COLOR_WARNING: Color:
	get: return UITheme.RED

## Colour per show type - matches the Events list.
static var TYPE_COLORS: Dictionary:
	get: return {
	"TV Show": UITheme.BLUE,
	"House Show": UITheme.TEAL,
	"Web Show": UITheme.ORANGE,
	"PPV": UITheme.GOLD,
	"Main Event": UITheme.PURPLE,
}

## A briefcase cash-in (phase 48 - see _on_cash_in_pressed): a short title match, and how much condition the champion is down for it
## (just out of a title match; given back once it's over, so only the match's own wear stays).
const CASH_IN_MINUTES: int = 2
const CASH_IN_FATIGUE: int = 25
## (Phase 73) The running order's handle column (the place, drag handle and ▲ / ▼).
const ORDER_HANDLE_WIDTH: int = 76

@onready var page: VBoxContainer = $Page

## Holds the Running Time card so it can be rebuilt on its own when a length is changed.
var _timing_slot: VBoxContainer = null
## Holds the Venue and Market card (rebuilt when the venue, region or flagship status changes).
var _market_slot: VBoxContainer = null


func _ready() -> void:
	_build_profile()
	# (Phase 88) A match just built on the Match Builder page goes on the card (and the card redraws) - (phase 91) or a segment from the
	# Segment Builder page.
	_take_built_match.call_deferred()
	_take_built_segment.call_deferred()


## Locked frame (no page-wide scrollbar): the badge strip (phase 66 - the name and date are the top bar's) at the top, then two
## independently-scrolling columns - left (~65%) the Running Time HUD and the card builder (phase 73: the HUD heads this column rather
## than spanning the page), right (~35%) the show's context (venue, guest, card warnings - phase 73 - broadcast, notes), starting level
## with the HUD - so building the card never competes with the rest of the page for scroll position. Run Show / Cancel Show stay pinned
## at the very bottom, outside both columns.
func _build_profile() -> void:
	var target_show: Show = GameState.selected_event
	if target_show == null:
		var empty_frame: Dictionary = UITheme.rebuild_frame(page, "Show", "", [], "", Callable())
		empty_frame["body"].add_child(UITheme.label("No show selected.", "Dim"))
		return

	# A show still to be run previews the persona chosen for each wrestler on it (see Personas.display); a run one already has its results written.
	Personas.context_show = null if (target_show.is_completed or target_show.is_cancelled) else target_show
	var crumb: Dictionary = Breadcrumb.for_show(target_show)
	var frame: Dictionary = UITheme.rebuild_frame(page, crumb["title"], crumb["subtitle"], [], "", Callable(), crumb["category"])
	var body: VBoxContainer = frame["body"]

	_fill_strip(target_show, frame)

	# (Phase 73) Two columns straight under the strip - no full-width band above them: the Running Time HUD heads the LEFT column (with
	# the running order under it), and the right column (venue, guest, card warnings, broadcast, notes) starts level with it.
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	UITheme.fill(columns)
	body.add_child(columns)

	var left: VBoxContainer = UITheme.scroll_body(columns)
	left.get_parent().size_flags_stretch_ratio = 0.65
	var talent_note: Control = _build_talent_note(target_show)
	if talent_note != null:
		left.add_child(talent_note)
	_timing_slot = VBoxContainer.new()
	left.add_child(_timing_slot)
	_refresh_timing(target_show)
	left.add_child(_build_card(target_show))
	var warnings: Array[Dictionary] = []
	var booker_notes: Array[Dictionary] = []
	if not target_show.is_completed and not target_show.is_cancelled:
		warnings = CardFlow.get_warnings(target_show)
		# (Phase 69) ...and the Head Booker's own notes on the card (Staff.get_card_advice), signed with their name.
		booker_notes = Staff.get_card_advice(target_show)
		if CardExpectations.get_style() != "Balanced" and (not target_show.matches.is_empty() or not target_show.segments.is_empty()):
			left.add_child(_build_expectations_card(target_show))
	if _card_has_personas(target_show):
		left.add_child(_build_personas_card(target_show))
	if not target_show.report.is_empty():
		left.add_child(_build_report_card(target_show))
	var concerns: Array[Dictionary] = Resistance.find_objections(target_show)
	if not concerns.is_empty():
		left.add_child(_build_concerns_card(concerns))
	var willing: Array[Dictionary] = Resistance.find_willing(target_show)
	if not willing.is_empty():
		left.add_child(_build_willing_card(willing))
	if not target_show.finance_report.is_empty():
		left.add_child(_build_finance_card(target_show))

	var right: VBoxContainer = UITheme.scroll_body(columns)
	right.get_parent().size_flags_stretch_ratio = 0.35
	_market_slot = VBoxContainer.new()
	right.add_child(_market_slot)
	_refresh_market(target_show)
	if not target_show.legend_guest.is_empty() or (not target_show.is_completed and not target_show.is_cancelled):
		right.add_child(_build_guest_card(target_show))
	# (Phase 73) Card Warnings sit in the right column, under the venue and the guest - always in view beside the running order.
	if not warnings.is_empty() or not booker_notes.is_empty():
		right.add_child(_build_warnings_card(warnings, booker_notes))
	if _has_broadcast_info(target_show):
		right.add_child(_build_broadcast_card(target_show))
	if target_show.notes != "" or (not target_show.is_completed and not target_show.is_cancelled):
		right.add_child(_build_notes_card(target_show))

	body.add_child(_build_actions(target_show))
	Personas.context_show = null


## Does anyone on this unrun show's card have more than one persona to choose from?
func _card_has_personas(target_show: Show) -> bool:
	if target_show.is_completed or target_show.is_cancelled:
		return false
	for real_name in Market.get_card_names(target_show):
		var w: Wrestler = GameState.get_wrestler_by_name(real_name)
		if w != null and Personas.has_alternates(w):
			return true
	return false


## Who works this show as whom: one row for each wrestler on the card with alternate personas, with a drop-down of their personas (their default first).
func _build_personas_card(target_show: Show) -> Control:
	var card: PanelContainer = UITheme.titled_card("Personas")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var hint := UITheme.label("These wrestlers have more than one character. Pick who they work as on this show; each persona has its own fans, and the one they work as is switched in when the show is run.", "Dim")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.custom_minimum_size = Vector2(700, 0)
	body.add_child(hint)
	for real_name in Market.get_card_names(target_show):
		var w: Wrestler = GameState.get_wrestler_by_name(real_name)
		if w == null or not Personas.has_alternates(w):
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var name_label := UITheme.label(w.wrestler_name, "H3")
		name_label.custom_minimum_size = Vector2(240, 0)
		row.add_child(name_label)
		var dropdown := OptionButton.new()
		dropdown.custom_minimum_size = Vector2(460, 0)
		var chosen: int = int(target_show.personas.get(w.wrestler_name, w.active_persona))
		for persona in Personas.get_all(w):
			dropdown.add_item("%s  -  %s, %s%s" % [persona["name"], persona["gimmick"], String(persona["disposition"]).to_lower(), "  (default)" if persona["active"] else ""], int(persona["index"]))
		dropdown.select(dropdown.get_item_index(chosen) if dropdown.get_item_index(chosen) >= 0 else 0)
		# .bind adds the wrestler and show after the signal's own index.
		dropdown.item_selected.connect(_on_persona_chosen.bind(w, dropdown, target_show))
		row.add_child(dropdown)
		body.add_child(row)
	return card


func _on_persona_chosen(item_index: int, w: Wrestler, dropdown: OptionButton, target_show: Show) -> void:
	var persona_index: int = dropdown.get_item_id(item_index)
	if persona_index == w.active_persona:
		target_show.personas.erase(w.wrestler_name)
	else:
		target_show.personas[w.wrestler_name] = persona_index
	_build_profile()


## (Phase 66) The old hero card restated the show's name and date (now the top bar's context): its badges go into the frame's meta strip.
func _fill_strip(target_show: Show, frame: Dictionary) -> void:
	var status_color: Color = UITheme.GOLD
	if target_show.is_completed:
		status_color = UITheme.GREEN
	elif target_show.is_cancelled:
		status_color = UITheme.RED
	var meta: HBoxContainer = frame["meta"]
	meta.add_child(UITheme.badge(target_show.show_type, TYPE_COLORS.get(target_show.show_type, UITheme.TEXT_DIM)))
	if Brands.is_split():
		meta.add_child(UITheme.badge(Brands.display(target_show.brand), Brands.get_color(target_show.brand) if Brands.get_brand(target_show.brand) != null else UITheme.TEXT_DIM))
	meta.add_child(UITheme.badge(target_show.get_status(), status_color))
	if target_show.series_name != "":
		meta.add_child(UITheme.badge("Weekly - %s" % target_show.recurring_day_of_week, UITheme.TEXT_DIM))
	if target_show.is_flagship:
		meta.add_child(UITheme.badge("Flagship", UITheme.GOLD_LIGHT))


## A branded show still to run: who may work it (a one-line note, orange when the card has too many guests), or null.
func _build_talent_note(target_show: Show) -> Control:
	if not Brands.is_branded(target_show) or target_show.is_completed or target_show.is_cancelled:
		return null
	var conflicts: Array[String] = Brands.get_conflicts(target_show)
	if conflicts.is_empty():
		return UITheme.kv("Talent", "%s roster only, plus up to %d guests from other brands" % [target_show.brand, Brands.MAX_GUESTS])
	return UITheme.kv("Talent", "Too many guests on the card: %s" % ", ".join(conflicts), UITheme.ORANGE)


## Does the Broadcast & Production card have anything to show: a TV deal (or the lack of one, for
## a TV Show), the rating once it's run, or which rivals it's up against before it has.
func _has_broadcast_info(target_show: Show) -> bool:
	if not Finances.get_tv_deal(target_show.tv_deal_id).is_empty():
		return true
	# (Phase 78: any broadcast show has a booth to set up.)
	return target_show.show_type == "TV Show" or Broadcast.is_broadcast(target_show)


## The show's broadcast deal and how it's doing against the competition - moved off the Hero card
## (see _has_broadcast_info for when it shows at all) so the show's own identity isn't crowded out.
func _build_broadcast_card(target_show: Show) -> Control:
	var card: PanelContainer = UITheme.titled_card("Broadcast & Production")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var deal: Dictionary = Finances.get_tv_deal(target_show.tv_deal_id)
	if not deal.is_empty():
		body.add_child(UITheme.kv("Broadcast", "%s  -  %s per episode" % [deal["network"], UITheme.money(int(deal["fee_per_episode"]))]))
		# (Phase 76) The time slot, and what it means for the rating and the network's expectations.
		var slot: String = Finances.get_slot(deal)
		var slot_row: HBoxContainer = UITheme.kv("Time slot", slot, UITheme.slot_color(slot))
		slot_row.tooltip_text = String(Finances.TV_SLOTS[slot]["blurb"])
		body.add_child(slot_row)
	elif target_show.show_type == "TV Show":
		body.add_child(UITheme.kv("Broadcast", "No TV deal - this show earns nothing from TV", UITheme.ORANGE))
	# (Phase 76) A pre-taped episode: when it was taped, and whether it has aired yet.
	if target_show.is_taped:
		var tape_text: String = "Taped on %s - airs %s" % [GameState.get_date_from_total_days(target_show.taped_day), target_show.get_scheduled_display()] if target_show.broadcast_pending else "Taped on %s, aired %s" % [GameState.get_date_from_total_days(target_show.taped_day), target_show.get_scheduled_display()]
		body.add_child(UITheme.kv("Taping", tape_text, UITheme.BLUE))
		if target_show.spoilers_leaked:
			body.add_child(UITheme.kv("Spoilers", "Leaked online before it aired (rating -%d%%)" % int(round(Ratings.SPOILER_RATING_HIT * 100.0)), UITheme.RED))
	# TV: the rating it earned, or which rivals it will be up against.
	if target_show.show_type == "TV Show":
		if target_show.rating > 0.0:
			body.add_child(UITheme.kv("TV rating", "%.2f" % target_show.rating, UITheme.GOLD_LIGHT))
		elif target_show.broadcast_pending:
			body.add_child(UITheme.kv("TV rating", "Rated when it airs", UITheme.TEXT_DIM))
		elif not target_show.is_completed and not target_show.is_cancelled:
			var night: int = ((target_show.scheduled_total_days % 7) + 7) % 7
			var opposition: Array[String] = []
			for rival in Rivals.get_active():
				for rival_show in Rivals.get_shows_on(rival, night):
					opposition.append("%s's %s" % [rival.rival_name, rival_show["name"]])
			if not opposition.is_empty():
				body.add_child(UITheme.kv("Ratings war", "Up against %s" % ", ".join(opposition), UITheme.ORANGE))
	# (Phase 78) The broadcast booth: who calls it, what it adds, and (before the show) "Set Up Booth...".
	if Broadcast.is_broadcast(target_show):
		var booth: Dictionary = Broadcast.get_booth(target_show)
		for seat in Broadcast.SEATS:
			var person: String = String(booth[seat])
			if person == "" and seat == "colour_2":
				continue
			body.add_child(UITheme.kv(String(Broadcast.SEAT_NAMES[seat]), "%s (%s)" % [person, Broadcast.get_kind(person)] if person != "" else "Nobody", UITheme.TEXT if person != "" else UITheme.TEXT_MUTED))
		var bonus: float = Broadcast.get_crowd_bonus(target_show)
		if bonus > 0.0:
			body.add_child(UITheme.kv("Booth", "+%.2f crowd stars on every match" % bonus, UITheme.GREEN))
		if not target_show.is_completed and not target_show.is_cancelled:
			var booth_button := Button.new()
			booth_button.text = "Set Up Booth..."
			booth_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			booth_button.pressed.connect(_open_booth.bind(target_show))
			body.add_child(booth_button)
	return card


## (Phase 78) Opens the broadcast booth setup (BroadcastBoothPopup); the page is rebuilt when it is saved.
func _open_booth(target_show: Show) -> void:
	var popup := BroadcastBoothPopup.new()
	add_child(popup)
	popup.saved.connect(_build_profile)
	popup.open(target_show)


## The match card: one raised row per match - who is in it (the winning side in
## gold once the show has run), badges for the match type, stipulation, title
## and storyline, and either the star-rating result or a Remove link while the
## match is still to be run.
func _build_card(target_show: Show) -> Control:
	var card: PanelContainer = UITheme.titled_card("Running Order")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	var open_show: bool = not target_show.is_completed and not target_show.is_cancelled

	var items: Array[Dictionary] = CardFlow.get_running_order(target_show, true)
	if items.is_empty():
		body.add_child(UITheme.label("Nothing booked yet. Add matches and segments, or lay out the show's usual structure and fill it in.", "Dim"))
	if open_show:
		var hint := UITheme.label("Runs top to bottom; the last match is the main event. Drag a row's ≡ handle, or use ▲ ▼, to change the order.", "Small")
		hint.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(hint)
		body.add_child(_build_card_toolbar(target_show))

	# The main card's places: the opener, the main event and the numbering, without the pre-show or the empty slots.
	var main_matches: Array[Dictionary] = CardFlow.get_main_card_matches(target_show)
	var has_dark: bool = _has_dark(items)
	var section: String = ""
	var place: int = 0
	for item in items:
		var wanted: String = "Pre-show (dark matches)" if item["dark"] else "Main card"
		if wanted != section:
			section = wanted
			if has_dark:
				body.add_child(UITheme.caption(section))
			place = 0
		place += 1
		body.add_child(_build_order_row(target_show, item, place, main_matches, open_show))
	return card


## Does the card have a pre-show (so the main card needs a heading of its own)?
func _has_dark(items: Array[Dictionary]) -> bool:
	for item in items:
		if item["dark"]:
			return true
	return false


## The Running Order's toolbar: "Auto-Fill Structure" / "Copy Last Week's Layout" (only while the
## card is still completely empty) plus Add Match to Card / Add Segment (moved up here from the
## bottom Actions row, so every card-building action lives in one place).
func _build_card_toolbar(target_show: Show) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	if CardFlow.check_can_template(target_show) == "":
		var fill := Button.new()
		fill.text = "Auto-Fill Structure"
		fill.tooltip_text = "Lay out a usual %s card as empty slots: %s." % [target_show.show_type, ", ".join(CardFlow.get_template(target_show.show_type))]
		fill.pressed.connect(_auto_fill.bind(target_show))
		row.add_child(fill)
		var copy := Button.new()
		copy.text = "Copy Last Week's Layout"
		var last: Show = CardFlow.find_last_layout(target_show)
		copy.disabled = last == null
		copy.tooltip_text = "Copy the shape (not the wrestlers) of %s." % last.show_name if last != null else "There is no earlier show of this kind to copy."
		copy.pressed.connect(_copy_layout.bind(target_show))
		row.add_child(copy)
	var add_match_button := Button.new()
	add_match_button.text = "Add Match to Card"
	add_match_button.pressed.connect(_open_add_match_popup.bind(target_show))
	row.add_child(add_match_button)
	var add_segment_button := Button.new()
	add_segment_button.text = "Add Segment"
	add_segment_button.pressed.connect(_open_add_segment_popup.bind(target_show))
	row.add_child(add_segment_button)
	# (Phase 76) The storyline assistant: the next beat of every running storyline, champions' defences and simmering grudges, ready to add.
	var suggest_button := Button.new()
	suggest_button.text = "Suggest Storyline Card"
	if target_show.matches.is_empty() and target_show.segments.is_empty():
		UITheme.make_primary(suggest_button)
	suggest_button.tooltip_text = "Suggests the next beat for every storyline not on this card yet, a defence for unbooked champions and grudge matches - pick which to add."
	suggest_button.pressed.connect(_open_suggestions.bind(target_show))
	row.add_child(suggest_button)
	return row


## (Phase 76) Opens the Suggest Storyline Card assistant (StorylineSuggestionsPopup); the card is rebuilt after anything is added.
func _open_suggestions(target_show: Show) -> void:
	var popup := StorylineSuggestionsPopup.new()
	add_child(popup)
	popup.added.connect(_build_profile)
	popup.open(target_show)


func _auto_fill(target_show: Show) -> void:
	var problem: String = CardFlow.auto_fill(target_show)
	if problem != "":
		UIManager.show_toast(problem, true)
	_build_profile()


func _copy_layout(target_show: Show) -> void:
	var problem: String = CardFlow.copy_last_layout(target_show)
	if problem != "":
		UIManager.show_toast(problem, true)
	_build_profile()


## One place on the running order: a slim handle column beside the match, segment or empty slot. (Phase 73) The handle is a narrow strip -
## "≡" and the place ("#2", "OPENER", "MAIN") over a pair of small ▲ / ▼ buttons side by side - instead of the old tall Up / Down stack,
## so a row is only as tall as its content.
func _build_order_row(target_show: Show, item: Dictionary, place: int, main_matches: Array[Dictionary], open_show: bool) -> Control:
	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.custom_minimum_size = Vector2(ORDER_HANDLE_WIDTH, 0)
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var entry: Dictionary = item["entry"]
	var tag: String = "#%d" % place
	if item["kind"] == "match" and not item["dark"] and not main_matches.is_empty():
		if is_same(main_matches[0], entry) and main_matches.size() >= 2:
			tag = "Opener"
		if is_same(main_matches[-1], entry) and main_matches.size() >= 3:
			tag = "Main"
	var place_label := UITheme.label(tag, "Caption")
	place_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place_label.add_theme_color_override("font_color", UITheme.GOLD if tag == "Main" else UITheme.TEXT_DIM)
	column.add_child(place_label)
	if open_show:
		# (Phase 60) the place column is a drag handle: drag it onto another place to move the bout or segment there.
		place_label.text = "≡ " + place_label.text
		place_label.tooltip_text = "Drag to another place on the card to move it there."
		column.mouse_default_cursor_shape = Control.CURSOR_MOVE
		column.mouse_filter = Control.MOUSE_FILTER_STOP
		var arrows := HBoxContainer.new()
		arrows.add_theme_constant_override("separation", 2)
		arrows.alignment = BoxContainer.ALIGNMENT_CENTER
		arrows.add_child(_order_arrow("▲", "Run it earlier.", _move_entry.bind(target_show, entry, -1)))
		arrows.add_child(_order_arrow("▼", "Run it later.", _move_entry.bind(target_show, entry, 1)))
		column.add_child(arrows)
	outer.add_child(column)

	var row: Control
	if item["kind"] == "match":
		row = _build_match_row(target_show, entry)
	elif item["kind"] == "segment":
		row = _build_segment_row(target_show, entry)
	else:
		row = _build_slot_row(target_show, entry)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(row)
	if open_show:
		# The handle starts a drag; any part of a place that isn't a button takes a drop (the handle, the gap, the row's card).
		column.set_drag_forwarding(_get_order_drag.bind(column, entry, tag), _can_drop_order.bind(entry), _drop_order.bind(target_show, entry))
		outer.set_drag_forwarding(Callable(), _can_drop_order.bind(entry), _drop_order.bind(target_show, entry))
		row.set_drag_forwarding(Callable(), _can_drop_order.bind(entry), _drop_order.bind(target_show, entry))
	if item["kind"] != "match":
		return outer
	# A post-match angle isn't a place of its own on the order: it is shown under the match it follows.
	var angles: Array[Dictionary] = Angles.get_for_match(target_show, int(item["index"]))
	if angles.is_empty():
		return outer
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	stack.add_child(outer)
	for angle in angles:
		var indent := MarginContainer.new()
		indent.add_theme_constant_override("margin_left", ORDER_HANDLE_WIDTH + 8)
		indent.add_child(_build_segment_row(target_show, angle))
		stack.add_child(indent)
	return stack


## (Phase 73) A small flat ▲ / ▼ button for the running order's handle column.
func _order_arrow(glyph: String, tip: String, on_press: Callable) -> Button:
	var arrow := Button.new()
	arrow.text = glyph
	arrow.flat = true
	arrow.tooltip_text = tip
	arrow.focus_mode = Control.FOCUS_NONE
	arrow.custom_minimum_size = Vector2(30, 26)
	arrow.add_theme_font_size_override("font_size", UITheme.SIZE_SMALL)
	arrow.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	arrow.add_theme_color_override("font_hover_color", UITheme.GOLD)
	arrow.pressed.connect(on_press)
	return arrow


## Drag and drop on the running order (phase 60 - Control.set_drag_forwarding, so no subclass is needed). The drag data is
## {"card_entry": the match / segment / slot Dictionary}; a drop anywhere on another place moves it there (CardFlow.move_to - within its own
## section: the pre-show and the main card are reordered separately).
func _get_order_drag(_at: Vector2, handle: Control, entry: Dictionary, tag: String) -> Variant:
	var preview := PanelContainer.new()
	preview.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG_CARD_ALT, UITheme.RADIUS_SMALL, UITheme.GOLD, 2, 16, 8))
	var text := UITheme.label("Moving %s" % (MatchTypes.describe_match(entry) if entry.has("sides") else String(entry.get("label", entry.get("kind", tag)))), "H3")
	preview.add_child(text)
	handle.set_drag_preview(preview)
	return {"card_entry": entry}


func _can_drop_order(_at: Vector2, data: Variant, target_entry: Dictionary) -> bool:
	return data is Dictionary and (data as Dictionary).has("card_entry") and not is_same((data as Dictionary)["card_entry"], target_entry)


func _drop_order(_at: Vector2, data: Variant, target_show: Show, target_entry: Dictionary) -> void:
	var problem: String = CardFlow.move_to(target_show, (data as Dictionary)["card_entry"], target_entry)
	if problem != "":
		UIManager.show_toast(problem, true)
		return
	# (Rebuilt a frame later: the drop is still being handled by a control this rebuild frees.)
	_build_profile.call_deferred()


func _move_entry(target_show: Show, entry: Dictionary, delta: int) -> void:
	var problem: String = CardFlow.move(target_show, entry, delta)
	if problem != "":
		UIManager.show_toast(problem, true)
		return
	_build_profile()


## An empty place a template left: what it is for, and links to fill it or take it off the card. (Phase 73) One dense line: the
## "Empty slot" badge, the slot's name, a dim hint that gives way first, then Fill slot and Remove.
func _build_slot_row(target_show: Show, slot: Dictionary) -> Control:
	var row_card: PanelContainer = UITheme.card("CardRow")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row_card.add_child(row)
	row.add_child(UITheme.badge("Empty slot", UITheme.TEXT_MUTED))
	if bool(slot.get("dark", false)):
		row.add_child(UITheme.badge("Dark", UITheme.BLUE))
	var name_label := UITheme.label(String(slot["label"]), "H3")
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_label)
	var slot_noun: String = "match" if slot["kind"] == "match" else String(slot["kind"]).to_lower()
	var hint := UITheme.label("Fill it with %s %s, or take it off the card." % ["an" if slot_noun.begins_with("i") else "a", slot_noun], "Small")
	hint.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hint)
	var fill := Button.new()
	fill.text = "Fill slot"
	UITheme.make_primary(fill)
	fill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fill.pressed.connect(_fill_slot.bind(target_show, slot))
	row.add_child(fill)
	var remove_link := LinkButton.new()
	remove_link.text = "Remove"
	remove_link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	remove_link.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	remove_link.pressed.connect(_remove_slot.bind(target_show, slot))
	row.add_child(remove_link)
	return row_card


## The slot being filled by the match builder that is open (see _commit_match); {} when none.
var _pending_slot: Dictionary = {}


func _fill_slot(target_show: Show, slot: Dictionary) -> void:
	if slot["kind"] == "match":
		# (Phase 88) The full-page Match Builder; the slot comes back with the match (see _take_built_match).
		UIManager.open_match_builder(target_show, {}, bool(slot.get("dark", false)), slot)
		return
	_pending_slot = {}
	# (Phase 91) The full-page Segment Builder; the slot comes back with the segment (see _take_built_segment).
	UIManager.open_segment_builder(target_show, {}, slot, String(slot["kind"]))


func _remove_slot(target_show: Show, slot: Dictionary) -> void:
	CardFlow.remove_slot(target_show, slot)
	_build_profile()


## Warnings about the card as it stands (amber): double bookings, a death spot before the main event, empty slots.
## The Card Warnings card: CardFlow's warnings, then (phase 69) the Head Booker's notes (Staff.get_card_advice), each badged with who
## is saying it.
func _build_warnings_card(warnings: Array[Dictionary], booker_notes: Array[Dictionary] = []) -> Control:
	var card: PanelContainer = UITheme.titled_card("Card Warnings")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	# (Phase 73: the card lives in the narrower right column - every line wraps to the column's width.)
	for warning in warnings:
		var line := UITheme.label(String(warning["text"]), "Small")
		line.add_theme_color_override("font_color", UITheme.ORANGE)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(line)
	# (Phase 90) Signed by the show's own booker when its series has one.
	var signed_by: String = Staff.get_show_booker_label(GameState.selected_event)
	for note in booker_notes:
		# The signature over the note (side by side there isn't the room in this column).
		var badge: Control = UITheme.badge(signed_by, UITheme.GOLD_LIGHT)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		body.add_child(badge)
		var line := UITheme.label(String(note["text"]), "Small")
		line.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(line)
	return card


## The "Card Expectations" indicator: how this card reads against the promotion's house style (see CardExpectations) - fans notice a card that doesn't feel
## like one of your shows, even before you press Run Show.
func _build_expectations_card(target_show: Show) -> Control:
	var reading: Dictionary = CardExpectations.evaluate(target_show)
	var card: PanelContainer = UITheme.titled_card("Card Expectations")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(UITheme.badge(String(reading["style"]), UITheme.PURPLE))
	top.add_child(UITheme.badge("Fits" if reading["fits"] else "Doesn't fit", UITheme.GREEN if reading["fits"] else UITheme.ORANGE))
	body.add_child(top)
	var blurb := UITheme.label(String(reading["blurb"]), "Small")
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	blurb.custom_minimum_size = Vector2(700, 0)
	body.add_child(blurb)
	body.add_child(UITheme.kv("Promos & segments", "%d%% of the card (%d-%d%% expected)" % [
		int(round(float(reading["segment_share"]) * 100.0)), int(round(float(reading["segment_range"][0]) * 100.0)), int(round(float(reading["segment_range"][1]) * 100.0))],
		UITheme.ORANGE if float(reading["segment_miss"]) > CardExpectations.MISS_FLOOR else UITheme.TEXT))
	body.add_child(UITheme.kv("Specialty stipulations", "%d%% of the matches (%d-%d%% expected)" % [
		int(round(float(reading["spectacle_share"]) * 100.0)), int(round(float(reading["spectacle_range"][0]) * 100.0)), int(round(float(reading["spectacle_range"][1]) * 100.0))],
		UITheme.ORANGE if float(reading["spectacle_miss"]) > CardExpectations.MISS_FLOOR else UITheme.TEXT))
	if not bool(reading["fits"]):
		var note := UITheme.label(String(reading["note"]), "Small")
		note.add_theme_color_override("font_color", UITheme.ORANGE)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		note.custom_minimum_size = Vector2(700, 0)
		body.add_child(note)
	return card


## The booker's own note on the show: written before it, kept in the archive afterwards.
func _build_notes_card(target_show: Show) -> Control:
	var card: PanelContainer = UITheme.titled_card("Booker's Notes")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	if target_show.is_completed or target_show.is_cancelled:
		var saved := UITheme.label(target_show.notes, "Small")
		saved.autowrap_mode = TextServer.AUTOWRAP_WORD
		saved.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(saved)
		return card
	var box := TextEdit.new()
	box.placeholder_text = "What are you trying to do with this show? The note is kept with the show once it has been run."
	box.custom_minimum_size = Vector2(0, 90)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.text = target_show.notes
	box.text_changed.connect(func():
		target_show.notes = box.text
	)
	body.add_child(box)
	return card


## A side of a match as the card shows it: the wrestlers (or their team's name) - or, for a one-night tournament bout whose side is still to
## be decided (phase 68), "Winner of Semi Final 1".
func _describe_card_side(match_data: Dictionary, side_index: int) -> String:
	var side: Array = match_data["sides"][side_index]
	if side.is_empty() and MatchTypes.is_tournament_match(match_data):
		var tournament: Tournament = Tournaments.find_by_id(MatchTypes.get_tournament_id(match_data))
		var bout_index: int = MatchTypes.get_tournament_match_index(match_data)
		if tournament != null and bout_index >= 0 and bout_index < tournament.bracket_matches.size() and side_index < 2:
			return Tournaments.describe_bout_side(tournament, bout_index, side_index)
		return "TBD"
	return MatchTypes.describe_side(side)


## (Phase 73) A dense card (CardRow): badges, the names (H3), the booked winner, and on the right the status + length on one line with the
## actions as a row of links under it.
func _build_match_row(target_show: Show, match_data: Dictionary) -> Control:
	var row_card: PanelContainer = UITheme.card("CardRow")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row_card.add_child(row)

	var has_result: bool = match_data["result"] != ""
	var was_cancelled: bool = has_result and String(match_data["result"]).begins_with("Match cancelled")
	var show_winner: bool = has_result and not was_cancelled

	# --- Left: badges, then who's in the match ---
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 3)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 10)
	badges.add_theme_constant_override("v_separation", 6)
	if CardFlow.is_dark(match_data):
		badges.add_child(UITheme.badge("Dark match", UITheme.BLUE))
	# A tournament bout (phase 55): "King of the Ring - Semi Final", "G1 Climax - Block A".
	var tournament_context: String = Tournaments.describe_match_context(match_data)
	if tournament_context != "":
		badges.add_child(UITheme.badge(tournament_context, UITheme.GOLD_LIGHT))
	if match_data["type"] != "Singles":
		badges.add_child(UITheme.badge(match_data["type"], UITheme.TEAL))
	if match_data["stipulation"] != "Standard" and match_data["stipulation"] != match_data["type"]:
		badges.add_child(UITheme.badge(match_data["stipulation"], UITheme.ORANGE))
	if match_data["is_title_match"]:
		badges.add_child(UITheme.badge("Title - " + match_data["title_name"], UITheme.GOLD))
	if String(match_data.get("cash_in", "")) != "":
		badges.add_child(UITheme.badge("Briefcase Cash-In", UITheme.ORANGE))
	if String(match_data["stipulation"]) == MatchTypes.BRIEFCASE_STIP:
		var target: String = MatchTypes.get_briefcase_target(match_data)
		badges.add_child(UITheme.badge("For a shot at: %s" % ("any singles title" if target == MatchTypes.BRIEFCASE_ANY else target), UITheme.GOLD_LIGHT))
	var directive_name: String = MatchTypes.get_match_directive(match_data)
	if directive_name != MatchTypes.DEFAULT_DIRECTIVE:
		badges.add_child(UITheme.badge(directive_name, UITheme.BLUE))
	var finish_name: String = MatchTypes.get_match_finish(match_data)
	if finish_name != MatchTypes.DEFAULT_FINISH:
		badges.add_child(UITheme.badge(finish_name, UITheme.TEAL if MatchTypes.is_clean_finish(finish_name) else UITheme.ORANGE))
	if bool(match_data.get("protect_finish", false)):
		badges.add_child(UITheme.badge("Protected finish", UITheme.GREEN))
	# Women's and intergender matches are labelled (an ordinary men's match isn't).
	var gender_kind: String = Divisions.get_match_kind(match_data)
	if gender_kind == Divisions.WOMEN:
		badges.add_child(UITheme.badge("Women's match", UITheme.PINK))
	elif gender_kind == Divisions.INTERGENDER:
		badges.add_child(UITheme.badge("Intergender", UITheme.PURPLE))
	if float(match_data.get("hype", 0.0)) > 0.0 and not has_result:
		badges.add_child(UITheme.badge("Hyped +%.2f" % float(match_data["hype"]), UITheme.GREEN))
	var match_index: int = target_show.matches.find(match_data)
	# (Phase 85) A special guest referee, and which way they lean.
	if MatchTypes.has_guest_referee(match_data):
		var ref_name: String = MatchTypes.get_guest_referee(match_data)
		var ref_badge: Control = UITheme.badge("Ref: %s" % Personas.display(ref_name), UITheme.TEAL)
		var lean: String = "their own leanings decide it on the night"
		if match_data.has("ref_bias"):
			var bias_side: int = MatchTypes.bias_to_side(MatchTypes.get_referee_bias(match_data))
			lean = "impartial" if bias_side < 0 else "biased towards %s" % _describe_card_side(match_data, bias_side)
		ref_badge.tooltip_text = "Special guest referee: %s (%s)." % [Personas.display(ref_name), lean]
		ref_badge.mouse_filter = Control.MOUSE_FILTER_PASS
		badges.add_child(ref_badge)
	# (Phase 80) What happens before the bell (PreMatch), with the details in the tooltip.
	if match_data.has("pre_match") and not (match_data["pre_match"] as Dictionary).is_empty():
		var before_badge: Control = UITheme.badge("Before: %s" % match_data["pre_match"]["kind"], UITheme.PURPLE)
		before_badge.tooltip_text = PreMatch.describe(match_data)
		before_badge.mouse_filter = Control.MOUSE_FILTER_PASS
		badges.add_child(before_badge)
	for angle in Angles.get_for_match(target_show, match_index):
		badges.add_child(UITheme.badge("Then: %s" % angle["kind"], UITheme.PURPLE))
	# (An audible is shown with the result, on the right - see _build_consequence_badges.)
	if not has_result:
		for story in Storylines.find_related_sides(match_data["sides"]):
			badges.add_child(UITheme.badge("Storyline - " + story.storyline_name, UITheme.PURPLE))
	if badges.get_child_count() > 0:
		left.add_child(badges)
	else:
		badges.free()      # (never added to the page - it would leak)

	var winner_side: int = int(match_data["winner_side"])
	var is_draw: bool = MatchTypes.is_draw(match_data)
	if MatchTypes.is_royal(match_data["type"]):
		var title_label := UITheme.label(MatchTypes.describe_match(match_data), "H3")
		left.add_child(title_label)
		var entrants := UITheme.label(", ".join(MatchTypes.get_participants(match_data)), "Small")
		entrants.autowrap_mode = TextServer.AUTOWRAP_WORD
		entrants.custom_minimum_size = Vector2(560, 0)
		left.add_child(entrants)
		if show_winner:
			var winner_label := UITheme.label("Winner: %s" % match_data["sides"][winner_side][0], "H3")
			winner_label.add_theme_color_override("font_color", UITheme.GOLD)
			left.add_child(winner_label)
	else:
		var names_row := HFlowContainer.new()
		names_row.add_theme_constant_override("h_separation", 14)
		for i in range(match_data["sides"].size()):
			if i > 0:
				names_row.add_child(UITheme.label("vs", "Dim"))
			var side: Array = match_data["sides"][i]
			var side_label := UITheme.label(_describe_card_side(match_data, i), "H3")
			if show_winner and not is_draw:
				side_label.add_theme_color_override("font_color", UITheme.GOLD if i == winner_side else UITheme.TEXT_MUTED)
			elif side.is_empty():
				side_label.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
			names_row.add_child(side_label)
		left.add_child(names_row)

	# (Phase 72) Someone booked in it can't work tonight: a Substitute button beside each of them (MatchTypes.substitute_in_match).
	if not has_result:
		for missing_name in MatchTypes.get_unavailable_participants(match_data):
			var sub_row := HBoxContainer.new()
			sub_row.add_theme_constant_override("separation", 12)
			var missing_w: Wrestler = GameState.get_wrestler_by_name(missing_name)
			var why: String = "has left the promotion" if missing_w == null else "is %s" % MatchTypes.get_ringside_problem(missing_w)
			var missing_label := UITheme.label("%s %s." % [Personas.display(missing_name), why], "Small")
			missing_label.add_theme_color_override("font_color", UITheme.ORANGE)
			missing_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sub_row.add_child(missing_label)
			var sub_button := Button.new()
			sub_button.text = "Substitute..."
			sub_button.tooltip_text = "Put someone fit in %s's place in this match - everything else about it stays as booked." % Personas.display(missing_name)
			sub_button.pressed.connect(_open_match_substitute_picker.bind(target_show, match_data, missing_name))
			sub_row.add_child(sub_button)
			left.add_child(sub_row)

	# Phase 54: a Lumberjack match's lumberjacks, and (once run) the entrance / elimination order, folded away until asked for.
	var lumberjacks: Array[String] = MatchTypes.get_lumberjacks(match_data)
	if not lumberjacks.is_empty():
		var lumberjack_label := UITheme.label("Lumberjacks: %s" % MatchTypes.join_names(lumberjacks), "Small")
		lumberjack_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		lumberjack_label.custom_minimum_size = Vector2(560, 0)
		left.add_child(lumberjack_label)
	if show_winner:
		var order_toggle: Control = _build_elimination_toggle(match_data)
		if order_toggle != null:
			left.add_child(order_toggle)

	if not has_result:
		if MatchTypes.is_royal(match_data["type"]):
			left.add_child(UITheme.label("Booked winner: %s" % match_data["sides"][winner_side][0], "Dim"))
		elif is_draw:
			left.add_child(UITheme.label("Booked to end in a time-limit draw (needs %d+ minutes)." % MatchTypes.DRAW_MIN_MINUTES, "Dim"))
		else:
			var how: String = String(MatchTypes.get_finish(finish_name)["verb"])
			var booked_text: String = "Booked winner: %s%s" % [_describe_card_side(match_data, winner_side), (" " + how) if how != "" else ""]
			# The belt doesn't change hands on a DQ or count-out: say so before it surprises anyone.
			if match_data["is_title_match"] and not MatchTypes.finish_changes_title(finish_name):
				booked_text += " - the title stays with the champion"
			# (Phase 78) Who causes a distraction / backfire.
			if MatchTypes.finish_has_cause(finish_name):
				booked_text += " (caused by %s)" % (Personas.display(String(match_data["distractor"])) if String(match_data.get("distractor", "")) != "" else "someone at ringside")
			left.add_child(UITheme.label(booked_text, "Dim"))
	# (Phase 78) The guest commentator, on the card whether the match has run or not.
	if String(match_data.get("guest_commentator", "")) != "":
		var guest_label := UITheme.label("On commentary: %s" % Personas.display(String(match_data["guest_commentator"])), "Small")
		guest_label.add_theme_color_override("font_color", UITheme.TEAL)
		left.add_child(guest_label)
	row.add_child(left)

	# --- Right: result, or pending + Remove ---
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	if has_result:
		var result_lines: PackedStringArray = String(match_data["result"]).split("\n")
		if was_cancelled:
			right.add_child(_build_result_label(result_lines[0], UITheme.RED))
		else:
			right.add_child(_build_result_label("%d min" % Shows.get_match_minutes(match_data), UITheme.TEXT_DIM))
			# Line 0 is "X defeated Y" (the winner is already gold on the left) - except a draw, which has no gold winner, so its headline is shown too.
			if is_draw:
				right.add_child(_build_result_label(result_lines[0], UITheme.TEXT_DIM))
			# Line 1 is the star ratings: shown as chips when the match kept its ratings (every match run since they were stored).
			var chips: Control = _build_rating_chips(match_data)
			var first_note: int = 1
			if chips != null and result_lines.size() > 1 and result_lines[1].begins_with("Quality:"):
				right.add_child(chips)
				first_note = 2
			var consequences: Control = _build_consequence_badges(match_data, result_lines)
			if consequences != null:
				right.add_child(consequences)
			# Anything after is a note (injury lines are badges now, when there are badges for them).
			var injuries_as_badges: bool = consequences != null and not _get_injuries(match_data, result_lines).is_empty()
			for i in range(first_note, result_lines.size()):
				if injuries_as_badges and _is_injury_line(result_lines[i]):
					continue
				right.add_child(_build_result_label(result_lines[i], _result_line_color(result_lines[i], i)))
	else:
		# (Phase 73) Status and length on one line, the actions as one row of links under it.
		right.add_child(_build_pending_status(target_show, match_data, Shows.get_match_minutes(match_data)))
		var links: Array[LinkButton] = [_row_link("Edit", "Edit this match.", _open_edit_match_popup.bind(target_show, match_data))]
		# (Phase 80) Before the bell: an ambush, a promo, a spectacle entrance or a code of honour (PreMatchPopup).
		var has_pre_match: bool = not (match_data.get("pre_match", {}) as Dictionary).is_empty()
		links.append(_row_link("Edit pre-match" if has_pre_match else "+ Pre-match", "Change what happens before the bell." if has_pre_match else "Add a pre-match angle: an ambush, a promo, an entrance or a code of honour.", _open_pre_match_popup.bind(target_show, match_index)))
		if Angles.check_can_attach(target_show, match_index) == "":
			links.append(_row_link("+ Angle", "Add a post-match angle straight after it.", _open_post_match_popup.bind(target_show, match_index)))
		if CardFlow.allows_dark(target_show) and (CardFlow.is_dark(match_data) or CardFlow.check_can_dark(target_show, match_data) == ""):
			links.append(_row_link("To main card" if CardFlow.is_dark(match_data) else "To pre-show", "Move it between the pre-show and the main card.", _toggle_dark.bind(target_show, match_data)))
		links.append(_row_link("Remove", "Take it off the card.", _remove_match.bind(target_show, match_data)))
		right.add_child(_link_row(links))
	for cash_in_button in _build_cash_in_buttons(target_show, match_data):
		right.add_child(cash_in_button)
	row.add_child(right)

	return row_card


## The star ratings of a match that has run, as a row of chips: Overall (gold), Quality (teal), Crowd (orange). Null if the match
## didn't keep them ("rating" is the overall, stored with "quality" and "crowd" when the card is run).
func _build_rating_chips(match_data: Dictionary) -> Control:
	if not (match_data.has("quality") and match_data.has("crowd") and match_data.has("rating")):
		return null
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	chips.alignment = BoxContainer.ALIGNMENT_END
	chips.add_child(UITheme.badge("Overall: " + MatchEngine.format_star_rating(float(match_data["rating"])), UITheme.GOLD))
	chips.add_child(UITheme.badge("Quality: " + MatchEngine.format_star_rating(float(match_data["quality"])), UITheme.TEAL))
	chips.add_child(UITheme.badge("Crowd: " + MatchEngine.format_star_rating(float(match_data["crowd"])), UITheme.ORANGE))
	var wear: Control = _build_wear_badge(match_data)
	if wear != null:
		chips.add_child(wear)
	return chips


## (Phase 74) What the match took out of its workers: the average condition lost ("Wear: -6%"), coloured by how heavy it was (a hard night in
## red), with each wrestler's own loss in the tooltip. Null for a match run before wear was kept (MatchEngine.book's "wear_summary").
func _build_wear_badge(match_data: Dictionary) -> Control:
	var summary: Dictionary = match_data.get("wear_summary", {})
	if summary.is_empty():
		return null
	var total: int = 0
	var lines: Array[String] = []
	for wrestler_name in summary:
		total += int(summary[wrestler_name])
		lines.append("%s: -%d%%" % [Personas.display(String(wrestler_name)), int(summary[wrestler_name])])
	var average: int = roundi(float(total) / summary.size())
	var badge: Control = UITheme.badge("Wear: -%d%%" % average, UITheme.stat_color(100 - average * 3))
	badge.tooltip_text = "Condition lost in the match:\n" + "\n".join(lines)
	return badge


## What the match changed, as badges: a title changing hands (gold), going off script (purple) and each injury (red). Null if none.
func _build_consequence_badges(match_data: Dictionary, result_lines: PackedStringArray) -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	row.alignment = FlowContainer.ALIGNMENT_END
	if bool(match_data.get("title_change", false)):
		row.add_child(UITheme.badge("NEW CHAMPION", UITheme.GOLD))
	var audible: Dictionary = match_data.get("audible", {})
	if not audible.is_empty():
		var audible_badge: Control = UITheme.badge("Off-Script / Audible", UITheme.PURPLE)
		audible_badge.tooltip_text = ("The finish was changed: " if audible["kind"] == "overturn" else "The finish was botched: ") + String(audible.get("text", ""))
		row.add_child(audible_badge)
	for injury in _get_injuries(match_data, result_lines):
		var weeks: int = int(injury["weeks"])
		var injury_kind: String = String(injury.get("injury", ""))
		row.add_child(UITheme.badge("Injury: %s%s%s" % [Personas.display(String(injury["name"])), (" - " + injury_kind) if injury_kind != "" else "", (" (%dw)" % weeks) if weeks > 0 else ""], UITheme.RED))
	# A crowd match's milestones (phase 57 - see MatchEngine._milestones).
	var milestones: Dictionary = match_data.get("milestones", {})
	if milestones.has("iron_man"):
		var iron_badge: Control = UITheme.badge("Iron Man: %s" % Personas.display(String(milestones["iron_man"])), UITheme.TEAL)
		iron_badge.tooltip_text = "Lasted the longest: %s in the match." % MatchEngine.format_clock(int(milestones.get("iron_man_seconds", 0)))
		row.add_child(iron_badge)
	if milestones.has("most_eliminations"):
		row.add_child(UITheme.badge("Most Eliminations: %d (%s)" % [int(milestones["most_eliminations_count"]), Personas.display(String(milestones["most_eliminations"]))], UITheme.BLUE))
	if row.get_child_count() == 0:
		# Never added to the page, so nothing else would free it (it used to leak one per quiet match, every rebuild).
		row.free()
		return null
	return row


## Who was hurt in the match: [{"name", "weeks"}]. Recorded when the match ran ("injuries" - see _record_injuries); a match run before
## that was recorded falls back to the "X picked up an injury!" line of its result (no weeks known).
func _get_injuries(match_data: Dictionary, result_lines: PackedStringArray) -> Array:
	if match_data.has("injuries"):
		return match_data["injuries"]
	var found: Array = []
	for line in result_lines:
		if line.ends_with(" picked up an injury!"):
			found.append({"name": line.trim_suffix(" picked up an injury!"), "weeks": 0})
		elif line.ends_with(" picked up injuries!"):
			for injured_name in _split_names(line.trim_suffix(" picked up injuries!")):
				found.append({"name": injured_name, "weeks": 0})
	return found


func _is_injury_line(line: String) -> bool:
	return line.ends_with(" picked up an injury!") or line.ends_with(" picked up injuries!")


## "A, B and C" (MatchTypes.join_names) back into ["A", "B", "C"].
func _split_names(text: String) -> Array[String]:
	var names: Array[String] = []
	for part in text.replace(" and ", ", ").split(", ", false):
		names.append(part.strip_edges())
	return names


## Keeps who a match hurt, and for how long, on the match itself (the wrestler's own injury count runs down as the weeks pass).
func _record_injuries(match_data: Dictionary, result: Dictionary) -> void:
	var injuries: Array = []
	for injured_name in result.get("injured_names", []):
		var w: Wrestler = GameState.get_wrestler_by_name(String(injured_name))
		# (Phase 74) ...and what it was (Medical.pick_injury).
		injuries.append({"name": String(injured_name), "weeks": w.injury_weeks_remaining if w != null else 0, "injury": w.injury_name if w != null else ""})
	if not injuries.is_empty():
		match_data["injuries"] = injuries


## Colour of one line of a match result: ratings gold, storyline news purple,
## match notes dim, and anything else (injuries) red.
func _result_line_color(line: String, index: int) -> Color:
	if index == 1:
		return UITheme.GOLD_LIGHT
	if line.begins_with("Storyline:"):
		return UITheme.PURPLE
	if line.begins_with("Tournament:"):
		return UITheme.GOLD_LIGHT
	if line.begins_with("Audible:"):
		return UITheme.ORANGE
	if line.begins_with("Before the bell:"):
		return UITheme.PURPLE
	if line.begins_with("Note:"):
		return UITheme.TEXT_DIM
	return UITheme.RED

func _build_result_label(text: String, color: Color) -> Label:
	var result_label := UITheme.label(text)
	result_label.add_theme_color_override("font_color", color)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# A long note (an audible, a title that stays put) wraps rather than squeezing the match's names.
	if text.length() > 70:
		result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		result_label.custom_minimum_size = Vector2(520, 0)
	return result_label


## A segment on the running order (promo, interview, confrontation, ambush - or a post-match angle, which is listed under its match).
func _build_segment_row(target_show: Show, segment: Dictionary) -> Control:
	var row_card: PanelContainer = UITheme.card("CardRow")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row_card.add_child(row)

	var has_result: bool = segment["result"] != ""
	var was_cancelled: bool = has_result and String(segment["result"]).begins_with("Segment cancelled")

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 3)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	top_row.add_child(UITheme.badge(segment["kind"], UITheme.PURPLE))
	if Angles.is_angle(segment):
		top_row.add_child(UITheme.label(MatchTypes.join_names(segment["wrestlers"]), "H3"))
		left.add_child(top_row)
		left.add_child(UITheme.label(Angles.describe_position(target_show, segment), "Dim"))
	else:
		top_row.add_child(UITheme.label(" vs ".join(Personas.display_list(segment["wrestlers"])), "H3"))
		if String(segment.get("intent", "")) != "":
			top_row.add_child(UITheme.badge(String(segment["intent"]), UITheme.GOLD))
		left.add_child(top_row)
		left.add_child(UITheme.label("Storyline: %s" % segment["storyline"] if segment["storyline"] != "" else "Standalone segment - no storyline", "Dim"))
		var aim: String = _describe_aim(segment)
		if aim != "":
			left.add_child(UITheme.label(aim, "Small"))
		# Someone booked in it can't appear tonight: a Substitute button beside them (Storylines.substitute_in_segment) - or, in a storyline
		# with nobody else free, a pointer to the storyline's own replacement.
		for missing_name in Storylines.get_unavailable_in_segment(segment):
			var sub_row := HBoxContainer.new()
			sub_row.add_theme_constant_override("separation", 12)
			var missing_w: Wrestler = GameState.get_wrestler_by_name(missing_name)
			var why: String = "has left the promotion" if missing_w == null else "is %s" % MatchTypes.get_ringside_problem(missing_w)
			var missing_label := UITheme.label("%s %s." % [Personas.display(missing_name), why], "Small")
			missing_label.add_theme_color_override("font_color", UITheme.ORANGE)
			missing_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sub_row.add_child(missing_label)
			var sub_button := Button.new()
			if Storylines.get_segment_substitutes(target_show, segment).is_empty() and String(segment["storyline"]) != "":
				sub_button.text = "Replace in Storyline..."
				sub_button.tooltip_text = "Nobody else in \"%s\" can appear tonight. Replace %s in the storyline itself." % [segment["storyline"], Personas.display(missing_name)]
				sub_button.pressed.connect(func():
					GameState.selected_storyline = Storylines.find_by_name(String(segment["storyline"]))
					if GameState.selected_storyline != null:
						UIManager.show_screen("res://ui/screens/storyline_detail_screen.tscn")
				)
			else:
				sub_button.text = "Substitute..."
				sub_button.tooltip_text = "Put someone else in %s's place in this segment - everything else stays as booked." % Personas.display(missing_name)
				sub_button.pressed.connect(_open_segment_substitute_picker.bind(target_show, segment, missing_name))
			sub_row.add_child(sub_button)
			left.add_child(sub_row)
	row.add_child(left)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if has_result:
		var lines: PackedStringArray = String(segment["result"]).split("\n")
		for i in range(lines.size()):
			var color: Color = UITheme.RED if was_cancelled else (UITheme.GOLD_LIGHT if i == 0 else UITheme.PURPLE)
			right.add_child(_build_result_label(lines[i], color))
	else:
		right.add_child(_build_pending_status(target_show, segment, Shows.get_segment_minutes(segment)))
		right.add_child(_link_row([
			_row_link("Edit", "Edit this segment." if not Angles.is_angle(segment) else "Edit this angle.", _open_edit_segment_popup.bind(target_show, segment)),
			_row_link("Remove", "Take it off the card.", _remove_segment.bind(target_show, segment)),
		] as Array[LinkButton]))
	row.add_child(right)
	return row_card


## (Phase 73) "NOT YET RUN" and the length spinner side by side, for an unrun match or segment.
func _build_pending_status(target_show: Show, item: Dictionary, minutes: int) -> Control:
	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 10)
	status_row.alignment = BoxContainer.ALIGNMENT_END
	status_row.add_child(UITheme.badge("Not yet run", UITheme.TEXT_MUTED))
	status_row.add_child(_build_minutes_spin(target_show, item, minutes))
	return status_row


## (Phase 73) A small link for a running-order row's action row.
func _row_link(text: String, tip: String, on_press: Callable) -> LinkButton:
	var link := LinkButton.new()
	link.text = text
	link.tooltip_text = tip
	link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	link.add_theme_font_size_override("font_size", UITheme.SIZE_SMALL)
	link.pressed.connect(on_press)
	return link


## (Phase 73) A row of action links, right-aligned, separated by dots.
func _link_row(links: Array[LinkButton]) -> Control:
	var link_row := HBoxContainer.new()
	link_row.add_theme_constant_override("separation", 8)
	link_row.alignment = BoxContainer.ALIGNMENT_END
	for i in range(links.size()):
		if i > 0:
			var dot := UITheme.label("·", "Small")
			dot.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
			link_row.add_child(dot)
		link_row.add_child(links[i])
	return link_row


## What a promo or interview is for and who runs it, as one line ("" for a plain segment).
func _describe_aim(segment: Dictionary) -> String:
	var parts: Array[String] = []
	var intent: String = String(segment.get("intent", ""))
	var target: String = String(segment.get("target", ""))
	if intent == "Put Opponent Over" and target != "":
		parts.append("putting over %s" % Personas.display(target))
	elif intent == "Call Out Talent" and target != "":
		parts.append("calling out %s" % Personas.display(target))
	elif intent == "Build Upcoming Match" and target != "":
		parts.append("building the match with %s on %s" % [Personas.display(target), segment.get("target_show", "")])
	elif intent == "Hype Self":
		parts.append("hyping themselves")
	if String(segment.get("interviewer", "")) != "":
		parts.append("interviewer: %s" % segment["interviewer"])
	return "  -  ".join(parts)


## A "min" spinner for a match or segment that hasn't been run: changing it updates the booked
## length and the Running Time card (and nothing else is rebuilt).
func _build_minutes_spin(target_show: Show, item: Dictionary, minutes: int) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = Shows.MIN_MINUTES
	spin.max_value = Shows.MAX_MINUTES
	# A squash is over in 2 to 4 minutes.
	var directive: Dictionary = MatchTypes.get_directive(MatchTypes.get_match_directive(item)) if item.has("type") else {}
	if directive.has("min_minutes"):
		spin.min_value = int(directive["min_minutes"])
		spin.max_value = int(directive["max_minutes"])
	spin.suffix = "min"
	spin.value = minutes
	spin.custom_minimum_size = Vector2(120, 0)
	spin.tooltip_text = "How long this runs on air."
	# .bind adds the item and the show after the signal's own value.
	spin.value_changed.connect(_on_minutes_changed.bind(item, target_show))
	return spin


func _on_minutes_changed(value: float, item: Dictionary, target_show: Show) -> void:
	item["minutes"] = int(value)
	_refresh_timing(target_show)


## The Venue and Market card of a show still to be run: where it is held (changeable), the crowd it is forecast to draw,
## how well known you are there, how saturated the market is, and the flagship controls for a PPV or Main Event.
func _refresh_market(target_show: Show) -> void:
	if _market_slot == null:
		return
	for child in _market_slot.get_children():
		_market_slot.remove_child(child)
		child.queue_free()
	if target_show.is_cancelled or target_show.is_completed:
		return
	_market_slot.add_child(_build_market_card(target_show))


func _build_market_card(target_show: Show) -> Control:
	var card: PanelContainer = UITheme.titled_card("Venue and Market")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)

	# (Phase 70) What an open or failed boardroom crisis is doing to this show's money.
	var crisis_badges: Control = _build_crisis_badges(target_show)
	if crisis_badges != null:
		body.add_child(crisis_badges)
	var banned: bool = Boardroom.is_large_venue_banned()

	# --- Where (changeable until the show is run) ---
	var where_row := HBoxContainer.new()
	where_row.add_theme_constant_override("separation", 12)
	var venue_names: Array = Market.VENUES.keys()
	var venue_dropdown := OptionButton.new()
	for venue_name in venue_names:
		venue_dropdown.add_item("%s (%s seats)" % [venue_name, UITheme.number(Market.get_venue_capacity(target_show.show_type, venue_name))])
		# (Phase 70) The blacklist keeps you out of the big buildings.
		if banned and Boardroom.is_large_venue(target_show.show_type, String(venue_name)):
			venue_dropdown.set_item_disabled(venue_dropdown.item_count - 1, true)
			venue_dropdown.set_item_tooltip(venue_dropdown.item_count - 1, "Blacklisted: the big venues won't take you for %s." % UITheme.plural(Boardroom.get_penalty_days_left("venues"), "day"))
	venue_dropdown.select(venue_names.find(Market.get_venue(target_show)))
	venue_dropdown.tooltip_text = "A bigger venue only helps if the card draws enough to fill it."
	venue_dropdown.item_selected.connect(_on_venue_chosen.bind(target_show, venue_names))
	var named: Dictionary = Market.get_show_named_venue(target_show)
	venue_dropdown.disabled = not named.is_empty()
	where_row.add_child(venue_dropdown)
	var region_names: Array[String] = Market.get_region_names()
	var region_dropdown := OptionButton.new()
	for region_name in region_names:
		region_dropdown.add_item(region_name + (" (home)" if region_name == Market.get_home_region() else ""))
	region_dropdown.select(region_names.find(Market.get_region(target_show)))
	region_dropdown.item_selected.connect(_on_region_chosen.bind(target_show, region_names))
	where_row.add_child(region_dropdown)
	body.add_child(where_row)

	# (Phase 60) a named venue in the region - or none (a generic venue of the size above).
	var named_venues: Array[Dictionary] = Market.get_named_venues_in(Market.get_region(target_show))
	if not named_venues.is_empty():
		var named_dropdown := OptionButton.new()
		named_dropdown.add_item("Any %s in %s" % [Market.get_venue(target_show).to_lower(), Market.get_region(target_show)])
		for venue in named_venues:
			var affinity: String = Market.describe_styles(venue)
			named_dropdown.add_item("%s  (%s seats%s)" % [venue["name"], UITheme.number(int(venue["capacity"])), (" - " + affinity) if affinity != "" else ""])
			if banned and Boardroom.is_large_venue(target_show.show_type, "", int(venue["capacity"])):
				named_dropdown.set_item_disabled(named_dropdown.item_count - 1, true)
				named_dropdown.set_item_tooltip(named_dropdown.item_count - 1, "Blacklisted: the big venues won't take you for %s." % UITheme.plural(Boardroom.get_penalty_days_left("venues"), "day"))
		var chosen: int = 0
		for i in range(named_venues.size()):
			if String(named_venues[i]["name"]) == String(named.get("name", "")):
				chosen = i + 1
		named_dropdown.select(chosen)
		named_dropdown.tooltip_text = "A named venue has its own seats and hire cost; a famous one sells more tickets, and its crowd loves some styles more than others."
		named_dropdown.item_selected.connect(_on_named_venue_chosen.bind(target_show, named_venues))
		body.add_child(named_dropdown)
		if not named.is_empty():
			var prestige: int = int(named.get("prestige", 50))
			body.add_child(UITheme.kv("Venue", "%s - %s prestige, %s to hire" % [named["name"], GameState.get_reputation_tier(prestige), UITheme.money(Market.get_show_venue_cost(target_show))]))

	# (Phase 60) ticket pricing.
	var ticket_row := HBoxContainer.new()
	ticket_row.add_theme_constant_override("separation", 12)
	ticket_row.add_child(UITheme.label("Tickets:", "Dim"))
	var ticket_dropdown := OptionButton.new()
	for tier_name in Finances.TICKET_TIER_NAMES:
		ticket_dropdown.add_item("%s (x%.2f price)" % [tier_name, float(Finances.TICKET_TIERS[tier_name]["price"])])
	ticket_dropdown.select(Finances.TICKET_TIER_NAMES.find(Finances.get_ticket_tier(target_show)))
	ticket_dropdown.tooltip_text = String(Finances.TICKET_TIERS[Finances.get_ticket_tier(target_show)]["blurb"])
	ticket_dropdown.item_selected.connect(_on_ticket_tier_chosen.bind(target_show))
	ticket_row.add_child(ticket_dropdown)
	body.add_child(ticket_row)

	# --- The forecast and the market ---
	var forecast: Dictionary = Finances.estimate_attendance(target_show)
	var region: String = String(forecast["region"])
	var ratio: float = Market.get_ratio(region, maxi(target_show.scheduled_total_days, GameState.get_total_days_elapsed()), target_show)
	var level: String = String(forecast["level"])
	body.add_child(UITheme.kv("Forecast crowd", "about %s of %s seats" % [UITheme.number(int(forecast["attendance"])), UITheme.number(int(forecast["capacity"]))]))
	# The gate that crowd would pay at these prices, and what the building costs (phase 60).
	var price: float = float(Finances.get_tier(GameState.promotion.tier)["ticket"]) * float(Finances.SHOW_TYPES.get(target_show.show_type, Finances.SHOW_TYPES["TV Show"])["price"]) * (Market.FLAGSHIP_PRICE if target_show.is_flagship else 1.0) * Finances.get_ticket_price_multiplier(target_show)
	body.add_child(UITheme.kv("Forecast gate", "about %s (%s a ticket), venue %s" % [UITheme.money(int(round(int(forecast["attendance"]) * price))), UITheme.money(int(round(price))), UITheme.money(Market.get_show_venue_cost(target_show))]))
	body.add_child(UITheme.kv("Known in %s as" % region, Market.get_reputation_tier(region)))
	# (Phase 95) What the territory's crowd likes to see (Market.get_culture_crowd_bonus).
	body.add_child(UITheme.kv("Crowd loves", "%s (%s)" % [Market.describe_region_styles(region), String(Market.REGIONS[region]["flavour"])]))
	body.add_child(UITheme.kv("Market", "%s - %s" % [level, Market.describe_multiplier(Market.get_saturation_multiplier(target_show, maxi(target_show.scheduled_total_days, GameState.get_total_days_elapsed())))], Market.get_level_color(level)))
	if region != Market.get_home_region():
		body.add_child(UITheme.kv("Travel", "%s for the trip" % UITheme.money(Market.get_travel_cost(region))))
	if ratio > Market.BUSY_ABOVE:
		body.add_child(UITheme.label("You have run a lot of shows in %s lately. Taking this one elsewhere, or spacing them out, would sell more tickets." % region, "Small"))

	# --- Flagship ---
	if Market.FLAGSHIP_TYPES.has(target_show.show_type):
		body.add_child(HSeparator.new())
		if target_show.is_flagship:
			body.add_child(UITheme.label("This is a flagship event: bigger crowd, higher prices and pay-per-view buys - but your top stars are expected on it and it must deliver (4 stars or better pleases the board, fans and sponsors; under 3 embarrasses them).", "Small"))
			var missing: Array[Wrestler] = Market.get_excluded_stars(Market.get_card_names(target_show))
			if not missing.is_empty():
				var names: Array[String] = []
				for w in missing:
					names.append(w.wrestler_name)
				var warning := UITheme.label("Not booked yet: %s. Top stars left off the flagship lose morale." % ", ".join(names), "Small")
				warning.add_theme_color_override("font_color", UITheme.ORANGE)
				warning.autowrap_mode = TextServer.AUTOWRAP_WORD
				warning.custom_minimum_size = Vector2(600, 0)
				body.add_child(warning)
			var remove_button := Button.new()
			remove_button.text = "Remove flagship status"
			remove_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			remove_button.pressed.connect(_set_flagship.bind(target_show, false))
			body.add_child(remove_button)
		else:
			var problem: String = Market.check_flagship(target_show)
			var flag_button := Button.new()
			flag_button.text = "Make this a flagship event"
			flag_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			flag_button.disabled = problem != ""
			flag_button.tooltip_text = problem
			flag_button.pressed.connect(_set_flagship.bind(target_show, true))
			body.add_child(flag_button)
			if problem != "":
				body.add_child(UITheme.label(problem, "Small"))
	return card


## (Phase 70) Badges for a boardroom crisis that touches this show: an open fan boycott (fewer advance sales), the venues' surcharge,
## the merchandise slump after a boycott went ahead, and the big-venue blacklist - each with its reason as a tooltip. Null if none.
func _build_crisis_badges(target_show: Show) -> Control:
	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 8)
	badges.add_theme_constant_override("v_separation", 6)
	var fans: Dictionary = Boardroom.get_open_crisis("fans")
	if not fans.is_empty():
		var boycott: Control = UITheme.badge("Boycott threat: ticket sales -%d%%" % int(round((1.0 - Boardroom.FAN_BOYCOTT_DEMAND) * 100.0)), UITheme.RED)
		boycott.tooltip_text = "%s (%s)" % [String(fans["demand"]), Boardroom.describe_time_left(fans)]
		badges.add_child(boycott)
	var venues: Dictionary = Boardroom.get_open_crisis("venues")
	if not venues.is_empty():
		var surcharge: Control = UITheme.badge("Venue surcharge +%d%%" % int(round((Boardroom.VENUE_SURCHARGE - 1.0) * 100.0)), UITheme.ORANGE)
		surcharge.tooltip_text = "%s (%s)" % [String(venues["demand"]), Boardroom.describe_time_left(venues)]
		badges.add_child(surcharge)
	for penalty in Boardroom.get_active_penalties():
		var lingering: Control = UITheme.badge("%s (%s)" % [String(penalty["name"]), UITheme.plural(int(penalty["days_left"]), "day")], UITheme.ORANGE)
		lingering.tooltip_text = String(penalty["text"])
		badges.add_child(lingering)
	var blocked: String = Boardroom.check_venue_allowed(target_show)
	if blocked != "":
		var warning: Control = UITheme.badge("Venue blacklisted", UITheme.RED)
		warning.tooltip_text = blocked
		badges.add_child(warning)
	if badges.get_child_count() == 0:
		badges.queue_free()
		return null
	return badges


func _on_venue_chosen(index: int, target_show: Show, venue_names: Array) -> void:
	target_show.venue = venue_names[index]
	_refresh_market(target_show)


func _on_region_chosen(index: int, target_show: Show, region_names: Array[String]) -> void:
	target_show.region = region_names[index]
	# A named venue belongs to its region: moving the show lets it go.
	if Market.get_show_named_venue(target_show).is_empty():
		target_show.venue_name = ""
	_refresh_market(target_show)


## (Phase 60) The named venue picker: 0 = a generic venue of the chosen size, else a named venue of the region.
func _on_named_venue_chosen(index: int, target_show: Show, named_venues: Array[Dictionary]) -> void:
	target_show.venue_name = String(named_venues[index - 1]["name"]) if index >= 1 and index - 1 < named_venues.size() else ""
	_refresh_market(target_show)


func _on_ticket_tier_chosen(index: int, target_show: Show) -> void:
	target_show.ticket_tier = Finances.TICKET_TIER_NAMES[index]
	_refresh_market(target_show)


func _set_flagship(target_show: Show, on: bool) -> void:
	target_show.is_flagship = on and Market.check_flagship(target_show) == ""
	_build_profile()


## Rebuilds just the Running Time card: booked minutes against what the show should fill.
func _refresh_timing(target_show: Show) -> void:
	if _timing_slot == null:
		return
	for child in _timing_slot.get_children():
		_timing_slot.remove_child(child)
		child.queue_free()
	if target_show.is_cancelled:
		return
	_timing_slot.add_child(_build_timing_card(target_show))


## A slim strip (no section caption - its position at the head of the card column already says what it is). (Phase 73) It heads the left
## column now, not the whole page, and its advice line wraps to that column.
func _build_timing_card(target_show: Show) -> Control:
	var card: PanelContainer = UITheme.card("CardRow")
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	card.add_child(body)

	var timing: Dictionary = Shows.get_timing(target_show)
	var status: String = String(timing["status"])
	var color: Color = RuntimeBar.status_color(status)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	var booked_label := UITheme.label("%d minutes %s" % [int(timing["booked"]), "on air" if target_show.is_completed else "booked"], "H3")
	booked_label.add_theme_color_override("font_color", color)
	top_row.add_child(booked_label)
	var range_label := UITheme.label("A %s should fill %d-%d minutes." % [target_show.show_type, int(timing["min"]), int(timing["max"])], "Dim")
	range_label.size_flags_vertical = Control.SIZE_SHRINK_END
	top_row.add_child(range_label)
	body.add_child(top_row)

	var bar := RuntimeBar.new()
	bar.set_timing(timing)
	body.add_child(bar)

	var advice: String = ""
	if target_show.is_completed and not target_show.runtime_report.is_empty():
		advice = String(target_show.runtime_report["note"])
	else:
		# (The cost is Shows.get_timing_penalty's - exactly what running it like this would charge.)
		var consequences: String = String(Shows.get_timing_penalty(target_show, timing)["consequences"])
		match status:
			"good":
				advice = "Right in the range."
			"light":
				advice = "A little light - add about %d minutes. As booked: %s." % [int(timing["min"]) - int(timing["booked"]), consequences]
			"short":
				advice = "DEAD AIR: %d minutes short of the range. As booked: %s." % [int(timing["min"]) - int(timing["booked"]), consequences]
			"over":
				advice = "%d minutes over the slot. As booked: %s." % [int(timing["booked"]) - int(timing["max"]), consequences]
	var advice_label := UITheme.label(advice, "Small")
	# Out of range and not yet run: the warning is in the status colour, not dim, so it can't be missed.
	advice_label.add_theme_color_override("font_color", color if (status != "good" and not target_show.is_completed) else UITheme.TEXT_DIM)
	advice_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	advice_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(advice_label)
	return card


func _remove_segment(target_show: Show, segment: Dictionary) -> void:
	target_show.segments.erase(segment)
	_build_profile()


## Edits a booked segment (or a post-match angle) in place: it keeps its position on the card.
func _open_edit_segment_popup(target_show: Show, segment: Dictionary) -> void:
	if Angles.is_angle(segment):
		var angle_popup := PostMatchPopup.new()
		add_child(angle_popup)
		angle_popup.added.connect(_build_profile)
		angle_popup.open(target_show, int(segment["after_match"]), segment)
		return
	# (Phase 91) The full-page Segment Builder; the edited segment comes back through _take_built_segment.
	UIManager.open_segment_builder(target_show, segment)


func _open_add_segment_popup(target_show: Show) -> void:
	UIManager.open_segment_builder(target_show)


## (Phase 91) Back from the Segment Builder with a segment: it goes on the card as the old popup put it - in place of the one it edits, or
## at the end (and into the card slot it was opened from).
func _take_built_segment() -> void:
	var target_show: Show = GameState.selected_event
	if target_show == null:
		return
	var result: Dictionary = UIManager.take_segment_builder_result(target_show)
	if result.is_empty():
		return
	var segment: Dictionary = result["segment"]
	var existing: Dictionary = result.get("existing", {})
	SegmentPopup.commit_segment(target_show, segment, existing)
	var slot: Dictionary = result.get("slot", {})
	if existing.is_empty() and not slot.is_empty():
		CardFlow.fill_slot(target_show, slot, segment)
	_build_profile()


## The show report (see ShowReport): how the night went in words, the crowd's reaction from match to match, how its energy held up, the MVP and standout performers.
func _build_report_card(target_show: Show) -> Control:
	var report: Dictionary = target_show.report
	var card: PanelContainer = UITheme.titled_card("Show Report")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 14)

	# (Phase 79) After a PPV, a flagship or a big TV night the press wants a word: an optional media scrum (PressConferenceModal), and
	# once it's held, what came of it.
	var scrum_box: Control = _build_scrum_box(target_show)
	if scrum_box != null:
		body.add_child(scrum_box)

	# Headline: the crowd, and who carried the show.
	var crowd: Dictionary = report.get("crowd", {})
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 24)
	if not crowd.is_empty():
		var word: String = String(crowd["word"])
		var word_color: Color = UITheme.tier_color(clampi(int(round(float(crowd["average"]))) - 1, 0, 4))
		var tile_holder := HBoxContainer.new()
		tile_holder.add_theme_constant_override("separation", 28)
		tile_holder.add_child(UITheme.stat_tile("Crowd", word, word_color))
		tile_holder.add_child(UITheme.stat_tile("Average", "%.2f" % float(crowd["average"]), UITheme.TEXT))
		tile_holder.add_child(UITheme.stat_tile("Peak", "%.2f" % float(crowd["peak"]), UITheme.GREEN))
		tile_holder.add_child(UITheme.stat_tile("Low", "%.2f" % float(crowd["low"]), UITheme.ORANGE))
		top_row.add_child(tile_holder)
	var mvp: Dictionary = report.get("mvp", {})
	if not mvp.is_empty():
		var mvp_box := VBoxContainer.new()
		mvp_box.add_theme_constant_override("separation", 4)
		mvp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mvp_badge: PanelContainer = UITheme.badge("Show MVP", UITheme.GOLD)
		mvp_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		mvp_box.add_child(mvp_badge)
		mvp_box.add_child(UITheme.label(String(mvp["name"]), "H2"))
		var why := UITheme.label(String(mvp["why"]), "Small")
		why.autowrap_mode = TextServer.AUTOWRAP_WORD
		why.custom_minimum_size = Vector2(420, 0)
		mvp_box.add_child(why)
		top_row.add_child(mvp_box)
	body.add_child(top_row)

	# (2026-10-11) A show more than Shows.REPORT_DETAIL_DAYS old has been condensed: no curve or write-up to show.
	if bool(report.get("archived", false)):
		var archived_note := UITheme.label("This show is more than %d days old: its crowd curve and full write-up have been archived to keep save files small. The results, ratings and MVP are kept." % Shows.REPORT_DETAIL_DAYS, "Dim")
		archived_note.autowrap_mode = TextServer.AUTOWRAP_WORD
		archived_note.custom_minimum_size = Vector2(700, 0)
		body.add_child(archived_note)
	else:
		# The crowd across the night.
		body.add_child(UITheme.caption("Crowd engagement, match by match"))
		var curve := CrowdCurve.new()
		curve.custom_minimum_size = Vector2(0, 220)
		curve.set_data(report.get("curve", []))
		body.add_child(curve)

	# How it went, in words.
	if report.has("narrative"):
		body.add_child(UITheme.caption("How the night went"))
	for line in report.get("narrative", []):
		var sentence := UITheme.label(String(line))
		sentence.autowrap_mode = TextServer.AUTOWRAP_WORD
		sentence.custom_minimum_size = Vector2(700, 0)
		body.add_child(sentence)

	var pacing_notes: Array = report.get("pacing", [])
	if not pacing_notes.is_empty():
		body.add_child(UITheme.caption("Pacing"))
		for note in pacing_notes:
			var pacing_label := UITheme.label(String(note), "Small")
			pacing_label.autowrap_mode = TextServer.AUTOWRAP_WORD
			pacing_label.custom_minimum_size = Vector2(700, 0)
			pacing_label.add_theme_color_override("font_color", UITheme.ORANGE if String(note).contains("worn out") else UITheme.TEXT_DIM)
			body.add_child(pacing_label)

	var standouts: Array = report.get("standouts", [])
	if not standouts.is_empty():
		body.add_child(UITheme.caption("Standout performers"))
		for entry in standouts:
			var standout := UITheme.label("%s  -  %s" % [entry["name"], entry["why"]], "Small")
			standout.autowrap_mode = TextServer.AUTOWRAP_WORD
			standout.custom_minimum_size = Vector2(700, 0)
			body.add_child(standout)
	var lowlight: Dictionary = report.get("lowlight", {})
	if not lowlight.is_empty():
		var low_label := UITheme.label("Lowlight: %s (%s)." % [lowlight["desc"], MatchEngine.format_star_rating(float(lowlight["overall"]))], "Small")
		low_label.add_theme_color_override("font_color", UITheme.RED)
		low_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		low_label.custom_minimum_size = Vector2(700, 0)
		body.add_child(low_label)

	# Phase 54: the full order of every crowd, timed-entry or elimination match on the card, one fold-out each.
	var order_caption_added: bool = false
	for match_data in target_show.matches:
		var order_toggle: Control = _build_elimination_toggle(match_data, true)
		if order_toggle == null:
			continue
		if not order_caption_added:
			body.add_child(UITheme.caption("Entrances and eliminations"))
			order_caption_added = true
		body.add_child(order_toggle)
	return card


## (Phase 79) The Show Report's media scrum strip: a "Hold Post-Show Media Scrum" button while the press is waiting (Media.check_can_hold_scrum),
## the fallout once it has been held, or null when there's no scrum for this show.
func _build_scrum_box(target_show: Show) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	if target_show.report.has("scrum"):
		var scrum: Dictionary = target_show.report["scrum"]
		box.add_child(UITheme.caption("Media scrum"))
		for line in scrum.get("summary", []):
			var note := UITheme.label(String(line), "Small")
			note.autowrap_mode = TextServer.AUTOWRAP_WORD
			note.custom_minimum_size = Vector2(700, 0)
			box.add_child(note)
		for bite in scrum.get("answers", []):
			if bool(bite["memorable"]):
				var quote := UITheme.label("\"%s\"  -  to %s" % [bite["quote"], bite["outlet"]], "Small")
				quote.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
				quote.autowrap_mode = TextServer.AUTOWRAP_WORD
				quote.custom_minimum_size = Vector2(700, 0)
				box.add_child(quote)
		return box
	if Media.check_can_hold_scrum(target_show) != "":
		return null
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var button := Button.new()
	button.text = "Hold Post-Show Media Scrum"
	UITheme.make_primary(button)
	button.pressed.connect(_on_scrum_pressed.bind(target_show))
	row.add_child(button)
	var hint := UITheme.label("Ringside Report, The Mat Insider and Backstage Whispers want a word. Optional - what you say moves the fans, the locker room and maybe a rival.", "Small")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(hint)
	box.add_child(row)
	return box


func _on_scrum_pressed(target_show: Show) -> void:
	var modal := PressConferenceModal.new()
	add_child(modal)
	modal.open(target_show)
	# (Connected after open, so the modal's own close handler - Media.finish_scrum - runs before the page is rebuilt.)
	modal.closed.connect(_build_profile)


## A fold-out of a run match's entrance / elimination order (see _build_elimination_view): a link that shows and hides it. Null for a match with
## no order kept (not run, called off, or nobody entered in turn or went out). `with_title` puts the match's description in the link (the report).
func _build_elimination_toggle(match_data: Dictionary, with_title: bool = false) -> Control:
	var eliminations: Array = match_data.get("eliminations", [])
	var entrances: Array = match_data.get("entrances", [])
	var result: String = String(match_data.get("result", ""))
	if (eliminations.is_empty() and entrances.is_empty()) or result == "" or result.begins_with("Match cancelled"):
		return null
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var what: String = ("elimination order (%d out)" % eliminations.size()) if not eliminations.is_empty() else ("entrance order (%d in)" % entrances.size())
	var prefix: String = (MatchTypes.describe_match(match_data) + " - ") if with_title else ""
	var link := LinkButton.new()
	link.text = "%sShow the %s" % [prefix, what]
	link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	var view: VBoxContainer = _build_elimination_view(match_data)
	view.visible = false
	link.pressed.connect(func():
		view.visible = not view.visible
		link.text = "%s%s the %s" % [prefix, "Hide" if view.visible else "Show", what]
	)
	box.add_child(link)
	box.add_child(view)
	return box


## The order itself: the entry interval, then one line per elimination ("3. X (#7) - out by Y at 14:22, lasted 6:10"), then the winner and who threw
## out the most. A match nobody is eliminated from (War Games) lists its entrances instead.
func _build_elimination_view(match_data: Dictionary) -> VBoxContainer:
	var view := VBoxContainer.new()
	view.add_theme_constant_override("separation", 2)
	var eliminations: Array = match_data.get("eliminations", [])
	var entrances: Array = match_data.get("entrances", [])
	var entered: Dictionary = {}
	for entrance in entrances:
		entered[String(entrance["name"])] = entrance
	var interval: int = int(match_data.get("entry_interval", 0))
	if interval > 0:
		view.add_child(_elimination_line("A new entrant every %s." % MatchEngine.format_clock(interval), UITheme.TEXT_DIM))
	var milestones: Dictionary = match_data.get("milestones", {})
	if eliminations.is_empty():
		for entrance in entrances:
			view.add_child(_elimination_line("#%d  %s  (in at %s)" % [int(entrance["number"]), Personas.display(String(entrance["name"])), MatchEngine.format_clock(int(entrance.get("seconds", 0)))], UITheme.TEXT))
		if milestones.has("iron_man"):
			view.add_child(_elimination_line("Iron Man: %s (%s in the match)" % [Personas.display(String(milestones["iron_man"])), MatchEngine.format_clock(int(milestones["iron_man_seconds"]))], UITheme.TEAL))
		return view
	var tally: Dictionary = {}
	for elimination in eliminations:
		var out_name: String = String(elimination["name"])
		var by_name: String = String(elimination.get("eliminated_by", elimination.get("by", "")))
		if by_name != "":
			tally[by_name] = int(tally.get(by_name, 0)) + 1
		var has_clock: bool = elimination.has("seconds")
		var at: int = int(elimination.get("seconds", int(elimination.get("minute", 0)) * 60))
		var number_text: String = ""
		var lasted_text: String = ""
		if entered.has(out_name):
			number_text = " (#%d)" % int(entered[out_name]["number"])
			lasted_text = ", lasted %s" % MatchEngine.format_clock(maxi(at - int(entered[out_name].get("seconds", 0)), 0))
		view.add_child(_elimination_line("%d. %s%s - out by %s %s%s" % [
			int(elimination.get("order", 0)), Personas.display(out_name), number_text, Personas.display(by_name) if by_name != "" else "the rules",
			("at " + MatchEngine.format_clock(at)) if has_clock else ("in minute %d" % int(elimination.get("minute", 0))), lasted_text], UITheme.TEXT))
	# The last one(s) standing.
	var winner_side: int = int(match_data["winner_side"])
	if winner_side >= 0 and winner_side < match_data["sides"].size():
		var winning: Array = match_data["sides"][winner_side]
		var winner_text: String = MatchTypes.describe_side(winning)
		if winning.size() == 1:
			var winner_name: String = String(winning[0])
			if entered.has(winner_name):
				winner_text += " (#%d, in at %s)" % [int(entered[winner_name]["number"]), MatchEngine.format_clock(int(entered[winner_name].get("seconds", 0)))]
			if int(tally.get(winner_name, 0)) > 0:
				winner_text += " - %s" % UITheme.plural(int(tally[winner_name]), "elimination")
		view.add_child(_elimination_line("Winner: %s" % winner_text, UITheme.GOLD))
	if milestones.has("iron_man"):
		view.add_child(_elimination_line("Iron Man: %s (%s in the match)" % [Personas.display(String(milestones["iron_man"])), MatchEngine.format_clock(int(milestones["iron_man_seconds"]))], UITheme.TEAL))
	# (A match run before phase 57 has no milestones: work the leader out from the order.)
	var best: String = String(milestones.get("most_eliminations", ""))
	if best == "":
		for by_name in tally:
			if best == "" or int(tally[by_name]) > int(tally[best]):
				best = String(by_name)
	if best != "" and int(tally.get(best, 0)) >= 2:
		view.add_child(_elimination_line("Most eliminations: %s (%d)" % [Personas.display(best), int(tally[best])], UITheme.TEXT_DIM))
	# The booked elimination goals (phase 57), and whether each was met.
	var goals: Dictionary = MatchTypes.get_target_eliminations(match_data)
	for goal_name in goals:
		var got: int = int(tally.get(goal_name, 0))
		view.add_child(_elimination_line("Booked goal: %s - %d of %d" % [Personas.display(String(goal_name)), got, int(goals[goal_name])], UITheme.GREEN if got >= int(goals[goal_name]) else UITheme.ORANGE))
	return view


func _elimination_line(text: String, color: Color) -> Label:
	var line := UITheme.label(text, "Small")
	line.add_theme_color_override("font_color", color)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD
	line.custom_minimum_size = Vector2(560, 0)
	return line


## What the show earned and cost: attendance, income, costs and profit, with
## the itemised lines under them. Only shown once the show has been run.
func _build_finance_card(target_show: Show) -> Control:
	var report: Dictionary = target_show.finance_report
	var card: PanelContainer = UITheme.titled_card("Show Finances")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 16)

	var profit: int = int(report["profit"])
	var fill_percent: int = int(round(100.0 * int(report["attendance"]) / maxf(int(report["capacity"]), 1.0)))
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 60)
	tiles.add_child(UITheme.stat_tile(
		"Attendance (%d%% full)" % fill_percent, UITheme.number(int(report["attendance"]))
	))
	if report.has("saturation") and report["saturation"] != "Healthy":
		tiles.add_child(UITheme.stat_tile("%s market" % report["region"], String(report["saturation"]), Market.get_level_color(String(report["saturation"]))))
	tiles.add_child(UITheme.stat_tile("Income", UITheme.money(int(report["income"])), UITheme.GREEN))
	tiles.add_child(UITheme.stat_tile("Costs", UITheme.money(int(report["expenses"])), UITheme.ORANGE))
	tiles.add_child(UITheme.stat_tile("Profit", UITheme.money(profit), UITheme.GREEN if profit >= 0 else UITheme.RED))
	body.add_child(tiles)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 80)
	var income_column := VBoxContainer.new()
	income_column.add_theme_constant_override("separation", 4)
	income_column.add_child(UITheme.caption("Income"))
	income_column.add_child(UITheme.kv("Tickets (%s)" % report.get("ticket_tier", Finances.DEFAULT_TICKET_TIER), UITheme.money(int(report["gate"]))))
	income_column.add_child(UITheme.kv("Merchandise", UITheme.money(int(report["merch"]))))
	if int(report["tv"]) > 0:
		income_column.add_child(UITheme.kv("TV rights", UITheme.money(int(report["tv"]))))
	if int(report.get("web", 0)) > 0:
		income_column.add_child(UITheme.kv("Streaming", UITheme.money(int(report["web"]))))
	if int(report["ppv"]) > 0:
		income_column.add_child(UITheme.kv("PPV buys", UITheme.money(int(report["ppv"]))))
	columns.add_child(income_column)

	var cost_column := VBoxContainer.new()
	cost_column.add_theme_constant_override("separation", 4)
	cost_column.add_child(UITheme.caption("Costs"))
	cost_column.add_child(UITheme.kv("Wrestler wages", UITheme.money(int(report["wages"]))))
	cost_column.add_child(UITheme.kv("Venue (%s)" % report.get("venue_name", Market.DEFAULT_VENUE), UITheme.money(int(report["venue"]))))
	cost_column.add_child(UITheme.kv("Production", UITheme.money(int(report["production"]))))
	if int(report.get("travel", 0)) > 0:
		cost_column.add_child(UITheme.kv("Travel to %s" % report["region"], UITheme.money(int(report["travel"]))))
	if int(report["medical"]) > 0:
		cost_column.add_child(UITheme.kv("Medical", UITheme.money(int(report["medical"]))))
	if int(report.get("royalties", 0)) > 0:
		cost_column.add_child(UITheme.kv("Merch cuts", UITheme.money(int(report["royalties"]))))
	columns.add_child(cost_column)
	body.add_child(columns)
	return card


## Removes a not-yet-run match from the card. Matches that already have a
## result can't be removed - they're history at that point.
func _remove_match(target_show: Show, match_data: Dictionary) -> void:
	# Taking a booked cash-in off the card hands the briefcase back.
	if String(match_data["result"]) == "":
		_restore_briefcase(match_data)
	var index: int = target_show.matches.find(match_data)
	target_show.matches.erase(match_data)
	# The angles that were to follow it go too, and later matches' angles move up a place.
	if index >= 0:
		Angles.on_match_removed(target_show, index)
	_build_profile()


## (Phase 72) The worker picker for an emergency substitute in a booked match: fit roster wrestlers not already in it (a guest from another
## brand is badged - Brands.check_card still has the last word), opened against the one being replaced.
func _open_match_substitute_picker(target_show: Show, match_data: Dictionary, old_name: String) -> void:
	var in_match: Array[String] = MatchTypes.get_participants(match_data)
	var candidates: Array[Wrestler] = []
	for w in GameState.roster:
		if not in_match.has(w.wrestler_name) and MatchTypes.get_ringside_problem(w) == "":
			candidates.append(w)
	if candidates.is_empty():
		UIManager.show_toast("Nobody on the roster is fit to step in.", true)
		return
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.guest_show = target_show
	picker.worker_chosen.connect(_on_match_substitute_chosen.bind(target_show, match_data, old_name))
	picker.open(candidates, null, "Substitute for %s" % Personas.display(old_name), GameState.find_wrestler_anywhere(old_name))


func _on_match_substitute_chosen(w: Wrestler, target_show: Show, match_data: Dictionary, old_name: String) -> void:
	if w == null:
		return
	var problem: String = MatchTypes.substitute_in_match(match_data, old_name, w.wrestler_name, target_show)
	if problem != "":
		UIManager.show_toast(problem, true)
		return
	UIManager.show_toast("%s steps in for %s." % [w.get_display_name(), Personas.display(old_name)])
	_build_profile()


## A segment's Substitute button: the picker, limited to who could step in (Storylines.get_segment_substitutes).
func _open_segment_substitute_picker(target_show: Show, segment: Dictionary, old_name: String) -> void:
	var candidates: Array[Wrestler] = Storylines.get_segment_substitutes(target_show, segment)
	if candidates.is_empty():
		UIManager.show_toast("Nobody is free to step in.", true)
		return
	var picker := WorkerPickerModal.new()
	add_child(picker)
	picker.guest_show = target_show
	picker.worker_chosen.connect(func(w: Wrestler):
		if w == null:
			return
		var problem: String = Storylines.substitute_in_segment(target_show, segment, old_name, w.wrestler_name)
		if problem != "":
			UIManager.show_toast(problem, true)
			return
		UIManager.show_toast("%s steps in for %s." % [w.get_display_name(), Personas.display(old_name)])
		_build_profile()
	)
	picker.open(candidates, null, "Substitute for %s" % Personas.display(old_name), GameState.find_wrestler_anywhere(old_name))


func _toggle_dark(target_show: Show, match_data: Dictionary) -> void:
	var problem: String = CardFlow.set_dark(target_show, match_data, not CardFlow.is_dark(match_data))
	if problem != "":
		UIManager.show_toast(problem, true)
	_build_profile()


## (Phase 80) Books, edits or removes what happens before the bell of a match (PreMatchPopup emits {} for a removal).
func _open_pre_match_popup(target_show: Show, match_index: int) -> void:
	var popup := PreMatchPopup.new()
	add_child(popup)
	popup.added.connect(_on_pre_match_added.bind(target_show, match_index))
	popup.open(target_show, match_index)


func _on_pre_match_added(pre_match: Dictionary, target_show: Show, match_index: int) -> void:
	if match_index < 0 or match_index >= target_show.matches.size():
		return
	if pre_match.is_empty():
		target_show.matches[match_index].erase("pre_match")
	else:
		target_show.matches[match_index]["pre_match"] = pre_match
	_build_profile()


func _open_post_match_popup(target_show: Show, match_index: int) -> void:
	var popup := PostMatchPopup.new()
	add_child(popup)
	popup.added.connect(_build_profile)
	popup.open(target_show, match_index)


func _build_actions(target_show: Show) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)

	if not target_show.is_completed and not target_show.is_cancelled:
		var is_show_day: bool = GameState.get_total_days_elapsed() >= target_show.scheduled_total_days

		if not is_show_day:
			var wait_label := UITheme.label(
				"This show hasn't happened yet - scheduled for %s. Advance the calendar to run it." % target_show.get_scheduled_display(),
				"Dim"
			)
			column.add_child(wait_label)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)

		var run_button := Button.new()
		run_button.text = "Run Show"
		UITheme.make_primary(run_button)
		run_button.disabled = (target_show.matches.is_empty() and target_show.segments.is_empty()) or not is_show_day
		run_button.pressed.connect(_on_run_pressed.bind(target_show))
		row.add_child(run_button)

		# (Phase 76) A TV episode in the coming week can be taped now and aired on its date (Shows.check_can_tape).
		if not is_show_day and target_show.show_type == "TV Show":
			var tape_button := Button.new()
			tape_button.text = "Tape Episode Now"
			var tape_problem: String = Shows.check_can_tape(target_show)
			tape_button.disabled = tape_problem != ""
			tape_button.tooltip_text = tape_problem if tape_problem != "" else "Run it today and air it on %s. The TV fee and rating come when it airs - and the results may leak first (%d%% chance now)." % [target_show.get_scheduled_display(), int(round(Shows.get_spoiler_chance() * 100.0))]
			tape_button.pressed.connect(_on_tape_pressed.bind(target_show))
			row.add_child(tape_button)

		# An empty card: the show's booker (its series' own, else the Head Booker) can fill it in one go - the same booking as the
		# Delegation tab's Booking job, with their judgement, whether or not that job is handed over. Everything can be changed after.
		if target_show.matches.is_empty() and target_show.segments.is_empty():
			var booker: StaffMember = Staff.get_show_booker(target_show)
			var book_button := Button.new()
			book_button.text = "Have %s Book It" % booker.staff_name if booker != null else "Have Your Booker Book It"
			book_button.disabled = booker == null
			book_button.tooltip_text = "Hire a Head Booker to have the card booked for you." if booker == null \
				else "%s books the whole card - storyline beats, title defences, the matches around them and the winners - as well as their ability allows. You can change anything afterwards." % booker.staff_name
			book_button.pressed.connect(_on_book_for_me_pressed.bind(target_show, booker))
			row.add_child(book_button)

		var cancel_show_button := Button.new()
		cancel_show_button.text = "Cancel Show"
		UITheme.make_danger(cancel_show_button)
		cancel_show_button.pressed.connect(_confirm_cancel_show.bind(target_show))
		row.add_child(cancel_show_button)

		column.add_child(row)

	return column


## "Have ... Book It": `booker` books the empty card (Delegation.book_show), and the page is rebuilt to show it.
func _on_book_for_me_pressed(target_show: Show, booker: StaffMember) -> void:
	if Delegation.book_show(target_show, booker) > 0:
		UIManager.show_toast("%s booked %s: %s and %s." % [booker.staff_name, target_show.show_name, UITheme.plural(target_show.matches.size(), "match"), UITheme.plural(target_show.segments.size(), "segment")])
	else:
		UIManager.show_toast("%s couldn't put a card together - there aren't enough wrestlers fit and free to work." % booker.staff_name, true)
	_build_profile()
	# (A show the staff run no longer holds the sim button at "Go to Show" once it has a card.)
	UIManager.request_topbar_refresh()


## Opens the match builder (pick a match type and stipulation, fill in the
## sides, choose the winner and an optional title).
## Edits a booked match in place (Save Changes replaces it, keeping its position on the card; its post-match angle is worked out again from the new line-up).
## (Phase 88) Both open the full-page Match Builder (UIManager.open_match_builder); the finished match comes back through
## _take_built_match when this screen reopens.
func _open_edit_match_popup(target_show: Show, match_data: Dictionary) -> void:
	UIManager.open_match_builder(target_show, match_data)


func _open_add_match_popup(target_show: Show) -> void:
	_pending_slot = {}
	UIManager.open_match_builder(target_show)


## (Phase 88) Back from the Match Builder with a match: it goes on the card exactly as the old popup's `built` signal put it (the slot it
## fills, or in place of the match it edits - and a title match with no champion in it still asks to vacate first).
func _take_built_match() -> void:
	var target_show: Show = GameState.selected_event
	if target_show == null:
		return
	var result: Dictionary = UIManager.take_match_builder_result(target_show)
	if result.is_empty():
		return
	var existing: Dictionary = result.get("existing", {})
	_pending_slot = result.get("slot", {}) if existing.is_empty() else {}
	_on_match_built(result["match"], target_show, existing)


## A match has been built. A title match where NO champion is in the match
## can't just go ahead - the title has to be vacated first - so ask.
func _on_match_built(match_data: Dictionary, target_show: Show, replacing: Dictionary = {}, risk_confirmed: bool = false) -> void:
	# (Phase 97) Settings' "Confirm when booking injured / compromised workers": an injured worker, or a medical warning from the Match
	# Builder's own check (Medical.describe_match_risks - a worn zone the match lands on, or someone badly worn out).
	if not risk_confirmed and bool(Settings.get_value("confirm_injured_booking")):
		var risks: Array[String] = []
		var names: Array[String] = MatchTypes.get_participants(match_data)
		for wrestler_name in names:
			var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
			if w != null and w.is_injured:
				risks.append("%s is injured." % wrestler_name)
		risks.append_array(Medical.describe_match_risks(names, String(match_data.get("stipulation", "")), String(match_data.get("directive", ""))))
		if not risks.is_empty():
			_confirm_then("Book a compromised worker?", risks, "Book It Anyway", func(): _on_match_built(match_data, target_show, replacing, true))
			return
	if match_data["is_title_match"]:
		var title: Title = _find_title_by_name(match_data["title_name"])
		if title != null and not title.is_vacant:
			var champion_in_match: bool = false
			for holder in title.holder_names:
				if MatchTypes.get_participants(match_data).has(holder):
					champion_in_match = true
			if not champion_in_match:
				_confirm_vacate_and_add_match(target_show, title, match_data, replacing)
				return
	_commit_match(target_show, match_data, replacing)


## Adds a built match to the card - or, when it is an edit (`replacing` is the old match), swaps it in at the same place and re-checks the angle that follows it.
func _commit_match(target_show: Show, match_data: Dictionary, replacing: Dictionary = {}) -> void:
	var index: int = target_show.matches.find(replacing) if not replacing.is_empty() else -1
	if index >= 0:
		# It keeps its place on the running order.
		if replacing.has("order"):
			match_data["order"] = replacing["order"]
		# (Phase 80) ...and keeps what happens before the bell, if it still fits the new line-up.
		if replacing.has("pre_match") and not match_data.has("pre_match"):
			if PreMatch.check(match_data, replacing["pre_match"]) == "":
				match_data["pre_match"] = replacing["pre_match"]
			else:
				UIManager.show_toast("The pre-match %s no longer fits and was taken off." % String(replacing["pre_match"]["kind"]).to_lower(), true)
		target_show.matches[index] = match_data
		var dropped: Array[String] = Angles.on_match_edited(target_show, index)
		if not dropped.is_empty():
			UIManager.show_toast("The post-match %s no longer fits and was taken off." % dropped[0].to_lower(), true)
	else:
		var before: String = Tournaments.check_card_order(target_show)
		if not _pending_slot.is_empty():
			CardFlow.fill_slot(target_show, _pending_slot, match_data)
			_pending_slot = {}
		else:
			CardFlow.place_at_end(target_show, match_data)
		target_show.matches.append(match_data)
		# (Phase 68) A one-night tournament bout dropped into a slot before the bout that decides it goes to the end of the card instead.
		var after: String = Tournaments.check_card_order(target_show)
		if after != "" and after != before and Tournaments.is_unresolved(match_data):
			CardFlow.place_at_end(target_show, match_data)
			UIManager.show_toast("%s bout goes after the bouts that decide its line-up: it has been put at the end of the card." % Tournaments.describe_match_context(match_data))
	_build_profile()


## Shown when the user tries to schedule a title match where none of the
## champions is in it. Explains the consequence (differs depending on whether
## the champion is unavailable through injury/departure, or just being bypassed)
## and, if confirmed, vacates the title then adds the match to the card as a
## vacant-title match.
func _confirm_vacate_and_add_match(target_show: Show, title: Title, match_data: Dictionary, replacing: Dictionary = {}) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.custom_minimum_size = Vector2(420, 0)
	popup.add_child(vbox)

	var reason: String = "unavailable" if title.has_unavailable_holder() else "arbitrary"

	var message := Label.new()
	message.custom_minimum_size = Vector2(400, 0)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if reason == "unavailable":
		message.text = (
			"None of the %s's champions (%s) is in this match, and they are injured or no longer on the roster. "
			+ "Vacate the title and let this match crown new champions? This costs the title a small amount of prestige."
		) % [title.title_name, title.get_holder_display()]
	else:
		message.text = (
			"None of the %s's champions (%s) is in this match, and they are available and not injured. "
			+ "Vacating anyway will cost the title significant prestige, and hurt their popularity and momentum for being bypassed."
		) % [title.title_name, title.get_holder_display()]
	vbox.add_child(message)

	var button_column := VBoxContainer.new()
	button_column.add_theme_constant_override("separation", 6)

	var confirm_button := Button.new()
	confirm_button.text = "Vacate & Schedule"
	UITheme.make_primary(confirm_button)
	confirm_button.pressed.connect(func():
		title.vacate(reason)
		_commit_match(target_show, match_data, replacing)
		popup.hide()
		popup.queue_free()
	)
	button_column.add_child(confirm_button)

	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(func():
		popup.hide()
		popup.queue_free()
	)
	button_column.add_child(cancel_button)

	vbox.add_child(button_column)

	# reset_size()/popup_centered() weren't computing correct sizes here -
	# instead, wait one frame for the layout to actually settle, then size
	# the popup window to match the content's real computed height.
	await get_tree().process_frame
	popup.size = Vector2(460, int(vbox.size.y) + 40)
	popup.popup_centered(popup.size)


## Backstage concerns: who would object to this card if the show ran now (see simulation/resistance.gd). It is a forecast - you are
## asked how to handle each one when you press Run Show.
func _build_concerns_card(concerns: Array[Dictionary]) -> Control:
	var card: PanelContainer = UITheme.titled_card("Backstage Concerns")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	for objection in concerns:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var text := UITheme.label(Resistance.describe(objection))
		text.add_theme_color_override("font_color", UITheme.ORANGE)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		if bool(objection["clause"]):
			row.add_child(UITheme.badge("Creative control", UITheme.ORANGE))
		var objector: Wrestler = GameState.get_wrestler_by_name(String(objection["wrestler"]))
		if objector != null and Resistance.get_attitude(objector) == Resistance.SELFISH:
			row.add_child(UITheme.badge(Resistance.SELFISH, UITheme.RED))
		body.add_child(row)
	var note := UITheme.label("Change the finish, remove the match, or be ready to answer them when you run the show: you can change the finish, promise them something, force it (they may walk out) or scrap the match.", "Small")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(700, 0)
	body.add_child(note)
	return card


## A retired legend as a special guest (see Legends): who, in what role (and, for an endorsement, whose hand they raise), what they cost and what they bring.
func _build_guest_card(target_show: Show) -> Control:
	var card: PanelContainer = UITheme.titled_card("Special Guest")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 8)
	var guest: Wrestler = Legends.get_guest(target_show)
	if guest != null:
		var role: String = String(target_show.legend_guest["role"])
		var hall: String = " (Hall of Famer)" if HallOfFame.is_member(guest) else ""
		var line: String = "%s%s: %s" % [guest.wrestler_name, hall, role.to_lower()]
		if String(target_show.legend_guest["target"]) != "":
			line += " - %s" % target_show.legend_guest["target"]
		body.add_child(UITheme.label(line, "H3"))
		var effects := UITheme.label("%s  Fee %s. Crowd +%.2f stars on every match." % [Legends.ROLES[role]["blurb"], UITheme.money(Legends.get_fee(guest)), Legends.get_crowd_bonus(target_show)], "Small")
		effects.autowrap_mode = TextServer.AUTOWRAP_WORD
		effects.custom_minimum_size = Vector2(700, 0)
		body.add_child(effects)
		if not target_show.is_completed and not target_show.is_cancelled:
			var remove := Button.new()
			remove.text = "Cancel the appearance"
			remove.pressed.connect(func():
				Legends.remove(target_show)
				_build_profile()
			)
			body.add_child(remove)
		return card
	var legends: Array[Wrestler] = Legends.get_legends().slice(0, 30)
	if legends.is_empty():
		body.add_child(UITheme.label("No retired legends yet. Wrestlers who retire (and the names from the wrestling history) become guests you can book.", "Dim"))
		return card
	var hint := UITheme.label("Book a retired legend for the night: they draw a bigger crowd and every match gets a lift. A Hall of Famer is a bigger name. They are paid when the show is run.", "Dim")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.custom_minimum_size = Vector2(700, 0)
	body.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var legend_dd := OptionButton.new()
	legend_dd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for w in legends:
		legend_dd.add_item("%s%s - %s" % [w.wrestler_name, " (Hall of Famer)" if HallOfFame.is_member(w) else "", UITheme.money(Legends.get_fee(w))])
	row.add_child(legend_dd)
	var role_dd := OptionButton.new()
	for role_name in Legends.ROLE_NAMES:
		role_dd.add_item(role_name)
	row.add_child(role_dd)
	var target_dd := OptionButton.new()
	var card_names: Array[String] = Market.get_card_names(target_show)
	for card_name in card_names:
		target_dd.add_item(Personas.display(card_name))
	row.add_child(target_dd)
	body.add_child(row)
	var problem_label := UITheme.label(" ", "Small")
	problem_label.add_theme_color_override("font_color", UITheme.RED)
	problem_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	problem_label.custom_minimum_size = Vector2(700, 0)
	body.add_child(problem_label)
	var book := Button.new()
	book.text = "Book the guest"
	UITheme.make_primary(book)
	body.add_child(book)
	var refresh := func() -> void:
		var role_name: String = Legends.ROLE_NAMES[role_dd.get_selected()]
		target_dd.visible = String(Legends.ROLES[role_name]["needs"]) == "target"
		var target_name: String = card_names[target_dd.get_selected()] if target_dd.get_selected() >= 0 and target_dd.get_selected() < card_names.size() else ""
		var problem: String = Legends.check_can_book(target_show, legends[legend_dd.get_selected()], role_name, target_name)
		problem_label.text = problem if problem != "" else String(Legends.ROLES[role_name]["blurb"])
		problem_label.add_theme_color_override("font_color", UITheme.RED if problem != "" else UITheme.TEXT_DIM)
		book.disabled = problem != ""
	legend_dd.item_selected.connect(func(_i): refresh.call())
	role_dd.item_selected.connect(func(_i): refresh.call())
	target_dd.item_selected.connect(func(_i): refresh.call())
	book.pressed.connect(func():
		var role_name: String = Legends.ROLE_NAMES[role_dd.get_selected()]
		var target_name: String = card_names[target_dd.get_selected()] if target_dd.get_selected() >= 0 and target_dd.get_selected() < card_names.size() else ""
		var problem: String = Legends.book(target_show, legends[legend_dd.get_selected()], role_name, target_name)
		if problem != "":
			problem_label.text = problem
			return
		_build_profile()
		UIManager.request_topbar_refresh()
	)
	refresh.call()
	return card


## Selfless veterans who would have had every right to object to how they are booked but are happy to put someone over.
func _build_willing_card(willing: Array[Dictionary]) -> Control:
	var card: PanelContainer = UITheme.titled_card("Team Players")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 6)
	for entry in willing:
		var line := UITheme.label("%s is happy to %s %s." % [
			entry["wrestler"], "drop the %s to" % entry["title"] if entry["kind"] == "title_loss" else "lose to", MatchTypes.join_names(entry["opponents"])], "Small")
		line.add_theme_color_override("font_color", UITheme.GREEN)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.custom_minimum_size = Vector2(700, 0)
		body.add_child(line)
	var note := UITheme.label("Selfless veterans put over rising stars and take storyline losses without a fuss - and are thanked for it.", "Dim")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(700, 0)
	body.add_child(note)
	return card


## (Phase 76) Tape Episode Now: run like any show (the running time and any objections are confirmed as usual) - `taping` carries through
## to _run_show, which marks it taped (Shows.mark_taped) only once it really runs.
func _on_tape_pressed(target_show: Show) -> void:
	if Shows.check_can_tape(target_show) != "":
		return
	_on_run_pressed(target_show, false, true)


## Run Show was pressed: a card outside its running time is confirmed first (what it will cost - see _confirm_timing); then, if a star
## objects to how they are booked, ask how to handle it.
func _on_run_pressed(target_show: Show, timing_confirmed: bool = false, taping: bool = false, warnings_confirmed: bool = false) -> void:
	if not timing_confirmed and String(Shows.get_timing(target_show)["status"]) != "good":
		_confirm_timing(target_show, taping)
		return
	# (Phase 97) Settings' "Confirm when running a show with card warnings": the warnings, then run or go back.
	if not warnings_confirmed and bool(Settings.get_value("confirm_card_warnings")):
		var warning_lines: Array[String] = []
		for warning in CardFlow.get_warnings(target_show):
			warning_lines.append(String(warning["text"]))
		if not warning_lines.is_empty():
			_confirm_then("The card still has warnings", warning_lines, "Run It Anyway", func(): _on_run_pressed(target_show, true, taping, true))
			return
	var objections: Array[Dictionary] = Resistance.find_objections(target_show)
	if objections.is_empty():
		_run_show(target_show, taping)
		return
	var popup := ResistancePopup.new()
	add_child(popup)
	popup.finished.connect(func(proceed: bool):
		if proceed:
			_run_show(target_show, taping)
		else:
			_build_profile()
	)
	popup.open(target_show, objections)


## (Phase 97) A small "are you sure?" window: a heading, the reasons as lines, then Go Back (closes) and `go_text` (closes and runs `action`).
func _confirm_then(heading_text: String, lines: Array[String], go_text: String, action: Callable) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.custom_minimum_size = Vector2(560, 0)
	popup.add_child(vbox)
	var heading := UITheme.label(heading_text, "H2")
	heading.add_theme_color_override("font_color", UITheme.ORANGE)
	vbox.add_child(heading)
	for line_text in lines:
		var line := UITheme.label("-  " + line_text)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.custom_minimum_size = Vector2(520, 0)
		vbox.add_child(line)
	vbox.add_child(UITheme.label("(You can switch this check off in Settings - Gameplay & Booking.)", "Small"))
	var back := Button.new()
	back.text = "Go Back"
	UITheme.make_primary(back)
	back.pressed.connect(popup.hide)
	vbox.add_child(back)
	var go := Button.new()
	go.text = go_text
	UITheme.make_danger(go)
	go.pressed.connect(func():
		popup.hide()
		action.call()
	)
	vbox.add_child(go)
	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)


## The card is outside its running time: say what that will cost (Shows.get_timing_penalty) and let the booker go back and fix it, or run it
## anyway.
func _confirm_timing(target_show: Show, taping: bool = false) -> void:
	var penalty: Dictionary = Shows.get_timing_penalty(target_show)
	var status: String = String(penalty["status"])
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.custom_minimum_size = Vector2(560, 0)
	popup.add_child(vbox)
	var heading := UITheme.label({"light": "The card is a little light", "short": "Dead air: the card is too short", "over": "The card runs over its slot"}.get(status, "Running time"), "H1")
	heading.add_theme_color_override("font_color", RuntimeBar.status_color(status))
	vbox.add_child(heading)
	var message := UITheme.label("%s is booked for %d minutes: %s.\n\nIf you run it like this: %s." % [
		target_show.show_name, int(penalty["booked"]), Shows.describe_timing_problem(target_show), String(penalty["consequences"])])
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.custom_minimum_size = Vector2(520, 0)
	vbox.add_child(message)

	var fix_button := Button.new()
	fix_button.text = "Go Back and Fix the Card"
	UITheme.make_primary(fix_button)
	fix_button.pressed.connect(popup.hide)
	vbox.add_child(fix_button)
	var run_button := Button.new()
	run_button.text = "Run It Anyway"
	UITheme.make_danger(run_button)
	run_button.pressed.connect(func():
		popup.hide()
		_on_run_pressed(target_show, true, taping)
	)
	vbox.add_child(run_button)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)


## Runs the show: first the storyline segments, then every match that hasn't
## produced a result yet - simulates via MatchEngine, records the result text,
## feeds storylines and tag teams / stables, and applies title changes for any
## match flagged as a title match.
func _run_show(target_show: Show, taping: bool = false) -> void:
	target_show.match_draft = {}      # (stale once the card is locked in)
	# (Phase 76) A taping: run today, aired (paid for and rated) on the broadcast date.
	if taping:
		Shows.mark_taped(target_show)
	# Everyone works as the persona chosen for this show (switched back at the end).
	Personas.context_show = null
	var persona_undo: Array[Dictionary] = Personas.apply_for_show(target_show)
	# Any free agent with a tryout booked tonight is lent a roster spot for just this show (see Tryouts).
	var tryout_lent: Array[Wrestler] = Tryouts.apply_for_show(target_show)
	# Ratings of the matches that actually take place, for the Boardroom.
	var overalls: Array[float] = []
	var crowds: Array[float] = []
	var light_overalls: Array[float] = []      # squashes and cool-downs (see MatchTypes.DIRECTIVES)
	var light_crowds: Array[float] = []
	var injuries: int = 0
	# Who actually worked (they get paid) and how many weeks of new injuries.
	var participants: Array[Wrestler] = []
	var injury_weeks: int = 0
	# Staging costs of cage / Hell in a Cell / Royal Rumble... matches.
	var extra_production: float = 0.0

	# Tickets are sold in advance: hot storylines and full tag teams / stables on
	# the card lift attendance, judged BEFORE anything on this show changes things.
	var card_names: Array[String] = []
	for match_data in target_show.matches:
		# (Nobody buys a ticket for the pre-show.)
		if match_data["result"] == "" and not CardFlow.is_dark(match_data):
			card_names.append_array(MatchTypes.get_participants(match_data))
	for segment in target_show.segments:
		if segment["result"] == "":
			for segment_name in segment["wrestlers"]:
				card_names.append(segment_name)
	var draw_bonus: float = minf(Storylines.get_draw_bonus(card_names) + Factions.get_draw_bonus(card_names), 0.25) + Legends.get_draw_bonus(target_show)

	# The whole card runs in its running order (see CardFlow): the pre-show's dark matches first, then segments and matches as booked. Segments earn the show a rating
	# too, and their wrestlers are paid if they don't also wrestle.
	var segment_workers: Array[Wrestler] = []
	var dark_workers: Array[Wrestler] = []
	# Who has already worked tonight: a second appearance is a double booking (a talking segment isn't work).
	var worked: Array[String] = []
	# (Phase 68) Who has already fought a tournament bout tonight: back in a later round, the crowd doesn't hold it against them.
	var tournament_workers: Array[String] = []

	# The night, as the show report will tell it (who did what, and how the crowd's energy held up along the card).
	var night: Dictionary = ShowReport.new_run()
	var order: Array[Dictionary] = CardFlow.get_running_order(target_show)
	# The main card's matches are what the crowd's pacing is judged on (the last is the main event); the pre-show's aren't.
	var match_count: int = 0
	for item in order:
		if item["kind"] == "match" and not item["dark"]:
			match_count += 1
	var pace_index: int = 0
	for item in order:
		if item["kind"] == "segment":
			var segment: Dictionary = item["entry"]
			if segment["result"] != "":
				continue
			var physical: bool = not CardFlow.TALKING_SEGMENTS.has(String(segment["kind"]))
			var repeats: Array[String] = []
			for segment_name in segment["wrestlers"]:
				if physical and worked.has(segment_name):
					repeats.append(segment_name)
			var segment_result: Dictionary = Storylines.run_segment(segment)
			if segment_result["ran"]:
				overalls.append(segment_result["stars"])
				crowds.append(segment_result["stars"])
				Pacing.record_segment(night["pacing"], segment, float(segment_result["stars"]))
				# (Phase 67) A group promo's momentum swing goes on the show report.
				for line in String(segment["result"]).split("\n"):
					if line.begins_with("War:"):
						(night["pacing"]["notes"] as Array[String]).append(line)
				for w in segment_result["wrestlers"]:
					segment_workers.append(w)
					if physical:
						if repeats.has(w.wrestler_name):
							w.change_condition(-MatchEngine.DOUBLE_WEAR)
						if not worked.has(w.wrestler_name):
							worked.append(w.wrestler_name)
			continue

		var match_index: int = int(item["index"])
		var match_data: Dictionary = item["entry"]
		if match_data["result"] != "":
			continue
		var is_dark: bool = bool(item["dark"])
		var pace_place: int = pace_index
		if not is_dark:
			pace_index += 1

		# Someone may have been injured (or released) since this match was
		# booked, or by an earlier match on this same card. A crowd match
		# (battle royal...) carries on without them if it still can; anything
		# else is called off and nothing (results, title changes) is applied.
		# A briefcase cash-in faces whoever is champion by now (the title match before it may have changed hands).
		# (Phase 68) A one-night tournament bout booked before its line-up was known has been filled in by the bouts before it tonight (see
		# Tournaments._fill_bookings) - or, if they produced no winner, it is called off. Once whole it is checked again like any new booking.
		var problem: String = ""
		if not Tournaments.resolve_booking(match_data):
			problem = Tournaments.get_unresolved_reason(match_data)
		if problem == "":
			problem = _resolve_cash_in(match_data)
		if problem == "":
			problem = _prepare_match(match_data, target_show)
		if problem == "" and bool(match_data.get("tournament_resolved", false)):
			var invalid: String = MatchTypes.validate(match_data)
			if invalid != "":
				problem = "Match cancelled - %s" % invalid
			# A bout's winner who fills a "Winner of..." side earned their place: they wrestle even if it takes a branded show past its guest
			# limit - but the report says so, rather than it happening silently.
			elif Brands.is_branded(target_show) and not Brands.get_conflicts(target_show).is_empty():
				(night["pacing"]["notes"] as Array[String]).append("%s: the tournament brought guests from other brands onto a %s show beyond the usual limit (%s) - allowed for a tournament bout." % [
					Tournaments.describe_match_context(match_data), target_show.brand, ", ".join(Brands.get_conflicts(target_show))])
		if problem != "":
			match_data["result"] = problem
			_restore_briefcase(match_data)     # (a called-off cash-in hands the briefcase back)
			_run_angles_after(target_show, match_index, match_data, night, overalls, crowds, segment_workers)
			continue

		# Anyone who has already worked tonight is worn down and likelier to be hurt - and the crowd has seen enough of them.
		var repeat_names: Array[String] = []
		for participant_name in MatchTypes.get_participants(match_data):
			if worked.has(participant_name):
				repeat_names.append(participant_name)

		# The pre-show: a dark match builds almost nothing and stays out of the pacing, the ratings and the show report.
		if is_dark:
			var dark_result: Dictionary = MatchEngine.book(match_data, {"dark": true, "double": repeat_names})
			Discipline.check_stiff_work(match_data, dark_result)
			match_data["crowd"] = dark_result["crowd_reaction"]
			match_data["quality"] = dark_result["quality"]
			match_data["rating"] = dark_result["overall"]
			match_data["result"] = dark_result["summary"]
			_record_injuries(match_data, dark_result)
			MatchTypes.apply_briefcase_stakes(match_data)
			_settle_hair(match_data)
			_record_tournament_bout(target_show, match_data)
			if MatchTypes.is_tournament_match(match_data):
				tournament_workers.append_array(MatchTypes.get_participants(match_data))
			injuries += int(dark_result["injured_count"])
			injury_weeks += int(dark_result["injury_weeks"])
			for w in dark_result["participants"]:
				dark_workers.append(w)
				if not worked.has(w.wrestler_name):
					worked.append(w.wrestler_name)
			# The lumberjacks worked the pre-show too (paid, but ringside isn't a match - they can still wrestle later without being double-booked).
			for lumberjack in dark_result.get("lumberjacks", []):
				if not dark_workers.has(lumberjack):
					dark_workers.append(lumberjack)
			continue

		var pacing: Dictionary = Pacing.get_modifier(night["pacing"], pace_place, match_count, match_data)
		# Lights, pyro, video and music make every match a little hotter (see Production).
		# ...and men against women is judged by what the promotion's crowd expects (see Divisions).
		# (A cash-in is the one time the crowd WANTS to see the champion again: no double-booking crowd penalty, just the wear - and the champion
		# goes into it spent, see CASH_IN_FATIGUE.)
		var is_cash_in: bool = String(match_data.get("cash_in", "")) != ""
		var crowd_repeats: Array[String] = repeat_names
		if is_cash_in:
			crowd_repeats = []
		# (Phase 68) Nor in a one-night tournament: the crowd came to see who survives the night, so an earlier round's winner coming back
		# is the point (they still carry the wear of the earlier bout).
		elif MatchTypes.is_tournament_match(match_data):
			crowd_repeats = []
			for repeat_name in repeat_names:
				if not tournament_workers.has(repeat_name):
					crowd_repeats.append(repeat_name)
		var crowd_mod: float = float(pacing["mod"]) + Production.get_crowd_bonus(target_show) + Divisions.get_crowd_modifier(match_data) + Legends.get_crowd_bonus(target_show) + CardFlow.get_double_crowd_penalty(crowd_repeats) + float(match_data.get("hype", 0.0))
		# ...and a named venue whose crowd loves the style being worked (phase 60 - see Market.get_venue_crowd_bonus).
		crowd_mod += Market.get_venue_crowd_bonus(target_show, match_data)
		# ...and the territory's own taste in styles (phase 95 - see Market.get_culture_crowd_bonus).
		crowd_mod += Market.get_culture_crowd_bonus(Market.get_region(target_show), match_data)
		# ...and a retirement match (phase 61 - see Lifecycle.get_retirement_match_bonus).
		crowd_mod += Lifecycle.get_retirement_match_bonus(match_data)
		# ...and the broadcast booth calling it (phase 78 - see Broadcast.get_crowd_bonus).
		crowd_mod += Broadcast.get_crowd_bonus(target_show)
		var spent_champion: Wrestler = _tire_champion(match_data) if is_cash_in else null
		var result: Dictionary = MatchEngine.book(match_data, {"crowd_mod": crowd_mod, "double": repeat_names, "day": target_show.scheduled_total_days, "region": Market.get_region(target_show)})
		if spent_champion != null:
			spent_champion.change_condition(CASH_IN_FATIGUE)
		# Did anyone hurt get hurt by someone working them over? (See Discipline.)
		Discipline.check_stiff_work(match_data, result)
		# A stale rematch, a first meeting or a rubber match goes on the show report (see Matchups).
		if String(result["matchup"]["note"]) != "":
			(night["pacing"]["notes"] as Array[String]).append("%s: %s" % [MatchTypes.describe_match(match_data), result["matchup"]["note"]])
		for w in result["participants"]:
			if not worked.has(w.wrestler_name):
				worked.append(w.wrestler_name)
		match_data["crowd"] = result["crowd_reaction"]      # kept for the show report
		match_data["quality"] = result["quality"]
		Pacing.record(night["pacing"], pace_place, match_count, match_data, result, pacing)
		if not repeat_names.is_empty():
			if crowd_repeats.is_empty() and not is_cash_in:
				# (Phase 68) A one-night tournament's survivors: worn down, but the crowd wanted them back.
				(night["pacing"]["notes"] as Array[String]).append("%s came back for another round of %s, worn down from earlier in the night." % [MatchTypes.join_names(repeat_names), Tournaments.describe_match_context(match_data)])
			else:
				(night["pacing"]["notes"] as Array[String]).append("%s had already worked tonight: worn down, and the crowd had seen enough of them (%.2f crowd stars)." % [MatchTypes.join_names(repeat_names), CardFlow.get_double_crowd_penalty(crowd_repeats)])
		var is_main_event: bool = match_count >= 3 and pace_place == match_count - 1
		ShowReport.add_match(night, pace_place, match_data, result, is_main_event)
		# The top spot lifts everyone in it (the winners most).
		if is_main_event:
			(night["pacing"]["notes"] as Array[String]).append(Pacing.apply_main_event(match_data))
		var winner_side: int = int(match_data["winner_side"])
		var title_name: String = match_data["title_name"] if match_data["is_title_match"] else ""
		# A disqualification or count-out never takes a title, so a storyline shouldn't count it as a title win.
		var finish_name: String = MatchTypes.get_match_finish(match_data)
		var story_title: String = title_name if MatchTypes.finish_changes_title(finish_name) else ""
		var is_draw: bool = MatchTypes.is_draw(match_data)
		# (Phase 78) ...and a distraction / backfire / commentary finish, with whoever caused it, makes a feud more bitter.
		var involved: String = String(result.get("distractor", ""))
		if involved == "" and finish_name == MatchTypes.COMMENTARY_DISTRACTION:
			involved = String(match_data.get("guest_commentator", ""))
		var storyline_notes: Array[String] = Storylines.record_match_sides(match_data["sides"], winner_side, result["overall"], story_title, String(match_data["stipulation"]), is_draw, String(match_data["type"]), finish_name, involved)
		# (Phase 67) Stable warfare - a war's spectacle heat and the momentum swinging between whole sides - goes on the show report too.
		for note in storyline_notes:
			if note.begins_with("War:"):
				(night["pacing"]["notes"] as Array[String]).append(note)
		Factions.record_match(match_data["sides"], winner_side, result["overall"], is_draw)
		match_data["result"] = result["summary"]
		match_data["rating"] = result["overall"]     # kept for the Feuds screen's head-to-head history
		_record_injuries(match_data, result)
		MatchTypes.apply_briefcase_stakes(match_data)
		_settle_hair(match_data)
		# A retirement match ends their career tonight (phase 61).
		var farewell: String = Lifecycle.on_retirement_match_run(match_data)
		if farewell != "":
			match_data["result"] += "\n" + farewell
		if is_cash_in:
			match_data["result"] += "\nNote: %s cashed in the briefcase." % Personas.display(String(match_data["cash_in"]))
		for note in storyline_notes:
			match_data["result"] += "\n" + note
		# A selfless veteran who did the honours without a fuss is thanked for it.
		for note in Resistance.on_result(match_data):
			match_data["result"] += "\n" + note
		# A squash or a cool-down is filler: it only counts towards the show's rating if nothing else does.
		if bool(result["light"]):
			light_overalls.append(result["overall"])
			light_crowds.append(result["crowd_reaction"])
		else:
			overalls.append(result["overall"])
			crowds.append(result["crowd_reaction"])
		injuries += int(result["injured_count"])
		injury_weeks += int(result["injury_weeks"])
		extra_production += float(result["extra_cost"])
		for w in result["participants"]:
			participants.append(w)
		# A Lumberjack match's lumberjacks were on the show: they are paid like a segment's workers (see the merge after the card).
		for lumberjack in result.get("lumberjacks", []):
			if not segment_workers.has(lumberjack):
				segment_workers.append(lumberjack)
		# (Phase 78) So is a guest commentator - paid for the appearance, but not counted as having worked (no double-booking wear).
		var guest_commentator: Wrestler = result.get("guest_commentator")
		if guest_commentator != null and not segment_workers.has(guest_commentator):
			segment_workers.append(guest_commentator)
		# (Phase 85) ...and so is a wrestler who refereed (a staff referee is already on the payroll).
		var guest_referee: Wrestler = result.get("guest_referee")
		if guest_referee != null and not segment_workers.has(guest_referee):
			segment_workers.append(guest_referee)

		_settle_title(target_show, match_data, result)
		# A tournament bout moves its bracket on (or its league table) straight away, so the next round can be booked on a later show.
		# (Phase 68) ...or, in a one-night tournament, so the winner is written straight into the next round's bout later on this card.
		_record_tournament_bout(target_show, match_data)
		if MatchTypes.is_tournament_match(match_data):
			tournament_workers.append_array(MatchTypes.get_participants(match_data))

		# Went off script? An incident report for the booker.
		var audible: Dictionary = result["audible"]
		if not audible.is_empty():
			Inbox.post("Shows", "Off script: %s" % MatchTypes.describe_match(match_data),
				"%s at %s. %s%s" % [
					"The finish was changed" if audible["kind"] == "overturn" else "The finish was botched", target_show.show_name, audible["text"],
					(" The result on the night: %s." % MatchTypes.describe_side(match_data["sides"][int(match_data["winner_side"])])) if audible["kind"] == "overturn" else ""],
				"event:%s" % target_show.show_name, "audible:%s:%d" % [target_show.show_name, match_index], "Road Agent")

		# ...and whatever was booked to happen straight after it.
		_run_angles_after(target_show, match_index, match_data, night, overalls, crowds, segment_workers)

	for w in segment_workers:
		if not participants.has(w):
			participants.append(w)
	if overalls.is_empty():
		overalls = light_overalls
		crowds = light_crowds

	target_show.is_completed = true
	# The money first (attendance depends on the mood BEFORE this show; a card that overran
	# costs overtime), then how it went down with the board, fans, TV, sponsors... - including
	# what the running time did (dead air, or running long).
	extra_production += Shows.get_overtime(target_show)
	target_show.finance_report = Finances.record_show(target_show, participants, injury_weeks, draw_bonus, extra_production, dark_workers)
	var timing_result: Dictionary = Shows.apply_timing(target_show)
	target_show.report = ShowReport.build(night)
	# A special guest is paid and does their bit (see Legends).
	var guest_note: String = Legends.on_show_run(target_show)
	if guest_note != "":
		target_show.report["narrative"].append(guest_note)
	if timing_result["status"] != "good":
		target_show.report["narrative"].append(String(timing_result["note"]))
	# (Phase 78) Who called it.
	var booth_text: String = Broadcast.describe(target_show)
	if booth_text != "":
		target_show.report["narrative"].append(booth_text + ".")
	# Did the card feel like one of the promotion's own shows (see CardExpectations)?
	var expectations_note: String = CardExpectations.apply_show_penalty(target_show)
	if expectations_note != "":
		target_show.report["narrative"].append(expectations_note)
	Boardroom.record_show(target_show, overalls, crowds, injuries)
	# How each part of the audience took it (hardcore fans, casuals, families, online fans) - it goes on the show report.
	FanSegments.on_show_run(target_show, injuries)
	var average_stars: float = 0.0
	for stars in overalls:
		average_stars += stars
	if not overalls.is_empty():
		average_stars /= overalls.size()
	# The region gets to know you (and a flagship is judged: top stars left off, and did it deliver?).
	Ratings.record_show(target_show, average_stars)
	# (Phase 76) ...a taping may leak before it airs.
	var leaked: bool = Shows.after_taping(target_show)
	if target_show.is_taped:
		target_show.report["narrative"].append("Taped on %s to air %s%s." % [GameState.get_date_from_total_days(target_show.taped_day), target_show.get_scheduled_display(), " - and the results leaked online" if leaked else ""])
	Internet.on_show_run(target_show, average_stars)
	var market_result: Dictionary = Market.after_show(target_show, average_stars, Market.get_card_names(target_show))
	# (Phase 97) The bell for the matches (a few rings, queued), then the crowd at the level the night's crowd earned.
	var heard: Array = crowds if not crowds.is_empty() else light_crowds
	var crowd_level: float = 0.0
	for crowd_stars in heard:
		crowd_level += float(crowd_stars)
	SoundManager.queue_bells(overalls.size() + light_overalls.size())
	SoundManager.start_crowd(crowd_level / heard.size() if not heard.is_empty() else average_stars)
	var market_notes: String = " ".join(market_result["notes"])
	Inbox.post("Shows", "Results: %s" % target_show.show_name,
		"%s rated %s on average, drew %s and made %s%s." % [
			target_show.show_name, MatchEngine.format_star_rating(average_stars), UITheme.number(int(target_show.finance_report["attendance"])),
			UITheme.money(int(target_show.finance_report["profit"])), ((" %s were injured." % UITheme.plural(injuries, "wrestler")) if injuries > 0 else "") + ((" " + String(timing_result["note"])) if timing_result["status"] != "good" else "") + ((" " + market_notes) if market_notes != "" else "")
				+ ((" MVP: %s." % target_show.report["mvp"]["name"]) if not target_show.report["mvp"].is_empty() else "")],
		"event:%s" % target_show.show_name)
	Personas.restore(persona_undo)
	Tryouts.restore(tryout_lent)
	_build_profile()
	UIManager.request_topbar_refresh()


## Runs the post-match angles booked after the match at `match_index` (see Angles): each is rated like a segment (so it counts towards the show's rating and
## its wrestlers are paid), and goes on the show report.
func _run_angles_after(target_show: Show, match_index: int, match_data: Dictionary, night: Dictionary, overalls: Array[float], crowds: Array[float], segment_workers: Array[Wrestler]) -> void:
	for segment in Angles.get_for_match(target_show, match_index):
		if segment["result"] != "":
			continue
		var outcome: Dictionary = Angles.run(segment, match_data)
		if not outcome["ran"]:
			continue
		overalls.append(outcome["stars"])
		crowds.append(outcome["stars"])
		for w in outcome["wrestlers"]:
			segment_workers.append(w)
		ShowReport.add_angle(night, segment, outcome, MatchTypes.describe_match(match_data))


## A run Hair vs. Hair match: the loser is shaved on the night (MatchTypes.apply_hair_stakes marks the match settled, so
## GameState._update_hair's next-day sweep leaves it alone), and the result says so.
func _settle_hair(match_data: Dictionary) -> void:
	var shaved: String = MatchTypes.apply_hair_stakes(match_data)
	if shaved != "":
		match_data["result"] += "\nNote: %s had their head shaved in the ring." % Personas.display(shaved)


## A run match that is a tournament bout (phase 55): the result goes into its bracket or league (see Tournaments.record_match_result), and
## what that did - who goes through, the points, a crowning - is added to the result as "Tournament:" lines.
func _record_tournament_bout(target_show: Show, match_data: Dictionary) -> void:
	for note in Tournaments.record_match_result_for_show(match_data, target_show):
		match_data["result"] += "\n" + note


## Applies a run title match's result to the belt: a successful defence, a champion who keeps it on a DQ / count-out / draw (noted on the
## result), or new champions (the NEW CHAMPION badge and an Inbox message).
func _settle_title(target_show: Show, match_data: Dictionary, result: Dictionary) -> void:
	var title_name: String = String(match_data["title_name"]) if match_data["is_title_match"] else ""
	if title_name == "":
		return
	var title: Title = _find_title_by_name(title_name)
	if title == null:
		return
	var finish_name: String = MatchTypes.get_match_finish(match_data)
	var winning_names: Array[String] = MatchTypes.get_winning_side(match_data)
	var all_champions_won: bool = not title.is_vacant and not title.holder_names.is_empty()
	for holder in title.holder_names:
		if not winning_names.has(holder):
			all_champions_won = false
	if all_champions_won:
		title.record_defence()
	elif not MatchTypes.finish_changes_title(finish_name) and not title.is_vacant:
		# Won by DQ, count-out or a time-limit draw: the champion keeps the belt.
		title.record_defence()
		var finish_word: String = finish_name.to_lower() if MatchTypes.is_draw_finish(finish_name) else ("disqualification" if finish_name == "Disqualification" else "count-out")
		match_data["result"] += "\nNote: the %s does not change hands on a %s." % [title.title_name, finish_word]
	else:
		title.award_to(winning_names, result["overall"])
		match_data["title_change"] = true     # for the NEW CHAMPION badge on the card
		Inbox.post("Shows", "New champions: %s" % title.title_name, "%s won the %s at %s." % [MatchTypes.join_names(winning_names), title.title_name, target_show.show_name], "title:%s" % title.title_name)


# --- Briefcase cash-ins (phase 48) --------------------------------------------------------------
##
## A wrestler holding a title-shot briefcase (Wrestler.has_briefcase, won in a Briefcase Ladder match) can cash it in on a singles title
## match the briefcase covers (MatchTypes.briefcase_covers). The cash-in is a CASH_IN_MINUTES Singles title match, champion vs holder
## (holder booked to win, editable like any match), carrying "cash_in" (the holder) and "cash_in_briefcase" (the briefcase, to hand back):
##  - on an UNRUN title match it is booked straight after it on the running order, and faces whoever is champion by then (_resolve_cash_in,
##    when the show runs - the title match may change hands);
##  - on a title match that has already RUN (the show's own day only - a cash-in is "tonight") it happens at once (_run_cash_in_now).
## The briefcase is spent the moment it's cashed in; a cash-in that is taken off the card or called off gives it back (_restore_briefcase).

## Who could cash in on this match now: roster wrestlers with a briefcase covering its title, fit to work, able to hold it, and not already
## in it or champion. Nobody for a non-title match, a cash-in itself, a title already being cashed in on tonight, or a past night's show.
func _get_cash_in_holders(target_show: Show, match_data: Dictionary) -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	if not bool(match_data["is_title_match"]) or match_data.has("cash_in") or target_show.is_cancelled:
		return found
	var title: Title = _find_title_by_name(String(match_data["title_name"]))
	if title == null or not title.is_active or title.is_team_title():
		return found
	if String(match_data["result"]) != "":
		if not target_show.is_completed or String(match_data["result"]).begins_with("Match cancelled") or title.is_vacant:
			return found
		if GameState.get_total_days_elapsed() != target_show.scheduled_total_days:
			return found
	for other in target_show.matches:
		if String(other.get("cash_in", "")) != "" and String(other["title_name"]) == title.title_name:
			return found
	var in_match: Array[String] = MatchTypes.get_participants(match_data)
	for w in GameState.roster:
		if not w.has_briefcase() or not MatchTypes.briefcase_covers(w.briefcase_title, title):
			continue
		if in_match.has(w.wrestler_name) or title.holder_names.has(w.wrestler_name) or not Divisions.can_hold(w, title):
			continue
		if w.is_injured or w.is_resting or Resistance.is_walked_out(w) or Discipline.is_suspended(w) or Alignment.is_repackaging(w):
			continue
		found.append(w)
	return found


## An amber "Cash In Briefcase (Name)" button per holder who could cash in on this match.
func _build_cash_in_buttons(target_show: Show, match_data: Dictionary) -> Array[Button]:
	var buttons: Array[Button] = []
	var already_run: bool = String(match_data["result"]) != ""
	for holder in _get_cash_in_holders(target_show, match_data):
		var button := Button.new()
		button.text = "Cash In Briefcase (%s)" % holder.get_display_name()
		button.tooltip_text = ("Cash in now, tonight: a %d-minute title match against the exhausted champion, decided on the spot." % CASH_IN_MINUTES) if already_run \
			else ("Book %s to cash in straight after this match: a %d-minute title match against whoever walks out champion." % [holder.get_display_name(), CASH_IN_MINUTES])
		var amber := Color(UITheme.ORANGE.r, UITheme.ORANGE.g, UITheme.ORANGE.b, 0.16)
		button.add_theme_stylebox_override("normal", UITheme.box(amber, UITheme.RADIUS_CONTROL, UITheme.ORANGE, 1, 10, 6))
		button.add_theme_stylebox_override("hover", UITheme.box(amber.lightened(0.1), UITheme.RADIUS_CONTROL, UITheme.GOLD_LIGHT, 1, 10, 6))
		button.add_theme_stylebox_override("pressed", UITheme.box(amber, UITheme.RADIUS_CONTROL, UITheme.ORANGE, 2, 10, 6))
		button.add_theme_color_override("font_color", UITheme.ORANGE)
		button.add_theme_color_override("font_hover_color", UITheme.GOLD_LIGHT)
		button.pressed.connect(_on_cash_in_pressed.bind(match_data, target_show, holder))
		buttons.append(button)
	return buttons


## The holder cashes in on `match_data`'s title: the briefcase is spent and the cash-in match goes on the card straight after it - and, if the
## title match has already run, is decided there and then.
func _on_cash_in_pressed(match_data: Dictionary, target_show: Show, holder: Wrestler) -> void:
	var title: Title = _find_title_by_name(String(match_data["title_name"]))
	if title == null or not _get_cash_in_holders(target_show, match_data).has(holder):
		return
	var already_run: bool = String(match_data["result"]) != ""
	var champion_name: String = title.holder_names[0] if already_run else _expected_champion(match_data, title)
	var cash_in: Dictionary = MatchTypes.make("Singles", "Standard", [[champion_name], [holder.wrestler_name]], 1, title.title_name, CASH_IN_MINUTES)
	cash_in["cash_in"] = holder.wrestler_name
	cash_in["cash_in_briefcase"] = {"title": holder.briefcase_title, "won_day": holder.briefcase_won_day, "deadline_day": holder.briefcase_deadline_day}
	holder.briefcase_deadline_day = -1
	_insert_after(target_show, match_data, cash_in)
	target_show.matches.append(cash_in)
	if already_run:
		_run_cash_in_now(target_show, cash_in)
		UIManager.request_topbar_refresh()
	else:
		UIManager.show_toast("%s will cash in the briefcase straight after the %s match." % [holder.get_display_name(), title.title_name])
	_build_profile()


## Who should walk out of an unrun title match as champion, as booked: the winner if the finish takes the belt, otherwise the champion.
## (Only a first guess for the cash-in's line-up - _resolve_cash_in checks the real champion when the show runs.)
func _expected_champion(match_data: Dictionary, title: Title) -> String:
	var finish_name: String = MatchTypes.get_match_finish(match_data)
	if (MatchTypes.finish_changes_title(finish_name) and not MatchTypes.is_draw_finish(finish_name)) or title.is_vacant or title.holder_names.is_empty():
		return MatchTypes.get_winning_side(match_data)[0]
	return title.holder_names[0]


## Puts `entry` on the running order straight after `after` (everything later moves down one place).
func _insert_after(target_show: Show, after: Dictionary, entry: Dictionary) -> void:
	CardFlow.assign_orders(target_show)
	var after_order: int = int(after.get("order", 0))
	for item in CardFlow.get_running_order(target_show, true):
		var other: Dictionary = item["entry"]
		if int(other.get("order", 0)) > after_order:
			other["order"] = int(other["order"]) + 1
	entry["order"] = after_order + 1


## A cash-in faces whoever holds the title now. "" if it can go ahead (side 0 is set to the champion), or the "Match cancelled - ..." text.
## Not a cash-in: always "".
func _resolve_cash_in(match_data: Dictionary) -> String:
	var holder_name: String = String(match_data.get("cash_in", ""))
	if holder_name == "":
		return ""
	var title: Title = _find_title_by_name(String(match_data["title_name"]))
	if title == null or not title.is_active or title.is_vacant or title.holder_names.is_empty():
		return "Match cancelled - there was no champion for %s to cash in on." % Personas.display(holder_name)
	if title.holder_names.has(holder_name):
		return "Match cancelled - %s is already the champion." % Personas.display(holder_name)
	match_data["sides"][0] = [title.holder_names[0]]
	return ""


## The champion goes into a cash-in spent: CASH_IN_FATIGUE condition off for the match (the caller gives it back afterwards). The champion, or null.
func _tire_champion(match_data: Dictionary) -> Wrestler:
	var champion: Wrestler = GameState.get_wrestler_by_name(String(match_data["sides"][0][0]))
	if champion != null:
		champion.change_condition(-CASH_IN_FATIGUE)
	return champion


## Gives a cash-in's briefcase back to its holder (it was taken off the card or called off). Nothing for any other match, or a holder who
## has won another briefcase since.
func _restore_briefcase(match_data: Dictionary) -> void:
	var saved: Dictionary = match_data.get("cash_in_briefcase", {})
	if saved.is_empty():
		return
	var holder: Wrestler = GameState.find_wrestler_anywhere(String(match_data.get("cash_in", "")))
	if holder == null or holder.has_briefcase():
		return
	holder.briefcase_title = String(saved["title"])
	holder.briefcase_won_day = int(saved["won_day"])
	holder.briefcase_deadline_day = int(saved["deadline_day"])


## A cash-in after the show has run: decided on the spot against the champion, who has already worked tonight. It is its own moment - the
## show's rating, money and report figures are already settled - so it only adds a line to the show report.
func _run_cash_in_now(target_show: Show, cash_in: Dictionary) -> void:
	var problem: String = _resolve_cash_in(cash_in)
	if problem != "":
		cash_in["result"] = problem
		_restore_briefcase(cash_in)
		return
	var champion_name: String = String(cash_in["sides"][0][0])
	var doubles: Array[String] = [champion_name]
	var spent_champion: Wrestler = _tire_champion(cash_in)
	var result: Dictionary = MatchEngine.book(cash_in, {"double": doubles, "day": target_show.scheduled_total_days})
	if spent_champion != null:
		spent_champion.change_condition(CASH_IN_FATIGUE)
	cash_in["crowd"] = result["crowd_reaction"]
	cash_in["quality"] = result["quality"]
	cash_in["rating"] = result["overall"]
	cash_in["result"] = String(result["summary"]) + "\nNote: %s cashed in the briefcase." % Personas.display(String(cash_in["cash_in"]))
	_record_injuries(cash_in, result)
	_settle_title(target_show, cash_in, result)
	if target_show.report.has("narrative"):
		(target_show.report["narrative"] as Array).append("After the %s match, %s cashed in the briefcase: %s." % [
			cash_in["title_name"], Personas.display(String(cash_in["cash_in"])),
			"a new champion" if bool(cash_in.get("title_change", false)) else "the champion survived"])


## Checks everyone in a booked match is still available. Returns "" if it can
## go ahead (a crowd match may have had unavailable entrants dropped from it),
## or the "Match cancelled - ..." text to record.
@warning_ignore("integer_division")
func _prepare_match(match_data: Dictionary, target_show: Show) -> String:
	var unavailable: Array[String] = []
	var no_show_names: Array[String] = []
	for wrestler_name in MatchTypes.get_participants(match_data):
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w == null or w.is_injured or Alignment.is_repackaging(w) or Resistance.is_walked_out(w) or Discipline.is_suspended(w):
			unavailable.append(wrestler_name)
		elif Discipline.check_no_show(w, target_show):
			unavailable.append(wrestler_name)
			no_show_names.append(wrestler_name)
	if unavailable.is_empty():
		return ""

	var first: Wrestler = GameState.get_wrestler_by_name(unavailable[0])
	var reason: String = "left the promotion"
	if no_show_names.has(unavailable[0]):
		reason = "didn't show up"
	elif first != null:
		reason = "is injured" if first.is_injured else ("has walked out" if Resistance.is_walked_out(first) else ("is suspended" if Discipline.is_suspended(first) else "is being repackaged"))
	if not MatchTypes.is_royal(match_data["type"]):
		return "Match cancelled - %s %s." % [unavailable[0], reason]

	# A crowd match: the booked winner must still be there, and enough of the
	# crowd must remain.
	var winner_name: String = match_data["sides"][int(match_data["winner_side"])][0]
	if unavailable.has(winner_name):
		return "Match cancelled - the booked winner, %s, %s." % [winner_name, reason]
	var remaining: Array = []
	for side in match_data["sides"]:
		if not unavailable.has(side[0]):
			remaining.append(side)
	# (It can carry on short-handed, but not with less than half the crowd.)
	if remaining.size() < maxi(3, int(MatchTypes.get_format(match_data["type"])["royal"]["min"]) / 2):
		return "Match cancelled - too many entrants are unavailable (%s %s)." % [unavailable[0], reason]
	match_data["sides"] = remaining
	for i in range(remaining.size()):
		if remaining[i][0] == winner_name:
			match_data["winner_side"] = i
	return ""

## Shows a confirmation popup before cancelling a show, warning about the
## reputation damage - severity depends on show type (see
## GameState.CANCELLATION_PENALTIES). If confirmed, applies the penalty
## and marks the show cancelled (it stays in the list, but can no longer
## be booked/run).
func _confirm_cancel_show(target_show: Show) -> void:
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.custom_minimum_size = Vector2(420, 0)
	popup.add_child(vbox)

	var penalty: Dictionary = GameState.CANCELLATION_PENALTIES.get(
		target_show.show_type, GameState.DEFAULT_CANCELLATION_PENALTY
	)

	var affected: Array[String] = []
	if int(penalty["fan"]) > 0:
		affected.append("fans")
	if int(penalty["tv"]) > 0:
		affected.append("the TV network")
	if int(penalty["venue"]) > 0:
		affected.append("venues")
	# A cancelled show also embarrasses you in front of these two.
	affected.append("sponsors")
	affected.append("the board")

	var max_penalty: int = max(int(penalty["fan"]), max(int(penalty["tv"]), int(penalty["venue"])))
	var severity_word: String = "severely" if max_penalty >= 15 else ("significantly" if max_penalty >= 8 else "somewhat")

	var message := Label.new()
	message.custom_minimum_size = Vector2(400, 0)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.text = (
		"Cancel \"%s\"? As a %s, this will %s hurt confidence with %s, with a smaller lasting dent to reputation. "
		+ "This can't be undone."
	) % [target_show.show_name, target_show.show_type, severity_word, ", ".join(affected)]
	if target_show.tv_deal_id != "":
		message.text += " The network will also dock pay for the missing episode."
	vbox.add_child(message)

	var button_column := VBoxContainer.new()
	button_column.add_theme_constant_override("separation", 6)

	var confirm_button := Button.new()
	confirm_button.text = "Cancel Show"
	UITheme.make_danger(confirm_button)
	confirm_button.pressed.connect(func():
		GameState.apply_show_cancellation_penalty(target_show.show_type, target_show.show_name)
		target_show.is_cancelled = true
		popup.hide()
		popup.queue_free()
		_build_profile()
		UIManager.request_topbar_refresh()
	)
	button_column.add_child(confirm_button)

	var keep_button := Button.new()
	keep_button.text = "Keep Show"
	UITheme.make_primary(keep_button)
	keep_button.pressed.connect(func():
		popup.hide()
		popup.queue_free()
	)
	button_column.add_child(keep_button)

	vbox.add_child(button_column)

	await get_tree().process_frame
	popup.size = Vector2(460, int(vbox.size.y) + 40)
	popup.popup_centered(popup.size)


func _find_title_by_name(title_name: String) -> Title:
	for t in GameState.titles:
		if t.title_name == title_name:
			return t
	return null
