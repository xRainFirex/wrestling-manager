extends Resource
class_name FinanceState

## The saved numbers behind the Finances screen: cash, what came in and went
## out (this month, and a history of past months), the TV and sponsor deals,
## and a short record of recent transactions and shows. Held on
## GameState.finances; created by Finances.create_state() and changed only by
## the Finances logic class (simulation/finances.gd).
##
## Money is whole dollars (int). Unlike the Boardroom's confidence values,
## money IS shown to the player as a real number.

## Cash in the bank. Can go negative (the promotion is "in the red").
@export var balance: int = 0

## This month so far, by category: {"Tickets": 12345, ...}. Rolled into
## `months` and reset on the 1st of each month.
@export var month_income: Dictionary = {}
@export var month_expenses: Dictionary = {}

## Finished months, oldest first (last 12):
## {"label": "March 2026", "income": {category: amount}, "expenses": {...},
##  "income_total": int, "expense_total": int, "net": int}
@export var months: Array[Dictionary] = []

## Recent individual transactions, oldest first (last 60):
## {"date": "14 March 2026", "category": String, "description": String,
##  "amount": int}  - positive = money in, negative = money out.
@export var ledger: Array[Dictionary] = []

## What the finance report of each recent show was, oldest first (last 10):
## {"name": String, "type": String, "date": String, "attendance": int,
##  "profit": int}. (The full report is also stored on the Show itself.)
@export var show_reports: Array[Dictionary] = []

## (Phase 77) The cash balance each Monday after wages, oldest first (last BALANCE_WEEKS_KEPT): {"day": int, "balance": int}. Feeds the Home
## screen's 12-week cash graph; empty on an older save until the weeks come round.
@export var weekly_balances: Array[Dictionary] = []

## The TV deals (how many you can hold depends on the promotion's tier - see
## Finances.get_tv_slots). Each deal is one network airing one weekly show:
## {"id": String, "network": String, "show_name": String, "weekday": int (index into
##  GameState.WEEKDAY_NAMES), "fee_per_episode": int, "months_remaining": int,
##  "next_due_day": int (the date of the next episode the network expects),
##  "delivered_due": int (the due date last delivered), "delivered": int, "missed": int}
@export var tv_deals: Array[Dictionary] = []
## Hands out ids for new deals ("tv1", "tv2"...).
@export var next_deal_id: int = 1

## Sponsor deals: {"name": String, "monthly_fee": int, "months_remaining": int}
@export var sponsor_deals: Array[Dictionary] = []

## Production values (see simulation/production.gd): the level, 0-3, of each upgrade: {"lighting": int, "pyro": int, "video": int, "music": int}.
@export var production: Dictionary = {}

## (Phase 105) Loans (see simulation/debt.gd): {"id", "lender", "principal", "owed", "rate" (yearly), "months_left", "payment" (monthly),
## "taken_day"}; the id counter; the month-ends in a row the promotion has been in the red; and whether it has gone into administration.
## Defaulted exports: an older save starts with no loans and a clean record.
@export var loans: Array[Dictionary] = []
@export var next_loan_id: int = 1
@export var months_in_red: int = 0
@export var in_administration: bool = false

## (Phase 106) The spending levers' levels by lever id (Budgets.LEVERS; 0 Minimal - 4 Max, missing = Standard) and the board's wage budget
## (a per-show wage bill; 0 = not set yet - Budgets.get_wage_budget sets it). Defaulted exports.
@export var budgets: Dictionary = {}
@export var wage_budget: int = 0

## (Phase 107) The merchandise lines (see simulation/merch.gd): {"id", "wrestler", "kind" (Merch.KINDS), "stock", "stock_cost" (the
## average a unit cost to make), "price", "launched_day", "sold_total", "revenue_total", "last_week" (units)}, and the id counter.
@export var merch_lines: Array[Dictionary] = []
@export var next_merch_id: int = 1

## (Phase 108) The promotion's own arena ({} = none; else {"name", "size" (Investments.ARENA_SIZES), "seats", "cost", "region",
## "built_day"}) and its own streaming service ({} = none; else {"name", "price", "subscribers", "launched_day", "history" (subscribers
## at each month's end, the last 12)}). See simulation/investments.gd.
@export var arena: Dictionary = {}
@export var streaming: Dictionary = {}

## (Phase 116) Nights networks freed up by dropping a rival's show, offered to you: {"network", "weekday", "from" (the rival),
## "expires_day"} - see Finances.offer_dropped_slot. A defaulted export.
@export var slot_offers: Array[Dictionary] = []

## Deal news ("Sponsor X left"), oldest first (last 10):
## {"date": String, "text": String, "good": bool}
@export var notices: Array[Dictionary] = []
