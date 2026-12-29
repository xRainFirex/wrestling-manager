extends RefCounted
class_name Investments

## (Phase 108) BIG INVESTMENTS - pure logic, no UI. Two things a promotion with money can buy, on GameState.finances (FinanceState.arena,
## streaming); the Finances screen's Investments tab shows them. Monthly costs and income come from monthly_update (from
## Finances.monthly_update, before tax).
##
## - YOUR OWN ARENA (build_arena): one, in your home territory, in one of ARENA_SIZES (seats = the tier's TV Show crowd x the size). It
##   costs its seats x the tier's hire rate x ARENA_COST_SHOWS - about that many shows' venue hire - up front ("Facilities"), then
##   ARENA_UPKEEP of that a month ("Facilities"), and earns ARENA_RENTAL of it a month renting it out ("Venue Rental"). It is a named venue
##   (Market.get_named_venues adds it - get_arena_venue) with no hire fee, so you book it from any venue picker in your home territory.
##   Selling it (sell_arena) returns ARENA_RESALE of what it cost.
## - YOUR OWN STREAMING SERVICE (launch_streaming): a launch cost (STREAMING_LAUNCH by tier, "Facilities") and a monthly price you set
##   (PRICES). Every month its subscribers move STREAMING_GROWTH of the way to a target - STREAMING_SUBS for the tier x (0.3 + 0.7 x fan
##   confidence) x the quality of last month's shows (around 3 stars is par) x (PRICE_REF / price) ^ PRICE_ELASTICITY - and pay the price
##   ("Streaming" income); running it costs STREAMING_BASE_COST a month plus STREAMING_COST_PER_SUB per subscriber ("Production"). Closing
##   it (close_streaming) loses the subscribers and the launch cost.

const ARENA_SIZES: Dictionary = {
	"Arena": {"seats": 1.2, "prestige": 60},
	"Grand Arena": {"seats": 2.5, "prestige": 72},
}
const ARENA_SIZE_ORDER: Array[String] = ["Arena", "Grand Arena"]
const ARENA_COST_SHOWS: float = 100.0
const ARENA_UPKEEP: float = 0.005
const ARENA_RENTAL: float = 0.003
const ARENA_RESALE: float = 0.7

const STREAMING_LAUNCH: Dictionary = {"Global": 5000000, "National": 800000, "Regional": 120000, "Independent": 20000}
## (Tuned so a service at par pays its launch back in a year and a half or so, counting the months it takes to grow.)
const STREAMING_SUBS: Dictionary = {"Global": 150000, "National": 25000, "Regional": 3000, "Independent": 500}
const STREAMING_BASE_COST: Dictionary = {"Global": 250000, "National": 40000, "Regional": 6000, "Independent": 1000}
const STREAMING_COST_PER_SUB: float = 0.6
const STREAMING_GROWTH: float = 0.18
const PRICES: Array[float] = [4.99, 7.99, 9.99, 14.99]
const PRICE_REF: float = 7.99
const PRICE_ELASTICITY: float = 1.3
const SUBS_HISTORY_KEPT: int = 12


static func _state() -> FinanceState:
	return GameState.finances


static func _tier() -> String:
	return GameState.promotion.tier if GameState.promotion != null else "Regional"


# --- The arena ---------------------------------------------------------------------------------------------------------

static func has_arena() -> bool:
	return _state() != null and not _state().arena.is_empty()


static func get_arena_seats(size: String) -> int:
	return int(round(Finances.get_capacity("TV Show") * float(ARENA_SIZES[size]["seats"]) / 100.0)) * 100


static func get_arena_cost(size: String) -> int:
	var rate: float = float(Finances.get_tier(_tier())["venue_per_seat"])
	return int(round(get_arena_seats(size) * rate * ARENA_COST_SHOWS / 1000.0)) * 1000


static func get_arena_upkeep() -> int:
	return int(round(int(_state().arena.get("cost", 0)) * ARENA_UPKEEP)) if has_arena() else 0


static func get_arena_rental() -> int:
	return int(round(int(_state().arena.get("cost", 0)) * ARENA_RENTAL)) if has_arena() else 0


static func check_arena(size: String) -> String:
	if has_arena():
		return "You already own an arena."
	if not ARENA_SIZES.has(size):
		return "Pick a size."
	if _state().balance < get_arena_cost(size):
		return "Building it costs %s - more than you have." % UITheme.money(get_arena_cost(size))
	return ""


static func build_arena(size: String, arena_name: String) -> String:
	var problem: String = check_arena(size)
	if problem != "":
		return problem
	var cleaned: String = arena_name.strip_edges()
	if cleaned == "":
		cleaned = "%s Arena" % GameState.promotion.abbreviation
	var cost: int = get_arena_cost(size)
	_state().arena = {"name": cleaned, "size": size, "seats": get_arena_seats(size), "cost": cost, "region": Market.get_home_region(),
		"built_day": GameState.get_total_days_elapsed()}
	Finances.record_expense("Facilities", cost, "Built %s (%s seats)" % [cleaned, UITheme.number(get_arena_seats(size))])
	Finances.add_notice("Built %s in %s." % [cleaned, Market.get_home_region()], true)
	Career.journal("Built the promotion's own arena, %s." % cleaned)
	Boardroom.record_boost("venues", 5, "The promotion has built its own arena.")
	return ""


## Sells the arena: ARENA_RESALE of its cost comes back (not income - a sale of an asset), and shows booked into it go back to a generic
## venue.
static func sell_arena() -> void:
	if not has_arena():
		return
	var arena: Dictionary = _state().arena
	var back: int = int(round(int(arena["cost"]) * ARENA_RESALE))
	Finances.move_capital(back, "Sold %s" % arena["name"])
	for show in GameState.events:
		if not show.is_completed and show.venue_name == String(arena["name"]):
			show.venue_name = ""
	Finances.add_notice("Sold %s for %s." % [arena["name"], UITheme.money(back)], false)
	_state().arena = {}


## The arena as a named venue (Market.NAMED_VENUES' shape, with "owned": true), or {}.
static func get_arena_venue() -> Dictionary:
	if not has_arena():
		return {}
	var arena: Dictionary = _state().arena
	return {"name": String(arena["name"]), "region": String(arena["region"]), "capacity": int(arena["seats"]), "hire_per_seat": 0.0,
		"prestige": int(ARENA_SIZES.get(String(arena["size"]), ARENA_SIZES["Arena"])["prestige"]), "styles": [], "owned": true}


# --- The streaming service ------------------------------------------------------------------------------------------------

static func has_streaming() -> bool:
	return _state() != null and not _state().streaming.is_empty()


static func get_launch_cost() -> int:
	return int(STREAMING_LAUNCH.get(_tier(), 120000))


static func check_streaming() -> String:
	if has_streaming():
		return "You already run a streaming service."
	if _state().balance < get_launch_cost():
		return "Launching one costs %s - more than you have." % UITheme.money(get_launch_cost())
	return ""


static func launch_streaming(service_name: String, price: float) -> String:
	var problem: String = check_streaming()
	if problem != "":
		return problem
	var cleaned: String = service_name.strip_edges()
	if cleaned == "":
		cleaned = "%s Network" % GameState.promotion.abbreviation
	_state().streaming = {"name": cleaned, "price": price, "subscribers": 0, "launched_day": GameState.get_total_days_elapsed(), "history": []}
	Finances.record_expense("Facilities", get_launch_cost(), "Launched %s" % cleaned)
	Finances.add_notice("Launched %s at %s a month." % [cleaned, _price_text(price)], true)
	Career.journal("Launched the promotion's own streaming service, %s." % cleaned)
	return ""


static func set_price(price: float) -> void:
	if has_streaming():
		_state().streaming["price"] = price


static func close_streaming() -> void:
	if not has_streaming():
		return
	Finances.add_notice("Closed %s (%s subscribers)." % [_state().streaming["name"], UITheme.number(int(_state().streaming["subscribers"]))], false)
	_state().streaming = {}


## Where its subscribers are heading this month (see the notes at the top).
static func get_subscriber_target(price: float = -1.0) -> int:
	var at: float = float(_state().streaming.get("price", PRICE_REF)) if price < 0.0 else price
	var fans: float = float(GameState.boardroom.confidence["fans"]) / 100.0 if GameState.boardroom != null else 0.5
	var quality: float = 1.0
	if GameState.boardroom != null and not GameState.boardroom.show_ratings.is_empty():
		quality = clampf(Boardroom.average(GameState.boardroom.show_ratings) / 3.0, 0.5, 1.5)
	var target: float = float(STREAMING_SUBS.get(_tier(), 15000)) * (0.3 + 0.7 * fans) * quality * pow(PRICE_REF / maxf(at, 0.99), PRICE_ELASTICITY)
	return int(round(target))


static func get_streaming_cost() -> int:
	if not has_streaming():
		return 0
	return int(STREAMING_BASE_COST.get(_tier(), 6000)) + int(round(int(_state().streaming["subscribers"]) * STREAMING_COST_PER_SUB))


static func get_streaming_revenue() -> int:
	if not has_streaming():
		return 0
	return int(round(int(_state().streaming["subscribers"]) * float(_state().streaming["price"])))


static func _price_text(price: float) -> String:
	return "$%.2f" % price


# --- The 1st of the month ---------------------------------------------------------------------------------------------------

static func monthly_update() -> void:
	if _state() == null:
		return
	if has_arena():
		var arena: Dictionary = _state().arena
		Finances.record_expense("Facilities", get_arena_upkeep(), "%s - upkeep" % arena["name"])
		Finances.record_income("Venue Rental", get_arena_rental(), "%s - rented out for other events" % arena["name"])
	if has_streaming():
		var service: Dictionary = _state().streaming
		# Last month's subscribers pay, then the count moves towards the target.
		Finances.record_income("Streaming", get_streaming_revenue(), "%s - %s subscribers" % [service["name"], UITheme.number(int(service["subscribers"]))])
		Finances.record_expense("Production", get_streaming_cost(), "%s - running costs" % service["name"])
		var subs: int = int(service["subscribers"])
		var target: int = get_subscriber_target()
		service["subscribers"] = maxi(subs + int(round((target - subs) * STREAMING_GROWTH * randf_range(0.8, 1.2))), 0)
		var history: Array = service["history"]
		history.append(int(service["subscribers"]))
		while history.size() > SUBS_HISTORY_KEPT:
			history.pop_front()
