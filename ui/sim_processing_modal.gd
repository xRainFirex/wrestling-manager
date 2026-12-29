extends OverlayPanel
class_name SimProcessingModal

## THE DAY-ADVANCE MODAL - shown while "Sim to Next Day" runs GameState.advance_day(), so the day
## flip feels tactile instead of the date silently ticking over. A centred Hero card (~480px) with a
## pulsing gold "Processing: Advancing to <date>..." header over a progress bar, a rotating booking
## tip, and a compact World Ticker (the latest dirt-sheet post and rival rating before the sim; what
## actually changed once it has run).
##
## Pacing: the modal stays up for a brief artificial pause (PACE_MIN..PACE_MAX seconds, counted from
## the start) and then closes itself. Space, Enter, Escape or a click skips the rest of that pause -
## but a skip only ever shortens the pause: advance_day() still runs to completion first, and only
## run() itself closes the modal (freeing it mid-flight would kill its own coroutine and the day
## would never advance).
##
## Urgent state: if advance_day() raised an incident or discipline call (a walkout, a no-show...),
## the auto-close is cancelled and a gold "View Urgent Message" button (to the Inbox) appears
## beside Dismiss. Clicks and Space no longer skip; Escape counts as Dismiss.
##
## Usage:
##   var modal := SimProcessingModal.new()
##   add_child(modal)
##   modal.day_advanced.connect(...)          # the date has changed (refresh the top bar)
##   modal.view_inbox_requested.connect(...)  # the player chose "View Urgent Message"
##   modal.finished.connect(...)              # the modal is closing
##   modal.run()

## Emitted right after GameState.advance_day() returns (before any pacing / urgent state).
signal day_advanced
## Emitted when "View Urgent Message" is pressed, just before `finished`.
signal view_inbox_requested
## Emitted once, as the modal closes (auto-close, skip, Dismiss or View Urgent Message).
signal finished

const WIDTH: float = 480.0
const PACE_MIN_SECONDS: float = 0.8
const PACE_MAX_SECONDS: float = 1.2
const TIP_INTERVAL_SECONDS: float = 2.4
const TICKER_MAX_LINES: int = 4
const TIPS: Array[String] = [
	"Pace the card: a hot opener and a strong main event carry a show, but the crowd needs a breather in between.",
	"Follow a big match with a short cool-down bout or a promo so the crowd isn't burned out for the main event.",
	"Tired wrestlers work worse matches and get hurt more - rest anyone whose condition is running low.",
	"Don't book the same worker in long, hard matches week after week; stamina wears down faster than it comes back.",
	"Gimmicks go in and out of fashion - keep an eye on what the crowd is reacting to and freshen up stale acts.",
	"A storyline that goes too long without a segment starts to go cold.",
	"Contracts count down every week - watch the Inbox for expiry warnings before a rival swoops in.",
	"The dirt sheets write up what really happened backstage - and the odd rumour too.",
	"Rival promotions grow, fold and launch on their own timeline; their TV ratings tell you who is hot.",
	"Protect your champions: a belt is only worth what the people who hold it are worth.",
	"The board pays sponsors and overheads on the 1st of every month - keep a cushion in the bank.",
	"Let a feud breathe: the blow-off hits harder when the crowd has waited for it.",
]

var _header: Label = null
var _progress: ProgressBar = null
var _tip_label: Label = null
var _tip_timer: Timer = null
var _ticker_title: Label = null
var _ticker_box: VBoxContainer = null
var _hint_label: Label = null
var _urgent_box: VBoxContainer = null
var _pulse_tween: Tween = null
var _skip_requested: bool = false
var _urgent: bool = false
var _finished: bool = false


## Presents the modal, runs GameState.advance_day() behind it, then either auto-closes after the
## pacing pause (or a skip) or, if something urgent was raised, waits for the player's choice.
func run() -> void:
	# Nothing behind the modal should react to keys while it is up (a focused Sim button would re-fire on Enter).
	get_viewport().gui_release_focus()
	present(_build_body())
	_start_animations()

	var start_ms: int = Time.get_ticks_msec()
	var inbox_before: int = GameState.inbox.size()
	var internet_before: int = GameState.internet.size()
	var rival_ratings_before: Dictionary = {}
	for rival in GameState.rivals:
		rival_ratings_before[rival.rival_name] = rival.last_rating

	var caught: Array[Dictionary] = []
	var on_incident := func(incident: Dictionary): caught.append(incident)
	GameState.incident_raised.connect(on_incident)
	GameState.discipline_incident_raised.connect(on_incident)

	# Let the modal actually paint before the (synchronous) advance_day() call blocks the frame.
	await get_tree().process_frame
	GameState.advance_day()

	GameState.incident_raised.disconnect(on_incident)
	GameState.discipline_incident_raised.disconnect(on_incident)
	day_advanced.emit()

	_show_day_results(inbox_before, internet_before, rival_ratings_before)
	refit()

	# The pacing pause: fill the bar over whatever is left of it, unless the player skips.
	var pace: float = randf_range(PACE_MIN_SECONDS, PACE_MAX_SECONDS)
	var remaining: float = pace - (Time.get_ticks_msec() - start_ms) / 1000.0
	if remaining > 0.0 and not _skip_requested:
		var fill := create_tween()
		fill.tween_property(_progress, "value", 100.0, remaining)
		while not _skip_requested and (Time.get_ticks_msec() - start_ms) / 1000.0 < pace:
			await get_tree().process_frame
		fill.kill()
	_progress.value = 100.0

	if caught.is_empty():
		_finish()
	else:
		_show_urgent_state(caught.size())


func _build_body() -> VBoxContainer:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.custom_minimum_size = Vector2(WIDTH, 0)

	_header = UITheme.label("Processing: Advancing to %s..." % _next_date_string(), "H3")
	_header.add_theme_color_override("font_color", UITheme.GOLD)
	_header.autowrap_mode = TextServer.AUTOWRAP_WORD
	_header.custom_minimum_size = Vector2(WIDTH - 20.0, 0)
	body.add_child(_header)

	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.min_value = 0.0
	_progress.max_value = 100.0
	_progress.value = 12.0
	_progress.custom_minimum_size = Vector2(0, 8)
	_progress.add_theme_stylebox_override("background", UITheme.box(UITheme.BG_CARD_ALT, 4, UITheme.BORDER, 1, 0, 0))
	_progress.add_theme_stylebox_override("fill", UITheme.box(UITheme.GOLD, 4, UITheme.GOLD, 0, 0, 0))
	body.add_child(_progress)

	# The tip widget.
	var tip_box := VBoxContainer.new()
	tip_box.add_theme_constant_override("separation", 4)
	var tip_title := UITheme.caption("BOOKING TIP")
	tip_title.add_theme_color_override("font_color", UITheme.toward_text(UITheme.GOLD_DARK, 0.35))
	tip_box.add_child(tip_title)
	_tip_label = UITheme.label(TIPS.pick_random(), "Dim")
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_tip_label.custom_minimum_size = Vector2(WIDTH - 20.0, 0)
	tip_box.add_child(_tip_label)
	body.add_child(tip_box)

	# The world ticker: a compact caption block of recent activity.
	var ticker_card := UITheme.card("CardAlt")
	var ticker_inner := VBoxContainer.new()
	ticker_inner.add_theme_constant_override("separation", 4)
	_ticker_title = UITheme.caption("WORLD TICKER")
	_ticker_title.add_theme_color_override("font_color", UITheme.toward_text(UITheme.GOLD_DARK, 0.35))
	ticker_inner.add_child(_ticker_title)
	_ticker_box = VBoxContainer.new()
	_ticker_box.add_theme_constant_override("separation", 2)
	ticker_inner.add_child(_ticker_box)
	ticker_card.add_child(ticker_inner)
	body.add_child(ticker_card)
	_set_ticker_lines(_world_lines_before())

	_urgent_box = VBoxContainer.new()
	_urgent_box.add_theme_constant_override("separation", 10)
	_urgent_box.visible = false
	body.add_child(_urgent_box)

	_hint_label = UITheme.caption("Press Space or click to continue")
	_hint_label.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_hint_label)

	return body


## The gold header pulses, and the tip rotates (a new random one each time) while the modal is up.
func _start_animations() -> void:
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_property(_header, "modulate:a", 0.45, 0.45).set_trans(Tween.TRANS_SINE)
	_pulse_tween.tween_property(_header, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)

	_tip_timer = Timer.new()
	_tip_timer.wait_time = TIP_INTERVAL_SECONDS
	_tip_timer.timeout.connect(_rotate_tip)
	add_child(_tip_timer)
	_tip_timer.start()


func _rotate_tip() -> void:
	if TIPS.size() < 2:
		return
	var tip: String = _tip_label.text
	while tip == _tip_label.text:
		tip = TIPS.pick_random()
	_tip_label.text = tip
	refit()


## Tomorrow's date as "2 February 2026" (a 30-day month, 12-month year - see GameState).
func _next_date_string() -> String:
	var day: int = GameState.current_day + 1
	var month: int = GameState.current_month
	var year: int = GameState.current_year
	if day > GameState.DAYS_PER_MONTH:
		day = 1
		month += 1
		if month > 12:
			month = 1
			year += 1
	return "%d %s %d" % [day, GameState.MONTH_NAMES[month - 1], year]


## What the world looked like going in: the latest dirt-sheet post and the top-rated rival.
func _world_lines_before() -> Array[String]:
	var lines: Array[String] = []
	if not GameState.internet.is_empty():
		lines.append(_post_line(GameState.internet[GameState.internet.size() - 1]))
	var top_rival: Rival = null
	for rival in GameState.rivals:
		if top_rival == null or rival.last_rating > top_rival.last_rating:
			top_rival = rival
	if top_rival != null and top_rival.last_rating > 0.0:
		lines.append("Ratings: %s leads the rivals at %.2f" % [top_rival.rival_name, top_rival.last_rating])
	if lines.is_empty():
		lines.append("A quiet day around the business so far.")
	return lines


## What advance_day() changed - new Inbox messages, new Internet posts, rival ratings that moved -
## from before/after snapshots. A quiet day keeps the "before" lines up.
func _show_day_results(inbox_before: int, internet_before: int, rival_ratings_before: Dictionary) -> void:
	var lines: Array[String] = []
	for i in range(inbox_before, GameState.inbox.size()):
		lines.append("Inbox: %s" % String(GameState.inbox[i].get("subject", "New message")))
	for i in range(internet_before, GameState.internet.size()):
		lines.append(_post_line(GameState.internet[i]))
	for rival in GameState.rivals:
		var before: float = float(rival_ratings_before.get(rival.rival_name, rival.last_rating))
		if not is_equal_approx(before, rival.last_rating):
			lines.append("Ratings: %s drew %.2f" % [rival.rival_name, rival.last_rating])
	if lines.is_empty():
		return
	_ticker_title.text = "TODAY'S NEWS"
	_set_ticker_lines(lines)


func _post_line(post: Dictionary) -> String:
	var author: String = String(post.get("author", ""))
	var text: String = String(post.get("text", ""))
	return "%s: %s" % [author, text] if author != "" else text


func _set_ticker_lines(lines: Array[String]) -> void:
	for child in _ticker_box.get_children():
		child.queue_free()
	for i in range(mini(lines.size(), TICKER_MAX_LINES)):
		var row := UITheme.label(lines[i], "Small")
		row.clip_text = true
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.tooltip_text = lines[i]
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		_ticker_box.add_child(row)
	if lines.size() > TICKER_MAX_LINES:
		var more := UITheme.caption("+%d more" % (lines.size() - TICKER_MAX_LINES))
		more.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		_ticker_box.add_child(more)


## Something was raised during advance_day(): cancel the auto-close and make the player choose.
func _show_urgent_state(count: int) -> void:
	_urgent = true
	_hint_label.visible = false
	if _pulse_tween != null:
		_pulse_tween.kill()
	_header.modulate.a = 1.0
	_header.text = "Advanced to %s" % GameState.get_date_string().replace("\n", " ")

	_urgent_box.visible = true
	var heading := UITheme.label("Urgent: %d matter%s need%s your decision" % [count, "" if count == 1 else "s", "s" if count == 1 else ""], "H3")
	heading.add_theme_color_override("font_color", UITheme.ORANGE)
	_urgent_box.add_child(heading)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var view_button := Button.new()
	view_button.text = "View Urgent Message"
	UITheme.make_primary(view_button)
	view_button.pressed.connect(func():
		view_inbox_requested.emit()
		_finish()
	)
	row.add_child(view_button)
	var dismiss_button := Button.new()
	dismiss_button.text = "Dismiss"
	dismiss_button.pressed.connect(_finish)
	row.add_child(dismiss_button)
	_urgent_box.add_child(row)

	refit()
	view_button.grab_focus()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	if _tip_timer != null:
		_tip_timer.stop()
	finished.emit()
	close()


## Replaces OverlayPanel's Escape-to-close. While processing, Space / Enter / Escape / a click only
## request a skip of the pacing pause (run() does the closing). In the urgent state clicks and keys
## go to the buttons as normal, and Escape is Dismiss.
func _input(event: InputEvent) -> void:
	if _finished or not is_visible_in_tree():
		return
	var key_pressed: bool = event is InputEventKey and event.pressed and not event.echo
	if _urgent:
		if key_pressed and event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_finish()
		return
	if key_pressed and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		_skip_requested = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_skip_requested = true
