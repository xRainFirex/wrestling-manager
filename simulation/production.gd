extends RefCounted
class_name Production

## PRODUCTION VALUES - what your shows look and sound like - pure logic, no UI. Four upgrades, each with levels 0-3 (FinanceState.production, {"lighting", "pyro", "video", "music"}):
## Lighting Rig, Pyrotechnics, Video Screens and Sets, and Entrance Music Rights. Each is a CASH SINK: a one-off setup cost for the next level (paid as Production) and a monthly
## upkeep that grows with the level (also Production, booked on the 1st with the overheads). Costs scale with the promotion: they are multiples of what a TV Show costs to
## produce at your tier (Finances TIERS "production").
##
## What they buy:
##  - CROWD: every level adds a little crowd reaction to every match on every show (get_crowd_bonus, up to MAX_CROWD_BONUS stars in all): pyro counts most at a PPV or
##    Main Event, a Web Show gets half of everything.
##  - TV NETWORK STANDARDS: each TV deal has a `required_production` score (Finances._make_tv_deal). Run an episode with a lower score (get_score, the sum of the levels, 0-12)
##    and the network docks the fee (get_tv_factor) and the TV confidence takes a hit; meet the standard and it is happy.
## A new game starts with the production a promotion of your tier needs to meet its starting TV deal (create_starting_levels). You can also scale an upgrade back a level (no refund) to cut the upkeep.

const MAX_LEVEL: int = 3
const MAX_SCORE: int = 12
const MAX_CROWD_BONUS: float = 0.6
## The fee dock per point of shortfall against a network's standard, and the most it can take.
const DOCK_PER_POINT: float = 0.06
const MAX_DOCK: float = 0.30
## Standards by tier (a deal asks this +/- 1).
const TIER_STANDARD: Dictionary = {"Global": 7, "National": 4, "Regional": 2, "Independent": 0}

## `setup`: cost of reaching level 1, 2 and 3, and `upkeep`: the monthly cost at that level, both as multiples of the tier's production cost.
## `crowd`: crowd stars per level. `levels`: what each level is.
const UPGRADES: Dictionary = {
	"lighting": {
		"name": "Lighting Rig", "crowd": 0.06, "setup": [3.0, 8.0, 16.0], "upkeep": [0.05, 0.12, 0.25],
		"levels": ["House lights and a spotlight", "A proper stage lighting rig", "A full arena rig with moving lights"],
		"blurb": "Sets the mood for every match. The cheapest way to make a show look bigger.",
	},
	"pyro": {
		"name": "Pyrotechnics", "crowd": 0.05, "setup": [3.5, 9.0, 18.0], "upkeep": [0.06, 0.15, 0.30],
		"levels": ["Smoke and sparklers", "Flash pots and flame jets", "A full pyro show"],
		"blurb": "Big entrances and bigger finishes. Counts fully at pay-per-views and main events, half elsewhere.",
	},
	"video": {
		"name": "Video Screens and Sets", "crowd": 0.05, "setup": [4.5, 12.0, 24.0], "upkeep": [0.08, 0.19, 0.38],
		"levels": ["A basic screen and backdrop", "An entrance ramp and a big screen", "A full set with a giant video wall"],
		"blurb": "Video packages, an entrance ramp and a set: TV networks care about this most.",
	},
	"music": {
		"name": "Entrance Music Rights", "crowd": 0.04, "setup": [2.5, 6.5, 13.0], "upkeep": [0.04, 0.10, 0.20],
		"levels": ["Royalty-free tracks", "Licensed entrance themes", "Custom themes and the biggest licensed hits"],
		"blurb": "Entrance themes the crowd knows. Cheap next to the rest, and the crowd sings along.",
	},
}
const UPGRADE_ORDER: Array[String] = ["lighting", "pyro", "video", "music"]
const SCORE_WORDS: Array[String] = ["Bare bones", "Basic", "Professional", "Big time", "A spectacle"]


# --- Reading -------------------------------------------------------------------------------------

static func get_level(upgrade_id: String) -> int:
	if GameState.finances == null:
		return 0
	return clampi(int(GameState.finances.production.get(upgrade_id, 0)), 0, MAX_LEVEL)


## The sum of every upgrade's level (0-12).
static func get_score() -> int:
	var score: int = 0
	for upgrade_id in UPGRADE_ORDER:
		score += get_level(upgrade_id)
	return score


static func get_score_word(score: int) -> String:
	return SCORE_WORDS[clampi(int(ceil(score / 3.0)), 0, 4)] if score > 0 else SCORE_WORDS[0]


## What TV Show costs to produce at this promotion's tier: the unit every cost is a multiple of.
static func get_unit() -> float:
	if GameState.promotion == null:
		return 1000.0
	return float(Finances.get_tier(GameState.promotion.tier)["production"])


## One-off cost of moving `upgrade_id` up to `level` (1-3).
static func get_setup_cost(upgrade_id: String, level: int) -> int:
	var costs: Array = UPGRADES[upgrade_id]["setup"]
	return int(round(get_unit() * float(costs[clampi(level, 1, MAX_LEVEL) - 1]) / 10.0) * 10.0)


## Monthly upkeep of `upgrade_id` at `level` (0 = nothing).
static func get_upkeep(upgrade_id: String, level: int) -> int:
	if level <= 0:
		return 0
	var costs: Array = UPGRADES[upgrade_id]["upkeep"]
	return int(round(get_unit() * float(costs[clampi(level, 1, MAX_LEVEL) - 1]) / 10.0) * 10.0)


## Everything the current levels cost to keep up each month.
static func get_monthly_upkeep() -> int:
	var total: int = 0
	for upgrade_id in UPGRADE_ORDER:
		total += get_upkeep(upgrade_id, get_level(upgrade_id))
	return total


## Extra crowd reaction (stars) the production adds to every match of this show.
static func get_crowd_bonus(show: Show) -> float:
	var big: bool = show.show_type == "PPV" or show.show_type == "Main Event"
	var web: bool = show.show_type == "Web Show"
	var bonus: float = 0.0
	for upgrade_id in UPGRADE_ORDER:
		var per_level: float = float(UPGRADES[upgrade_id]["crowd"])
		if upgrade_id == "pyro" and not big:
			per_level *= 0.5
		bonus += per_level * get_level(upgrade_id)
	if web:
		bonus *= 0.5
	return minf(bonus, MAX_CROWD_BONUS)


# --- TV network standards --------------------------------------------------------------------------

## The production score a network asks for (a new deal is given one by Finances._make_tv_deal).
static func make_standard(tier_name: String) -> int:
	var base: int = int(TIER_STANDARD.get(tier_name, 0))
	if base <= 0:
		return 0
	return maxi(base + randi_range(-1, 1), 1)


## The production a promotion of this tier starts with: just enough to satisfy the standard of its starting TV deal.
static func create_starting_levels(tier_name: String) -> Dictionary:
	var levels: Dictionary = {"lighting": 0, "pyro": 0, "video": 0, "music": 0}
	var remaining: int = int(TIER_STANDARD.get(tier_name, 0))
	var order: Array[String] = ["lighting", "video", "pyro", "music"]
	var i: int = 0
	while remaining > 0 and i < 40:
		var upgrade_id: String = order[i % order.size()]
		if int(levels[upgrade_id]) < MAX_LEVEL:
			levels[upgrade_id] = int(levels[upgrade_id]) + 1
			remaining -= 1
		i += 1
	return levels


static func get_required(deal: Dictionary) -> int:
	return int(deal.get("required_production", 0))


## How many points short of a deal's standard the production is (0 if it meets it).
static func get_shortfall(deal: Dictionary) -> int:
	return maxi(get_required(deal) - get_score(), 0)


## What share of the fee a network pays for an episode: 1.0 if the production meets its standard, less for every point short.
static func get_tv_factor(deal: Dictionary) -> float:
	return 1.0 - minf(get_shortfall(deal) * DOCK_PER_POINT, MAX_DOCK)


# --- Upgrading ---------------------------------------------------------------------------------------

## "" if this upgrade could go up a level now, or why not.
static func check_can_upgrade(upgrade_id: String) -> String:
	if not UPGRADES.has(upgrade_id):
		return "Pick an upgrade."
	if get_level(upgrade_id) >= MAX_LEVEL:
		return "%s is already as good as it gets." % UPGRADES[upgrade_id]["name"]
	var cost: int = get_setup_cost(upgrade_id, get_level(upgrade_id) + 1)
	if GameState.finances.balance < cost:
		return "You can't afford the %s." % UITheme.money(cost)
	return ""


## Pays for the next level. Returns "" or the reason it can't be done.
static func upgrade(upgrade_id: String) -> String:
	var problem: String = check_can_upgrade(upgrade_id)
	if problem != "":
		return problem
	var level: int = get_level(upgrade_id) + 1
	Finances.record_expense("Production", get_setup_cost(upgrade_id, level), "%s - %s" % [UPGRADES[upgrade_id]["name"], UPGRADES[upgrade_id]["levels"][level - 1]])
	GameState.finances.production[upgrade_id] = level
	return ""


## Drops an upgrade a level to save the upkeep (no refund). Returns "" or the reason it can't be done.
static func scale_back(upgrade_id: String) -> String:
	if not UPGRADES.has(upgrade_id) or get_level(upgrade_id) <= 0:
		return "There is nothing to scale back."
	GameState.finances.production[upgrade_id] = get_level(upgrade_id) - 1
	return ""


## Every 1st of the month: the network that is being short-changed on production says so.
static func monthly_update() -> void:
	for deal in GameState.finances.tv_deals:
		var shortfall: int = get_shortfall(deal)
		if shortfall > 0:
			Inbox.post("Finance", "%s is unhappy with the production" % deal["network"],
				"%s expects production values of %d for %s and yours are %d, so the network docks %d%% of the fee for every episode. Spend on lighting, video and pyro (Finances -> Production) to meet the standard." % [
					deal["network"], get_required(deal), deal["show_name"], get_score(), int(round((1.0 - get_tv_factor(deal)) * 100.0))],
				"res://ui/screens/finances_screen.tscn", "production:%s:%d" % [deal["id"], GameState.current_year * 12 + GameState.current_month])
