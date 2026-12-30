extends RefCounted
class_name RivalLife

## (Phase 120) LIFE INSIDE A RIVAL PROMOTION - pure logic, no UI. From the user: rivals "should be filling out their rosters too... they want
## to be better and their wrestlers should have happiness levels, so being over/under booked will force them to leave". Rivals (rivals.gd) runs
## a rival's shows, titles and money; this file is its locker room and its front office:
## - ROSTER: a rival aims for a roster the size yours would be at its tier (Rival.roster_goal, inside Promotion.ROSTER_RANGES). Every month it
##   signs what it is short of (get_needs, recruit): people already working the independent circuit first, then new faces.
## - PLAN: each rival has a style (STYLES) - what it signs, how it pays, how big it runs - and a booker who is more or less FAIR
##   (Rival.fairness): a fair one rotates the roster and puts problems right; a poor one leans on favourites and lets them fester.
## - WORKLOAD: Rival.people remembers, by wrestler name, how busy each has been ("work": matches a week, a running average) and how high on
##   the card ("spot": 0 opener - 1 main event). A match takes condition (note_match) and a week gives some back, so an overworked wrestler
##   is hurt more often (Medical.get_body_injury_multiplier, get_strain). House shows (run_house_shows) give the undercard ring time.
## - HAPPINESS: every Monday each wrestler's morale moves (update_morale): idle longer than someone of their standing accepts, overworked,
##   a star kept off the top of the card, losing all the time, underpaid, or in a company going broke - against winning, holding a title and
##   being in a storyline. It settles towards 60, as yours does.
## - WHAT UNHAPPY PEOPLE DO: after SOUR_WEEKS below UNHAPPY someone asks to leave ("wants_out"). A fair promotion may win them round (a rise and
##   a promised push); otherwise they won't renew, may walk out on a handshake deal, sit at home for a few weeks ("away_until"), or be let go
##   early. Where they go (leave): another rival with room, the free-agent pool (names you might want), or the circuit.
## - AMBITION: rivals raid each other for people whose deals are up or who are unhappy (raid), as they do you (Bidding).
## - WAGES: a roster dearer than the promotion's size supports drains its money, a cheap one saves it (get_wage_pressure).
## Your screens see all this through your scouts (describe_mood, describe_work): a wrestler nobody has scouted shows "?".

## Each style: how it is described, its roster size against the tier's usual, what it pays against the going rate, how often it renews a deal
## that is up, how often it raids other rivals in a month, and the ages it prefers.
const STYLES: Dictionary = {
	"Star chasers": {"blurb": "They go after names, and pay whatever it takes.", "size": 0.95, "pay": 1.15, "renew": 0.78, "raid": 0.55, "ages": [24, 40]},
	"Youth builders": {"blurb": "They sign young talent and grow their own stars.", "size": 1.05, "pay": 0.95, "renew": 0.72, "raid": 0.2, "ages": [18, 25]},
	"Penny watchers": {"blurb": "They keep a small roster and a tight grip on wages.", "size": 0.88, "pay": 0.88, "renew": 0.64, "raid": 0.1, "ages": [20, 38]},
	"All-rounders": {"blurb": "A bit of everything: steady signings, fair pay.", "size": 1.0, "pay": 1.0, "renew": 0.73, "raid": 0.3, "ages": [20, 36]},
}
const DEFAULT_STYLE: String = "All-rounders"

## Where in the tier's range (Promotion.ROSTER_RANGES) a rival's roster goal is drawn from: the lower part - a rival runs leaner than you can.
const GOAL_FROM: float = 0.0
const GOAL_TO: float = 0.55
## The most people a rival signs in a month, by tier, while it is short (an older save's tiny rosters fill up over a year or so).
const RECRUITS_PER_MONTH: Dictionary = {"Global": 12, "National": 7, "Regional": 4, "Independent": 2}
## The share of the roster that counts as its stars (they expect a lot) and its middle card.
const STAR_SHARE: float = 0.12
const MIDCARD_SHARE: float = 0.5
## How many days without a match someone accepts, by standing: a star, the middle card, the rest.
const IDLE_LIMITS: Array[int] = [21, 35, 56]
## The matches a week each standing thinks they are worth. Well under it (UNDERUSED of it) and they stew, even if they do get the odd match.
## Some people are more patient than others (get_patience).
const EXPECTED_WORK: Array[float] = [0.9, 0.55, 0.22]
const UNDERUSED: float = 0.62
## Matches a week (a running average) past which someone is overworked, and what a match takes out of them.
const OVERWORK: float = 1.65
const WORK_MEMORY: float = 0.25
const MATCH_WEAR: int = 11
const HOUSE_WEAR: int = 7
const WEEKLY_REST: int = 13
const TIRED: int = 45
## House shows a week by tier, and how many people work each.
const HOUSE_SHOWS: Dictionary = {"Global": 2, "National": 1, "Regional": 1, "Independent": 0}
const HOUSE_CREW: Dictionary = {"Global": 12, "National": 12, "Regional": 8, "Independent": 0}
## Morale below UNHAPPY for SOUR_WEEKS weeks and they ask to leave; back above SETTLED and they drop it.
const UNHAPPY: int = 35
const SETTLED: int = 50
const SOUR_WEEKS: int = 4
## The chance (x fairness) that the promotion wins someone round when they ask, what that is worth, and how long the promised push lasts.
const WIN_ROUND: float = 0.75
const WIN_ROUND_MORALE: int = 22
const PUSH_DAYS: int = 56
## What someone who wants out does each week: walks (a handshake deal), sits at home, or is let go (never a champion).
const WALK_VERBAL: float = 0.2
const SIT_OUT: float = 0.05
const LET_GO: float = 0.035
const SIT_OUT_WEEKS: Array[int] = [3, 6]
## Being in the red only drags morale down to here (as LockerRoom.DEBT_MORALE_FLOOR does yours).
const DEBT_FLOOR: int = 40
## A name: their leaving is news; big enough to matter to you, it reaches your Inbox.
const NEWS_POPULARITY: int = 58
## How much of a dearer (or cheaper) wage bill than its size supports reaches its money each month, in months of turnover.
const WAGE_SHARE: float = 0.45


# --- The plan ------------------------------------------------------------------------------------------

## Fills in what an older save's rival, or a brand-new one, doesn't have yet: a style, a booker and a roster goal.
static func ensure_plan(rival: Rival) -> void:
	if rival.style == "" or not STYLES.has(rival.style):
		var names: Array = STYLES.keys()
		rival.style = String(names[randi() % names.size()])
	if rival.fairness < 0.0:
		rival.fairness = randf_range(0.3, 0.95)
	if rival.roster_goal <= 0 or rival.goal_tier != rival.tier:
		var span: Array = Promotion.ROSTER_RANGES.get(rival.tier, Promotion.ROSTER_RANGES["National"])
		var goal: float = lerpf(float(span[0]), float(span[1]), randf_range(GOAL_FROM, GOAL_TO)) * float(STYLES[rival.style]["size"])
		rival.roster_goal = maxi(int(round(goal)), int(span[0]) - 5 if rival.tier != "Independent" else 10)
		rival.goal_tier = rival.tier


## The pay it offers against the going rate.
static func get_pay_factor(rival: Rival) -> float:
	ensure_plan(rival)
	return float(STYLES[rival.style]["pay"])


## A wage for `w` here: the going rate x the promotion's pay.
static func get_wage(rival: Rival, w: Wrestler) -> int:
	return maxi(int(round(Contracts.get_market_wage(w) * get_pay_factor(rival) / 10.0) * 10.0), 50)


## The roster's wages for one show each - what its money is judged on.
static func get_payroll(rival: Rival) -> int:
	var total: int = 0
	for w in Rivals.get_roster(rival):
		total += w.salary_per_show
	return total


## How its wage bill compares with what it is built to carry (Rival.wage_norm, set the first month and again when it changes tier):
## 1.0 = as planned, 1.3 = 30% dearer.
static func get_wage_pressure(rival: Rival) -> float:
	if rival.wage_norm <= 0:
		return 1.0
	return float(get_payroll(rival)) / float(rival.wage_norm)


## What the roster is short of, most pressing first: "Women", "Stars", "Young talent", "Depth". Empty when it has what it wants.
static func get_needs(rival: Rival) -> Array[String]:
	ensure_plan(rival)
	var needs: Array[String] = []
	var roster: Array[Wrestler] = Rivals.get_roster(rival)
	if not rival.women_only and Divisions.is_enabled():
		var women: int = roster.filter(func(w: Wrestler) -> bool: return w.is_female()).size()
		if women < int(Divisions.get_starting_women(roster.size(), rival.tier) * 0.8):
			needs.append("Women")
	var bar: float = float(Bidding.VALUE_FLOOR.get(rival.tier, 30.0)) + 10.0
	if roster.filter(func(w: Wrestler) -> bool: return Bidding.get_value(w) >= bar).size() < maxi(int(roster.size() * 0.1), 2):
		needs.append("Stars")
	if roster.filter(func(w: Wrestler) -> bool: return w.age <= 25).size() < int(roster.size() * (0.25 if rival.style == "Youth builders" else 0.12)):
		needs.append("Young talent")
	if roster.size() < rival.roster_goal - 2:
		needs.append("Depth")
	return needs


# --- Recruiting --------------------------------------------------------------------------------------------

## The 1st of the month: signs up to RECRUITS_PER_MONTH people while the roster is short of its goal - the ones from the independent circuit
## that suit it best, otherwise new faces - and may raid another rival.
static func recruit(rival: Rival) -> void:
	ensure_plan(rival)
	var short: int = rival.roster_goal - Rivals.get_roster(rival).size()
	if short > 0 and rival.cash > -Rivals.get_monthly_base(rival):
		var needs: Array[String] = get_needs(rival)
		var room: int = mini(short, int(RECRUITS_PER_MONTH.get(rival.tier, 3)))
		var circuit: Array[Wrestler] = []
		for w in GameState.other_wrestlers:
			if w.employer == Lifecycle.ELSEWHERE_EMPLOYER and w.loan_direction == "" and (w.is_female() or not rival.women_only):
				circuit.append(w)
		# (Scored once each before sorting: a comparator must not roll dice.)
		var scored: Array = circuit.map(func(w: Wrestler) -> Array: return [_suits(rival, w, needs) + randf() * 8.0, w])
		scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var floor_value: float = float(Bidding.VALUE_FLOOR.get(rival.tier, 30.0)) - 22.0
		var signed: int = 0
		for entry in scored:
			if signed >= room:
				break
			var w: Wrestler = entry[1]
			if Bidding.get_value(w) < floor_value:
				continue
			_join(rival, w)
			signed += 1
		if signed < room:
			var ages: Array = STYLES[rival.style]["ages"]
			var women: int = 0
			if needs.has("Women"):
				women = int(ceil((room - signed) * 0.6))
			Rivals.recruit_new(rival, women, "Female", ages)
			Rivals.recruit_new(rival, room - signed - women, "", ages)
			count_move(rival, "joined", room - signed)
	if randf() < float(STYLES[rival.style]["raid"]):
		raid(rival)


## How well someone fits what a rival is after (higher = better).
static func _suits(rival: Rival, w: Wrestler, needs: Array[String]) -> float:
	var score: float = Bidding.get_value(w)
	match rival.style:
		"Star chasers":
			score += w.popularity * 0.5
		"Youth builders":
			score += w.potential_rating * 0.6 - maxf(w.age - 25.0, 0.0) * 3.0
		"Penny watchers":
			score -= Contracts.get_market_wage(w) / 150.0
	if needs.has("Women") and w.is_female():
		score += 25.0
	if needs.has("Young talent") and w.age <= 25:
		score += 12.0
	return score


## An ambitious rival takes someone from another: a wrestler whose deal is nearly up, or who is unhappy there, better than its own middling
## talent and whom it can pay. (Yours are courted through Bidding.weekly_update, where you can fight for them.)
static func raid(rival: Rival) -> bool:
	if rival.cash < Rivals.get_monthly_base(rival) or Rivals.get_roster(rival).size() > rival.roster_goal + 2:
		return false
	var options: Array[Wrestler] = []
	var bar: float = float(Bidding.VALUE_FLOOR.get(rival.tier, 30.0)) + 6.0
	for other in Rivals.get_active():
		# Nobody drops two sizes, and a company only takes from those its own size or smaller - or their unhappy people.
		if other == rival or absi(int(Rivals.TIER_RANK[other.tier]) - int(Rivals.TIER_RANK[rival.tier])) > 1:
			continue
		var bigger: bool = int(Rivals.TIER_RANK[other.tier]) > int(Rivals.TIER_RANK[rival.tier])
		for w in Rivals.get_roster(other):
			if w.loan_direction != "" or (rival.women_only and not w.is_female()) or Bidding.get_value(w) < bar or not Rivals.get_titles_held(other, w.wrestler_name).is_empty():
				continue
			var unhappy: bool = w.morale < UNHAPPY or wants_out(other, w)
			if unhappy or (not bigger and w.contract_weeks_remaining <= 8 and w.morale < 60):
				options.append(w)
	if options.is_empty():
		return false
	var target: Wrestler = options[randi() % options.size()]
	var from: Rival = Rivals.find(target.employer)
	_depart(from, target, "left for %s" % rival.rival_name)
	_join(rival, target)
	rival.cash -= target.salary_per_show * 10
	Rivals.add_log(rival, "Took %s from %s." % [target.wrestler_name, from.rival_name])
	if target.popularity >= NEWS_POPULARITY:
		Internet.add_post("dirt", "Pin Fall Weekly", "Around the World: %s has jumped from %s to %s." % [target.wrestler_name, from.rival_name, rival.rival_name], rival.rival_name, 0)
	return true


## Someone starts work here: a deal, a wage and a clean slate.
static func _join(rival: Rival, w: Wrestler) -> void:
	Lifecycle.sign_with(w, rival.rival_name, randi_range(40, 150))
	w.salary_per_show = get_wage(rival, w)


## A running tally of comings and goings (Rival.moves), for the profile page.
static func count_move(rival: Rival, what: String, count: int = 1) -> void:
	if rival != null and count > 0:
		rival.moves[what] = int(rival.moves.get(what, 0)) + count


# --- Work ------------------------------------------------------------------------------------------------------

static func _person(rival: Rival, wrestler_name: String) -> Dictionary:
	if not rival.people.has(wrestler_name):
		rival.people[wrestler_name] = {"work": 0.8, "spot": 0.4, "week": 0, "sour": 0}
	return rival.people[wrestler_name]


## A match on one of its shows: `spot` is how high on the card (0 opener - 1 main event).
static func note_match(rival: Rival, w: Wrestler, spot: float) -> void:
	var person: Dictionary = _person(rival, w.wrestler_name)
	person["week"] = int(person["week"]) + 1
	person["spot"] = lerpf(float(person["spot"]), spot, 0.3)
	w.last_match_day = GameState.get_total_days_elapsed()
	w.condition = clampi(w.condition - MATCH_WEAR, 5, 100)


## How much likelier than usual a tired, overworked wrestler is to be hurt.
static func get_strain(rival: Rival, w: Wrestler) -> float:
	var work: float = float(rival.people.get(w.wrestler_name, {}).get("work", 0.8))
	return 1.0 + maxf(work - OVERWORK, 0.0) * 0.6 + (0.8 if w.condition < TIRED else 0.0)


## Is this wrestler fit and willing to be booked today? (Not hurt, not sitting at home, not running on empty.)
static func is_available(rival: Rival, w: Wrestler) -> bool:
	return not w.is_injured and int(rival.people.get(w.wrestler_name, {}).get("away_until", -1)) <= GameState.get_total_days_elapsed() and w.condition > 25


## How much a booker wants this wrestler on tonight's undercard: the longer they have waited the better their case, and a poor booker lets
## popularity outweigh it. Someone promised a push jumps the queue. (Scored once per card; the caller sorts on it.)
static func get_booking_case(rival: Rival, w: Wrestler) -> float:
	var today: int = GameState.get_total_days_elapsed()
	var waited: float = minf(float(today - w.last_match_day), 45.0)
	var case: float = waited * (0.15 + rival.fairness * 0.95) + w.popularity * (1.25 - rival.fairness) * 0.9 + randf() * 14.0
	if int(rival.people.get(w.wrestler_name, {}).get("push_until", -1)) > today:
		case += 40.0
	if w.condition < TIRED:
		case -= 30.0
	return case


## The week's house shows: ring time off television for whoever has waited longest. No card is kept.
static func run_house_shows(rival: Rival) -> void:
	var crew: int = int(HOUSE_SHOWS.get(rival.tier, 0)) * int(HOUSE_CREW.get(rival.tier, 0))
	if crew <= 0:
		return
	var scored: Array = []
	for w in Rivals.get_roster(rival):
		if w.loan_direction != "out" and is_available(rival, w):
			scored.append([get_booking_case(rival, w), w])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for entry in scored.slice(0, mini(crew, int(scored.size() * 0.6))):
		var w: Wrestler = entry[1]
		var person: Dictionary = _person(rival, w.wrestler_name)
		person["week"] = int(person["week"]) + 1
		w.last_match_day = GameState.get_total_days_elapsed()
		w.condition = clampi(w.condition - HOUSE_WEAR, 5, 100)


# --- Happiness ----------------------------------------------------------------------------------------------------

## Every Monday, after its shows: the week's work goes into everyone's running average, they rest, their mood moves, and the unhappy act on it.
static func weekly_update(rival: Rival) -> void:
	ensure_plan(rival)
	run_house_shows(rival)
	var roster: Array[Wrestler] = Rivals.get_roster(rival)
	roster.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
	var champions: Array[String] = []
	for title in rival.titles:
		champions.append(String(title["holder"]))
		for member in title.get("members", []):
			champions.append(String(member))
	var in_stories: Array[String] = []
	for story in rival.storylines:
		for person_name in story["people"]:
			in_stories.append(String(person_name))
	var present: Dictionary = {}
	for i in range(roster.size()):
		var w: Wrestler = roster[i]
		present[w.wrestler_name] = true
		# (One of yours on loan here is still yours: their mood is your business.)
		if w.loan_direction == "out":
			continue
		var person: Dictionary = _person(rival, w.wrestler_name)
		person["work"] = lerpf(float(person["work"]), float(person["week"]), WORK_MEMORY)
		person["week"] = 0
		w.condition = clampi(w.condition + WEEKLY_REST + int(w.fitness / 12.0), 5, 100)
		if w.is_injured:
			continue
		var rank: float = float(i) / float(roster.size())
		update_morale(rival, w, person, 0 if rank < STAR_SHARE else (1 if rank < MIDCARD_SHARE else 2),
			champions.has(w.wrestler_name), in_stories.has(w.wrestler_name))
		_act(rival, w, person, champions.has(w.wrestler_name))
	for person_name in rival.people.keys():
		if not present.has(person_name):
			rival.people.erase(person_name)


## One wrestler's week. `standing`: 0 a star, 1 the middle card, 2 the rest.
static func update_morale(rival: Rival, w: Wrestler, person: Dictionary, standing: int, champion: bool, in_story: bool) -> void:
	var change: int = 0
	var patience: float = get_patience(w)
	var why: String = ""
	var today: int = GameState.get_total_days_elapsed()
	var away: bool = int(person.get("away_until", -1)) > today
	var pushed: bool = int(person.get("push_until", -1)) > today
	if not away:
		if today - w.last_match_day > IDLE_LIMITS[standing] * patience:
			change -= 3
			why = "never booked"
		elif float(person["work"]) > OVERWORK * patience:
			change -= 3
			why = "overworked"
		elif float(person["work"]) < EXPECTED_WORK[standing] * UNDERUSED / patience and not pushed:
			change -= 2
			why = "not used enough"
		elif standing == 0 and float(person["spot"]) < 0.45 and not champion and not in_story and not pushed:
			change -= 2
			why = "stuck low on the card"
	if int(rival.loss_streaks.get(w.wrestler_name, 0)) >= 4 and not champion:
		change -= 2
		if why == "":
			why = "losing all the time"
	if w.salary_per_show < Contracts.get_market_wage(w) * 0.75:
		change -= 1
		if why == "":
			why = "underpaid"
	if champion:
		change += 2
	if in_story or pushed:
		change += 1
	if rival.cash < 0 and w.morale > DEBT_FLOOR:
		change -= 1
		if why == "":
			why = "worried about the money"
	# A good booker talks to people; a poor one doesn't notice.
	if change < 0 and randf() < rival.fairness * 0.35:
		change += 1
	# With nothing to complain about, they settle back towards 60, as yours do.
	if change >= 0:
		change += signi(60 - w.morale)
	w.morale = clampi(w.morale + change, 0, 100)
	person["why"] = why if change < 0 else ""


## How much someone puts up with, 0.75 (none) - 1.3 (plenty): their own nature, so it never changes.
static func get_patience(w: Wrestler) -> float:
	return 0.75 + float(absi(w.wrestler_name.hash()) % 56) / 100.0


## What someone does about how they feel.
static func _act(rival: Rival, w: Wrestler, person: Dictionary, champion: bool) -> void:
	if w.morale >= SETTLED:
		person["sour"] = 0
		person.erase("wants_out")
		return
	if w.morale < UNHAPPY:
		person["sour"] = int(person.get("sour", 0)) + 1
	if not bool(person.get("wants_out", false)):
		if int(person["sour"]) < SOUR_WEEKS:
			return
		person["sour"] = 0
		var reason: String = String(person.get("why", ""))
		if randf() < WIN_ROUND * rival.fairness and rival.cash > 0:
			w.morale = clampi(w.morale + WIN_ROUND_MORALE, 0, 100)
			w.salary_per_show = maxi(w.salary_per_show, get_wage(rival, w))
			person["push_until"] = GameState.get_total_days_elapsed() + PUSH_DAYS
			if w.popularity >= NEWS_POPULARITY:
				Rivals.add_log(rival, "Talked %s out of leaving with the promise of a push." % w.wrestler_name)
			return
		person["wants_out"] = true
		if w.popularity >= NEWS_POPULARITY:
			Rivals.add_log(rival, "%s has asked to leave%s." % [w.wrestler_name, (" (%s)" % reason) if reason != "" else ""])
			Internet.add_post("dirt", "Backstage Whispers", "Around the World: %s wants out of %s%s." % [w.wrestler_name, rival.rival_name, (" - %s" % reason) if reason != "" else ""], rival.rival_name, -1)
		return
	var today: int = GameState.get_total_days_elapsed()
	if int(person.get("away_until", -1)) > today or champion:
		return
	if w.contract_type == "Verbal" and randf() < WALK_VERBAL:
		leave(rival, w, "walked out")
	elif randf() < LET_GO:
		leave(rival, w, "was released from their deal")
	elif randf() < SIT_OUT:
		person["away_until"] = today + randi_range(SIT_OUT_WEEKS[0], SIT_OUT_WEEKS[1]) * 7
		w.morale = clampi(w.morale + 8, 0, 100)
		if w.popularity >= NEWS_POPULARITY:
			Rivals.add_log(rival, "%s has gone home and isn't answering the phone." % w.wrestler_name)


static func wants_out(rival: Rival, w: Wrestler) -> bool:
	return rival != null and bool(rival.people.get(w.wrestler_name, {}).get("wants_out", false))


# --- Leaving -----------------------------------------------------------------------------------------------------

## Their deal is up (Lifecycle, monthly): does the rival keep them? Someone who wants out never re-signs. Otherwise it depends on how much the
## promotion wants them (its style, and their worth beside its tier's), how full it is, and how they feel. A renewal brings the wage up to date.
static func renew(rival: Rival, w: Wrestler) -> bool:
	if wants_out(rival, w):
		return false
	var chance: float = float(STYLES[rival.style]["renew"]) if STYLES.has(rival.style) else 0.8
	chance += clampf((Bidding.get_value(w) - float(Bidding.VALUE_FLOOR.get(rival.tier, 30.0))) / 60.0, -0.25, 0.2)
	chance += clampf((w.morale - 58.0) / 80.0, -0.3, 0.15)
	if Rivals.get_roster(rival).size() > rival.roster_goal + 3:
		chance -= 0.35
	if not Rivals.get_titles_held(rival, w.wrestler_name).is_empty():
		chance = maxf(chance, 0.97)
	if randf() >= chance:
		return false
	w.contract_weeks_remaining = randi_range(48, 150)
	w.salary_per_show = get_wage(rival, w)
	w.morale = clampi(w.morale + 4, 0, 100)
	return true


## Someone leaves a rival: to another rival with room (a third of the time), to your free-agent pool if they are somebody (or used to be
## yours), or to the independent circuit. A name leaving is news, and a big one reaches your Inbox.
static func leave(rival: Rival, w: Wrestler, how: String) -> void:
	_depart(rival, w, how)
	var destination: String = ""
	if randf() < 0.33:
		for other_name in [Rivals.pick_employer()]:
			var other: Rival = Rivals.find(other_name) if other_name != rival.rival_name else null
			if other != null and (w.is_female() or not other.women_only) and Bidding.get_value(w) >= float(Bidding.VALUE_FLOOR.get(other.tier, 30.0)) - 8.0:
				_join(other, w)
				destination = other.rival_name
	if destination == "":
		if w.ever_yours or w.popularity >= NEWS_POPULARITY or Bidding.get_value(w) >= float(Bidding.VALUE_FLOOR.get(GameState.promotion.tier, 30.0)) + 4.0:
			GameState.other_wrestlers.erase(w)
			w.morale = maxi(w.morale, 55)
			FreeAgency.add_to_pool(w)
			destination = "pool"
		else:
			Lifecycle.sign_with(w, Lifecycle.ELSEWHERE_EMPLOYER, randi_range(Lifecycle.ELSEWHERE_DEAL_WEEKS[0], Lifecycle.ELSEWHERE_DEAL_WEEKS[1]))
	if w.popularity >= NEWS_POPULARITY:
		var where: String = "is a free agent" if destination == "pool" else ("has signed with %s" % destination if destination != "" else "is working the independents")
		Internet.add_post("dirt", "Pin Fall Weekly", "Around the World: %s %s at %s, and %s." % [w.wrestler_name, how, rival.rival_name, where], rival.rival_name, 0)
		if destination == "pool":
			Inbox.post("Talent", "%s is on the market" % w.wrestler_name,
				"%s %s at %s and is a free agent. If you want them, move before somebody else does." % [w.wrestler_name, how, rival.rival_name],
				"res://ui/screens/free_agency_screen.tscn", "rival_exit:%s:%d" % [w.wrestler_name, GameState.current_year])


## The paperwork of leaving: out of the rival's storylines and tag teams (its titles are vacated by Rivals.ensure_titles), and on its record.
static func _depart(rival: Rival, w: Wrestler, how: String) -> void:
	count_move(rival, "left")
	rival.loss_streaks.erase(w.wrestler_name)
	rival.people.erase(w.wrestler_name)
	for story in rival.storylines.duplicate():
		if (story["people"] as Array).has(w.wrestler_name):
			rival.storylines.erase(story)
	Bidding.clear(w)
	if w.popularity >= NEWS_POPULARITY:
		Rivals.add_log(rival, "%s %s." % [w.wrestler_name, how])


# --- Money ----------------------------------------------------------------------------------------------------------

## The 1st of the month: a wage bill above what the promotion was built to carry costs it, one below saves it.
static func pay_wages(rival: Rival) -> void:
	ensure_plan(rival)
	var goal_payroll: float = float(get_payroll(rival)) / maxf(float(Rivals.get_roster(rival).size()), 1.0) * rival.roster_goal
	if rival.wage_norm <= 0 or rival.norm_tier != rival.tier:
		rival.wage_norm = maxi(int(goal_payroll), 1)
		rival.norm_tier = rival.tier
	# (The going rate creeps up as its people get better: the norm follows, slowly.)
	rival.wage_norm = maxi(int(lerpf(float(rival.wage_norm), goal_payroll, 0.03)), 1)
	# (A few per cent either way is ordinary.)
	var over: float = get_wage_pressure(rival) - 1.0
	over = signf(over) * maxf(absf(over) - 0.08, 0.0)
	rival.cash -= int(over * WAGE_SHARE * Rivals.get_monthly_base(rival))


# --- What you can see ------------------------------------------------------------------------------------------------

## Have your scouts seen enough of them to judge? (Someone famous, or who has asked to leave in public, is no secret.)
static func can_read(rival: Rival, w: Wrestler) -> bool:
	return not Scouting.is_fog_active() or Scouting.get_knowledge(w) >= Scouting.BAND_MIN or (wants_out(rival, w) and w.popularity >= NEWS_POPULARITY)


## "Wants out" / "Unhappy" / "Unsettled" / "Content" / "Happy", or "?" for someone your scouts don't know.
static func describe_mood(rival: Rival, w: Wrestler) -> String:
	if not can_read(rival, w):
		return "?"
	if wants_out(rival, w):
		return "Wants out"
	if w.morale < UNHAPPY:
		return "Unhappy"
	if w.morale < 50:
		return "Unsettled"
	return "Content" if w.morale < 70 else "Happy"


static func get_mood_color(mood: String) -> Color:
	return {"Wants out": UITheme.RED, "Unhappy": UITheme.ORANGE, "Unsettled": UITheme.GOLD_LIGHT, "Content": UITheme.TEXT, "Happy": UITheme.GREEN}.get(mood, UITheme.TEXT_MUTED)


## How they are used - their shows are public, so anyone can see it: "At home", "Overworked", "Every week", "Regular", "Now and then", "Not used".
static func describe_work(rival: Rival, w: Wrestler) -> String:
	var today: int = GameState.get_total_days_elapsed()
	var person: Dictionary = rival.people.get(w.wrestler_name, {})
	if int(person.get("away_until", -1)) > today:
		return "At home"
	if person.is_empty():
		return "New"
	var work: float = float(person["work"])
	if work > OVERWORK:
		return "Overworked"
	if today - w.last_match_day > IDLE_LIMITS[1]:
		return "Not used"
	if work >= 0.85:
		return "Every week"
	return "Regular" if work >= 0.4 else "Now and then"


## The locker room as a whole, in a word: "Happy" / "Settled" / "Uneasy" / "In trouble".
static func describe_locker_room(rival: Rival) -> String:
	var roster: Array[Wrestler] = Rivals.get_roster(rival)
	if roster.is_empty():
		return "Empty"
	var total: float = 0.0
	var sour: int = 0
	for w in roster:
		total += w.morale
		if w.morale < UNHAPPY or wants_out(rival, w):
			sour += 1
	var share: float = float(sour) / roster.size()
	if share >= 0.15:
		return "In trouble"
	if share >= 0.07 or total / roster.size() < 52.0:
		return "Uneasy"
	return "Happy" if total / roster.size() >= 63.0 and share < 0.03 else "Settled"
