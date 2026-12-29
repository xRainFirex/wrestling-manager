extends RefCounted
class_name Career

## The player's own career - pure logic, no UI. The booker (GameState.player) is an employee
## too: they have a contract with the promotion's owners, a record of what they have done,
## a set of performance ratings judged from how the promotion is actually doing, and a
## journal of highlights. The Profile screen shows all of it.
##
## - CONTRACT: measured in months, like staff, and paid by the owners (not from the
##   promotion's cash). When it runs out the board decides: the offer depends on how much
##   they trust you (see get_offer) - a long, generous deal if they are delighted, a short
##   one on trial if they aren't, and if they have lost faith and you're already on trial,
##   you are dismissed. You can ask for more (it might work), accept, or walk away.
## - RECORD: shows run, matches booked, wrestlers signed and released, staff hired, titles
##   changed hands, storylines finished, the best show. Kept by the on_* functions, called
##   from the rules that do those things.
## - JOURNAL: highlights and milestones ("Ran your 10th show", "Cash passed $1 million",
##   "Took over as booker").
## - AWARDS: every 1 January, awards for the year just finished: Match, Show, Wrestler and
##   (if you earned it) Booker of the Year. Listed on the Profile screen.
## - PERFORMANCE: ratings drawn from live data (show quality, fan appeal, finances, talent
##   relations, star making, board trust) and an overall standing in the business.

## What a booker earns per month at each tier (before the board's offer moves it).
const TIER_PAY: Dictionary = {"Global": 40000, "National": 12000, "Regional": 4000, "Independent": 1500}
const START_CONTRACT_MONTHS: int = 36
const MAX_JOURNAL: int = 80
const SHOW_MILESTONES: Array[int] = [1, 10, 25, 50, 100, 250, 500]
const CASH_MILESTONES: Array[int] = [100000, 500000, 1000000, 5000000, 25000000]
const STANDING_WORDS: Array[String] = ["Unknown", "Rising Booker", "Respected", "Renowned", "Legendary"]

## STARTING BUDGET (PlayerProfile.starting_budget, chosen on the New Game wizard) - how the player makes a game easier or harder on
## themselves. The rules themselves are the same in every game (the phase-97 difficulty presets were removed on 2026-10-11; every rule now
## plays as the old "Promoter / Standard" did). cash: the opening balance x this (applied in start); wage_room: the board's first wage
## budget is the opening wage bill x this (Budgets.get_wage_budget).
const BUDGET_NORMAL: String = "Normal"
const STARTING_BUDGETS: Dictionary = {
	"Low": {"cash": 0.5, "wage_room": 1.05,
		"blurb": "Half the usual opening cash and a wage budget with little room to spare. Every dollar counts."},
	BUDGET_NORMAL: {"cash": 1.0, "wage_room": 1.15,
		"blurb": "The usual opening cash for a promotion of its size, and a little room in the wage budget."},
	"High": {"cash": 2.0, "wage_room": 1.3,
		"blurb": "Twice the usual opening cash and a generous wage budget: room to sign, build and make mistakes."},
}
const BUDGET_NAMES: Array[String] = ["Low", BUDGET_NORMAL, "High"]


# --- Starting ------------------------------------------------------------------------------------------

## A fresh career at the start of a game.
static func start(player: PlayerProfile, promotion: Promotion) -> void:
	if player == null:
		return
	player.salary_per_month = int(TIER_PAY.get(promotion.tier, 1500))
	player.contract_months_remaining = START_CONTRACT_MONTHS
	player.on_probation = false
	player.dismissed = false
	player.joined_day = GameState.get_total_days_elapsed()
	player.shows_run = 0
	player.matches_booked = 0
	player.wrestlers_signed = 0
	player.wrestlers_released = 0
	player.staff_hired = 0
	player.titles_won = 0
	player.storylines_finished = 0
	player.best_show_rating = 0.0
	player.best_show_name = ""
	player.achievements = []
	player.awards = []
	player.milestones = {}
	journal("Took over as booker of %s." % promotion.promotion_name)
	# The starting budget's opening balance (Finances.create_state has already run).
	if GameState.finances != null:
		GameState.finances.balance = int(round(GameState.finances.balance * float(get_budget_value("cash"))))


static func _player() -> PlayerProfile:
	return GameState.player


## The game's starting budget (Normal with no player, or for an unknown name - a save from before 2026-10-11 has none).
static func get_starting_budget() -> String:
	var player: PlayerProfile = _player()
	if player == null or not STARTING_BUDGETS.has(player.starting_budget):
		return BUDGET_NORMAL
	return player.starting_budget


## One of the starting budget's values (see STARTING_BUDGETS).
static func get_budget_value(key: String) -> float:
	return float(STARTING_BUDGETS[get_starting_budget()].get(key, 1.0))


## Adds a line to the journal, dated today.
static func journal(text: String) -> void:
	var player: PlayerProfile = _player()
	if player == null:
		return
	player.achievements.append({"date": GameState.get_date_from_total_days(GameState.get_total_days_elapsed()), "text": text})
	while player.achievements.size() > MAX_JOURNAL:
		player.achievements.remove_at(0)


## Notes a milestone in the journal once only (`key` identifies it).
static func _milestone(key: String, text: String) -> void:
	var player: PlayerProfile = _player()
	if player == null or player.milestones.has(key):
		return
	player.milestones[key] = true
	journal(text)


# --- Keeping the record --------------------------------------------------------------------------------

## A show has been run (from Boardroom.record_show). `overalls`: the star ratings of the matches.
static func on_show_run(show: Show, overalls: Array[float]) -> void:
	var player: PlayerProfile = _player()
	if player == null:
		return
	player.shows_run += 1
	player.matches_booked += overalls.size()
	var average: float = Boardroom.average(overalls) if not overalls.is_empty() else 0.0
	if average > player.best_show_rating and overalls.size() >= 2:
		player.best_show_rating = average
		player.best_show_name = show.show_name
		if player.shows_run > 3 and average >= 3.5:
			journal("%s: a new best show, %s." % [show.show_name, MatchEngine.format_star_rating(average)])
	if SHOW_MILESTONES.has(player.shows_run):
		_milestone("shows:%d" % player.shows_run, "Ran show number %d (%s)." % [player.shows_run, show.show_name])


static func on_signed(w: Wrestler) -> void:
	var player: PlayerProfile = _player()
	if player == null:
		return
	player.wrestlers_signed += 1
	if w.popularity >= 65:
		journal("Signed %s." % w.wrestler_name)


static func on_released(_w: Wrestler) -> void:
	var player: PlayerProfile = _player()
	if player != null:
		player.wrestlers_released += 1


static func on_staff_hired(_member: StaffMember) -> void:
	var player: PlayerProfile = _player()
	if player != null:
		player.staff_hired += 1


static func on_contract_signed() -> void:
	pass


static func on_title_change(title: Title) -> void:
	var player: PlayerProfile = _player()
	if player == null or not GameState.game_active:
		return
	player.titles_won += 1
	if title.prestige >= 55 and not title.holder_names.is_empty():
		journal("%s became %s champion." % [", ".join(title.holder_names), title.title_name])


static func on_storyline_finished(story: Storyline, classic: bool) -> void:
	var player: PlayerProfile = _player()
	if player == null:
		return
	player.storylines_finished += 1
	if classic:
		journal("The \"%s\" storyline was a classic." % story.storyline_name)


static func on_retired(w: Wrestler) -> void:
	if w.popularity >= 55 or not w.title_reigns.is_empty():
		journal("%s retired." % w.wrestler_name)


# --- Time passing ------------------------------------------------------------------------------------------

## Every 1st of the month: the contract runs down, milestones, year-end awards.
static func monthly_update() -> void:
	var player: PlayerProfile = _player()
	if player == null or GameState.finances == null:
		return
	if not player.dismissed:
		player.contract_months_remaining = maxi(player.contract_months_remaining - 1, 0)
		if player.contract_months_remaining == 6:
			Inbox.post("Board", "The board wants to discuss your contract",
				"Your contract runs out in six months. See the Profile screen to talk to the board about what comes next - how they feel about you decides the offer.",
				"res://ui/screens/profile_screen.tscn", "contract6:%d" % player.contract_months_remaining)
		elif player.contract_months_remaining == 0:
			Inbox.post("Board", "Your contract has run out",
				"The board has an offer for you. Open the Profile screen to respond.", "res://ui/screens/profile_screen.tscn", "contract0:%d" % GameState.current_year)
	for cash_target in CASH_MILESTONES:
		if GameState.finances.balance >= cash_target:
			_milestone("cash:%d" % cash_target, "The promotion's cash passed %s." % UITheme.money(cash_target))
	if GameState.boardroom != null and Boardroom.get_confidence_index("board") == 4:
		_milestone("board_excellent", "The board rated you Excellent for the first time.")
	if GameState.current_month == 1 and GameState.current_year > GameState.EPOCH_YEAR:
		yearly_awards(GameState.current_year - 1)
	resolve_stale_award_nominations()


# --- The contract ---------------------------------------------------------------------------------------------

## True when the contract has run out and the board's decision is waiting - (phase 105) or the promotion has gone into administration
## (Debt), which ends the career whatever the contract says.
static func decision_pending() -> bool:
	var player: PlayerProfile = _player()
	if player == null or player.dismissed or not GameState.game_active:
		return false
	return player.contract_months_remaining <= 0 or (GameState.finances != null and GameState.finances.in_administration)


## What the board will offer, from how much they trust you: {"months", "salary", "text",
## "probation": bool, "dismissed": bool, "chance_more": float (the chance asking for more works)}.
static func get_offer() -> Dictionary:
	var player: PlayerProfile = _player()
	var base: int = int(TIER_PAY.get(GameState.promotion.tier, 1500))
	var tier: int = Boardroom.get_confidence_index("board") if GameState.boardroom != null else 2
	var offer: Dictionary = {"months": 24, "salary": base, "probation": false, "dismissed": false, "chance_more": 0.25, "text": ""}
	# (Phase 105) A promotion in administration has no job to offer.
	if GameState.finances != null and GameState.finances.in_administration:
		offer.merge({"dismissed": true, "text": "%s has gone into administration: it couldn't pay its debts, and the administrators have let you go." % GameState.promotion.promotion_name}, true)
		return offer
	match tier:
		4:
			offer.merge({"months": 60, "salary": base * 1.35, "chance_more": 0.8, "text": "The board is delighted with you and wants you here for the long term."}, true)
		3:
			offer.merge({"months": 48, "salary": base * 1.20, "chance_more": 0.6, "text": "The board is pleased with your work and offers a generous new deal."}, true)
		2:
			offer.merge({"months": 24, "salary": base * 1.05, "chance_more": 0.3, "text": "The board is broadly happy and offers a standard new contract."}, true)
		1:
			offer.merge({"months": 12, "salary": base * 0.90, "chance_more": 0.15, "text": "The board has doubts. They will keep you on, but only for a year, on less money."}, true)
		_:
			if player != null and player.on_probation:
				offer.merge({"dismissed": true, "text": "You were warned. The board has lost faith in you and will not renew your contract."}, true)
			else:
				offer.merge({"months": 6, "salary": base * 0.70, "probation": true, "chance_more": 0.05, "text": "The board has lost confidence. They offer a final six months on probation, on much less money. Turn things around or you are out."}, true)
	offer["salary"] = int(round(float(offer["salary"]) / 100.0) * 100.0)
	return offer


## Asks the board for 10% more. It might work (the offer's chance_more). Only one try.
## Returns true if they agreed.
static func ask_for_more(offer: Dictionary) -> bool:
	if offer.get("asked", false):
		return false
	offer["asked"] = true
	if randf() < float(offer["chance_more"]):
		offer["salary"] = int(round(float(offer["salary"]) * 1.10 / 100.0) * 100.0)
		return true
	return false


## Signs the offered contract.
static func accept_offer(offer: Dictionary) -> void:
	var player: PlayerProfile = _player()
	if player == null:
		return
	player.salary_per_month = int(offer["salary"])
	player.contract_months_remaining = int(offer["months"])
	player.on_probation = bool(offer["probation"])
	journal("Signed a new %s contract with the board%s." % [UITheme.plural(int(offer["months"]), "month"), " (on probation)" if offer["probation"] else ""])


## You are out: dismissed by the board, or you resigned. The game can still be looked at, but
## the story is over.
static func end_career(resigned: bool) -> void:
	var player: PlayerProfile = _player()
	if player == null:
		return
	player.dismissed = true
	journal("Resigned as booker." if resigned else "Dismissed by the board.")


# --- Performance -----------------------------------------------------------------------------------------------

## The booker's ratings, each {"name", "value" (0-100, or -1 = not enough to judge), "note"}.
static func get_performance() -> Array[Dictionary]:
	var ratings: Array[Dictionary] = []
	var board: BoardroomState = GameState.boardroom
	if board == null:
		return ratings

	if board.show_ratings.is_empty():
		ratings.append({"name": "Show Quality", "value": -1, "note": "No shows run yet."})
	else:
		var average: float = Boardroom.average(board.show_ratings)
		ratings.append({"name": "Show Quality", "value": clampi(int(round(average * 20.0)), 0, 100), "note": "Recent shows averaged %s." % MatchEngine.format_star_rating(average)})

	ratings.append({"name": "Fan Appeal", "value": int(board.confidence["fans"]), "note": "How the fans feel about the product."})

	var finance_value: int = 50
	var finance_note: String = "No full month on the books yet."
	if GameState.finances.balance < 0:
		finance_value = 10
		finance_note = "The promotion is in the red."
	elif Finances.has_month_history():
		var fixed: float = maxf(float(Finances.get_monthly_fixed_costs()), 1.0)
		finance_value = clampi(int(round(50.0 + 50.0 * clampf(Finances.get_last_month_net() / fixed, -1.0, 1.0))), 0, 100)
		finance_note = "Last month %s %s." % ["made" if Finances.get_last_month_net() >= 0 else "lost", UITheme.money(absi(Finances.get_last_month_net()))]
	ratings.append({"name": "Financial Control", "value": finance_value, "note": finance_note})

	ratings.append({"name": "Talent Relations", "value": int(board.confidence["roster"]), "note": "How the locker room feels about you."})

	var top: Array[Wrestler] = GameState.roster.duplicate()
	top.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
	var star_value: int = 0
	if not top.is_empty():
		var total: float = 0.0
		for w in top.slice(0, mini(5, top.size())):
			total += w.popularity
		star_value = int(round(total / mini(5, top.size())))
	ratings.append({"name": "Star Making", "value": star_value, "note": "How over your top five names are."})

	ratings.append({"name": "Board Trust", "value": int(board.confidence["board"]), "note": Boardroom.get_job_security()["label"]})
	return ratings


## 0 (Unknown) to 4 (Legendary): the average of the ratings, plus credit for tenure and awards.
static func get_standing_index() -> int:
	var player: PlayerProfile = _player()
	if player == null:
		return 0
	var total: float = 0.0
	var counted: int = 0
	for rating in get_performance():
		if int(rating["value"]) >= 0:
			total += int(rating["value"])
			counted += 1
	var score: float = total / counted if counted > 0 else 30.0
	score += minf(player.shows_run / 10.0, 15.0) + player.awards.size() * 4.0
	return clampi(int(score / 25.0) - (1 if player.shows_run < 5 else 0), 0, 4)


static func get_standing_word() -> String:
	return STANDING_WORDS[get_standing_index()]


# --- The booker's own profile at work (phase 79) -------------------------------------------------------------------
##
## Who the booker is changes how the business treats them:
## - HOME REGION (get_home_region): a show in the region the booker comes from draws HOME_REGION_BONUS more ticket demand
##   (Finances.calc_attendance) and each fan segment gives it HOME_FAN_POINTS of local respect (FanSegments.on_show_run).
## - AGE AND STANDING (get_patience_multiplier, used by Resistance.get_upset_multiplier): an older or well-established booker gets more
##   patience from veterans when asking them to lose; a young booker still short of "Respected" meets more pushback from selfish stars.
## - STANDING (get_tv_ask_penalty_multiplier, get_board_confidence_relief): networks mind an over-fair asking fee less, and the board will
##   consider requests at a little lower confidence, from a booker with a name in the business.
## - BOOKING STYLE (get_booking_style / get_style_segments): the fans who share the booker's taste take their word at a media scrum.

const HOME_REGION_BONUS: float = 0.03
const HOME_FAN_POINTS: float = 0.5
## A booker this old, or Renowned (standing 3) or better, is "established"; a worker this old is a veteran.
const ESTABLISHED_BOOKER_AGE: int = 45
const VETERAN_WORKER_AGE: int = 35
## The patience a loss demands is multiplied by this for a veteran asked by an established booker...
const VETERAN_RESPECT: float = 0.88
## ...and by this for a selfish star asked by a booker under YOUNG_BOOKER_AGE who isn't yet "Respected" (standing 2).
const YOUNG_BOOKER_AGE: int = 35
const YOUNG_BOOKER_PUSHBACK: float = 1.15
## By standing index (Unknown .. Legendary): how much of the TV network's over-asking penalty still applies, and how many points of board
## confidence the booker's name is worth when a request is put to the board.
const STANDING_ASK_PENALTY: Array[float] = [1.0, 1.0, 0.9, 0.8, 0.7]
const STANDING_BOARD_RELIEF: Array[int] = [0, 0, 3, 6, 10]
## The fan segments who share each booking style's taste.
const STYLE_SEGMENTS: Dictionary = {
	"Balanced": [], "Sports Entertainment": ["casual", "families"], "Technical": ["hardcore", "online"],
	"High-Flying": ["casual", "online"], "Hardcore": ["hardcore"], "Power": ["casual"],
}


## The Market region the booker calls home: their own choice if set, else an American booker comes from the promotion's home territory
## and anyone else from the overseas circuit.
static func get_home_region() -> String:
	var player: PlayerProfile = _player()
	if player == null:
		return ""
	if Market.normalize_region(player.home_region) != "":
		return Market.normalize_region(player.home_region)
	# (Phase 95) A foreign booker comes from their own country's territory (the old catch-all "Overseas" became fourteen territories).
	var abroad: String = Market.get_region_for_nationality(player.nationality)
	return abroad if abroad != "" else Market.get_home_region()


static func is_home_show(show: Show) -> bool:
	var home: String = get_home_region()
	return show != null and home != "" and Market.get_region(show) == home


## Ticket demand for this show from the booker's local standing (1.0 away from home).
static func get_home_demand_multiplier(show: Show) -> float:
	return 1.0 + HOME_REGION_BONUS if is_home_show(show) else 1.0


## What the patience `w` needs to accept a loss is multiplied by, from who is asking (see the section comment).
static func get_patience_multiplier(w: Wrestler) -> float:
	var player: PlayerProfile = _player()
	if player == null or w == null or not GameState.game_active:
		return 1.0
	var age: int = player.get_age()
	var standing: int = get_standing_index()
	if w.age >= VETERAN_WORKER_AGE and (age >= ESTABLISHED_BOOKER_AGE or standing >= 3):
		return VETERAN_RESPECT
	if age < YOUNG_BOOKER_AGE and standing < 2 and Resistance.is_selfish(w):
		return YOUNG_BOOKER_PUSHBACK
	return 1.0


static func get_tv_ask_penalty_multiplier() -> float:
	return STANDING_ASK_PENALTY[get_standing_index()] if _player() != null else 1.0


static func get_board_confidence_relief() -> int:
	return STANDING_BOARD_RELIEF[get_standing_index()] if _player() != null else 0


## The booker's booking style: their own, or the promotion's house style.
static func get_booking_style() -> String:
	var player: PlayerProfile = _player()
	if player != null and PromotionPresets.STYLES.has(player.booking_style):
		return player.booking_style
	return GameState.promotion.style if GameState.promotion != null else "Balanced"


static func get_style_segments() -> Array:
	return STYLE_SEGMENTS.get(get_booking_style(), [])


## The profile's effects in words, for the Profile screen.
static func describe_profile_effects() -> Array[String]:
	var lines: Array[String] = []
	var player: PlayerProfile = _player()
	if player == null:
		return lines
	lines.append("Home region: %s - shows there draw %d%% more and the fans give you a little local respect." % [get_home_region(), int(round(HOME_REGION_BONUS * 100.0))])
	var standing: int = get_standing_index()
	if player.get_age() >= ESTABLISHED_BOOKER_AGE or standing >= 3:
		lines.append("Veterans give you more patience when you ask them to do the job.")
	elif player.get_age() < YOUNG_BOOKER_AGE and standing < 2:
		lines.append("Selfish stars push back harder on a young booker until you are Respected.")
	if standing >= 2:
		lines.append("Your name helps at the table: networks mind a high asking fee %d%% less, and the board hears requests %s earlier." % [
			int(round((1.0 - STANDING_ASK_PENALTY[standing]) * 100.0)), UITheme.plural(STANDING_BOARD_RELIEF[standing], "confidence point")])
	var segments: Array = get_style_segments()
	var names: Array[String] = []
	for id in segments:
		names.append(FanSegments.segment_name(String(id)))
	lines.append("Booking style: %s%s." % [get_booking_style(), (" - %s take your word at a press scrum" % " and ".join(PackedStringArray(names))) if not names.is_empty() else ""])
	return lines


## How long the booker has been in the job, e.g. "1 year 3 months".
static func get_tenure_text() -> String:
	var player: PlayerProfile = _player()
	if player == null:
		return ""
	var months: int = int((GameState.get_total_days_elapsed() - player.joined_day) / 30.0)
	if months < 1:
		return "Less than a month"
	if months < 12:
		return UITheme.plural(months, "month")
	var text: String = UITheme.plural(int(months / 12.0), "year")
	if months % 12 > 0:
		text += " %s" % UITheme.plural(months % 12, "month")
	return text


# --- Awards -------------------------------------------------------------------------------------------------------
##
## Show of the Year, Match of the Year and Booker of the Year are objective enough to just be
## worked out and announced (below). WRESTLER OF THE YEAR and RISING STAR OF THE YEAR are booker's
## calls: yearly_awards shortlists the strongest candidates (AWARD_NOMINEES of them) and opens a
## CEREMONY (GameState.awards_state) instead of picking for you - choose_award casts your vote,
## from the Profile screen's Awards card. Leave it too long (AWARD_DECISION_MONTHS) and the board
## doesn't wait: resolve_stale_award_nominations (called every month) hands it to the strongest
## nominee. A category with fewer than 2 real candidates is resolved immediately - a vote of one
## isn't a ceremony. Either way, winning gives the wrestler a momentum boost and a line in their
## own Wrestler.accolades, alongside the promotion's GameState.awards_history.

const AWARD_NOMINEES: int = 5
const RISING_STAR_MAX_AGE: int = 26
const AWARD_WIN_MOMENTUM: int = 15
## How many months a ceremony can sit open before the board just gives it to the top nominee.
const AWARD_DECISION_MONTHS: int = 1


## The year-end awards for `year`, worked out from the shows run in it. Show/Match/Booker of the
## Year are recorded and announced immediately; Wrestler/Rising Star of the Year open a ceremony
## (see the section doc comment above) unless there's next to no field to choose from.
static func yearly_awards(year: int) -> void:
	var first_day: int = (year - GameState.EPOCH_YEAR) * 360
	var last_day: int = first_day + 359
	var best_match: Dictionary = {}
	var best_match_rating: float = -1.0
	var best_show: Show = null
	var best_show_rating: float = -1.0
	var show_ratings_this_year: Array[float] = []
	var per_wrestler: Dictionary = {}     # name -> [rating total, matches]

	for show in GameState.events:
		if not show.is_completed or show.scheduled_total_days < first_day or show.scheduled_total_days > last_day:
			continue
		var ratings: Array[float] = []
		for match_data in show.matches:
			if String(match_data["result"]) == "" or String(match_data["result"]).begins_with("Match cancelled"):
				continue
			var rating: float = float(match_data.get("rating", 0.0))
			ratings.append(rating)
			if rating > best_match_rating:
				best_match_rating = rating
				best_match = match_data
			for name_text in MatchTypes.get_participants(match_data):
				var entry: Array = per_wrestler.get(name_text, [0.0, 0])
				entry[0] += rating
				entry[1] += 1
				per_wrestler[name_text] = entry
		if ratings.size() >= 2:
			var average: float = Boardroom.average(ratings)
			show_ratings_this_year.append(average)
			if average > best_show_rating:
				best_show_rating = average
				best_show = show
	if show_ratings_this_year.is_empty():
		return

	var winners: Array[Dictionary] = []
	winners.append({"year": year, "award": "Show of the Year", "winner": best_show.show_name, "detail": MatchEngine.format_star_rating(best_show_rating)})
	if not best_match.is_empty():
		var names: Array = MatchTypes.get_participants(best_match)
		winners.append({"year": year, "award": "Match of the Year", "winner": MatchTypes.join_names(names), "detail": MatchEngine.format_star_rating(best_match_rating)})
	# Ranked candidates for the two booker's-choice awards: name, score, matches, average.
	var ranked: Array[Dictionary] = []
	for name_text in per_wrestler:
		var entry: Array = per_wrestler[name_text]
		if int(entry[1]) < 4:
			continue
		var average: float = float(entry[0]) / int(entry[1])
		ranked.append({"name": name_text, "score": average * sqrt(float(entry[1])), "matches": int(entry[1]), "average": average})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))

	_open_or_resolve(year, winners, "Wrestler of the Year", ranked, func(c: Dictionary) -> bool: return true,
		func(c: Dictionary) -> String: return "%d matches, averaging %s" % [int(c["matches"]), MatchEngine.format_star_rating(float(c["average"]))])
	_open_or_resolve(year, winners, "Rising Star of the Year", ranked, func(c: Dictionary) -> bool:
			var w: Wrestler = GameState.find_wrestler_anywhere(String(c["name"]))
			return w != null and w.age <= RISING_STAR_MAX_AGE,
		func(c: Dictionary) -> String: return "age %d - %d matches, averaging %s" % [GameState.find_wrestler_anywhere(String(c["name"])).age, int(c["matches"]), MatchEngine.format_star_rating(float(c["average"]))])

	# The booker's own award: a busy year of good shows, with the board behind you.
	var player: PlayerProfile = _player()
	var yearly_average: float = Boardroom.average(show_ratings_this_year)
	if player != null and show_ratings_this_year.size() >= 6 and yearly_average >= 3.3 and GameState.boardroom != null and int(GameState.boardroom.confidence["board"]) >= 60:
		var award: Dictionary = {"year": year, "award": "Booker of the Year", "winner": player.get_full_name(), "detail": "%d shows averaging %s" % [show_ratings_this_year.size(), MatchEngine.format_star_rating(yearly_average)]}
		winners.append(award)
		player.awards.append({"year": year, "award": "Booker of the Year", "detail": award["detail"]})
		journal("Won Booker of the Year for %d." % year)

	var lines: Array[String] = []
	for winner in winners:
		GameState.awards_history.append(winner)
		lines.append("%s: %s (%s)" % [winner["award"], winner["winner"], winner["detail"]])
	Inbox.post("Board", "The %d awards" % year, "\n".join(lines), "res://ui/screens/profile_screen.tscn", "awards:%d" % year)


## Shortlists up to AWARD_NOMINEES candidates matching `eligible` from `ranked` (already sorted
## best first) for a wrestler-specific award category. 0 candidates: no award this year (skipped
## quietly). 1: given immediately, folded into `winners` alongside Show/Match of the Year. 2+:
## opens a ceremony (GameState.awards_state) and posts the nominations instead of picking for you
## - see choose_award. `detail_fn` turns a candidate into the line shown for them.
static func _open_or_resolve(year: int, winners: Array[Dictionary], category: String, ranked: Array[Dictionary], eligible: Callable, detail_fn: Callable) -> void:
	var candidates: Array[Dictionary] = []
	for c in ranked:
		if eligible.call(c):
			candidates.append(c)
		if candidates.size() >= AWARD_NOMINEES:
			break
	if candidates.is_empty():
		return
	if candidates.size() == 1:
		var name_text: String = String(candidates[0]["name"])
		var detail: String = String(detail_fn.call(candidates[0]))
		_credit_wrestler_award(year, category, name_text, detail)
		winners.append({"year": year, "award": category, "winner": name_text, "detail": detail})
		return

	var state: Dictionary = GameState.awards_state
	if int(state.get("year", -1)) != year:
		state["year"] = year
		state["opened_year"] = GameState.current_year
		state["opened_month"] = GameState.current_month
		state["categories"] = {}
	var nominee_names: Array[String] = []
	var detail_map: Dictionary = {}
	var lines: Array[String] = []
	for c in candidates:
		var name_text: String = String(c["name"])
		nominee_names.append(name_text)
		detail_map[name_text] = String(detail_fn.call(c))
		lines.append("%s (%s)" % [name_text, detail_map[name_text]])
	(state["categories"] as Dictionary)[category] = {"nominees": nominee_names, "detail": detail_map, "resolved": false}
	Inbox.post("Board", "%s: the nominees for %d" % [category, year],
		"The board wants your call on %s for %d. The nominees:\n%s\nChoose from the Profile screen's Awards card - leave it more than a month and the strongest case wins by default." % [category, year, "\n".join(lines)],
		"res://ui/screens/profile_screen.tscn", "award_nom:%d:%s" % [year, category])


## Gives the winner of a wrestler-specific award a line in their own accolades and a momentum
## boost. Doesn't touch GameState.awards_history - the caller does that, either immediately
## (alongside the rest of the year's awards) or later when a ceremony resolves (_finish_award).
static func _credit_wrestler_award(year: int, category: String, winner_name: String, detail: String) -> void:
	var w: Wrestler = GameState.find_wrestler_anywhere(winner_name)
	if w == null:
		return
	w.accolades.append({"year": year, "award": category, "detail": detail})
	w.momentum = clampi(w.momentum + AWARD_WIN_MOMENTUM, -50, 50)


## "" if `winner_name` could be chosen for `category` in the currently open ceremony, or why not.
static func check_can_choose_award(category: String, winner_name: String) -> String:
	var state: Dictionary = GameState.awards_state
	if not (state.has("categories") and (state["categories"] as Dictionary).has(category)):
		return "There's no vote open for that award."
	var entry: Dictionary = (state["categories"] as Dictionary)[category]
	if bool(entry.get("resolved", false)):
		return "That award has already been given."
	if not (entry["nominees"] as Array).has(winner_name):
		return "%s wasn't nominated." % winner_name
	return ""


## Your pick for an open award category (see the Profile screen's Awards card). Returns "" or why not.
static func choose_award(category: String, winner_name: String) -> String:
	var problem: String = check_can_choose_award(category, winner_name)
	if problem != "":
		return problem
	_finish_award(category, winner_name)
	return ""


## Gives the category's award to `winner_name` - whether you picked them or
## resolve_stale_award_nominations defaulted to the strongest nominee: credits the wrestler,
## records it in the promotion's history, and tells you.
static func _finish_award(category: String, winner_name: String) -> void:
	var state: Dictionary = GameState.awards_state
	var year: int = int(state["year"])
	var entry: Dictionary = (state["categories"] as Dictionary)[category]
	entry["resolved"] = true
	var detail: String = String((entry["detail"] as Dictionary).get(winner_name, ""))
	_credit_wrestler_award(year, category, winner_name, detail)
	var winner: Dictionary = {"year": year, "award": category, "winner": winner_name, "detail": detail}
	GameState.awards_history.append(winner)
	Inbox.post("Board", "%s %d: %s" % [category, year, winner_name],
		"%s wins %s for %d (%s)." % [winner_name, category, year, detail],
		"wrestler:%s" % winner_name, "award_final:%d:%s" % [year, category])
	_fans_talk_award(winner_name, category)


## Every month: a ceremony left open too long (AWARD_DECISION_MONTHS) is decided for you - the
## strongest nominee wins by default, so nothing sits unresolved forever.
static func resolve_stale_award_nominations() -> void:
	var state: Dictionary = GameState.awards_state
	if not state.has("categories"):
		return
	var opened_year: int = int(state.get("opened_year", 0))
	if opened_year <= 0:
		return
	var months_open: int = (GameState.current_year - opened_year) * 12 + (GameState.current_month - int(state.get("opened_month", 1)))
	if months_open < AWARD_DECISION_MONTHS:
		return
	for category in (state["categories"] as Dictionary).keys():
		var entry: Dictionary = (state["categories"] as Dictionary)[category]
		if not bool(entry.get("resolved", false)):
			_finish_award(category, String((entry["nominees"] as Array)[0]))


## The fans react to who won.
static func _fans_talk_award(winner_name: String, category: String) -> void:
	var lines: Dictionary = {
		"Mark": {"text": "%s winning %s?! Deserved, no notes." % [winner_name, category], "tone": 1},
		"Insider": {"text": "Word backstage is %s is thrilled about %s." % [winner_name, category], "tone": 1},
		"Purist": {"text": "%s taking home %s says a lot about the year they had." % [winner_name, category], "tone": 1},
	}
	Internet.fan_reaction(lines, "%s: %s" % [category, winner_name], 1, 2)
