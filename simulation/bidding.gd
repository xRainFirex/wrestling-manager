extends RefCounted
class_name Bidding

## THE FIGHT FOR TALENT - pure logic, no UI. Rival promotions (see Rivals) bid for the same wrestlers you want. A bid is
## a Dictionary on the wrestler ({"rival", "salary" a show, "years", "expires_day"} in Wrestler.rival_offers). Two kinds:
##
## - BIDS ON FREE AGENTS (monthly_update): each month a rival with money and room may bid for the best free agent it can
##   afford. The bid stands for OFFER_DAYS. Sign them yourself first and the bid is gone; leave it and, when it expires, they
##   sign with the rival. While a bid stands the wrestler won't take less than it (Contracts.get_ask): you have to match
##   it - or hope that opinion of you and a promise buy a little discount.
## - POACHING YOUR WRESTLERS (weekly_update): a wrestler whose deal is nearly up (POACH_WINDOW_WEEKS), or who is
##   unhappy with you, gets courted by a rival. You are told, and the bid stands for POACH_DAYS. Renew them (negotiate a
##   new deal on their profile - the bid is the price to beat) and they stay, pleased that you fought for them; let the
##   deal run out and they leave for the rival (Contracts.expire calls leave_for_rival) instead of going to the pool.
## - YOUR BIDS FOR THEIR WRESTLERS (phase 53, lodge_offer): the fight goes both ways. A rival's wrestler whose deal there has
##   POACH_WINDOW_WEEKS or fewer to run, or who is unhappy (morale below POACH_UNHAPPY_MORALE), can be approached from the Rivals
##   screen's Talent War tab. They negotiate like a free agent (Contracts.evaluate_terms, with a premium for jumping ship -
##   get_poach_premium), and if they accept you pay a BUYOUT to the rival for the weeks left on their deal (get_buyout_fee) on top
##   of the usual signing fee, and they join your roster (poach).
## Rivals pay for their signings, so a broke rival can't bid.

const OFFER_DAYS: int = 28
const POACH_DAYS: int = 56
const POACH_WINDOW_WEEKS: int = 16
const POACH_CHANCE: float = 0.30
const POACH_CHANCE_UNHAPPY: float = 0.20
## A wrestler on a VERBAL deal can be courted at any time (not only near the end of a deal), and once a bid stands they may sign the rival's
## written deal at any time, with no notice and no severance - less likely the more loyal they are. EXCLUSIVE deals can't be bid for at all.
const VERBAL_POACH_CHANCE: float = 0.08
const VERBAL_WALK_CHANCE: float = 0.30
## A rival won't bid for anyone whose value (half ability, half popularity) is below its tier's floor.
const VALUE_FLOOR: Dictionary = {"Global": 50.0, "National": 42.0, "Regional": 32.0, "Independent": 20.0}
const MAX_OPEN_BIDS_PER_RIVAL: int = 2
## Bids on free agents are made with this chance per rival per month.
const FREE_AGENT_BID_CHANCE: float = 0.75
## Approaching a rival's wrestler (phase 53): unhappy means morale below this. What they ask on top of their worth to jump - less
## when they are unhappy where they are. The buyout is this share of their wage for every week left on their deal, at most MAX_BUYOUT_SHOWS wages.
const POACH_UNHAPPY_MORALE: int = 35
const POACH_PREMIUM: float = 1.15
const POACH_PREMIUM_UNHAPPY: float = 1.05
const BUYOUT_PER_WEEK: float = 0.25
const MAX_BUYOUT_SHOWS: int = 26


# --- Reading -------------------------------------------------------------------------------------

static func get_value(w: Wrestler) -> float:
	return w.get_overall_rating() * 0.5 + w.popularity * 0.5


## The bids on a wrestler that are still open (expired ones are dropped as a side effect).
static func get_offers(w: Wrestler) -> Array[Dictionary]:
	var today: int = GameState.get_total_days_elapsed()
	var open: Array[Dictionary] = []
	for offer in w.rival_offers:
		var rival: Rival = Rivals.find(offer["rival"])
		if int(offer["expires_day"]) > today and rival != null and not rival.folded:
			open.append(offer)
	return open


## The highest open bid, or an empty Dictionary.
static func get_best(w: Wrestler) -> Dictionary:
	var best: Dictionary = {}
	for offer in get_offers(w):
		if best.is_empty() or int(offer["salary"]) > int(best["salary"]):
			best = offer
	return best


static func has_offers(w: Wrestler) -> bool:
	return not w.rival_offers.is_empty() and not get_offers(w).is_empty()


## An exclusive deal keeps rivals away.
static func is_protected(w: Wrestler) -> bool:
	return w.contract_type == "Exclusive"


static func clear(w: Wrestler) -> void:
	w.rival_offers = []


## "Apex Pro Wrestling is offering $1,200 a show for 2 years (until 14 March 2026)."
static func describe(offer: Dictionary) -> String:
	return "%s is offering %s a show for %s (until %s)." % [offer["rival"], UITheme.money(int(offer["salary"])), UITheme.plural(int(offer["years"]), "year"), GameState.get_date_from_total_days(int(offer["expires_day"]))]


## Wrestlers on your roster who are being courted right now.
static func get_courted() -> Array[Wrestler]:
	var courted: Array[Wrestler] = []
	for w in GameState.roster:
		if has_offers(w):
			courted.append(w)
	return courted


## Free agents who have a bid on them.
static func get_bid_on_free_agents() -> Array[Wrestler]:
	var bid_on: Array[Wrestler] = []
	for w in GameState.free_agents:
		if has_offers(w):
			bid_on.append(w)
	return bid_on


# --- Making bids ---------------------------------------------------------------------------------

## A rival's bid for a wrestler: a bit over what they are worth (more from a bigger promotion), for one to three years.
static func _make_offer(rival: Rival, w: Wrestler, days: int) -> Dictionary:
	var rank_gap: int = int(Rivals.TIER_RANK[rival.tier]) - int(Rivals.TIER_RANK.get(GameState.promotion.tier, 1))
	var factor: float = clampf(1.0 + 0.05 * rank_gap, 0.9, 1.2) * randf_range(1.0, 1.22)
	var salary: int = maxi(int(round(Contracts.get_market_wage(w) * factor / 10.0) * 10.0), 50)
	return {"rival": rival.rival_name, "salary": salary, "years": randi_range(1, 3), "expires_day": GameState.get_total_days_elapsed() + days}


static func _open_bids_by(rival: Rival) -> int:
	var count: int = 0
	for group in [GameState.free_agents, GameState.roster]:
		for w in group:
			for offer in get_offers(w):
				if offer["rival"] == rival.rival_name:
					count += 1
	return count


static func _can_afford(rival: Rival, salary: int) -> bool:
	return rival.cash > salary * 10 and rival.cash > Rivals.get_monthly_base(rival)


static func _has_offer_from(w: Wrestler, rival: Rival) -> bool:
	for offer in get_offers(w):
		if offer["rival"] == rival.rival_name:
			return true
	return false


static func _is_notable(w: Wrestler) -> bool:
	return w.ever_yours or w.popularity >= 55


# --- Every month: free agents ---------------------------------------------------------------------

## Every 1st of the month: bids that have run out are settled (the wrestler signs with the best bidder), then the rivals
## make new bids on the best free agents they can afford.
static func monthly_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for w in GameState.free_agents.duplicate():
		if w.rival_offers.is_empty():
			continue
		var expired: bool = false
		var best: Dictionary = {}
		for offer in w.rival_offers:
			if int(offer["expires_day"]) <= today:
				expired = true
			if Rivals.find(offer["rival"]) != null and not Rivals.find(offer["rival"]).folded and (best.is_empty() or int(offer["salary"]) > int(best["salary"])):
				best = offer
		if expired and not best.is_empty():
			_sign_with_rival(w, best)
		elif expired:
			clear(w)

	for rival in Rivals.get_active():
		if randf() > FREE_AGENT_BID_CHANCE or _open_bids_by(rival) >= MAX_OPEN_BIDS_PER_RIVAL:
			continue
		if Rivals.get_roster(rival).size() >= Rivals.get_target_size(rival) + 3:
			continue
		var target: Wrestler = _pick_free_agent(rival)
		if target == null:
			continue
		var offer: Dictionary = _make_offer(rival, target, OFFER_DAYS)
		if not _can_afford(rival, int(offer["salary"])):
			continue
		target.rival_offers.append(offer)
		Rivals.add_log(rival, "Bid for %s." % target.wrestler_name)
		if _is_notable(target):
			Inbox.post("Talent", "%s has a rival bid" % target.wrestler_name,
				"%s has bid %s a show for %s. They are a free agent: sign them first, or they will go to %s when the bid runs out on %s." % [
					offer["rival"], UITheme.money(int(offer["salary"])), target.wrestler_name, offer["rival"], GameState.get_date_from_total_days(int(offer["expires_day"]))],
				"res://ui/screens/free_agency_screen.tscn", "bid:%s:%s:%d" % [target.wrestler_name, offer["rival"], today])


## The free agent a rival goes for: one of the best it can afford that it hasn't already bid on.
static func _pick_free_agent(rival: Rival) -> Wrestler:
	var floor_value: float = float(VALUE_FLOOR.get(rival.tier, 30.0))
	var candidates: Array[Wrestler] = []
	for w in GameState.free_agents:
		if get_value(w) >= floor_value and not _has_offer_from(w, rival):
			candidates.append(w)
	if candidates.is_empty():
		return null
	candidates.sort_custom(func(a: Wrestler, b: Wrestler): return get_value(a) > get_value(b))
	# One of the best few (not always the very best).
	return candidates[randi() % mini(candidates.size(), 4)]


## A free agent signs with the rival that bid.
static func _sign_with_rival(w: Wrestler, offer: Dictionary) -> void:
	var rival: Rival = Rivals.find(offer["rival"])
	GameState.free_agents.erase(w)
	clear(w)
	if rival == null:
		FreeAgency.add_to_pool(w)
		return
	Lifecycle.sign_with(w, rival.rival_name, int(offer["years"]) * Contracts.WEEKS_PER_YEAR)
	rival.cash -= int(offer["salary"]) * 10
	Rivals.add_log(rival, "Signed %s." % w.wrestler_name)
	if _is_notable(w):
		Inbox.post("Talent", "%s signed with %s" % [w.wrestler_name, rival.rival_name],
			"%s took %s's offer of %s a show. They are no longer a free agent." % [w.wrestler_name, rival.rival_name, UITheme.money(int(offer["salary"]))],
			"wrestler:%s" % w.wrestler_name, "bidwon:%s:%d" % [w.wrestler_name, GameState.get_total_days_elapsed()])


# --- Every week: your wrestlers ----------------------------------------------------------------------

## Every Monday: rivals court wrestlers of yours whose deals are running out or who are unhappy with you.
static func weekly_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for w in GameState.roster:
		if not w.rival_offers.is_empty() and get_offers(w).is_empty():
			clear(w)
	# A verbal deal binds nobody: with a bid standing, they may take the rival's written deal at any time. (Bids made this week wait until next
	# week, so you always have a warning.)
	for w in GameState.roster.duplicate():
		if w.contract_type != "Verbal" or not has_offers(w):
			continue
		var walk_chance: float = VERBAL_WALK_CHANCE * clampf((75.0 - Contracts.get_loyalty(w)) / 50.0, 0.1, 1.0)
		if randf() < walk_chance:
			leave_for_rival(w, true)
	var active: Array[Rival] = Rivals.get_active()
	if active.is_empty():
		return
	for w in GameState.roster.duplicate():
		# (A rival's wrestler here on loan - phase 61 - is going back to them anyway.)
		if has_offers(w) or w.retire_on_day >= 0 or is_protected(w) or w.loan_direction == "in":
			continue
		var nearly_up: bool = w.contract_weeks_remaining > 0 and w.contract_weeks_remaining <= POACH_WINDOW_WEEKS
		var unhappy: bool = w.morale < 35 and w.opinion_of_you < 45
		var verbal: bool = w.contract_type == "Verbal"
		if not nearly_up and not unhappy and not verbal:
			continue
		if get_value(w) < 35.0:
			continue
		var chance: float = POACH_CHANCE if nearly_up else (POACH_CHANCE_UNHAPPY if unhappy else VERBAL_POACH_CHANCE)
		# The more of a name they are, the more they are chased - and the less loyal, the more they listen.
		chance *= clampf(get_value(w) / 55.0, 0.5, 1.6)
		chance *= clampf(1.0 + (50.0 - Contracts.get_loyalty(w)) * 0.01, 0.6, 1.5)
		if randf() >= chance:
			continue
		var rival: Rival = _pick_suitor(w, active)
		if rival == null:
			continue
		var offer: Dictionary = _make_offer(rival, w, POACH_DAYS)
		if not _can_afford(rival, int(offer["salary"])):
			continue
		w.rival_offers.append(offer)
		Rivals.add_log(rival, "Courted %s of %s." % [w.wrestler_name, GameState.promotion.promotion_name])
		Inbox.post("Talent", "%s is being courted by %s" % [w.wrestler_name, rival.rival_name],
			"%s %s Negotiate a new contract on their profile to keep them: the bid is the price to beat.%s" % [
				describe(offer), "Their deal is nearly up." if nearly_up else ("They are unhappy with you." if unhappy else "They are on a verbal deal."),
				(" A verbal deal binds nobody: they could sign with %s at any time, with no notice. Put them on a written deal to be safe." % offer["rival"]) if verbal else ""],
			"wrestler:%s" % w.wrestler_name, "poach:%s:%s" % [w.wrestler_name, offer["rival"]])


static func _pick_suitor(w: Wrestler, active: Array[Rival]) -> Rival:
	var suitors: Array[Rival] = []
	for rival in active:
		if get_value(w) >= float(VALUE_FLOOR.get(rival.tier, 30.0)) - 8.0 and Rivals.get_roster(rival).size() < Rivals.get_target_size(rival) + 4:
			suitors.append(rival)
	if suitors.is_empty():
		return null
	return suitors[randi() % suitors.size()]


# --- Outcomes ----------------------------------------------------------------------------------------

## They agreed a new deal with you: the bid is turned down, and they are pleased you fought for them.
static func on_renewed(w: Wrestler) -> void:
	if w.rival_offers.is_empty():
		return
	var had: bool = not get_offers(w).is_empty()
	clear(w)
	if had:
		w.morale = clampi(w.morale + 4, 0, 100)
		Contracts.change_opinion(w, 3)


## Their deal ran out with a bid open (or `walked`: they were on a verbal deal and simply took the rival's written one): they leave for the
## rival instead of joining the pool. Returns true if they did.
static func leave_for_rival(w: Wrestler, walked: bool = false) -> bool:
	var offer: Dictionary = get_best(w)
	if offer.is_empty():
		return false
	var rival: Rival = Rivals.find(offer["rival"])
	if rival == null:
		return false
	# Their clauses are paid up to today, then end with the deal.
	Contracts.settle_clauses_for(w)
	FreeAgency.remove_from_roster(w, "left the promotion")
	clear(w)
	Contracts.clear_clauses(w)
	Lifecycle.sign_with(w, rival.rival_name, int(offer["years"]) * Contracts.WEEKS_PER_YEAR)
	rival.cash -= int(offer["salary"]) * 10
	rival.momentum = clampf(rival.momentum + 1.0, -30.0, 30.0)
	Rivals.add_log(rival, "Signed %s from %s." % [w.wrestler_name, GameState.promotion.promotion_name])
	if walked:
		Inbox.post("Talent", "%s has walked out on you" % w.wrestler_name,
			"%s was only on a verbal deal, and has signed a written contract with %s (%s a show). There was no notice and no severance either way." % [w.wrestler_name, rival.rival_name, UITheme.money(int(offer["salary"]))],
			"wrestler:%s" % w.wrestler_name)
		return true
	Inbox.post("Talent", "%s has left for %s" % [w.wrestler_name, rival.rival_name],
		"%s's contract ran out and they have signed with %s (%s a show). You didn't match the bid." % [w.wrestler_name, rival.rival_name, UITheme.money(int(offer["salary"]))],
		"wrestler:%s" % w.wrestler_name)
	return true


# --- Your bids for rival talent (phase 53) ------------------------------------------------------------

## The active rival this wrestler works for, or null (a free agent, one of yours, or someone at a promotion that folded).
static func get_employer(w: Wrestler) -> Rival:
	if w == null or w.employer == "" or GameState.roster.has(w) or GameState.free_agents.has(w):
		return null
	var rival: Rival = Rivals.find(w.employer)
	return rival if rival != null and not rival.folded else null


static func is_rival_talent(w: Wrestler) -> bool:
	return get_employer(w) != null


## Could you approach this rival wrestler now? Their deal there is within POACH_WINDOW_WEEKS, or they are unhappy.
static func is_poachable(w: Wrestler) -> bool:
	# (One of yours out on loan to them - phase 61 - is coming back anyway.)
	if not is_rival_talent(w) or w.retired or w.retire_on_day >= 0 or w.loan_direction == "out":
		return false
	# (Phase 99) A handshake (Verbal) deal binds nobody: you can approach them at any time, as rivals can court yours.
	return w.contract_weeks_remaining <= POACH_WINDOW_WEEKS or is_unhappy_there(w) or w.contract_type == "Verbal"


## (Phase 120) Unhappy where they are: low morale, or they have asked their promotion to let them go (RivalLife).
static func is_unhappy_there(w: Wrestler) -> bool:
	return w.morale < POACH_UNHAPPY_MORALE or RivalLife.wants_out(get_employer(w), w)


## Every rival wrestler you could approach right now, most popular first.
static func get_poachable() -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for rival in Rivals.get_active():
		for w in Rivals.get_roster(rival):
			if is_poachable(w):
				found.append(w)
	found.sort_custom(func(a: Wrestler, b: Wrestler): return a.popularity > b.popularity)
	return found


## Why they might listen: "Deal with Apex ends in 3 months" / "Unhappy at Apex".
static func describe_poach_window(w: Wrestler) -> String:
	var rival: Rival = get_employer(w)
	if rival == null:
		return ""
	var reasons: Array[String] = []
	if w.contract_weeks_remaining <= POACH_WINDOW_WEEKS:
		reasons.append("deal with %s ends in %s" % [rival.rival_name, Contracts.describe_weeks(w.contract_weeks_remaining)])
	if RivalLife.wants_out(rival, w):
		reasons.append("wants to leave %s" % rival.rival_name)
	elif w.morale < POACH_UNHAPPY_MORALE:
		reasons.append("unhappy at %s" % rival.rival_name)
	if w.contract_type == "Verbal":
		reasons.append("only a handshake deal with %s - no buyout" % rival.rival_name)
	var text: String = "; ".join(reasons)
	return text.left(1).to_upper() + text.substr(1)


## What their price is multiplied by for jumping ship (see Contracts.get_ask): less when they are unhappy where they are.
static func get_poach_premium(w: Wrestler) -> float:
	return POACH_PREMIUM_UNHAPPY if is_unhappy_there(w) else POACH_PREMIUM


## What you pay their promotion to release them early: BUYOUT_PER_WEEK of their worth for every week left, at most MAX_BUYOUT_SHOWS wages.
static func get_buyout_fee(w: Wrestler) -> int:
	# (Phase 99) A handshake deal has no notice to buy out.
	if w.contract_type == "Verbal":
		return 0
	var wage: int = maxi(Contracts.get_market_wage(w), w.salary_per_show)
	var weeks: int = maxi(w.contract_weeks_remaining, 0)
	return int(round(minf(weeks * BUYOUT_PER_WEEK, float(MAX_BUYOUT_SHOWS)) * wage / 10.0) * 10.0)


## "" if you could approach this wrestler now, or the reason you can't.
static func check_can_poach(w: Wrestler) -> String:
	if w == null:
		return "Nobody to approach."
	if GameState.roster.has(w):
		return "%s already works for you." % w.wrestler_name
	var rival: Rival = get_employer(w)
	if rival == null:
		return "%s isn't under contract with a rival." % w.wrestler_name
	if not is_poachable(w):
		return "%s is tied to %s for another %s and happy there. Wait until the deal is within %d weeks of its end, or until they are unhappy." % [
			w.wrestler_name, rival.rival_name, Contracts.describe_weeks(w.contract_weeks_remaining), POACH_WINDOW_WEEKS]
	return Contracts.get_refusal(w)


## Puts an offer to a rival's wrestler: `terms` as Contracts.evaluate_terms takes them (clauses included). Returns the same result
## Dictionary ("accept" / "counter" / "reject" / "refuse"); on "accept" they are signed at once (see poach) and the result also carries
## "error" (non-empty if the signing fell through - they stay where they are).
static func lodge_offer(w: Wrestler, terms: Dictionary) -> Dictionary:
	var problem: String = check_can_poach(w)
	if problem != "":
		return {"result": "refuse", "message": problem, "ask": 0, "floor": 0, "counter": 0}
	var result: Dictionary = Contracts.evaluate_terms(w, terms)
	if String(result["result"]) == "accept":
		result["error"] = poach(w, terms)
	return result


## (Phase 114) TRADES: one of yours for one of a rival's, straight up - no buyout. The rival agrees when what it gets is worth TRADE_PREMIUM
## of what it gives (get_value) and it has room; the wrestler coming to you must be willing to work for you (Contracts.get_refusal) and
## takes their deal across (the wage they earn, their contract length, rounded to whole years, at least one); the one going leaves on their
## remaining contract, unhappy unless they wanted out (TRADED_MORALE). Nobody holding one of your titles, or out on loan either way, can be
## traded. The usual signing fee (and any work visa) applies to the arrival.
const TRADE_PREMIUM: float = 1.1
const TRADED_MORALE: int = 10


## Why `yours` can't be traded for `theirs` ("" if the rival would agree).
static func check_trade(theirs: Wrestler, yours: Wrestler) -> String:
	var rival: Rival = get_employer(theirs)
	if rival == null or theirs.loan_direction != "":
		return "%s isn't under contract with a rival." % theirs.wrestler_name
	if yours == null or not GameState.roster.has(yours) or yours.loan_direction != "":
		return "Pick one of your own wrestlers (not one out on loan)."
	if not Contracts.get_titles_held(yours).is_empty():
		return "%s holds one of your titles." % yours.wrestler_name
	var refusal: String = Contracts.get_refusal(theirs)
	if refusal != "":
		return refusal
	if get_value(yours) < get_value(theirs) * TRADE_PREMIUM:
		return "%s won't give up %s for %s - not enough in return." % [rival.rival_name, theirs.wrestler_name, yours.wrestler_name]
	if Rivals.get_roster(rival).size() > Rivals.get_target_size(rival) + Rivals.TRIM_ABOVE:
		return "%s has no room for anyone right now." % rival.rival_name
	return ""


## Makes the trade (see the notes above). Returns "" or why it fell through (nothing changes).
static func trade(theirs: Wrestler, yours: Wrestler) -> String:
	var problem: String = check_trade(theirs, yours)
	if problem != "":
		return problem
	var rival: Rival = get_employer(theirs)
	var years: int = maxi(int(round(theirs.contract_weeks_remaining / float(Contracts.WEEKS_PER_YEAR))), 1)
	# The arrival's fee (and visa) must be affordable before anyone moves; yours leaves first, so a full roster can still swap.
	var cost: int = FreeAgency.get_signing_fee(theirs, theirs.salary_per_show) + (TalentMarket.get_visa_fee() if TalentMarket.needs_visa(theirs.nationality) else 0)
	if GameState.finances.balance < cost:
		return "You can't afford %s's signing fee (%s)." % [theirs.wrestler_name, UITheme.money(cost)]
	var wanted_out: bool = Requests.wants_out(yours)
	Contracts.settle_clauses_for(yours)
	FreeAgency.remove_from_roster(yours, "was traded to %s" % rival.rival_name)
	clear(yours)
	Contracts.clear_clauses(yours)
	Lifecycle.sign_with(yours, rival.rival_name, maxi(yours.contract_weeks_remaining, 20))
	# Theirs comes over through the free-agent pool for a moment, so the usual signing does everything a signing does.
	GameState.other_wrestlers.erase(theirs)
	theirs.employer = ""
	clear(theirs)
	GameState.free_agents.append(theirs)
	var error: String = FreeAgency.sign(theirs, theirs.salary_per_show, years, "", false, theirs.contract_type)
	if error != "":
		push_warning("Trade signing failed after the checks: %s" % error)
		GameState.free_agents.erase(theirs)
		theirs.employer = rival.rival_name
		GameState.other_wrestlers.append(theirs)
		return error
	if not wanted_out:
		yours.morale = maxi(yours.morale - TRADED_MORALE, 0)
		Contracts.change_opinion(yours, -TRADED_MORALE)
	RivalLife.count_move(rival, "left")
	Rivals.add_log(rival, "Traded %s to %s for %s." % [theirs.wrestler_name, GameState.promotion.promotion_name, yours.wrestler_name])
	Inbox.post("Talent", "Trade done: %s for %s" % [theirs.wrestler_name, yours.wrestler_name],
		"%s has joined you from %s, and %s has gone the other way." % [theirs.wrestler_name, rival.rival_name, yours.wrestler_name],
		"wrestler:%s" % theirs.wrestler_name)
	return ""


## Signs a rival's wrestler who has agreed to `terms`: you pay the buyout to their promotion (booked as "Wages") and the usual signing fee,
## and they join your roster through FreeAgency.sign. Returns "" on success, or the reason it failed (nothing changes).
static func poach(w: Wrestler, terms: Dictionary) -> String:
	var rival: Rival = get_employer(w)
	if rival == null:
		return "%s isn't under contract with a rival any more." % w.wrestler_name
	var salary: int = int(terms["salary"])
	var buyout: int = get_buyout_fee(w)
	var fee: int = FreeAgency.get_signing_fee(w, salary)
	if GameState.finances.balance < buyout + fee:
		return "You can't cover the signing fee and %s's buyout (%s together)." % [rival.rival_name, UITheme.money(buyout + fee)]
	# Through the free-agent pool for a moment, so the usual signing does everything a signing does (roster, brand, fee, clock).
	GameState.other_wrestlers.erase(w)
	w.employer = ""
	clear(w)
	GameState.free_agents.append(w)
	var error: String = FreeAgency.sign(w, salary, int(terms["years"]), String(terms.get("promise", "")), bool(terms.get("clause", false)),
		String(terms.get("type", "Written")), int(terms.get("merch_cut", 0)))
	if error != "":
		GameState.free_agents.erase(w)
		w.employer = rival.rival_name
		if not GameState.other_wrestlers.has(w):
			GameState.other_wrestlers.append(w)
		return error
	Contracts.set_clauses(w, terms)
	Contracts.change_opinion(w, 3)          # you went out of your way for them
	if buyout > 0:
		Finances.record_expense("Wages", buyout, "Buyout - %s from %s" % [w.wrestler_name, rival.rival_name])
		rival.cash += buyout
	rival.momentum = clampf(rival.momentum - 1.0, -30.0, 30.0)
	RivalLife.count_move(rival, "left")
	Rivals.add_log(rival, "Lost %s to %s." % [w.wrestler_name, GameState.promotion.promotion_name])
	Inbox.post("Talent", "%s has jumped from %s" % [w.wrestler_name, rival.rival_name],
		"%s has left %s to sign with you (%s a show for %s)%s." % [w.wrestler_name, rival.rival_name, UITheme.money(salary), UITheme.plural(int(terms["years"]), "year"),
			(", and you paid %s a buyout of %s" % [rival.rival_name, UITheme.money(buyout)]) if buyout > 0 else ""],
		"wrestler:%s" % w.wrestler_name, "poached:%s:%d" % [w.wrestler_name, GameState.get_total_days_elapsed()])
	return ""
