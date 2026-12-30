extends RefCounted
class_name Lifecycle

## The wrestling world keeps turning - pure logic, no UI. Every 1st of the month
## (GameState.advance_day) this runs the passage of time for everyone in the game:
##
## - BIRTHDAYS: on the month of their birthday people get a year older and change (Aging).
## - RETIREMENT: an older wrestler may decide to retire. On your roster you get about six
##   weeks' notice (a message, and a chance to give them a final run); elsewhere they simply
##   retire. A serious injury can end a career on the spot (MatchEngine flags it; the next
##   daily update retires them). A retired wrestler leaves the game world, except that:
##   * anyone who worked for you, or was a star, joins the ALUMNI (their profile is kept, and
##     says "Retired"), and
##   * some of them move into backstage work and appear on the Staff job market (see
##     Staff.make_from_wrestler).
## - FRESH BLOOD: free agents who sign with a rival (FreeAgency.monthly_update sends them
##   elsewhere) are still in the game, working out their deals; when a deal ends most come
##   back to the free-agent pool. New talent (mostly young, sometimes from wrestling
##   families) arrives to keep the numbers steady as people retire.
## - OPINION: how people feel about you drifts back towards neutral, and an unhappy or
##   happy roster slowly sours or warms to you.
## - STAFF get older too, and retire.
## - (Phase 61) THE RETIREMENT TOUR: a wrestler of yours retiring of age is "on their retirement tour" for the last RETIRE_NOTICE_DAYS
##   before `retire_on_day` (is_on_retirement_tour). Once, you can try to TALK THEM OUT OF IT - "one more run"
##   (talk_out_of_retirement: likelier the more they like you, the happier they are and the more they have achieved, less likely the older
##   they are); if it works, retirement moves 6-12 months later. And their final match can be booked as a RETIREMENT MATCH (the match's
##   "retirement_match" key - see get_retirement_match_bonus / on_retirement_match_run): the crowd gets behind it (+0.5 to +0.8 stars,
##   more for a bigger star) and it ends their in-ring career that night (they retire at the day's end, whatever the result).

const RIVALS: Array[String] = [
	"Apex Pro Wrestling", "Ironclad Championship Wrestling", "Northern Lights Wrestling",
	"Blackout Wrestling Federation", "Sunrise Pro", "Crown City Wrestling",
	"Titan Combat League", "Redline Wrestling",
]
const MAX_ALUMNI: int = 400
const BECOME_STAFF_CHANCE: float = 0.35
const RETIRE_NOTICE_DAYS: int = 45
## (After phase 104) Where someone who leaves the pool works when every rival is full (see sign_elsewhere).
const ELSEWHERE_EMPLOYER: String = "the independent circuit"
## How long (in weeks) a deal with a rival lasts.
const ELSEWHERE_DEAL_WEEKS: Array[int] = [20, 90]
## "One more run" (phase 61): how much later retirement moves if they agree, in days.
const ONE_MORE_RUN_DAYS: Array[int] = [180, 360]
## A retirement match's crowd bonus: RETIREMENT_MATCH_BASE, plus up to RETIREMENT_MATCH_STAR_BONUS more for a big star (by popularity).
const RETIREMENT_MATCH_BASE: float = 0.5
const RETIREMENT_MATCH_STAR_BONUS: float = 0.3


# --- Every day / month -------------------------------------------------------------------------

## Every day: wrestlers who have reached the day they planned to retire (or whose career a
## serious injury ended) hang up their boots.
static func daily_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for w in GameState.roster.duplicate():
		if w.retire_on_day >= 0 and today >= w.retire_on_day:
			retire(w, w.retirement_reason if w.retirement_reason != "" else "Age")


## Every 1st of the month (before FreeAgency.monthly_update).
static func monthly_update() -> void:
	var month: int = GameState.current_month
	var protection: float = maxf(minf(Staff.get_strength("Head Trainer"), 1.0), minf(Staff.get_strength("Strength Coach"), 1.0))

	for w in GameState.roster.duplicate():
		if w.birth_month == month:
			_birthday(w, "roster", protection)
	for w in GameState.trainees:
		if w.birth_month == month:
			Aging.birthday(w, protection)
	for w in GameState.free_agents.duplicate():
		if w.birth_month == month:
			_birthday(w, "free agent", 0.0)
	for w in GameState.other_wrestlers.duplicate():
		if w.birth_month == month:
			_birthday(w, "elsewhere", 0.0)

	_elsewhere_contracts()
	_drift_opinions()
	_staff_birthdays(month)
	_career_warnings()


## (Phase 114) The doctors' warning, once a year per wrestler: for anyone on your roster whose next serious injury has CAREER_WARNING or
## more chance of ending their career (Aging.career_ending_chance - age and past serious injuries), before it happens rather than after.
## It comes in their birthday month (when their age moves the risk). (The multi-year stress test of 2026-10-11 found it posted every month:
## the yearly Inbox key alone didn't hold, since Inbox then forgot all but its newest 400 keys - a Global promotion used that many in under a
## month. Keys are kept a year since - Inbox.KEY_MEMORY_DAYS.)
const CAREER_WARNING: float = 0.3


static func _career_warnings() -> void:
	for w in GameState.roster:
		if w.birth_month != GameState.current_month:
			continue
		var risk: float = Aging.career_ending_chance(w)
		if risk < CAREER_WARNING or w.retire_on_day >= 0:
			continue
		Inbox.post("Medical", "The doctors are worried about %s" % w.wrestler_name,
			"At %d, with %s behind them, another serious injury could end %s's career (about a %d%% chance if it comes). Lighter matches, a Work Safe directive and a good medical budget lower the risk of one." % [
				w.age, "%d serious %s" % [w.serious_injuries, "injury" if w.serious_injuries == 1 else "injuries"], w.wrestler_name, int(round(risk * 100.0))],
			"wrestler:%s" % w.wrestler_name, "career_risk:%s:%d" % [w.wrestler_name, GameState.current_year])


static func _birthday(w: Wrestler, where: String, protection: float) -> void:
	var physical: int = Aging.birthday(w, protection)
	if where == "roster" and physical <= -3 and w.popularity >= 40:
		Inbox.post("Roster", "%s is slowing down" % w.wrestler_name,
			"At %d, %s has lost a step: their physical attributes have slipped this year. A good Head Trainer or Strength Coach slows the decline." % [w.age, w.wrestler_name],
			"wrestler:%s" % w.wrestler_name, "slowing:%s:%d" % [w.wrestler_name, w.age])
	if w.retire_on_day >= 0:
		return
	# One of yours out on loan (phase 61) is still yours: nobody decides their future while they are away.
	if w.loan_direction == "out":
		return
	# Most small names drift out of the business long before they are old.
	if where != "roster" and randf() < Aging.washout_chance(w):
		retire(w, "Left the business")
		return
	if randf() >= Aging.retirement_chance(w):
		return
	if where == "roster":
		w.retire_on_day = GameState.get_total_days_elapsed() + RETIRE_NOTICE_DAYS
		w.retirement_reason = "Age"
		Inbox.post("Roster", "%s is thinking of retiring" % w.wrestler_name,
			"At %d, %s feels the time has come to hang up the boots and plans to retire in about %s. Use them well while you can - they might make a good coach one day." % [w.age, w.wrestler_name, UITheme.plural(int(RETIRE_NOTICE_DAYS / 7.0), "week")],
			"wrestler:%s" % w.wrestler_name, "retiring:%s:%d" % [w.wrestler_name, w.age])
	else:
		retire(w, "Age")


## Free agents of your own who signed elsewhere, and everyone else's deals. (A wrestler of yours out on loan - phase 61 - isn't on a
## rival's deal: their loan runs on its own clock, see Contracts.weekly_loans.)
static func _elsewhere_contracts() -> void:
	for w in GameState.other_wrestlers.duplicate():
		if w.loan_direction == "out":
			continue
		w.contract_weeks_remaining -= 4
		if w.contract_weeks_remaining > 0:
			continue
		# (Phase 120) A rival's wrestler re-signs or not on how things have gone there (RivalLife.renew), and goes where they can.
		var rival: Rival = Rivals.find(w.employer)
		if rival != null and not rival.folded:
			RivalLife.ensure_plan(rival)
			if not RivalLife.renew(rival, w):
				RivalLife.leave(rival, w, "didn't renew")
			continue
		# (Most on the circuit carry on there; only a name or a promising one comes looking to you.)
		if w.ever_yours or Bidding.get_value(w) >= 45.0 or randf() < 0.1:
			GameState.other_wrestlers.erase(w)
			FreeAgency.add_to_pool(w)
			if w.ever_yours or w.popularity >= 60:
				Inbox.post("Talent", "%s is a free agent again" % w.wrestler_name,
					"%s's deal with %s has ended, and they are looking for work." % [w.wrestler_name, w.employer],
					"res://ui/screens/free_agency_screen.tscn", "back:%s:%d" % [w.wrestler_name, GameState.current_year])
		else:
			w.contract_weeks_remaining = randi_range(ELSEWHERE_DEAL_WEEKS[0], ELSEWHERE_DEAL_WEEKS[1])


## People forget: opinions of you drift back towards neutral, and a roster that is happy (or
## miserable) slowly warms (or sours) towards you.
static func _drift_opinions() -> void:
	for w in GameState.roster:
		if w.morale >= 60:
			Contracts.change_opinion(w, 1)
		elif w.morale < 30:
			Contracts.change_opinion(w, -1)
	for group in [GameState.free_agents, GameState.other_wrestlers]:
		for w in group:
			w.opinion_of_you += clampi(50 - w.opinion_of_you, -2, 2)
			w.company_opinion += clampi(50 - w.company_opinion, -2, 2)
	if GameState.staff_state != null:
		for candidate in GameState.staff_state.market:
			candidate.opinion_of_you += clampi(50 - candidate.opinion_of_you, -2, 2)


# --- Going elsewhere -----------------------------------------------------------------------------

## A free agent (or a wrestler you let go) signs with another promotion: still in the world,
## working out a deal of a year or three.
static func sign_elsewhere(w: Wrestler) -> void:
	# The rival promotions (see Rivals) take them; without any, one of the names in RIVALS. (After phase 104) With every rival full, they
	# work the independent circuit (ELSEWHERE_EMPLOYER - no simulated promotion, so no rival roster grows) until the deal ends.
	var employer: String = Rivals.pick_employer()
	if employer == "" and not Rivals.get_active().is_empty():
		employer = ELSEWHERE_EMPLOYER
	if employer == "":
		var options: Array[String] = []
		for rival in RIVALS:
			if GameState.promotion == null or rival != GameState.promotion.promotion_name:
				options.append(rival)
		employer = options[randi() % options.size()]
	sign_with(w, employer, randi_range(ELSEWHERE_DEAL_WEEKS[0], ELSEWHERE_DEAL_WEEKS[1]))


## (Phase 99) The share of rivals' signings made on a handshake (Verbal) deal - the same as a starting roster's (Contracts.set_starting_deal).
const VERBAL_DEAL_SHARE: float = 0.14


## A wrestler starts working for a named rival on a deal of `weeks` weeks.
static func sign_with(w: Wrestler, employer: String, weeks: int) -> void:
	w.employer = employer
	w.contract_weeks_remaining = weeks
	w.contract_type = "Verbal" if randf() < VERBAL_DEAL_SHARE else "Written"
	w.rival_offers = []
	# (Phase 120) A fresh start: they haven't been left off any shows here yet, and a new job lifts anyone.
	w.last_match_day = GameState.get_total_days_elapsed()
	w.morale = maxi(w.morale, 62)
	RivalLife.count_move(Rivals.find(employer), "joined")
	if not GameState.other_wrestlers.has(w):
		GameState.other_wrestlers.append(w)


# --- Retirement ---------------------------------------------------------------------------------------

## A wrestler retires, wherever they are. `reason`: "Age" or "Injury". On your roster their
## titles are vacated and their matches cancelled. Notable ones join the alumni, and some
## move into backstage work.
static func retire(w: Wrestler, reason: String) -> void:
	var was_yours: bool = GameState.roster.has(w)
	var held: Array[String] = []
	if was_yours:
		for title in Contracts.get_titles_held(w):
			held.append(title.title_name)
		FreeAgency.remove_from_roster(w, "retired")
	GameState.free_agents.erase(w)
	if GameState.other_wrestlers.has(w):
		RivalLife.count_move(Rivals.find(w.employer), "left")
	GameState.other_wrestlers.erase(w)
	GameState.trainees.erase(w)
	GameState.prospects.erase(w)

	w.retired = true
	w.retirement_reason = reason
	w.retired_on = GameState.get_date_from_total_days(GameState.get_total_days_elapsed())
	w.retired_total_days = GameState.get_total_days_elapsed()
	w.retire_on_day = -1
	w.is_injured = false
	w.injury_weeks_remaining = 0
	w.employer = ""
	w.contract_weeks_remaining = 0

	if _is_notable(w):
		GameState.alumni.append(w)
		# The oldest names are forgotten first - but never a Hall of Famer.
		while GameState.alumni.size() > MAX_ALUMNI:
			var forgotten: int = 0
			while forgotten < GameState.alumni.size() - 1 and GameState.alumni[forgotten].hall_of_fame_year > 0:
				forgotten += 1
			GameState.alumni.remove_at(forgotten)

	# Some move into backstage work: they appear on the Staff job market.
	var offered: StaffMember = null
	if randf() < BECOME_STAFF_CHANCE:
		offered = Staff.offer_retired_wrestler(w)

	if was_yours:
		var body: String
		if reason == "Injury":
			body = "The doctors have told %s that they can never wrestle again. It's a sad end to a career of %s (%d wins, %d losses)." % [w.wrestler_name, UITheme.plural(w.career_matches, "match"), w.career_wins, w.career_losses]
		else:
			body = "%s has retired at %d after %s (%d wins, %d losses)." % [w.wrestler_name, w.age, UITheme.plural(w.career_matches, "match"), w.career_wins, w.career_losses]
		if not held.is_empty():
			body += " The %s is now vacant." % ", ".join(held)
		if offered != null:
			body += " They would like to stay in the business as a %s: have a look on the Staff job market." % offered.role.to_lower()
		body += " Their profile is kept in the Alumni."
		Inbox.post("Roster", "%s has retired" % w.wrestler_name, body, "alumni:%s" % w.wrestler_name, "retired:%s" % w.wrestler_name)
		Career.on_retired(w)


static func _is_notable(w: Wrestler) -> bool:
	return w.ever_yours or w.popularity >= 55 or not w.title_reigns.is_empty()


# --- The retirement tour (phase 61) ----------------------------------------------------------------------

## On your roster, retiring of age (not an injury), and inside the last RETIRE_NOTICE_DAYS before the day.
static func is_on_retirement_tour(w: Wrestler) -> bool:
	if w.retire_on_day < 0 or w.retirement_reason == "Injury" or not GameState.roster.has(w):
		return false
	return w.retire_on_day - GameState.get_total_days_elapsed() <= RETIRE_NOTICE_DAYS


## "" if you could try to talk them out of retiring, or why not.
static func check_can_talk_out(w: Wrestler) -> String:
	if not is_on_retirement_tour(w):
		return "%s isn't on a retirement tour." % w.wrestler_name
	if w.one_more_run_used:
		return "You've already had that conversation with %s." % w.wrestler_name
	return ""


## The chance they agree to one more run (0.05-0.85): their opinion of you and their morale, what they have achieved (title reigns, a Hall of
## Fame-worthy career), less the older they are.
static func get_one_more_run_chance(w: Wrestler) -> float:
	var chance: float = 0.1 + w.opinion_of_you / 100.0 * 0.35 + w.morale / 100.0 * 0.25
	chance += minf(w.title_reigns.size() * 0.03, 0.15) + (0.05 if w.popularity >= 70 else 0.0)
	chance -= maxf(w.age - 38, 0) * 0.02
	return clampf(chance, 0.05, 0.85)


## "One more run": once per wrestler. Persuaded, their retirement moves ONE_MORE_RUN_DAYS later (and they are happier for being wanted);
## otherwise it stands. Returns {"ok": bool (the talk happened), "persuaded": bool, "text"}.
static func talk_out_of_retirement(w: Wrestler) -> Dictionary:
	var problem: String = check_can_talk_out(w)
	if problem != "":
		return {"ok": false, "persuaded": false, "text": problem}
	w.one_more_run_used = true
	if randf() < get_one_more_run_chance(w):
		var extra: int = randi_range(ONE_MORE_RUN_DAYS[0], ONE_MORE_RUN_DAYS[1])
		w.retire_on_day += extra
		w.morale = clampi(w.morale + 6, 0, 100)
		Contracts.change_opinion(w, 4)
		var text: String = "%s has agreed to one more run: they will keep going until around %s." % [w.wrestler_name, GameState.get_date_from_total_days(w.retire_on_day)]
		Inbox.post("Roster", "%s: one more run" % w.wrestler_name, text, "wrestler:%s" % w.wrestler_name)
		return {"ok": true, "persuaded": true, "text": text}
	w.morale = clampi(w.morale - 2, 0, 100)
	return {"ok": true, "persuaded": false, "text": "%s thanked you, but their mind is made up. They retire around %s." % [w.wrestler_name, GameState.get_date_from_total_days(w.retire_on_day)]}


## "" if `wrestler_name` can have this match as their retirement match, or why not (MatchTypes.validate): in it, and on their retirement tour.
static func check_retirement_match(match_data: Dictionary) -> String:
	var retiring: String = String(match_data.get("retirement_match", ""))
	if retiring == "":
		return ""
	if not MatchTypes.get_participants(match_data).has(retiring):
		return "%s isn't in this match, so it can't be their retirement match." % retiring
	var w: Wrestler = GameState.get_wrestler_by_name(retiring)
	if w == null or not is_on_retirement_tour(w):
		return "%s isn't on a retirement tour." % retiring
	return ""


## The crowd stars a retirement match gets: RETIREMENT_MATCH_BASE plus up to RETIREMENT_MATCH_STAR_BONUS for a popular one (0 for any other
## match, or if the retiring wrestler is gone).
static func get_retirement_match_bonus(match_data: Dictionary) -> float:
	var w: Wrestler = GameState.get_wrestler_by_name(String(match_data.get("retirement_match", "")))
	if w == null:
		return 0.0
	return RETIREMENT_MATCH_BASE + RETIREMENT_MATCH_STAR_BONUS * w.popularity / 100.0


## A retirement match has been run: that was the last one - they retire at the end of the day (Lifecycle.daily_update), whatever the result.
## Returns a line for the match's result ("" if it wasn't one).
static func on_retirement_match_run(match_data: Dictionary) -> String:
	var w: Wrestler = GameState.get_wrestler_by_name(String(match_data.get("retirement_match", "")))
	if w == null:
		return ""
	w.retire_on_day = GameState.get_total_days_elapsed()
	w.retirement_reason = "Age"
	return "Note: that was %s's retirement match - the crowd gave them a standing ovation, and they hang up the boots tonight." % w.get_display_name()


# --- Staff -----------------------------------------------------------------------------------------------

static func _staff_birthdays(month: int) -> void:
	for member in Staff.get_staff().duplicate():
		if member.birth_month != month:
			continue
		Aging.staff_birthday(member)
		if randf() < Aging.staff_retirement_chance(member):
			Staff.retire_member(member)
