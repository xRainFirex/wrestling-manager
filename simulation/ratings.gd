extends RefCounted
class_name Ratings

## TV RATINGS - pure logic, no UI. Every TV Show you run earns a RATING when it is run (record_show): a number of
## rating points that depends on the promotion's size, how good the show was (stars), how full the building was and how
## happy the network is. Every Monday (weekly_update) the week that just ended is written into
## GameState.ratings_history: your average, each rival's rating (its quality, fan base and momentum, with a bit of
## luck), and a BATTLE for every one of your TV shows that aired on the same night as a rival's:
## A battle is judged against what each promotion's SIZE should earn (the ratings are divided by BASE for the tier), so a
## National show isn't doomed against a Global one: beating your weight is what counts.
## - win by 12% or more: the network is pleased (TV confidence up, more for a rout) and the rival loses momentum;
## - lose by 11% or more: the network is not (TV confidence down) and the rival gains momentum;
## - closer than that, nothing changes.
## An Independent promotion has no TV Show, so it is not in the ratings (the rivals still are).
## Each rival's weekly rating also gets a simulated card behind it (Rivals.run_show - phase 56), and a hot Cross-Promotional Invasion
## storyline lifts the rating of a show its lead is on (Storylines.get_rating_bonus).
## The Rivals screen's Ratings tab displays it.
## (Phase 76) A show's TIME SLOT scales its rating (Finances.TV_SLOTS "ratings": prime time x1.3, late night x0.6) - so it counts in the
## battles too - and a PRE-TAPED episode is rated on its broadcast date (record_broadcast), 15% lower if spoilers leaked.

## Rating points a typical show earns, by tier.
const BASE: Dictionary = {"Global": 3.2, "National": 2.0, "Regional": 1.1, "Independent": 0.45}
const HISTORY_KEPT: int = 26
const WIN_RATIO: float = 1.12
const LOSS_RATIO: float = 0.89
const ROUT_RATIO: float = 1.4
## Network confidence for winning a ratings battle (a rout gets RATINGS_ROUT_BOOST). They were 2 / 3 until the year-long playtest, where
## beating the same rivals every week pushed the network to 100 whatever the shows were like; a loss still costs 2.
const RATINGS_WIN_BOOST: int = 1
const RATINGS_ROUT_BOOST: int = 2
## Network confidence lost for a ratings defeat (was 2), and how far one battle swings the rival's momentum either way (was 3). The
## three-year stress test found a snowball: momentum fades 10% a week, so a +/-3 swing every week settled at the +/-30 cap - a rival that
## beat you once kept getting 30% stronger (a Regional promotion lost its TV deal in its first year), one you beat kept getting weaker.
const RATINGS_LOSS_HIT: int = 1
const RATINGS_MOMENTUM_SWING: float = 1.0


static func get_base(tier: String) -> float:
	return float(BASE.get(tier, 1.0))


## The rating of a show: bigger promotion, better show, fuller building and a happier network all raise it.
static func compute(base: float, stars: float, fill: float, tv_confidence: float) -> float:
	return base * (0.45 + 0.17 * clampf(stars, 0.0, 5.0)) * (0.7 + 0.6 * clampf(fill, 0.0, 1.0)) * (0.85 + 0.3 * clampf(tv_confidence, 0.0, 1.0))


## Called when a show has been run (the finance report is filled in): files its star rating and, for a TV Show, its TV
## rating on the Show.
static func record_show(show: Show, stars: float) -> void:
	show.stars = stars
	# (Phase 76) A pre-taped episode is rated when it airs (record_broadcast).
	if show.show_type != "TV Show" or show.broadcast_pending:
		return
	show.rating = compute_show_rating(show, stars)


## (Phase 76) A pre-taped episode has aired: it is rated now, from the stars it earned at the taping - SPOILER_RATING_HIT lower if the
## results leaked first.
static func record_broadcast(show: Show) -> void:
	var rating: float = compute_show_rating(show, show.stars)
	if show.spoilers_leaked:
		rating *= 1.0 - SPOILER_RATING_HIT
	show.rating = snappedf(rating, 0.01)


## (Phase 76) How much a spoiler leak takes off a taped episode's rating.
const SPOILER_RATING_HIT: float = 0.15


## A TV Show's rating from its stars and finance report (see compute), with the invasion storyline bonus, the fan segments and (phase 76)
## its time slot (Finances.get_slot_rating_multiplier).
static func compute_show_rating(show: Show, stars: float) -> float:
	var fill: float = 0.5
	if not show.finance_report.is_empty() and int(show.finance_report.get("capacity", 0)) > 0:
		fill = float(show.finance_report["attendance"]) / float(show.finance_report["capacity"])
	var confidence: float = float(GameState.boardroom.confidence["tv"]) / 100.0
	# An inter-promotional war on the card brings in the curious (phase 56 - see Storylines.get_rating_bonus).
	var invasion: float = 1.0 + Storylines.get_rating_bonus(show)
	# ...and the fan segments who watch TV (casuals most) tune in more when they're happy with you (see FanSegments).
	return snappedf(compute(get_base(GameState.promotion.tier), stars, fill, confidence) * invasion * FanSegments.get_tv_multiplier() * Finances.get_slot_rating_multiplier(show), 0.01)


## A rival's rating this week.
static func rate_rival(rival: Rival) -> float:
	var stars: float = 1.4 + rival.quality / 100.0 * 3.2
	var fill: float = 0.5 + rival.fan_base / 200.0
	var value: float = compute(get_base(rival.tier), stars, fill, 0.5)
	value *= (1.0 + rival.momentum / 100.0) * randf_range(0.92, 1.08)
	return snappedf(value, 0.01)


static func _weekday(day: int) -> int:
	return ((day % 7) + 7) % 7


## Every Monday: writes last week into the history and fights the ratings battles.
static func weekly_update() -> void:
	if GameState.promotion == null:
		return
	var today: int = GameState.get_total_days_elapsed()
	var yours: Array[Show] = []
	for show in GameState.events:
		if show.show_type == "TV Show" and show.is_completed and show.rating > 0.0 and show.scheduled_total_days >= today - 7 and show.scheduled_total_days < today:
			yours.append(show)

	var entry: Dictionary = {
		"day": today, "date": GameState.get_date_from_total_days(today - 1), "ratings": {}, "nights": {}, "shows": [], "battles": [],
	}
	var promotion_name: String = GameState.promotion.promotion_name
	if not yours.is_empty():
		var total: float = 0.0
		for show in yours:
			total += show.rating
			entry["shows"].append({"name": show.show_name, "night": _weekday(show.scheduled_total_days), "rating": show.rating})
		entry["ratings"][promotion_name] = snappedf(total / yours.size(), 0.01)
		entry["nights"][promotion_name] = _weekday(yours[0].scheduled_total_days)
	# (Phase 104) Every one of a rival's weekly shows is rated and carded (Rivals.run_weekly); its main show's rating is its line here.
	var aired_by: Dictionary = {}
	for rival in Rivals.get_active():
		aired_by[rival] = Rivals.run_weekly(rival)
		entry["ratings"][rival.rival_name] = rival.last_rating
		entry["nights"][rival.rival_name] = rival.tv_weekday

	for show in yours:
		var night: int = _weekday(show.scheduled_total_days)
		for rival in Rivals.get_active():
			for aired in aired_by.get(rival, []):
				if int(aired["weekday"]) == night:
					entry["battles"].append(_fight(show, rival, aired))

	GameState.ratings_history.append(entry)
	while GameState.ratings_history.size() > HISTORY_KEPT:
		GameState.ratings_history.pop_front()


## One ratings battle: your show against a rival's show on the same night (`aired`, from Rivals.run_weekly: its name, night, kind and
## rating). Returns its record. (Phase 104) A rival's second or development show is judged against what that kind of show should draw.
static func _fight(show: Show, rival: Rival, aired: Dictionary) -> Dictionary:
	var theirs: float = float(aired["rating"])
	var their_par: float = get_base(rival.tier) * float(Rivals.SHOW_RATING_FACTOR.get(String(aired["kind"]), 1.0))
	var night_name: String = GameState.WEEKDAY_NAMES[int(aired["weekday"])]
	# Against what each side's size should earn.
	var ratio: float = (show.rating / get_base(GameState.promotion.tier)) / maxf(theirs / their_par, 0.01)
	var result: String = "tied"
	var announce: bool = _is_news(rival.rival_name, ratio)
	if ratio >= WIN_RATIO:
		result = "won"
		rival.losses_vs_you += 1
		rival.momentum = clampf(rival.momentum - RATINGS_MOMENTUM_SWING, -30.0, 30.0)
		Boardroom.record_boost("tv", RATINGS_ROUT_BOOST if ratio >= ROUT_RATIO else RATINGS_WIN_BOOST, "%s beat %s in the ratings." % [show.show_name, rival.rival_name])
		if announce:
			Inbox.post("Shows", "You won the ratings war", "%s (%.2f) beat %s's %s (%.2f) on %s night. The network is pleased." % [show.show_name, show.rating, rival.rival_name, aired["name"], theirs, night_name], "res://ui/screens/rivals_screen.tscn", "ratings:%s:%d" % [rival.rival_name, GameState.get_total_days_elapsed()])
	elif ratio <= LOSS_RATIO:
		result = "lost"
		rival.wins_vs_you += 1
		rival.momentum = clampf(rival.momentum + RATINGS_MOMENTUM_SWING, -30.0, 30.0)
		Boardroom.record_hit("tv", RATINGS_LOSS_HIT, "%s lost the ratings to %s." % [show.show_name, rival.rival_name])
		if announce:
			Inbox.post("Shows", "You lost the ratings war", "%s (%.2f) lost to %s's %s (%.2f) on %s night. The network is not happy." % [show.show_name, show.rating, rival.rival_name, aired["name"], theirs, night_name], "res://ui/screens/rivals_screen.tscn", "ratings:%s:%d" % [rival.rival_name, GameState.get_total_days_elapsed()])
	return {"show": show.show_name, "night": int(aired["weekday"]), "you": show.rating, "rival": rival.rival_name, "rival_show": String(aired["name"]), "theirs": theirs, "result": result, "index": snappedf(ratio, 0.01), "slot": Finances.get_show_slot(show)}


## Worth a message in the inbox? Only when the result against this rival is new (different from last week's battle with them) - a rout
## counting as its own result - so a long streak doesn't bury the inbox. (Until the multi-year stress test of 2026-10-11 every rout was
## news; since phase 104 a Global promotion routs a rival's second and development shows most weeks - about 170 messages a year.)
static func _is_news(rival_name: String, ratio: float) -> bool:
	if GameState.ratings_history.is_empty():
		return true
	for battle in GameState.ratings_history[-1]["battles"]:
		if battle["rival"] == rival_name:
			return _result_band(float(battle.get("index", 1.0))) != _result_band(ratio)
	return true


static func _result_band(ratio: float) -> String:
	if ratio >= ROUT_RATIO:
		return "rout"
	if ratio <= 1.0 / ROUT_RATIO:
		return "routed"
	return "won" if ratio >= WIN_RATIO else ("lost" if ratio <= LOSS_RATIO else "tied")


# --- Reading -------------------------------------------------------------------------------------

## The last week that was written, or an empty Dictionary.
static func get_latest() -> Dictionary:
	return GameState.ratings_history[-1] if not GameState.ratings_history.is_empty() else {}


## A promotion's ratings over the last `weeks` weeks, oldest first; -1 for a week it had no rating.
static func get_series(promotion_name: String, weeks: int = 12) -> Array[float]:
	var series: Array[float] = []
	var start: int = maxi(GameState.ratings_history.size() - weeks, 0)
	for i in range(start, GameState.ratings_history.size()):
		series.append(float(GameState.ratings_history[i]["ratings"].get(promotion_name, -1.0)))
	return series


## This promotion's place in the latest week's ratings (1 = top), or 0 if it had no rating.
static func get_rank(promotion_name: String) -> int:
	var latest: Dictionary = get_latest()
	if latest.is_empty() or not latest["ratings"].has(promotion_name):
		return 0
	var mine: float = float(latest["ratings"][promotion_name])
	var rank: int = 1
	for other_name in latest["ratings"]:
		if other_name != promotion_name and float(latest["ratings"][other_name]) > mine:
			rank += 1
	return rank
