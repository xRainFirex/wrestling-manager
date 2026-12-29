extends RefCounted
class_name Contracts

## The rules for contracts - pure logic, no UI. Wrestlers are signed for YEARS, staff for
## MONTHS. This class decides what a person will accept (negotiation), what happens when a
## deal runs out, and what it costs you - in money and in goodwill - to let someone go.
##
## - NEGOTIATION: everyone has an ASK (what they open with) and a FLOOR a little below it
##   (what they will really take). An offer at or above the ask is accepted; between the
##   floor and the ask is accepted grudgingly; a little under the floor gets a counter-offer;
##   far under is an insult. Three failed offers and talks break down for a while - a couple
##   of weeks after a near miss, two or three months after an insult (see break_down_talks);
##   the player only ever hears how they feel, never the date (get_negotiation_mood_text). The ask
##   moves with how they feel about you (OPINION), their morale, how the talent market sees
##   your promotion, and the length of the deal: a veteran likes security, a rising star
##   wants a short deal so they can ask for more soon. A PROMISE (see Promises) lowers the
##   price - but break it and they are furious.
## - OPINION (0-100, 50 = neutral) is each person's memory of how you treated them. Release
##   someone (or break a promise) and it falls; below 20 they refuse to work for you; it
##   creeps back towards neutral over time.
## - INFLUENCE (0-100) is how much weight someone carries in the locker room and with the
##   fans: popularity, star power, leadership, championships. Releasing a nobody barely
##   registers; releasing a champion shakes the locker room, the talent market and the fans.
## - EXPIRY: a wrestler whose deal runs out leaves (no penalty, no severance) unless you
##   renegotiated; you get warnings at 12, 8, 4 and 1 weeks.
## - CLAUSES (phase 53, optional, all off by default): a WAGE FLOOR (a guaranteed sum for every show of yours
##   they weren't booked on), a WIN BONUS (a percentage of the wage on top for every win, traded for a lower base
##   fee) and INJURY PROTECTION (a percentage of the wage for every show missed injured - risk-averse workers like it
##   most). Each takes something off the price (get_clause_discount); they are paid every Monday for the week's shows
##   (settle_clauses). Stored as a Dictionary on the wrestler (get_clauses / set_clauses).
##
## Called from: FreeAgency (signing, releasing), Staff (hiring, renewing, releasing),
## GameState (weekly), the contract popup, the wrestler and staff screens.

const WEEKS_PER_YEAR: int = 52
const MIN_YEARS: int = 1
const MAX_YEARS: int = 5
const STAFF_MONTH_OPTIONS: Array[int] = [3, 6, 12, 18, 24, 36]
const MAX_ROUNDS: int = 3
const MAX_SEVERANCE_SHOWS: int = 26
const REFUSE_BELOW_OPINION: int = 20
const COOLDOWN_DAYS: int = 30
## How close the last offer of a broken-down negotiation came to their floor: at or above NEAR_MISS it was a near miss (a short
## cooling-off), below INSULT it was an insult (a long one, and it stings).
const NEAR_MISS_FRACTION: float = 0.9
const INSULT_FRACTION: float = 0.75
const WARNING_WEEKS: Array[int] = [12, 8, 4, 1]

## What a promise takes off the asking price (as a fraction), and the words for it.
const PROMISE_DISCOUNT: Dictionary = {
	"": 0.0, "work": 0.04, "title_shot": 0.05, "main_event": 0.06, "title": 0.10,
	# (Phase 61) the expanded promises.
	"create_title": 0.08, "ppv_main_event": 0.08, "beat_rival": 0.06,
}

const INFLUENCE_WORDS: Array[String] = ["Nobody", "Minor name", "Established", "Star", "Icon"]
const OPINION_WORDS: Array[String] = ["Hostile", "Sour", "Neutral", "Warm", "Devoted"]

## The kinds of deal (Wrestler.contract_type). `ask`: what they charge compared with a Written deal. `severance`: the share of the usual severance
## that letting them go costs. A VERBAL deal is a handshake: cheaper and free to end, but a rival can sign them to a written deal at any time
## (see Bidding). An EXCLUSIVE deal costs more but no rival can bid for them, and ending it early costs more.
const CONTRACT_TYPES: Array[String] = ["Written", "Verbal", "Exclusive"]
const TYPE_INFO: Dictionary = {
	"Written": {"ask": 1.0, "severance": 1.0, "blurb": "The standard deal. Rivals can only court them as it nears its end or if they are unhappy."},
	"Verbal": {"ask": 0.94, "severance": 0.0, "blurb": "A handshake: about 6% cheaper and free to end, but a rival can sign them to a written deal at any time, with no notice."},
	"Exclusive": {"ask": 1.10, "severance": 1.5, "blurb": "About 10% dearer. No rival can bid for them, but letting them go early costs half as much again."},
}
## Merchandise: a wrestler can take a share of the merch sold at the shows they work (Wrestler.merch_cut, in percent). Each point of cut takes this
## much off their wage price, more for a big seller (see get_merch_discount).
const MERCH_CUT_MAX: int = 15
const MERCH_DISCOUNT_PER_POINT: float = 0.005
## Company opinion drifts by at most this much a week towards what the promotion deserves (see update_company_opinions).
const COMPANY_DRIFT_PER_WEEK: int = 1
## They won't work for a promotion they despise, however well they get on with you.
const REFUSE_BELOW_COMPANY_OPINION: int = 12
## Bonus loyalty for long service: +2 a year, up to this.
const TENURE_BONUS_MAX: float = 10.0

## CLAUSES (phase 53). In terms and in the stored Dictionary: "wage_floor" (dollars a show), "win_bonus" and "injury_protection"
## (percent of the wage); 0 = no clause. The stored Dictionary also keeps "since_day" (when it was agreed: clauses agreed before
## the wrestler's current stint began are stale and ignored) and "settled_day" (paid up to, not including, this day).
const CLAUSE_KEYS: Array[String] = ["wage_floor", "win_bonus", "injury_protection"]
## Where the clauses live: Wrestler.contract_clauses. They were kept in object metadata under this name until then - _clauses_of moves an
## older save's across (and drops the metadata) the first time they are read.
const CLAUSES_META: StringName = &"contract_clauses"
## A wage floor is at most this share of the wage; each point of floor (as a share of their market wage) takes WAGE_FLOOR_VALUE of it
## off the price, more for the lower card (who fear being left off) - up to about 12% off.
const WAGE_FLOOR_MAX_FRACTION: float = 0.5
const WAGE_FLOOR_VALUE: float = 0.16
## A win bonus is worth what they expect it to pay (their win rate x the bonus), less a little for the risk: up to about 18% off.
const WIN_BONUS_MAX: int = 25
const WIN_BONUS_STEP: int = 5
const WIN_BONUS_VALUE: float = 0.9
## Injury protection: up to about 9% off for the most risk-averse, and a little morale when agreed.
const INJURY_PROTECTION_MAX: int = 75
const INJURY_PROTECTION_STEP: int = 25
const INJURY_PROTECTION_VALUE: float = 0.08


# --- Numbers everyone shares ---------------------------------------------------------------

## What a wrestler is worth per show at this promotion: ability and popularity, scaled by the
## promotion's pay level.
static func get_market_wage(w: Wrestler) -> int:
	var scale: float = GameState.promotion.salary_multiplier if GameState.promotion != null else 1.0
	var raw: float = 100.0 + 8.0 * w.get_overall_rating() + 6.0 * w.popularity
	return maxi(int(round(raw * scale / 10.0) * 10.0), 50)


## Gives a wrestler at the start of a game (or a fresh arrival) a wage close to their worth
## and a deal of some length. `min_weeks` / `max_weeks`: how long is left on it.
static func set_starting_deal(w: Wrestler, min_weeks: int = 16, max_weeks: int = 156) -> void:
	w.salary_per_show = maxi(int(round(get_market_wage(w) * randf_range(0.85, 1.15) / 10.0) * 10.0), 50)
	w.contract_weeks_remaining = randi_range(min_weeks, max_weeks)
	w.opinion_of_you = 55
	w.company_opinion = 55
	# Most have a written deal; some are on a handshake, and a few big names are exclusive (and may take a cut of the merchandise).
	var influence: int = get_influence(w)
	var roll: float = randf()
	if roll < 0.14:
		w.contract_type = "Verbal"
	elif influence >= 55 and roll > 0.84:
		w.contract_type = "Exclusive"
	else:
		w.contract_type = "Written"
	w.merch_cut = 0
	if influence >= 60 and randf() < 0.5:
		w.merch_cut = randi_range(5, 10)
	# They have been here a while already (older wrestlers longer).
	var max_years: float = clampf((w.age - 20) * 0.5, 0.5, 9.0)
	w.tenure_banked_days = 0
	w.signed_total_days = -int(randf() * max_years * WEEKS_PER_YEAR * 7.0)


static func is_champion(w: Wrestler) -> bool:
	return not get_titles_held(w).is_empty()


static func get_titles_held(w: Wrestler) -> Array[Title]:
	var held: Array[Title] = []
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and title.holder_names.has(w.wrestler_name):
			held.append(title)
	return held


## How much weight this wrestler carries (0-100).
static func get_influence(w: Wrestler) -> int:
	var score: float = w.popularity * 0.45 + w.star_power * 0.15 + w.leadership * 0.10 + w.get_overall_rating() * 0.15
	score += minf(w.career_matches / 20.0, 8.0)
	var titles: Array[Title] = get_titles_held(w)
	if not titles.is_empty():
		var prestige: float = 0.0
		for title in titles:
			prestige += title.prestige
		score += 12.0 + minf(prestige / 20.0, 8.0)
	return clampi(int(round(score)), 0, 100)


static func get_influence_word(influence: int) -> String:
	if influence < 30:
		return INFLUENCE_WORDS[0]
	if influence < 45:
		return INFLUENCE_WORDS[1]
	if influence < 60:
		return INFLUENCE_WORDS[2]
	if influence < 75:
		return INFLUENCE_WORDS[3]
	return INFLUENCE_WORDS[4]


static func get_opinion_word(opinion: int) -> String:
	return OPINION_WORDS[clampi(int(opinion / 20.0), 0, 4)]


static func change_opinion(person: Object, delta: int) -> void:
	person.opinion_of_you = clampi(int(person.opinion_of_you) + delta, 0, 100)


static func change_company_opinion(person: Object, delta: int) -> void:
	person.company_opinion = clampi(int(person.company_opinion) + delta, 0, 100)


## How loyal they are, 0-100: half how they get on with you, half how they feel about the promotion. Prices, refusals and rival poaching use this.
static func get_loyalty(person: Object) -> float:
	return (float(person.opinion_of_you) + float(person.company_opinion)) / 2.0


# --- Time with the company -----------------------------------------------------------------------

## How long they have worked for you, in days: every earlier stint plus the current one (a wrestler off the roster, or staff not employed, count
## only what was banked).
static func get_tenure_days(person: Object) -> int:
	var today: int = GameState.get_total_days_elapsed()
	if person is Wrestler:
		var current: int = maxi(today - int(person.signed_total_days), 0) if GameState.roster.has(person) else 0
		return int(person.tenure_banked_days) + current
	return maxi(today - int(person.signed_total_days), 0) if Staff.get_staff().has(person) else 0


## "Just joined", "3 weeks", "5 months", "2 years 3 months".
static func describe_tenure(days: int) -> String:
	if days < 7:
		return "Just joined"
	@warning_ignore("integer_division")
	return describe_weeks(days / 7)


## The same, squeezed for a table: "New", "3w", "5m", "2y 3m".
static func describe_tenure_short(days: int) -> String:
	if days < 7:
		return "New"
	@warning_ignore("integer_division")
	return describe_weeks_short(days / 7)


## A person has joined your promotion (signed, promoted from the academy or hired): the clock starts, and they start out with the opinion of the
## company it currently deserves.
static func on_joined(person: Object) -> void:
	person.signed_total_days = GameState.get_total_days_elapsed()
	person.company_opinion = get_company_baseline()


## A wrestler has left your roster: the time they spent with you is kept in case they come back (call while they are still on the roster).
static func bank_tenure(w: Wrestler) -> void:
	if GameState.roster.has(w):
		w.tenure_banked_days += maxi(GameState.get_total_days_elapsed() - int(w.signed_total_days), 0)
		w.signed_total_days = GameState.get_total_days_elapsed()


## What people think of the promotion in general (0-100): the locker room's view of it, and how much the board and the fans believe in it.
static func get_company_baseline() -> int:
	if GameState.boardroom == null:
		return 50
	var value: float = float(GameState.boardroom.reputation["roster"]) * 0.4 + float(GameState.boardroom.confidence["board"]) * 0.3 + float(GameState.boardroom.confidence["fans"]) * 0.3
	return clampi(int(round(value)), 20, 85)


## Where a person's opinion of the company is heading: the promotion's standing, how well they are paid, how long they have been here and how happy
## they are. `pay_ratio` is what they earn divided by what they are worth (1.0 for staff, who don't compare).
static func _get_company_target(person: Object, pay_ratio: float, morale: int, days: int) -> float:
	var target: float = float(get_company_baseline())
	target += clampf((pay_ratio - 1.0) * 30.0, -12.0, 12.0)
	target += minf(days / 365.0 * 2.0, TENURE_BONUS_MAX)
	target += (morale - 50) * 0.15
	return target


## Every Monday: everyone's opinion of the company moves a little towards what it deserves.
static func update_company_opinions() -> void:
	for w in GameState.roster:
		var target: float = _get_company_target(w, float(w.salary_per_show) / maxf(float(get_market_wage(w)), 1.0), w.morale, get_tenure_days(w))
		w.company_opinion = clampi(w.company_opinion + clampi(int(round(target - w.company_opinion)), -COMPANY_DRIFT_PER_WEEK, COMPANY_DRIFT_PER_WEEK), 0, 100)
	for member in Staff.get_staff():
		var target: float = _get_company_target(member, 1.0, member.morale, get_tenure_days(member)) + (member.loyalty - 50) * 0.1
		member.company_opinion = clampi(member.company_opinion + clampi(int(round(target - member.company_opinion)), -COMPANY_DRIFT_PER_WEEK, COMPANY_DRIFT_PER_WEEK), 0, 100)


# --- Contract types and merchandise cuts ---------------------------------------------------------

static func get_type_info(contract_type: String) -> Dictionary:
	return TYPE_INFO.get(contract_type, TYPE_INFO["Written"])


## How much of the merchandise a wrestler sells: popularity, charisma and star power (0-100).
static func get_merch_appeal(w: Wrestler) -> float:
	return w.popularity * 0.5 + w.charisma * 0.3 + w.star_power * 0.2


## The fraction taken off their wage price for a merch cut of `cut` percent: bigger sellers value it more.
static func get_merch_discount(w: Wrestler, cut: int) -> float:
	return clampi(cut, 0, MERCH_CUT_MAX) * MERCH_DISCOUNT_PER_POINT * clampf(get_merch_appeal(w) / 50.0, 0.4, 2.0)


## Roughly what a cut of `cut` percent would pay them for a show they work (a typical TV Show crowd, on a card of about ten).
static func estimate_merch_payout(w: Wrestler, cut: int) -> int:
	if GameState.promotion == null:
		return 0
	var tier: Dictionary = Finances.get_tier(GameState.promotion.tier)
	var merch: float = Finances.get_capacity("TV Show") * 0.7 * float(tier["ticket"]) * 0.35
	var average: float = 0.0
	for other in GameState.roster:
		average += get_merch_appeal(other)
	average = average / maxf(GameState.roster.size(), 1.0) if not GameState.roster.is_empty() else 40.0
	var appeal: float = get_merch_appeal(w)
	var share: float = appeal / maxf(appeal + 9.0 * average, 1.0)
	return int(round(merch * share * clampi(cut, 0, MERCH_CUT_MAX) / 100.0))


## "2 years 3 months", "5 months", "3 weeks".
static func describe_weeks(weeks: int) -> String:
	if weeks <= 0:
		return "expired"
	var months: int = int(round(weeks * 7.0 / 30.0))
	if months < 2:
		return UITheme.plural(weeks, "week")
	if months < 12:
		return UITheme.plural(months, "month")
	@warning_ignore("integer_division")
	var years: int = months / 12
	var extra: int = months % 12
	var text: String = UITheme.plural(years, "year")
	if extra > 0:
		text += " %s" % UITheme.plural(extra, "month")
	return text


## The same, squeezed for a table: "2y 3m", "5m", "3w".
static func describe_weeks_short(weeks: int) -> String:
	if weeks <= 0:
		return "expired"
	var months: int = int(round(weeks * 7.0 / 30.0))
	if months < 2:
		return "%dw" % weeks
	if months < 12:
		return "%dm" % months
	var years: int = int(months / 12.0)
	return "%dy %dm" % [years, months % 12] if months % 12 > 0 else "%dy" % years


# --- Negotiation: wrestlers -------------------------------------------------------------------

## Empty if they'll talk, or the reason they won't.
static func get_refusal(w: Wrestler) -> String:
	if w.no_deal_until_day > GameState.get_total_days_elapsed():
		return "%s: %s" % [w.wrestler_name, get_negotiation_mood_text(w)]
	if w.opinion_of_you < REFUSE_BELOW_OPINION:
		return "%s refuses to work for you after how they were treated." % w.wrestler_name
	if w.company_opinion < REFUSE_BELOW_COMPANY_OPINION:
		return "%s has lost faith in the promotion and won't talk about a deal." % w.wrestler_name
	if GameState.roster.has(w) and w.morale < 12:
		return "%s is far too unhappy to talk about a contract." % w.wrestler_name
	# (Phase 99) A free agent who isn't interested in your promotion (TalentMarket.get_interest) won't come to the table.
	if GameState.free_agents.has(w) and TalentMarket.get_wrestler_interest(w) < TalentMarket.REFUSE_BELOW:
		return "%s isn't interested in joining you right now - a bigger name in their part of the world, or a bigger promotion, would change that." % w.wrestler_name
	return ""


## Whether a wrestler is likely to want a short deal (still climbing) or a long one.
static func is_rising(w: Wrestler) -> bool:
	return w.age < 28 and w.potential_rating - w.get_overall_rating() >= 8.0


## The price per show they open with for a deal of this many years, of this `contract_type` (a Written deal unless told otherwise).
## A homebody asked to travel adds their travel premium (phase 63) unless the deal limits them to home dates (`limited_dates`).
static func get_ask(w: Wrestler, years: int, contract_type: String = "Written", limited_dates: bool = false) -> int:
	var on_roster: bool = GameState.roster.has(w)
	var base: float = float(maxi(get_market_wage(w), int(w.salary_per_show * 0.95))) if on_roster else float(w.salary_per_show)
	# A rival's wrestler you are approaching wants a reason to jump (see Bidding.get_poach_premium).
	if not on_roster and Bidding.is_rival_talent(w):
		base = float(maxi(get_market_wage(w), w.salary_per_show)) * Bidding.get_poach_premium(w)
	# A free agent's listed wage is for a Written deal, and so is what we compare a roster wrestler with.
	base *= float(get_type_info(contract_type)["ask"])
	# (Phase 99) A free agent keen on you comes a little cheaper; a reluctant one wants persuading (TalentMarket.get_interest_multiplier).
	if GameState.free_agents.has(w):
		base *= TalentMarket.get_interest_multiplier(TalentMarket.get_wrestler_interest(w))
	var mood: float = 1.0 + (50.0 - get_loyalty(w)) * 0.004
	if on_roster:
		mood += (50 - w.morale) * 0.003
	if GameState.boardroom != null:
		mood += (55 - int(GameState.boardroom.reputation["roster"])) * 0.002
	# Length: security is worth a discount to a veteran; a rising star would rather stay short.
	var length: float = float(years - 2)
	var length_effect: float = 0.0
	if w.age >= 32:
		length_effect = -0.03 * length
	elif is_rising(w):
		length_effect = 0.04 * length
	var travel: float = 0.0 if limited_dates else get_travel_premium(w)
	var ask: int = maxi(int(round(base * clampf(mood, 0.75, 1.35) * (1.0 + length_effect) * (1.0 + travel) / 10.0) * 10.0), 50)
	# A rival's bid is the price to beat: they won't open below it.
	var bid: Dictionary = Bidding.get_best(w)
	if not bid.is_empty():
		ask = maxi(ask, int(bid["salary"]))
	return ask


## The least they will really take (a little under the ask).
static func get_floor(w: Wrestler, years: int, contract_type: String = "Written", limited_dates: bool = false) -> int:
	var flex: float = clampf(0.03 + (get_loyalty(w) - 30.0) * 0.0015, 0.02, 0.12)
	return maxi(int(round(get_ask(w, years, contract_type, limited_dates) * (1.0 - flex) / 10.0) * 10.0), 50)


# --- Travel reluctance (phase 63) --------------------------------------------------------------
## A HOMEBODY (Wrestler.dislikes_travel - older veterans and family people more often) won't sign up for life on the road: if the
## promotion runs shows outside their home region, their price carries a TRAVEL PREMIUM of 25-50% (fixed per person, see
## get_travel_premium), and an offer that doesn't cover it is turned down outright rather than countered. A deal with LIMITED DATES
## (terms "limited_dates": only their home region's shows) waives the premium; Brands.check_card then keeps them off away cards.
## Home region and the trait are rolled lazily the first time anything asks (ensure_travel_profile), so older saves need no migration.

const TRAVEL_PREMIUM_MIN: float = 0.25
const TRAVEL_PREMIUM_MAX: float = 0.50
## How far back a show you ran still counts as "you tour": a region you visited in the last three months.
const TRAVEL_LOOKBACK_DAYS: int = 90


## Settles a wrestler's home region and whether they dislike travel, if that hasn't happened yet. Most of your roster (and a rival's)
## live where their promotion is based; some foreign workers live overseas. The trait is likelier with age and with family in the business.
static func ensure_travel_profile(w: Wrestler) -> void:
	if w.home_region != "" and Market.REGIONS.has(w.home_region):
		return
	# (Phase 95) An old save's region name is renamed, not rerolled (Market.upgrade_legacy_regions normally did it on load).
	if Market.normalize_region(w.home_region) != "":
		w.home_region = Market.normalize_region(w.home_region)
		return
	var base_region: String = ""
	if GameState.roster.has(w):
		base_region = Market.get_home_region()
	elif w.employer != "":
		var rival: Rival = Rivals.find(w.employer)
		base_region = Market.normalize_region(rival.home_region) if rival != null else ""
	# (Phase 95) A foreign worker who lives abroad lives in their own country's territory; anyone else in a US territory.
	var abroad: String = Market.get_region_for_nationality(w.nationality)
	if abroad != "" and randf() < 0.5:
		w.home_region = abroad
	elif base_region != "" and randf() < 0.6:
		w.home_region = base_region
	else:
		w.home_region = Market.STARTING_REGIONS[randi() % Market.STARTING_REGIONS.size()]
	var chance: float = 0.08
	if w.age >= 40:
		chance += 0.30
	elif w.age >= 34:
		chance += 0.18
	if not w.family.is_empty():
		chance += 0.12
	if w.personality == "Laid-back" or w.personality == "Loyal":
		chance += 0.05
	w.dislikes_travel = randf() < chance


static func get_home_region(w: Wrestler) -> String:
	ensure_travel_profile(w)
	return w.home_region


## Whether your promotion takes them away from home: it is based elsewhere, or it has run (in the last TRAVEL_LOOKBACK_DAYS) or
## booked a show in another region.
static func promotion_travels_for(w: Wrestler) -> bool:
	var home: String = get_home_region(w)
	if Market.get_home_region() != home:
		return true
	var today: int = GameState.get_total_days_elapsed()
	for event in GameState.events:
		if event.is_cancelled or event.scheduled_total_days < today - TRAVEL_LOOKBACK_DAYS:
			continue
		if Market.get_region(event) != home:
			return true
	return false


## The share on top of their price a homebody wants for travelling (0 if they don't mind, or you don't travel): 25-50%, fixed per
## person (from their name) so it doesn't change from one offer to the next.
static func get_travel_premium(w: Wrestler) -> float:
	ensure_travel_profile(w)
	if not w.dislikes_travel or not promotion_travels_for(w):
		return 0.0
	var spread: float = float(absi(w.wrestler_name.hash()) % 101) / 100.0
	return snappedf(lerpf(TRAVEL_PREMIUM_MIN, TRAVEL_PREMIUM_MAX, spread), 0.01)


## Whether a wrestler on a limited-dates deal can work a show (only shows in their home region).
static func can_work_show(w: Wrestler, event: Show) -> bool:
	return not w.limited_dates or Market.get_region(event) == get_home_region(w)


## What their price is multiplied by for what you give them: a promise, a creative control clause (see Resistance.CLAUSE_DISCOUNT), a
## merch cut and the phase 53 clauses (get_clause_discount). At least 0.5. `terms` is the same Dictionary evaluate_terms takes.
static func get_terms_discount(w: Wrestler, terms: Dictionary) -> float:
	var discount: float = 1.0 - float(PROMISE_DISCOUNT.get(String(terms.get("promise", "")), 0.0))
	if bool(terms.get("clause", false)):
		discount -= Resistance.CLAUSE_DISCOUNT
	discount -= get_merch_discount(w, int(terms.get("merch_cut", 0)))
	discount -= get_clause_discount(w, terms)
	return maxf(discount, 0.5)


## The price per show they would take for these terms, after every discount: {"ask", "floor"}. `terms`: {"years", "promise", "clause", "type",
## "merch_cut", "wage_floor", "win_bonus", "injury_protection", "limited_dates"} ("limited_dates" waives a homebody's travel premium - phase 63).
static func get_terms_prices(w: Wrestler, terms: Dictionary) -> Dictionary:
	var years: int = int(terms.get("years", 1))
	var contract_type: String = String(terms.get("type", "Written"))
	var limited: bool = bool(terms.get("limited_dates", false))
	var discount: float = get_terms_discount(w, terms)
	return {
		"ask": maxi(int(round(get_ask(w, years, contract_type, limited) * discount / 10.0) * 10.0), 50),
		"floor": maxi(int(round(get_floor(w, years, contract_type, limited) * discount / 10.0) * 10.0), 50),
	}


## Judges an offer of `salary` a show for `years`, with an optional promise (a Promises kind), an optional CREATIVE CONTROL
## clause (see Resistance: worth `Resistance.CLAUSE_DISCOUNT` off their price, since they get a say in booking), a contract type and a merch cut.
## Returns {"result": "accept" | "counter" | "reject" | "refuse", "message": String,
## "ask": int, "floor": int, "counter": int}.
static func evaluate(w: Wrestler, salary: int, years: int, promise_kind: String = "", creative_control: bool = false, contract_type: String = "Written", merch_cut: int = 0) -> Dictionary:
	return evaluate_terms(w, {"salary": salary, "years": years, "promise": promise_kind, "clause": creative_control, "type": contract_type, "merch_cut": merch_cut})


## The same, with the offer as a `terms` Dictionary: {"salary", "years", "promise", "clause", "type", "merch_cut", "wage_floor", "win_bonus",
## "injury_protection"} (all but salary and years optional; a wage floor above WAGE_FLOOR_MAX_FRACTION of the salary counts only up to it).
static func evaluate_terms(w: Wrestler, terms: Dictionary) -> Dictionary:
	var refusal: String = get_refusal(w)
	if refusal != "":
		return {"result": "refuse", "message": refusal, "ask": 0, "floor": 0, "counter": 0}
	var salary: int = int(terms["salary"])
	var prices: Dictionary = get_terms_prices(w, terms)
	var ask: int = int(prices["ask"])
	var floor_value: int = int(prices["floor"])
	var result: Dictionary = {"ask": ask, "floor": floor_value, "counter": 0}
	if salary >= ask:
		result["result"] = "accept"
		result["message"] = "%s is delighted and accepts." % w.wrestler_name
	elif salary >= floor_value:
		result["result"] = "accept"
		result["message"] = "%s thinks it over and accepts, though they hoped for a little more." % w.wrestler_name
	elif not bool(terms.get("limited_dates", false)) and get_travel_premium(w) > 0.0:
		# Phase 63: a homebody won't haggle over a touring deal - it covers the travel premium or limits their dates, or it's a no.
		result["result"] = "reject"
		result["message"] = "%s doesn't want to spend their life on the road away from home (%s). They'd want about %d%% more to travel, or a deal limited to dates in their home region." % [
			w.wrestler_name, get_home_region(w), int(round(get_travel_premium(w) * 100.0))]
	elif salary >= int(floor_value * 0.9):
		result["result"] = "counter"
		result["counter"] = int(round((ask + floor_value) / 2.0 / 10.0) * 10.0)
		result["message"] = "%s isn't quite there: they'd do it for %s a show." % [w.wrestler_name, UITheme.money(int(result["counter"]))]
	else:
		result["result"] = "reject"
		result["message"] = "%s is insulted by the offer. It's far too low." % w.wrestler_name
	return result


## Called when three offers have failed: talks break down for a while, depending on how close `last_offer` came to their
## `floor_value` and on who they are. A near miss cools off in 10-20 days; an ordinary impasse in 25-45; an insult (far below
## the floor), or anyone Volatile, in 50-90 days and costs a little more of their opinion of you. With no floor known, it is
## an ordinary impasse. Works for wrestlers and staff alike.
static func break_down_talks(person: Object, last_offer: int = 0, floor_value: int = 0) -> void:
	var days: int = randi_range(25, 45)
	var insulted: bool = str(person.get("personality")) == "Volatile" or (floor_value > 0 and last_offer < floor_value * INSULT_FRACTION)
	if insulted:
		days = randi_range(50, 90)
		change_opinion(person, -5)
	elif floor_value > 0 and last_offer >= floor_value * NEAR_MISS_FRACTION:
		days = randi_range(10, 20)
	person.no_deal_until_day = GameState.get_total_days_elapsed() + days
	change_opinion(person, -5)


## How they feel about talking terms, in words - never how long until they will (the player has to judge that). Works for staff too.
static func get_negotiation_mood_text(person: Object) -> String:
	if int(person.no_deal_until_day) > GameState.get_total_days_elapsed():
		if int(person.opinion_of_you) < 25:
			return "Furious over previous offers — refusing to take your calls."
		if int(person.opinion_of_you) < 50:
			return "Recent talks broke down — taking time to weigh outside options."
		return "Talks recently stalled — willing to revisit terms once the dust settles."
	return "Willing to listen to terms."


## Puts new terms on a wrestler already on your roster (a renewal or a raise). `clauses`: {"wage_floor", "win_bonus", "injury_protection"}
## (see set_clauses) - like creative control, a renewal without them clears them.
static func renew_wrestler(w: Wrestler, salary: int, years: int, promise_kind: String = "", creative_control: bool = false, contract_type: String = "Written", merch_cut: int = 0, clauses: Dictionary = {}) -> void:
	Bidding.on_renewed(w)
	# Whatever the old clauses owe for the days before the new deal is paid first.
	settle_clauses_for(w)
	w.creative_control = creative_control
	w.contract_type = contract_type
	w.merch_cut = clampi(merch_cut, 0, MERCH_CUT_MAX)
	w.salary_per_show = salary
	w.contract_weeks_remaining = years * WEEKS_PER_YEAR
	# A share of the merchandise is a mark of respect, and it cheers them up.
	w.morale = clampi(w.morale + 6 + int(w.merch_cut / 3.0), 0, 100)
	set_clauses(w, clauses)
	change_opinion(w, 4)
	change_company_opinion(w, 3)
	if promise_kind != "":
		Promises.make(w, promise_kind)
	Career.on_contract_signed()


# --- Clauses: wage floor, win bonus, injury protection (phase 53) ---------------------------------------

## How often they expect to win, 0.2-0.8: their career record, pulled towards 50-50 while it is short.
static func get_expected_win_rate(w: Wrestler) -> float:
	return clampf((w.career_wins + 5.0) / (w.career_matches + 10.0), 0.2, 0.8)


## How much they worry about getting hurt, 0.1-1: veterans, the injury-prone and anyone already injured worry most.
static func get_risk_aversion(w: Wrestler) -> float:
	var risk: float = 0.3
	if w.age >= 32:
		risk += 0.25
	if w.age >= 36:
		risk += 0.15
	risk += (w.injury_proneness - 50) / 100.0 * 0.4
	if w.is_injured:
		risk += 0.2
	return clampf(risk, 0.1, 1.0)


## The fraction a wage floor of `floor_value` a show takes off their price.
static func get_wage_floor_discount(w: Wrestler, floor_value: int) -> float:
	if floor_value <= 0:
		return 0.0
	var fraction: float = clampf(float(floor_value) / maxf(float(get_market_wage(w)), 1.0), 0.0, WAGE_FLOOR_MAX_FRACTION)
	# The lower down the card, the more a guarantee is worth to them.
	var fear: float = clampf((100.0 - get_influence(w)) / 60.0, 0.5, 1.5)
	return fraction * WAGE_FLOOR_VALUE * fear


## The fraction a win bonus of `percent` takes off their price: what they expect it to pay, a little discounted for the risk.
static func get_win_bonus_discount(w: Wrestler, percent: int) -> float:
	return clampi(percent, 0, WIN_BONUS_MAX) / 100.0 * get_expected_win_rate(w) * WIN_BONUS_VALUE


## The fraction injury protection of `percent` takes off their price: most for the risk-averse.
static func get_injury_protection_discount(w: Wrestler, percent: int) -> float:
	return clampi(percent, 0, INJURY_PROTECTION_MAX) / 100.0 * INJURY_PROTECTION_VALUE * (0.5 + get_risk_aversion(w))


## Everything the clauses in `terms` take off their price, together (see get_terms_discount).
static func get_clause_discount(w: Wrestler, terms: Dictionary) -> float:
	var clauses: Dictionary = normalize_clauses(terms, int(terms.get("salary", 0)))
	return get_wage_floor_discount(w, int(clauses["wage_floor"])) + get_win_bonus_discount(w, int(clauses["win_bonus"])) \
		+ get_injury_protection_discount(w, int(clauses["injury_protection"]))


## The three clauses from `terms`, clamped to what is allowed: {"wage_floor", "win_bonus", "injury_protection"}. `salary` > 0 caps the
## wage floor at WAGE_FLOOR_MAX_FRACTION of it.
static func normalize_clauses(terms: Dictionary, salary: int = 0) -> Dictionary:
	var floor_value: int = maxi(int(terms.get("wage_floor", 0)), 0)
	if salary > 0:
		floor_value = mini(floor_value, int(salary * WAGE_FLOOR_MAX_FRACTION))
	return {
		"wage_floor": floor_value,
		"win_bonus": clampi(int(terms.get("win_bonus", 0)), 0, WIN_BONUS_MAX),
		"injury_protection": clampi(int(terms.get("injury_protection", 0)), 0, INJURY_PROTECTION_MAX),
	}


## The clauses in a wrestler's current deal ({} if none, or if they were agreed before their current stint began).
static func get_clauses(w: Wrestler) -> Dictionary:
	if w == null:
		return {}
	var clauses: Dictionary = _clauses_of(w)
	if clauses.is_empty() or int(clauses.get("since_day", 0)) < w.signed_total_days:
		return {}
	return clauses


## The stored clauses (Wrestler.contract_clauses), moving any still kept the old way (object metadata, older saves) across first.
static func _clauses_of(w: Wrestler) -> Dictionary:
	if w.has_meta(CLAUSES_META):
		if w.contract_clauses.is_empty():
			w.contract_clauses = (w.get_meta(CLAUSES_META, {}) as Dictionary).duplicate()
		w.remove_meta(CLAUSES_META)
	return w.contract_clauses


static func has_clauses(w: Wrestler) -> bool:
	return not get_clauses(w).is_empty()


## Writes the clauses from `terms` onto the wrestler's deal (call once the wage is set; a wage floor is capped by it). No clause at all
## clears them. Injury protection cheers up the risk-averse.
static func set_clauses(w: Wrestler, terms: Dictionary) -> void:
	var clauses: Dictionary = normalize_clauses(terms, w.salary_per_show)
	if int(clauses["wage_floor"]) <= 0 and int(clauses["win_bonus"]) <= 0 and int(clauses["injury_protection"]) <= 0:
		clear_clauses(w)
		return
	var today: int = GameState.get_total_days_elapsed()
	clauses["since_day"] = today
	clauses["settled_day"] = today
	if w.has_meta(CLAUSES_META):
		w.remove_meta(CLAUSES_META)
	w.contract_clauses = clauses
	w.morale = clampi(w.morale + int(round(get_risk_aversion(w) * int(clauses["injury_protection"]) / 25.0)), 0, 100)


static func clear_clauses(w: Wrestler) -> void:
	if w.has_meta(CLAUSES_META):
		w.remove_meta(CLAUSES_META)
	w.contract_clauses = {}


## "wage floor $200 a show, 10% win bonus, 50% injury cover" ("" with none). Takes the stored Dictionary or terms.
static func describe_clauses(clauses: Dictionary) -> String:
	var parts: Array[String] = []
	if int(clauses.get("wage_floor", 0)) > 0:
		parts.append("wage floor %s a show" % UITheme.money(int(clauses["wage_floor"])))
	if int(clauses.get("win_bonus", 0)) > 0:
		parts.append("%d%% win bonus" % int(clauses["win_bonus"]))
	if int(clauses.get("injury_protection", 0)) > 0:
		parts.append("%d%% injury cover" % int(clauses["injury_protection"]))
	return ", ".join(parts)


## What a wrestler's clauses owe for your shows run from `from_day` up to (not including) `to_day`: {"floor", "bonus", "injury" (dollars),
## "wins", "missed" (shows)}. A show counts if it was run and they could have worked it (a branded show of another brand doesn't). A missed show
## pays the wage floor, or the injury cover if they are hurt now and it is more. Pure.
static func get_clause_payout(w: Wrestler, clauses: Dictionary, from_day: int, to_day: int) -> Dictionary:
	var owed: Dictionary = {"floor": 0, "bonus": 0, "injury": 0, "wins": 0, "missed": 0}
	var injury_pay: int = int(round(w.salary_per_show * int(clauses.get("injury_protection", 0)) / 100.0)) if w.is_injured else 0
	var floor_pay: int = int(clauses.get("wage_floor", 0))
	var bonus_pay: int = int(round(w.salary_per_show * int(clauses.get("win_bonus", 0)) / 100.0))
	for show in GameState.events:
		if not show.is_completed or show.scheduled_total_days < from_day or show.scheduled_total_days >= to_day:
			continue
		if Brands.is_branded(show) and not Brands.belongs_on(w, show):
			continue
		var worked: bool = false
		for match_data in show.matches:
			if String(match_data.get("result", "")) == "":
				continue
			var sides: Array = match_data["sides"]
			for side_index in range(sides.size()):
				if not sides[side_index].has(w.wrestler_name):
					continue
				worked = true
				if side_index == int(match_data["winner_side"]) and not MatchTypes.is_draw(match_data):
					owed["wins"] += 1
					owed["bonus"] += bonus_pay
		for segment in show.segments:
			var result: String = String(segment.get("result", ""))
			if result != "" and not result.begins_with("Segment cancelled") and Array(segment.get("wrestlers", [])).has(w.wrestler_name):
				worked = true
		if worked:
			continue
		owed["missed"] += 1
		if injury_pay > floor_pay:
			owed["injury"] += injury_pay
		else:
			owed["floor"] += floor_pay
	return owed


## Every Monday: every clause on the roster is paid for the week's shows (booked as "Wages").
static func settle_clauses() -> void:
	for w in GameState.roster:
		settle_clauses_for(w)


## Pays what one wrestler's clauses owe since they were last settled, and moves the settled day on to today.
static func settle_clauses_for(w: Wrestler) -> void:
	var clauses: Dictionary = get_clauses(w)
	if clauses.is_empty():
		return
	var today: int = GameState.get_total_days_elapsed()
	var owed: Dictionary = get_clause_payout(w, clauses, int(clauses.get("settled_day", today)), today)
	clauses["settled_day"] = today
	w.contract_clauses = clauses
	if int(owed["floor"]) > 0:
		Finances.record_expense("Wages", int(owed["floor"]), "Wage floor - %s (%s missed)" % [w.wrestler_name, UITheme.plural(int(owed["missed"]), "show")])
	if int(owed["injury"]) > 0:
		Finances.record_expense("Wages", int(owed["injury"]), "Injury cover - %s" % w.wrestler_name)
	if int(owed["bonus"]) > 0:
		Finances.record_expense("Wages", int(owed["bonus"]), "Win bonus - %s (%s)" % [w.wrestler_name, UITheme.plural(int(owed["wins"]), "win")])


# --- Negotiation: staff ---------------------------------------------------------------------------

static func get_staff_refusal(member: StaffMember) -> String:
	if member.no_deal_until_day > GameState.get_total_days_elapsed():
		return "%s: %s" % [member.staff_name, get_negotiation_mood_text(member)]
	if member.opinion_of_you < REFUSE_BELOW_OPINION:
		return "%s refuses to work for you after how they were treated." % member.staff_name
	if member.company_opinion < REFUSE_BELOW_COMPANY_OPINION:
		return "%s has lost faith in the promotion and won't talk about a deal." % member.staff_name
	if Staff.get_staff().has(member) and member.morale < 12:
		return "%s is far too unhappy to talk about a contract." % member.staff_name
	# (Phase 113) A big name doesn't take a job at a small promotion.
	if not Staff.get_staff().has(member) and Staff.get_reputation(member) >= Staff.BIG_NAME and int(Rivals.TIER_RANK.get(GameState.promotion.tier, 1)) <= 1:
		return "%s is a big name in the business and won't take a job with a %s promotion." % [member.staff_name, GameState.promotion.tier.to_lower()]
	return ""


static func get_staff_ask(member: StaffMember, months: int) -> int:
	# (Phase 113) Their reputation is part of the price (Staff.get_reputation_factor).
	var base: float = float(Staff.quote_salary(member.ability, member.role, GameState.promotion.tier)) * Staff.get_reputation_factor(member)
	if member.personality == "Ambitious":
		base *= 1.10
	var mood: float = 1.0 + (50.0 - get_loyalty(member)) * 0.003
	if Staff.get_staff().has(member):
		mood += (50 - member.morale) * 0.002
	# Security is worth a discount; a short deal costs a little extra.
	var length_effect: float = 0.03 if months < 12 else (-0.03 if months >= 24 else 0.0)
	return maxi(int(round(base * clampf(mood, 0.8, 1.3) * (1.0 + length_effect) / 50.0) * 50.0), 50)


static func get_staff_floor(member: StaffMember, months: int) -> int:
	var flex: float = clampf(0.03 + (get_loyalty(member) - 30.0) * 0.0015, 0.02, 0.12)
	return maxi(int(round(get_staff_ask(member, months) * (1.0 - flex) / 50.0) * 50.0), 50)


## Same shape as evaluate(), for a member of staff: `salary` is a month's pay.
static func evaluate_staff(member: StaffMember, salary: int, months: int) -> Dictionary:
	var refusal: String = get_staff_refusal(member)
	if refusal != "":
		return {"result": "refuse", "message": refusal, "ask": 0, "floor": 0, "counter": 0}
	var ask: int = get_staff_ask(member, months)
	var floor_value: int = get_staff_floor(member, months)
	var result: Dictionary = {"ask": ask, "floor": floor_value, "counter": 0}
	if salary >= ask:
		result["result"] = "accept"
		result["message"] = "%s accepts gladly." % member.staff_name
	elif salary >= floor_value:
		result["result"] = "accept"
		result["message"] = "%s accepts, though they hoped for a little more." % member.staff_name
	elif salary >= int(floor_value * 0.9):
		result["result"] = "counter"
		result["counter"] = int(round((ask + floor_value) / 2.0 / 50.0) * 50.0)
		result["message"] = "%s isn't quite there: they'd do it for %s a month." % [member.staff_name, UITheme.money(int(result["counter"]))]
	else:
		result["result"] = "reject"
		result["message"] = "%s is insulted by the offer. It's far too low." % member.staff_name
	return result


# --- Letting people go -------------------------------------------------------------------------------

## What releasing this wrestler would cost: their wage for each fortnight of contract left,
## at least one show and at most MAX_SEVERANCE_SHOWS - nothing for a verbal deal, half as much again for an exclusive one.
static func get_severance(w: Wrestler) -> int:
	@warning_ignore("integer_division")
	var shows: int = clampi(w.contract_weeks_remaining / 2, 1, MAX_SEVERANCE_SHOWS)
	return int(round(w.salary_per_show * shows * float(get_type_info(w.contract_type)["severance"])))


## What releasing a wrestler would do, worked out from how influential they are:
## {"influence", "tier", "severance", "locker_room" (morale each other wrestler loses),
## "talent_rep" (points off the talent market's confidence), "fans" (points off fan
## confidence), "relatives" (names of relatives who'll take it personally),
## "opinion_drop" (how much the wrestler's own opinion falls), "level": "Low" .. "Severe"}.
## A deal that is nearly over hurts far less to end.
static func get_release_impact(w: Wrestler) -> Dictionary:
	var influence: int = get_influence(w)
	var scale: float = 0.3 if w.contract_weeks_remaining <= 4 else 1.0
	var locker_room: int = int(round((1.0 + influence / 12.0) * scale))
	var talent_rep: int = int(round(influence / 10.0 * scale))
	var fans: int = int(round(maxf(w.popularity - 55.0, 0.0) / 6.0 * scale))
	var level: String = "Low"
	var severity: float = influence * scale
	if severity >= 75.0:
		level = "Severe"
	elif severity >= 55.0:
		level = "High"
	elif severity >= 35.0:
		level = "Moderate"
	return {
		"influence": influence, "tier": get_influence_word(influence), "severance": get_severance(w),
		"locker_room": locker_room, "talent_rep": talent_rep, "fans": fans,
		"relatives": Families.get_relative_names(w), "opinion_drop": int(round((25.0 + influence * 0.25) * scale)),
		"level": level,
	}


## Applies the fallout of a release (call once, after the wrestler has been removed): the
## locker room, the talent market, the fans, the wrestler and their family.
static func apply_release_impact(w: Wrestler, impact: Dictionary) -> void:
	for other in GameState.roster:
		other.morale = maxi(other.morale - int(impact["locker_room"]), 0)
		# Seeing how the company treats people shakes their faith in it.
		change_company_opinion(other, -int(ceil(int(impact["locker_room"]) / 2.0)))
	if GameState.boardroom != null:
		if int(impact["talent_rep"]) > 0:
			Boardroom.record_hit("roster", int(impact["talent_rep"]), "The locker room is unsettled by %s being let go." % w.wrestler_name)
		if int(impact["fans"]) > 0:
			Boardroom.record_hit("fans", int(impact["fans"]), "Fans are angry that %s was released." % w.wrestler_name)
	change_opinion(w, -int(impact["opinion_drop"]))
	Families.on_relative_released(w)
	Relationships.on_released(w)


## What letting a member of staff go does: the rest of the crew take it personally in
## proportion to how good the person was.
static func get_staff_release_impact(member: StaffMember) -> Dictionary:
	var scale: float = 0.3 if member.contract_months_remaining <= 1 else 1.0
	var crew_morale: int = int(round((1.0 + member.ability / 40.0) * scale))
	var staff_rep: int = int(round(member.ability / 25.0 * scale))
	var level: String = "Low"
	var severity: float = member.ability * scale
	if severity >= 75.0:
		level = "High"
	elif severity >= 50.0:
		level = "Moderate"
	return {
		"severance": Staff.get_severance(member), "crew_morale": crew_morale, "staff_rep": staff_rep,
		"opinion_drop": int(round((20.0 + member.ability * 0.2) * scale)), "level": level,
	}


static func apply_staff_release_impact(member: StaffMember, impact: Dictionary) -> void:
	for other in Staff.get_staff():
		other.morale = maxi(other.morale - int(impact["crew_morale"]), 0)
		change_company_opinion(other, -1)
	if GameState.boardroom != null and int(impact["staff_rep"]) > 0:
		Boardroom.record_hit("staff", int(impact["staff_rep"]), "Backstage is uneasy after %s was let go." % member.staff_name)
	change_opinion(member, -int(impact["opinion_drop"]))


# --- Loans (phase 61) ----------------------------------------------------------------------------------
##
## A LOAN sends one of your wrestlers to a rival for LOAN_WEEKS_MIN-LOAN_WEEKS_MAX weeks (loan_out: the rival pays you the fee; they work
## its shows - Rivals.get_roster - and come back a little more popular and experienced), or borrows a rival's wrestler for the same
## (loan_in: you pay the fee and their wage per show; they go back when it ends). The Wrestler's loan_direction / loan_employer /
## loan_weeks_remaining / loan_fee say which. weekly_loans runs the clocks down every Monday; end_loan brings them home (or back).
## While away, one of yours is off your roster: their contract, promises and training pause, and nobody can poach them (Bidding).

const LOAN_WEEKS_MIN: int = 4
const LOAN_WEEKS_MAX: int = 12
## The fee: this many times their market wage per week of the loan.
const LOAN_FEE_PER_WEEK: float = 1.5
## What a loan out brings back: popularity, and ring-psychology points (a random range each).
const LOAN_POPULARITY_GAIN: Array[int] = [2, 4]
const LOAN_EXPERIENCE_GAIN: Array[int] = [1, 2]
## A rival won't lend its best: its top LOAN_PROTECTED_STARS are not available.
const LOAN_PROTECTED_STARS: int = 2


static func is_on_loan(w: Wrestler) -> bool:
	return w.loan_direction != ""


static func get_loan_fee(w: Wrestler, weeks: int) -> int:
	return int(round(get_market_wage(w) * weeks * LOAN_FEE_PER_WEEK))


## "On loan to X - 5 weeks left" / "On loan from X - 5 weeks left" / "".
static func describe_loan(w: Wrestler) -> String:
	if w.loan_direction == "":
		return ""
	return "On loan %s %s - %s left" % ["to" if w.loan_direction == "out" else "from", w.loan_employer, UITheme.plural(w.loan_weeks_remaining, "week")]


## "" if one of yours could go to `rival_name` on loan for `weeks`, or why not.
static func check_can_loan_out(w: Wrestler, rival_name: String, weeks: int) -> String:
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	if is_on_loan(w):
		return "%s is already on loan." % w.wrestler_name
	var rival: Rival = Rivals.find(rival_name)
	if rival == null or rival.folded:
		return "Pick a rival promotion."
	if weeks < LOAN_WEEKS_MIN or weeks > LOAN_WEEKS_MAX:
		return "A loan runs %d to %d weeks." % [LOAN_WEEKS_MIN, LOAN_WEEKS_MAX]
	if w.is_injured:
		return "%s is injured." % w.wrestler_name
	if is_champion(w):
		return "%s is a champion - a belt can't leave with them." % w.wrestler_name
	if not Storylines.get_for_wrestler(w.wrestler_name).is_empty():
		return "%s is in a storyline." % w.wrestler_name
	if w.tag_team_name != "" or w.stable_name != "":
		return "%s is in a tag team or stable." % w.wrestler_name
	if w.retire_on_day >= 0:
		return "%s is about to retire." % w.wrestler_name
	if w.contract_weeks_remaining <= weeks:
		return "%s's contract runs out before the loan would end." % w.wrestler_name
	return ""


## Sends one of yours to a rival on loan: their bookings are called off, they join the rival's roster until the loan ends, and the rival pays
## the fee. Returns "" or why not.
static func loan_out(w: Wrestler, rival_name: String, weeks: int) -> String:
	var problem: String = check_can_loan_out(w, rival_name, weeks)
	if problem != "":
		return problem
	var fee: int = get_loan_fee(w, weeks)
	_cancel_bookings(w, "went on loan to %s" % rival_name)
	Mentorship.on_left(w)
	GameState.roster.erase(w)
	w.loan_direction = "out"
	w.loan_employer = rival_name
	w.loan_weeks_remaining = weeks
	w.loan_fee = fee
	w.employer = rival_name
	GameState.other_wrestlers.append(w)
	Finances.record_income("Appearances", fee, "Loan fee - %s to %s" % [w.wrestler_name, rival_name])
	Rivals.add_log(Rivals.find(rival_name), "Took %s on loan for %s." % [w.wrestler_name, UITheme.plural(weeks, "week")])
	Inbox.post("Talent", "%s goes on loan to %s" % [w.wrestler_name, rival_name],
		"%s will work for %s for %s. They paid %s, and %s will be back with some fresh experience." % [w.wrestler_name, rival_name, UITheme.plural(weeks, "week"), UITheme.money(fee), w.wrestler_name.split(" ")[0]],
		"res://ui/screens/rivals_screen.tscn")
	return ""


## "" if a rival's wrestler could come to you on loan for `weeks`, or why not: they work for an active rival (not among its top stars), are
## fit, you have a roster spot, and you can pay the fee.
static func check_can_loan_in(w: Wrestler, weeks: int) -> String:
	var rival: Rival = Bidding.get_employer(w)
	if rival == null:
		return "%s doesn't work for a rival promotion." % w.wrestler_name
	if is_on_loan(w):
		return "%s is already on loan." % w.wrestler_name
	if weeks < LOAN_WEEKS_MIN or weeks > LOAN_WEEKS_MAX:
		return "A loan runs %d to %d weeks." % [LOAN_WEEKS_MIN, LOAN_WEEKS_MAX]
	if Rivals.get_top_stars(rival, LOAN_PROTECTED_STARS).has(w):
		return "%s won't lend one of their biggest stars." % rival.rival_name
	if w.is_injured or w.retire_on_day >= 0:
		return "%s isn't available." % w.wrestler_name
	if not FreeAgency.has_free_spot():
		return "Your roster is full."
	if GameState.finances.balance < get_loan_fee(w, weeks):
		return "You can't afford the loan fee (%s)." % UITheme.money(get_loan_fee(w, weeks))
	return ""


## Borrows a rival's wrestler: you pay the fee, they join your roster (on their usual wage per show) until the loan ends. Returns "" or why not.
static func loan_in(w: Wrestler, weeks: int) -> String:
	var problem: String = check_can_loan_in(w, weeks)
	if problem != "":
		return problem
	var rival_name: String = w.employer
	var fee: int = get_loan_fee(w, weeks)
	Finances.record_expense("Wages", fee, "Loan fee - %s from %s" % [w.wrestler_name, rival_name])
	GameState.other_wrestlers.erase(w)
	w.loan_direction = "in"
	w.loan_employer = rival_name
	w.loan_weeks_remaining = weeks
	w.loan_fee = fee
	w.employer = ""
	w.rival_offers = []
	# (Kept clear of expiry: the loan, not the deal, decides when they go.)
	w.contract_weeks_remaining = weeks + 2
	w.last_match_day = GameState.get_total_days_elapsed()
	GameState.roster.append(w)
	Brands.assign_new(w)
	Rivals.add_log(Rivals.find(rival_name), "Loaned %s to %s for %s." % [w.wrestler_name, GameState.promotion.promotion_name, UITheme.plural(weeks, "week")])
	Inbox.post("Talent", "%s joins on loan from %s" % [w.wrestler_name, rival_name],
		"%s is yours to book for %s (fee %s, plus their usual wage per show). Then they go back to %s." % [w.wrestler_name, UITheme.plural(weeks, "week"), UITheme.money(fee), rival_name],
		"wrestler:%s" % w.wrestler_name)
	return ""


## Every Monday: each loan runs a week down; one that has run out (or whose rival has folded) ends.
static func weekly_loans() -> void:
	for w in GameState.roster.duplicate():
		if w.loan_direction == "in":
			w.loan_weeks_remaining -= 1
			if w.loan_weeks_remaining <= 0:
				end_loan(w)
	for w in GameState.other_wrestlers.duplicate():
		if w.loan_direction == "out":
			w.loan_weeks_remaining -= 1
			var rival: Rival = Rivals.find(w.loan_employer)
			if w.loan_weeks_remaining <= 0 or rival == null or rival.folded:
				end_loan(w)


## A loan ends: one of yours comes home (more popular and experienced, their deal and promises picking up where they left off); a rival's
## goes back to them (their bookings with you called off, anything they held vacated).
static func end_loan(w: Wrestler) -> void:
	var rival_name: String = w.loan_employer
	if w.loan_direction == "out":
		GameState.other_wrestlers.erase(w)
		w.employer = ""
		var gained: int = randi_range(LOAN_POPULARITY_GAIN[0], LOAN_POPULARITY_GAIN[1])
		w.popularity = clampi(w.popularity + gained, 0, 100)
		for i in range(randi_range(LOAN_EXPERIENCE_GAIN[0], LOAN_EXPERIENCE_GAIN[1])):
			var stat: String = Staff.RING_PSYCHOLOGY[randi() % Staff.RING_PSYCHOLOGY.size()]
			w.set(stat, mini(int(w.get(stat)) + 1, 100))
		w.last_match_day = GameState.get_total_days_elapsed()
		_clear_loan(w)
		GameState.roster.append(w)
		Inbox.post("Talent", "%s is back from %s" % [w.wrestler_name, rival_name],
			"%s's loan to %s is over and they are back on your roster - a little more popular and a little wiser for it." % [w.wrestler_name, rival_name],
			"wrestler:%s" % w.wrestler_name)
	elif w.loan_direction == "in":
		FreeAgency.remove_from_roster(w, "went back to %s" % rival_name)
		_clear_loan(w)
		var rival: Rival = Rivals.find(rival_name)
		if rival != null and not rival.folded:
			Lifecycle.sign_with(w, rival_name, randi_range(Lifecycle.ELSEWHERE_DEAL_WEEKS[0], Lifecycle.ELSEWHERE_DEAL_WEEKS[1]))
		else:
			FreeAgency.add_to_pool(w)
		Inbox.post("Talent", "%s's loan is over" % w.wrestler_name,
			"%s has gone back to %s." % [w.wrestler_name, rival_name if rival != null and not rival.folded else "the free-agent pool (%s is no more)" % rival_name],
			"res://ui/screens/rivals_screen.tscn")


static func _clear_loan(w: Wrestler) -> void:
	w.loan_direction = ""
	w.loan_employer = ""
	w.loan_weeks_remaining = 0
	w.loan_fee = 0


## Calls off a wrestler's matches and segments on shows still to come (the same wording as FreeAgency.remove_from_roster).
static func _cancel_bookings(w: Wrestler, reason: String) -> void:
	for show in GameState.events:
		if show.is_completed or show.is_cancelled:
			continue
		for match_data in show.matches:
			if match_data["result"] == "" and MatchTypes.get_participants(match_data).has(w.wrestler_name):
				match_data["result"] = "Match cancelled - %s %s." % [w.wrestler_name, reason]
		for segment in show.segments:
			if segment["result"] == "" and segment["wrestlers"].has(w.wrestler_name):
				segment["result"] = "Segment cancelled - %s %s." % [w.wrestler_name, reason]


# --- Time passing -------------------------------------------------------------------------------------

## Every Monday: pays the week's contract clauses, runs the loans down (phase 61), warns about deals running out, and lets expired ones walk.
static func weekly_update() -> void:
	update_company_opinions()
	settle_clauses()
	weekly_loans()
	for w in GameState.roster.duplicate():
		var weeks: int = w.contract_weeks_remaining
		if weeks <= 0:
			expire(w)
		elif WARNING_WEEKS.has(weeks):
			Inbox.post("Talent", "%s's contract is running out" % w.wrestler_name,
				"%s's deal ends in %s. Open their profile to negotiate a new one, or they will leave." % [w.wrestler_name, describe_weeks(weeks)],
				"wrestler:%s" % w.wrestler_name, "contract:%s:%d" % [w.wrestler_name, weeks])


## A deal ran out and wasn't renewed: they leave, no severance and no hard feelings (a
## little goodwill if they were happy, a little resentment if not).
static func expire(w: Wrestler) -> void:
	if not GameState.roster.has(w):
		return
	# A rival's wrestler here on loan goes back to them instead (phase 61).
	if w.loan_direction == "in":
		end_loan(w)
		return
	# With a rival's bid open they go to the rival, not the pool (leave_for_rival clears their clauses too).
	if Bidding.leave_for_rival(w):
		return
	settle_clauses_for(w)
	clear_clauses(w)
	FreeAgency.remove_from_roster(w, "left the promotion")
	change_opinion(w, 5 if w.morale >= 60 else -5)
	FreeAgency.add_to_pool(w)
	Inbox.post("Talent", "%s has left" % w.wrestler_name,
		"%s's contract ran out and they have left the promotion. You can still try to sign them again from the Free Agency screen." % w.wrestler_name,
		"res://ui/screens/free_agency_screen.tscn")
