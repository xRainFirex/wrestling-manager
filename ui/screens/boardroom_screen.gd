extends Control

## Attach to BoardroomScreen root. Where the player sees how everyone around
## the promotion feels: the board (with its objectives and a verdict on your
## job security), then fans, TV network, venues, sponsors, roster and staff,
## plus a summary of the promotion and a feed of what's been moving things.
##
## All the numbers come from GameState.boardroom via the Boardroom logic
## class. Raw values are never shown - only tiers (Low ... Excellent), pip
## meters and Rising / Steady / Falling trends. A LOCKED-FRAME screen (see UITheme.locked_page) with four tabs, rebuilt by _build_boardroom():
##   Board & Objectives          - the board's confidence, job security and its objectives
##   Stakeholders / Confidence   - fans, TV network, venues, sponsors, roster and staff
##   Financial / Club Status     - the money, the state of the promotion and what has been moving things
## (Phase 62) Any open stakeholder CRISIS (Boardroom.get_open_crises) is shown as a red card at the top of the first two tabs: what
## happened, what they demand and how long is left. (Phase 70: fans, venues and staff crises too, with what they are doing to you and how
## the demand stands, plus an orange card for a failed one's lingering penalty.)

##   Fanbase                     - the fan segments (FanSegments): who your audience is, how each part of it feels and why
const TABS: Array[String] = ["Board & Objectives", "Stakeholders / Confidence", "Fanbase", "Financial / Club Status"]
## Each fan segment's colour (the audience-mix bar, the cards and the reactions feed).
## (Getters, not consts: the colours follow the Settings theme - UITheme.apply_palette.)
static var SEGMENT_COLORS: Dictionary:
	get: return {"hardcore": UITheme.RED, "casual": UITheme.BLUE, "families": UITheme.GREEN, "online": UITheme.PURPLE}
static var STATUS_COLORS: Dictionary:
	get: return {
	"met": UITheme.GREEN,
	"at_risk": UITheme.ORANGE,
	"failed": UITheme.RED,
	"pending": UITheme.TEXT_MUTED,
}
const STATUS_LABELS: Dictionary = {
	"met": "Met",
	"at_risk": "At Risk",
	"failed": "Failed",
	"pending": "Pending",
}

@onready var page: VBoxContainer = $Page

var _tab: String = TABS[0]
var _body: VBoxContainer = null


func _ready() -> void:
	_build_boardroom()


func _build_boardroom() -> void:
	if GameState.boardroom == null:
		var empty: Dictionary = UITheme.scroll_frame(page, "Boardroom")
		empty["content"].add_child(UITheme.label("No game in progress.", "Dim"))
		return
	_tab = UIManager.get_tab(scene_file_path, TABS[0])
	if not TABS.has(_tab):
		_tab = TABS[0]
	var frame: Dictionary = UITheme.rebuild_frame(page, "Boardroom", "Where you stand with everyone who matters at %s." % GameState.promotion.promotion_name, TABS, _tab, _on_tab_chosen)
	_body = frame["body"]
	_show_tab()


func _on_tab_chosen(tab_name: String) -> void:
	_tab = tab_name
	UIManager.set_tab(scene_file_path, tab_name)
	_show_tab()


func _show_tab() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var inner: VBoxContainer = UITheme.scroll_body(_body)
	inner.add_theme_constant_override("separation", 24)
	match _tab:
		"Board & Objectives":
			_add_crisis_cards(inner)
			inner.add_child(_build_board_card())
			inner.add_child(_build_roster_guidelines_card())
		"Stakeholders / Confidence":
			_add_crisis_cards(inner)
			inner.add_child(_build_stakeholder_grid())
		"Fanbase":
			inner.add_child(_build_audience_card())
			inner.add_child(_build_segment_grid())
			inner.add_child(_build_fan_reactions_card())
		"Financial / Club Status":
			inner.add_child(_build_finance_card())
			var bottom_row := HBoxContainer.new()
			bottom_row.add_theme_constant_override("separation", 24)
			var snapshot: Control = _build_snapshot_card()
			snapshot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bottom_row.add_child(snapshot)
			var developments: Control = _build_developments_card()
			developments.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			developments.size_flags_stretch_ratio = 1.5
			bottom_row.add_child(developments)
			inner.add_child(bottom_row)


## (Phase 62) One red card per open crisis: its name, the demand that averts it, and the days left. (Phase 70) Also what it is doing to you
## while it runs and how the demand stands today (Boardroom.describe_crisis_effect / describe_crisis_progress) - and an orange card for
## each penalty a failed crisis left behind (Boardroom.get_active_penalties).
func _add_crisis_cards(inner: VBoxContainer) -> void:
	for penalty in Boardroom.get_active_penalties():
		var penalty_card: PanelContainer = UITheme.card()
		penalty_card.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG_CARD, UITheme.RADIUS_PANEL, UITheme.ORANGE, 2, 26, 14))
		var penalty_column := VBoxContainer.new()
		penalty_column.add_theme_constant_override("separation", 4)
		penalty_card.add_child(penalty_column)
		var penalty_top := HBoxContainer.new()
		penalty_top.add_theme_constant_override("separation", 12)
		var penalty_title := UITheme.label(String(penalty["name"]), "H3")
		penalty_title.add_theme_color_override("font_color", UITheme.ORANGE)
		penalty_top.add_child(penalty_title)
		penalty_top.add_child(UITheme.badge("%s left" % UITheme.plural(int(penalty["days_left"]), "day"), UITheme.ORANGE))
		penalty_column.add_child(penalty_top)
		penalty_column.add_child(UITheme.label(String(penalty["text"]), "Dim"))
		inner.add_child(penalty_card)
	for crisis in Boardroom.get_open_crises():
		var card: PanelContainer = UITheme.card()
		card.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG_CARD, UITheme.RADIUS_PANEL, UITheme.RED, 2, 26, 18))
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		card.add_child(column)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		var title := UITheme.label(String(Boardroom.CRISIS_NAMES.get(crisis["kind"], "Crisis")), "H2")
		title.add_theme_color_override("font_color", UITheme.RED)
		top.add_child(title)
		var left := UITheme.badge(Boardroom.describe_time_left(crisis), UITheme.ORANGE)
		left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(left)
		column.add_child(top)
		var demand := UITheme.label(String(crisis["demand"]), "H3")
		demand.autowrap_mode = TextServer.AUTOWRAP_WORD
		demand.custom_minimum_size = Vector2(700, 0)
		column.add_child(demand)
		for line in [Boardroom.describe_crisis_effect(crisis), Boardroom.describe_crisis_progress(crisis)]:
			if String(line) == "":
				continue
			var detail := UITheme.label(String(line), "Dim")
			detail.autowrap_mode = TextServer.AUTOWRAP_WORD
			detail.custom_minimum_size = Vector2(700, 0)
			column.add_child(detail)
		# Or negotiate your way out (Boardroom.negotiate): settle it for money, or buy time once.
		var options_row := HFlowContainer.new()
		options_row.add_theme_constant_override("h_separation", 12)
		options_row.add_theme_constant_override("v_separation", 8)
		for option in Boardroom.get_negotiation_options(crisis):
			var button := Button.new()
			button.text = "%s (%s)" % [option["label"], UITheme.money(int(option["cost"]))] if int(option["cost"]) > 0 else String(option["label"])
			button.tooltip_text = String(option["text"]) + ("\n" + String(option["reason"]) if String(option["reason"]) != "" else "")
			button.disabled = not bool(option["available"])
			if option["id"] == "pay":
				UITheme.make_primary(button)
			button.pressed.connect(_negotiate.bind(crisis, String(option["id"])))
			options_row.add_child(button)
		if options_row.get_child_count() > 0:
			column.add_child(options_row)
		else:
			options_row.free()
		inner.add_child(card)


func _negotiate(crisis: Dictionary, option_id: String) -> void:
	var problem: String = Boardroom.negotiate(crisis, option_id)
	if problem != "":
		UIManager.show_toast(problem, true)
	else:
		UIManager.show_toast("Crisis settled." if option_id == "pay" else "You bought some time.")
		UIManager.request_topbar_refresh()
	_show_tab()


## The money at a glance (the details are on the Finances screen).
func _build_finance_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Finances")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 40)
	var balance: int = GameState.finances.balance
	tiles.add_child(UITheme.stat_tile("In the bank", UITheme.money(balance), UITheme.GREEN if balance >= 0 else UITheme.RED))
	tiles.add_child(UITheme.stat_tile("Monthly overheads", UITheme.money(Finances.get_monthly_fixed_costs()), UITheme.ORANGE))
	if Finances.has_month_history():
		var net: int = Finances.get_last_month_net()
		tiles.add_child(UITheme.stat_tile("Last month", "%s%s" % ["+" if net >= 0 else "-", UITheme.money(absi(net))], UITheme.GREEN if net >= 0 else UITheme.RED))
	else:
		tiles.add_child(UITheme.stat_tile("Last month", "No full month yet", UITheme.TEXT_MUTED))
	body.add_child(tiles)
	var link := Button.new()
	link.text = "Open Finances"
	link.pressed.connect(func(): UIManager.show_section("res://ui/screens/finances_screen.tscn"))
	body.add_child(link)
	return card

# --- The board -----------------------------------------------------------------

## The featured card: the board's confidence and verdict on the left, its
## five objectives on the right.
func _build_board_card() -> Control:
	var card: PanelContainer = UITheme.card("Hero")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 50)
	card.add_child(row)

	var tier_index: int = Boardroom.get_confidence_index("board")
	var tier_color: Color = UITheme.tier_color(tier_index)
	var security: Dictionary = Boardroom.get_job_security()

	# --- Left: confidence + job security ---
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.custom_minimum_size = Vector2(560, 0)
	left.add_child(UITheme.caption("The Board's confidence"))
	var tier_label := UITheme.label(GameState.get_confidence_tier(GameState.boardroom.confidence["board"]), "Display")
	tier_label.add_theme_color_override("font_color", tier_color)
	left.add_child(tier_label)
	left.add_child(UITheme.pip_meter(tier_index, tier_color))

	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 10)
	badges.add_child(_build_trend_badge(Boardroom.get_trend("board")))
	badges.add_child(UITheme.badge("Job security: %s" % security["label"], security["color"]))
	left.add_child(badges)

	var verdict := UITheme.label(Boardroom.get_comment("board"))
	verdict.autowrap_mode = TextServer.AUTOWRAP_WORD
	verdict.custom_minimum_size = Vector2(520, 0)
	left.add_child(verdict)
	var security_text := UITheme.label(security["text"], "Dim")
	security_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	security_text.custom_minimum_size = Vector2(520, 0)
	left.add_child(security_text)
	row.add_child(left)

	# --- Right: objectives ---
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(UITheme.caption("The board's objectives"))
	# Two columns, so the list fills the width of the card.
	var objective_grid := GridContainer.new()
	objective_grid.columns = 2
	objective_grid.add_theme_constant_override("h_separation", 50)
	objective_grid.add_theme_constant_override("v_separation", 16)
	for objective in Boardroom.get_objectives():
		var objective_row: Control = _build_objective_row(objective)
		objective_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		objective_grid.add_child(objective_row)
	right.add_child(objective_grid)
	row.add_child(right)

	return card


func _build_objective_row(objective: Dictionary) -> Control:
	var status: String = objective["status"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)

	var badge: Control = UITheme.badge(STATUS_LABELS[status], STATUS_COLORS[status])
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var badge_holder := HBoxContainer.new()
	badge_holder.custom_minimum_size = Vector2(130, 0)
	badge_holder.add_child(badge)
	row.add_child(badge_holder)

	var text_column := VBoxContainer.new()
	text_column.add_theme_constant_override("separation", 0)
	text_column.add_child(UITheme.label(objective["title"], "H3"))
	text_column.add_child(UITheme.label(objective["detail"], "Dim"))
	row.add_child(text_column)
	return row


# --- Stakeholders ---------------------------------------------------------------

## Fans, TV, venues, sponsors, roster and staff as cards, three across (the
## board has its own card above).
func _build_stakeholder_grid() -> Control:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	for stakeholder in Boardroom.STAKEHOLDERS:
		if stakeholder["id"] == "board":
			continue
		var card: Control = _build_stakeholder_card(stakeholder)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
	return grid


func _build_stakeholder_card(stakeholder: Dictionary) -> Control:
	var id: String = stakeholder["id"]
	var state: BoardroomState = GameState.boardroom
	var confidence_index: int = Boardroom.get_confidence_index(id)
	var reputation_index: int = Boardroom.get_reputation_index(id)
	var color: Color = UITheme.tier_color(confidence_index)

	var card: PanelContainer = UITheme.card("Card")
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	card.add_child(body)

	# Name + trend
	var name_row := HBoxContainer.new()
	var name_column := VBoxContainer.new()
	name_column.add_theme_constant_override("separation", 0)
	name_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_column.add_child(UITheme.label(stakeholder["name"], "H2"))
	name_column.add_child(UITheme.label(stakeholder["role"], "Small"))
	name_row.add_child(name_column)
	var trend_badge: Control = _build_trend_badge(Boardroom.get_trend(id))
	trend_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	name_row.add_child(trend_badge)
	body.add_child(name_row)

	# Confidence: tier word + pips
	body.add_child(UITheme.caption("Confidence"))
	var tier_label := UITheme.label(GameState.get_confidence_tier(state.confidence[id]), "H1")
	tier_label.add_theme_color_override("font_color", color)
	body.add_child(tier_label)
	body.add_child(UITheme.pip_meter(confidence_index, color))

	body.add_child(UITheme.kv(
		"Long-term reputation", GameState.get_reputation_tier(state.reputation[id]), UITheme.tier_color(reputation_index)
	))

	var comment := UITheme.label(Boardroom.get_comment(id))
	comment.autowrap_mode = TextServer.AUTOWRAP_WORD
	comment.custom_minimum_size = Vector2(420, 0)
	body.add_child(comment)

	body.add_child(UITheme.caption("Wants"))
	var wants := UITheme.label(stakeholder["wants"], "Dim")
	wants.autowrap_mode = TextServer.AUTOWRAP_WORD
	wants.custom_minimum_size = Vector2(420, 0)
	body.add_child(wants)
	return card


func _build_trend_badge(trend: int) -> Control:
	if trend > 0:
		return UITheme.badge("Rising", UITheme.GREEN)
	if trend < 0:
		return UITheme.badge("Falling", UITheme.RED)
	return UITheme.badge("Steady", UITheme.TEXT_DIM)


# --- Roster guidelines, facilities and board requests (phase 75) --------------------------------

## The board's roster guidelines against the roster as it is (Boardroom.check_roster_quotas) - green in line, orange over or under - with
## what a week outside them costs, the facilities you have, and the Board Requests button (BoardRequestPopup).
func _build_roster_guidelines_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Roster Guidelines & Composition")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)
	var report: Dictionary = Boardroom.check_roster_quotas()
	var intro := UITheme.label("What the board expects of the roster: enough workers, not too many expensive main eventers, a lower card to build from%s. Outside these for more than a week and it costs you the board's confidence every Monday." % (" and a women's division" if bool(Settings.get_value("womens_division")) else ""), "Dim")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	intro.custom_minimum_size = Vector2(700, 0)
	body.add_child(intro)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	for line in report["lines"]:
		var ok: bool = String(line["status"]) == "ok"
		var status := UITheme.badge("In line" if ok else ("Over quota" if String(line["status"]) == "over" else "Under quota"), UITheme.GREEN if ok else UITheme.ORANGE)
		status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(status)
		var text := UITheme.label(Boardroom.describe_quota_line(line), "H3" if not ok else "")
		if not ok:
			text.add_theme_color_override("font_color", UITheme.ORANGE)
		grid.add_child(text)
	body.add_child(grid)
	if int(report["severity"]) > 0:
		var cost := UITheme.label("As it stands this costs up to %s of board confidence a week (after a week's warning)." % UITheme.plural(int(report["severity"]), "point"), "Small")
		cost.add_theme_color_override("font_color", UITheme.ORANGE)
		body.add_child(cost)
	body.add_child(UITheme.label("Main eventers are wrestlers whose standing (ability, popularity and star power) is %d+; the lower card is under %d." % [int(Boardroom.get_star_standing()), int(Boardroom.get_opener_standing())], "Small"))

	body.add_child(UITheme.caption("Facilities"))
	var training: int = Boardroom.get_training_facility_level()
	var academy: int = Boardroom.get_academy_facility_level()
	body.add_child(UITheme.kv("Training", "%s (level %d) - %s" % [Boardroom.TRAINING_LEVEL_NAMES[training], training, Boardroom.describe_training_level(training)]))
	body.add_child(UITheme.kv("Academy", "%s (level %d) - %s" % [Boardroom.ACADEMY_LEVEL_NAMES[academy], academy, Boardroom.describe_academy_level(academy)]))
	body.add_child(UITheme.kv("Upkeep", "%s a month" % UITheme.money(Boardroom.get_facility_upkeep())))

	var requests := Button.new()
	requests.text = "Board Requests..."
	requests.tooltip_text = "Ask the owners for more roster places, a bigger star allowance, a staff slot, or better facilities."
	requests.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UITheme.make_primary(requests)
	requests.pressed.connect(_open_board_requests)
	body.add_child(requests)
	return card


func _open_board_requests(focus: String = "") -> void:
	var popup := BoardRequestPopup.new()
	add_child(popup)
	popup.decided.connect(func(_result): _show_tab())
	popup.open(focus)


# --- Fanbase (the fan segments - see FanSegments) ------------------------------------------

## Who your audience is: a bar split by each segment's share, a legend, and what their moods are doing to the money right now.
func _build_audience_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Your Audience")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var intro := UITheme.label("Your fans aren't one crowd. Each group wants different things from a show, and how they feel decides who buys tickets, merchandise and pay-per-views and who tunes in. Keep a group happy and it grows; neglect it and it drifts away.", "Dim")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	intro.custom_minimum_size = Vector2(900, 0)
	body.add_child(intro)

	# The mix: one bar, each segment's slice as wide as its share.
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 2)
	bar.custom_minimum_size = Vector2(0, 26)
	var legend := HFlowContainer.new()
	legend.add_theme_constant_override("h_separation", 24)
	for id in FanSegments.SEGMENTS:
		var share: float = FanSegments.get_share(id)
		var slice := ColorRect.new()
		slice.color = SEGMENT_COLORS[id]
		slice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slice.size_flags_stretch_ratio = maxf(share, 0.01)
		slice.tooltip_text = "%s: %d%% of your audience" % [FanSegments.segment_name(id), int(round(share * 100.0))]
		bar.add_child(slice)
		var key := UITheme.label("%s  %d%%" % [FanSegments.segment_name(id), int(round(share * 100.0))])
		key.add_theme_color_override("font_color", SEGMENT_COLORS[id])
		legend.add_child(key)
	body.add_child(bar)
	body.add_child(legend)

	# What the moods are worth.
	var effects := HFlowContainer.new()
	effects.add_theme_constant_override("h_separation", 12)
	effects.add_theme_constant_override("v_separation", 8)
	for entry in [["Ticket sales", FanSegments.get_attendance_multiplier(_typical_show())], ["Merchandise", FanSegments.get_merch_multiplier()],
			["PPV buys", FanSegments.get_ppv_multiplier()], ["TV ratings", FanSegments.get_tv_multiplier()]]:
		var percent: int = int(round((float(entry[1]) - 1.0) * 100.0))
		effects.add_child(UITheme.badge("%s %s%d%%" % [entry[0], "+" if percent >= 0 else "", percent], UITheme.GREEN if percent > 0 else (UITheme.RED if percent < 0 else UITheme.TEXT_DIM)))
	body.add_child(UITheme.caption("What their mood is doing to your income"))
	body.add_child(effects)
	return card


## A stand-in TV show for the ticket-sales figure (attendance weights differ by show type).
func _typical_show() -> Show:
	var probe := Show.new()
	probe.show_type = "TV Show"
	return probe


## One card per segment, two across: who they are, how they feel (a word, a bar and the last swing), their share and what they want.
func _build_segment_grid() -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	for id in FanSegments.SEGMENTS:
		var card: PanelContainer = UITheme.card("Card")
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation", 8)
		card.add_child(body)
		var mood: int = FanSegments.get_mood(id)
		var name_row := HBoxContainer.new()
		var name_label := UITheme.label(FanSegments.segment_name(id), "H2")
		name_label.add_theme_color_override("font_color", SEGMENT_COLORS[id])
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_row.add_child(name_label)
		var last: int = FanSegments.get_last_change(id)
		var trend: Control = _build_trend_badge(signi(last) if absi(last) >= 1 else 0)
		trend.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		name_row.add_child(trend)
		body.add_child(name_row)
		body.add_child(UITheme.label(String(FanSegments.INFO[id]["blurb"]), "Small"))
		var mood_row := HBoxContainer.new()
		mood_row.add_theme_constant_override("separation", 14)
		var mood_label := UITheme.label(FanSegments.describe_mood(mood), "H1")
		mood_label.add_theme_color_override("font_color", UITheme.stat_color(mood))
		mood_label.custom_minimum_size = Vector2(170, 0)
		mood_row.add_child(mood_label)
		var bar: ProgressBar = UITheme.stat_bar(mood, 260)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mood_row.add_child(bar)
		body.add_child(mood_row)
		body.add_child(UITheme.kv("Share of your audience", "%d%%" % int(round(FanSegments.get_share(id) * 100.0)), SEGMENT_COLORS[id]))
		body.add_child(UITheme.caption("Wants"))
		var wants := UITheme.label(String(FanSegments.INFO[id]["wants"]), "Dim")
		wants.autowrap_mode = TextServer.AUTOWRAP_WORD
		wants.custom_minimum_size = Vector2(420, 0)
		body.add_child(wants)
		grid.add_child(card)
	return grid


## The latest things that moved a segment, newest first.
func _build_fan_reactions_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Recent Fan Reactions")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)
	var entries: Array = FanSegments.get_log(10)
	if entries.is_empty():
		body.add_child(UITheme.label("Nothing yet. Run a show and see how each part of your audience takes it.", "Dim"))
		return card
	for entry in entries:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var badge_holder := HBoxContainer.new()
		badge_holder.custom_minimum_size = Vector2(190, 0)
		var badge: Control = UITheme.badge(String(FanSegments.INFO[entry["segment"]]["short"]), SEGMENT_COLORS[entry["segment"]])
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge_holder.add_child(badge)
		row.add_child(badge_holder)
		var text_column := VBoxContainer.new()
		text_column.add_theme_constant_override("separation", 0)
		text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var text_label := UITheme.label(String(entry["text"]))
		text_label.add_theme_color_override("font_color", UITheme.TEXT if entry["good"] else UITheme.ORANGE)
		text_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		text_label.custom_minimum_size = Vector2(600, 0)
		text_column.add_child(text_label)
		text_column.add_child(UITheme.label(String(entry["date"]), "Small"))
		row.add_child(text_column)
		body.add_child(row)
	return card


# --- Snapshot & developments ------------------------------------------------------

## The facts the board looks at, in one place.
func _build_snapshot_card() -> Control:
	var state: BoardroomState = GameState.boardroom
	var today: int = GameState.get_total_days_elapsed()
	var card: PanelContainer = UITheme.titled_card("State of the Promotion")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 10)

	var shows_recent: int = Boardroom.count_within(state.completed_show_days, today, Boardroom.RECENT_DAYS)
	body.add_child(UITheme.kv("Shows run (90 days)", str(shows_recent)))

	if state.show_ratings.is_empty():
		body.add_child(UITheme.kv("Recent show rating", "-", UITheme.TEXT_DIM))
	else:
		var recent: Array[float] = state.show_ratings.slice(-5)
		body.add_child(UITheme.kv("Recent show rating", MatchEngine.format_star_rating(Boardroom.average(recent)), UITheme.GOLD))

	var cancelled: int = Boardroom.count_within(state.cancelled_show_days, today, Boardroom.RECENT_DAYS)
	body.add_child(UITheme.kv("Shows cancelled (90 days)", str(cancelled), UITheme.RED if cancelled > 0 else UITheme.TEXT))
	body.add_child(UITheme.kv("Days since last show", str(today - state.last_show_day)))

	var active_titles: int = 0
	var vacant_titles: int = 0
	for title in GameState.titles:
		if title.is_active:
			active_titles += 1
			if title.is_vacant:
				vacant_titles += 1
	body.add_child(UITheme.kv(
		"Championships", "%d active, %d vacant" % [active_titles, vacant_titles],
		UITheme.ORANGE if vacant_titles > 0 else UITheme.TEXT
	))

	if not GameState.roster.is_empty():
		var top_draw: Wrestler = GameState.roster[0]
		var morale_total: float = 0.0
		var injured: int = 0
		for w in GameState.roster:
			if w.popularity > top_draw.popularity:
				top_draw = w
			morale_total += w.morale
			if w.is_injured:
				injured += 1
		body.add_child(UITheme.kv("Top draw", top_draw.wrestler_name, UITheme.GOLD_LIGHT))
		var average_morale: int = int(round(morale_total / GameState.roster.size()))
		body.add_child(UITheme.kv(
			"Locker room morale", GameState.get_reputation_tier(average_morale),
			UITheme.tier_color(GameState.get_tier_index(average_morale))
		))
		body.add_child(UITheme.kv(
			"Injured", "%d of %d" % [injured, GameState.roster.size()],
			UITheme.RED if injured > 0 else UITheme.TEXT
		))
	return card


## The most recent things that moved someone's confidence, newest first.
func _build_developments_card() -> Control:
	var card: PanelContainer = UITheme.titled_card("Recent Developments")
	var body: VBoxContainer = UITheme.card_body(card)
	body.add_theme_constant_override("separation", 12)

	var log: Array[Dictionary] = GameState.boardroom.log
	if log.is_empty():
		var empty := UITheme.label("Nothing to report yet. Run a show and see how everyone reacts.", "Dim")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD
		empty.custom_minimum_size = Vector2(520, 0)
		body.add_child(empty)
		return card

	for i in range(log.size() - 1, maxi(log.size() - 9, -1), -1):
		body.add_child(_build_log_row(log[i]))
	return card


func _build_log_row(entry: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)

	var good: bool = entry["good"]
	var color: Color = UITheme.GREEN if good else UITheme.RED
	var stakeholder_name: String = String(entry["stakeholder"]).capitalize()
	for stakeholder in Boardroom.STAKEHOLDERS:
		if stakeholder["id"] == entry["stakeholder"]:
			stakeholder_name = stakeholder["name"]
	var badge_holder := HBoxContainer.new()
	badge_holder.custom_minimum_size = Vector2(190, 0)
	var badge: Control = UITheme.badge(stakeholder_name, color)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_holder.add_child(badge)
	row.add_child(badge_holder)

	var text_column := VBoxContainer.new()
	text_column.add_theme_constant_override("separation", 0)
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var text_label := UITheme.label(entry["text"])
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	text_label.custom_minimum_size = Vector2(380, 0)
	text_column.add_child(text_label)
	text_column.add_child(UITheme.label(entry["date"], "Small"))
	row.add_child(text_column)
	return row
