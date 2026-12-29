extends RefCounted
class_name FanSegments

## FAN SEGMENTS - the promotion's audience isn't one crowd but several, each with its own feelings about you. Pure logic, no UI (the
## Boardroom's Fanbase tab shows it; the event page's show report says how each took a show).
##
## - SEGMENTS: Hardcore fans, Casual viewers, Families and Online / smart fans. Each has a MOOD (0-100, how they feel about the promotion)
##   and a SHARE of the audience (the shares add up to 1). A new game's mix follows the promotion's style (STARTING_SHARES).
## - WHAT MOVES THEM (on_show_run, after every show): each segment judges the show by its own tastes - _judge_hardcore, _judge_casual,
##   _judge_families, _judge_online - and by the ticket price (PRICE_SENSITIVITY, against Finances.get_ticket_price_multiplier). The swing
##   is capped at MAX_SHOW_SWING and softened near the ends (_apply). Storyline payoffs (on_storyline_result), dropped storylines,
##   cancelled shows, weeks without a show and the online buzz (weekly_update) move them too.
## - WHAT THEY DO: moods and shares feed the money - attendance (get_attendance_multiplier, Finances.calc_attendance), merchandise
##   (get_merch_multiplier), PPV buys (get_ppv_multiplier) and TV ratings (get_tv_multiplier, Ratings.record_show) - each weighting the
##   segments by how much they matter for it (families buy the merch, hardcore and online fans buy the PPVs, casuals watch TV).
## - WHO YOUR FANS BECOME (monthly_update): a happy segment grows and an unhappy one shrinks (SHARE_SHIFT), within MIN_SHARE / MAX_SHARE -
##   so how you book slowly decides who your audience is.
## Stored in BoardroomState.fan_segments (filled in lazily by ensure - older saves need nothing).

const SEGMENTS: Array[String] = ["hardcore", "casual", "families", "online"]
const INFO: Dictionary = {
	"hardcore": {
		"name": "Hardcore Fans", "short": "Hardcore",
		"blurb": "The diehards who never miss a show.",
		"wants": "Great, long matches; brutal and technical stipulations; hot storylines paid off. Hate filler squashes and cheap finishes. Don't mind paying more.",
	},
	"casual": {
		"name": "Casual Viewers", "short": "Casuals",
		"blurb": "Tune in when something big is happening.",
		"wants": "Big stars, hot crowds, title changes, spectacle matches and legends. Hate dead air, shows that drag on, and dear tickets.",
	},
	"families": {
		"name": "Families", "short": "Families",
		"blurb": "Parents and kids - the merchandise buyers.",
		"wants": "Heroes winning cleanly and good-vs-evil stories. Hate violent stipulations, injuries, shows running late and expensive tickets.",
	},
	"online": {
		"name": "Online / Smart Fans", "short": "Online",
		"blurb": "Read the dirt sheets and post about every show.",
		"wants": "Match quality and storylines that go somewhere. Hate overbooked finishes and squashes. Their mood follows the buzz online.",
	},
}
## A new game's audience by the promotion's style (Promotion.style - see PromotionPresets.STYLES); anything else uses "Balanced".
const STARTING_SHARES: Dictionary = {
	"Balanced": {"hardcore": 0.20, "casual": 0.40, "families": 0.25, "online": 0.15},
	"Sports Entertainment": {"hardcore": 0.12, "casual": 0.43, "families": 0.33, "online": 0.12},
	"Technical": {"hardcore": 0.28, "casual": 0.30, "families": 0.14, "online": 0.28},
	"High-Flying": {"hardcore": 0.20, "casual": 0.38, "families": 0.24, "online": 0.18},
	"Hardcore": {"hardcore": 0.40, "casual": 0.30, "families": 0.08, "online": 0.22},
	"Power": {"hardcore": 0.20, "casual": 0.45, "families": 0.22, "online": 0.13},
}
const STARTING_MOOD: int = 55
## How much each segment minds the ticket price: mood change per show = -(price multiplier - 1) x PRICE_POINTS x this.
const PRICE_SENSITIVITY: Dictionary = {"hardcore": 0.3, "casual": 0.6, "families": 1.0, "online": 0.2}
const PRICE_POINTS: float = 3.5
## How much each segment counts towards each kind of income (see _weighted_multiplier).
const MERCH_WEIGHT: Dictionary = {"hardcore": 1.0, "casual": 1.0, "families": 1.6, "online": 0.5}
const PPV_WEIGHT: Dictionary = {"hardcore": 1.5, "casual": 1.0, "families": 0.6, "online": 1.3}
const TV_WEIGHT: Dictionary = {"hardcore": 0.8, "casual": 1.5, "families": 1.0, "online": 0.6}
## Attendance weights by show type (house shows are family nights; PPVs draw the committed).
const ATTENDANCE_WEIGHT: Dictionary = {
	"House Show": {"hardcore": 0.8, "casual": 1.0, "families": 2.0, "online": 0.6},
	"PPV": {"hardcore": 1.4, "casual": 1.0, "families": 0.8, "online": 1.3},
}
const DEFAULT_ATTENDANCE_WEIGHT: Dictionary = {"hardcore": 1.0, "casual": 1.0, "families": 1.0, "online": 1.0}
## A segment's mood turns into a money multiplier of MOOD_EFFECT_LOW (mood 0) to MOOD_EFFECT_HIGH (mood 100) - 1.0 at 50.
const MOOD_EFFECT_LOW: float = 0.75
const MOOD_EFFECT_HIGH: float = 1.25
const TV_EFFECT_LOW: float = 0.85
const TV_EFFECT_HIGH: float = 1.15
## The most one show can move a segment, either way.
const MAX_SHOW_SWING: float = 6.0
## Stipulations each segment reacts to.
const HARDCORE_LOVED: Array[String] = ["Hardcore", "Street Fight", "Barbed Wire", "Hell in a Cell", "Ladder", "TLC", "Submission", "Iron Man", "Last Man Standing", "I Quit", "Steel Cage", "Falls Count Anywhere"]
const SPECTACLE: Array[String] = ["Ladder", "TLC", "Hell in a Cell", "Casket", "Ambulance", "Inferno", "Briefcase Ladder", "Steel Cage", "Elimination Chamber", "War Games", "Tables"]
const SPECTACLE_FORMATS: Array[String] = ["Battle Royal", "Royal Rumble", "Elimination Chamber", "War Games", "Gauntlet"]
const TOO_VIOLENT: Array[String] = ["Hardcore", "Street Fight", "Barbed Wire", "Inferno", "First Blood", "Hell in a Cell", "Ambulance", "I Quit", "Last Man Standing", "Falls Count Anywhere"]
## A storyline segment counts as "hot" at this heat.
const HOT_STORY_HEAT: int = 60
## Weekly: moods drift this share of the way back towards 50; no show for IDLE_DAYS costs casuals and families IDLE_COST; the online buzz
## moves online fans by up to BUZZ_POINTS.
const WEEKLY_DRIFT: float = 0.06
const IDLE_DAYS: int = 14
const IDLE_COST: int = 1
const BUZZ_POINTS: float = 2.0
## Monthly: a segment's share grows (shrinks) by up to SHARE_SHIFT of itself at mood 100 (0), then the shares are evened out to add up to 1,
## each kept within MIN_SHARE .. MAX_SHARE.
const SHARE_SHIFT: float = 0.06
const MIN_SHARE: float = 0.05
const MAX_SHARE: float = 0.60
## (Phase 84) A Bra & Panties match on the card: families lose NOVELTY_FAMILIES_MIN (up to _MAX with more than one), casual viewers gain
## NOVELTY_CASUAL_MIN (up to _MAX); each extra such match adds NOVELTY_EXTRA (x2 for families). The swing cap (MAX_SHOW_SWING) still applies.
const NOVELTY_FAMILIES_MIN: float = 4.0
const NOVELTY_FAMILIES_MAX: float = 8.0
const NOVELTY_CASUAL_MIN: float = 2.0
const NOVELTY_CASUAL_MAX: float = 4.0
const NOVELTY_EXTRA: float = 1.0
## A segment below this mood gets an inbox warning (once a month).
const UNHAPPY_MOOD: int = 30
const LOG_KEPT: int = 40


# --- State -------------------------------------------------------------------------------------------

## Fills in the fan segments the first time anything asks (a new game, or an older save).
static func ensure() -> Dictionary:
	var state: BoardroomState = GameState.boardroom
	if state == null:
		return {}
	var data: Dictionary = state.fan_segments
	if not data.has("segments"):
		var style: String = GameState.promotion.style if GameState.promotion != null else "Balanced"
		var shares: Dictionary = STARTING_SHARES.get(style, STARTING_SHARES["Balanced"])
		var segments: Dictionary = {}
		for id in SEGMENTS:
			segments[id] = {"mood": STARTING_MOOD, "share": float(shares[id]), "last_change": 0}
		data["segments"] = segments
	if not data.has("log"):
		data["log"] = []
	return data


static func get_mood(id: String) -> int:
	return int(ensure()["segments"][id]["mood"])


static func get_share(id: String) -> float:
	return float(ensure()["segments"][id]["share"])


## The last swing a segment took (after a show, a storyline...), for the trend arrow.
static func get_last_change(id: String) -> int:
	return int(ensure()["segments"][id].get("last_change", 0))


static func segment_name(id: String) -> String:
	return String(INFO[id]["name"])


## A word for a mood: Hostile / Unhappy / Lukewarm / Happy / Devoted.
static func describe_mood(mood: int) -> String:
	if mood < 20:
		return "Hostile"
	if mood < 40:
		return "Unhappy"
	if mood < 60:
		return "Lukewarm"
	if mood < 80:
		return "Happy"
	return "Devoted"


## Newest first.
static func get_log(limit: int = 12) -> Array:
	var entries: Array = ensure()["log"]
	var result: Array = []
	for i in range(entries.size() - 1, maxi(entries.size() - 1 - limit, -1), -1):
		result.append(entries[i])
	return result


# --- What they do to the money --------------------------------------------------------------------------

static func _mood_effect(mood: int, low: float, high: float) -> float:
	return low + (high - low) * clampf(mood / 100.0, 0.0, 1.0)


## Each segment's mood effect, weighted by its share times `weights` (1.0 when everyone is at 50).
static func _weighted_multiplier(weights: Dictionary, low: float = MOOD_EFFECT_LOW, high: float = MOOD_EFFECT_HIGH) -> float:
	if GameState.boardroom == null:
		return 1.0
	var segments: Dictionary = ensure()["segments"]
	var total: float = 0.0
	var weight_total: float = 0.0
	for id in SEGMENTS:
		var weight: float = float(segments[id]["share"]) * float(weights.get(id, 1.0))
		total += weight * _mood_effect(int(segments[id]["mood"]), low, high)
		weight_total += weight
	return total / weight_total if weight_total > 0.0 else 1.0


## Ticket demand for this show (Finances.calc_attendance): the segments who come to this kind of show, and how they feel.
static func get_attendance_multiplier(show: Show) -> float:
	return _weighted_multiplier(ATTENDANCE_WEIGHT.get(show.show_type, DEFAULT_ATTENDANCE_WEIGHT))


static func get_merch_multiplier() -> float:
	return _weighted_multiplier(MERCH_WEIGHT)


static func get_ppv_multiplier() -> float:
	return _weighted_multiplier(PPV_WEIGHT)


static func get_tv_multiplier() -> float:
	return _weighted_multiplier(TV_WEIGHT, TV_EFFECT_LOW, TV_EFFECT_HIGH)


# --- Forecast (the Match Builder's Crowd & Medical block) -----------------------------------------------------

## A segment only gets a line when it is at least this much of the audience.
const FORECAST_MIN_SHARE: float = 0.08


## How each part of the audience will take a match as booked, before it runs - the same tastes the _judge_* functions apply after the show,
## as [{"segment", "tone" ("good" | "bad"), "text"}]. `sides` are name lists; `winner_side` -1 for a draw.
static func forecast_match(format_name: String, stip: String, directive: String, finish: String, sides: Array, winner_side: int, minutes: int) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if GameState.boardroom == null:
		return lines
	var clean: bool = MatchTypes.is_clean_finish(finish)
	var light: bool = bool(MatchTypes.get_directive(directive).get("light", false))
	if TOO_VIOLENT.has(stip):
		_forecast_line(lines, "families", "bad", "Families will hate the violence of a %s match." % stip)
	if stip == MatchTypes.BRA_AND_PANTIES:
		_forecast_line(lines, "families", "bad", "Families will find a Bra & Panties match inappropriate.")
		_forecast_line(lines, "casual", "good", "Casual viewers will enjoy the spectacle.")
	if HARDCORE_LOVED.has(stip):
		_forecast_line(lines, "hardcore", "good", "Hardcore fans love a %s match." % stip)
	if SPECTACLE.has(stip) or SPECTACLE_FORMATS.has(format_name):
		_forecast_line(lines, "casual", "good", "Casual viewers tune in for a spectacle like this.")
	if not clean:
		_forecast_line(lines, "hardcore", "bad", "Hardcore fans can't stand a %s finish." % finish.to_lower())
		_forecast_line(lines, "online", "bad", "Online fans will call a %s finish lazy booking." % finish.to_lower())
	if light:
		_forecast_line(lines, "online", "bad", "Online fans see a %s as filler." % directive.to_lower())
	if minutes > 25:
		_forecast_line(lines, "casual", "bad", "Casuals drift off in a %d-minute match unless it is really good." % minutes)
	# Heroes winning cleanly (families).
	if clean and winner_side >= 0 and winner_side < sides.size() and not (sides[winner_side] as Array).is_empty():
		var winner: Wrestler = GameState.get_wrestler_by_name(String(sides[winner_side][0]))
		if winner != null and winner.get_active_disposition() == "Face":
			_forecast_line(lines, "families", "good", "Families love seeing %s win cleanly." % Personas.display_of(winner))
	return lines


static func _forecast_line(lines: Array[Dictionary], id: String, tone: String, text: String) -> void:
	if get_share(id) >= FORECAST_MIN_SHARE:
		lines.append({"segment": id, "tone": tone, "text": text})


# --- What moves them ----------------------------------------------------------------------------------------

## After a show has run (event_detail_screen._run_show, after the Boardroom has judged it): every segment judges it by its own tastes.
## Returns {id: {"change": int, "reasons": Array[String]}} and adds a line per segment that noticeably moved to the show report.
static func on_show_run(show: Show, injuries: int) -> Dictionary:
	if GameState.boardroom == null:
		return {}
	ensure()
	var facts: Dictionary = _show_facts(show, injuries)
	var price: float = Finances.get_ticket_price_multiplier(show)
	# (Phase 79) A show in the booker's own home region earns a little local respect from every segment.
	var home_show: bool = Career.is_home_show(show)
	var results: Dictionary = {}
	for id in SEGMENTS:
		var items: Array = []
		match id:
			"hardcore":
				items = _judge_hardcore(facts)
			"casual":
				items = _judge_casual(facts)
			"families":
				items = _judge_families(facts)
			"online":
				items = _judge_online(facts)
		var price_points: float = -(price - 1.0) * PRICE_POINTS * float(PRICE_SENSITIVITY[id])
		if absf(price_points) >= 0.5:
			items.append([price_points, "the ticket prices" if price_points < 0.0 else "the cheap tickets"])
		if home_show:
			items.append([Career.HOME_FAN_POINTS, "a hometown booker"])
		var total: float = 0.0
		for item in items:
			total += float(item[0])
		var change: int = _apply(id, clampf(total, -MAX_SHOW_SWING, MAX_SHOW_SWING))
		var reasons: Array[String] = _top_reasons(items, total)
		results[id] = {"change": change, "reasons": reasons}
		if absi(change) >= 2:
			var text: String = "%s %s %s%s." % [segment_name(id), "enjoyed" if change > 0 else "didn't like", show.show_name,
				(" - " + ", ".join(PackedStringArray(reasons))) if not reasons.is_empty() else ""]
			_log(id, text, change > 0)
			if show.report.has("narrative"):
				(show.report["narrative"] as Array).append("%s: %s (%+d)" % [segment_name(id), ("loved " if change >= 5 else ("enjoyed " if change > 0 else "didn't like ")) + ("it" if reasons.is_empty() else ", ".join(PackedStringArray(reasons))), change])
	show.report["fan_reactions"] = results
	return results


## What the segments look at, worked out once per show.
static func _show_facts(show: Show, injuries: int) -> Dictionary:
	var facts: Dictionary = {
		"quality": 0.0, "crowd": 0.0, "overall": 0.0, "matches": 0, "long_great": 0, "hardcore_stips": 0, "spectacle": 0, "violent": 0,
		"squashes": 0, "cheap_finishes": 0, "title_changes": 0, "face_clean_wins": 0, "heel_beats_face": 0, "dragged": 0,
		"popularity": 50.0, "hot_segments": 0, "story_segments": 0, "injuries": injuries,
		"runtime": String(show.runtime_report.get("status", "good")), "legend": not show.legend_guest.is_empty(), "novelty": 0,
	}
	var popularity_total: float = 0.0
	var people: int = 0
	for match_data in show.matches:
		var result: String = String(match_data.get("result", ""))
		if result == "" or result.begins_with("Match cancelled") or not match_data.has("rating"):
			continue
		facts["matches"] += 1
		var quality: float = float(match_data.get("quality", match_data["rating"]))
		facts["quality"] += quality
		facts["crowd"] += float(match_data.get("crowd", match_data["rating"]))
		facts["overall"] += float(match_data["rating"])
		var stip: String = String(match_data["stipulation"])
		var minutes: int = Shows.get_match_minutes(match_data)
		if minutes >= 15 and quality >= 3.5:
			facts["long_great"] += 1
		if minutes > 25 and quality < 3.25:
			facts["dragged"] += 1
		if HARDCORE_LOVED.has(stip):
			facts["hardcore_stips"] += 1
		if SPECTACLE.has(stip) or SPECTACLE_FORMATS.has(String(match_data["type"])):
			facts["spectacle"] += 1
		if TOO_VIOLENT.has(stip):
			facts["violent"] += 1
		# (Phase 84) A Bra & Panties match.
		if stip == MatchTypes.BRA_AND_PANTIES:
			facts["novelty"] += 1
		var directive: Dictionary = MatchTypes.get_directive(MatchTypes.get_match_directive(match_data))
		if bool(directive.get("light", false)):
			facts["squashes"] += 1
		var finish: String = MatchTypes.get_match_finish(match_data)
		var clean: bool = MatchTypes.is_clean_finish(finish) and not match_data.has("outburst")
		# A DQ, count-out, interference or outburst - planned or not.
		if not clean:
			facts["cheap_finishes"] += 1
		if bool(match_data.get("title_change", false)):
			facts["title_changes"] += 1
		# Faces and heels (families): who won, and whether they beat a face.
		if not MatchTypes.is_draw(match_data):
			var sides: Array = match_data["sides"]
			var winner_side: int = int(match_data["winner_side"])
			if winner_side >= 0 and winner_side < sides.size() and not (sides[winner_side] as Array).is_empty():
				var winner: Wrestler = GameState.get_wrestler_by_name(String(sides[winner_side][0]))
				var beat_a_face: bool = false
				for i in range(sides.size()):
					if i == winner_side:
						continue
					for loser_name in sides[i]:
						var loser: Wrestler = GameState.get_wrestler_by_name(String(loser_name))
						if loser != null and loser.get_active_disposition() == "Face":
							beat_a_face = true
				if winner != null and clean:
					if winner.get_active_disposition() == "Face":
						facts["face_clean_wins"] += 1
					elif winner.get_active_disposition() == "Heel" and beat_a_face:
						facts["heel_beats_face"] += 1
		for wrestler_name in MatchTypes.get_participants(match_data):
			var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
			if w != null:
				popularity_total += w.popularity
				people += 1
	if int(facts["matches"]) > 0:
		for key in ["quality", "crowd", "overall"]:
			facts[key] = float(facts[key]) / int(facts["matches"])
	else:
		facts["quality"] = 1.0
		facts["crowd"] = 1.0
		facts["overall"] = 1.0
	if people > 0:
		facts["popularity"] = popularity_total / people
	for segment in show.segments:
		if String(segment.get("result", "")) == "" or String(segment["result"]).begins_with("Segment cancelled") or String(segment.get("storyline", "")) == "":
			continue
		facts["story_segments"] += 1
		for story in GameState.storylines:
			if story.storyline_name == String(segment["storyline"]) and story.heat >= HOT_STORY_HEAT:
				facts["hot_segments"] += 1
				break
	return facts


## [points, reason] items for each segment.
static func _judge_hardcore(f: Dictionary) -> Array:
	var items: Array = []
	items.append([(float(f["quality"]) - 3.0) * 3.0, "the match quality"])
	if int(f["long_great"]) > 0:
		items.append([minf(0.6 * int(f["long_great"]), 2.0), "long, great matches"])
	if int(f["hardcore_stips"]) > 0:
		items.append([minf(0.5 * int(f["hardcore_stips"]), 1.5), "the stipulations"])
	if int(f["squashes"]) > 1:
		items.append([-0.6 * (int(f["squashes"]) - 1), "filler squashes"])
	if int(f["cheap_finishes"]) > 0:
		items.append([-minf(0.5 * int(f["cheap_finishes"]), 2.0), "cheap finishes"])
	if int(f["hot_segments"]) > 0:
		items.append([minf(0.5 * int(f["hot_segments"]), 1.0), "hot storylines"])
	return items


static func _judge_casual(f: Dictionary) -> Array:
	var items: Array = []
	items.append([(float(f["crowd"]) - 2.8) * 2.5, "the atmosphere"])
	items.append([clampf((float(f["popularity"]) - 50.0) / 10.0 * 0.8, -2.0, 2.0), "the star power"])
	if int(f["title_changes"]) > 0:
		items.append([minf(1.0 * int(f["title_changes"]), 2.0), "a title changing hands"])
	if int(f["spectacle"]) > 0:
		items.append([minf(0.5 * int(f["spectacle"]), 1.5), "the spectacle"])
	if bool(f["legend"]):
		items.append([1.5, "the legend's appearance"])
	# (Phase 84) NOVELTY_CASUAL_MIN-MAX for a Bra & Panties match.
	if int(f["novelty"]) > 0:
		items.append([minf(NOVELTY_CASUAL_MIN + NOVELTY_EXTRA * (int(f["novelty"]) - 1), NOVELTY_CASUAL_MAX), "entertaining spectacle / crowd eye-candy"])
	match String(f["runtime"]):
		"short":
			items.append([-2.5, "the dead air"])
		"over":
			items.append([-2.5, "the show dragging on"])
		"light":
			items.append([-1.0, "a thin card"])
	if int(f["dragged"]) > 0:
		items.append([-0.5 * int(f["dragged"]), "long, dull matches"])
	return items


static func _judge_families(f: Dictionary) -> Array:
	var items: Array = []
	items.append([(float(f["overall"]) - 3.0) * 1.0, "the show"])
	if int(f["face_clean_wins"]) > 0:
		items.append([minf(0.4 * int(f["face_clean_wins"]), 2.0), "the heroes winning"])
	if int(f["heel_beats_face"]) > 0:
		items.append([-minf(0.3 * int(f["heel_beats_face"]), 1.2), "the villains winning"])
	if int(f["violent"]) > 0:
		items.append([-minf(1.2 * int(f["violent"]), 4.0), "the violence"])
	# (Phase 84) NOVELTY_FAMILIES_MIN-MAX off for a Bra & Panties match.
	if int(f["novelty"]) > 0:
		items.append([-minf(NOVELTY_FAMILIES_MIN + NOVELTY_EXTRA * 2.0 * (int(f["novelty"]) - 1), NOVELTY_FAMILIES_MAX), "inappropriate / raunchy content on the card"])
	if int(f["injuries"]) > 0:
		items.append([-0.8 * int(f["injuries"]), "the injuries"])
	if int(f["story_segments"]) > 0:
		items.append([minf(0.4 * int(f["story_segments"]), 1.0), "the good-vs-evil stories"])
	match String(f["runtime"]):
		"over":
			items.append([-1.5, "running too late"])
		"short":
			items.append([-1.5, "a short show"])
	return items


static func _judge_online(f: Dictionary) -> Array:
	var items: Array = []
	items.append([(float(f["quality"]) - 3.2) * 3.0, "the match quality"])
	if int(f["cheap_finishes"]) > 0:
		items.append([-minf(0.6 * int(f["cheap_finishes"]), 2.4), "overbooked finishes"])
	if int(f["squashes"]) > 0:
		items.append([-0.6 * int(f["squashes"]), "squashes"])
	if int(f["hot_segments"]) > 0:
		items.append([minf(0.5 * int(f["hot_segments"]), 1.0), "storylines going somewhere"])
	if int(f["long_great"]) > 0:
		items.append([minf(0.4 * int(f["long_great"]), 1.2), "match of the night contenders"])
	return items


## The (at most two) biggest reasons pulling the same way as the total.
static func _top_reasons(items: Array, total: float) -> Array[String]:
	var same_way: Array = items.filter(func(item): return (float(item[0]) > 0.0) == (total > 0.0) and absf(float(item[0])) >= 0.5)
	same_way.sort_custom(func(a, b): return absf(float(a[0])) > absf(float(b[0])))
	var reasons: Array[String] = []
	for item in same_way.slice(0, 2):
		reasons.append(String(item[1]))
	return reasons


## Moves a segment's mood by `delta` (softened near the ends: gains count for less above 50, losses for less below it) and returns the
## whole-point change made.
static func _apply(id: String, delta: float) -> int:
	var segment: Dictionary = ensure()["segments"][id]
	var mood: int = int(segment["mood"])
	var effective: float = delta
	if delta > 0.0 and mood > 50:
		effective *= 1.0 - (mood - 50) / 50.0 * 0.8
	elif delta < 0.0 and mood < 50:
		effective *= 1.0 - (50 - mood) / 50.0 * 0.5
	var change: int = int(round(effective))
	segment["mood"] = clampi(mood + change, 0, 100)
	if change != 0:
		segment["last_change"] = change
	return change


static func _log(id: String, text: String, good: bool) -> void:
	var entries: Array = ensure()["log"]
	entries.append({"date": GameState.get_date_from_total_days(GameState.get_total_days_elapsed()), "segment": id, "text": text, "good": good})
	while entries.size() > LOG_KEPT:
		entries.pop_front()


## (Phase 79) Something outside a show moved a segment (a media scrum answer): applies `delta` like any other swing, logs `text` and
## returns the whole-point change made.
static func nudge(id: String, delta: float, text: String) -> int:
	if GameState.boardroom == null or not SEGMENTS.has(id):
		return 0
	var change: int = _apply(id, delta)
	if change != 0 and text != "":
		_log(id, text, change > 0)
	return change


## A storyline paid off (Boardroom.record_storyline_result): the story fans most of all.
static func on_storyline_result(story: Storyline) -> void:
	if GameState.boardroom == null:
		return
	var moves: Dictionary = {}
	match story.grade:
		"Classic":
			moves = {"hardcore": 3, "online": 3, "casual": 2, "families": 1}
		"Success":
			moves = {"hardcore": 1.5, "online": 1.5, "casual": 1, "families": 1}
		"Flop":
			moves = {"hardcore": -2, "online": -3, "casual": -1}
	for id in moves:
		_apply(id, float(moves[id]))
	if story.grade == "Classic" or story.grade == "Flop":
		_log("online", "The \"%s\" storyline %s." % [story.storyline_name, "is being called a classic" if story.grade == "Classic" else "fell flat with the fans who follow every week"], story.grade == "Classic")


## A hot storyline was dropped without a payoff.
static func on_storyline_dropped(story: Storyline) -> void:
	if GameState.boardroom == null:
		return
	_apply("hardcore", -2.0)
	_apply("online", -2.0)
	_log("hardcore", "The fans who followed \"%s\" were annoyed to see it dropped." % story.storyline_name, false)


## A show was cancelled: everyone who had tickets is let down - families most.
static func on_show_cancelled(show_name: String) -> void:
	if GameState.boardroom == null:
		return
	for id in SEGMENTS:
		_apply(id, -4.0 if id == "families" else -3.0)
	_log("families", "Families with tickets for %s were let down when it was cancelled." % show_name, false)


## Every Monday: moods drift back towards 50, a long gap without a show loses the casual and family audience, and the online buzz
## (Internet.get_buzz) moves the online fans.
static func weekly_update() -> void:
	if GameState.boardroom == null:
		return
	var segments: Dictionary = ensure()["segments"]
	for id in SEGMENTS:
		var mood: int = int(segments[id]["mood"])
		segments[id]["mood"] = clampi(mood + int(round((50 - mood) * WEEKLY_DRIFT)), 0, 100)
	if GameState.get_total_days_elapsed() - GameState.boardroom.last_show_day >= IDLE_DAYS:
		_apply("casual", -IDLE_COST)
		_apply("families", -IDLE_COST)
	var buzz: float = Internet.get_buzz()
	var buzz_points: float = clampf(buzz / Internet.BUZZ_THRESHOLD, -1.0, 1.0) * BUZZ_POINTS
	if absf(buzz_points) >= 0.5:
		_apply("online", buzz_points)


## The 1st of every month: who your audience is shifts towards the segments you keep happy, and an unhappy segment gets a warning.
static func monthly_update() -> void:
	if GameState.boardroom == null:
		return
	var segments: Dictionary = ensure()["segments"]
	var total: float = 0.0
	for id in SEGMENTS:
		var share: float = float(segments[id]["share"])
		share *= 1.0 + SHARE_SHIFT * (int(segments[id]["mood"]) - 50) / 50.0
		segments[id]["share"] = share
		total += share
	for id in SEGMENTS:
		segments[id]["share"] = clampf(float(segments[id]["share"]) / total, MIN_SHARE, MAX_SHARE)
	# (Clamping can leave the total a hair off 1 - even it out again.)
	total = 0.0
	for id in SEGMENTS:
		total += float(segments[id]["share"])
	for id in SEGMENTS:
		segments[id]["share"] = float(segments[id]["share"]) / total
	for id in SEGMENTS:
		if int(segments[id]["mood"]) < UNHAPPY_MOOD:
			Inbox.post("Board", "%s are turning away" % segment_name(id),
				"%s are %s with the promotion (%s of your audience). They want: %s\n\nSee the Fanbase tab in the Boardroom for what has been upsetting them." % [
					segment_name(id), describe_mood(int(segments[id]["mood"])).to_lower(), "%d%%" % int(round(float(segments[id]["share"]) * 100.0)), String(INFO[id]["wants"])],
				"res://ui/screens/boardroom_screen.tscn", "fans_unhappy:%s:%d" % [id, GameState.current_year * 12 + GameState.current_month])
