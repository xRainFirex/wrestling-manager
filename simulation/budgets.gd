extends RefCounted
class_name Budgets

## (Phase 106) MONTHLY BUDGETS - pure logic, no UI. The levels live on GameState.finances (FinanceState.budgets, wage_budget); the Finances
## screen's Budgets tab sets them.
##
## - SPENDING LEVERS (LEVERS): Marketing, Medical, Scouting and Travel & Comfort, each set to one of LEVELS (Minimal ... Max; Standard by
##   default). Their cost is part of what overheads always were: at Standard each costs its `share` of the tier's overheads
##   (Finances.get_base_overheads) and the "Overheads" line is that much smaller (Finances.get_monthly_overheads), so a promotion that never
##   touches them pays exactly what it did before. A level's cost is the Standard cost x COST_FACTOR, charged monthly to the lever's
##   expense category (charge_month). Effects, by the level's step (-2 Minimal ... +2 Max):
##     marketing - ticket demand (Finances.calc_attendance) and PPV buys x (1 + MARKETING_PER_STEP x step);
##     medical   - injury chance (MatchEngine.get_injury_chance) x (1 - MEDICAL_INJURY_PER_STEP x step), and an extra MEDICAL_HEAL_PER_STEP
##                 x step chance a week that an injury heals a week faster (a cut budget never slows healing);
##     scouting  - SCOUTING_PER_STEP x step on the scouting strength (Staff.get_scouting_strength - the free-agent pool's size and quality);
##     travel    - each week every wrestler has TRAVEL_MORALE_CHANCE x |step| chance of +1 morale (or, cut, -1).
## - THE WAGE BUDGET: the board sets a ceiling on the roster's wage bill (the sum of per-show wages - get_wage_bill), first at
##   the starting budget's wage room (Career.STARTING_BUDGETS) over the bill a new game starts with, then every January from its confidence and last year's profit
##   (review_wage_budget). A month ending more than WAGE_OVER_GRACE over it costs WAGE_OVER_HIT board confidence (charge_month).

const LEVELS: Array[String] = ["Minimal", "Low", "Standard", "High", "Max"]
const STANDARD: int = 2
const COST_FACTOR: Array[float] = [0.3, 0.65, 1.0, 1.6, 2.4]
const LEVERS: Dictionary = {
	"marketing": {"name": "Marketing", "category": "Marketing", "share": 0.12,
		"blurb": "Posters, ads and social media: more people buy tickets and pay-per-views."},
	"medical": {"name": "Medical", "category": "Medical", "share": 0.06,
		"blurb": "Doctors on the road and better rehab: fewer injuries, and the injured heal faster."},
	"scouting": {"name": "Scouting", "category": "Staff", "share": 0.04,
		"blurb": "Scouts' travel and tapes: a bigger, better free-agent pool."},
	"travel": {"name": "Travel & Comfort", "category": "Travel", "share": 0.08,
		"blurb": "Better hotels, flights and catering: a happier locker room (or, cut, an unhappier one)."},
}
const LEVER_ORDER: Array[String] = ["marketing", "medical", "scouting", "travel"]
const MARKETING_PER_STEP: float = 0.06
const MEDICAL_INJURY_PER_STEP: float = 0.08
const MEDICAL_HEAL_PER_STEP: float = 0.12
const SCOUTING_PER_STEP: float = 0.15
const TRAVEL_MORALE_CHANCE: float = 0.25
const WAGE_OVER_GRACE: float = 0.05
const WAGE_OVER_HIT: int = 2


static func _state() -> FinanceState:
	return GameState.finances


# --- Levers ---------------------------------------------------------------------------------------------------------

static func get_level(lever: String) -> int:
	if _state() == null:
		return STANDARD
	return clampi(int(_state().budgets.get(lever, STANDARD)), 0, LEVELS.size() - 1)


static func set_level(lever: String, level: int) -> void:
	if LEVERS.has(lever):
		_state().budgets[lever] = clampi(level, 0, LEVELS.size() - 1)


## -2 (Minimal) to +2 (Max).
static func get_step(lever: String) -> int:
	return get_level(lever) - STANDARD


## What the levers' Standard levels together take out of the overheads (Finances.get_monthly_overheads is the rest).
static func get_total_share() -> float:
	var total: float = 0.0
	for lever in LEVERS:
		total += float(LEVERS[lever]["share"])
	return total


## A lever's monthly cost at `level` (its current one by default).
static func get_cost(lever: String, level: int = -1) -> int:
	var at: int = get_level(lever) if level < 0 else level
	return int(round(Finances.get_base_overheads() * float(LEVERS[lever]["share"]) * COST_FACTOR[at]))


static func get_monthly_total() -> int:
	var total: int = 0
	for lever in LEVERS:
		total += get_cost(lever)
	return total


## What a lever's level does, in a sentence (for the Budgets tab).
static func describe_effect(lever: String, level: int = -1) -> String:
	var step: int = (get_level(lever) if level < 0 else level) - STANDARD
	if step == 0:
		return "The usual."
	var plus: String = "+" if step > 0 else "-"
	match lever:
		"marketing":
			return "Ticket and PPV demand %s%d%%." % [plus, absi(int(round(MARKETING_PER_STEP * step * 100.0)))]
		"medical":
			return "Injuries %s%d%%%s." % ["-" if step > 0 else "+", absi(int(round(MEDICAL_INJURY_PER_STEP * step * 100.0))),
				(", and a %d%% weekly chance an injury heals a week faster" % int(round(MEDICAL_HEAL_PER_STEP * step * 100.0))) if step > 0 else ""]
		"scouting":
			return "Scouting strength %s%d%% (the free-agent pool's size and quality)." % [plus, absi(int(round(SCOUTING_PER_STEP * step * 100.0)))]
		"travel":
			return "Each week every wrestler has a %d%% chance of %s morale." % [int(round(TRAVEL_MORALE_CHANCE * absi(step) * 100.0)), "+1" if step > 0 else "-1"]
	return ""


# --- Effects (read by the rest of the sim) ----------------------------------------------------------------------------

static func get_demand_multiplier() -> float:
	return 1.0 + MARKETING_PER_STEP * get_step("marketing")


static func get_injury_multiplier() -> float:
	return 1.0 - MEDICAL_INJURY_PER_STEP * get_step("medical")


static func get_extra_heal_chance() -> float:
	return maxf(MEDICAL_HEAL_PER_STEP * get_step("medical"), 0.0)


static func get_scouting_bonus() -> float:
	return SCOUTING_PER_STEP * get_step("scouting")


## The week's morale change from travel and comfort for one wrestler: +1, -1 or 0.
static func roll_travel_morale() -> int:
	var step: int = get_step("travel")
	if step == 0 or randf() >= TRAVEL_MORALE_CHANCE * absi(step):
		return 0
	return signi(step)


# --- The wage budget ----------------------------------------------------------------------------------------------------

## The roster's wage bill: what a show's wages come to if everyone works it (the sum of per-show wages).
static func get_wage_bill() -> int:
	var total: int = 0
	for w in GameState.roster:
		total += w.salary_per_show
	return total


## The board's ceiling on the wage bill (set the first time anyone asks, on an older save too): the bill x the starting budget's wage room
## (Career.STARTING_BUDGETS - Normal's for a game from before them).
static func get_wage_budget() -> int:
	var state: FinanceState = _state()
	if state.wage_budget <= 0:
		state.wage_budget = maxi(int(round(get_wage_bill() * Career.get_budget_value("wage_room") / 100.0)) * 100, 1000)
	return state.wage_budget


static func is_over_wage_budget() -> bool:
	return get_wage_bill() > get_wage_budget() * (1.0 + WAGE_OVER_GRACE)


## Every January: the board resets the wage budget from what it is now - x (0.9 + its confidence x 0.3), +5% after a profitable year,
## -5% after a losing one - and never below the bill it inherits x 0.9 (it won't force cuts that deep in one go).
static func review_wage_budget() -> void:
	var state: FinanceState = _state()
	var board: float = float(GameState.boardroom.confidence["board"]) / 100.0 if GameState.boardroom != null else 0.5
	var year_net: int = 0
	for month in state.months:
		year_net += int(month["net"])
	var factor: float = (0.9 + board * 0.3) * (1.05 if year_net > 0 else 0.95)
	var budget: int = maxi(int(round(get_wage_budget() * factor / 100.0)) * 100, int(round(get_wage_bill() * 0.9 / 100.0)) * 100)
	var before: int = get_wage_budget()
	state.wage_budget = maxi(budget, 1000)
	Inbox.post("Board", "Next year's wage budget", "The board has set the wage budget at %s a show (was %s). Your roster's wage bill is %s a show.%s" % [
		UITheme.money(state.wage_budget), UITheme.money(before), UITheme.money(get_wage_bill()),
		" You are over it: bring it down, or the board will lose patience month by month." if is_over_wage_budget() else ""],
		"res://ui/screens/finances_screen.tscn", "wage_budget:%d" % GameState.current_year)


# --- The 1st of the month -----------------------------------------------------------------------------------------------

## The levers' costs (from Finances.monthly_update, with the overheads), and the board's view of the wage bill.
static func charge_month() -> void:
	for lever in LEVER_ORDER:
		Finances.record_expense(String(LEVERS[lever]["category"]), get_cost(lever), "%s budget (%s)" % [LEVERS[lever]["name"], LEVELS[get_level(lever)]])
	if GameState.current_month == 1 and GameState.current_year > GameState.EPOCH_YEAR:
		review_wage_budget()
	elif is_over_wage_budget():
		Boardroom.record_hit("board", WAGE_OVER_HIT, "The wage bill is over the board's budget.")
		Inbox.post("Board", "Over the wage budget", "Your roster's wage bill is %s a show against the board's budget of %s. The board is losing patience." % [UITheme.money(get_wage_bill()), UITheme.money(get_wage_budget())],
			"res://ui/screens/finances_screen.tscn", "wage_over:%d" % GameState.get_total_days_elapsed())
