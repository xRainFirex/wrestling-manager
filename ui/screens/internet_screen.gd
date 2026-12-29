extends Control

## Attach to InternetScreen root. What the wrestling world is saying online (simulation/internet.gd and social.gd). A tabbed screen (fixed
## header and tab bar, only the body changes):
##   Dirt Sheets - what the five wrestling news outlets have written; rumours are marked, and settled after four weeks
##   Fan Feed    - the fans' posts (six archetypes) and the wrestlers' own posts, with up and down votes (yours count), and the fans' pulse.
##                 A wrestler's outburst is a THREAD (phase 56 - see Social's incident chains): its replies are nested under it, indented, with
##                 the side each fan backs, instead of being listed on their own
##   Incidents   - wrestlers who have gone online and caused trouble: the ones waiting for your decision, and how past ones were handled
##   Media       - what the outside media want from your wrestlers (talk shows, podcasts, covers, charity, video games): offers to answer, appearances booked, results (simulation/media.gd)

const TABS: Array[String] = ["Dirt Sheets", "Fan Feed", "Incidents", "Media"]
## (A getter, not a const: the colours follow the Settings theme - UITheme.apply_palette.)
static var VERDICT_COLORS: Dictionary:
	get: return {"Great": UITheme.GREEN, "Good": UITheme.TEAL, "Flat": UITheme.TEXT_DIM, "Disaster": UITheme.RED, "Cancelled": UITheme.ORANGE}
const POSTS_SHOWN: int = 30
## How far a thread's replies are indented under the post they answer.
const REPLY_INDENT: int = 48

@onready var page: VBoxContainer = $Page

var _tab: String = TABS[0]
var _body: VBoxContainer = null


func _ready() -> void:
	page.add_theme_constant_override("separation", 16)
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	_build()


func _build() -> void:
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	if GameState.promotion == null:
		page.add_child(UITheme.label("No game in progress.", "Dim"))
		return
	var open: int = Social.get_open().size()
	var subtitle: String = "What the wrestling world is saying about %s" % GameState.promotion.promotion_name
	if open > 0:
		subtitle += "  -  %s waiting for your decision" % UITheme.plural(open, "incident")
	# (Phase 66) No in-page header: the summary is the top bar's context.
	UIManager.set_context("Internet", subtitle)
	# Folder tabs (UITheme.folder_tabs): the tabs joined to one panel whose inside is the tab body.
	var folder: Dictionary = UITheme.folder_tabs(TABS, _tab, _on_tab_chosen)
	page.add_child(folder["root"])
	_body = folder["body"]
	_show_tab()


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_show_tab()


func _show_tab() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	match _tab:
		"Dirt Sheets":
			_build_dirt_tab()
		"Fan Feed":
			_build_fan_tab()
		"Incidents":
			_build_incidents_tab()
		"Media":
			_build_media_tab()


func _scroll_body() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.fill(scroll)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 12)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	_body.add_child(scroll)
	return inner


func _tone_color(tone: int) -> Color:
	return UITheme.GREEN if tone > 0 else (UITheme.RED if tone < 0 else UITheme.TEXT_DIM)


# --- Dirt sheets -------------------------------------------------------------------------------------

func _build_dirt_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	var intro := UITheme.label("Five outlets write about your promotion every week. Some are careful and some are not: a rumour might be right, and is settled a month later. What they print can move the sponsors and the fans a little.", "Dim")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	inner.add_child(intro)
	var posts: Array[Dictionary] = Internet.get_posts(["dirt"])
	if posts.is_empty():
		inner.add_child(UITheme.label("Nothing yet. The dirt sheets publish on Mondays.", "Dim"))
		return
	for post in posts.slice(0, POSTS_SHOWN):
		inner.add_child(_build_dirt_card(post))


func _build_dirt_card(post: Dictionary) -> Control:
	var card: PanelContainer = UITheme.card("CardAlt")
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	var outlet_info: Dictionary = Internet.OUTLETS.get(post["author"], {})
	var outlet_color: Color = UITheme.readable(Color(String(outlet_info.get("color", "#9aa5b1"))))
	top.add_child(UITheme.badge(String(post["author"]), outlet_color))
	if post["rumour"]:
		top.add_child(UITheme.badge("Rumour", UITheme.ORANGE))
	if post["verdict"] != "":
		top.add_child(UITheme.badge(String(post["verdict"]), UITheme.GREEN if post["true"] else UITheme.RED))
	var date := UITheme.label(String(post["date"]), "Small")
	date.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(date)
	column.add_child(top)
	var text := UITheme.label(String(post["text"]))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size = Vector2(700, 0)
	text.add_theme_color_override("font_color", UITheme.TEXT if int(post["tone"]) == 0 else UITheme.toward_text(_tone_color(int(post["tone"])), 0.35))
	column.add_child(text)
	return card


# --- Fan feed ------------------------------------------------------------------------------------------

func _build_fan_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	inner.add_child(_build_pulse_card())
	# Replies are shown nested under the post they answer, not on their own.
	var posts: Array[Dictionary] = []
	for post in Internet.get_posts(["fan", "social"]):
		if not Internet.is_reply(post):
			posts.append(post)
	if posts.is_empty():
		inner.add_child(UITheme.label("Nothing yet. The fans post after every show you run.", "Dim"))
		return
	for post in posts.slice(0, POSTS_SHOWN):
		inner.add_child(_build_fan_card(post))
		if post.has("thread"):
			var replies: Array[Dictionary] = Internet.get_replies(post)
			if not replies.is_empty():
				inner.add_child(_build_thread(post, replies))


## A thread's replies under its original post: a one-line read on how it has gone (see Social.describe_chain), then each reply, indented.
func _build_thread(root: Dictionary, replies: Array[Dictionary]) -> Control:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", REPLY_INDENT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var summary: String = "1 reply" if replies.size() == 1 else "%d replies" % replies.size()
	for incident in GameState.incidents:
		if int(incident["id"]) == int(root["thread"]):
			var chain: String = Social.describe_chain(incident)
			if chain != "":
				summary += "  -  " + chain
			break
	column.add_child(UITheme.caption("Thread: %s" % summary))
	for reply in replies:
		column.add_child(_build_reply_card(reply))
	return margin


## One reply in a thread: who (a wrestler, a fan and the side they back, or a dirt sheet), when, what they said, and - for a fan - the votes.
func _build_reply_card(post: Dictionary) -> Control:
	var card: PanelContainer = UITheme.card()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.add_child(UITheme.label(String(post["author"]), "H3" if post["kind"] == "social" else ""))
	match String(post["kind"]):
		"social":
			top.add_child(UITheme.badge("Wrestler", UITheme.GOLD))
		"dirt":
			top.add_child(UITheme.badge("Dirt sheet", UITheme.ORANGE))
		_:
			top.add_child(UITheme.badge(String(post["type"]), UITheme.BLUE))
	if post.has("backs"):
		top.add_child(UITheme.badge("Backs %s" % post["backs"], UITheme.TEAL))
	var date := UITheme.label(String(post["date"]), "Small")
	date.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(date)
	column.add_child(top)
	var text := UITheme.label(String(post["text"]), "Small")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size = Vector2(640, 0)
	if int(post["tone"]) != 0:
		text.add_theme_color_override("font_color", UITheme.toward_text(_tone_color(int(post["tone"])), 0.35))
	column.add_child(text)
	if post["kind"] == "fan":
		column.add_child(_build_vote_row(post))
	return card


## What each kind of fan makes of you lately.
func _build_pulse_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("The Fans' Pulse")
	var body: VBoxContainer = UITheme.card_body(card)
	var pulse: Array[Dictionary] = Internet.get_pulse()
	if pulse.is_empty():
		body.add_child(UITheme.label("No fan posts in the last four weeks.", "Dim"))
		return card
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 24)
	flow.add_theme_constant_override("v_separation", 8)
	for entry in pulse:
		var mood: float = float(entry["mood"])
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 2)
		column.add_child(UITheme.caption("%ss" % entry["type"]))
		var word := UITheme.label(String(entry["word"]), "H3")
		word.add_theme_color_override("font_color", UITheme.tier_color(clampi(int(round((mood + 1.0) * 2.0)), 0, 4)))
		column.add_child(word)
		flow.add_child(column)
	body.add_child(flow)
	var buzz: float = Internet.get_buzz()
	var buzz_text: String = "The buzz online is good and growing." if buzz >= Internet.BUZZ_THRESHOLD else ("The buzz online is bad." if buzz <= -Internet.BUZZ_THRESHOLD else "Nothing is going viral either way.")
	body.add_child(UITheme.label(buzz_text, "Small"))
	return card


func _build_fan_card(post: Dictionary) -> Control:
	var card: PanelContainer = UITheme.card("CardAlt")
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	var handle := UITheme.label(String(post["author"]), "H3")
	top.add_child(handle)
	if post["kind"] == "social":
		top.add_child(UITheme.badge("Wrestler", UITheme.GOLD))
	else:
		top.add_child(UITheme.badge(String(post["type"]), UITheme.BLUE))
	var date := UITheme.label(String(post["date"]), "Small")
	date.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(date)
	column.add_child(top)
	var text := UITheme.label(String(post["text"]))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size = Vector2(700, 0)
	column.add_child(text)
	column.add_child(_build_vote_row(post))
	return card


## Agree and Disagree buttons showing the counts; clicking one updates the two in place (no rebuild, so the scroll stays put).
func _build_vote_row(post: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var up := Button.new()
	var down := Button.new()
	up.tooltip_text = "Your vote is your read on what the fans think: it adds to the count."
	var refresh := func():
		up.text = "Agree  %d" % int(post["up"])
		down.text = "Disagree  %d" % int(post["down"])
		up.theme_type_variation = "SegButton"
		down.theme_type_variation = "SegButton"
		up.button_pressed = int(post["voted"]) == 1
		down.button_pressed = int(post["voted"]) == -1
	up.toggle_mode = true
	down.toggle_mode = true
	up.pressed.connect(func():
		Internet.vote(post, 1)
		refresh.call()
	)
	down.pressed.connect(func():
		Internet.vote(post, -1)
		refresh.call()
	)
	refresh.call()
	row.add_child(up)
	row.add_child(down)
	return row


# --- Incidents -----------------------------------------------------------------------------------------

func _build_incidents_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	var open: Array[Dictionary] = Social.get_open()
	var open_card: PanelContainer = UITheme.titled_card("Waiting for Your Decision")
	var open_body: VBoxContainer = UITheme.card_body(open_card)
	open_body.add_theme_constant_override("separation", 10)
	if open.is_empty():
		open_body.add_child(UITheme.label("Nothing to decide. When a wrestler goes online and causes trouble it appears here and pops up when it happens.", "Dim"))
	for incident in open:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var text := UITheme.label("%s  -  %s  %s" % [incident["wrestler"], Social.KIND_LABELS[incident["kind"]], incident["text"]])
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# How the thread has played out so far (phase 56): answer it before it escalates.
		var chain: String = Social.describe_chain(incident)
		if chain != "":
			text.text += "\nOnline so far: %s." % chain
		row.add_child(text)
		var decide := Button.new()
		decide.text = "Decide"
		UITheme.make_primary(decide)
		decide.pressed.connect(_open_incident.bind(incident))
		row.add_child(decide)
		open_body.add_child(row)
	inner.add_child(open_card)

	var history_card: PanelContainer = UITheme.titled_card("How It Was Handled")
	var history_body: VBoxContainer = UITheme.card_body(history_card)
	history_body.add_theme_constant_override("separation", 8)
	var any: bool = false
	for i in range(GameState.incidents.size() - 1, -1, -1):
		var incident: Dictionary = GameState.incidents[i]
		if incident["status"] != "resolved":
			continue
		any = true
		var line := UITheme.label("%s  -  %s: %s" % [incident["date"], incident["wrestler"], incident["outcome"]], "Small")
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.custom_minimum_size = Vector2(760, 0)
		history_body.add_child(line)
	if not any:
		history_body.add_child(UITheme.label("No incidents have been dealt with yet.", "Dim"))
	inner.add_child(history_card)


func _open_incident(incident: Dictionary) -> void:
	var popup := IncidentPopup.new()
	add_child(popup)
	popup.closed.connect(_build)
	popup.open(incident)

# --- Media ---------------------------------------------------------------------------------------------------------

func _build_media_tab() -> void:
	var inner: VBoxContainer = _scroll_body()
	var intro := UITheme.label("The outside media want your wrestlers. Send someone with the right name and the right poise: a natural lifts their popularity (and sometimes the fans and the sponsors), a loose cannon can embarrass you. Offers arrive at the start of each month and lapse after four weeks; an appearance happens a week after you book it.", "Dim")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	inner.add_child(intro)

	var offers: Array[Dictionary] = Media.get_open()
	var offers_card: PanelContainer = UITheme.titled_card("Offers")
	var offers_body: VBoxContainer = UITheme.card_body(offers_card)
	offers_body.add_theme_constant_override("separation", 12)
	if offers.is_empty():
		offers_body.add_child(UITheme.label("No offers right now. New ones arrive on the 1st of the month.", "Dim"))
	for offer in offers:
		offers_body.add_child(_build_offer_row(offer))
	inner.add_child(offers_card)

	var booked: Array[Dictionary] = Media.get_booked()
	if not booked.is_empty():
		var booked_card: PanelContainer = UITheme.titled_card("Booked")
		var booked_body: VBoxContainer = UITheme.card_body(booked_card)
		booked_body.add_theme_constant_override("separation", 8)
		for offer in booked:
			booked_body.add_child(_build_booked_row(offer))
		inner.add_child(booked_card)

	var history: Array[Dictionary] = Media.get_history()
	var history_card: PanelContainer = UITheme.titled_card("Recent Appearances")
	var history_body: VBoxContainer = UITheme.card_body(history_card)
	history_body.add_theme_constant_override("separation", 8)
	if history.is_empty():
		history_body.add_child(UITheme.label("Nothing yet.", "Dim"))
	for offer in history.slice(0, 8):
		history_body.add_child(_build_media_result_row(offer))
	inner.add_child(history_card)


## How well known a wrestler has to be, in words (never a raw number).
func _needs_word(min_pop: int) -> String:
	if min_pop >= 60:
		return "a major star"
	if min_pop >= 45:
		return "a well-known name"
	if min_pop >= 30:
		return "a recognisable face"
	return "anyone with a following"


func _build_offer_row(offer: Dictionary) -> Control:
	var info: Dictionary = Media.get_info(offer)
	var panel: PanelContainer = UITheme.card("CardAlt")
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.add_child(UITheme.badge(String(offer["kind"]), UITheme.BLUE))
	top.add_child(UITheme.label(String(offer["outlet"]), "H3"))
	var pays := UITheme.label("Pays %s" % UITheme.money(int(offer["fee"])) if int(offer["fee"]) > 0 else "No fee (charity)", "Small")
	pays.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pays.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(pays)
	column.add_child(top)
	var days_left: int = maxi(int(offer["expires_day"]) - GameState.get_total_days_elapsed(), 0)
	var blurb := UITheme.label("%s Wants %s. %s left to answer." % [info["blurb"], _needs_word(int(info["min_pop"])), UITheme.plural(days_left, "day")], "Small")
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	blurb.custom_minimum_size = Vector2(700, 0)
	column.add_child(blurb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var dropdown := OptionButton.new()
	dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var candidates: Array[Dictionary] = Media.get_candidates(offer)
	for i in range(candidates.size()):
		var w: Wrestler = candidates[i]["wrestler"]
		var problem: String = candidates[i]["problem"]
		dropdown.add_item("%s - %s%s" % [w.wrestler_name, Media.get_suitability_word(w), "  (%s)" % problem if problem != "" else ""])
		dropdown.set_item_disabled(i, problem != "")
	# Start on the best suited wrestler who can go.
	for i in range(candidates.size()):
		if candidates[i]["problem"] == "":
			dropdown.select(i)
			break
	row.add_child(dropdown)
	var send := Button.new()
	send.text = "Send"
	UITheme.make_primary(send)
	send.disabled = candidates.is_empty() or candidates[dropdown.get_selected()]["problem"] != ""
	send.pressed.connect(_on_send.bind(offer, dropdown, candidates))
	row.add_child(send)
	var turn_down := Button.new()
	turn_down.text = "Turn down"
	turn_down.pressed.connect(_on_turn_down.bind(offer))
	row.add_child(turn_down)
	column.add_child(row)
	return panel


func _build_booked_row(offer: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var days: int = maxi(int(offer["happens_day"]) - GameState.get_total_days_elapsed(), 0)
	var label := UITheme.label("%s on %s (%s) - in %s" % [offer["wrestler"], offer["outlet"], String(offer["kind"]).to_lower(), UITheme.plural(days, "day")])
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var cancel := Button.new()
	cancel.text = "Pull out"
	cancel.tooltip_text = "The outlet won't be pleased (the sponsors mind a little)."
	cancel.pressed.connect(_on_pull_out.bind(offer))
	row.add_child(cancel)
	return row


func _build_media_result_row(offer: Dictionary) -> Control:
	var result: Dictionary = offer["result"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UITheme.badge(String(result.get("verdict", "")), VERDICT_COLORS.get(result.get("verdict", ""), UITheme.TEXT_DIM)))
	var text := UITheme.label(String(result.get("text", "")), "Small")
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size = Vector2(500, 0)
	row.add_child(text)
	if int(result.get("income", 0)) > 0:
		row.add_child(UITheme.label("+%s" % UITheme.money(int(result["income"])), "Small"))
	return row


func _on_send(offer: Dictionary, dropdown: OptionButton, candidates: Array[Dictionary]) -> void:
	var problem: String = Media.book(offer, candidates[dropdown.get_selected()]["wrestler"])
	if problem != "":
		UIManager.show_toast(problem, true)
	else:
		UIManager.show_toast("%s will appear on %s in a week." % [offer["wrestler"], offer["outlet"]])
	_show_tab()


func _on_turn_down(offer: Dictionary) -> void:
	Media.decline(offer)
	_show_tab()


func _on_pull_out(offer: Dictionary) -> void:
	Media.cancel(offer)
	_show_tab()
