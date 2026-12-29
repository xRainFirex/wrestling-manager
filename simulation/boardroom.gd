extends RefCounted
class_name Boardroom

## The rules for how the people around the promotion feel about it - pure
## logic, no UI. The numbers live in GameState.boardroom (a BoardroomState).
##
## Called from:
## - the event screen when a show is run or cancelled  -> record_show() / record_cancellation()
## - GameState._process_new_week() (every Monday)      -> weekly_update()
## - the Boardroom screen                              -> the get_*() functions
##
## Everything here is a plain number you can tune. The gist:
## - Running a good show lifts fans, TV, venues, sponsors, the board and staff;
##   a poor one drags them down. Which ones care most depends on the show type.
## - Cancelling a show hurts (see GameState.CANCELLATION_PENALTIES).
## - Going a month without running any show hurts everyone, TV most.
## - The roster's mood follows wrestler morale; staff care about injuries;
##   sponsors care about how over your top stars are.
## - The board follows everyone else's confidence, plus how you're doing on
##   its six objectives (get_objectives()), one of which is staying solvent.
## - Each week confidence drifts back towards reputation (long-term trust).
## - (Phase 62) CRISES: when the TV network, the sponsors or the roster fall to Low confidence (below CRISIS_LEVEL), something HAPPENS -
##   and a demand is made that, met in time, averts worse (see _check_crises):
##   * TV: the network forces a cheaper deal (TV_CRISIS_DOCK off the fee) and demands a TV Show of TV_CRISIS_STARS on that deal within
##     TV_CRISIS_DAYS - or it cancels the show.
##   * Sponsors: one sponsor tears up its contract on the spot (no severance); the rest want a show of SPONSOR_CRISIS_STARS and no
##     cancellation within SPONSOR_CRISIS_DAYS - or another walks.
##   * Roster: the unhappiest wrestler walks out; the locker room wants its average morale back to ROSTER_CRISIS_MORALE within
##     ROSTER_CRISIS_DAYS - or ROSTER_CRISIS_WALKOUTS more walk out.
##   * (Phase 70) Fans: a BOYCOTT THREAT - advance ticket demand falls (FAN_BOYCOTT_DEMAND) while it is open; they want a
##     FAN_CRISIS_STARS show or a flagship that doesn't flop within FAN_CRISIS_DAYS - or fan confidence and reputation take another hit
##     and merchandise sells FAN_MERCH_PENALTY less for FAN_MERCH_DAYS.
##   * (Phase 70) Venues: a BLACKLIST WARNING - venue hire costs VENUE_SURCHARGE more while it is open; they want no cancellation and a
##     show at least VENUE_CRISIS_FILL full within VENUE_CRISIS_DAYS - or no Large Arena, Stadium or big named venue will take you for
##     VENUE_BAN_DAYS (upcoming shows booked into one are moved to an Arena).
##   * (Phase 70) Staff: a WORK-TO-RULE - the coaches' training rolls count STAFF_TRAINING_PENALTY while it is open; the crew want every
##     staff contract that is about to run out renewed and the roster's average morale at STAFF_CRISIS_MORALE within STAFF_CRISIS_DAYS -
##     or one or two of the unhappiest staff resign (Staff.release).
##   Averted, that stakeholder's confidence jumps (CRISIS_RELIEF). One crisis per stakeholder at a time, and not again within
##   CRISIS_COOLDOWN_DAYS of the last one starting. Kept on BoardroomState.crises; the Boardroom screen shows the open ones (and, phase 70,
##   the penalties a failed one left behind). Open crises are settled every day (daily_update) and every Monday; new ones start on Mondays.
##   The effects are read through is_crisis_active and the get_*_multiplier helpers (Finances, Market, Staff).

## Display order on the Boardroom screen. "wants" is what that group cares about.
const STAKEHOLDERS: Array[Dictionary] = [
	{"id": "board", "name": "The Board", "role": "Owners and executives", "wants": "Regular shows, strong ratings, healthy champions."},
	{"id": "fans", "name": "Fans", "role": "The paying audience", "wants": "Great matches, hot crowds and credible champions."},
	{"id": "tv", "name": "TV Network", "role": "Your broadcast partner", "wants": "Regular, high-quality television."},
	{"id": "venues", "name": "Venues", "role": "Arenas hosting your live events", "wants": "Live shows that sell tickets and run as planned."},
	{"id": "sponsors", "name": "Sponsors", "role": "Brands backing the promotion", "wants": "Popular stars, prestige and no embarrassments."},
	{"id": "roster", "name": "Roster", "role": "Your locker room", "wants": "Regular work, wins and fair booking."},
	{"id": "staff", "name": "Backstage Staff", "role": "Producers, trainers and crew", "wants": "Well-run shows and a healthy roster."},
]

const HISTORY_LENGTH: int = 12
const LOG_LENGTH: int = 20
const RECENT_DAYS: int = 90            # "recently" for shows run / cancelled
const SHOW_INTERVAL_DAYS: int = 30     # the board expects a show at least this often
## What a show has to deliver (record_show - retuned after the year-long playtest, where decent 3.2-star booking drove every group to
## 100): par is 3 stars overall (CROWD_PAR for the crowd) at EXPECTATION_PIVOT confidence, and EXPECTATION_PER_POINT more per point of
## confidence above it; SHOW_NOD is the small credit for putting a show on at all (was 0.3-0.5); and above 60 confidence good news counts
## for less, down to DIMINISHING_AT_100 of its size at 100 (was 0.35).
const EXPECTATION_PIVOT: int = 40
const EXPECTATION_PER_POINT: float = 0.015
const CROWD_PAR: float = 2.5
const SHOW_NOD: float = 0.2
const DIMINISHING_AT_100: float = 0.2
## A smaller promotion's crowd and partners expect less of a show (its roster can't wrestle like a Global one's): par moves by this many
## stars. Without it, the three-year stress test's Independent sat at 5-12 fan confidence for three years of perfectly sensible booking.
const TIER_PAR_OFFSET: Dictionary = {"Independent": -0.6, "Regional": -0.3}

## Crises (phase 62 - see the notes at the top).
const CRISIS_LEVEL: int = 25
const CRISIS_COOLDOWN_DAYS: int = 60
const CRISES_KEPT: int = 12
const CRISIS_RELIEF: int = 8
const TV_CRISIS_DOCK: float = 0.2
const TV_CRISIS_STARS: float = 3.5
const TV_CRISIS_DAYS: int = 14
const SPONSOR_CRISIS_STARS: float = 3.0
const SPONSOR_CRISIS_DAYS: int = 21
const ROSTER_CRISIS_MORALE: int = 50
const ROSTER_CRISIS_DAYS: int = 28
const ROSTER_CRISIS_WALKOUTS: int = 2
## (Phase 70) Fans: the boycott threat.
const FAN_CRISIS_STARS: float = 3.5
const FAN_CRISIS_DAYS: int = 21
const FAN_BOYCOTT_DEMAND: float = 0.85
const FAN_FAIL_HIT: int = 6
const FAN_FAIL_REPUTATION: int = 4
const FAN_MERCH_PENALTY: float = 0.75
const FAN_MERCH_DAYS: int = 60
## (Phase 70) Venues: the blacklist warning.
const VENUE_SURCHARGE: float = 1.4
const VENUE_CRISIS_DAYS: int = 28
const VENUE_CRISIS_FILL: float = 0.75
const VENUE_BAN_DAYS: int = 60
const BANNED_VENUE_SIZES: Array[String] = ["Large Arena", "Stadium"]
## (Phase 70) Staff: the work-to-rule.
const STAFF_TRAINING_PENALTY: float = 0.7
const STAFF_CRISIS_DAYS: int = 21
const STAFF_CRISIS_MORALE: int = 55
## A staff contract with this many months (or fewer) left counts as "about to run out".
const STAFF_EXPIRY_MONTHS: int = 1
## Staff confidence below this on the deadline means two resign, not one.
const STAFF_DOUBLE_RESIGN_LEVEL: int = 15
## Every stakeholder that can have a crisis, in the order they are checked.
const CRISIS_KINDS: Array[String] = ["tv", "sponsors", "roster", "fans", "venues", "staff"]
const CRISIS_NAMES: Dictionary = {
	"tv": "TV Network crisis", "sponsors": "Sponsor crisis", "roster": "Locker room crisis",
	"fans": "Fan Backlash / Boycott Threat", "venues": "Venue Blacklist Warning", "staff": "Backstage Revolt / Work-to-Rule",
}

## What each stakeholder says at each of the five tiers (Low ... Excellent).
const COMMENTS: Dictionary = {
	"board": [
		"The board is losing patience. Your position is in real doubt.",
		"The board has serious concerns about the direction of the promotion.",
		"The board is watching closely and reserving judgement.",
		"The board is pleased with how the promotion is being run.",
		"The board couldn't be happier - you have their full backing.",
	],
	"fans": [
		"Fans are turning away. The product isn't connecting with them.",
		"Fans are underwhelmed and attendance is soft.",
		"Fans are following along, but they want more.",
		"Fans are hooked - the crowds are noticeably hotter.",
		"Fans are ecstatic. Your shows are the talk of the business.",
	],
	"tv": [
		"The network is furious and considering pulling the plug.",
		"The network is unhappy with the product it's being handed.",
		"The network is content, but wants consistency.",
		"The network is happy with the quality and reliability.",
		"The network sees you as a flagship partner.",
	],
	"venues": [
		"Venues are reluctant to work with you again.",
		"Venues are wary after some shaky shows.",
		"Venues are willing to host you, on standard terms.",
		"Venues are keen - your events sell well.",
		"Venues are fighting to host your events.",
	],
	"sponsors": [
		"Sponsors are pulling out. Your brand is toxic right now.",
		"Sponsors are nervous about being associated with you.",
		"Sponsors are staying put, but the deals are cautious.",
		"Sponsors are pleased and open to bigger deals.",
		"Sponsors are queueing up to get their names on your shows.",
	],
	"roster": [
		"The locker room is in open revolt.",
		"Morale is poor. People feel overlooked and unhappy.",
		"The locker room is quiet - neither happy nor angry.",
		"The roster is happy and pulling in the same direction.",
		"The locker room is buzzing. Everyone wants to work for you.",
	],
	"staff": [
		"Backstage is chaos. The crew has lost faith in the operation.",
		"Backstage is stretched thin and frustrated.",
		"Backstage runs professionally, if not brilliantly.",
		"Backstage is a well-oiled machine.",
		"Backstage is the envy of the industry.",
	],
}

## [what happened when it went well, when it went badly] - %s is the show's name.
const REASONS: Dictionary = {
	"board": ["The board liked what it saw from %s.", "The board was unimpressed by %s."],
	"fans": ["Fans loved %s.", "Fans were let down by %s."],
	"tv": ["The network was pleased with %s.", "The network was unhappy with %s."],
	"venues": ["The venue was delighted with %s.", "The venue was disappointed by %s."],
	"sponsors": ["Sponsors were happy with the exposure from %s.", "Sponsors were unhappy with %s."],
	"staff": ["Backstage felt %s ran smoothly.", "Backstage felt %s was badly run."],
}


# --- Setting up -------------------------------------------------------------------

## Fresh boardroom numbers for a new game, based on the promotion's starting
## reputation. Fans, TV and venues use the promotion's own figures; the others
## are worked out from them (the board averages the three, sponsors follow
## fans and TV; roster and staff start out neutral-positive).
static func create_state(promotion: Promotion) -> BoardroomState:
	var fan: int = promotion.start_fan_reputation
	var tv: int = promotion.start_tv_reputation
	var venue: int = promotion.start_venue_reputation
	var values: Dictionary = {
		"fans": fan,
		"tv": tv,
		"venues": venue,
		"sponsors": int(round((fan + tv) / 2.0)),
		"roster": 55,
		"staff": 55,
		"board": int(round((fan + tv + venue) / 3.0)),
	}

	var state := BoardroomState.new()
	for stakeholder in STAKEHOLDERS:
		var id: String = stakeholder["id"]
		state.reputation[id] = values[id]
		state.confidence[id] = values[id]
		state.history[id] = [values[id]]
	return state


# --- Reading the numbers -----------------------------------------------------------

## How confident this stakeholder is, as a tier index 0 (Low) - 4 (Excellent).
static func get_confidence_index(id: String) -> int:
	return GameState.get_tier_index(GameState.boardroom.confidence[id])


static func get_reputation_index(id: String) -> int:
	return GameState.get_tier_index(GameState.boardroom.reputation[id])


## What this stakeholder is currently saying, based on their confidence tier.
static func get_comment(id: String) -> String:
	return COMMENTS[id][get_confidence_index(id)]


## +1 rising, -1 falling, 0 steady: this week's confidence against roughly a
## month ago (or the oldest snapshot there is).
static func get_trend(id: String) -> int:
	var snapshots: Array = GameState.boardroom.history.get(id, [])
	if snapshots.is_empty():
		return 0
	var past_index: int = maxi(snapshots.size() - 5, 0)
	var change: int = int(GameState.boardroom.confidence[id]) - int(snapshots[past_index])
	if change >= 4:
		return 1
	if change <= -4:
		return -1
	return 0


## The board's verdict on your position, from its confidence and trend:
## {"label": "Secure", "color": Color, "text": "..."}.
static func get_job_security() -> Dictionary:
	var board_confidence: int = GameState.boardroom.confidence["board"]
	var trend: int = get_trend("board")
	if board_confidence >= 70:
		return {"label": "Secure", "color": UITheme.GREEN, "text": "Your position is safe. The board wants you to carry on exactly as you are."}
	if board_confidence >= 50:
		var text: String = "The board is broadly happy, but nobody's position is ever permanent."
		if trend < 0:
			text = "The board is broadly happy, but the trend is going the wrong way."
		return {"label": "Stable", "color": UITheme.YELLOW, "text": text}
	if board_confidence >= 35:
		return {"label": "Under Pressure", "color": UITheme.ORANGE, "text": "The board expects improvement, and soon. Get the objectives back on track."}
	return {"label": "At Risk", "color": UITheme.RED, "text": "The board is close to losing faith in you. Something has to change."}


## The board's six objectives, judged against the current state of the game:
## [{"title", "detail", "status"}] where status is "met", "at_risk", "failed"
## or "pending" (not enough happened yet to judge).
static func get_objectives() -> Array[Dictionary]:
	var state: BoardroomState = GameState.boardroom
	var today: int = GameState.get_total_days_elapsed()
	var objectives: Array[Dictionary] = []

	# 1. A show at least every 30 days.
	var days_since_show: int = today - state.last_show_day
	var show_status: String = "met"
	if days_since_show > SHOW_INTERVAL_DAYS + 15:
		show_status = "failed"
	elif days_since_show > SHOW_INTERVAL_DAYS:
		show_status = "at_risk"
	var show_detail: String = "Last show was %d days ago." % days_since_show if state.completed_show_days.size() > 0 else (
		"No show run yet - %d days to get one on." % maxi(SHOW_INTERVAL_DAYS - days_since_show, 0)
	)
	objectives.append({"title": "Run a show at least every 30 days", "detail": show_detail, "status": show_status})

	# 2. Recent shows averaging 3 stars or better.
	if state.show_ratings.is_empty():
		objectives.append({"title": "Shows averaging 3 stars or better", "detail": "No shows run yet.", "status": "pending"})
	else:
		var recent: Array[float] = state.show_ratings.slice(-5)
		var average: float = average(recent)
		var rating_status: String = "met" if average >= 3.0 else ("at_risk" if average >= 2.5 else "failed")
		objectives.append({
			"title": "Shows averaging 3 stars or better",
			"detail": "Last %s averaged %s." % [UITheme.plural(recent.size(), "show"), MatchEngine.format_star_rating(average)],
			"status": rating_status,
		})

	# 3. Every championship has a holder.
	var active_titles: int = 0
	var vacant_titles: int = 0
	for title in GameState.titles:
		if title.is_active:
			active_titles += 1
			if title.is_vacant:
				vacant_titles += 1
	if active_titles > 0:
		var title_status: String = "met" if vacant_titles == 0 else ("at_risk" if vacant_titles == 1 else "failed")
		var title_detail: String = "All championships are held." if vacant_titles == 0 else "%s currently vacant." % UITheme.plural(vacant_titles, "title")
		objectives.append({"title": "Keep every championship held", "detail": title_detail, "status": title_status})

	# 4. No cancelled shows lately.
	var cancelled_recently: int = count_within(state.cancelled_show_days, today, RECENT_DAYS)
	var cancel_status: String = "met" if cancelled_recently == 0 else ("at_risk" if cancelled_recently == 1 else "failed")
	var cancel_detail: String = "No cancellations in the last 90 days." if cancelled_recently == 0 else "%s in the last 90 days." % UITheme.plural(cancelled_recently, "cancelled show")
	objectives.append({"title": "Don't cancel shows", "detail": cancel_detail, "status": cancel_status})

	# 5. Keep injuries under control.
	var injured: int = 0
	for w in GameState.roster:
		if w.is_injured:
			injured += 1
	var injured_fraction: float = float(injured) / maxf(GameState.roster.size(), 1.0)
	var injury_status: String = "met" if injured_fraction <= 0.15 else ("at_risk" if injured_fraction <= 0.30 else "failed")
	objectives.append({
		"title": "Keep injuries under control",
		"detail": "%d of %d wrestlers are injured." % [injured, GameState.roster.size()],
		"status": injury_status,
	})

	# 6. Stay in the black.
	if GameState.finances != null:
		var cash_status: String = "met"
		var cash_detail: String = "No full month on the books yet."
		if GameState.finances.balance < 0:
			cash_status = "failed"
			cash_detail = "The promotion is %s in the red." % UITheme.money(absi(GameState.finances.balance))
		elif Finances.has_month_history():
			var last_net: int = Finances.get_last_month_net()
			cash_status = "met" if last_net >= 0 else "at_risk"
			cash_detail = "Last month %s %s." % ["made" if last_net >= 0 else "lost", UITheme.money(absi(last_net))]
		objectives.append({"title": "Stay in the black", "detail": cash_detail, "status": cash_status})
	return objectives


# --- Things that happen ------------------------------------------------------------

## A show has just been run. `overalls` / `crowds` are the 0-5 star ratings of
## each match that actually took place; `injuries` is how many wrestlers got
## hurt during the show. Good shows lift everyone; bad ones drag them down.
## (Phase 84) Sponsor confidence lost when a show had a Bra & Panties match, and the house styles whose sponsors don't mind.
const NOVELTY_SPONSOR_HIT: int = 2
const NOVELTY_TOLERANT_STYLES: Array[String] = ["Hardcore", "Sports Entertainment"]


static func record_show(show: Show, overalls: Array[float], crowds: Array[float], injuries: int) -> void:
	Career.on_show_run(show, overalls)
	var state: BoardroomState = GameState.boardroom
	var today: int = GameState.get_total_days_elapsed()
	state.last_show_day = today
	state.completed_show_days.append(today)
	_trim(state.completed_show_days, 30)

	# A show where every match fell through counts as a disaster (1 star).
	var average_overall: float = average(overalls) if not overalls.is_empty() else 1.0
	var average_crowd: float = average(crowds) if not crowds.is_empty() else 1.0
	state.show_ratings.append(average_overall)
	_trim(state.show_ratings, 10)

	# A show that meets what each group EXPECTS is neutral; better helps and worse hurts, about 3 points per star. The bar rises with how
	# happy they already are (expected_stars): at 40 confidence a 3-star show is par, at 80 it takes about 3.4, at 100 about 3.6 - so
	# confidence settles where the booking deserves instead of ratcheting up to 100 on decent shows (the year-long playtest).
	# (A good production manager makes the show look better to outsiders.)
	var presented: float = average_overall + Staff.get_presentation_bonus()

	# Who cares most depends on the kind of show.
	var tv_weight: float = 1.5 if show.show_type == "TV Show" else 1.0
	var venue_weight: float = 1.5 if show.show_type == "House Show" else 1.0
	var sponsor_weight: float = 1.3 if show.show_type == "PPV" else 0.8

	# (Phase 84) Sponsors don't want their names next to a Bra & Panties match - unless the promotion's house style is built on that kind
	# of thing (NOVELTY_TOLERANT_STYLES).
	if not NOVELTY_TOLERANT_STYLES.has(GameState.promotion.style if GameState.promotion != null else ""):
		for match_data in show.matches:
			if String(match_data.get("stipulation", "")) == MatchTypes.BRA_AND_PANTIES and String(match_data.get("result", "")) != "" and not String(match_data["result"]).begins_with("Match cancelled"):
				record_hit("sponsors", NOVELTY_SPONSOR_HIT, "Sponsors disliked the Bra & Panties match on %s." % show.show_name)
				break

	# (A small fixed nod for simply putting a show on, plus the swing.)
	_adjust("fans", SHOW_NOD + (average_crowd - expected_stars("fans", CROWD_PAR)) * 3.0, show.show_name)
	# (With no TV deal there is no network watching - see has_tv_deal.)
	if has_tv_deal():
		# (Phase 76) ...judged harder in prime time and more leniently late at night (Finances.get_slot_par).
		_adjust("tv", (SHOW_NOD + (presented - expected_stars("tv") - Finances.get_slot_par(show)) * 3.0) * tv_weight, show.show_name)
	_adjust("venues", (SHOW_NOD + (presented - expected_stars("venues")) * 3.0 * 0.7) * venue_weight, show.show_name)
	_adjust("sponsors", (SHOW_NOD + (presented - expected_stars("sponsors")) * 3.0 * 0.6) * sponsor_weight, show.show_name)
	_adjust("board", SHOW_NOD + (presented - expected_stars("board")) * 3.0 * 0.5, show.show_name)
	_adjust("staff", SHOW_NOD + (presented - expected_stars("staff")) * 3.0 * 0.5 - injuries * 3.0, show.show_name)


## The star rating a group treats as par for a show: `par` (3 overall; CROWD_PAR for the fans' crowd rating) at EXPECTATION_PIVOT
## confidence, rising EXPECTATION_PER_POINT per point above it (and falling below it) - happy people expect more.
static func expected_stars(id: String, par: float = 3.0) -> float:
	var tier_offset: float = float(TIER_PAR_OFFSET.get(GameState.promotion.tier, 0.0)) if GameState.promotion != null else 0.0
	return par + tier_offset + (int(GameState.boardroom.confidence[id]) - EXPECTATION_PIVOT) * EXPECTATION_PER_POINT


## A show was cancelled. The three "outside" groups take the hit defined in
## GameState.CANCELLATION_PENALTIES (confidence in full, reputation at half);
## sponsors, the board and staff take a share of it.
static func record_cancellation(show_type: String, show_name: String = "") -> void:
	var state: BoardroomState = GameState.boardroom
	state.cancelled_show_days.append(GameState.get_total_days_elapsed())
	_trim(state.cancelled_show_days, 30)

	var penalty: Dictionary = GameState.CANCELLATION_PENALTIES.get(show_type, GameState.DEFAULT_CANCELLATION_PENALTY)
	var fan_hit: int = int(penalty["fan"])
	var tv_hit: int = int(penalty["tv"])
	var venue_hit: int = int(penalty["venue"])

	var name_text: String = show_name if show_name != "" else "a %s" % show_type
	_hit("fans", fan_hit, "Fans are angry that %s was cancelled." % name_text)
	_hit("tv", tv_hit, "The network is furious that %s was cancelled." % name_text)
	_hit("venues", venue_hit, "The venue is out of pocket after %s was cancelled." % name_text)
	_hit("sponsors", int(round((fan_hit + tv_hit) / 2.0 * 0.8)), "Sponsors are unhappy about the cancelled show.")
	_hit("board", int(round(maxi(fan_hit, maxi(tv_hit, venue_hit)) * 0.7)), "The board took a dim view of cancelling %s." % name_text)
	_hit("staff", 3, "Backstage is frustrated after %s was cancelled." % name_text)
	FanSegments.on_show_cancelled(name_text)


## A storyline has just ended with a payoff (see Storylines.conclude). A
## Classic delights the fans and the network; a Flop is a small embarrassment.
static func record_storyline_result(story: Storyline) -> void:
	Career.on_storyline_finished(story, story.grade == "Classic")
	if GameState.boardroom == null:
		return
	FanSegments.on_storyline_result(story)
	match story.grade:
		"Classic":
			_adjust("fans", 3.0)
			_adjust("tv", 2.0)
			_adjust("board", 1.0)
			_log("fans", "Fans loved the \"%s\" storyline - a classic." % story.storyline_name, true)
		"Success":
			_adjust("fans", 2.0)
			_adjust("tv", 1.0)
			_log("fans", "The \"%s\" storyline went down well." % story.storyline_name, true)
		"Flop":
			_hit("fans", 2, "The \"%s\" storyline fell flat." % story.storyline_name)


## A hot storyline was dropped without a payoff.
static func record_dropped_storyline(story: Storyline) -> void:
	if GameState.boardroom != null:
		_hit("fans", 2, "Fans are annoyed the \"%s\" storyline was dropped just as it heated up." % story.storyline_name)
		FanSegments.on_storyline_dropped(story)


## Is there a TV network to answer to (at least one TV deal running)?
static func has_tv_deal() -> bool:
	return GameState.finances != null and not GameState.finances.tv_deals.is_empty()


## Runs every Monday (from GameState._process_new_week()).
static func weekly_update() -> void:
	var state: BoardroomState = GameState.boardroom
	if state == null:
		return
	var today: int = GameState.get_total_days_elapsed()
	# (Phase 75) The board's roster guidelines.
	_weekly_quota_check(today)

	# 1. Mood drifts back towards long-term trust.
	for stakeholder in STAKEHOLDERS:
		var id: String = stakeholder["id"]
		var pull: int = int(round((int(state.reputation[id]) - int(state.confidence[id])) * 0.1))
		state.confidence[id] = clampi(int(state.confidence[id]) + pull, 0, 100)

	# 2. The roster's mood follows how happy the wrestlers actually are.
	if not GameState.roster.is_empty():
		var morale_total: float = 0.0
		for w in GameState.roster:
			morale_total += w.morale
		var average_morale: float = morale_total / GameState.roster.size()
		var roster_move: int = int(round((average_morale - int(state.confidence["roster"])) * 0.4))
		_adjust("roster", roster_move)

	# 3. Going a month without a show hurts everyone - TV most of all (but only if there is a network to answer to: with no TV deal,
	# nobody is waiting for an episode).
	var days_idle: int = today - state.last_show_day
	if days_idle > SHOW_INTERVAL_DAYS:
		var idle_weeks: int = int(days_idle / 7.0)
		_adjust("fans", -1)
		_adjust("venues", -2)
		_adjust("sponsors", -2)
		_adjust("board", -2)
		_log("board", "No show has been run for %d weeks - the board is getting restless." % idle_weeks, false)
		if has_tv_deal():
			_adjust("tv", -3, "", 2)
			_log("tv", "The network is asking when the next episode is coming.", false)

	# 4. Sponsors like big, popular stars.
	if not GameState.roster.is_empty():
		var by_popularity: Array[Wrestler] = GameState.roster.duplicate()
		by_popularity.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
		var top: Array[Wrestler] = by_popularity.slice(0, mini(5, by_popularity.size()))
		var top_total: float = 0.0
		for w in top:
			top_total += w.popularity
		var top_average: float = top_total / top.size()
		if top_average >= 60.0:
			_adjust("sponsors", 1)
		elif top_average <= 35.0:
			_adjust("sponsors", -1)

	# 4b. Good storylines keep the fans engaged between shows.
	_adjust("fans", Staff.get_weekly_fan_engagement())

	# 5. Staff care about a healthy roster.
	if not GameState.roster.is_empty():
		var injured: int = 0
		for w in GameState.roster:
			if w.is_injured:
				injured += 1
		var injured_fraction: float = float(injured) / GameState.roster.size()
		if injured_fraction > 0.25:
			_adjust("staff", -2)
			_log("staff", "Backstage is stretched - too many wrestlers are injured.", false)
		elif injured_fraction <= 0.08:
			_adjust("staff", 1)

	# Backstage confidence also follows how happy the actual staff are (and
	# takes a hit if there is no crew at all).
	var staff_morale: float = Staff.get_average_morale()
	if staff_morale < 0.0:
		_adjust("staff", -2)
		_log("staff", "There's no backstage crew - the shows are running on goodwill.", false)
	else:
		_adjust("staff", int(round((staff_morale - int(state.confidence["staff"])) * 0.25)))

	# 6. Being in the red rattles the sponsors (the board reacts through the
	# "stay in the black" objective below).
	if GameState.finances != null and GameState.finances.balance < 0:
		_adjust("sponsors", -1)
		_log("sponsors", "Sponsors are nervous - the promotion is losing money.", false)

	# 7. The board follows everyone else, then judges the objectives.
	var target: float = (
		state.confidence["fans"] * 0.25 + state.confidence["tv"] * 0.20 + state.confidence["venues"] * 0.10
		+ state.confidence["sponsors"] * 0.20 + state.confidence["roster"] * 0.10 + state.confidence["staff"] * 0.15
	)
	_adjust("board", int(round((target - int(state.confidence["board"])) * 0.2)))
	for objective in get_objectives():
		if objective["status"] == "met":
			_adjust("board", 1)
		elif objective["status"] == "failed":
			_adjust("board", -2)
			_log("board", "Objective missed: %s." % String(objective["title"]).to_lower(), false)

	# 8. Reputation slowly follows confidence, and we take this week's snapshot.
	for stakeholder in STAKEHOLDERS:
		var id: String = stakeholder["id"]
		var trust_pull: int = int(round((int(state.confidence[id]) - int(state.reputation[id])) * 0.05))
		state.reputation[id] = clampi(int(state.reputation[id]) + trust_pull, 0, 100)
		var snapshots: Array = state.history[id]
		snapshots.append(state.confidence[id])
		_trim(snapshots, HISTORY_LENGTH)

	# 9. Crises (phase 62): settle the open ones, then start any a Low stakeholder has earned.
	_check_crises()


# --- Crises (phase 62) ------------------------------------------------------------------

static func get_open_crises() -> Array[Dictionary]:
	var open: Array[Dictionary] = []
	if GameState.boardroom == null:
		return open
	for crisis in GameState.boardroom.crises:
		if crisis["status"] == "open":
			open.append(crisis)
	return open


## "8 days left to deliver" for the Boardroom screen.
static func describe_time_left(crisis: Dictionary) -> String:
	var days: int = maxi(int(crisis["deadline_day"]) - GameState.get_total_days_elapsed(), 0)
	return "%s left" % UITheme.plural(days, "day")


## (Phase 70) Every day (from GameState.advance_day): open crises are settled as soon as their demand is met or their deadline has
## passed - new ones only start on a Monday (weekly_update).
static func daily_update() -> void:
	if GameState.boardroom != null:
		_settle_crises()


static func _check_crises() -> void:
	var state: BoardroomState = GameState.boardroom
	var today: int = GameState.get_total_days_elapsed()
	_settle_crises()
	for kind in CRISIS_KINDS:
		if int(state.confidence[kind]) >= CRISIS_LEVEL or _crisis_blocked(kind, today):
			continue
		_start_crisis(kind, today)
	# Old settled crises are dropped - but never one whose penalty is still running (see _penalty_until).
	while state.crises.size() > CRISES_KEPT:
		var dropped: bool = false
		for i in range(state.crises.size()):
			if state.crises[i]["status"] != "open" and int(state.crises[i].get("penalty_until_day", -1)) < today:
				state.crises.remove_at(i)
				dropped = true
				break
		if not dropped:
			break


## Averts every open crisis whose demand has been met, and fails every one whose deadline has passed.
static func _settle_crises() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for crisis in get_open_crises():
		if _crisis_met(crisis):
			_avert(crisis)
		elif today > int(crisis["deadline_day"]):
			_fail(crisis)


# --- What a crisis does while it runs, and after (phase 70) --------------------------------------------------

## Is there an open crisis with this stakeholder ("tv", "sponsors", "roster", "fans", "venues", "staff")?
static func is_crisis_active(stakeholder_id: String) -> bool:
	return not get_open_crisis(stakeholder_id).is_empty()


## The open crisis with this stakeholder, or {}.
static func get_open_crisis(stakeholder_id: String) -> Dictionary:
	for crisis in get_open_crises():
		if String(crisis["kind"]) == stakeholder_id:
			return crisis
	return {}


## The last day a failed crisis of this kind still punishes you (-1 = nothing running).
static func _penalty_until(kind: String) -> int:
	var until: int = -1
	if GameState.boardroom == null:
		return until
	for crisis in GameState.boardroom.crises:
		if String(crisis["kind"]) == kind and String(crisis["status"]) == "failed":
			until = maxi(until, int(crisis.get("penalty_until_day", -1)))
	return until


## Days a failed crisis of this kind still punishes you for (0 = none).
static func get_penalty_days_left(kind: String) -> int:
	return maxi(_penalty_until(kind) - GameState.get_total_days_elapsed() + 1, 0)


## Advance ticket demand while the fans threaten a boycott (1.0 otherwise) - see Finances.calc_attendance.
static func get_ticket_demand_multiplier() -> float:
	return FAN_BOYCOTT_DEMAND if is_crisis_active("fans") else 1.0


## Merchandise sales after a boycott that wasn't averted (1.0 otherwise) - see Finances.record_show.
static func get_merch_multiplier() -> float:
	return FAN_MERCH_PENALTY if get_penalty_days_left("fans") > 0 else 1.0


## Venue hire while the venues threaten a blacklist (1.0 otherwise) - see Market.get_show_venue_cost.
static func get_venue_cost_multiplier() -> float:
	return VENUE_SURCHARGE if is_crisis_active("venues") else 1.0


## The coaches' training rolls during a work-to-rule (1.0 otherwise) - see Staff._train_roster.
static func get_training_multiplier() -> float:
	return STAFF_TRAINING_PENALTY if is_crisis_active("staff") else 1.0


## Are the big buildings refusing you (a failed Venue Blacklist Warning)?
static func is_large_venue_banned() -> bool:
	return get_penalty_days_left("venues") > 0


## Is this a building the blacklist keeps you out of: a Large Arena or a Stadium, or a named venue at least as big as a Large Arena would
## be for this kind of show? (`named_capacity` 0 = a generic venue of size `venue_size`.)
static func is_large_venue(show_type: String, venue_size: String, named_capacity: int = 0) -> bool:
	if named_capacity > 0:
		return named_capacity >= Market.get_venue_capacity(show_type, "Large Arena")
	return BANNED_VENUE_SIZES.has(venue_size)


## "" if this show may be held where it is booked, or why not (the blacklist).
static func check_venue_allowed(show: Show) -> String:
	if not is_large_venue_banned():
		return ""
	var named: Dictionary = Market.get_show_named_venue(show)
	if is_large_venue(show.show_type, Market.get_venue(show), int(named.get("capacity", 0))):
		return "The big venues have blacklisted you for %s more: book an Arena or smaller." % UITheme.plural(get_penalty_days_left("venues"), "day")
	return ""


## What an open crisis is doing to you right now, in a line ("" for the older kinds, which act once when they start).
static func describe_crisis_effect(crisis: Dictionary) -> String:
	match String(crisis["kind"]):
		"fans":
			return "In force: advance ticket sales down %d%%." % int(round((1.0 - FAN_BOYCOTT_DEMAND) * 100.0))
		"venues":
			return "In force: venue hire costs %d%% more." % int(round((VENUE_SURCHARGE - 1.0) * 100.0))
		"staff":
			return "In force: the coaches are working to rule - training progress down %d%%." % int(round((1.0 - STAFF_TRAINING_PENALTY) * 100.0))
	return ""


## How the demand stands today, in a line ("" when there's nothing to measure) - for the Boardroom screen.
static func describe_crisis_progress(crisis: Dictionary) -> String:
	var since: int = int(crisis["started_day"])
	match String(crisis["kind"]):
		"fans":
			var best: float = _best_stars_since(since)
			return "Best show since: %s." % (MatchEngine.format_star_rating(best) if best > 0.0 else "none run yet")
		"venues":
			var fill: float = _best_fill_since(since)
			var cancelled: int = _cancellations_since(since)
			var crowd: String = ("the best crowd since was %d%% full" % int(round(fill * 100.0))) if fill > 0.0 else "no show run since"
			return "So far: %s, %s." % [crowd, UITheme.plural(cancelled, "cancellation") if cancelled > 0 else "no cancellations"]
		"staff":
			return "Contracts about to run out: %d. Roster morale: %d (needs %d)." % [get_expiring_staff().size(), int(round(get_average_roster_morale())), STAFF_CRISIS_MORALE]
		"roster":
			return "Roster morale: %d (needs %d)." % [int(round(get_average_roster_morale())), ROSTER_CRISIS_MORALE]
	return ""


## What a failed crisis still costs you: [{"kind", "name", "text", "days_left"}] - for the Boardroom and event screens.
static func get_active_penalties() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if get_penalty_days_left("fans") > 0:
		found.append({"kind": "fans", "name": "Fan boycott fallout", "days_left": get_penalty_days_left("fans"),
			"text": "Merchandise sells %d%% less while the fans stay away." % int(round((1.0 - FAN_MERCH_PENALTY) * 100.0))})
	if get_penalty_days_left("venues") > 0:
		found.append({"kind": "venues", "name": "Venue blacklist", "days_left": get_penalty_days_left("venues"),
			"text": "No Large Arena, Stadium or big named venue will take your shows."})
	return found


## The roster's average morale (0 with nobody on it).
static func get_average_roster_morale() -> float:
	if GameState.roster.is_empty():
		return 0.0
	var total: float = 0.0
	for w in GameState.roster:
		total += w.morale
	return total / GameState.roster.size()


## Staff whose contracts are about to run out (STAFF_EXPIRY_MONTHS or fewer months left).
static func get_expiring_staff() -> Array[StaffMember]:
	var found: Array[StaffMember] = []
	for member in Staff.get_staff():
		if member.contract_months_remaining <= STAFF_EXPIRY_MONTHS:
			found.append(member)
	return found


## The best star rating of a show run since `since` (0 for none).
static func _best_stars_since(since: int) -> float:
	var best: float = 0.0
	for show in GameState.events:
		if show.is_completed and show.scheduled_total_days >= since:
			best = maxf(best, show.stars)
	return best


## The fullest house (attendance / capacity) of a show run since `since` (0 for none).
static func _best_fill_since(since: int) -> float:
	var best: float = 0.0
	for show in GameState.events:
		if not show.is_completed or show.scheduled_total_days < since or show.finance_report.is_empty():
			continue
		var capacity: int = int(show.finance_report.get("capacity", 0))
		if capacity > 0:
			best = maxf(best, float(show.finance_report.get("attendance", 0)) / capacity)
	return best


## Shows cancelled since `since`.
static func _cancellations_since(since: int) -> int:
	var count: int = 0
	for day in GameState.boardroom.cancelled_show_days:
		if int(day) >= since:
			count += 1
	return count


## An open crisis of this kind, or one started within CRISIS_COOLDOWN_DAYS, blocks a new one.
static func _crisis_blocked(kind: String, today: int) -> bool:
	for crisis in GameState.boardroom.crises:
		if crisis["kind"] == kind and (crisis["status"] == "open" or today - int(crisis["started_day"]) < CRISIS_COOLDOWN_DAYS):
			return true
	return false


static func _start_crisis(kind: String, today: int) -> void:
	var crisis: Dictionary = {"kind": kind, "started_day": today, "status": "open", "outcome": "", "deal_id": ""}
	var what: String = ""
	match kind:
		"tv":
			if GameState.finances.tv_deals.is_empty():
				return
			var deal: Dictionary = GameState.finances.tv_deals[0]
			Finances.dock_tv_deal(deal, TV_CRISIS_DOCK)
			crisis["deal_id"] = String(deal["id"])
			crisis["deadline_day"] = today + TV_CRISIS_DAYS
			crisis["demand"] = "Deliver a %s episode of %s within %s to avert cancellation." % [MatchEngine.format_star_rating(TV_CRISIS_STARS), deal["show_name"], UITheme.plural(int(TV_CRISIS_DAYS / 7.0), "week")]
			what = "%s has lost faith: it forced a cheaper deal on %s and is threatening to pull it." % [deal["network"], deal["show_name"]]
		"sponsors":
			var walked: String = Finances.break_sponsor_deal("confidence in the promotion has collapsed.")
			if walked == "":
				return
			crisis["deadline_day"] = today + SPONSOR_CRISIS_DAYS
			crisis["demand"] = "Run a %s show, and cancel nothing, within %s - or another sponsor walks." % [MatchEngine.format_star_rating(SPONSOR_CRISIS_STARS), UITheme.plural(int(SPONSOR_CRISIS_DAYS / 7.0), "week")]
			what = "%s walked out on its sponsorship without paying a penny, and the others are wavering." % walked
		"roster":
			var walked_out: Array[String] = _walk_out_unhappiest(1)
			crisis["deadline_day"] = today + ROSTER_CRISIS_DAYS
			crisis["demand"] = "Lift the locker room's mood back to at least Content (average morale %d) within %s - or more walk out." % [ROSTER_CRISIS_MORALE, UITheme.plural(int(ROSTER_CRISIS_DAYS / 7.0), "week")]
			what = ("%s walked out, and the locker room is close to revolt." % ", ".join(PackedStringArray(walked_out))) if not walked_out.is_empty() else "The locker room is close to revolt."
		"fans":
			crisis["deadline_day"] = today + FAN_CRISIS_DAYS
			crisis["demand"] = "Win them back with a %s show, or a flagship that doesn't flop, within %s - or the boycott bites." % [MatchEngine.format_star_rating(FAN_CRISIS_STARS), UITheme.plural(int(FAN_CRISIS_DAYS / 7.0), "week")]
			what = "Fan groups are calling for a boycott: advance ticket sales are down %d%% until you win them back." % int(round((1.0 - FAN_BOYCOTT_DEMAND) * 100.0))
		"venues":
			crisis["deadline_day"] = today + VENUE_CRISIS_DAYS
			crisis["demand"] = "Cancel nothing and draw a crowd at least %d%% full within %s - or the big venues blacklist you for %s." % [int(round(VENUE_CRISIS_FILL * 100.0)), UITheme.plural(int(VENUE_CRISIS_DAYS / 7.0), "week"), UITheme.plural(VENUE_BAN_DAYS, "day")]
			what = "Venue managers have put you on a warning list: every hire now costs %d%% more." % int(round((VENUE_SURCHARGE - 1.0) * 100.0))
		"staff":
			crisis["deadline_day"] = today + STAFF_CRISIS_DAYS
			crisis["demand"] = "Renew every staff contract that is about to run out and lift the roster's average morale to %d within %s - or people resign." % [STAFF_CRISIS_MORALE, UITheme.plural(int(STAFF_CRISIS_DAYS / 7.0), "week")]
			what = "The crew is working to rule: the coaches do the bare minimum, and training has slowed by %d%%." % int(round((1.0 - STAFF_TRAINING_PENALTY) * 100.0))
	GameState.boardroom.crises.append(crisis)
	_log(kind, "%s: %s" % [CRISIS_NAMES[kind], what], false)
	Inbox.post("Board", CRISIS_NAMES[kind], "%s %s" % [what, crisis["demand"]], "res://ui/screens/boardroom_screen.tscn")


## Has what the crisis demands been done?
static func _crisis_met(crisis: Dictionary) -> bool:
	var since: int = int(crisis["started_day"])
	match String(crisis["kind"]):
		"tv":
			for show in GameState.events:
				if show.is_completed and show.scheduled_total_days >= since and show.tv_deal_id == String(crisis["deal_id"]) and show.stars >= TV_CRISIS_STARS:
					return true
		"sponsors":
			if count_within(GameState.boardroom.cancelled_show_days, GameState.get_total_days_elapsed(), GameState.get_total_days_elapsed() - since) > 0:
				return false
			for show in GameState.events:
				if show.is_completed and show.scheduled_total_days >= since and show.stars >= SPONSOR_CRISIS_STARS:
					return true
		"roster":
			if GameState.roster.is_empty():
				return true
			return get_average_roster_morale() >= ROSTER_CRISIS_MORALE
		"fans":
			# A great show, or a flagship that didn't flop.
			for show in GameState.events:
				if show.is_completed and show.scheduled_total_days >= since and (show.stars >= FAN_CRISIS_STARS or (show.is_flagship and show.stars >= Market.FLAGSHIP_FLOP)):
					return true
		"venues":
			return _cancellations_since(since) == 0 and _best_fill_since(since) >= VENUE_CRISIS_FILL
		"staff":
			return get_expiring_staff().is_empty() and (GameState.roster.is_empty() or get_average_roster_morale() >= STAFF_CRISIS_MORALE)
	return false


# --- Negotiating a crisis ----------------------------------------------------------------------------------------

## Buying time: how many days it adds to the deadline (once per crisis), and what it costs with that stakeholder and the board.
const NEGOTIATE_EXTRA_DAYS: int = 14
const NEGOTIATE_TIME_COST: int = 3
const NEGOTIATE_TIME_BOARD_COST: int = 2
## Settling: the board's view of a crisis bought off rather than earned.
const NEGOTIATE_PAY_BOARD_COST: int = 3
## Per kind: what settling is called and what it is, and what buying time is.
const NEGOTIATIONS: Dictionary = {
	"tv": {"pay": "Offer a make-good", "pay_text": "Pay the network two episodes' worth to keep the show on the air.",
		"time": "Ask the network for more time", "time_text": "Plead for another chance - the network will want to see it."},
	"sponsors": {"pay": "Offer a sponsor rebate", "pay_text": "Hand the remaining sponsors a rebate to keep them on board.",
		"time": "Arrange a meeting with the sponsors", "time_text": "Talk them round for now - they'll still expect results."},
	"roster": {"pay": "Pay locker-room bonuses", "pay_text": "A bonus for everyone on the roster (and a lift in morale) to calm things down.",
		"time": "Hold a locker-room meeting", "time_text": "Promise things will change - it buys a little time."},
	"fans": {"pay": "Run a fan appreciation giveaway", "pay_text": "Free tickets and merchandise to win the fans back.",
		"time": "Issue a public apology", "time_text": "Say sorry in public. Humbling - but the boycott waits a while."},
	"venues": {"pay": "Pay the venues up front", "pay_text": "Settle future hire in advance so the buildings stop worrying.",
		"time": "Negotiate with the venues", "time_text": "Talk them into a little more patience."},
	"staff": {"pay": "Pay retention bonuses", "pay_text": "A month's pay as a bonus for the backstage crew (and a lift in their morale).",
		"time": "Promise the crew changes", "time_text": "A staff meeting and promises - it buys time, not goodwill."},
}


## What settling this crisis would cost right now (scaled to the promotion's tier and, for bonuses, to the payroll).
static func get_settlement_cost(crisis: Dictionary) -> int:
	var tier: Dictionary = Finances.TIERS.get(GameState.promotion.tier, Finances.TIERS["National"])
	match String(crisis["kind"]):
		"tv":
			var deal: Dictionary = Finances.get_tv_deal(String(crisis.get("deal_id", "")))
			return 2 * int(deal.get("fee_per_episode", tier["tv_fee"]))
		"sponsors":
			return int(round(1.5 * int(tier["sponsor_fee"])))
		"roster":
			var wages: int = 0
			for w in GameState.roster:
				wages += w.salary_per_show
			return wages * 3
		"fans":
			return int(round(float(tier["ticket"]) * int(tier["capacity"])))
		"venues":
			return int(round(3.0 * int(tier["capacity"]) * float(tier["venue_per_seat"])))
		"staff":
			var salaries: int = 0
			for member in Staff.get_staff():
				salaries += member.salary_per_month
			return salaries
	return 0


## The ways out of an open crisis: [{"id" ("pay" | "time"), "label", "text", "cost" (money; 0 for time), "available" (bool), "reason"}].
static func get_negotiation_options(crisis: Dictionary) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if String(crisis.get("status", "")) != "open":
		return options
	var info: Dictionary = NEGOTIATIONS.get(String(crisis["kind"]), {})
	if info.is_empty():
		return options
	var cost: int = get_settlement_cost(crisis)
	var affordable: bool = GameState.finances.balance >= cost
	options.append({"id": "pay", "label": String(info["pay"]), "text": String(info["pay_text"]), "cost": cost, "available": affordable,
		"reason": "" if affordable else "You can't afford it."})
	var extended: bool = bool(crisis.get("extended", false))
	options.append({"id": "time", "label": String(info["time"]), "text": "%s (+%d days)" % [String(info["time_text"]), NEGOTIATE_EXTRA_DAYS], "cost": 0,
		"available": not extended, "reason": "You've already bought time on this one." if extended else ""})
	return options


## Takes one of get_negotiation_options' ways out. "pay": the crisis ends now (half the relief of meeting the demand, the board unimpressed);
## "time": the deadline moves NEGOTIATE_EXTRA_DAYS later, once, at a small cost in confidence. Returns "" or why not.
static func negotiate(crisis: Dictionary, option_id: String) -> String:
	var chosen: Dictionary = {}
	for option in get_negotiation_options(crisis):
		if option["id"] == option_id:
			chosen = option
	if chosen.is_empty():
		return "That crisis is already over."
	if not bool(chosen["available"]):
		return String(chosen["reason"])
	var kind: String = String(crisis["kind"])
	if option_id == "pay":
		var cost: int = int(chosen["cost"])
		Finances.record_expense("Penalties", cost, "%s - %s" % [CRISIS_NAMES[kind], chosen["label"]])
		# The bonuses lift the people they were paid to.
		if kind == "roster":
			for w in GameState.roster:
				w.morale = clampi(w.morale + 6, 0, 100)
		elif kind == "staff":
			for member in Staff.get_staff():
				member.morale = mini(member.morale + 10, 100)
		crisis["status"] = "averted"
		crisis["outcome"] = "Settled: %s (%s)." % [String(chosen["label"]).to_lower(), UITheme.money(cost)]
		record_boost(kind, int(CRISIS_RELIEF / 2.0), "%s settled - %s." % [CRISIS_NAMES[kind], String(chosen["label"]).to_lower()])
		record_hit("board", NEGOTIATE_PAY_BOARD_COST, "The board noted you paid your way out of the %s." % String(CRISIS_NAMES[kind]).to_lower())
		Inbox.post("Board", "%s settled" % CRISIS_NAMES[kind], "You chose to %s, at a cost of %s. The crisis is over - though the board would rather you had earned it." % [
			String(chosen["label"]).to_lower(), UITheme.money(cost)], "res://ui/screens/boardroom_screen.tscn")
	else:
		crisis["deadline_day"] = int(crisis["deadline_day"]) + NEGOTIATE_EXTRA_DAYS
		crisis["extended"] = true
		record_hit(kind, NEGOTIATE_TIME_COST, "%s: %s bought some time." % [CRISIS_NAMES[kind], String(chosen["label"]).to_lower()])
		record_hit("board", NEGOTIATE_TIME_BOARD_COST, "The board is watching the %s closely." % String(CRISIS_NAMES[kind]).to_lower())
	return ""


static func _avert(crisis: Dictionary) -> void:
	var kind: String = String(crisis["kind"])
	crisis["status"] = "averted"
	crisis["outcome"] = "Averted."
	record_boost(kind, CRISIS_RELIEF, "%s averted - you delivered." % CRISIS_NAMES[kind])
	Inbox.post("Board", "%s averted" % CRISIS_NAMES[kind], "You met the demand (%s). The pressure is off - for now." % String(crisis["demand"]).to_lower(), "res://ui/screens/boardroom_screen.tscn")


static func _fail(crisis: Dictionary) -> void:
	var kind: String = String(crisis["kind"])
	crisis["status"] = "failed"
	var what: String = ""
	match kind:
		"tv":
			var deal: Dictionary = Finances.get_tv_deal(String(crisis["deal_id"]))
			if not deal.is_empty():
				what = "%s cancelled %s." % [deal["network"], deal["show_name"]]
				Finances.cancel_tv_deal(String(crisis["deal_id"]), "the promotion didn't deliver.")
			else:
				what = "The deal was already over."
			record_hit("board", 5, "The board is furious the TV deal was lost.")
		"sponsors":
			var walked: String = Finances.break_sponsor_deal("the promotion didn't turn things around.")
			what = ("%s walked away too." % walked) if walked != "" else "The sponsors are gone."
		"roster":
			var walked_out: Array[String] = _walk_out_unhappiest(ROSTER_CRISIS_WALKOUTS)
			what = ("%s walked out." % ", ".join(PackedStringArray(walked_out))) if not walked_out.is_empty() else "The locker room simmers."
		"fans":
			_hit("fans", FAN_FAIL_HIT, "The boycott went ahead - fans stayed away.")
			var state: BoardroomState = GameState.boardroom
			state.reputation["fans"] = clampi(int(state.reputation["fans"]) - FAN_FAIL_REPUTATION, 0, 100)
			crisis["penalty_until_day"] = GameState.get_total_days_elapsed() + FAN_MERCH_DAYS - 1
			what = "The boycott went ahead: the fans' trust has taken a lasting knock, and merchandise sells %d%% less for %s." % [int(round((1.0 - FAN_MERCH_PENALTY) * 100.0)), UITheme.plural(FAN_MERCH_DAYS, "day")]
		"venues":
			crisis["penalty_until_day"] = GameState.get_total_days_elapsed() + VENUE_BAN_DAYS - 1
			var moved: Array[String] = _move_off_large_venues()
			what = "The big venues have blacklisted you: no Large Arena, Stadium or big named venue for %s.%s" % [UITheme.plural(VENUE_BAN_DAYS, "day"),
				(" %s moved to an Arena." % ", ".join(PackedStringArray(moved))) if not moved.is_empty() else ""]
		"staff":
			var count: int = 2 if int(GameState.boardroom.confidence["staff"]) < STAFF_DOUBLE_RESIGN_LEVEL else 1
			var resigned: Array[String] = _resign_unhappiest_staff(count)
			what = ("%s resigned." % ", ".join(PackedStringArray(resigned))) if not resigned.is_empty() else "Nobody was left to resign - the crew simmers."
	crisis["outcome"] = what
	_log(kind, "%s not averted: %s" % [CRISIS_NAMES[kind], what], false)
	Inbox.post("Board", "%s: the deadline passed" % CRISIS_NAMES[kind], what, "res://ui/screens/boardroom_screen.tscn")


## (Phase 70) A failed Venue Blacklist Warning: every upcoming show booked into a building the blacklist covers is moved to a generic
## Arena (and so is a weekly series held in a Large Arena or Stadium, so its new episodes aren't). Returns the shows' names.
static func _move_off_large_venues() -> Array[String]:
	var moved: Array[String] = []
	for series in GameState.show_series:
		if BANNED_VENUE_SIZES.has(series.venue):
			series.venue = Market.DEFAULT_VENUE
	for show in GameState.events:
		if show.is_completed or show.is_cancelled or check_venue_allowed(show) == "":
			continue
		show.venue_name = ""
		show.venue = Market.DEFAULT_VENUE
		moved.append(show.show_name)
	return moved


## (Phase 70) A failed work-to-rule: the `count` unhappiest staff resign (Staff.resign - they walk out, so no severance is owed).
## Returns their names.
static func _resign_unhappiest_staff(count: int) -> Array[String]:
	var crew: Array[StaffMember] = Staff.get_staff().duplicate()
	crew.sort_custom(func(a: StaffMember, b: StaffMember) -> bool: return a.morale < b.morale)
	var names: Array[String] = []
	for member in crew.slice(0, count):
		names.append("%s (%s)" % [member.staff_name, member.role])
		Staff.resign(member)
	return names


## The `count` unhappiest roster wrestlers (morale under 45, not already out) walk out (Resistance._walk_out). Returns their names.
static func _walk_out_unhappiest(count: int) -> Array[String]:
	var candidates: Array[Wrestler] = []
	for w in GameState.roster:
		if w.morale < 45 and not Resistance.is_walked_out(w) and w.walkout_from_day < 0 and not w.is_injured:
			candidates.append(w)
	candidates.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.morale < b.morale)
	var names: Array[String] = []
	for w in candidates.slice(0, count):
		Resistance._walk_out(w)
		names.append(w.wrestler_name)
	return names


# --- Internals ---------------------------------------------------------------------

## Moves a stakeholder's confidence by `delta` (rounded); their reputation
## follows at a quarter of the size. If show_name is given and the move is
## big enough (log_threshold or more), the reason is added to the log.
static func _adjust(id: String, delta: float, show_name: String = "", log_threshold: int = 2) -> void:
	var state: BoardroomState = GameState.boardroom
	# Diminishing returns: people who are already delighted are harder to
	# impress - above 60, good news counts for less (down to DIMINISHING_AT_100
	# of its size at 100).
	var effective: float = delta
	var current: int = state.confidence[id]
	if delta > 0.0 and current > 60:
		effective *= 1.0 - (current - 60) / 40.0 * (1.0 - DIMINISHING_AT_100)
	var change: int = int(round(effective))
	if change == 0:
		return
	state.confidence[id] = clampi(int(state.confidence[id]) + change, 0, 100)
	state.reputation[id] = clampi(int(state.reputation[id]) + int(round(change * 0.25)), 0, 100)

	if show_name != "" and absi(change) >= log_threshold and REASONS.has(id):
		var reason: String = REASONS[id][0 if change > 0 else 1] % show_name
		_log(id, reason, change > 0)


## A one-off boost from outside the boardroom (a flagship event that delivered...): confidence rises by
## `points` (with the usual diminishing returns when already high), reputation follows, and the reason is logged.
static func record_boost(id: String, points: int, reason: String) -> void:
	if GameState.boardroom != null and points > 0:
		_adjust(id, float(points))
		_log(id, reason, true)


## A one-off hit from outside the boardroom (a release that upset the locker room...):
## confidence falls by `points`, reputation by half that, and the reason is logged.
static func record_hit(id: String, points: int, reason: String) -> void:
	if GameState.boardroom != null:
		_hit(id, points, reason)


## A one-off hit (cancellation): confidence in full, reputation at half.
static func _hit(id: String, points: int, reason: String) -> void:
	if points <= 0:
		return
	var state: BoardroomState = GameState.boardroom
	state.confidence[id] = clampi(int(state.confidence[id]) - points, 0, 100)
	@warning_ignore("integer_division")
	state.reputation[id] = clampi(int(state.reputation[id]) - points / 2, 0, 100)
	_log(id, reason, false)


static func _log(id: String, text: String, good: bool) -> void:
	var state: BoardroomState = GameState.boardroom
	state.log.append({
		"date": GameState.get_date_from_total_days(GameState.get_total_days_elapsed()),
		"stakeholder": id,
		"text": text,
		"good": good,
	})
	_trim(state.log, LOG_LENGTH)


## Drops the oldest entries so an array never holds more than `limit`.
static func _trim(items: Array, limit: int) -> void:
	while items.size() > limit:
		items.pop_front()


## Mean of an array of numbers (0 if empty).
static func average(values: Array) -> float:
	var total: float = 0.0
	for value in values:
		total += value
	return total / maxf(values.size(), 1.0)


## How many of these day numbers fall within the last `window` days.
static func count_within(days: Array, today: int, window: int) -> int:
	var count: int = 0
	for day in days:
		if today - int(day) <= window:
			count += 1
	return count


# =================================================================================================================
# Phase 75 - ROSTER GUIDELINES, FACILITIES AND BOARD REQUESTS
# =================================================================================================================
#
# ROSTER GUIDELINES (check_roster_quotas, every Monday): the board's view of a sensible roster for the tier (ROSTER_QUOTAS) - a total between
# min and max (the max sits a little under FreeAgency's hard cap), no more than max_stars main eventers (the tier's star_standing+ -
# wages), at least min_openers lower-carders (under its opener_standing) and, with the women's division on, min_women women. Grants from the
# board (Promotion.board_roster_bonus / board_star_bonus) raise the limits. A breach first gets a WARNING memo; still there a week later, it
# costs board confidence every Monday (its severity, 1-4) until fixed, with a reminder memo at most once a month.
#
# FACILITIES: a training facility (level 0-4) and a development academy (0-3) - see get_training_facility_level / get_academy_facility_level.
# The effects live with the systems they change (Training.get_facility_*, Development.get_places / make_prospect); the monthly upkeep is
# charged by Finances.monthly_update (get_facility_upkeep, the "Facilities" expense).
#
# BOARD REQUESTS (get_available_board_requests / submit_board_request): ask the owners for more roster places, a bigger star allowance, a
# staff slot, or a facility upgrade. The board needs BOARD_REQUEST_MIN_CONFIDENCE confidence, and each request its own cash / profit test;
# a facility is paid for up front and adds upkeep. A turned-down request can't be asked again for REJECT_COOLDOWN_DAYS; facility upgrades
# are at least FACILITY_COOLDOWN_DAYS apart.

## Per tier: the roster size the board wants (min-max), the most main eventers (max_stars) and the fewest lower-carders (min_openers) and
## women (min_women). A MAIN EVENTER is standing (Resistance.get_standing) star_standing or more, a LOWER-CARDER under opener_standing -
## by tier, since a Global roster's standing runs well above an Independent's (tuned so every preset starts inside the guidelines).
## (Phase 94) Resized with the rosters (Promotion.ROSTER_RANGES): the total brackets the tier's starting range with room either way (the
## max under FreeAgency's cap); the main-eventer allowance fits what a new game actually makes (measured: GWA ~23, MWE ~25, ACW ~19, NPW
## ~11 - a big roster is a pyramid, WrestlerGenerator.shape_card, so its extra hundred are mostly lower-carders), and the lower card and
## women the board wants grow with the roster.
const ROSTER_QUOTAS: Dictionary = {
	"Global": {"min": 110, "max": 210, "max_stars": 28, "min_openers": 20, "min_women": 15, "star_standing": 56.0, "opener_standing": 44.0},
	"National": {"min": 45, "max": 120, "max_stars": 20, "min_openers": 10, "min_women": 8, "star_standing": 51.0, "opener_standing": 40.0},
	"Regional": {"min": 24, "max": 50, "max_stars": 6, "min_openers": 4, "min_women": 4, "star_standing": 52.0, "opener_standing": 40.0},
	"Independent": {"min": 8, "max": 28, "max_stars": 4, "min_openers": 1, "min_women": 1, "star_standing": 44.0, "opener_standing": 36.0},
}
## The board leaves a new booker alone for this many days before it starts checking the guidelines.
const QUOTA_GRACE_DAYS: int = 28
## The most a quota breach costs in board confidence in one week.
const QUOTA_MAX_PENALTY: int = 4

## Facility levels a promotion starts on (and an older save reads when unset): [training, academy].
const STARTING_FACILITIES: Dictionary = {"Global": [2, 3], "National": [1, 2], "Regional": [1, 1], "Independent": [0, 0]}
const MAX_TRAINING_LEVEL: int = 4
const MAX_ACADEMY_LEVEL: int = 3
const TRAINING_LEVEL_NAMES: Array[String] = ["Rented Gym", "Basic Gym", "Training Centre", "Performance Centre", "Elite Performance Centre"]
const ACADEMY_LEVEL_NAMES: Array[String] = ["Back Room", "Small School", "Wrestling School", "Development Campus"]
## A facility's price: FACILITY_COST_BASE (by tier) x the level being built (x ACADEMY_COST_FACTOR for the academy). Upkeep a month:
## FACILITY_UPKEEP_SHARE of that base per level held.
const FACILITY_COST_BASE: Dictionary = {"Global": 1500000, "National": 300000, "Regional": 60000, "Independent": 15000}
const ACADEMY_COST_FACTOR: float = 0.8
const FACILITY_UPKEEP_SHARE: float = 0.02

## Board requests.
const BOARD_REQUEST_MIN_CONFIDENCE: int = 50
const STAR_REQUEST_MIN_CONFIDENCE: int = 60
const REJECT_COOLDOWN_DAYS: int = 30
const FACILITY_COOLDOWN_DAYS: int = 60
const ROSTER_REQUEST_STEP: int = 3
## How many times each grant can be won.
const MAX_ROSTER_GRANTS: int = 3
const MAX_STAR_GRANTS: int = 3
const MAX_STAFF_GRANTS: int = 3
## A facility is only approved with this many times its price in the bank.
const FACILITY_CASH_FACTOR: float = 1.5
## More roster places / a staff slot need this many months of overheads in the bank.
const GRANT_CASH_MONTHS: float = 2.0


# --- Facilities -------------------------------------------------------------------------------------------------

static func _starting_facility(index: int) -> int:
	var tier: String = GameState.promotion.tier if GameState.promotion != null else "National"
	return int(STARTING_FACILITIES.get(tier, [1, 1])[index])


static func get_training_facility_level() -> int:
	if GameState.promotion == null:
		return 1
	var level: int = GameState.promotion.training_facility_level
	return clampi(level if level >= 0 else _starting_facility(0), 0, MAX_TRAINING_LEVEL)


static func get_academy_facility_level() -> int:
	if GameState.promotion == null:
		return 1
	var level: int = GameState.promotion.academy_facility_level
	return clampi(level if level >= 0 else _starting_facility(1), 0, MAX_ACADEMY_LEVEL)


static func _facility_base() -> int:
	return int(FACILITY_COST_BASE.get(GameState.promotion.tier, FACILITY_COST_BASE["National"]))


## What building `kind` ("training" | "academy") up to `level` costs.
static func get_facility_cost(kind: String, level: int) -> int:
	var cost: float = _facility_base() * level * (ACADEMY_COST_FACTOR if kind == "academy" else 1.0)
	return int(round(cost / 100.0) * 100.0)


## The monthly upkeep of both facilities as they stand (Finances.monthly_update charges it).
static func get_facility_upkeep() -> int:
	var levels: int = get_training_facility_level() + get_academy_facility_level()
	return int(round(_facility_base() * FACILITY_UPKEEP_SHARE * levels / 10.0) * 10.0)


## The upkeep one more level of a facility would add a month.
static func get_upkeep_per_level() -> int:
	return int(round(_facility_base() * FACILITY_UPKEEP_SHARE / 10.0) * 10.0)


## What the training facility does at this level, in words.
static func describe_training_level(level: int) -> String:
	var parts: Array[String] = []
	if level <= 0:
		parts.append("no Heavy training")
		parts.append("condition recovers %d%% slower" % int(round((1.0 - Training.FACILITY_ZERO_RECOVERY) * 100.0)))
	if level >= 2:
		parts.append("+%d condition recovered a day" % Training.FACILITY_RECOVERY_BONUS)
	var roll: float = Training.get_facility_roll_multiplier_for(level)
	if roll != 1.0:
		parts.append("training %s%d%%" % ["+" if roll > 1.0 else "", int(round((roll - 1.0) * 100.0))])
	return ", ".join(PackedStringArray(parts)) if not parts.is_empty() else "the standard routine"


## What the academy does at this level, in words.
static func describe_academy_level(level: int) -> String:
	return "%d trainee places, prospects with a potential of %d+" % [Development.PLACES_BY_LEVEL[level], Development.MIN_POTENTIAL_BY_LEVEL[level]]


# --- Roster guidelines ------------------------------------------------------------------------------------------

## The tier's guidelines, never tighter than the roster the board handed you (_quota_baseline: its size +2, its main eventers +1, its lower
## card and women), plus any grants.
static func get_roster_quotas() -> Dictionary:
	var base: Dictionary = (ROSTER_QUOTAS.get(GameState.promotion.tier, ROSTER_QUOTAS["National"]) as Dictionary).duplicate()
	var baseline: Dictionary = _quota_baseline()
	base["max"] = maxi(int(base["max"]), int(baseline["total"]) + 2) + GameState.promotion.board_roster_bonus
	base["min"] = mini(int(base["min"]), int(baseline["total"]))
	base["max_stars"] = maxi(int(base["max_stars"]), int(baseline["stars"]) + 1) + GameState.promotion.board_star_bonus
	base["min_openers"] = mini(int(base["min_openers"]), int(baseline["openers"]))
	base["min_women"] = mini(int(base["min_women"]), int(baseline["women"]))
	return base


## The roster as it was when the board first looked (a new game's starting roster; an older save's roster the first time it is read):
## {"total", "stars", "openers", "women"} - kept in quota_state so the board never faults you for the roster it gave you.
static func _quota_baseline() -> Dictionary:
	var state: Dictionary = GameState.boardroom.quota_state
	if not state.has("baseline"):
		var counts: Dictionary = {"total": GameState.roster.size(), "stars": 0, "openers": 0, "women": 0}
		for w in GameState.roster:
			if is_star(w):
				counts["stars"] += 1
			elif is_opener(w):
				counts["openers"] += 1
			if w.is_female():
				counts["women"] += 1
		state["baseline"] = counts
	return state["baseline"]


static func get_star_standing() -> float:
	return float(ROSTER_QUOTAS.get(GameState.promotion.tier, ROSTER_QUOTAS["National"])["star_standing"])


static func get_opener_standing() -> float:
	return float(ROSTER_QUOTAS.get(GameState.promotion.tier, ROSTER_QUOTAS["National"])["opener_standing"])


static func is_star(w: Wrestler) -> bool:
	return Resistance.get_standing(w) >= get_star_standing()


static func is_opener(w: Wrestler) -> bool:
	return Resistance.get_standing(w) < get_opener_standing()


## The roster against the board's guidelines: {"lines": [{"key", "label", "value", "target", "status" ("ok" | "over" | "under"), "text"}],
## "severity" (0-4: what a week of it would cost), "breaches" [keys]}.
static func check_roster_quotas() -> Dictionary:
	var quotas: Dictionary = get_roster_quotas()
	var total: int = GameState.roster.size()
	var stars: int = 0
	var openers: int = 0
	var women: int = 0
	for w in GameState.roster:
		if is_star(w):
			stars += 1
		elif is_opener(w):
			openers += 1
		if w.is_female():
			women += 1
	var lines: Array[Dictionary] = []
	var severity: int = 0
	var breaches: Array[String] = []
	# Total roster.
	var total_status: String = "ok"
	if total > int(quotas["max"]):
		total_status = "over"
		severity += 1 + int((total - int(quotas["max"])) / 3.0)
	elif total < int(quotas["min"]):
		total_status = "under"
		severity += 1
	lines.append({"key": "total", "label": "Total roster", "value": total, "target": "%d-%d" % [quotas["min"], quotas["max"]], "status": total_status,
		"text": "%d on the roster, the board wants %d-%d" % [total, quotas["min"], quotas["max"]]})
	# Stars (wage bloat).
	var star_status: String = "over" if stars > int(quotas["max_stars"]) else "ok"
	if star_status == "over":
		severity += mini(stars - int(quotas["max_stars"]), 2)
	lines.append({"key": "stars", "label": "Main eventers", "value": stars, "target": "%d max" % quotas["max_stars"], "status": star_status,
		"text": "%d main eventers, the board allows %d" % [stars, quotas["max_stars"]]})
	# The lower card.
	var opener_status: String = "under" if openers < int(quotas["min_openers"]) else "ok"
	if opener_status == "under":
		severity += 1
	lines.append({"key": "openers", "label": "Lower card", "value": openers, "target": "%d min" % quotas["min_openers"], "status": opener_status,
		"text": "%d lower-card workers, the board wants at least %d" % [openers, quotas["min_openers"]]})
	# The women's division.
	if bool(Settings.get_value("womens_division")):
		var women_status: String = "under" if women < int(quotas["min_women"]) else "ok"
		if women_status == "under":
			severity += 1
		lines.append({"key": "women", "label": "Women's division", "value": women, "target": "%d min" % quotas["min_women"], "status": women_status,
			"text": "%d women, the board wants at least %d" % [women, quotas["min_women"]]})
	for line in lines:
		if String(line["status"]) != "ok":
			breaches.append(String(line["key"]))
	return {"lines": lines, "severity": mini(severity, QUOTA_MAX_PENALTY), "breaches": breaches}


## "Main eventers: 7 / 6 max (over)" - one line of the guidelines for the UI.
static func describe_quota_line(line: Dictionary) -> String:
	var tag: String = {"over": " (over quota)", "under": " (under quota)"}.get(String(line["status"]), "")
	return "%s: %d / %s%s" % [line["label"], int(line["value"]), line["target"], tag]


## Every Monday (weekly_update): a new breach is warned about first; one still there a week after its warning costs board confidence
## (the week's severity), with a reminder memo at most once a month. Breaches that have been fixed are forgotten.
static func _weekly_quota_check(today: int) -> void:
	if GameState.promotion == null or GameState.roster.is_empty():
		return
	# A new booker gets a few weeks to settle in (their first QUOTA_GRACE_DAYS - Career's start day).
	var started: int = GameState.player.joined_day if GameState.player != null else 0
	if today - started < QUOTA_GRACE_DAYS:
		return
	var state: Dictionary = GameState.boardroom.quota_state
	if not state.has("warned"):
		state["warned"] = {}
	var warned: Dictionary = state["warned"]
	var report: Dictionary = check_roster_quotas()
	var breaches: Array = report["breaches"]
	for key in warned.keys():
		if not breaches.has(key):
			warned.erase(key)
	if breaches.is_empty():
		return
	var texts: Array[String] = []
	for line in report["lines"]:
		if breaches.has(line["key"]):
			texts.append(String(line["text"]))
	var fresh: Array = breaches.filter(func(key): return not warned.has(key))
	var overdue: bool = breaches.any(func(key): return warned.has(key) and today - int(warned[key]) >= 7)
	for key in fresh:
		warned[key] = today
	if not fresh.is_empty():
		Inbox.post("Board", "Board memo: roster guidelines",
			"The board has noticed the roster is outside its guidelines: %s.\n\nPut it right within a week, or it will count against you every week it stays that way. (Boardroom -> Board & Objectives shows the guidelines; the board may grant more room if you ask - Board Requests.)" % "; ".join(PackedStringArray(texts)),
			"res://ui/screens/boardroom_screen.tscn", "quota_warn:%d:%s" % [today, ",".join(PackedStringArray(fresh))])
		return
	if overdue and int(report["severity"]) > 0:
		record_hit("board", int(report["severity"]), "The roster is still outside the board's guidelines (%s)." % "; ".join(PackedStringArray(texts)))
		var month_key: int = GameState.current_year * 12 + GameState.current_month
		if int(state.get("last_memo_month", -1)) != month_key:
			state["last_memo_month"] = month_key
			Inbox.post("Board", "Board memo: roster still outside guidelines",
				"The roster is still outside the board's guidelines: %s. It is costing you the board's confidence every week until it's fixed." % "; ".join(PackedStringArray(texts)),
				"res://ui/screens/boardroom_screen.tscn", "quota_remind:%d" % month_key)


# --- Board requests ---------------------------------------------------------------------------------------------

static func _requests_state() -> Dictionary:
	var state: Dictionary = GameState.boardroom.board_requests
	if not state.has("history"):
		state["history"] = []
	if not state.has("rejected"):
		state["rejected"] = {}
	if not state.has("last_facility_day"):
		state["last_facility_day"] = -9999
	return state


## What you can ask the owners for: [{"id", "label", "text", "current", "next", "cost" (up front), "upkeep" (added a month), "available"
## (bool - worth submitting), "reason" (why not, or what the board will weigh), "facility" (bool)}].
static func get_available_board_requests() -> Array[Dictionary]:
	var promo: Promotion = GameState.promotion
	var requests: Array[Dictionary] = []
	var roster_grants: int = int(promo.board_roster_bonus / ROSTER_REQUEST_STEP)
	requests.append(_request("roster_cap", "Roster Cap Increase", "Room for %d more wrestlers: the roster cap and the board's roster guideline both rise." % ROSTER_REQUEST_STEP,
		"Cap %d" % FreeAgency.get_roster_cap(), "Cap %d" % (FreeAgency.get_roster_cap() + ROSTER_REQUEST_STEP), 0, 0, roster_grants >= MAX_ROSTER_GRANTS, false))
	requests.append(_request("star_allowance", "Extra Star Allowance", "The board allows one more main eventer before it worries about the wage bill.",
		"%d stars" % int(get_roster_quotas()["max_stars"]), "%d stars" % (int(get_roster_quotas()["max_stars"]) + 1), 0, 0, promo.board_star_bonus >= MAX_STAR_GRANTS, false))
	requests.append(_request("staff_slot", "Additional Staff Slot", "One more member of staff can be hired.",
		"%d slots" % Staff.get_slots(), "%d slots" % (Staff.get_slots() + 1), 0, 0, promo.board_staff_bonus >= MAX_STAFF_GRANTS, false))
	var training: int = get_training_facility_level()
	var training_maxed: bool = training >= MAX_TRAINING_LEVEL
	requests.append(_request("training_facility", "Upgrade Training Facilities",
		"%s -> %s: %s." % [TRAINING_LEVEL_NAMES[training], TRAINING_LEVEL_NAMES[mini(training + 1, MAX_TRAINING_LEVEL)], describe_training_level(mini(training + 1, MAX_TRAINING_LEVEL))],
		"Level %d" % training, "Level %d" % mini(training + 1, MAX_TRAINING_LEVEL), 0 if training_maxed else get_facility_cost("training", training + 1),
		0 if training_maxed else get_upkeep_per_level(), training_maxed, true))
	var academy: int = get_academy_facility_level()
	var academy_maxed: bool = academy >= MAX_ACADEMY_LEVEL
	requests.append(_request("academy_facility", "Upgrade Development Academy",
		"%s -> %s: %s." % [ACADEMY_LEVEL_NAMES[academy], ACADEMY_LEVEL_NAMES[mini(academy + 1, MAX_ACADEMY_LEVEL)], describe_academy_level(mini(academy + 1, MAX_ACADEMY_LEVEL))],
		"Level %d" % academy, "Level %d" % mini(academy + 1, MAX_ACADEMY_LEVEL), 0 if academy_maxed else get_facility_cost("academy", academy + 1),
		0 if academy_maxed else get_upkeep_per_level(), academy_maxed, true))
	for request in requests:
		if bool(request["available"]):
			var problem: String = _check_request(request)
			request["reason"] = problem
			request["available"] = problem == "" or problem.begins_with("The board")
	return requests


static func _request(id: String, label: String, text: String, current: String, next: String, cost: int, upkeep: int, maxed: bool, facility: bool) -> Dictionary:
	return {"id": id, "label": label, "text": text, "current": current, "next": next, "cost": cost, "upkeep": upkeep,
		"available": not maxed, "reason": "Already at the maximum." if maxed else "", "facility": facility}


## "" if the request can be put to the board now, or why not: cooldowns first (you can't even ask), then what the board will turn it down
## for (those start "The board" - the request can still be submitted, and will be refused with that reason).
static func _check_request(request: Dictionary) -> String:
	var state: Dictionary = _requests_state()
	var today: int = GameState.get_total_days_elapsed()
	var id: String = String(request["id"])
	var rejected_day: int = int(state["rejected"].get(id, -9999))
	if today - rejected_day < REJECT_COOLDOWN_DAYS:
		return "Turned down recently - you can ask again in %s." % UITheme.plural(REJECT_COOLDOWN_DAYS - (today - rejected_day), "day")
	if bool(request["facility"]) and today - int(state["last_facility_day"]) < FACILITY_COOLDOWN_DAYS:
		# (Not "The board ..." - that prefix marks a reason the board would turn it DOWN; this is a cooldown - see submit_board_request.)
		return "One facility project at a time: the next can be put to the board in %s (every %d days)." % [UITheme.plural(FACILITY_COOLDOWN_DAYS - (today - int(state["last_facility_day"])), "day"), FACILITY_COOLDOWN_DAYS]
	return _board_verdict(request)


## Why the board would say no ("" = yes): confidence, then the money each request needs.
static func _board_verdict(request: Dictionary) -> String:
	var confidence: int = int(GameState.boardroom.confidence["board"])
	var needed: int = STAR_REQUEST_MIN_CONFIDENCE if request["id"] == "star_allowance" else BOARD_REQUEST_MIN_CONFIDENCE
	# (Phase 79) The board hears out a booker with a name in the business at a little lower confidence.
	needed -= Career.get_board_confidence_relief()
	if confidence < needed:
		return "The board won't consider requests until its confidence in you is higher (it is %s)." % GameState.get_confidence_tier(confidence).to_lower()
	var cash: int = int(GameState.finances.balance)
	var last_net: int = Finances.get_last_month_net() if Finances.has_month_history() else 0
	match String(request["id"]):
		"roster_cap", "staff_slot":
			var needed_cash: int = int(round(Finances.get_base_overheads() * GRANT_CASH_MONTHS))
			if cash < needed_cash:
				return "The board wants at least %s in the bank before taking on more wages." % UITheme.money(needed_cash)
		"star_allowance":
			if last_net <= 0:
				return "The board won't add to the star budget after a month that lost money."
		"training_facility", "academy_facility":
			var needed_cash: int = int(round(int(request["cost"]) * FACILITY_CASH_FACTOR))
			if cash < needed_cash:
				return "The board wants %s in the bank (the %s build and a cushion) before it breaks ground." % [UITheme.money(needed_cash), UITheme.money(int(request["cost"]))]
			if last_net < 0:
				return "The board won't fund building work after a month that lost money."
	return ""


## Puts a request to the board: {"result": "accepted" | "rejected" | "cooldown" | "maxed" | "unknown", "reason": String, "label": String}.
## Accepted: facilities are paid for now (Finances "Facilities") and take effect at once, as do the grants. Rejected: that request can't be
## asked again for REJECT_COOLDOWN_DAYS.
static func submit_board_request(request_id: String) -> Dictionary:
	var request: Dictionary = {}
	for candidate in get_available_board_requests():
		if candidate["id"] == request_id:
			request = candidate
	if request.is_empty():
		return {"result": "unknown", "reason": "The board doesn't know that request.", "label": request_id}
	var state: Dictionary = _requests_state()
	var today: int = GameState.get_total_days_elapsed()
	var label: String = String(request["label"])
	if String(request["reason"]) == "Already at the maximum.":
		return {"result": "maxed", "reason": "That is already as far as it goes.", "label": label}
	var reason: String = String(request["reason"])
	if reason != "" and not reason.begins_with("The board"):
		return {"result": "cooldown", "reason": reason, "label": label}
	if reason != "":
		state["rejected"][request_id] = today
		_log_request(request, false, reason)
		record_hit("board", 1, "The board turned down your request: %s." % label.to_lower())
		return {"result": "rejected", "reason": reason, "label": label}
	var promo: Promotion = GameState.promotion
	var note: String = ""
	match request_id:
		"roster_cap":
			promo.board_roster_bonus += ROSTER_REQUEST_STEP
			note = "The roster cap is now %d." % FreeAgency.get_roster_cap()
		"star_allowance":
			promo.board_star_bonus += 1
			note = "The board now allows %d main eventers." % int(get_roster_quotas()["max_stars"])
		"staff_slot":
			promo.board_staff_bonus += 1
			note = "You can now employ %d staff." % Staff.get_slots()
		"training_facility":
			Finances.record_expense("Facilities", int(request["cost"]), "Training facility upgrade to level %d" % (get_training_facility_level() + 1))
			promo.training_facility_level = get_training_facility_level() + 1
			state["last_facility_day"] = today
			note = "Now a %s (level %d): %s. Upkeep is %s a month." % [TRAINING_LEVEL_NAMES[get_training_facility_level()], get_training_facility_level(), describe_training_level(get_training_facility_level()), UITheme.money(get_facility_upkeep())]
		"academy_facility":
			Finances.record_expense("Facilities", int(request["cost"]), "Development academy upgrade to level %d" % (get_academy_facility_level() + 1))
			promo.academy_facility_level = get_academy_facility_level() + 1
			state["last_facility_day"] = today
			note = "Now a %s (level %d): %s. Upkeep is %s a month." % [ACADEMY_LEVEL_NAMES[get_academy_facility_level()], get_academy_facility_level(), describe_academy_level(get_academy_facility_level()), UITheme.money(get_facility_upkeep())]
	_log_request(request, true, note)
	Inbox.post("Board", "Board approves: %s" % label, "The board has approved your request. %s" % note, "res://ui/screens/boardroom_screen.tscn")
	return {"result": "accepted", "reason": note, "label": label}


static func _log_request(request: Dictionary, accepted: bool, reason: String) -> void:
	var history: Array = _requests_state()["history"]
	history.append({"day": GameState.get_total_days_elapsed(), "date": GameState.get_date_from_total_days(GameState.get_total_days_elapsed()),
		"id": request["id"], "label": request["label"], "accepted": accepted, "reason": reason})
	while history.size() > 20:
		history.pop_front()


## Newest first.
static func get_request_history() -> Array:
	var history: Array = _requests_state()["history"].duplicate()
	history.reverse()
	return history


# --- The Action Center (phase 77) ---------------------------------------------------------------------------------

## How far ahead the Action Center looks at the calendar, and what counts as "about to run out".
const ACTION_LOOKAHEAD_DAYS: int = 7
const ACTION_CONTRACT_WEEKS: int = 4
const ACTION_STAFF_MONTHS: int = 1
## A storyline with no segment or match for this long is neglected (it is cooling off).
const ACTION_NEGLECT_DAYS: int = 21
## A show this close with nothing booked (or a card that won't fit its slot) is urgent rather than a warning.
const ACTION_URGENT_DAYS: int = 2
const ACTION_SEVERITY_ORDER: Array[String] = ["urgent", "warning", "info"]

const SHOW_SCREEN: String = "res://ui/screens/event_detail_screen.tscn"
const WRESTLER_SCREEN: String = "res://ui/screens/wrestler_detail_screen.tscn"
const STAFF_SCREEN: String = "res://ui/screens/staff_detail_screen.tscn"
const STORYLINE_SCREEN: String = "res://ui/screens/storyline_detail_screen.tscn"
const BOARDROOM_SCREEN: String = "res://ui/screens/boardroom_screen.tscn"
const LOCKER_ROOM_SCREEN: String = "res://ui/screens/locker_room_screen.tscn"


## Everything waiting on the booker, most pressing first - the Home screen's "Needs Your Attention" panel. Each item is {"severity": "urgent"
## | "warning" | "info", "category": a short tag ("Show", "Contract", ...), "title", "subtitle", "target_screen" (scene path), "tab" (the
## tab to open it on, "" for the screen's own), "metadata" (the Show / Wrestler / StaffMember / Storyline to select first, or null)}.
## Pure reading: nothing is changed, so the screen can call it on every rebuild.
static func get_action_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	if GameState.promotion == null or GameState.boardroom == null:
		return items
	var today: int = GameState.get_total_days_elapsed()
	_action_shows(items, today)
	_action_contracts(items)
	_action_crises(items)
	_action_storylines(items, today)
	_action_board(items)
	# Most pressing first; within a severity, keep the order found (soonest shows lead).
	var ordered: Array[Dictionary] = []
	for severity in ACTION_SEVERITY_ORDER:
		for item in items:
			if item["severity"] == severity:
				ordered.append(item)
	return ordered


static func _action_item(severity: String, category: String, title: String, subtitle: String, target: String, tab: String = "", metadata: Variant = null) -> Dictionary:
	return {"severity": severity, "category": category, "title": title, "subtitle": subtitle, "target_screen": target, "tab": tab, "metadata": metadata}


## "tonight" / "tomorrow" / "in 4 days".
static func _when(days: int) -> String:
	if days <= 0:
		return "tonight"
	if days == 1:
		return "tomorrow"
	return "in %d days" % days


## The next week's shows: nothing booked, a card that won't fit its slot (Shows.get_timing), or someone booked who can't work.
static func _action_shows(items: Array[Dictionary], today: int) -> void:
	var upcoming: Array[Show] = []
	for scheduled in GameState.events:
		var days: int = scheduled.scheduled_total_days - today
		if not scheduled.is_completed and not scheduled.is_cancelled and days >= 0 and days <= ACTION_LOOKAHEAD_DAYS:
			upcoming.append(scheduled)
	upcoming.sort_custom(func(a: Show, b: Show) -> bool: return a.scheduled_total_days < b.scheduled_total_days)
	for scheduled in upcoming:
		var days: int = scheduled.scheduled_total_days - today
		var soon: bool = days <= ACTION_URGENT_DAYS
		if scheduled.matches.is_empty() and scheduled.segments.is_empty():
			items.append(_action_item("urgent" if soon else "warning", "Show", "%s is %s and nothing is booked" % [scheduled.show_name, _when(days)],
				"Book the card: an empty show will have to be cancelled.", SHOW_SCREEN, "", scheduled))
			continue
		var timing: Dictionary = Shows.get_timing(scheduled)
		var problem: String = Shows.describe_timing_problem(scheduled, timing)
		if problem != "":
			var status: String = String(timing["status"])
			var severity: String = "info" if status == "light" else ("urgent" if soon else "warning")
			items.append(_action_item(severity, "Runtime", "%s (%s) runs %s" % [scheduled.show_name, _when(days), "long" if status == "over" else "short"],
				problem[0].to_upper() + problem.substr(1) + ".", SHOW_SCREEN, "", scheduled))
		var missing: Array[String] = []
		for booked_name in Market.get_card_names(scheduled):
			var reason: String = MatchTypes.get_ringside_problem(GameState.get_wrestler_by_name(booked_name))
			if reason != "":
				missing.append("%s (%s)" % [booked_name, reason])
		if not missing.is_empty():
			items.append(_action_item("urgent" if soon else "warning", "Card", "%s: %s can't work %s" % [scheduled.show_name, UITheme.plural(missing.size(), "booked wrestler"), _when(days)],
				", ".join(PackedStringArray(missing)) + " - substitute or rebook.", SHOW_SCREEN, "", scheduled))


## Wrestlers with ACTION_CONTRACT_WEEKS or fewer weeks left, and staff with ACTION_STAFF_MONTHS or fewer months.
static func _action_contracts(items: Array[Dictionary]) -> void:
	var wrestlers: Array[Wrestler] = GameState.roster.filter(func(w: Wrestler) -> bool: return w.contract_weeks_remaining <= ACTION_CONTRACT_WEEKS)
	wrestlers.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.contract_weeks_remaining < b.contract_weeks_remaining)
	for w in wrestlers:
		var weeks: int = w.contract_weeks_remaining
		items.append(_action_item("urgent" if weeks <= 1 else "warning", "Contract", "%s's contract %s" % [w.wrestler_name, "runs out this week" if weeks <= 1 else "ends in %d weeks" % weeks],
			"Renew, or let them go - after that they are a free agent.", WRESTLER_SCREEN, "Contract & Promises", w))
	if GameState.staff_state == null:
		return
	for member in Staff.get_staff():
		if member.contract_months_remaining <= ACTION_STAFF_MONTHS:
			items.append(_action_item("warning", "Staff", "%s's contract (%s) %s" % [member.staff_name, member.role, "has run out" if member.contract_months_remaining <= 0 else "ends this month"],
				"Renew it from their staff page.", STAFF_SCREEN, "", member))


## Open stakeholder crises (deadlines) and backstage incidents waiting for a decision.
static func _action_crises(items: Array[Dictionary]) -> void:
	for crisis in get_open_crises():
		items.append(_action_item("urgent", "Crisis", "%s - %s" % [CRISIS_NAMES[crisis["kind"]], describe_time_left(crisis)],
			String(crisis.get("demand", "")), BOARDROOM_SCREEN, "Board & Objectives"))
	for incident in Discipline.get_open():
		items.append(_action_item("warning", "Discipline", "%s: %s" % [Discipline.KIND_LABELS[incident["kind"]], incident["wrestler"]],
			"Decide how to handle it: %s" % incident["text"], LOCKER_ROOM_SCREEN, "Leadership & Discipline"))


## Active storylines nothing has fed for ACTION_NEGLECT_DAYS.
static func _action_storylines(items: Array[Dictionary], today: int) -> void:
	for story in Storylines.get_active():
		var idle: int = today - story.last_beat_day
		if idle > ACTION_NEGLECT_DAYS:
			items.append(_action_item("warning", "Storyline", "%s has gone quiet" % story.storyline_name,
				"No segment or match for %d days - the heat (%s) is cooling. Book a beat." % [idle, Storylines.get_heat_label(story.heat)], STORYLINE_SCREEN, "", story))


## The board: roster guidelines broken, and a facility project the board would back right now.
static func _action_board(items: Array[Dictionary]) -> void:
	var report: Dictionary = check_roster_quotas()
	for line in report["lines"]:
		if String(line["status"]) != "ok":
			items.append(_action_item("warning", "Board", "Roster outside the board's guidelines", String(line["text"])[0].to_upper() + String(line["text"]).substr(1) + ".",
				BOARDROOM_SCREEN, "Board & Objectives"))
	for request in get_available_board_requests():
		if bool(request["facility"]) and bool(request["available"]) and String(request["reason"]) == "" and GameState.finances.balance >= int(request["cost"]):
			items.append(_action_item("info", "Board", "The board would back: %s" % request["label"],
				"%s (%s up front)." % [request["text"], UITheme.money(int(request["cost"]))], BOARDROOM_SCREEN, "Board & Objectives"))
