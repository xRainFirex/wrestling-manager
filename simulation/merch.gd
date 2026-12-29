extends RefCounted
class_name Merch

## (Phase 107) THE MERCHANDISE BUSINESS - pure logic, no UI. The lines live on GameState.finances (FinanceState.merch_lines); the
## Finances screen's Merchandise tab launches, restocks and drops them. (The merchandise stands at shows - Finances.record_show's per-head
## "Merchandise" - are unchanged: this is the online store on top.)
##
## - A LINE is one product (KINDS: a T-shirt for anyone, an action figure for a National or Global promotion, a replica belt for a current
##   champion) for one wrestler on your roster. Launching one buys a batch of stock up front ("Merch Stock" expense): BATCH_WEEKS of its
##   expected weekly sales, the bigger batches a little cheaper a unit (BATCH_DISCOUNT). MAX_LINES by tier. The wrestler is pleased
##   (LAUNCH_MORALE).
## - EVERY WEEK (weekly_update) each line sells - up to its stock - get_weekly_demand: BASE_WEEKLY for the tier x (their merch appeal /
##   APPEAL_PAR)^2 x the kind's demand x their storyline surge (Storylines.get_merch_surge) x NOVELTY (a new line sells best; after about a
##   year it is tired) x the marketing budget (Budgets.get_demand_multiplier) x a little luck. A replica belt sells BELT_AFTER_TITLE as well
##   once its wrestler loses the title. Sales are "Merchandise" income; a wrestler on a merch cut (Wrestler.merch_cut) gets that share as
##   "Royalties". A line that sells out is news; restock it (restock).
## - A line whose wrestler has left the roster is cleared: the stock goes for CLEARANCE_VALUE of what it cost. Dropping a line (discontinue)
##   does the same.

const KINDS: Dictionary = {
	"T-Shirt": {"unit_cost": 8, "price": 25, "demand": 1.0, "min_rank": 0, "champion": false},
	"Action Figure": {"unit_cost": 11, "price": 30, "demand": 0.45, "min_rank": 2, "champion": false},
	"Replica Belt": {"unit_cost": 140, "price": 400, "demand": 0.04, "min_rank": 0, "champion": true},
}
const KIND_ORDER: Array[String] = ["T-Shirt", "Action Figure", "Replica Belt"]
## How a kind reads in a sentence ("a T-shirt line").
const KIND_WORDS: Dictionary = {"T-Shirt": "T-shirt", "Action Figure": "action figure", "Replica Belt": "replica belt"}


static func word(kind: String) -> String:
	return String(KIND_WORDS.get(kind, kind.to_lower()))
## Weekly T-shirt sales for a wrestler at APPEAL_PAR appeal, by tier. (Global was 1500 and National 300 until the multi-year stress test
## of 2026-10-11: twelve Global lines made $25-34M a year, nearly as much as every show's merchandise stands together.)
const BASE_WEEKLY: Dictionary = {"Global": 550, "National": 180, "Regional": 60, "Independent": 15}
const APPEAL_PAR: float = 70.0
const TIER_RANK: Dictionary = {"Independent": 0, "Regional": 1, "National": 2, "Global": 3}
const MAX_LINES: Dictionary = {"Global": 12, "National": 8, "Regional": 5, "Independent": 3}
const BATCH_WEEKS: Array[int] = [4, 8, 16]
const BATCH_DISCOUNT: Dictionary = {4: 0.0, 8: 0.08, 16: 0.15}
const MIN_BATCH: int = 20
## A line's novelty: NOVELTY_START when new, falling NOVELTY_PER_WEEK a week to NOVELTY_FLOOR.
const NOVELTY_START: float = 1.3
const NOVELTY_PER_WEEK: float = 0.012
const NOVELTY_FLOOR: float = 0.6
const BELT_AFTER_TITLE: float = 0.4
const CLEARANCE_VALUE: float = 0.3
const LAUNCH_MORALE: int = 3


static func _state() -> FinanceState:
	return GameState.finances


static func get_lines() -> Array[Dictionary]:
	return _state().merch_lines


static func get_max_lines() -> int:
	return int(MAX_LINES.get(GameState.promotion.tier, 3))


## The kinds `w` can have a line of: an action figure needs a National or Global promotion, a replica belt a current champion.
static func get_allowed_kinds(w: Wrestler) -> Array[String]:
	var kinds: Array[String] = []
	var rank: int = int(TIER_RANK.get(GameState.promotion.tier, 0))
	for kind in KIND_ORDER:
		var info: Dictionary = KINDS[kind]
		if rank < int(info["min_rank"]):
			continue
		if bool(info["champion"]) and Contracts.get_titles_held(w).is_empty():
			continue
		kinds.append(kind)
	return kinds


static func find_line(w: Wrestler, kind: String) -> Dictionary:
	for line in get_lines():
		if String(line["wrestler"]) == w.wrestler_name and String(line["kind"]) == kind:
			return line
	return {}


# --- Demand ---------------------------------------------------------------------------------------------------------

## Expected weekly sales of `kind` for `w` (no luck); `weeks_old` is how long the line has run (0 = a new one).
static func get_weekly_demand(w: Wrestler, kind: String, weeks_old: int = 0) -> float:
	var info: Dictionary = KINDS[kind]
	var appeal: float = Contracts.get_merch_appeal(w) / APPEAL_PAR
	var demand: float = float(BASE_WEEKLY.get(GameState.promotion.tier, 15)) * appeal * appeal * float(info["demand"])
	demand *= 1.0 + Storylines.get_merch_surge(w.wrestler_name)
	demand *= clampf(NOVELTY_START - NOVELTY_PER_WEEK * weeks_old, NOVELTY_FLOOR, NOVELTY_START)
	demand *= Budgets.get_demand_multiplier()
	if bool(info["champion"]) and Contracts.get_titles_held(w).is_empty():
		demand *= BELT_AFTER_TITLE
	return demand


static func _weeks_old(line: Dictionary) -> int:
	return int((GameState.get_total_days_elapsed() - int(line["launched_day"])) / 7)


## A batch for `weeks` of a line's expected sales: {"units", "unit_cost", "cost"}.
static func get_batch(w: Wrestler, kind: String, weeks: int, weeks_old: int = 0) -> Dictionary:
	var units: int = maxi(int(ceil(get_weekly_demand(w, kind, weeks_old) * weeks / 10.0)) * 10, MIN_BATCH)
	var unit_cost: float = float(KINDS[kind]["unit_cost"]) * (1.0 - float(BATCH_DISCOUNT.get(weeks, 0.0)))
	return {"units": units, "unit_cost": unit_cost, "cost": int(round(units * unit_cost))}


# --- Launching, restocking, dropping ----------------------------------------------------------------------------------

## Why a line of `kind` for `w` can't be launched ("" if it can).
static func check_launch(w: Wrestler, kind: String, weeks: int) -> String:
	if not GameState.roster.has(w):
		return "Only wrestlers on your roster can have a merch line."
	if not get_allowed_kinds(w).has(kind):
		return "%s can't have a %s line." % [w.wrestler_name, word(kind)]
	if not find_line(w, kind).is_empty():
		return "%s already has a %s line." % [w.wrestler_name, word(kind)]
	if get_lines().size() >= get_max_lines():
		return "You run as many lines as a %s promotion can (%d). Drop one first." % [GameState.promotion.tier.to_lower(), get_max_lines()]
	var cost: int = int(get_batch(w, kind, weeks)["cost"])
	if _state().balance < cost:
		return "The first batch costs %s - more than you have." % UITheme.money(cost)
	return ""


static func launch(w: Wrestler, kind: String, weeks: int) -> String:
	var problem: String = check_launch(w, kind, weeks)
	if problem != "":
		return problem
	var batch: Dictionary = get_batch(w, kind, weeks)
	var state: FinanceState = _state()
	var line: Dictionary = {
		"id": "merch%d" % state.next_merch_id, "wrestler": w.wrestler_name, "kind": kind, "stock": int(batch["units"]),
		"stock_cost": float(batch["unit_cost"]), "price": int(KINDS[kind]["price"]), "launched_day": GameState.get_total_days_elapsed(),
		"sold_total": 0, "revenue_total": 0, "last_week": 0,
	}
	state.next_merch_id += 1
	state.merch_lines.append(line)
	Finances.record_expense("Merch Stock", int(batch["cost"]), "%s %s - %d made" % [w.wrestler_name, word(kind), int(batch["units"])])
	w.morale = mini(w.morale + LAUNCH_MORALE, 100)
	Finances.add_notice("Launched a %s line for %s (%d made)." % [word(kind), w.wrestler_name, int(batch["units"])], true)
	return ""


## Another batch (`weeks` of its current sales) for a line. Returns "" or why not.
static func restock(line_id: String, weeks: int) -> String:
	var line: Dictionary = _find(line_id)
	var w: Wrestler = _wrestler(line)
	if line.is_empty() or w == null:
		return "That line is gone."
	var batch: Dictionary = get_batch(w, String(line["kind"]), weeks, _weeks_old(line))
	if _state().balance < int(batch["cost"]):
		return "That batch costs %s - more than you have." % UITheme.money(int(batch["cost"]))
	# The stock's average cost (for the clearance value) blends the old and the new.
	var total: int = int(line["stock"]) + int(batch["units"])
	line["stock_cost"] = (float(line["stock_cost"]) * int(line["stock"]) + float(batch["unit_cost"]) * int(batch["units"])) / maxf(total, 1.0)
	line["stock"] = total
	Finances.record_expense("Merch Stock", int(batch["cost"]), "%s %s - %d more made" % [w.wrestler_name, word(String(line["kind"])), int(batch["units"])])
	return ""


## Drops a line: what is left is cleared at CLEARANCE_VALUE of its cost.
static func discontinue(line_id: String, reason: String = "") -> void:
	var line: Dictionary = _find(line_id)
	if line.is_empty():
		return
	var recovered: int = int(round(int(line["stock"]) * float(line["stock_cost"]) * CLEARANCE_VALUE))
	if recovered > 0:
		Finances.record_income("Merchandise", recovered, "Clearance - %s %s (%d left)" % [line["wrestler"], word(String(line["kind"])), int(line["stock"])])
	_state().merch_lines.erase(line)
	Finances.add_notice("Dropped the %s %s line%s." % [line["wrestler"], word(String(line["kind"])), (" - " + reason) if reason != "" else ""], false)


static func _find(line_id: String) -> Dictionary:
	for line in get_lines():
		if String(line["id"]) == line_id:
			return line
	return {}


static func _wrestler(line: Dictionary) -> Wrestler:
	if line.is_empty():
		return null
	for w in GameState.roster:
		if w.wrestler_name == String(line["wrestler"]):
			return w
	return null


## Clears the lines of anyone who has left the roster (daily, from GameState.advance_day - until the multi-year stress test of 2026-10-11
## only weekly, so a departed wrestler's line sat on the Merchandise tab for up to a week).
static func clear_departed() -> void:
	if _state() == null:
		return
	for line in get_lines().duplicate():
		if _wrestler(line) == null:
			discontinue(String(line["id"]), "%s has left" % line["wrestler"])


# --- Every Monday --------------------------------------------------------------------------------------------------------

## The week's online sales (see the notes at the top), royalties, sell-outs, and clearing the lines of anyone who has left.
static func weekly_update() -> void:
	if _state() == null:
		return
	clear_departed()
	var revenue: int = 0
	var royalties: int = 0
	for line in get_lines().duplicate():
		var w: Wrestler = _wrestler(line)
		if w == null:
			continue
		var stock: int = int(line["stock"])
		var wanted: int = int(round(get_weekly_demand(w, String(line["kind"]), _weeks_old(line)) * randf_range(0.85, 1.15)))
		var sold: int = mini(stock, wanted)
		line["last_week"] = sold
		if sold <= 0:
			continue
		var earned: int = sold * int(line["price"])
		line["stock"] = stock - sold
		line["sold_total"] = int(line["sold_total"]) + sold
		line["revenue_total"] = int(line["revenue_total"]) + earned
		revenue += earned
		royalties += int(round(earned * w.merch_cut / 100.0))
		if int(line["stock"]) == 0:
			Inbox.post("Finance", "%s's %s has sold out" % [w.wrestler_name, word(String(line["kind"]))],
				"Every %s has gone. Restock it on the Finances screen's Merchandise tab, or the line earns nothing." % word(String(line["kind"])),
				"res://ui/screens/finances_screen.tscn", "soldout:%s:%d" % [line["id"], int(line["sold_total"])])
	if revenue > 0:
		Finances.record_income("Merchandise", revenue, "Online store sales")
	if royalties > 0:
		Finances.record_expense("Royalties", royalties, "Merch royalties (online store)")


# --- Reading ----------------------------------------------------------------------------------------------------------------

## What the unsold stock cost to make.
static func get_stock_value() -> int:
	var total: float = 0.0
	for line in get_lines():
		total += int(line["stock"]) * float(line["stock_cost"])
	return int(round(total))


static func get_last_week_revenue() -> int:
	var total: int = 0
	for line in get_lines():
		total += int(line["last_week"]) * int(line["price"])
	return total


## How many weeks a line's stock lasts at last week's sales (-1 when nothing sold).
static func get_weeks_of_stock(line: Dictionary) -> int:
	var sold: int = int(line["last_week"])
	return int(line["stock"]) / sold if sold > 0 else -1
