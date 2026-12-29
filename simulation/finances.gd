extends RefCounted
class_name Finances

## The rules for the promotion's money - pure logic, no UI. The numbers live
## in GameState.finances (a FinanceState).
##
## Called from:
## - the event screen when a show is run                -> record_show()
## - GameState.apply_show_cancellation_penalty()        -> record_cancellation()
## - GameState._process_new_week() (every Monday)       -> weekly_update()
## - GameState.advance_day() (1st of every month)       -> monthly_update()
## - the Finances screen                                -> the get_*() / offer / sign functions
##
## The gist:
## - A SHOW earns tickets and merchandise (attendance depends on how over the
##   wrestlers on the card are, fan confidence and venue confidence), plus the
##   TV deal's fee (TV Shows) or PPV buys (PPVs). It costs venue hire,
##   production, the wrestlers' per-show wages and any medical bills.
## - EVERY WEEK the whole roster gets a small retainer.
## - EVERY MONTH sponsors pay, overheads are due, and the TV deal is checked
##   for missing episodes. Deals that reach their end renew or lapse depending
##   on how confident the network / sponsors are (Boardroom).
## - What a promotion earns and spends scales with its tier (TIERS).

## (Phase 76) TV TIME SLOTS: every TV deal airs in one (deal["slot"]; a deal from before phase 76 has none and counts as Midday).
##   ratings: multiplies the episode's TV rating (Ratings.record_show - and so the ratings battles)
##   ad: multiplies the episode fee actually paid (the advertising a prime-time audience brings in)
##   fee: multiplies the rights fee a network offers for that slot (_make_tv_deal / the negotiation)
##   par: added to the stars the network expects from a show (Boardroom.record_show) - prime time is judged harder, late night leniently
const SLOT_PRIME: String = "Prime Time"
const SLOT_MIDDAY: String = "Midday/Afternoon"
const SLOT_LATE: String = "Graveyard / Late Night"
## (2026-10-11) "cost": the episode's production cost, as a multiple of the tier's (record_show). Until then every slot cost the same, so
## a Graveyard episode - half a Prime Time one's fee - lost a Global promotion money every week, and a game that started with one (the
## starting slots are rolled) could not cover its fixed costs; a late-night show is a smaller production. (Prime Time at 1.15 was tried and
## dropped: most of a Global promotion's TV is prime time, and its episodes went from making money to losing it.) (2026-10-12) Midday 0.85
## (was 1.0): it earns a Prime Time episode's fee without the 1.15 rate and 1.25 advertising, and a Global promotion that started with
## three Midday deals couldn't cover its fixed costs, ran a growing overdraft and went into administration within about a year - with no
## budget lever on production to pull.
const TV_SLOTS: Dictionary = {
	"Prime Time": {"ratings": 1.3, "ad": 1.25, "fee": 1.15, "cost": 1.0, "par": 0.3, "blurb": "Evening prime time: the biggest audience and the best advertising (+25%), and a network that expects a lot."},
	"Midday/Afternoon": {"ratings": 1.0, "ad": 1.0, "fee": 1.0, "cost": 0.85, "par": 0.0, "blurb": "An afternoon slot: an ordinary audience and ordinary expectations - and a smaller show to put on."},
	"Graveyard / Late Night": {"ratings": 0.6, "ad": 1.0, "fee": 0.7, "cost": 0.6, "par": -0.5, "blurb": "Late at night: a small audience and a small fee, but a network that forgives a lot - and a cheaper show to put on."},
}
const SLOT_NAMES: Array[String] = ["Prime Time", "Midday/Afternoon", "Graveyard / Late Night"]
## The chance of each slot when a network offers a night: prime time mostly early in the week, late night mostly at the weekend.
const SLOT_ODDS: Dictionary = {
	0: [0.5, 0.4, 0.1], 1: [0.4, 0.45, 0.15], 2: [0.45, 0.4, 0.15], 3: [0.35, 0.45, 0.2], 4: [0.25, 0.45, 0.3], 5: [0.1, 0.35, 0.55], 6: [0.15, 0.45, 0.4],
}

## (Phase 76) TV DEAL NEGOTIATION (evaluate_tv_terms): the network's fair fee for the terms you ask is its opening fee re-rated for the
## slot (TV_SLOTS "fee"), the length (TERM_FEE - a short deal costs it more per episode) and the production you promise (each point above
## its standard FEE_PER_PRODUCTION more, each point below that much less). Asking more than fair is a gamble: the chance it says yes falls
## by ASK_PENALTY per 1% over (nothing up to fair). Prime time must be earned: it needs PRIME_MIN_CONFIDENCE network confidence unless the
## network offered it. It answers NEGOTIATION_ROUNDS times, counter-offering at its fair fee, then walks away.
## (Phase 90) SHOW LENGTH: a TV deal buys a slot of a set length (deal "runtime", minutes - Shows.get_show_runtime makes every episode fill
## it). A network gives a promotion lengths that suit its size (TV_LENGTH_RANGE - a regional promotion gets 30 to 90 minutes, a global one
## 90 to 240; "standard" is what it offers first), and pays by the length: the fee is re-rated by (length / standard) ^ TV_LENGTH_FEE_EXP -
## a longer show earns more, though not in proportion. A deal from before phase 90 has no "runtime": it keeps the TV Show's usual range
## (Shows.RUNTIME) and is paid as the standard length.
## RENEGOTIATING a signed deal (renegotiate_tv_deal - the Series tab's settings): the night, the slot, the length and the fee, re-rated like
## a new offer (the remaining months don't change). Asking over the fair fee is the same gamble, with the same NEGOTIATION_ROUNDS; once the
## network agrees - or walks away - the deal can't be reopened for RENEGOTIATE_COOLDOWN_DAYS. Moving the night costs RENEGOTIATE_NIGHT_HIT
## network confidence, whatever else is agreed.
const TV_LENGTHS: Array[int] = [30, 60, 90, 120, 180, 240]
const TV_LENGTH_RANGE: Dictionary = {
	"Global": {"min": 90, "max": 240, "standard": 180},
	"National": {"min": 60, "max": 180, "standard": 120},
	"Regional": {"min": 30, "max": 90, "standard": 60},
	"Independent": {"min": 30, "max": 60, "standard": 30},
}
const TV_LENGTH_FEE_EXP: float = 0.8
const RENEGOTIATE_COOLDOWN_DAYS: int = 30
const RENEGOTIATE_NIGHT_HIT: int = 3
const TERM_OPTIONS: Array[int] = [6, 12, 24]
const TERM_FEE: Dictionary = {6: 1.06, 12: 1.0, 24: 0.95}
const FEE_PER_PRODUCTION: float = 0.06
const PRODUCTION_RANGE: int = 2
const ASK_PENALTY: float = 3.0
const PRIME_MIN_CONFIDENCE: int = 55
const NEGOTIATION_ROUNDS: int = 3

## (Phase 87) SPONSOR NEGOTIATION (negotiate_sponsor_deal, SponsorNegotiationPopup): a sponsor's fair monthly fee is its base fee re-rated
## for the length (SPONSOR_TERM_FEE - a short deal costs it more a month) and lifted CLEAN_CONTENT_PREMIUM by a clean content clause.
## Asking over fair costs SPONSOR_ASK_PENALTY of the chance per 1% over; asking more than SPONSOR_INSULT_OVER over fair insults it and it
## walks at once. Like a network it answers NEGOTIATION_ROUNDS times, countering at its fair fee.
## Clauses, enforced in record_show: a CLEAN CONTENT sponsor fines you CLEAN_BREACH_FINE of a month's fee for each Bra & Panties or
## hardcore-boundary match (MatchTypes.HARDCORE_BOUNDARY_STIPS) you put on any show; an ACTIVATION sponsor names every show of one type
## (ACTIVATION_TYPES: "Main Event" or "PPV") - it pays a signing bonus up front and a fee for every such show, but docks
## ACTIVATION_LAPSE_FINE of the bonus in any month when none has run for ACTIVATION_GRACE_DAYS (monthly_update).
const SPONSOR_TERM_OPTIONS: Array[int] = [3, 6, 12, 24]
const SPONSOR_TERM_FEE: Dictionary = {3: 1.08, 6: 1.03, 12: 1.0, 24: 0.94}
const CLEAN_CONTENT_PREMIUM: float = 0.15
const CLEAN_BREACH_FINE: float = 0.5
const SPONSOR_ASK_PENALTY: float = 3.0
const SPONSOR_INSULT_OVER: float = 0.5
## Activation types: the signing bonus and the fee per named show, as multiples of the sponsor's base monthly fee.
const ACTIVATION_TYPES: Dictionary = {
	"Main Event": {"bonus": 1.0, "per_show": 0.25},
	"PPV": {"bonus": 1.5, "per_show": 0.4},
}
const ACTIVATION_GRACE_DAYS: int = 120
const ACTIVATION_LAPSE_FINE: float = 0.5

## (Phase 116) YOUR TV DEALS, DEEPER:
## - CONTENT STANDARDS (get_network_content - fixed per network, kept on a deal as "content"): a FAMILY network fines you FAMILY_FINE of the
##   episode fee for every Bra & Panties or hardcore-boundary match on its show (count_clean_content_breaches) and loses TV confidence; an
##   EDGY network pays EDGY_BONUS more per hardcore match (up to EDGY_BONUS_MAX); STANDARD doesn't care (_apply_network_content).
## - LIVE-ONLY deals (a deal's "live_only" - LIVE_ONLY_CHANCE of offers, more in prime time): the network won't take a taped episode
##   (Shows.check_can_tape refuses).
## - PRE-EMPTING (preempt_next_episode): once every PREEMPT_COOLDOWN_DAYS a deal's next episode can be skipped with the network's blessing -
##   the show comes off the calendar, nothing is docked, a little TV confidence is lost.
## - DROPPED SLOTS (offer_dropped_slot, from Rivals.review_tv): a network that drops a rival's show has that night free; it is offered to you
##   (FinanceState.slot_offers, an Inbox note) for SLOT_OFFER_DAYS, at the top of your next TV offers and a little better paid.
const CONTENT_STANDARDS: Array[String] = ["Family", "Standard", "Edgy"]
const FAMILY_FINE: float = 0.25
const EDGY_BONUS: float = 0.1
const EDGY_BONUS_MAX: float = 0.3
const LIVE_ONLY_CHANCE: float = 0.25
const PREEMPT_COOLDOWN_DAYS: int = 90
const SLOT_OFFER_DAYS: int = 60
const SLOT_OFFER_FACTOR: float = 1.1

## (Phase 77) How many Monday balance snapshots FinanceState.weekly_balances keeps (the Home screen graphs the last 12).
const BALANCE_WEEKS_KEPT: int = 26

## Everything that differs between a Global promotion and an Independent one.
## capacity: seats at a TV Show      ticket: base ticket price ($)
## venue_per_seat: hire cost per seat  production: cost of putting on a TV Show
## overhead: fixed monthly costs (offices, insurance, admin - staff salaries are separate)
## ppv_buys / ppv_price: buys at an average PPV, and the price per buy
## medical_per_week: cost per week of a wrestler's injury
## tv_fee / tv_slots: a typical TV deal's fee per weekly episode, and how many TV deals you can hold at once (0: none - run Web Shows)
## sponsor_fee / sponsor_slots: a typical sponsor's monthly fee, and how many
## sponsors you can have at once
## start_cash / start_tv / start_sponsors: what a new game begins with
## (Global was ticket 40, production 400k, overhead 1.2M and tv_fee 150k until the third three-year stress test, 2026-10-11: a well-run
## Global promotion grew from $6M to $109M in three years - +$25-40M a year after tax - while National made +$1-4M.)
const TIERS: Dictionary = {
	"Global": {
		"capacity": 10000, "ticket": 36, "venue_per_seat": 5.0, "production": 500000, "overhead": 1800000,
		"ppv_buys": 24000, "ppv_price": 30, "medical_per_week": 4000,
		"tv_fee": 120000, "tv_slots": 3, "sponsor_fee": 90000, "sponsor_slots": 5,
		"start_cash": 6000000, "start_tv": true, "start_sponsors": 4,
	},
	## (National was ticket 22, production 60k and overhead 220k until 2026-10-11: Northern Pro Wrestling made $4.7-7.3M a year on a $1.5M
	## start with the stress-test booker.)
	"National": {
		"capacity": 4000, "ticket": 20, "venue_per_seat": 5.0, "production": 72000, "overhead": 300000,
		"ppv_buys": 5000, "ppv_price": 25, "medical_per_week": 1500,
		"tv_fee": 24000, "tv_slots": 2, "sponsor_fee": 18000, "sponsor_slots": 4,
		"start_cash": 1500000, "start_tv": true, "start_sponsors": 3,
	},
	"Regional": {
		"capacity": 1400, "ticket": 16, "venue_per_seat": 4.0, "production": 9000, "overhead": 18000,
		"ppv_buys": 1200, "ppv_price": 18, "medical_per_week": 600,
		"tv_fee": 6500, "tv_slots": 1, "sponsor_fee": 4500, "sponsor_slots": 3,
		"start_cash": 350000, "start_tv": true, "start_sponsors": 2,
	},
	"Independent": {
		"capacity": 600, "ticket": 22, "venue_per_seat": 3.0, "production": 900, "overhead": 1500,
		"ppv_buys": 150, "ppv_price": 10, "medical_per_week": 150,
		"tv_fee": 1500, "tv_slots": 0, "sponsor_fee": 1000, "sponsor_slots": 2,
		"start_cash": 45000, "start_tv": false, "start_sponsors": 1,
	},
}
## The economy's balance (retuned after a year-long playtest in which a National promotion with decent booking went from $1.5M to
## $5.9M, selling out every show): the share of seats that sells before the card or the fans count (see calc_attendance), and
## merchandise per head as a share of the ticket price (it was 0.35 - merch made more than half as much as the gate).
const ATTENDANCE_BASE_FILL: float = 0.10
## (2026-10-11) A small promotion's loyal locals: the base fill by tier (get_base_fill; ATTENDANCE_BASE_FILL for the big two). Before this a
## Regional or Independent promotion sold 40-45% of its seats for its first months and lost $40-75k / $10-15k a month until its crowds
## doubled over the year - the starting cash barely covered it.
const SMALL_TIER_BASE_FILL: Dictionary = {"Regional": 0.15, "Independent": 0.2}


static func get_base_fill() -> float:
	return float(SMALL_TIER_BASE_FILL.get(GameState.promotion.tier if GameState.promotion != null else "", ATTENDANCE_BASE_FILL))
const MERCH_PER_HEAD: float = 0.22
## Tax on a profitable month (monthly_update - nothing is due in a month that lost money). Added after the three-year stress test, where a
## well-run National promotion grew from $1.5M to $10M and a Global one from $6M to $50M: success kept almost everything it earned.
const PROFIT_TAX_RATE: float = 0.25

## How each kind of show differs from a TV Show: seats sold, ticket price,
## and how expensive it is to put on.
const SHOW_TYPES: Dictionary = {
	"TV Show": {"capacity": 1.0, "price": 1.0, "cost": 1.0},
	"House Show": {"capacity": 0.7, "price": 0.8, "cost": 0.5},
	"PPV": {"capacity": 1.5, "price": 1.5, "cost": 2.0},
	"Main Event": {"capacity": 1.2, "price": 1.25, "cost": 1.3},
	# Taped in front of a small crowd and streamed: no TV deal needed.
	"Web Show": {"capacity": 0.4, "price": 0.7, "cost": 0.3},
}

## (Phase 108) "Venue Rental": renting out your own arena (Investments).
const INCOME_CATEGORIES: Array[String] = ["Tickets", "Merchandise", "TV Rights", "Streaming", "PPV Buys", "Sponsorship", "Venue Rental", "Fines", "Appearances"]
## (Phase 105) "Interest": loan interest, early-repayment fees and overdraft interest (see Debt).
## (Phase 106) "Marketing": the marketing budget (Budgets). (Phase 107) "Merch Stock": making merchandise for the online store (Merch).
const EXPENSE_CATEGORIES: Array[String] = ["Wages", "Staff", "Venue Hire", "Production", "Overheads", "Marketing", "Travel", "Medical", "Penalties", "Royalties", "Merch Stock", "Appearances", "Facilities", "Interest", "Tax"]

## The lines of the Finances trend chart. Each adds up some categories over every completed month: `kind` "income" or "expense" says which side of the books
## they are on, or "net" for the month's profit or loss. `on` says whether the line starts switched on.
## (A getter, not a const: the series colours follow the Settings theme - UITheme.apply_palette.)
static var CHART_SERIES: Array:
	get: return [
	{"id": "tickets", "name": "Ticket Gate", "kind": "income", "categories": ["Tickets"], "color": UITheme.TEAL, "on": true},
	{"id": "merch", "name": "Merch", "kind": "income", "categories": ["Merchandise"], "color": UITheme.PURPLE, "on": true},
	{"id": "tv", "name": "TV / Streaming", "kind": "income", "categories": ["TV Rights", "Streaming", "PPV Buys"], "color": UITheme.BLUE, "on": true},
	{"id": "sponsors", "name": "Sponsor", "kind": "income", "categories": ["Sponsorship"], "color": UITheme.GREEN, "on": true},
	{"id": "wages", "name": "Wages", "kind": "expense", "categories": ["Wages", "Royalties"], "color": UITheme.ORANGE, "on": true},
	{"id": "venue", "name": "Travel / Venue", "kind": "expense", "categories": ["Travel", "Venue Hire"], "color": UITheme.RED, "on": false},
	{"id": "production", "name": "Production", "kind": "expense", "categories": ["Production"], "color": UITheme.YELLOW, "on": false},
	{"id": "staff", "name": "Staff", "kind": "expense", "categories": ["Staff"], "color": Color("#ff7eb6"), "on": false},
	{"id": "net", "name": "Net Profit", "kind": "net", "categories": [], "color": UITheme.TEXT, "on": false},
]

## Every wrestler on the roster gets this fraction of their per-show wage
## every week, on top of the full wage for each show they work.
const RETAINER_FRACTION: float = 0.2

const LEDGER_LENGTH: int = 60
const MONTHS_KEPT: int = 12
const REPORTS_KEPT: int = 10
const NOTICES_KEPT: int = 10

const TV_NETWORKS: Array[String] = [
	"Continental Broadcasting", "Sportsvision", "Metro Sports Network", "Prime Arena TV",
	"Global Fight Network", "Heartland Cable", "StreamZone", "Ironbridge Television",
]
## Names networks give their weekly slot: "<weekday> Night <name>".
const TV_SHOW_NAMES: Array[String] = [
	"Warfare", "Showdown", "Ringside", "Mayhem", "Primetime", "Uncut", "Rampage", "Carnage",
]
## The days a network will put wrestling on (Monday to Saturday).
const TV_WEEKDAYS: Array[int] = [0, 1, 2, 3, 4, 5]
## A network docks this fraction of the fee for an episode it doesn't get.
const MISSED_EPISODE_DOCK: float = 0.5
## A web show earns this fraction of the tier's TV fee at best (scaled by the card and the fans).
const WEB_FEE_FRACTION: float = 0.3

const SPONSOR_NAMES: Array[String] = [
	"Titan Energy", "Ironclad Tools", "Summit Motors", "Blue Harbour Bank", "Redline Sports Drinks",
	"Nova Mobile", "Apex Insurance", "Granite Construction", "Falcon Airlines", "Ember Grill",
	"Vanguard Security", "Skyline Hotels", "Maple & Rye Whiskey", "Voltage Gaming", "Cobalt Cars",
	"Golden Crust Pizza", "Prime Fitness", "Northstar Telecom", "Anvil Boots", "Tidal Beverages",
]


# --- Setting up -------------------------------------------------------------------

## Fresh books for a new game: starting cash, and a TV deal and sponsors that
## suit the promotion's tier.
static func create_state(promotion: Promotion) -> FinanceState:
	var tier: Dictionary = get_tier(promotion.tier)
	var state := FinanceState.new()
	state.balance = int(tier["start_cash"])
	# The production you start with is just what your starting TV deal expects (see Production).
	state.production = Production.create_starting_levels(promotion.tier)
	# (Phase 94) A preset can start with more than one deal (Promotion.start_tv_deals - a brand-split one has a show per brand), each on its
	# own night and within the tier's TV slots.
	var starting_deals: int = promotion.start_tv_deals if promotion.start_tv_deals > 0 else (1 if tier["start_tv"] else 0)
	var taken_days: Array[int] = []
	# (Phase 101) A database promotion's own shows (Promotion.start_shows) set each deal's name, night and network.
	for i in range(mini(starting_deals, int(tier["tv_slots"]))):
		var spec: Dictionary = promotion.start_shows[i] if i < promotion.start_shows.size() else {}
		var deal: Dictionary = _make_tv_deal(tier, 1.0, randi_range(6, 12), taken_days, int(spec.get("weekday", -1)), promotion)
		if String(spec.get("name", "")) != "":
			deal["show_name"] = String(spec["name"])
		if String(spec.get("network", "")) != "":
			deal["network"] = String(spec["network"])
		if String(spec.get("brand", "")) != "":
			deal["brand"] = String(spec["brand"])
		deal["required_production"] = int(Production.TIER_STANDARD.get(promotion.tier, 0))
		deal["id"] = "tv%d" % state.next_deal_id
		state.next_deal_id += 1
		taken_days.append(int(deal["weekday"]))
		state.tv_deals.append(deal)

	var used_names: Array[String] = []
	for i in range(int(tier["start_sponsors"])):
		state.sponsor_deals.append(_make_sponsor_deal(tier, 1.0, randi_range(4, 12), used_names))
	return state


## (Phase 101) The TV networks in this world: a database's own (Promotion.custom_networks), else the built-in TV_NETWORKS.
static func get_networks(promotion: Promotion = null) -> Array[String]:
	var promo: Promotion = promotion if promotion != null else GameState.promotion
	if promo != null and not promo.custom_networks.is_empty():
		return promo.custom_networks
	return TV_NETWORKS


static func get_tier(tier_name: String) -> Dictionary:
	return TIERS.get(tier_name, TIERS["Independent"])


static func _promotion_tier() -> Dictionary:
	return get_tier(GameState.promotion.tier)


# --- Reading the books --------------------------------------------------------------

## What the whole roster costs in retainers each week.
static func get_weekly_payroll() -> int:
	var total: float = 0.0
	for w in GameState.roster:
		total += w.salary_per_show * RETAINER_FRACTION
	return int(round(total))


## The monthly overheads (offices, insurance, admin), after any saving from
## a good accountant. (Phase 106) Less the share the budget levers take at Standard (Budgets - they are charged on their own lines).
static func get_monthly_overheads() -> int:
	return int(round(get_base_overheads() * (1.0 - Budgets.get_total_share())))


## (Phase 106) The overheads before the budget levers are taken out (what get_monthly_overheads was until then).
static func get_base_overheads() -> int:
	return int(round(int(_promotion_tier()["overhead"]) * Staff.get_overhead_multiplier()))


## Costs that arrive whether or not you run a show: overheads, staff
## salaries, and a month of wrestler retainers (a 30-day month is 30/7 weeks).
## (Phase 105) Loan repayments are part of it - (phase 106) and the budget levers.
static func get_monthly_fixed_costs() -> int:
	return get_monthly_overheads() + Budgets.get_monthly_total() + Staff.get_monthly_payroll() + Production.get_monthly_upkeep() + int(round(get_weekly_payroll() * 30.0 / 7.0)) + Debt.get_monthly_repayments()


## Money you can count on each month: sponsor fees.
static func get_monthly_guaranteed_income() -> int:
	var total: int = 0
	for deal in GameState.finances.sponsor_deals:
		total += int(deal["monthly_fee"])
	return total


## Profit or loss of the last completed month, or 0 if there isn't one yet.
static func get_last_month_net() -> int:
	var months: Array[Dictionary] = GameState.finances.months
	return int(months[-1]["net"]) if not months.is_empty() else 0


static func has_month_history() -> bool:
	return not GameState.finances.months.is_empty()


## The chart line with this id (see CHART_SERIES), or an empty Dictionary.
static func get_chart_series(series_id: String) -> Dictionary:
	for series in CHART_SERIES:
		if series["id"] == series_id:
			return series
	return {}


## One value per completed month (oldest first, at most MONTHS_KEPT) for a chart line: the categories of `series` added up, or the month's net.
static func get_series_values(series: Dictionary) -> Array[int]:
	var values: Array[int] = []
	if GameState.finances == null:
		return values
	for month in GameState.finances.months:
		if series["kind"] == "net":
			values.append(int(month["net"]))
			continue
		var side: Dictionary = month["income"] if series["kind"] == "income" else month["expenses"]
		var total: int = 0
		for category in series["categories"]:
			total += int(side.get(category, 0))
		values.append(total)
	return values


## The names of the completed months (oldest first), matching get_series_values.
static func get_month_labels() -> Array[String]:
	var labels: Array[String] = []
	if GameState.finances == null:
		return labels
	for month in GameState.finances.months:
		labels.append(String(month["label"]))
	return labels


static func get_income_this_month() -> int:
	return _sum_values(GameState.finances.month_income)


static func get_expenses_this_month() -> int:
	return _sum_values(GameState.finances.month_expenses)


static func get_sponsor_slots() -> int:
	return int(_promotion_tier()["sponsor_slots"])


## How many TV deals this promotion can hold at once.
static func get_tv_slots() -> int:
	return int(_promotion_tier()["tv_slots"])


## The TV deal with this id, or an empty Dictionary.
static func get_tv_deal(deal_id: String) -> Dictionary:
	if GameState.finances == null or deal_id == "":
		return {}
	for deal in GameState.finances.tv_deals:
		if deal["id"] == deal_id:
			return deal
	return {}


## "Mondays" - the day a deal's show airs.
static func get_deal_day_text(deal: Dictionary) -> String:
	return "%ss" % GameState.WEEKDAY_NAMES[int(deal["weekday"])]


## The most a show of this type can hold - for the attendance figure.
static func get_capacity(show_type: String) -> int:
	var mods: Dictionary = SHOW_TYPES.get(show_type, SHOW_TYPES["TV Show"])
	return int(round(int(_promotion_tier()["capacity"]) * float(mods["capacity"])))


# --- Things that happen ------------------------------------------------------------

# --- Ticket tiers (phase 60) -----------------------------------------------------------------

## A show's ticket pricing (Show.ticket_tier): price multiplies the ticket price; a Budget show sells `demand` more tickets; a dearer one
## loses up to `elasticity` of its crowd where the market is cold (Market.get_market_heat 0) and next to nothing where it is red hot (1).
const TICKET_TIERS: Dictionary = {
	"Budget": {"price": 0.75, "demand": 1.12, "elasticity": 0.0, "blurb": "Cheap seats: more people through the door, less from each."},
	"Standard": {"price": 1.0, "demand": 1.0, "elasticity": 0.0, "blurb": "The usual prices."},
	"Premium": {"price": 1.3, "demand": 1.0, "elasticity": 0.3, "blurb": "Dearer seats: worth it where the fans love you, a hard sell where they don't."},
	"VIP": {"price": 1.7, "demand": 1.0, "elasticity": 0.55, "blurb": "Top-dollar pricing for a hot market or a flagship. Anywhere cold, the seats stay empty."},
}
const TICKET_TIER_NAMES: Array[String] = ["Budget", "Standard", "Premium", "VIP"]
const DEFAULT_TICKET_TIER: String = "Standard"


static func get_ticket_tier(show: Show) -> String:
	return show.ticket_tier if TICKET_TIERS.has(show.ticket_tier) else DEFAULT_TICKET_TIER


## The crowd multiplier from the show's ticket pricing on `day` (see TICKET_TIERS).
static func get_ticket_demand(show: Show, day: int) -> float:
	var info: Dictionary = TICKET_TIERS[get_ticket_tier(show)]
	return float(info["demand"]) * (1.0 - float(info["elasticity"]) * (1.0 - Market.get_market_heat(show, day)))


static func get_ticket_price_multiplier(show: Show) -> float:
	return float(TICKET_TIERS[get_ticket_tier(show)]["price"])


## How many people a show draws, decided by advance sales (the card and the mood), not by how good the show turns out to be.
## Demand is worked out as a fraction of the show type's usual crowd - from the card's draw, fan and venue confidence,
## how well known the promotion is in the region, how saturated the region is, a hot card and a flagship - and
## the venue's seats then cap it. Returns {"attendance", "capacity", "draw", "demand", "region", "venue", "level"}
## (`level` is the region's saturation on `day`). Also used for the forecast on the event page (`day` = the show's date).
static func calc_attendance(show: Show, participants: Array[Wrestler], draw_bonus: float, day: int) -> Dictionary:
	# How much of a draw is the card? (average popularity of who worked, 0-1)
	var draw: float = 0.3
	if not participants.is_empty():
		var popularity_total: float = 0.0
		for w in participants:
			popularity_total += w.popularity
		draw = popularity_total / participants.size() / 100.0
	# Hot storylines on the card sell tickets.
	draw = clampf(draw + draw_bonus, 0.0, 1.0)
	var fans: float = float(GameState.boardroom.confidence["fans"]) / 100.0
	var venues: float = float(GameState.boardroom.confidence["venues"]) / 100.0

	# (The base was 0.20 until the year-long playtest: with any competent booking every show sold out by mid-year. A full house now
	# needs a card that draws, or fans who are behind you.)
	var fill: float = clampf(get_base_fill() + 0.35 * draw + 0.30 * fans + 0.10 * venues, 0.10, 1.0)
	var region: String = Market.get_region(show)
	var venue_name: String = Market.get_venue_label(show)
	var hot_card: float = 1.0 + 0.6 * maxf(0.0, draw - 0.55)
	var demand: float = fill * Market.get_pull(region) * Market.get_saturation_multiplier(show, day) * hot_card * (Market.FLAGSHIP_DEMAND if show.is_flagship else 1.0)
	# (Phase 60) a famous building, and what the tickets cost.
	demand *= Market.get_prestige_multiplier(show) * get_ticket_demand(show, day)
	# (Phase 70) A fan boycott threat keeps people from buying in advance (Boardroom's "fans" crisis).
	demand *= Boardroom.get_ticket_demand_multiplier()
	# ...and how the fan segments who come to this kind of show feel about you (see FanSegments).
	demand *= FanSegments.get_attendance_multiplier(show)
	# (Phase 79) A show in the booker's own home region: a little local respect at the box office.
	demand *= Career.get_home_demand_multiplier(show)
	# (Phase 106) ...and the marketing budget.
	demand *= Budgets.get_demand_multiplier()
	demand = maxf(demand, 0.05)
	var capacity: int = Market.get_show_capacity(show)
	var attendance: int = mini(capacity, int(round(get_capacity(show.show_type) * demand)))
	return {
		"attendance": attendance, "capacity": capacity, "draw": draw, "demand": demand, "region": region, "venue": venue_name,
		"level": Market.get_level(Market.get_ratio(region, day, show)),
	}


## A forecast for a show still to be run: the crowd its booked card would draw today (0 booked = an unknown card).
static func estimate_attendance(show: Show) -> Dictionary:
	var names: Array[String] = Market.get_card_names(show)
	var participants: Array[Wrestler] = []
	for wrestler_name in names:
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w != null:
			participants.append(w)
	var bonus: float = 0.0
	if not names.is_empty():
		bonus = minf(Storylines.get_draw_bonus(names) + Factions.get_draw_bonus(names), 0.25)
	# A legend booked as a special guest draws too (see Legends).
	bonus += Legends.get_draw_bonus(show)
	return calc_attendance(show, participants, bonus, maxi(show.scheduled_total_days, GameState.get_total_days_elapsed()))


## A show has just been run. `participants` are the wrestlers who actually
## worked a match; `injury_weeks` is the total weeks of new injuries. Books all
## the income and costs (`draw_bonus`: extra draw from hot storylines and full
## tag teams / stables; `extra_production`: extra staging cost as a fraction of the
## show's production, from cage / Hell in a Cell / Royal Rumble matches), and returns a report (also worth storing on the Show):
## {"attendance", "capacity", "gate", "merch", "tv", "web", "ppv", "wages", "venue",
##  "production", "medical", "income", "expenses", "profit"}
static func record_show(show: Show, participants: Array[Wrestler], injury_weeks: int, draw_bonus: float = 0.0, extra_production: float = 0.0, dark_workers: Array[Wrestler] = []) -> Dictionary:
	var state: FinanceState = GameState.finances
	var tier: Dictionary = _promotion_tier()
	var mods: Dictionary = SHOW_TYPES.get(show.show_type, SHOW_TYPES["TV Show"])
	var flagship: bool = show.is_flagship

	var crowd: Dictionary = calc_attendance(show, participants, draw_bonus, GameState.get_total_days_elapsed())
	var draw: float = crowd["draw"]
	var fans: float = float(GameState.boardroom.confidence["fans"]) / 100.0
	var capacity: int = crowd["capacity"]
	var attendance: int = crowd["attendance"]
	var ticket_price: float = float(tier["ticket"]) * float(mods["price"]) * (Market.FLAGSHIP_PRICE if flagship else 1.0) * get_ticket_price_multiplier(show)

	var gate: int = int(round(attendance * ticket_price))
	# (Phase 70: a boycott that went ahead leaves the merchandise stands quiet for a while - Boardroom.get_merch_multiplier.)
	# (The fan segments: families buy the most merchandise - FanSegments.get_merch_multiplier.)
	var merch: int = int(round(attendance * float(tier["ticket"]) * MERCH_PER_HEAD * (0.5 + draw) * FanSegments.get_merch_multiplier() * Staff.get_merch_multiplier() * (Market.FLAGSHIP_MERCH if flagship else 1.0) * Boardroom.get_merch_multiplier()))
	# (Phase 76) Wrestlers in Hot and Red Hot storylines sell: the card's merchandise surges with them (get_merch_surge), and their
	# royalty share grows with it (get_merch_royalties).
	var merch_surge: float = get_merch_surge(participants)
	merch = int(round(merch * (1.0 + merch_surge)))

	# A TV Show pays the fee of the deal it airs under (a TV Show with no deal earns nothing from TV).
	# (Phase 76) A pre-taped episode is paid for when it airs (air_taped_episode), not tonight.
	var tv_income: int = 0
	var deal: Dictionary = get_tv_deal(show.tv_deal_id) if show.show_type == "TV Show" else {}
	var tv_docked: int = 0
	if not deal.is_empty() and not show.broadcast_pending:
		var delivered: Dictionary = _deliver_episode(show, deal)
		tv_income = int(delivered["tv"])
		tv_docked = int(delivered["docked"])
	# (Phase 116) The network's view of the content (a taped episode is judged at the taping - the network has the tape).
	var content: Dictionary = _apply_network_content(show, deal) if not deal.is_empty() else {"bonus": 0, "fine": 0}

	# A web show streams: a little income from views and adverts.
	var web_income: int = 0
	if show.show_type == "Web Show":
		web_income = int(round(int(tier["tv_fee"]) * WEB_FEE_FRACTION * (0.5 + draw + fans * 0.5)))

	var ppv_income: int = 0
	if show.show_type == "PPV":
		# (Hardcore and online fans buy the most PPVs - FanSegments.get_ppv_multiplier.)
		var buys: float = int(tier["ppv_buys"]) * (0.4 + fans * 0.5 + draw * 0.4) * (Market.FLAGSHIP_PPV if flagship else 1.0) * FanSegments.get_ppv_multiplier() * Budgets.get_demand_multiplier()
		ppv_income = int(round(buys * int(tier["ppv_price"])))

	var wages: int = 0
	for w in participants:
		wages += w.salary_per_show
	# Whoever worked only a dark match is paid too (they were not part of what the crowd came for, so they don't change the draw).
	for w in dark_workers:
		if not participants.has(w):
			wages += w.salary_per_show
	# (A named venue has its own seats and rate - phase 60; a generic one the tier's rate times its size.)
	var venue: int = Market.get_show_venue_cost(show)
	var production: int = int(round(int(tier["production"]) * float(mods["cost"]) * get_slot_cost_multiplier(show) * (1.0 + minf(extra_production, 1.5)) * Staff.get_production_multiplier() * (Market.FLAGSHIP_PRODUCTION if flagship else 1.0)))
	var travel: int = Market.get_travel_cost(crowd["region"])
	var medical: int = int(round(injury_weeks * int(tier["medical_per_week"]) * Staff.get_medical_cost_multiplier()))

	var royalties: int = get_merch_royalties(participants, merch)

	var note: String = show.show_name
	_earn("Tickets", gate, "%s - %s tickets" % [note, UITheme.number(attendance)])
	_earn("Merchandise", merch, "%s - merchandise" % note)
	_earn("TV Rights", tv_income, "%s - TV fee (%s)" % [note, deal.get("network", "")])
	_earn("Streaming", web_income, "%s - streaming and adverts" % note)
	_earn("PPV Buys", ppv_income, "%s - pay-per-view buys" % note)
	_spend("Wages", wages, "%s - wrestler wages" % note)
	_spend("Venue Hire", venue, "%s - venue" % note)
	_spend("Production", production, "%s - production" % note)
	_spend("Travel", travel, "%s - travel to %s" % [note, crowd["region"]])
	_spend("Medical", medical, "%s - injury treatment" % note)
	_spend("Royalties", royalties, "%s - merchandise cuts paid to wrestlers" % note)
	# (Phase 87) Sponsor clauses: activation fees for a named show, fines for breaking a clean content clause.
	var clauses: Dictionary = _enforce_sponsor_clauses(show)

	var income: int = gate + merch + tv_income + web_income + ppv_income + int(clauses["activation"]) + int(content["bonus"])
	var expenses: int = wages + venue + production + travel + medical + royalties + int(clauses["penalties"]) + int(content["fine"])
	var report: Dictionary = {
		"attendance": attendance, "capacity": capacity, "gate": gate, "merch": merch,
		"tv": tv_income, "tv_docked": tv_docked, "tv_pending": show.broadcast_pending, "merch_surge": snappedf(merch_surge, 0.01), "web": web_income, "ppv": ppv_income, "wages": wages, "venue": venue,
		"production": production, "travel": travel, "medical": medical, "royalties": royalties,
		"income": income, "expenses": expenses, "profit": income - expenses,
		"region": crowd["region"], "venue_name": crowd["venue"], "saturation": crowd["level"], "flagship": flagship,
		"ticket_tier": get_ticket_tier(show), "ticket_price": snappedf(ticket_price, 0.01),
		"sponsor_activation": int(clauses["activation"]), "sponsor_penalties": int(clauses["penalties"]),
	}

	state.show_reports.append({
		"name": show.show_name, "type": show.show_type, "date": _today_text(),
		"attendance": attendance, "profit": income - expenses,
	})
	_trim(state.show_reports, REPORTS_KEPT)
	return report


## What the wrestlers who took a merchandise cut are owed for a show: the merchandise is shared out between the wrestlers who worked it in
## proportion to how much of it each sells (Contracts.get_merch_appeal, squared so the big sellers dominate), and each takes their cut of their share.
static func get_merch_royalties(participants: Array[Wrestler], merch: int) -> int:
	var worked: Array[Wrestler] = []
	for w in participants:
		if not worked.has(w):
			worked.append(w)
	var total_weight: float = 0.0
	for w in worked:
		total_weight += _merch_weight(w)
	if total_weight <= 0.0:
		return 0
	var paid: float = 0.0
	for w in worked:
		if w.merch_cut > 0:
			paid += merch * (_merch_weight(w) / total_weight) * w.merch_cut / 100.0
	return int(round(paid))


## A wrestler's share of a show's merchandise sales: their appeal (Contracts.get_merch_appeal) squared, lifted by their storyline surge
## (phase 76 - Storylines.get_merch_surge).
static func _merch_weight(w: Wrestler) -> float:
	return pow(Contracts.get_merch_appeal(w), 2.0) * (1.0 + Storylines.get_merch_surge(w.wrestler_name))


## (Phase 76) How much a card's merchandise surges from hot storylines: each worker's surge (Storylines.get_merch_surge, +20% at Hot up to
## +50% at Red Hot) weighted by how much of the merchandise they sell. 0 = no hot storyline on the card.
static func get_merch_surge(participants: Array[Wrestler]) -> float:
	var total_weight: float = 0.0
	var surged: float = 0.0
	var seen: Array[Wrestler] = []
	for w in participants:
		if seen.has(w):
			continue
		seen.append(w)
		var weight: float = pow(Contracts.get_merch_appeal(w), 2.0)
		total_weight += weight
		surged += weight * Storylines.get_merch_surge(w.wrestler_name)
	return surged / total_weight if total_weight > 0.0 else 0.0


## A show was cancelled: the venue keeps half its fee, and some of the
## production costs are already spent.
static func record_cancellation(show_type: String, show_name: String = "") -> void:
	var tier: Dictionary = _promotion_tier()
	var mods: Dictionary = SHOW_TYPES.get(show_type, SHOW_TYPES["TV Show"])
	var venue: float = get_capacity(show_type) * float(tier["venue_per_seat"])
	var production: float = int(tier["production"]) * float(mods["cost"])
	var name_text: String = show_name if show_name != "" else "a %s" % show_type
	_spend("Penalties", int(round(venue * 0.5 + production * 0.3)), "Cancellation costs - %s" % name_text)


## Books income from outside this class (e.g. a fine paid by a wrestler).
static func record_income(category: String, amount: int, description: String) -> void:
	if GameState.finances != null:
		_earn(category, amount, description)


## Books an expense from outside this class (e.g. staff salaries).
static func record_expense(category: String, amount: int, description: String) -> void:
	if GameState.finances != null:
		_spend(category, amount, description)


## Every Monday: the whole roster's retainers.
static func weekly_update() -> void:
	if GameState.finances == null:
		return
	_spend("Wages", get_weekly_payroll(), "Weekly retainers for the roster")
	# (Phase 77) A snapshot of the balance for the Home screen's cash graph.
	var state: FinanceState = GameState.finances
	state.weekly_balances.append({"day": GameState.get_total_days_elapsed(), "balance": state.balance})
	while state.weekly_balances.size() > BALANCE_WEEKS_KEPT:
		state.weekly_balances.pop_front()


## The 1st of every month: sponsors pay, overheads are due, the TV deal is
## checked, expiring deals renew or lapse, and the month is closed off.
static func monthly_update() -> void:
	var state: FinanceState = GameState.finances
	if state == null:
		return
	var tier: Dictionary = _promotion_tier()

	# --- Sponsors pay (and might leave) ---
	var sponsors_confidence: int = GameState.boardroom.confidence["sponsors"]
	var remaining_deals: Array[Dictionary] = []
	for deal in state.sponsor_deals:
		_earn("Sponsorship", int(deal["monthly_fee"]), "%s - monthly sponsorship" % deal["name"])
		deal["months_remaining"] = int(deal["months_remaining"]) - 1
		# (Phase 87) An activation sponsor that hasn't seen its named show in a long while docks part of its signing bonus.
		_check_activation_lapse(deal)

		# A sponsor that has lost faith may walk away early.
		if sponsors_confidence < 25 and randf() < 0.25:
			_notice("%s has pulled out of its sponsorship deal." % deal["name"], false)
			continue
		if int(deal["months_remaining"]) <= 0:
			if sponsors_confidence >= 45:
				var factor: float = clampf(0.85 + sponsors_confidence / 100.0 * 0.3, 0.85, 1.15)
				deal["monthly_fee"] = int(round(int(deal["monthly_fee"]) * factor))
				deal["months_remaining"] = 12
				_notice("%s renewed its sponsorship for 12 months." % deal["name"], true)
			else:
				_notice("%s did not renew its sponsorship." % deal["name"], false)
				continue
		remaining_deals.append(deal)
	state.sponsor_deals = remaining_deals

	# --- Overheads ---
	_spend("Overheads", get_monthly_overheads(), "Monthly overheads")
	# --- (Phase 106) The budget levers (and the board's look at the wage bill) ---
	Budgets.charge_month()
	# --- Production upkeep (see Production) ---
	if Production.get_monthly_upkeep() > 0:
		_spend("Production", Production.get_monthly_upkeep(), "Production upkeep (lighting, pyro, video, music)")
	Production.monthly_update()

	# --- TV deals: expiry (missed episodes are handled daily - see check_tv_deliveries) ---
	var remaining_tv: Array[Dictionary] = []
	for deal in state.tv_deals:
		deal["months_remaining"] = int(deal["months_remaining"]) - 1
		if int(deal["months_remaining"]) <= 0:
			var tv_confidence: int = GameState.boardroom.confidence["tv"]
			if tv_confidence >= 45:
				var tv_factor: float = clampf(0.8 + tv_confidence / 100.0 * 0.5, 0.8, 1.3)
				# (Phase 76) ...at the rate for its time slot (phase 90: and its length).
				deal["fee_per_episode"] = int(round(int(tier["tv_fee"]) * tv_factor * float(get_slot_info(deal)["fee"]) * get_length_fee_factor(get_deal_runtime(deal))))
				deal["months_remaining"] = 12
				_notice("%s renewed %s for 12 months." % [deal["network"], deal["show_name"]], true)
			else:
				_notice("%s did not renew %s - it is off the air." % [deal["network"], deal["show_name"]], false)
				Shows.on_deal_ended(deal["id"])
				continue
		remaining_tv.append(deal)
	state.tv_deals = remaining_tv

	# --- (Phase 75) Facility upkeep: the training facility and the academy ---
	_spend("Facilities", Boardroom.get_facility_upkeep(), "Facility upkeep (training facility level %d, academy level %d)" % [Boardroom.get_training_facility_level(), Boardroom.get_academy_facility_level()])

	# --- (Phase 108) Your own arena and streaming service ---
	Investments.monthly_update()

	# --- (Phase 105) Loan repayments and overdraft interest (the interest lowers the taxable profit) ---
	Debt.charge_month()

	# --- Tax on the month's profit (none in a month that lost money) ---
	var month_net: int = _sum_values(state.month_income) - _sum_values(state.month_expenses)
	if month_net > 0:
		_spend("Tax", int(round(month_net * PROFIT_TAX_RATE)), "Tax on last month's profit")

	# --- Close the month ---
	_close_month()

	if state.balance < 0:
		_notice("The promotion is in the red - cash is below zero.", false)
	# (Phase 105) Months in the red: late wages, the board's ultimatum, administration.
	Debt.check_red()


# --- Deals ---------------------------------------------------------------------------

## Three TV deals on offer, each a weekly slot on a different night. Better-regarded promotions
## get better terms. (None when every TV slot is taken - and an Independent promotion has none.)
static func generate_tv_offers() -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	if not has_free_tv_slot():
		return offers
	var tier: Dictionary = _promotion_tier()
	var networks: Array[String] = get_networks().duplicate()
	while networks.size() < 3:
		networks.append_array(TV_NETWORKS)
	networks.shuffle()
	var taken_days: Array[int] = _get_taken_weekdays()
	# (Phase 116) A night a network has just freed up by dropping a rival's show comes first.
	var today: int = GameState.get_total_days_elapsed()
	GameState.finances.slot_offers = GameState.finances.slot_offers.filter(func(s: Dictionary) -> bool: return int(s["expires_day"]) > today)
	for slot_offer in GameState.finances.slot_offers:
		if offers.size() >= 1 or taken_days.has(int(slot_offer["weekday"])):
			continue
		var freed: Dictionary = _make_tv_deal(tier, _confidence_factor("tv") * SLOT_OFFER_FACTOR, 12, taken_days, int(slot_offer["weekday"]))
		freed["network"] = String(slot_offer["network"])
		freed["content"] = get_network_content(freed["network"])
		freed["vacated_from"] = String(slot_offer["from"])
		taken_days.append(int(freed["weekday"]))
		offers.append(freed)
	for i in range(3 - offers.size()):
		var offer: Dictionary = _make_tv_deal(tier, _confidence_factor("tv") * randf_range(0.85, 1.15), [6, 12, 24][i], taken_days)
		offer["network"] = networks[i]
		offer["content"] = get_network_content(offer["network"])
		taken_days.append(int(offer["weekday"]))
		offers.append(offer)
	return offers


## (Phase 116) A network's content standard (see CONTENT_STANDARDS) - fixed by its name; a promotion's own streaming is Edgy.
static func get_network_content(network: String) -> String:
	if network == Rivals.STREAMING:
		return "Edgy"
	return CONTENT_STANDARDS[absi(network.hash()) % CONTENT_STANDARDS.size()]


static func get_deal_content(deal: Dictionary) -> String:
	return String(deal.get("content", get_network_content(String(deal.get("network", "")))))


static func is_live_only(deal: Dictionary) -> bool:
	return bool(deal.get("live_only", false))


## (Phase 116, from record_show) What the network makes of the episode's content: {"bonus": extra fee, "fine": fine}.
static func _apply_network_content(show: Show, deal: Dictionary) -> Dictionary:
	var fee: int = int(deal["fee_per_episode"])
	match get_deal_content(deal):
		"Family":
			var breaches: int = count_clean_content_breaches(show)
			if breaches > 0:
				var fine: int = int(round(fee * FAMILY_FINE * breaches))
				_spend("Penalties", fine, "%s - %s fined you for content unsuitable for a family network" % [show.show_name, deal["network"]])
				_notice("%s fined you %s for the content of %s." % [deal["network"], UITheme.money(fine), show.show_name], false)
				Boardroom.record_hit("tv", mini(2 * breaches, 6), "%s objected to the content of %s." % [deal["network"], show.show_name])
				return {"bonus": 0, "fine": fine}
		"Edgy":
			var hardcore: int = 0
			for m in show.matches:
				if MatchTypes.HARDCORE_BOUNDARY_STIPS.has(String(m.get("stipulation", ""))):
					hardcore += 1
			if hardcore > 0:
				var bonus: int = int(round(fee * minf(EDGY_BONUS * hardcore, EDGY_BONUS_MAX)))
				_earn("TV Rights", bonus, "%s - %s's bonus for the hardcore action" % [show.show_name, deal["network"]])
				return {"bonus": bonus, "fine": 0}
	return {"bonus": 0, "fine": 0}


## (Phase 116) Why the deal's next episode can't be pre-empted ("" if it can).
static func check_preempt(deal: Dictionary) -> String:
	var today: int = GameState.get_total_days_elapsed()
	var last: int = int(deal.get("last_preempt_day", -100000))
	if today - last < PREEMPT_COOLDOWN_DAYS:
		return "%s won't give up another night so soon (in %s)." % [deal["network"], UITheme.plural(PREEMPT_COOLDOWN_DAYS - (today - last), "day")]
	if _next_episode(deal) == null:
		return "There's no upcoming episode to pre-empt."
	return ""


static func _next_episode(deal: Dictionary) -> Show:
	for show in GameState.events:
		if show.tv_deal_id == String(deal["id"]) and not show.is_completed and not show.is_cancelled and show.scheduled_total_days == int(deal["next_due_day"]):
			return show
	return null


## (Phase 116) Skips the next episode with the network's blessing (see the notes on CONTENT_STANDARDS). Returns "" or why not.
static func preempt_next_episode(deal: Dictionary) -> String:
	var problem: String = check_preempt(deal)
	if problem != "":
		return problem
	var show: Show = _next_episode(deal)
	show.is_cancelled = true
	deal["delivered_due"] = int(deal["next_due_day"])
	deal["last_preempt_day"] = GameState.get_total_days_elapsed()
	Boardroom.record_hit("tv", 1, "%s gave up a night of %s." % [deal["network"], deal["show_name"]])
	_notice("%s agreed to pre-empt %s on %s." % [deal["network"], show.show_name, GameState.get_date_from_total_days(show.scheduled_total_days)], true)
	return ""


## (Phase 116, from Rivals.review_tv) A network has dropped a rival's show: its night is offered to you (see the notes above).
static func offer_dropped_slot(network: String, weekday: int, rival_name: String) -> void:
	if GameState.finances == null or network == Rivals.STREAMING or get_tv_slots() <= 0:
		return
	for existing in GameState.finances.slot_offers:
		if String(existing["network"]) == network and int(existing["weekday"]) == weekday:
			return
	GameState.finances.slot_offers.append({"network": network, "weekday": weekday, "from": rival_name, "expires_day": GameState.get_total_days_elapsed() + SLOT_OFFER_DAYS})
	Inbox.post("Shows", "%s has a %s slot free" % [network, GameState.WEEKDAY_NAMES[weekday]],
		"%s has dropped %s's show and has its %s night to fill. %s - it will be at the top of your TV offers for the next %d days." % [
			network, rival_name, GameState.WEEKDAY_NAMES[weekday], "Find a TV Deal on the Finances screen to bid for it" if has_free_tv_slot() else "Free up a TV slot and bid for it", SLOT_OFFER_DAYS],
		"res://ui/screens/finances_screen.tscn", "slot:%s:%d" % [network, weekday])


static func has_free_tv_slot() -> bool:
	return GameState.finances.tv_deals.size() < get_tv_slots()


## Three sponsors interested in signing. Better-regarded promotions get better terms.
static func generate_sponsor_offers() -> Array[Dictionary]:
	var tier: Dictionary = _promotion_tier()
	var offers: Array[Dictionary] = []
	var used_names: Array[String] = []
	for deal in GameState.finances.sponsor_deals:
		used_names.append(deal["name"])
	for i in range(3):
		# A marketing manager talks sponsors into better terms.
		var factor: float = _confidence_factor("sponsors") * Staff.get_sponsor_offer_multiplier() * randf_range(0.85, 1.15)
		offers.append(_make_sponsor_deal(tier, factor, [6, 12, 24][i], used_names))
	return offers


## Signs a TV deal, if there is a free slot and the night isn't already a deal's. The deal's
## weekly show goes on the calendar straight away.
## (Phase 78) `custom_name`: the player's name for the new weekly show (check_show_name) - its series and every episode carry it instead of
## the generated one.
static func sign_tv_deal(offer: Dictionary, custom_name: String = "") -> bool:
	var state: FinanceState = GameState.finances
	if not has_free_tv_slot() or _get_taken_weekdays().has(int(offer["weekday"])):
		return false
	custom_name = custom_name.strip_edges()
	if custom_name != "" and check_show_name(custom_name) != "":
		return false
	var deal: Dictionary = offer.duplicate()
	if custom_name != "":
		deal["show_name"] = custom_name
	# (Phase 116) A freed-up night is taken.
	state.slot_offers = state.slot_offers.filter(func(s: Dictionary) -> bool: return not (String(s["network"]) == String(deal["network"]) and int(s["weekday"]) == int(deal["weekday"])))
	if not deal.has("content"):
		deal["content"] = get_network_content(String(deal["network"]))
	deal["id"] = "tv%d" % state.next_deal_id
	state.next_deal_id += 1
	deal["next_due_day"] = GameState.get_next_weekday_total_days(int(deal["weekday"]))
	deal["delivered_due"] = -1
	state.tv_deals.append(deal)
	_notice("Signed a TV deal with %s: %s, %s." % [deal["network"], deal["show_name"], get_deal_day_text(deal)], true)
	Shows.start_series_for_deals()
	return true


# --- TV slots, delivery, taped episodes and negotiation (phase 76) ---------------------------------------------------------

## A deal's time slot (a deal from before phase 76 counts as Midday).
static func get_slot(deal: Dictionary) -> String:
	var slot: String = String(deal.get("slot", SLOT_MIDDAY))
	return slot if TV_SLOTS.has(slot) else SLOT_MIDDAY


static func get_slot_info(deal: Dictionary) -> Dictionary:
	return TV_SLOTS[get_slot(deal)]


## The slot a show airs in ("" for anything but a TV Show under a deal).
static func get_show_slot(show: Show) -> String:
	if show == null or show.show_type != "TV Show" or show.tv_deal_id == "":
		return ""
	var deal: Dictionary = get_tv_deal(show.tv_deal_id)
	return "" if deal.is_empty() else get_slot(deal)


## The TV-rating multiplier (TV_SLOTS "ratings") and the network's extra expectation (TV_SLOTS "par") for a show: 1.0 / 0.0 off TV.
static func get_slot_rating_multiplier(show: Show) -> float:
	var slot: String = get_show_slot(show)
	return float(TV_SLOTS[slot]["ratings"]) if slot != "" else 1.0


## (2026-10-11) What the slot does to the episode's production cost (TV_SLOTS "cost"): 1.0 off TV.
static func get_slot_cost_multiplier(show: Show) -> float:
	var slot: String = get_show_slot(show)
	return float(TV_SLOTS[slot].get("cost", 1.0)) if slot != "" else 1.0


static func get_slot_par(show: Show) -> float:
	var slot: String = get_show_slot(show)
	return float(TV_SLOTS[slot]["par"]) if slot != "" else 0.0


## A slot for a new offer on this weekday (SLOT_ODDS).
static func pick_slot(weekday: int) -> String:
	var odds: Array = SLOT_ODDS.get(weekday, [0.33, 0.34, 0.33])
	var roll: float = randf()
	for i in range(SLOT_NAMES.size()):
		roll -= float(odds[i])
		if roll <= 0.0:
			return SLOT_NAMES[i]
	return SLOT_MIDDAY


## One episode delivered to its network: the fee (docked for production that falls short of the network's standard - see Production; lifted
## by the slot's advertising - TV_SLOTS "ad"), and the deal's delivery record. Returns {"tv": paid, "docked": docked}. From record_show, or -
## for a pre-taped episode - air_taped_episode on its broadcast date.
static func _deliver_episode(show: Show, deal: Dictionary) -> Dictionary:
	var tv_income: int = int(round(int(deal["fee_per_episode"]) * float(get_slot_info(deal)["ad"])))
	var tv_docked: int = 0
	var shortfall: int = Production.get_shortfall(deal)
	if shortfall > 0:
		tv_docked = int(round(tv_income * (1.0 - Production.get_tv_factor(deal))))
		tv_income -= tv_docked
		Boardroom.record_hit("tv", mini(shortfall * 2, 8), "%s thought %s looked cheap." % [deal["network"], show.show_name])
	deal["delivered"] = int(deal.get("delivered", 0)) + 1
	# Delivered on (or before) the night the network was expecting it.
	if GameState.get_total_days_elapsed() <= int(deal["next_due_day"]):
		deal["delivered_due"] = int(deal["next_due_day"])
	return {"tv": tv_income, "docked": tv_docked}


## (Phase 76) A pre-taped episode's broadcast date has come: the network pays for it now (TV Rights) and the show's finance report is
## brought up to date. Returns the fee paid (0 if its deal has gone).
static func air_taped_episode(show: Show) -> int:
	var deal: Dictionary = get_tv_deal(show.tv_deal_id)
	if deal.is_empty():
		return 0
	var delivered: Dictionary = _deliver_episode(show, deal)
	var paid: int = int(delivered["tv"])
	_earn("TV Rights", paid, "%s - TV fee (%s, aired from tape)" % [show.show_name, deal.get("network", "")])
	var report: Dictionary = show.finance_report
	if not report.is_empty():
		report["tv"] = paid
		report["tv_docked"] = int(delivered["docked"])
		report["tv_pending"] = false
		report["income"] = int(report.get("income", 0)) + paid
		report["profit"] = int(report.get("profit", 0)) + paid
	return paid


## The network's fair fee per episode for these terms ({"slot", "months", "production"}), from `offer` (its opening terms).
static func get_fair_fee(offer: Dictionary, terms: Dictionary) -> int:
	var base: float = float(offer.get("base_fee", int(offer["fee_per_episode"]) / float(get_slot_info(offer)["fee"])))
	var slot: String = String(terms.get("slot", get_slot(offer)))
	var fee: float = base * float(TV_SLOTS.get(slot, TV_SLOTS[SLOT_MIDDAY])["fee"])
	fee *= float(TERM_FEE.get(int(terms.get("months", 12)), 1.0))
	fee *= 1.0 + (int(terms.get("production", Production.get_required(offer))) - Production.get_required(offer)) * FEE_PER_PRODUCTION
	# (Phase 90) ...and by the length of the slot.
	fee *= get_length_fee_factor(int(terms.get("runtime", get_deal_runtime(offer))))
	return maxi(int(round(fee)), 0)


## (Phase 90) The lengths a network will give this promotion: {"min", "max", "standard"} (TV_LENGTH_RANGE by tier).
static func get_tv_length_range() -> Dictionary:
	var tier: String = GameState.promotion.tier if GameState.promotion != null else "Independent"
	return TV_LENGTH_RANGE.get(tier, TV_LENGTH_RANGE["Independent"])


## TV_LENGTHS a network will give this promotion.
static func get_tv_length_options() -> Array[int]:
	var bounds: Dictionary = get_tv_length_range()
	var options: Array[int] = []
	for minutes in TV_LENGTHS:
		if minutes >= int(bounds["min"]) and minutes <= int(bounds["max"]):
			options.append(minutes)
	return options


## A deal's (or offer's) slot length in minutes: 0 for a deal from before phase 90 (it keeps the usual range).
static func get_deal_runtime(deal: Dictionary) -> int:
	return int(deal.get("runtime", 0))


## How a slot's length re-rates the fee (1.0 at the standard length; a pre-phase-90 deal's 0 counts as standard).
static func get_length_fee_factor(minutes: int) -> float:
	var standard: float = float(get_tv_length_range()["standard"])
	if minutes <= 0 or standard <= 0.0:
		return 1.0
	return pow(float(minutes) / standard, TV_LENGTH_FEE_EXP)


## Why the network won't even consider these terms ("" if it will): a prime-time slot it didn't offer needs its confidence.
static func check_tv_terms(offer: Dictionary, terms: Dictionary) -> String:
	var slot: String = String(terms.get("slot", get_slot(offer)))
	if slot == SLOT_PRIME and get_slot(offer) != SLOT_PRIME and int(GameState.boardroom.confidence["tv"]) < PRIME_MIN_CONFIDENCE:
		return "%s won't give you prime time yet - its confidence in you isn't high enough." % offer["network"]
	if not TERM_OPTIONS.has(int(terms.get("months", 12))):
		return "Pick a deal length of 6, 12 or 24 months."
	# (Phase 90) A length the network gives a promotion this size (or the length the deal already has).
	var runtime: int = int(terms.get("runtime", get_deal_runtime(offer)))
	if runtime != get_deal_runtime(offer) and not get_tv_length_options().has(runtime):
		var bounds: Dictionary = get_tv_length_range()
		return "%s won't give a promotion your size a %d-minute show - it offers %d to %d minutes." % [offer.get("network", "The network"), runtime, int(bounds["min"]), int(bounds["max"])]
	return ""


## The chance the network says yes to `terms` (with its "fee"): certain at or under its fair fee, ASK_PENALTY less per 1% over it.
static func get_tv_terms_chance(offer: Dictionary, terms: Dictionary) -> float:
	if check_tv_terms(offer, terms) != "":
		return 0.0
	var fair: float = float(get_fair_fee(offer, terms))
	if fair <= 0.0:
		return 0.0
	var over: float = float(int(terms["fee"])) / fair - 1.0
	# (Phase 79) A booker with a name in the business is listened to: the penalty for asking over the fair fee shrinks with standing.
	return 1.0 if over <= 0.0 else clampf(1.0 - over * ASK_PENALTY * Career.get_tv_ask_penalty_multiplier(), 0.0, 1.0)


## (Phase 76) Puts `terms` ({"fee", "months", "production", "slot"}) to the network behind `offer` (an offer from generate_tv_offers; its
## "rounds" counts the answers so far). Returns {"result": "accepted" | "countered" | "refused" | "walked", "text", "terms" (a counter's, or
## the accepted ones)}. Accepted terms are signed at once (sign_tv_deal); a counter is the network's fair fee for what you asked; after
## NEGOTIATION_ROUNDS answers it walks away.
static func negotiate_tv_deal(offer: Dictionary, terms: Dictionary) -> Dictionary:
	var network: String = String(offer["network"])
	if int(offer.get("rounds", 0)) >= NEGOTIATION_ROUNDS:
		return {"result": "walked", "text": "%s has walked away from the table." % network, "terms": {}}
	var problem: String = check_tv_terms(offer, terms)
	if problem == "" and String(terms.get("name", "")).strip_edges() != "":
		problem = check_show_name(String(terms["name"]))
	if problem != "":
		return {"result": "refused", "text": problem, "terms": {}}
	offer["rounds"] = int(offer.get("rounds", 0)) + 1
	if randf() < get_tv_terms_chance(offer, terms):
		var final: Dictionary = offer.duplicate()
		final["fee_per_episode"] = int(terms["fee"])
		final["months_remaining"] = int(terms["months"])
		final["required_production"] = int(terms["production"])
		final["slot"] = String(terms["slot"])
		# (Phase 90) The show's length.
		final["runtime"] = int(terms.get("runtime", get_deal_runtime(offer)))
		final.erase("rounds")
		# (Phase 78) The show's name, if the player gave it one.
		var custom_name: String = String(terms.get("name", ""))
		if not sign_tv_deal(final, custom_name):
			return {"result": "refused", "text": "You no longer have a free TV slot for that night (or the show's name is taken).", "terms": {}}
		return {"result": "accepted", "text": "%s agreed: %s an episode, %s, %s." % [network, UITheme.money(int(terms["fee"])), UITheme.plural(int(terms["months"]), "month"), terms["slot"]], "terms": terms}
	if int(offer["rounds"]) >= NEGOTIATION_ROUNDS:
		return {"result": "walked", "text": "%s has heard enough and walked away." % network, "terms": {}}
	var counter: Dictionary = terms.duplicate()
	counter["fee"] = get_fair_fee(offer, terms)
	return {"result": "countered", "text": "%s won't pay that. Its counter: %s an episode on the same terms (%s left)." % [network, UITheme.money(int(counter["fee"])), UITheme.plural(NEGOTIATION_ROUNDS - int(offer["rounds"]), "round")], "terms": counter}


## (Phase 90) A signed deal's current terms, in the form renegotiation uses: {"weekday", "slot", "runtime", "fee"} (plus the months and
## production the fair fee is rated on, which renegotiation leaves alone).
static func get_deal_terms(deal: Dictionary) -> Dictionary:
	return {
		"weekday": int(deal["weekday"]), "slot": get_slot(deal), "runtime": get_deal_runtime(deal), "fee": int(deal["fee_per_episode"]),
		"months": 12, "production": Production.get_required(deal),
	}


## "" if `terms` can be put to the deal's network now, or why not: it isn't cooling off after the last talks, something has changed, the
## night is free (no other deal's, and the series can move there - Shows.check_series_night), and the slot and length are ones it would give
## (check_tv_terms).
static func check_renegotiation(deal: Dictionary, terms: Dictionary) -> String:
	var today: int = GameState.get_total_days_elapsed()
	if today < int(deal.get("renegotiate_after", 0)):
		return "%s won't reopen the deal until %s." % [deal["network"], GameState.get_date_from_total_days(int(deal["renegotiate_after"]))]
	var current: Dictionary = get_deal_terms(deal)
	var changed: bool = String(terms["slot"]) != String(current["slot"])
	for key in ["weekday", "runtime", "fee"]:
		if int(terms[key]) != int(current[key]):
			changed = true
	if not changed:
		return "Change something to put to %s." % deal["network"]
	var weekday: int = int(terms["weekday"])
	if weekday != int(current["weekday"]):
		for other in GameState.finances.tv_deals:
			if other != deal and int(other["weekday"]) == weekday:
				return "%s already airs on %ss." % [other["show_name"], GameState.WEEKDAY_NAMES[weekday]]
		var series: ShowSeries = Shows.get_series_for_deal(String(deal["id"]))
		if series != null:
			var problem: String = Shows.check_series_night(series, weekday)
			if problem != "":
				return problem
	var rated: Dictionary = terms.duplicate()
	rated["months"] = 12
	rated["production"] = Production.get_required(deal)
	return check_tv_terms(deal, rated)


## The network's fair fee for a signed deal on `terms` (its base rate re-rated for the slot and length - see get_fair_fee).
static func get_renegotiation_fair_fee(deal: Dictionary, terms: Dictionary) -> int:
	var rated: Dictionary = terms.duplicate()
	rated["months"] = 12
	rated["production"] = Production.get_required(deal)
	return get_fair_fee(deal, rated)


## The chance the network agrees to `terms`: certain at or under its fair fee, less the more you ask over it (get_tv_terms_chance's rule).
static func get_renegotiation_chance(deal: Dictionary, terms: Dictionary) -> float:
	if check_renegotiation(deal, terms) != "":
		return 0.0
	var rated: Dictionary = terms.duplicate()
	rated["months"] = 12
	rated["production"] = Production.get_required(deal)
	return get_tv_terms_chance(deal, rated)


## (Phase 90) Puts `terms` ({"weekday", "slot", "runtime", "fee"}) to a signed deal's network. Returns {"result": "accepted" | "countered" |
## "refused" | "walked", "text", "terms"} like negotiate_tv_deal. Agreed terms apply at once: the deal's night (its next episode is due on
## the series' first new night), slot, length and fee, and the weekly series moves and takes the new length (Shows.move_series_night /
## set_series_runtime). Agreement or a walk-out closes the talks for RENEGOTIATE_COOLDOWN_DAYS.
static func renegotiate_tv_deal(deal: Dictionary, terms: Dictionary) -> Dictionary:
	var network: String = String(deal["network"])
	var problem: String = check_renegotiation(deal, terms)
	if problem != "":
		return {"result": "refused", "text": problem, "terms": {}}
	var today: int = GameState.get_total_days_elapsed()
	deal["renegotiation_rounds"] = int(deal.get("renegotiation_rounds", 0)) + 1
	if randf() < get_renegotiation_chance(deal, terms):
		var series: ShowSeries = Shows.get_series_for_deal(String(deal["id"]))
		var weekday: int = int(terms["weekday"])
		if weekday != int(deal["weekday"]):
			var first_new: int = GameState.get_next_weekday_total_days(weekday)
			if series != null:
				var dates: Array[int] = Shows.get_moved_dates(series, weekday)
				if not dates.is_empty():
					first_new = dates[0]
				Shows.move_series_night(series, weekday)
			deal["weekday"] = weekday
			deal["next_due_day"] = maxi(first_new, today + 1)
			Boardroom.record_hit("tv", RENEGOTIATE_NIGHT_HIT, "%s had to move %s to a new night." % [network, deal["show_name"]])
		deal["slot"] = String(terms["slot"])
		deal["runtime"] = int(terms["runtime"])
		deal["fee_per_episode"] = int(terms["fee"])
		if series != null:
			Shows.set_series_runtime(series, int(terms["runtime"]), true)
		deal["renegotiation_rounds"] = 0
		deal["renegotiate_after"] = today + RENEGOTIATE_COOLDOWN_DAYS
		_notice("%s agreed new terms for %s: %ss, %s, %d minutes, %s an episode." % [network, deal["show_name"], GameState.WEEKDAY_NAMES[int(deal["weekday"])], deal["slot"], int(deal["runtime"]), UITheme.money(int(deal["fee_per_episode"]))], true)
		return {"result": "accepted", "text": "%s agreed: %ss, %s, %d minutes, %s an episode." % [network, GameState.WEEKDAY_NAMES[weekday], terms["slot"], int(terms["runtime"]), UITheme.money(int(terms["fee"]))], "terms": terms}
	if int(deal["renegotiation_rounds"]) >= NEGOTIATION_ROUNDS:
		deal["renegotiation_rounds"] = 0
		deal["renegotiate_after"] = today + RENEGOTIATE_COOLDOWN_DAYS
		return {"result": "walked", "text": "%s has heard enough - the deal stays as it is, and it won't talk again for %s." % [network, UITheme.plural(RENEGOTIATE_COOLDOWN_DAYS, "day")], "terms": {}}
	var counter: Dictionary = terms.duplicate()
	counter["fee"] = get_renegotiation_fair_fee(deal, terms)
	return {"result": "countered", "text": "%s won't pay that. Its counter: %s an episode on those terms (%s left)." % [network, UITheme.money(int(counter["fee"])), UITheme.plural(NEGOTIATION_ROUNDS - int(deal["renegotiation_rounds"]), "round")], "terms": counter}


## (Phase 78) "" if a new weekly TV show can be called `show_name`, or why not: not blank, not too long, and not the name of another
## series, TV deal or show (episodes are found by name - see Inbox links).
const SHOW_NAME_MAX: int = 40


static func check_show_name(show_name: String) -> String:
	var clean_name: String = show_name.strip_edges()
	if clean_name == "":
		return "Give the show a name."
	if clean_name.length() > SHOW_NAME_MAX:
		return "Keep the name to %d characters." % SHOW_NAME_MAX
	for series in GameState.show_series:
		if series.series_name.to_lower() == clean_name.to_lower():
			return "You already have a show called %s." % clean_name
	for deal in GameState.finances.tv_deals:
		if String(deal["show_name"]).to_lower() == clean_name.to_lower():
			return "You already have a show called %s." % clean_name
	for show in GameState.events:
		if show.show_name.to_lower() == clean_name.to_lower():
			return "You already have a show called %s." % clean_name
	return ""


## Every day: a network that was expecting an episode last night and didn't get one docks pay
## (and is annoyed if there was no episode on the calendar at all). Called by Shows.daily_update().
static func check_tv_deliveries() -> void:
	var state: FinanceState = GameState.finances
	if state == null:
		return
	var today: int = GameState.get_total_days_elapsed()
	for deal in state.tv_deals:
		while today > int(deal["next_due_day"]):
			var due: int = int(deal["next_due_day"])
			if int(deal.get("delivered_due", -1)) != due:
				deal["missed"] = int(deal.get("missed", 0)) + 1
				var deduction: int = int(round(int(deal["fee_per_episode"]) * MISSED_EPISODE_DOCK))
				_spend("Penalties", deduction, "%s docked pay - no %s on %s" % [deal["network"], deal["show_name"], GameState.get_date_from_total_days(due)])
				_notice("%s docked pay for a missed episode of %s." % [deal["network"], deal["show_name"]], false)
				# (A cancelled or lapsed episode already upset the network; a night with nothing scheduled hasn't.)
				var was_on_calendar: bool = false
				for show in GameState.events:
					if show.tv_deal_id == deal["id"] and show.scheduled_total_days == due:
						was_on_calendar = true
				if not was_on_calendar:
					Boardroom.record_hit("tv", 8, "%s had nothing to broadcast on %s." % [deal["network"], GameState.get_date_from_total_days(due)])
			deal["next_due_day"] = due + 7


## (Phase 62 - a boardroom crisis, see Boardroom's crises) The network renegotiates mid-deal: the fee per episode drops by `fraction`.
## Returns the docked amount per episode.
static func dock_tv_deal(deal: Dictionary, fraction: float) -> int:
	var docked: int = int(round(int(deal["fee_per_episode"]) * fraction))
	deal["fee_per_episode"] = int(deal["fee_per_episode"]) - docked
	_notice("%s forced a new deal on %s: %s less an episode." % [deal["network"], deal["show_name"], UITheme.money(docked)], false)
	return docked


## (Phase 62) The network pulls a show off the air mid-deal: the deal ends now and its series with it.
static func cancel_tv_deal(deal_id: String, reason: String) -> void:
	var state: FinanceState = GameState.finances
	var remaining: Array[Dictionary] = []
	for deal in state.tv_deals:
		if deal["id"] == deal_id:
			_notice("%s cancelled %s: %s" % [deal["network"], deal["show_name"], reason], false)
			Shows.on_deal_ended(deal_id)
			continue
		remaining.append(deal)
	state.tv_deals = remaining


## (Phase 62) A sponsor walks out on the spot, breaking its contract without paying anything to leave: the one with the most months left
## (the most you lose). Returns its name ("" if there are no sponsors).
static func break_sponsor_deal(reason: String) -> String:
	var state: FinanceState = GameState.finances
	if state.sponsor_deals.is_empty():
		return ""
	var worst: int = 0
	for i in range(state.sponsor_deals.size()):
		if int(state.sponsor_deals[i]["months_remaining"]) > int(state.sponsor_deals[worst]["months_remaining"]):
			worst = i
	var deal: Dictionary = state.sponsor_deals[worst]
	state.sponsor_deals.remove_at(worst)
	_notice("%s tore up its sponsorship (%s a month, %s left) and walked away without paying a penny: %s" % [deal["name"], UITheme.money(int(deal["monthly_fee"])), UITheme.plural(int(deal["months_remaining"]), "month"), reason], false)
	return String(deal["name"])


## Signs a sponsor, if there's a free slot. (Phase 87: an activation deal's signing bonus - "activation_bonus" - is paid now.)
static func sign_sponsor(offer: Dictionary) -> bool:
	var state: FinanceState = GameState.finances
	if state.sponsor_deals.size() >= get_sponsor_slots():
		return false
	var deal: Dictionary = offer.duplicate()
	deal.erase("rounds")
	state.sponsor_deals.append(deal)
	_notice("Signed %s as a sponsor." % offer["name"], true)
	if int(deal.get("activation_bonus", 0)) > 0:
		deal["last_activation_day"] = GameState.get_total_days_elapsed()
		_earn("Sponsorship", int(deal["activation_bonus"]), "%s - signing bonus for naming your %s shows" % [deal["name"], deal.get("activation", "")])
	return true


# --- Sponsor negotiation and clauses (phase 87) ------------------------------------------------------------------------------

## A sponsor's base monthly fee (before the length and clauses re-rate it). An offer from before phase 87 has none: its fee at 12 months.
static func get_sponsor_base_fee(offer: Dictionary) -> float:
	if offer.has("base_fee"):
		return float(offer["base_fee"])
	return float(int(offer["monthly_fee"])) / float(SPONSOR_TERM_FEE.get(int(offer.get("months_remaining", 12)), 1.0))


## The sponsor's fair monthly fee for `terms` ({"months", "clean"}).
static func get_sponsor_fair_fee(offer: Dictionary, terms: Dictionary) -> int:
	var fee: float = get_sponsor_base_fee(offer) * float(SPONSOR_TERM_FEE.get(int(terms.get("months", 12)), 1.0))
	if bool(terms.get("clean", false)):
		fee *= 1.0 + CLEAN_CONTENT_PREMIUM
	return maxi(int(round(fee)), 0)


## The one-off signing bonus for naming a show type ("" = no activation: 0).
static func get_activation_bonus(offer: Dictionary, activation: String) -> int:
	if not ACTIVATION_TYPES.has(activation):
		return 0
	return int(round(get_sponsor_base_fee(offer) * float(ACTIVATION_TYPES[activation]["bonus"])))


## What an activation sponsor pays for every show of its named type.
static func get_activation_show_fee(deal: Dictionary) -> int:
	var activation: String = String(deal.get("activation", ""))
	if not ACTIVATION_TYPES.has(activation):
		return 0
	return int(round(get_sponsor_base_fee(deal) * float(ACTIVATION_TYPES[activation]["per_show"])))


## Why the sponsor won't consider `terms` ("" if it will).
static func check_sponsor_terms(terms: Dictionary) -> String:
	if not SPONSOR_TERM_OPTIONS.has(int(terms.get("months", 12))):
		return "Pick a deal length of 3, 6, 12 or 24 months."
	var activation: String = String(terms.get("activation", ""))
	if activation != "" and not ACTIVATION_TYPES.has(activation):
		return "The sponsor can only name your Main Event or PPV shows."
	return ""


## The chance the sponsor says yes to `terms` (with its "fee"): certain at or under fair, nothing once the ask would insult it.
static func get_sponsor_terms_chance(offer: Dictionary, terms: Dictionary) -> float:
	if check_sponsor_terms(terms) != "":
		return 0.0
	var fair: float = float(get_sponsor_fair_fee(offer, terms))
	if fair <= 0.0:
		return 0.0
	var over: float = float(int(terms["fee"])) / fair - 1.0
	if over <= 0.0:
		return 1.0
	if over > SPONSOR_INSULT_OVER:
		return 0.0
	return clampf(1.0 - over * SPONSOR_ASK_PENALTY, 0.0, 1.0)


## (Phase 87) Puts `terms` ({"fee", "months", "clean", "activation"}) to the sponsor behind `offer` (from generate_sponsor_offers; its
## "rounds" counts the answers so far). Returns {"result": "accepted" | "countered" | "refused" | "walked", "text", "terms"} like
## negotiate_tv_deal: accepted terms are signed at once (sign_sponsor, which pays any activation bonus), a counter is its fair fee, an
## insulting ask (more than SPONSOR_INSULT_OVER over fair) or a fourth offer ends the talks.
static func negotiate_sponsor_deal(offer: Dictionary, terms: Dictionary) -> Dictionary:
	var sponsor: String = String(offer["name"])
	if int(offer.get("rounds", 0)) >= NEGOTIATION_ROUNDS or bool(offer.get("walked", false)):
		return {"result": "walked", "text": "%s has walked away from the table." % sponsor, "terms": {}}
	var problem: String = check_sponsor_terms(terms)
	if problem != "":
		return {"result": "refused", "text": problem, "terms": {}}
	if GameState.finances.sponsor_deals.size() >= get_sponsor_slots():
		return {"result": "refused", "text": "Every sponsor slot is already taken.", "terms": {}}
	offer["rounds"] = int(offer.get("rounds", 0)) + 1
	var fair: int = get_sponsor_fair_fee(offer, terms)
	if fair > 0 and float(int(terms["fee"])) / float(fair) - 1.0 > SPONSOR_INSULT_OVER:
		offer["walked"] = true
		return {"result": "walked", "text": "%s is insulted by that figure and has ended the talks." % sponsor, "terms": {}}
	if randf() < get_sponsor_terms_chance(offer, terms):
		var activation: String = String(terms.get("activation", ""))
		var final: Dictionary = {
			"name": sponsor, "base_fee": get_sponsor_base_fee(offer), "monthly_fee": int(terms["fee"]), "months_remaining": int(terms["months"]),
			"clean_content": bool(terms.get("clean", false)), "activation": activation, "activation_bonus": get_activation_bonus(offer, activation),
		}
		if not sign_sponsor(final):
			return {"result": "refused", "text": "Every sponsor slot is already taken.", "terms": {}}
		var extras: String = ""
		if final["clean_content"]:
			extras += ", clean content"
		if activation != "":
			extras += ", naming your %s shows (%s up front)" % [activation, UITheme.money(int(final["activation_bonus"]))]
		return {"result": "accepted", "text": "%s agreed: %s a month for %s%s." % [sponsor, UITheme.money(int(terms["fee"])), UITheme.plural(int(terms["months"]), "month"), extras], "terms": terms}
	if int(offer["rounds"]) >= NEGOTIATION_ROUNDS:
		return {"result": "walked", "text": "%s has heard enough and walked away." % sponsor, "terms": {}}
	var counter: Dictionary = terms.duplicate()
	counter["fee"] = fair
	return {"result": "countered", "text": "%s won't pay that. Its counter: %s a month on the same terms (%s left)." % [sponsor, UITheme.money(fair), UITheme.plural(NEGOTIATION_ROUNDS - int(offer["rounds"]), "round")], "terms": counter}


## (2026-10-11) Would a clean-content breach on `show` cost anything? Yes when it airs on a Family network (_apply_network_content's fine)
## or any sponsor has a clean content clause (_enforce_sponsor_clauses, on every show). What the delegated booker checks before adding a
## hardcore stipulation (Delegation._apply_spectacle).
static func requires_clean_content(show: Show) -> bool:
	if show != null and show.show_type == "TV Show" and show.tv_deal_id != "":
		var deal: Dictionary = get_tv_deal(show.tv_deal_id)
		if not deal.is_empty() and get_deal_content(deal) == "Family":
			return true
	for deal in GameState.finances.sponsor_deals:
		if bool(deal.get("clean_content", false)):
			return true
	return false


## The matches on a show that break a clean content clause: Bra & Panties and the hardcore-boundary stipulations.
static func count_clean_content_breaches(show: Show) -> int:
	var count: int = 0
	for m in show.matches:
		var stip: String = String(m.get("stipulation", ""))
		if stip == MatchTypes.BRA_AND_PANTIES or MatchTypes.HARDCORE_BOUNDARY_STIPS.has(stip):
			count += 1
	return count


## (Phase 87, from record_show) Pays each activation sponsor whose named show type this is, and fines each clean content sponsor for every
## breach on the card. Returns {"activation": paid, "penalties": fined}.
static func _enforce_sponsor_clauses(show: Show) -> Dictionary:
	var paid: int = 0
	var fined: int = 0
	var breaches: int = count_clean_content_breaches(show)
	for deal in GameState.finances.sponsor_deals:
		if String(deal.get("activation", "")) == show.show_type:
			var fee: int = get_activation_show_fee(deal)
			deal["last_activation_day"] = GameState.get_total_days_elapsed()
			_earn("Sponsorship", fee, "%s - %s presented by %s" % [show.show_name, show.show_type, deal["name"]])
			paid += fee
		if bool(deal.get("clean_content", false)) and breaches > 0:
			var fine: int = int(round(int(deal["monthly_fee"]) * CLEAN_BREACH_FINE * breaches))
			_spend("Penalties", fine, "%s - %s fined you for breaking its clean content clause" % [show.show_name, deal["name"]])
			_notice("%s fined you %s: %s broke its clean content clause (%s)." % [deal["name"], UITheme.money(fine), show.show_name, UITheme.plural(breaches, "match")], false)
			Boardroom.record_hit("sponsors", mini(3 * breaches, 9), "%s objected to the content of %s." % [deal["name"], show.show_name])
			fined += fine
	return {"activation": paid, "penalties": fined}


## (Phase 87, from monthly_update) An activation sponsor whose named show type hasn't run for ACTIVATION_GRACE_DAYS docks
## ACTIVATION_LAPSE_FINE of its signing bonus (and the clock starts again).
static func _check_activation_lapse(deal: Dictionary) -> void:
	if String(deal.get("activation", "")) == "" or int(deal.get("activation_bonus", 0)) <= 0:
		return
	var today: int = GameState.get_total_days_elapsed()
	if today - int(deal.get("last_activation_day", today)) < ACTIVATION_GRACE_DAYS:
		return
	var fine: int = int(round(int(deal["activation_bonus"]) * ACTIVATION_LAPSE_FINE))
	deal["last_activation_day"] = today
	_spend("Penalties", fine, "%s - no %s show to put its name on" % [deal["name"], deal["activation"]])
	_notice("%s docked %s: you haven't run a %s for it to present." % [deal["name"], UITheme.money(fine), deal["activation"]], false)


# --- Internals ---------------------------------------------------------------------

## How good a deal a stakeholder offers, from their confidence: 0.6 (very
## low) up to 1.4 (very high).
static func _confidence_factor(stakeholder_id: String) -> float:
	return 0.6 + float(GameState.boardroom.confidence[stakeholder_id]) / 100.0 * 0.8


## The weekdays already taken by one of your TV deals.
static func _get_taken_weekdays() -> Array[int]:
	var days: Array[int] = []
	for deal in GameState.finances.tv_deals:
		days.append(int(deal["weekday"]))
	return days


## A TV deal (or an offer of one; an id is added when it is signed). `taken_days` are weekdays
## it can't use, if a free one is left.
## (Phase 101) `weekday` >= 0 fixes the night (a database show's own); `promotion` is the one being set up (GameState.promotion otherwise).
static func _make_tv_deal(tier: Dictionary, factor: float, months: int, taken_days: Array[int], weekday: int = -1, promotion: Promotion = null) -> Dictionary:
	var days: Array[int] = []
	for day in TV_WEEKDAYS:
		if not taken_days.has(day):
			days.append(day)
	if days.is_empty():
		days = TV_WEEKDAYS.duplicate()
	if weekday < 0 or weekday > 6:
		weekday = days[randi() % days.size()]
	var slot: String = pick_slot(weekday)
	var networks: Array[String] = get_networks(promotion)
	return {
		"network": networks[randi() % networks.size()],
		"show_name": "%s Night %s" % [GameState.WEEKDAY_NAMES[weekday], TV_SHOW_NAMES[randi() % TV_SHOW_NAMES.size()]],
		"weekday": weekday,
		# (Phase 76) The slot it airs in: the fee is the network's base rate for the promotion re-rated for it (base_fee keeps the base,
		# for the negotiation).
		"slot": slot,
		"base_fee": int(round(int(tier["tv_fee"]) * factor)),
		"fee_per_episode": int(round(int(tier["tv_fee"]) * factor * float(TV_SLOTS[slot]["fee"]))),
		"months_remaining": months,
		# (Phase 90) The slot's length: what a network gives a promotion this size first.
		"runtime": get_tv_length_range()["standard"],
		"next_due_day": GameState.get_next_weekday_total_days(weekday),
		"delivered_due": -1,
		"delivered": 0,
		"missed": 0,
		# The production score the network expects (see Production).
		"required_production": Production.make_standard(GameState.promotion.tier if GameState.promotion != null else "Independent"),
		# (Phase 116) Whether it must go out live (see the notes on CONTENT_STANDARDS; "content" is set once the network is known).
		"live_only": randf() < LIVE_ONLY_CHANCE * (2.0 if slot == SLOT_PRIME else 1.0),
	}


static func _make_sponsor_deal(tier: Dictionary, factor: float, months: int, used_names: Array[String]) -> Dictionary:
	var name: String = SPONSOR_NAMES[randi() % SPONSOR_NAMES.size()]
	var attempts: int = 0
	while used_names.has(name) and attempts < 30:
		name = SPONSOR_NAMES[randi() % SPONSOR_NAMES.size()]
		attempts += 1
	used_names.append(name)
	# (Phase 87) base_fee keeps the sponsor's rate before the length re-rates it, for the negotiation.
	var base: float = int(tier["sponsor_fee"]) * factor
	return {"name": name, "base_fee": base, "monthly_fee": int(round(base * float(SPONSOR_TERM_FEE.get(months, 1.0)))), "months_remaining": months}


## (Phase 105) Money that moves without being income or spending - a loan arriving (positive) or being paid down (negative): the balance
## and the ledger change, the month's books (and so the profit and its tax) don't.
static func move_capital(amount: int, description: String) -> void:
	if amount == 0:
		return
	GameState.finances.balance += amount
	_ledger("Loans", description, amount)


## (Phase 105) A line in the deal news, from outside this class.
static func add_notice(text: String, good: bool) -> void:
	_notice(text, good)


static func _earn(category: String, amount: int, description: String) -> void:
	if amount <= 0:
		return
	var state: FinanceState = GameState.finances
	state.balance += amount
	state.month_income[category] = int(state.month_income.get(category, 0)) + amount
	_ledger(category, description, amount)


static func _spend(category: String, amount: int, description: String) -> void:
	if amount <= 0:
		return
	var state: FinanceState = GameState.finances
	state.balance -= amount
	state.month_expenses[category] = int(state.month_expenses.get(category, 0)) + amount
	_ledger(category, description, -amount)


static func _ledger(category: String, description: String, amount: int) -> void:
	var state: FinanceState = GameState.finances
	state.ledger.append({"date": _today_text(), "category": category, "description": description, "amount": amount})
	_trim(state.ledger, LEDGER_LENGTH)


static func _notice(text: String, good: bool) -> void:
	var state: FinanceState = GameState.finances
	state.notices.append({"date": _today_text(), "text": text, "good": good})
	_trim(state.notices, NOTICES_KEPT)


## Files the month that just ended into `months` and starts a fresh one.
static func _close_month() -> void:
	var state: FinanceState = GameState.finances
	var income_total: int = _sum_values(state.month_income)
	var expense_total: int = _sum_values(state.month_expenses)

	# The month that just ended is the one containing yesterday.
	var yesterday: PackedStringArray = GameState.get_date_from_total_days(GameState.get_total_days_elapsed() - 1).split(" ")
	var label: String = "%s %s" % [yesterday[1], yesterday[2]]

	state.months.append({
		"label": label,
		"income": state.month_income.duplicate(),
		"expenses": state.month_expenses.duplicate(),
		"income_total": income_total,
		"expense_total": expense_total,
		"net": income_total - expense_total,
	})
	_trim(state.months, MONTHS_KEPT)
	state.month_income = {}
	state.month_expenses = {}


static func _today_text() -> String:
	return GameState.get_date_from_total_days(GameState.get_total_days_elapsed())


static func _sum_values(values: Dictionary) -> int:
	var total: int = 0
	for key in values:
		total += int(values[key])
	return total


static func _trim(items: Array, limit: int) -> void:
	while items.size() > limit:
		items.pop_front()
