extends RefCounted
class_name Debt

## (Phase 105) LOANS AND DEBT - pure logic, no UI. The numbers live on GameState.finances (FinanceState.loans, months_in_red,
## in_administration); the Finances screen's Loans tab shows them. Called from Finances.monthly_update (charge_month, before the month's
## tax and close; check_red after it).
##
## - CREDIT: a rating (get_credit_score, 0-100) from the board's and the sponsors' confidence, less CREDIT_PER_RED_MONTH for every month in
##   a row the promotion ended in the red after the first (RED_MONTHS_FORGIVEN), RED_NOW_PENALTY while it is in the red now, and up to
##   LEVERAGE_PENALTY for what it already owes. Its band (CREDIT_BANDS) sets the yearly interest rate and how much it can borrow -
##   BORROW_BASE (its tier's opening cash) x the band's factor, less what it owes. A "Distressed" rating still finds a lender of last resort
##   (dear, and not much); a "None" rating gets no loans at all.
##   (Until 2026-10-11 the first month in the red counted too and Poor was the last band, so a promotion with middling confidence lost all
##   credit at its first month-end in the red - exactly when it needed a loan. The third three-year stress test found no struggling
##   promotion could ever borrow.)
## - LOANS (take_loan): any amount up to that limit over LOAN_TERMS months. The cash arrives at once (not income - it isn't taxed or
##   counted as profit); every month a fixed repayment (an amortised annuity) leaves: its interest is an expense ("Interest", so it does
##   lower the taxable profit) and the rest pays the loan down. repay_loan settles one early for EARLY_REPAY_FEE of what is left.
## - OVERDRAFT: a negative balance costs OVERDRAFT_RATE of it every month ("Interest").
## - THE RED (check_red, after each month closes): months_in_red counts the month-ends in a row below zero, and each step costs more:
##     1  a warning (the Inbox's weekly "You're in the red" already nags);
##     2+ LATE WAGES - every wrestler loses LATE_WAGES_MORALE morale and LATE_WAGES_OPINION opinion of you, every month it lasts;
##     3  THE BOARD'S ULTIMATUM - BOARD_ULTIMATUM_HIT board confidence and a deadline;
##     ADMIN_MONTHS (it was the difficulty's 9 / 6 / 4 until the presets went, 2026-10-11) - or a balance below -get_admin_depth at any month-end -
##        ADMINISTRATION: the promotion goes under and the board dismisses you (Career.decision_pending / get_offer).
##   Back in the black, the count resets.

const LOAN_TERMS: Array[int] = [12, 24, 36]
## Credit bands, best first: the lowest score in the band, its yearly interest rate and its borrowing factor.
const CREDIT_BANDS: Array[Dictionary] = [
	{"name": "Excellent", "min": 75, "rate": 0.06, "factor": 1.5, "lender": "First Federal Bank"},
	{"name": "Good", "min": 55, "rate": 0.09, "factor": 1.0, "lender": "Summit Commercial"},
	{"name": "Fair", "min": 40, "rate": 0.13, "factor": 0.6, "lender": "Crown Lending"},
	{"name": "Poor", "min": 25, "rate": 0.19, "factor": 0.3, "lender": "Ringside Capital"},
	{"name": "Distressed", "min": 10, "rate": 0.28, "factor": 0.15, "lender": "Last Bell Lending"},
	{"name": "None", "min": 0, "rate": 0.0, "factor": 0.0, "lender": ""},
]
const CREDIT_PER_RED_MONTH: int = 10
## Month-ends in the red that don't yet count against credit (a bad month is forgiven; a run of them isn't).
const RED_MONTHS_FORGIVEN: int = 1
const RED_NOW_PENALTY: int = 5
const LEVERAGE_PENALTY: int = 25
const EARLY_REPAY_FEE: float = 0.02
const OVERDRAFT_RATE: float = 0.02
const LATE_WAGES_MONTHS: int = 2
const LATE_WAGES_MORALE: int = 4
const LATE_WAGES_OPINION: int = 1
const ULTIMATUM_MONTHS: int = 3
const BOARD_ULTIMATUM_HIT: int = 8
const ADMIN_MONTHS: int = 6
## How deep in the red a month can end before the promotion goes under at once, as a multiple of BORROW_BASE.
const ADMIN_DEPTH_FACTOR: float = 1.5


static func _state() -> FinanceState:
	return GameState.finances


# --- Credit ---------------------------------------------------------------------------------------------------------

## What a promotion of its tier can usually borrow before its credit band scales it: its tier's opening cash.
static func get_borrow_base() -> int:
	return int(Finances.get_tier(GameState.promotion.tier)["start_cash"])


static func get_total_owed() -> int:
	var total: int = 0
	for loan in _state().loans:
		total += int(loan["owed"])
	return total


static func get_monthly_repayments() -> int:
	var total: int = 0
	for loan in _state().loans:
		total += int(loan["payment"])
	return total


## 0-100 (see the notes at the top).
static func get_credit_score() -> int:
	var state: FinanceState = _state()
	var score: float = 50.0
	if GameState.boardroom != null:
		score = (float(GameState.boardroom.confidence["board"]) + float(GameState.boardroom.confidence["sponsors"])) / 2.0
	score -= maxi(state.months_in_red - RED_MONTHS_FORGIVEN, 0) * CREDIT_PER_RED_MONTH
	if state.balance < 0:
		score -= RED_NOW_PENALTY
	score -= clampf(float(get_total_owed()) / maxf(float(get_borrow_base()), 1.0), 0.0, 1.0) * LEVERAGE_PENALTY
	return clampi(int(round(score)), 0, 100)


## The band (CREDIT_BANDS entry) a score falls in.
static func get_band(score: int = -1) -> Dictionary:
	var value: int = get_credit_score() if score < 0 else score
	for band in CREDIT_BANDS:
		if value >= int(band["min"]):
			return band
	return CREDIT_BANDS[-1]


## How much more it can borrow right now (0 with no credit).
static func get_borrow_limit() -> int:
	var band: Dictionary = get_band()
	var limit: int = int(round(get_borrow_base() * float(band["factor"]))) - get_total_owed()
	return maxi(int(floor(limit / 1000.0)) * 1000, 0)


## The fixed monthly repayment for `amount` over `months` at a yearly `rate` (an amortised annuity; no interest = an even split).
static func get_payment(amount: int, months: int, rate: float) -> int:
	var monthly: float = rate / 12.0
	if monthly <= 0.0:
		return int(ceil(float(amount) / months))
	return int(ceil(amount * monthly / (1.0 - pow(1.0 + monthly, -months))))


# --- Loans ----------------------------------------------------------------------------------------------------------

## Why a loan of `amount` over `months` can't be had ("" if it can).
static func check_loan(amount: int, months: int) -> String:
	if _state().in_administration:
		return "The promotion is in administration."
	if String(get_band()["name"]) == "None":
		return "No bank will lend to you with credit this poor. Get back in the black first."
	if not LOAN_TERMS.has(months):
		return "Loans run 12, 24 or 36 months."
	if amount < 1000:
		return "Borrow at least $1,000."
	if amount > get_borrow_limit():
		return "The most you can borrow right now is %s." % UITheme.money(get_borrow_limit())
	return ""


## Takes out a loan: the cash arrives now, and the repayments start on the 1st of next month. Returns "" or why it couldn't be done.
static func take_loan(amount: int, months: int) -> String:
	var problem: String = check_loan(amount, months)
	if problem != "":
		return problem
	var band: Dictionary = get_band()
	var state: FinanceState = _state()
	var loan: Dictionary = {
		"id": "loan%d" % state.next_loan_id, "lender": String(band["lender"]), "principal": amount, "owed": amount, "rate": float(band["rate"]),
		"months_left": months, "payment": get_payment(amount, months, float(band["rate"])), "taken_day": GameState.get_total_days_elapsed(),
	}
	state.next_loan_id += 1
	state.loans.append(loan)
	Finances.move_capital(amount, "Loan from %s (%s over %s)" % [loan["lender"], UITheme.money(amount), UITheme.plural(months, "month")])
	Finances.add_notice("Borrowed %s from %s at %d%% a year." % [UITheme.money(amount), loan["lender"], int(round(float(loan["rate"]) * 100.0))], true)
	return ""


## Pays a loan off early: what is left plus EARLY_REPAY_FEE of it. Returns "" or why it couldn't be done.
static func repay_loan(loan_id: String) -> String:
	var state: FinanceState = _state()
	for loan in state.loans:
		if String(loan["id"]) != loan_id:
			continue
		var owed: int = int(loan["owed"])
		var fee: int = get_early_fee(loan)
		if state.balance < owed + fee:
			return "You need %s in the bank to pay it off." % UITheme.money(owed + fee)
		Finances.move_capital(-owed, "Paid off the %s loan early" % loan["lender"])
		Finances.record_expense("Interest", fee, "Early repayment fee - %s" % loan["lender"])
		state.loans.erase(loan)
		Finances.add_notice("Paid off the %s loan early." % loan["lender"], true)
		return ""
	return "That loan doesn't exist any more."


static func get_early_fee(loan: Dictionary) -> int:
	return int(round(int(loan["owed"]) * EARLY_REPAY_FEE))


# --- The 1st of the month ---------------------------------------------------------------------------------------------

## The month's repayments (interest as an expense, the rest paying the loan down) and the overdraft's interest. From
## Finances.monthly_update, before tax.
static func charge_month() -> void:
	var state: FinanceState = _state()
	for loan in state.loans.duplicate():
		var owed: int = int(loan["owed"])
		var interest: int = int(round(owed * float(loan["rate"]) / 12.0))
		var payment: int = mini(int(loan["payment"]), owed + interest)
		if int(loan["months_left"]) <= 1:
			payment = owed + interest
		Finances.record_expense("Interest", interest, "Loan interest - %s" % loan["lender"])
		var principal: int = payment - interest
		Finances.move_capital(-principal, "Loan repayment - %s" % loan["lender"])
		loan["owed"] = owed - principal
		loan["months_left"] = int(loan["months_left"]) - 1
		if int(loan["owed"]) <= 0 or int(loan["months_left"]) <= 0:
			state.loans.erase(loan)
			Finances.add_notice("The %s loan is paid off." % loan["lender"], true)
	if state.balance < 0:
		Finances.record_expense("Interest", int(round(-state.balance * OVERDRAFT_RATE)), "Overdraft interest")


## The month has closed: count the months in the red and apply the step it has reached (see the notes at the top).
static func check_red() -> void:
	var state: FinanceState = _state()
	if state.in_administration:
		return
	if state.balance >= 0:
		if state.months_in_red >= LATE_WAGES_MONTHS:
			Inbox.post("Finance", "Back in the black", "The promotion has climbed out of the red. The bank, the board and the locker room can breathe again.",
				"res://ui/screens/finances_screen.tscn", "black:%d" % GameState.get_total_days_elapsed())
		state.months_in_red = 0
		return
	state.months_in_red += 1
	var admin_months: int = get_admin_months()
	if state.months_in_red >= admin_months or state.balance < -get_admin_depth():
		_enter_administration()
		return
	if state.months_in_red >= LATE_WAGES_MONTHS:
		for w in GameState.roster:
			w.morale = maxi(w.morale - LATE_WAGES_MORALE, 0)
			Contracts.change_opinion(w, -LATE_WAGES_OPINION)
		Inbox.post("Finance", "Wages were paid late", "With the promotion %s in the red, this month's wages went out late. The locker room is unhappy (everyone's morale is down)." % UITheme.money(-state.balance),
			"res://ui/screens/finances_screen.tscn", "late_wages:%d" % GameState.get_total_days_elapsed())
	if state.months_in_red == ULTIMATUM_MONTHS:
		Boardroom.record_hit("board", BOARD_ULTIMATUM_HIT, "The promotion has been in the red for %d months." % ULTIMATUM_MONTHS)
		Inbox.post("Board", "The board's ultimatum", "The promotion has ended %d months in a row in the red. Get it back in the black within %s, or the bank will put it into administration - and you will be out of a job." % [state.months_in_red, UITheme.plural(admin_months - state.months_in_red, "month")],
			"res://ui/screens/finances_screen.tscn", "ultimatum:%d" % GameState.get_total_days_elapsed())
	elif state.months_in_red == admin_months - 1:
		Inbox.post("Board", "Last chance", "One more month in the red and the promotion goes into administration. Cut costs, run a big show, or borrow - now.",
			"res://ui/screens/finances_screen.tscn", "last_chance:%d" % GameState.get_total_days_elapsed())


## The month-ends in the red that put a promotion into administration.
static func get_admin_months() -> int:
	return ADMIN_MONTHS


## A month ending deeper in the red than this puts it into administration at once.
static func get_admin_depth() -> int:
	return int(round(get_borrow_base() * ADMIN_DEPTH_FACTOR))


static func _enter_administration() -> void:
	var state: FinanceState = _state()
	state.in_administration = true
	Career.journal("%s went into administration." % GameState.promotion.promotion_name)
	Inbox.post("Board", "The promotion is in administration", "%s could not pay its debts and the bank has called in the administrators. The board has no choice but to let you go." % GameState.promotion.promotion_name,
		"res://ui/screens/profile_screen.tscn", "administration:%d" % GameState.get_total_days_elapsed())


## Where the promotion stands, for the Loans tab: {"stage" (0 fine - 4 administration), "text"}.
static func get_status() -> Dictionary:
	var state: FinanceState = _state()
	if state.in_administration:
		return {"stage": 4, "text": "In administration."}
	if state.balance >= 0 and state.months_in_red == 0:
		return {"stage": 0, "text": "In the black."}
	var left: int = get_admin_months() - state.months_in_red
	if state.months_in_red >= ULTIMATUM_MONTHS:
		return {"stage": 3, "text": "On the board's ultimatum: %s left to get back in the black before administration." % UITheme.plural(left, "month")}
	if state.months_in_red >= LATE_WAGES_MONTHS:
		return {"stage": 2, "text": "Wages are going out late (every wrestler's morale falls each month). Administration in %s." % UITheme.plural(left, "month")}
	return {"stage": 1, "text": "In the red. Wages go out late if it lasts to a second month-end."}
