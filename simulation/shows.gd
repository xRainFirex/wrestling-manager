extends RefCounted
class_name Shows

## The rules for WEEKLY SERIES and RUNNING TIME - pure logic, no UI.
##
## A weekly show ("Monday Night Warfare") is a ShowSeries plus its episodes, which are
## ordinary Show resources in GameState.events. Nobody has to schedule episode after
## episode: ensure_upcoming() keeps the next EPISODES_AHEAD of every active series on the
## calendar, and it runs every day. A series stays alive until you end it.
##
## Called from:
## - GameState.advance_day()                    -> daily_update()
## - GameState.start_new_game()                 -> start_series_for_deals()
## - Finances.sign_tv_deal() / a deal ending    -> start_series_for_deals() / on_deal_ended()
## - the Events screen (scheduling and the Series tab) -> check_*(), create_series(), end_series()
## - the event screen when a show is run        -> get_timing() / apply_timing()
##
## RUNNING TIME. Every kind of show has a running time it is meant to fill (RUNTIME). Every
## match and segment takes minutes (the "minutes" key, or a default from its format /
## kind). A show that airs too little leaves dead air (the fans and, on TV, the network notice); one that airs
## too much costs overtime and upsets the board and the fans. Both are punished hard (get_timing_penalty) - and the player is told first:
## the event page's Running Time bar, a warning before Run Show, and an inbox heads-up (_warn_about_timing) all quote the same cost.

## How many future episodes of each series are kept on the calendar.
const EPISODES_AHEAD: int = 4

## (2026-10-11) A completed show keeps its full report for this long; after that archive_old_shows condenses it (see there).
const REPORT_DETAIL_DAYS: int = 120
## The report keys an archived show drops: the crowd curve, pacing notes, narrative, fan-segment reactions and standouts. It keeps the crowd
## summary, MVP and lowlight (the events table, the Home screen and the archive read those), and every match and segment with its result.
const ARCHIVED_REPORT_KEYS: Array[String] = ["curve", "pacing", "narrative", "fan_reactions", "standouts"]


## Monthly: condenses every completed show older than REPORT_DETAIL_DAYS - its report loses ARCHIVED_REPORT_KEYS (report["archived"] is set)
## and its matches their per-wrestler "wear_summary". The detailed write-up of a show from months ago is rarely read, and it was a third of
## a long game's save (the multi-year stress test: 1.1 MB of a Global save's 3.6 MB of shows after two years).
static func archive_old_shows() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for show in GameState.events:
		if not show.is_completed or today - show.scheduled_total_days < REPORT_DETAIL_DAYS or bool(show.report.get("archived", false)):
			continue
		for key in ARCHIVED_REPORT_KEYS:
			show.report.erase(key)
		show.report["archived"] = true
		for match_data in show.matches:
			match_data.erase("wear_summary")

## Show types that can repeat every week without a TV deal (TV Shows repeat because the deal says so).
const WEEKLY_TYPES: Array[String] = ["House Show", "Web Show"]

## The running time (minutes) each kind of show should fill.
const RUNTIME: Dictionary = {
	"Web Show": {"min": 30, "max": 60},
	"House Show": {"min": 60, "max": 90},
	"TV Show": {"min": 120, "max": 180},
	"PPV": {"min": 180, "max": 240},
	"Main Event": {"min": 90, "max": 150},
}
const DEFAULT_RUNTIME: Dictionary = {"min": 60, "max": 120}
## A small promotion's shows are shorter (an Independent's roster of ten or so can't fill a 60-minute house show week after week once
## wear and rest bite - found by the three-year stress test). Multiplies both ends of RUNTIME.
const TIER_RUNTIME_SCALE: Dictionary = {"Independent": 0.75}

## How long a match of each format usually runs when you don't say otherwise.
const MATCH_MINUTES: Dictionary = {
	"Singles": 10, "Tag Team": 12, "Six-Man Tag": 14, "Eight-Man Tag": 15, "Ten-Man Tag": 16,
	"2-on-1 Handicap": 8, "3-on-1 Handicap": 8, "3-on-2 Handicap": 9, "4-on-3 Handicap": 10,
	"Triple Threat": 12, "Fatal Four-Way": 13, "Five-Way": 14, "Six-Way": 14,
	"Triple Threat Tag": 14, "Fatal Four-Way Tag": 15, "Triple Threat Six-Man": 16,
	"Battle Royal": 15, "Royal Rumble": 45, "Gauntlet": 20,
	"Elimination Chamber": 25, "War Games": 30,
}
const DEFAULT_MATCH_MINUTES: int = 10
## A title match gets a little longer.
const TITLE_MATCH_MINUTES: int = 3
## How long a segment usually runs, by kind.
const SEGMENT_MINUTES: Dictionary = {"Promo": 6, "Interview": 4, "Confrontation": 5, "Ambush": 4, "Turn": 7, "Reveal": 6, "Post-Match Beatdown": 3, "Run-In Save": 3, "Staredown": 2, "Group Promo": 8}
const DEFAULT_SEGMENT_MINUTES: int = 5
## What the minutes spinners allow.
const MIN_MINUTES: int = 2
const MAX_MINUTES: int = 90

## A show with less than this fraction of its minimum airs "short": that is dead air, and it hurts.
const SHORT_FRACTION: float = 0.85
## Over the maximum by more than this fraction upsets the board and the fans (and on TV the network) as well as costing overtime; within
## it, only the overtime.
const OVER_TOLERANCE: float = 0.05
## Running-time penalties (see get_timing_penalty - the same numbers are shown on the event page, in the Run Show warning and in the
## inbox heads-up before they are charged): confidence points for a LIGHT card (a little under), for a SHORT one (dead air) and for an
## OVERRUN, each growing with how far out it is; and on TV the network docks this share of the episode fee per unit of shortfall / overrun.
const LIGHT_BASE: float = 1.0
const LIGHT_PER_SHORTFALL: float = 20.0
const SHORT_BASE: float = 4.0
const SHORT_PER_SHORTFALL: float = 30.0
const SHORT_MAX: int = 20
const OVER_BASE: float = 2.0
const OVER_PER_EXCESS: float = 25.0
const OVER_MAX: int = 15
const TV_DOCK_PER_SHORTFALL: float = 1.5
const TV_DOCK_PER_EXCESS: float = 1.0
## Overtime (a share of the show's production cost) per unit of overrun, and its cap.
const OVERTIME_PER_EXCESS: float = 1.5
const OVERTIME_MAX: float = 0.75
## Heads-up (daily_update): an upcoming show whose card is short or over gets an inbox warning this many days before, and again on the day.
const TIMING_WARNING_DAYS: int = 3


# --- Running time ------------------------------------------------------------------------

## {"min": int, "max": int} - what a show of this type should fill (shorter for a small promotion - TIER_RUNTIME_SCALE).
static func get_runtime(show_type: String) -> Dictionary:
	var runtime: Dictionary = RUNTIME.get(show_type, DEFAULT_RUNTIME)
	var tier: String = GameState.promotion.tier if GameState.promotion != null else ""
	var scale: float = float(TIER_RUNTIME_SCALE.get(tier, 1.0))
	if scale == 1.0:
		return runtime
	return {"min": int(round(int(runtime["min"]) * scale)), "max": int(round(int(runtime["max"]) * scale))}


## (Phase 90) SHOW LENGTH. A weekly series can have a set length (ShowSeries.runtime_minutes): a TV show's is its deal's slot, negotiated with
## the network (Finances.TV_LENGTHS, by the promotion's size); a House Show's or a Web Show's is the promotion's choice within
## SERIES_LENGTH_RANGE (a web series on a streaming platform can run as long as you like - up to five hours). The window an episode must
## fill (RUNTIME_WINDOW, as fractions of the length): a TV slot can't overrun at all but may run a little light; a house show has some
## give either way; a streaming show has plenty.
const RUNTIME_WINDOW: Dictionary = {
	"TV Show": {"min": 0.85, "max": 1.0},
	"House Show": {"min": 0.85, "max": 1.15},
	"Web Show": {"min": 0.7, "max": 1.3},
}
const DEFAULT_RUNTIME_WINDOW: Dictionary = {"min": 0.85, "max": 1.1}
## The lengths (minutes, in LENGTH_STEP steps) a House or Web series can be set to.
const SERIES_LENGTH_RANGE: Dictionary = {"House Show": [30, 240], "Web Show": [15, 300]}
const LENGTH_STEP: int = 15


## (Phase 90) The window a show must fill: its series' set length re-rated by RUNTIME_WINDOW, or - with no set length (a one-off show, a
## series left at "usual", a TV deal from before phase 90) - get_runtime for its type.
static func get_show_runtime(show: Show) -> Dictionary:
	var series: ShowSeries = find_series(show.series_name) if show != null and show.series_name != "" else null
	if series != null and series.runtime_minutes > 0:
		return get_window(show.show_type, series.runtime_minutes)
	return get_runtime(show.show_type if show != null else "")


## {"min", "max"} for a show of `show_type` set to `minutes`.
static func get_window(show_type: String, minutes: int) -> Dictionary:
	var window: Dictionary = RUNTIME_WINDOW.get(show_type, DEFAULT_RUNTIME_WINDOW)
	return {"min": int(round(minutes * float(window["min"]))), "max": int(round(minutes * float(window["max"])))}


## "90 minutes (fill 77-90)" / "Usual (120-180 minutes)" - a series' length in words.
static func describe_series_length(series: ShowSeries) -> String:
	if series.runtime_minutes <= 0:
		var usual: Dictionary = get_runtime(series.show_type)
		return "Usual (%d-%d minutes)" % [int(usual["min"]), int(usual["max"])]
	var window: Dictionary = get_window(series.show_type, series.runtime_minutes)
	return "%d minutes (fill %d-%d)" % [series.runtime_minutes, int(window["min"]), int(window["max"])]


static func get_default_match_minutes(format_name: String, is_title_match: bool) -> int:
	return int(MATCH_MINUTES.get(format_name, DEFAULT_MATCH_MINUTES)) + (TITLE_MATCH_MINUTES if is_title_match else 0)


## Minutes a booked match takes. Older matches without the key use the default.
static func get_match_minutes(match_data: Dictionary) -> int:
	return int(match_data.get("minutes", get_default_match_minutes(String(match_data.get("type", "Singles")), bool(match_data.get("is_title_match", false)))))


static func get_segment_minutes(segment: Dictionary) -> int:
	return int(segment.get("minutes", SEGMENT_MINUTES.get(String(segment.get("kind", "")), DEFAULT_SEGMENT_MINUTES)))


static func default_segment_minutes(kind: String) -> int:
	return int(SEGMENT_MINUTES.get(kind, DEFAULT_SEGMENT_MINUTES))


## How much airtime a show's card fills, against what it should:
## {"booked", "min", "max", "status"}. Before the show runs, everything booked counts; once it has run,
## matches and segments that fell through don't. status is "good" (in the range), "light" (a little
## under), "short" (dead air) or "over" (past the maximum).
static func get_timing(show: Show) -> Dictionary:
	var booked: int = 0
	for match_data in show.matches:
		# A dark match airs before the broadcast: it takes none of the show's running time.
		if not String(match_data["result"]).begins_with("Match cancelled") and not CardFlow.is_dark(match_data):
			# (Phase 80) ...plus whatever happens before the bell (PreMatch).
			booked += get_match_minutes(match_data) + PreMatch.get_minutes(match_data)
	for segment in show.segments:
		if not String(segment["result"]).begins_with("Segment cancelled"):
			booked += get_segment_minutes(segment)
	# (Phase 90) The series' own length when it has one.
	var runtime: Dictionary = get_show_runtime(show)
	var minimum: int = int(runtime["min"])
	var maximum: int = int(runtime["max"])
	var status: String = "good"
	if booked > maximum:
		status = "over"
	elif float(booked) < minimum * SHORT_FRACTION:
		status = "short"
	elif booked < minimum:
		status = "light"
	return {"booked": booked, "min": minimum, "max": maximum, "status": status}


## Overtime for a card that runs past its slot, as a fraction of the show's production cost (0 if it fits).
static func get_overtime(show: Show) -> float:
	return float(get_timing_penalty(show)["overtime"])


## What this card's running time will cost if it runs as booked (and what apply_timing charges): {"status", "booked", "min", "max",
## "fans", "tv", "board" (confidence points lost), "fine" (money the network docks off the episode fee - TV only), "overtime" (a share of
## production cost), "consequences" (the cost in words, "" when there is none)}.
## - light (under the minimum, but within SHORT_FRACTION): a small hit to the fans (and the network on TV, else the board).
## - short (dead air): SHORT_BASE + SHORT_PER_SHORTFALL x the shortfall (at most SHORT_MAX) off the fans and the network (on TV - who also
##   dock TV_DOCK_PER_SHORTFALL x the shortfall of the episode fee) or the board.
## - over: overtime always; beyond OVER_TOLERANCE, OVER_BASE + OVER_PER_EXCESS x the overrun (at most OVER_MAX) off the board, half that
##   off the fans, and on TV the same off the network, who dock TV_DOCK_PER_EXCESS x the overrun of the fee for cutting away.
static func get_timing_penalty(show: Show, timing: Dictionary = {}) -> Dictionary:
	if timing.is_empty():
		timing = get_timing(show)
	var booked: int = int(timing["booked"])
	var minimum: int = int(timing["min"])
	var maximum: int = int(timing["max"])
	var status: String = String(timing["status"])
	var is_tv: bool = show.show_type == "TV Show"
	var fee: int = int(Finances.get_tv_deal(show.tv_deal_id).get("fee_per_episode", 0)) if is_tv and show.tv_deal_id != "" else 0
	var result: Dictionary = {"status": status, "booked": booked, "min": minimum, "max": maximum, "fans": 0, "tv": 0, "board": 0, "fine": 0, "overtime": 0.0, "consequences": ""}
	match status:
		"light", "short":
			var shortfall: float = clampf((minimum - booked) / float(minimum), 0.0, 1.0)
			var points: int = 0
			if status == "light":
				points = maxi(int(round(LIGHT_BASE + shortfall * LIGHT_PER_SHORTFALL)), 1)
			else:
				points = clampi(int(round(SHORT_BASE + shortfall * SHORT_PER_SHORTFALL)), int(SHORT_BASE), SHORT_MAX)
				if is_tv:
					result["fine"] = int(round(fee * clampf(shortfall * TV_DOCK_PER_SHORTFALL, 0.0, 1.0)))
			result["fans"] = points
			if is_tv:
				result["tv"] = points
			else:
				result["board"] = maxi(int(round(points / 2.0)), 1)
		"over":
			var excess: float = (booked - maximum) / float(maximum)
			result["overtime"] = clampf(excess * OVERTIME_PER_EXCESS, 0.0, OVERTIME_MAX)
			if excess > OVER_TOLERANCE:
				var points: int = clampi(int(round(OVER_BASE + excess * OVER_PER_EXCESS)), int(OVER_BASE), OVER_MAX)
				result["board"] = points
				result["fans"] = maxi(int(round(points / 2.0)), 1)
				if is_tv:
					result["tv"] = points
					result["fine"] = int(round(fee * clampf(excess * TV_DOCK_PER_EXCESS, 0.0, 1.0)))
	result["consequences"] = _describe_penalty(result, is_tv)
	return result


## "fan confidence -18, network confidence -18, and the network docks $52,000 off the episode fee" ("" for none).
static func _describe_penalty(penalty: Dictionary, is_tv: bool) -> String:
	var parts: Array[String] = []
	if int(penalty["fans"]) > 0:
		parts.append("fan confidence -%d" % int(penalty["fans"]))
	if int(penalty["tv"]) > 0:
		parts.append("network confidence -%d" % int(penalty["tv"]))
	if int(penalty["board"]) > 0:
		parts.append("board confidence -%d" % int(penalty["board"]))
	if float(penalty["overtime"]) > 0.0:
		parts.append("overtime of %d%% on production costs" % int(round(float(penalty["overtime"]) * 100.0)))
	if int(penalty["fine"]) > 0:
		parts.append("the network docks %s off the episode fee" % UITheme.money(int(penalty["fine"])))
	elif is_tv and String(penalty["status"]) == "short":
		parts.append("the network may dock the episode fee")
	if parts.is_empty():
		return ""
	if parts.size() == 1:
		return parts[0]
	return ", ".join(PackedStringArray(parts.slice(0, parts.size() - 1))) + " and " + parts[-1]


## The running-time problem in one line for a warning ("" when the card is in range): "56 minutes short of the 120 a TV Show must fill" /
## "25 minutes over its 180-minute slot" / "8 minutes under the 120 a TV Show should fill".
static func describe_timing_problem(show: Show, timing: Dictionary = {}) -> String:
	if timing.is_empty():
		timing = get_timing(show)
	var booked: int = int(timing["booked"])
	match String(timing["status"]):
		"light":
			return "%d minutes under the %d a %s should fill" % [int(timing["min"]) - booked, int(timing["min"]), show.show_type]
		"short":
			return "%d minutes short of the %d a %s must fill - that is dead air" % [int(timing["min"]) - booked, int(timing["min"]), show.show_type]
		"over":
			return "%d minutes over its %d-minute slot" % [booked - int(timing["max"]), int(timing["max"])]
	return ""


## The show has just been run: charges what the running time cost (get_timing_penalty) - the confidence hits (Boardroom), the network's
## docked fee - files the outcome on the Show (runtime_report) and returns {"status", "note", "extra_production"} - the last is the
## overtime, as a fraction of the show's production cost, to pass to Finances.record_show().
static func apply_timing(show: Show) -> Dictionary:
	var penalty: Dictionary = get_timing_penalty(show)
	var booked: int = int(penalty["booked"])
	var minimum: int = int(penalty["min"])
	var maximum: int = int(penalty["max"])
	var status: String = String(penalty["status"])
	var note: String = "%d minutes on air - right on target." % booked
	var network: String = String(Finances.get_tv_deal(show.tv_deal_id).get("network", "The network")) if show.tv_deal_id != "" else "The network"

	match status:
		"light":
			note = "%d minutes on air, a little under the %d minutes the show should fill." % [booked, minimum]
		"short":
			note = "Dead air: only %d minutes on air against the %d a %s should fill." % [booked, minimum, show.show_type]
		"over":
			note = "Overran: %d minutes against a %d-minute slot, so overtime was charged." % [booked, maximum]
	if int(penalty["fans"]) > 0:
		Boardroom.record_hit("fans", int(penalty["fans"]), ("Fans tired of %s running long." if status == "over" else "Fans felt short-changed by %s (%d minutes).") % ([show.show_name] if status == "over" else [show.show_name, booked]))
	if int(penalty["tv"]) > 0:
		Boardroom.record_hit("tv", int(penalty["tv"]), ("The network had to cut away from %s." if status == "over" else "The network was left with dead air on %s.") % show.show_name)
	if int(penalty["board"]) > 0:
		Boardroom.record_hit("board", int(penalty["board"]), ("%s ran well over its time." if status == "over" else "The board disliked the thin card at %s.") % show.show_name)
	if int(penalty["fine"]) > 0:
		Finances.record_expense("Penalties", int(penalty["fine"]), "%s docked %s - %s" % [network, show.show_name, "dead air" if status == "short" else "overran its slot"])
	if String(penalty["consequences"]) != "":
		note += " It cost you: %s." % String(penalty["consequences"])
		# (The result's message mentions it too; this is the network's / production's own complaint, so it can't be missed.)
		Inbox.post("Shows", ("%s overran its slot" if status == "over" else "%s came up short") % show.show_name,
			"%s\n\n%s" % [note, "Keep the card inside the running time shown on the event page (the Running Time bar) - you'll get a warning before you run a card that is out of range."],
			"event:%s" % show.show_name, "timing:%s" % show.show_name, network if int(penalty["tv"]) > 0 else "")

	show.runtime_report = {"booked": booked, "min": minimum, "max": maximum, "status": status, "note": note}
	return {"status": status, "note": note, "extra_production": float(penalty["overtime"])}


## Heads-up (daily_update): each show on the calendar within TIMING_WARNING_DAYS whose card is out of range gets one warning then, and
## another on the day itself, with what it will cost.
static func _warn_about_timing() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for show in GameState.events:
		if show.is_completed or show.is_cancelled:
			continue
		var days_left: int = show.scheduled_total_days - today
		if days_left < 0 or days_left > TIMING_WARNING_DAYS:
			continue
		var penalty: Dictionary = get_timing_penalty(show)
		var status: String = String(penalty["status"])
		if status == "good":
			continue
		var when: String = "tonight" if days_left == 0 else ("tomorrow" if days_left == 1 else "in %d days" % days_left)
		var key: String = "timing_warn:%s:%s" % [show.show_name, "day" if days_left == 0 else "ahead"]
		var body: String = "%s is on %s and its card is %s (%d minutes booked; it should run %d-%d).\n\nIf it runs like this: %s.\n\n%s" % [
			show.show_name, when, describe_timing_problem(show), int(penalty["booked"]), int(penalty["min"]), int(penalty["max"]), String(penalty["consequences"]),
			"Add matches or segments, or lengthen what's there." if status != "over" else "Shorten matches or take something off the card."]
		Inbox.post("Shows", "%s: card %s" % [show.show_name, "too long" if status == "over" else ("too short" if status == "short" else "a little light")],
			body, "event:%s" % show.show_name, key)


# --- Weekly series -----------------------------------------------------------------------

static func find_series(series_name: String) -> ShowSeries:
	for series in GameState.show_series:
		if series.series_name == series_name:
			return series
	return null


## The active series airing a TV deal's show, or null.
static func get_series_for_deal(deal_id: String) -> ShowSeries:
	for series in GameState.show_series:
		if series.active and series.tv_deal_id == deal_id and deal_id != "":
			return series
	return null


static func get_active_series() -> Array[ShowSeries]:
	var result: Array[ShowSeries] = []
	for series in GameState.show_series:
		if series.active:
			result.append(series)
	return result


## Episodes of a series that are still to be run, soonest first.
static func get_upcoming(series: ShowSeries) -> Array[Show]:
	var result: Array[Show] = []
	for show in GameState.events:
		if show.series_name == series.series_name and not show.is_completed and not show.is_cancelled:
			result.append(show)
	result.sort_custom(func(a: Show, b: Show): return a.scheduled_total_days < b.scheduled_total_days)
	return result


## (2026-10-11) Shows 1 to `max_days` days away with nothing on the card (no matches or segments; not a taped episode waiting to air),
## soonest first - what the Inbox's empty-card warning (Inbox.EMPTY_CARD_WARN_DAYS) and the top bar's amber note both go by. Today's show
## isn't one: on its day the sim button already stops at "Go to Show".
static func get_unbooked_soon(max_days: int) -> Array[Show]:
	var today: int = GameState.get_total_days_elapsed()
	var result: Array[Show] = []
	for show in GameState.events:
		var days_left: int = show.scheduled_total_days - today
		if show.is_completed or show.is_cancelled or show.broadcast_pending or days_left < 1 or days_left > max_days:
			continue
		if show.matches.is_empty() and show.segments.is_empty():
			result.append(show)
	result.sort_custom(func(a: Show, b: Show): return a.scheduled_total_days < b.scheduled_total_days)
	return result


## Starts a weekly series and puts its first episodes on the calendar.
static func create_series(series_name: String, show_type: String, weekday: int, brand: String = "Unassigned", tv_deal_id: String = "", venue: String = "", region: String = "") -> ShowSeries:
	var series := ShowSeries.new()
	series.series_name = series_name
	series.show_type = show_type
	series.weekday = weekday
	series.brand = brand
	series.tv_deal_id = tv_deal_id
	series.venue = venue
	series.region = region
	GameState.show_series.append(series)
	ensure_upcoming()
	return series


## Gives every TV deal that has no weekly show its series (a signed deal, or the starting one).
static func start_series_for_deals() -> void:
	if GameState.finances == null:
		return
	for deal in GameState.finances.tv_deals:
		if get_series_for_deal(deal["id"]) == null:
			var series: ShowSeries = create_series(deal["show_name"], "TV Show", int(deal["weekday"]), "Unassigned", deal["id"])
			# (Phase 90) The slot's length, as the deal says (0 for a deal from before lengths were negotiated: the usual range).
			series.runtime_minutes = int(deal.get("runtime", 0))


## Ends a series. Its coming episodes come off the calendar (no penalty - see
## Finances.check_tv_deliveries for what a TV network makes of it).
static func end_series(series: ShowSeries) -> void:
	series.active = false
	for show in get_upcoming(series):
		GameState.events.erase(show)
		if GameState.selected_event == show:
			GameState.selected_event = null


# --- (Phase 90) Editing a series (the Series tab's settings - SeriesSettingsPopup) ---------------------------------
#
# Every change returns "" or why it can't be made, and changes nothing when it can't. A TV series' night and length belong to its network:
# they change only through Finances.renegotiate_tv_deal, which calls move_series_night / set_series_runtime once the network agrees.

## Renames the series, its TV deal and its episodes still to come ("Old - Ep 7" -> "New - Ep 7"); every episode, run or not, stays part of it.
static func rename_series(series: ShowSeries, new_name: String) -> String:
	var clean: String = new_name.strip_edges()
	if clean == series.series_name:
		return ""
	var problem: String = Finances.check_show_name(clean)
	if problem != "":
		return problem
	var old_name: String = series.series_name
	for show in GameState.events:
		if show.series_name != old_name:
			continue
		show.series_name = clean
		if not show.is_completed and show.show_name.begins_with(old_name + " - "):
			show.show_name = clean + show.show_name.substr(old_name.length())
	series.series_name = clean
	var deal: Dictionary = Finances.get_tv_deal(series.tv_deal_id)
	if not deal.is_empty():
		deal["show_name"] = clean
	return ""


## The dates the series' episodes still to come would move to on `weekday`, in order: each the first `weekday` on or after the day before it
## plus a week (and never before tomorrow), at most six days from where it was. [] if nothing is to come.
static func get_moved_dates(series: ShowSeries, weekday: int) -> Array[int]:
	var dates: Array[int] = []
	var earliest: int = GameState.get_total_days_elapsed() + 1
	for show in get_upcoming(series):
		var day: int = maxi(earliest, show.scheduled_total_days - 6)
		day += posmod(weekday - posmod(day, 7), 7)
		dates.append(day)
		earliest = day + 7
	return dates


## "" if the series can move to `weekday`: no other weekly show that night, no taped episode waiting to air, and nothing else on the calendar
## where its episodes would land.
static func check_series_night(series: ShowSeries, weekday: int) -> String:
	if weekday < 0 or weekday > 6:
		return "Pick a day of the week."
	if weekday == series.weekday:
		return "It is already on %ss." % GameState.WEEKDAY_NAMES[weekday]
	for other in get_active_series():
		if other != series and other.weekday == weekday:
			return "%s already airs every %s." % [other.series_name, GameState.WEEKDAY_NAMES[weekday]]
	var upcoming: Array[Show] = get_upcoming(series)
	for show in upcoming:
		if show.is_taped or show.broadcast_pending:
			return "%s has been taped already - move the night once it has aired." % show.show_name
	var dates: Array[int] = get_moved_dates(series, weekday)
	for show in GameState.events:
		if show.series_name == series.series_name or show.is_cancelled:
			continue
		if dates.has(show.scheduled_total_days):
			return "%s is already booked on %s." % [show.show_name, show.get_scheduled_display()]
	return ""


## Moves the series to `weekday`: its coming episodes (booked cards and all) go to get_moved_dates. A TV series' deal moves with it only
## through Finances.renegotiate_tv_deal.
static func move_series_night(series: ShowSeries, weekday: int) -> String:
	var problem: String = check_series_night(series, weekday)
	if problem != "":
		return problem
	var dates: Array[int] = get_moved_dates(series, weekday)
	var upcoming: Array[Show] = get_upcoming(series)
	series.weekday = weekday
	for i in range(upcoming.size()):
		upcoming[i].scheduled_total_days = dates[i]
		upcoming[i].recurring_day_of_week = series.get_weekday_name()
	return ""


## "" if a House or Web series can be set to `minutes` (0 = back to the usual range), or why not. A TV series' length is its network's.
static func check_series_runtime(series: ShowSeries, minutes: int) -> String:
	if minutes == 0:
		return ""
	if not SERIES_LENGTH_RANGE.has(series.show_type):
		return "A TV show's length is agreed with its network - renegotiate the deal." if series.show_type == "TV Show" else "This kind of show has no set length."
	var bounds: Array = SERIES_LENGTH_RANGE[series.show_type]
	if minutes < int(bounds[0]) or minutes > int(bounds[1]) or minutes % LENGTH_STEP != 0:
		return "A %s can run %d to %d minutes, in %d-minute steps." % [series.show_type, int(bounds[0]), int(bounds[1]), LENGTH_STEP]
	return ""


## Sets the series' length (the check above - `from_network` skips it, for a TV deal the network has just agreed to).
static func set_series_runtime(series: ShowSeries, minutes: int, from_network: bool = false) -> String:
	if not from_network:
		var problem: String = check_series_runtime(series, minutes)
		if problem != "":
			return problem
	series.runtime_minutes = maxi(minutes, 0)
	return ""


## Moves the series (and its episodes still to come) to another brand ("Unassigned" = none). Cards already booked are left as they are -
## Brands.check_card flags anyone who no longer belongs when the card is next touched.
static func set_series_brand(series: ShowSeries, brand: String) -> String:
	if brand != "Unassigned" and Brands.get_brand(brand) == null:
		return "There is no brand called %s." % brand
	series.brand = brand
	for show in get_upcoming(series):
		show.brand = brand
	return ""


## Puts a Head Booker or Writer in charge of the series' creative ("" = nobody - the promotion's Head Booker advises as before).
static func set_series_booker(series: ShowSeries, staff_name: String) -> String:
	if staff_name != "" and not Staff.can_book_show(staff_name):
		return "%s isn't one of your Head Bookers or Writers." % staff_name
	series.booker = staff_name
	return ""


## Sits `person` in a seat of the series' default broadcast booth (Broadcast.SEATS; "" empties it). Every episode uses it unless it has its own.
static func set_series_seat(series: ShowSeries, seat: String, person: String) -> String:
	if not Broadcast.SEATS.has(seat):
		return "There's no such seat."
	if person != "":
		var problem: String = Broadcast.check_member(seat, person)
		if problem != "":
			return problem
		for other_seat in Broadcast.SEATS:
			if other_seat != seat and String(series.broadcast_booth.get(other_seat, "")) == person:
				return "%s is already in the booth." % person
	series.broadcast_booth[seat] = person
	return ""


## A TV deal has ended (lapsed): its weekly show goes with it.
static func on_deal_ended(deal_id: String) -> void:
	var series: ShowSeries = get_series_for_deal(deal_id)
	if series != null:
		end_series(series)


## Tops every active series up to EPISODES_AHEAD upcoming episodes, seven days apart.
static func ensure_upcoming() -> void:
	for series in GameState.show_series:
		if not series.active:
			continue
		var upcoming: int = get_upcoming(series).size()
		# The next slot is a week after the last episode ever made (cancelled ones included, so a
		# cancelled night isn't replaced by another on the same date), or the next such weekday.
		var next_day: int = GameState.get_next_weekday_total_days(series.weekday)
		for show in GameState.events:
			if show.series_name == series.series_name:
				next_day = maxi(next_day, show.scheduled_total_days + 7)
		while upcoming < EPISODES_AHEAD:
			var episode := Show.new()
			episode.show_name = "%s - Ep %d" % [series.series_name, series.next_episode]
			series.next_episode += 1
			episode.show_type = series.show_type
			episode.brand = series.brand
			episode.series_name = series.series_name
			episode.tv_deal_id = series.tv_deal_id
			episode.venue = series.venue
			episode.region = series.region
			episode.is_recurring = true
			episode.recurring_day_of_week = series.get_weekday_name()
			episode.scheduled_total_days = next_day
			GameState.events.append(episode)
			next_day += 7
			upcoming += 1


## Every day: an episode of a weekly show that was never run lapses (it counts as cancelled, with the
## usual penalties), then the TV networks check their deliveries, then the calendar is topped up.
static func daily_update() -> void:
	if GameState.finances == null:
		return
	var today: int = GameState.get_total_days_elapsed()
	for show in GameState.events.duplicate():
		if show.series_name != "" and not show.is_completed and not show.is_cancelled and show.scheduled_total_days < today:
			show.is_cancelled = true
			GameState.apply_show_cancellation_penalty(show.show_type, show.show_name)
			Inbox.post("Shows", "%s was not run" % show.show_name,
				"%s was scheduled for %s but you never ran it, so it counts as a cancelled show." % [show.show_name, show.get_scheduled_display()],
				"event:%s" % show.show_name)
	# (Phase 76) Taped episodes whose broadcast date has come air now (before the networks check their deliveries).
	_air_taped_episodes(today)
	Finances.check_tv_deliveries()
	ensure_upcoming()
	_warn_about_timing()


# --- Pre-taped episodes (phase 76) ------------------------------------------------------------------------

## How far ahead of its broadcast date a TV episode can be taped.
const TAPE_AHEAD_DAYS: int = 6
## The chance a taping's results leak online before it airs: SPOILER_BASE, plus SPOILER_PER_MORALE for every point the locker room's
## average morale is under SPOILER_MORALE (unhappy workers talk), at most SPOILER_MAX.
const SPOILER_BASE: float = 0.25
const SPOILER_MORALE: int = 55
const SPOILER_PER_MORALE: float = 0.01
const SPOILER_MAX: float = 0.6


## "" if this episode can be taped today, or why not: a TV Show under a deal, not yet run, with something on its card, and its broadcast
## date 1 to TAPE_AHEAD_DAYS days away.
static func check_can_tape(show: Show) -> String:
	if show == null or show.show_type != "TV Show" or Finances.get_tv_deal(show.tv_deal_id).is_empty():
		return "Only a TV episode under a deal can be taped ahead."
	# (Phase 116) Some networks only take a show live.
	if Finances.is_live_only(Finances.get_tv_deal(show.tv_deal_id)):
		return "%s wants this show live - no tapings on this deal." % Finances.get_tv_deal(show.tv_deal_id)["network"]
	if show.is_completed or show.is_cancelled:
		return "That episode is already done."
	var days: int = show.scheduled_total_days - GameState.get_total_days_elapsed()
	if days <= 0:
		return "It airs today - run it live."
	if days > TAPE_AHEAD_DAYS:
		return "Tapings are done in the week before the broadcast (within %d days)." % TAPE_AHEAD_DAYS
	if show.matches.is_empty() and show.segments.is_empty():
		return "Book the card first."
	return ""


## Marks the episode as taped (the event page then runs it as usual): it is run today, but airs - and is paid for and rated - on its date.
static func mark_taped(show: Show) -> void:
	show.is_taped = true
	show.taped_day = GameState.get_total_days_elapsed()
	show.broadcast_pending = true


## The spoiler chance for a taping today (see SPOILER_BASE).
static func get_spoiler_chance() -> float:
	var morale: float = Boardroom.get_average_roster_morale()
	return clampf(SPOILER_BASE + maxf(SPOILER_MORALE - morale, 0.0) * SPOILER_PER_MORALE, 0.0, SPOILER_MAX)


## A taping has just been run (after the event page's _run_show): do the results leak? A leak costs the broadcast
## Ratings.SPOILER_RATING_HIT of its rating (Ratings.record_broadcast) and is written up by a dirt sheet. Returns true if it leaked.
static func after_taping(show: Show) -> bool:
	if not show.broadcast_pending:
		return false
	if randf() >= get_spoiler_chance():
		return false
	show.spoilers_leaked = true
	var mvp_info: Variant = show.report.get("mvp", {})
	var mvp: String = String((mvp_info as Dictionary).get("name", "")) if mvp_info is Dictionary else ""
	Internet.add_post("dirt", "The Mat Insider", "SPOILERS LEAKED: full results from the %s taping are all over the internet%s - days before it airs." % [
		show.show_name, (", and %s stole the show" % mvp) if mvp != "" else ""], show.show_name, -1)
	Inbox.post("Shows", "SPOILERS LEAKED: %s" % show.show_name,
		"The results of the %s taping leaked online before the broadcast. Fans who know what happens won't all tune in: expect the rating to be about %d%% lower when it airs on %s.\n\nAn unhappy locker room leaks more." % [
		show.show_name, int(round(Ratings.SPOILER_RATING_HIT * 100.0)), show.get_scheduled_display()], "event:%s" % show.show_name, "spoiler:%s" % show.show_name)
	return true


## Every day: taped episodes whose broadcast date has come go out - the network pays (Finances.air_taped_episode) and the rating is in
## (Ratings.record_broadcast).
static func _air_taped_episodes(today: int) -> void:
	for show in GameState.events:
		if show.broadcast_pending and show.scheduled_total_days <= today:
			show.broadcast_pending = false
			var paid: int = Finances.air_taped_episode(show)
			Ratings.record_broadcast(show)
			Inbox.post("Shows", "%s aired" % show.show_name,
				"The taped episode went out tonight: a %.2f rating%s, and the network paid %s." % [show.rating, " (spoilers had leaked)" if show.spoilers_leaked else "", UITheme.money(paid)],
				"event:%s" % show.show_name, "aired:%s" % show.show_name)


# --- Can it be scheduled? ---------------------------------------------------------------------

## "" if a one-off show of this type can go on that date, otherwise why not.
static func check_one_time(show_type: String, total_days: int) -> String:
	if show_type == "TV Show":
		return "A TV Show comes from a TV deal - start its weekly show instead."
	if total_days < GameState.get_total_days_elapsed():
		return "That date has already passed."
	var weekday: int = ((total_days % 7) + 7) % 7
	for series in get_active_series():
		if series.weekday == weekday:
			return "%s is already booked for every %s." % [series.series_name, GameState.WEEKDAY_NAMES[weekday]]
	for show in GameState.events:
		if not show.is_cancelled and show.scheduled_total_days == total_days:
			return "%s is already booked that day." % show.show_name
	return ""


## "" if a weekly show of this type can be started on that weekday (for a TV Show: from that deal).
static func check_series(show_type: String, weekday: int, deal_id: String = "") -> String:
	if show_type == "TV Show":
		if Finances.get_tv_deal(deal_id).is_empty():
			return "Choose one of your TV deals."
		if get_series_for_deal(deal_id) != null:
			return "That deal's weekly show is already scheduled."
		return ""
	if not WEEKLY_TYPES.has(show_type):
		return "A %s can't repeat every week - book each one separately." % show_type
	for series in get_active_series():
		if series.weekday == weekday:
			return "%s already airs every %s." % [series.series_name, GameState.WEEKDAY_NAMES[weekday]]
	return ""
