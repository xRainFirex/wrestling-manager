extends RefCounted
class_name Market

## WHERE and HOW OFTEN the promotion performs - pure logic, no UI. Three ideas:
##
## - REGIONS and VENUES. A show is held in a region (the promotion's HOME region, or away)
##   and in a venue of some size. How well known you are in a region (region reputation,
##   GameState.region_reputation) decides how many people come; an away show costs travel. A bigger venue only
##   fills if demand is there - the crowd you can draw is worked out first, then capped by the seats.
## - SATURATION. Too many shows in one region in a short time and the crowds get tired of you (fewer tickets);
##   a quiet region is hungry (a few more). Worked out from the calendar, not stored: see get_load().
## - FLAGSHIP events. A PPV or Main Event you mark as your big event sells more and pays more, but the
##   locker room expects its top stars on it, and the board, fans and sponsors expect it to deliver.
##
## - (Phase 60) NAMED VENUES. Besides the generic sizes (VENUES), a show can be held in a named venue of its region (NAMED_VENUES, plus a
##   mod's venues.json - Promotion.custom_venues; Show.venue_name): its own seats (absolute - a stadium is a stadium whatever your size, so
##   only a hot card fills it), hire cost per seat, PRESTIGE (a famous building sells a few more tickets - get_prestige_multiplier) and a
##   STYLE AFFINITY (a matching match gets a hotter crowd - get_venue_crowd_bonus: a smoky ballroom loves a brawl). The names are invented;
##   real arenas can come from a mod. And a MARKET HEAT (get_market_heat) that Finances' ticket tiers read: how much a region will pay.
##
## - (Phase 95) WORLD TERRITORIES. The six old regions became fourteen territories around the world (REGIONS), each with a CULTURE: the
##   in-ring styles its crowd loves ("styles" - a match worked in them gets up to CULTURE_BONUS_FULL crowd stars, get_culture_crowd_bonus)
##   and one it is cold to ("cold" - a match mostly worked in it loses CULTURE_PENALTY, unless you are a Global or National promotion whose
##   product the whole world knows). Travel and a little of the crowd scale with DISTANCE from your home territory (get_distance - the
##   territories sit on a flat world map, "at"), so a trip across the Pacific costs more than one across the state line.
## - (Phase 95) MARKET SHARE (get_market_share): who owns each territory, worked out fresh every time (nothing stored but the rivals' lost
##   ground): your reputation there, the shows you ran there in the last SHARE_WINDOW_DAYS, TV deals that reach it and being headquartered
##   there, against each rival's fan base, TV reach and home turf, and the local independents. A good show (after_show) chips away at the
##   rivals there (Rival.territory_losses, which grows back monthly). The Events screen's Market tab draws it all on a WorldMapView.
## - Old saves and mods still say "Northeast", "Overseas"...: LEGACY_REGIONS maps them, and upgrade_legacy_regions renames them on load.
##
## Called from: Finances.calc_attendance / record_show (pull, saturation, venue, travel, flagship), the event
## screen's _run_show() (after_show, get_culture_crowd_bonus), GameState.advance_day() (monthly_update), GameState.load (upgrade_legacy_regions),
## and the Events screen (popup, Market tab) and the event page (Venue and Market card).

## (Phase 95) The world's territories. group: the part of the world (the map's legend and TV reach); at: where it sits on the world map (an
## equirectangular 1000x500 map - x from longitude, y from latitude; distances between territories come from it); styles: the in-ring
## styles (MatchEngine.STYLES) its crowd loves, and "flavour" what that looks like in words; cold: a style it has no time for; size: how much
## show the market can take (a multiplier on APPETITE); indies: how strong the local independent scene is (its share of the market);
## scout: the scouting territory (Scouting.TERRITORY_LABELS) that covers it ("" = none yet).
const REGIONS: Dictionary = {
	"US East Coast": {"group": "North America", "at": Vector2(289, 142), "styles": ["hardcore", "brawling"], "flavour": "Hardcore and sports entertainment",
		"cold": "submission", "size": 1.2, "indies": 0.45, "scout": "anglo"},
	"US Midwest": {"group": "North America", "at": Vector2(250, 133), "styles": ["technical", "powerhouse"], "flavour": "Blue-collar technical wrestling",
		"cold": "high_flying", "size": 1.0, "indies": 0.4, "scout": "anglo"},
	"US South": {"group": "North America", "at": Vector2(248, 163), "styles": ["brawling", "powerhouse"], "flavour": "Southern rasslin' - brawls and big men",
		"cold": "submission", "size": 1.1, "indies": 0.45, "scout": "anglo"},
	"US West Coast": {"group": "North America", "at": Vector2(165, 145), "styles": ["high_flying", "technical"], "flavour": "Fast-paced indie spectacle",
		"cold": "powerhouse", "size": 1.1, "indies": 0.5, "scout": "anglo"},
	"Canada": {"group": "North America", "at": Vector2(222, 90), "styles": ["technical", "submission"], "flavour": "Hard-nosed technical wrestling",
		"cold": "hardcore", "size": 0.8, "indies": 0.4, "scout": "anglo"},
	"Mexico & Central America": {"group": "North America", "at": Vector2(222, 198), "styles": ["high_flying", "submission"], "flavour": "Lucha libre - flyers and llaves",
		"cold": "powerhouse", "size": 1.0, "indies": 0.7, "scout": "latino"},
	"UK & Ireland": {"group": "Europe & Africa", "at": Vector2(486, 97), "styles": ["technical", "brawling"], "flavour": "World of Sport technique and pub brawls",
		"cold": "powerhouse", "size": 0.9, "indies": 0.55, "scout": "anglo"},
	"Continental Europe": {"group": "Europe & Africa", "at": Vector2(555, 105), "styles": ["technical", "submission"], "flavour": "Catch wrestling and mat technique",
		"cold": "hardcore", "size": 0.9, "indies": 0.55, "scout": "german"},
	"Middle East & North Africa": {"group": "Europe & Africa", "at": Vector2(570, 168), "styles": ["powerhouse", "brawling"], "flavour": "Big-event spectacle and power",
		"cold": "hardcore", "size": 0.6, "indies": 0.25, "scout": ""},
	"Sub-Saharan Africa": {"group": "Europe & Africa", "at": Vector2(560, 262), "styles": ["powerhouse", "high_flying"], "flavour": "Athletic power and flying",
		"cold": "submission", "size": 0.5, "indies": 0.35, "scout": ""},
	"Japan": {"group": "Asia & Oceania", "at": Vector2(882, 147), "styles": ["technical", "powerhouse"], "flavour": "Strong style - stiff, technical, fighting spirit",
		"cold": "hardcore", "size": 1.1, "indies": 0.6, "scout": "japanese"},
	"Rest of Asia": {"group": "Asia & Oceania", "at": Vector2(760, 150), "styles": ["high_flying", "technical"], "flavour": "Young, fast-growing and acrobatic",
		"cold": "submission", "size": 0.8, "indies": 0.4, "scout": "japanese"},
	"Australia & New Zealand": {"group": "Asia & Oceania", "at": Vector2(912, 322), "styles": ["brawling", "hardcore"], "flavour": "Rough-and-tumble brawling",
		"cold": "submission", "size": 0.6, "indies": 0.45, "scout": "anglo"},
	"South America": {"group": "Asia & Oceania", "at": Vector2(330, 300), "styles": ["high_flying", "brawling"], "flavour": "Passionate crowds, flyers and fighters",
		"cold": "technical", "size": 0.8, "indies": 0.6, "scout": "latino"},
}
## The groups in map-legend order (the prompt's grouping: South America sits with Asia & Oceania as the "rest of the world" circuit).
const REGION_GROUPS: Array[String] = ["North America", "Europe & Africa", "Asia & Oceania"]
## Where a new promotion can start (nobody starts abroad - the game's world is built round an American promotion).
const STARTING_REGIONS: Array[String] = ["US East Coast", "US Midwest", "US South", "US West Coast"]
## (Phase 95) The six regions before phase 95 -> the territory they became (old saves and mods).
const LEGACY_REGIONS: Dictionary = {
	"Northeast": "US East Coast", "Southeast": "US South", "Midwest": "US Midwest", "Southwest": "US South", "West Coast": "US West Coast",
	"Overseas": "Japan",
}
## (Phase 95) Where a wrestler of each nationality lives, if not in the USA (see Contracts.ensure_travel_profile, Career.get_home_region).
const NATIONALITY_REGIONS: Dictionary = {
	"Argentine": "South America", "Brazilian": "South America", "Australian": "Australia & New Zealand", "New Zealander": "Australia & New Zealand",
	"British": "UK & Ireland", "Scottish": "UK & Ireland", "Welsh": "UK & Ireland", "Irish": "UK & Ireland", "Canadian": "Canada",
	"Chinese": "Rest of Asia", "Filipino": "Rest of Asia", "Indian": "Rest of Asia", "Korean": "Rest of Asia", "Japanese": "Japan",
	"Dutch": "Continental Europe", "French": "Continental Europe", "German": "Continental Europe", "Italian": "Continental Europe",
	"Polish": "Continental Europe", "Russian": "Continental Europe", "Spanish": "Continental Europe", "Swedish": "Continental Europe",
	"Jamaican": "Mexico & Central America", "Mexican": "Mexico & Central America", "Puerto Rican": "Mexico & Central America",
	"Nigerian": "Sub-Saharan Africa", "South African": "Sub-Saharan Africa",
	# (Phase 99) Nationalities added for the world talent market.
	"Egyptian": "Middle East & North Africa", "Moroccan": "Middle East & North Africa", "Saudi": "Middle East & North Africa",
	"Ghanaian": "Sub-Saharan Africa",
}
## (Phase 95) The world map's width: an east-west distance is measured the short way round (x wraps).
const MAP_WIDTH: float = 1000.0
## An away show's travel factor is 1 + distance / TRAVEL_DISTANCE_SCALE (coast to coast ~1.3, across an ocean ~2-3), at most TRAVEL_MAX.
const TRAVEL_DISTANCE_SCALE: float = 400.0
const TRAVEL_MAX: float = 3.5
## Far from home fewer people know the product: up to this fraction of the crowd is lost at DRAW_LOSS_DISTANCE or further, by tier
## (a Global promotion is known everywhere).
const DISTANCE_DRAW_LOSS: Dictionary = {"Global": 0.0, "National": 0.05, "Regional": 0.12, "Independent": 0.18}
const DRAW_LOSS_DISTANCE: float = 500.0
## (Phase 95) Cultural taste: crowd stars when most of a match's workers' best style is one the territory loves (half if only some are), and
## the stars lost when most of them work the style it is cold to - forgiven for these tiers, whose product the whole world knows.
const CULTURE_BONUS_FULL: float = 0.2
const CULTURE_BONUS_PART: float = 0.1
const CULTURE_PENALTY: float = 0.1
const CULTURE_EXEMPT_TIERS: Array[String] = ["Global", "National"]

## Region reputation a new game starts with, by tier: at home, and everywhere else.
## (Regional 60 and Independent 45 until 2026-10-11 - see Finances.SMALL_TIER_BASE_FILL: a small promotion is known at home or it is nothing.)
const HOME_REPUTATION: Dictionary = {"Global": 85, "National": 70, "Regional": 70, "Independent": 60}
const AWAY_REPUTATION: Dictionary = {"Global": 30, "National": 18, "Regional": 10, "Independent": 5}
## Region reputation turns into a crowd multiplier: PULL_BASE + PULL_SPAN * reputation / 100.
const PULL_BASE: float = 0.6
const PULL_SPAN: float = 0.55
## An away show costs this fraction of a show's production, times the region's travel factor.
const TRAVEL_FRACTION: float = 0.15
## Region reputation fades by 1 a month if you haven't run a show there for this many days (home: 1.5x as long).
const REPUTATION_DECAY_DAYS: int = 60

## Venue sizes. capacity: seats compared with the usual venue for that kind of show (1.0);
## cost: hire cost per seat compared with the usual.
const VENUES: Dictionary = {
	"Community Hall": {"capacity": 0.4, "cost": 0.7, "blurb": "Small and cheap. Easy to sell out."},
	"Arena": {"capacity": 1.0, "cost": 1.0, "blurb": "The usual venue for your size of promotion."},
	"Large Arena": {"capacity": 1.5, "cost": 1.2, "blurb": "Room for a hot crowd - but only a hot card fills it."},
	"Stadium": {"capacity": 2.5, "cost": 1.5, "blurb": "For a flagship event. Anything less rattles around in it."},
}
const DEFAULT_VENUE: String = "Arena"

## Named venues (phase 60): invented or parody buildings - never real, trademarked names (a mod's venues.json can add real ones).
## capacity: seats. hire_per_seat: hire cost per seat ($). prestige: 0-100 (50 = no effect). styles: in-ring styles (MatchEngine.STYLES)
## the crowd there loves.
const NAMED_VENUES: Array[Dictionary] = [
	{"name": "Manhattan Garden", "region": "US East Coast", "capacity": 19500, "hire_per_seat": 6.5, "prestige": 95, "styles": []},
	{"name": "The Grand Ballroom", "region": "US East Coast", "capacity": 1400, "hire_per_seat": 3.0, "prestige": 70, "styles": ["hardcore", "brawling"]},
	{"name": "Liberty Hall", "region": "US East Coast", "capacity": 3500, "hire_per_seat": 4.0, "prestige": 55, "styles": ["technical"]},
	{"name": "Peachtree Coliseum", "region": "US South", "capacity": 12000, "hire_per_seat": 5.0, "prestige": 70, "styles": []},
	{"name": "Gulf Coast Armory", "region": "US South", "capacity": 2200, "hire_per_seat": 3.2, "prestige": 45, "styles": ["brawling", "hardcore"]},
	{"name": "Sunshine Sportatorium", "region": "US South", "capacity": 6000, "hire_per_seat": 4.0, "prestige": 60, "styles": ["brawling"]},
	{"name": "Lakefront Pavilion", "region": "US Midwest", "capacity": 8500, "hire_per_seat": 4.5, "prestige": 65, "styles": ["technical"]},
	{"name": "Steel City Civic Arena", "region": "US Midwest", "capacity": 16000, "hire_per_seat": 5.5, "prestige": 75, "styles": ["powerhouse"]},
	{"name": "The Rust Belt Warehouse", "region": "US Midwest", "capacity": 900, "hire_per_seat": 2.5, "prestige": 50, "styles": ["hardcore", "brawling"]},
	{"name": "Lone Star Dome", "region": "US South", "capacity": 45000, "hire_per_seat": 7.0, "prestige": 85, "styles": []},
	{"name": "Desert Sands Amphitheater", "region": "US West Coast", "capacity": 7000, "hire_per_seat": 4.2, "prestige": 55, "styles": ["high_flying"]},
	{"name": "Sunset Strip Hall", "region": "US West Coast", "capacity": 4000, "hire_per_seat": 4.2, "prestige": 65, "styles": ["high_flying"]},
	{"name": "Bay City Forum", "region": "US West Coast", "capacity": 17000, "hire_per_seat": 6.0, "prestige": 80, "styles": []},
	{"name": "Tokyo Superdome", "region": "Japan", "capacity": 55000, "hire_per_seat": 8.0, "prestige": 95, "styles": ["technical", "high_flying"]},
	{"name": "Osaka Prefectural Hall", "region": "Japan", "capacity": 5500, "hire_per_seat": 4.5, "prestige": 70, "styles": ["technical", "submission"]},
	{"name": "Clyde Waterfront Arena", "region": "UK & Ireland", "capacity": 13000, "hire_per_seat": 5.5, "prestige": 75, "styles": ["brawling"]},
	{"name": "Coliseo Capital", "region": "Mexico & Central America", "capacity": 8000, "hire_per_seat": 4.0, "prestige": 75, "styles": ["high_flying"]},
	# (Phase 95) The new territories' buildings - invented, like the rest.
	{"name": "Lakeshore Gardens", "region": "Canada", "capacity": 15000, "hire_per_seat": 5.5, "prestige": 80, "styles": ["technical"]},
	{"name": "Prairie Stampede Pavilion", "region": "Canada", "capacity": 3000, "hire_per_seat": 3.2, "prestige": 60, "styles": ["technical", "submission"]},
	{"name": "Arena Laguna", "region": "Mexico & Central America", "capacity": 2500, "hire_per_seat": 2.5, "prestige": 65, "styles": ["high_flying", "submission"]},
	{"name": "Thameside Arena", "region": "UK & Ireland", "capacity": 20000, "hire_per_seat": 6.5, "prestige": 85, "styles": []},
	{"name": "The Seaside Winter Gardens", "region": "UK & Ireland", "capacity": 2000, "hire_per_seat": 3.0, "prestige": 70, "styles": ["technical"]},
	{"name": "Rhine Valley Halle", "region": "Continental Europe", "capacity": 6000, "hire_per_seat": 4.2, "prestige": 60, "styles": ["technical", "submission"]},
	{"name": "Palais des Lutteurs", "region": "Continental Europe", "capacity": 12000, "hire_per_seat": 5.0, "prestige": 70, "styles": []},
	{"name": "Desert Crown Stadium", "region": "Middle East & North Africa", "capacity": 60000, "hire_per_seat": 9.0, "prestige": 80, "styles": ["powerhouse"]},
	{"name": "Casbah Sports Hall", "region": "Middle East & North Africa", "capacity": 4500, "hire_per_seat": 3.0, "prestige": 45, "styles": ["brawling"]},
	{"name": "Highveld Dome", "region": "Sub-Saharan Africa", "capacity": 18000, "hire_per_seat": 4.5, "prestige": 65, "styles": ["powerhouse"]},
	{"name": "Lagos Lagoon Arena", "region": "Sub-Saharan Africa", "capacity": 5000, "hire_per_seat": 2.8, "prestige": 50, "styles": ["high_flying"]},
	{"name": "Harbourfront Hall", "region": "Japan", "capacity": 1800, "hire_per_seat": 3.5, "prestige": 75, "styles": ["technical", "powerhouse"]},
	{"name": "Marina Bay Arena", "region": "Rest of Asia", "capacity": 10000, "hire_per_seat": 5.0, "prestige": 65, "styles": ["high_flying"]},
	{"name": "Manila Coliseo Grande", "region": "Rest of Asia", "capacity": 16000, "hire_per_seat": 3.8, "prestige": 70, "styles": []},
	{"name": "Harbour Bridge Arena", "region": "Australia & New Zealand", "capacity": 21000, "hire_per_seat": 6.0, "prestige": 75, "styles": []},
	{"name": "The Outback Shed", "region": "Australia & New Zealand", "capacity": 1200, "hire_per_seat": 2.4, "prestige": 50, "styles": ["brawling", "hardcore"]},
	{"name": "Estadio del Sur", "region": "South America", "capacity": 30000, "hire_per_seat": 4.5, "prestige": 70, "styles": ["high_flying"]},
	{"name": "Gimnasio Popular", "region": "South America", "capacity": 3000, "hire_per_seat": 2.2, "prestige": 55, "styles": ["brawling"]},
]
## Prestige: a 100-prestige building sells PRESTIGE_SPAN more tickets than a 50 one (and a 0 one that much fewer).
const PRESTIGE_SPAN: float = 0.2
## Style affinity: crowd stars for a match whose wrestlers mostly work a style the venue loves (half as much if only some do).
const VENUE_STYLE_BONUS: float = 0.25

## SATURATION. Each show in a region in the last WINDOW_DAYS adds its weight to that region's load; the load
## compared with what the tier's market can absorb (APPETITE) gives the level.
const WINDOW_DAYS: int = 28
const LOAD_WEIGHTS: Dictionary = {"House Show": 1.0, "TV Show": 0.6, "Web Show": 0.3, "PPV": 2.0, "Main Event": 1.5}
const DEFAULT_LOAD_WEIGHT: float = 1.0
const APPETITE: Dictionary = {"Global": 12.0, "National": 9.0, "Regional": 7.0, "Independent": 5.0}
const FRESH_BELOW: float = 0.4
const BUSY_ABOVE: float = 0.85
const OVERSATURATED_ABOVE: float = 1.15
const FRESH_BONUS: float = 1.05
## Above BUSY_ABOVE each extra 1.0 of load-over-appetite costs this fraction of the crowd, up to MAX_SATURATION_LOSS.
const SATURATION_SLOPE: float = 0.45
const MAX_SATURATION_LOSS: float = 0.35

## FLAGSHIP events.
const FLAGSHIP_TYPES: Array[String] = ["PPV", "Main Event"]
const FLAGSHIP_SPACING: int = 60           # days between flagships
const FLAGSHIP_DEMAND: float = 1.35        # crowd multiplier
const FLAGSHIP_PRICE: float = 1.25         # ticket price
const FLAGSHIP_PPV: float = 1.4            # pay-per-view buys
const FLAGSHIP_MERCH: float = 1.3
const FLAGSHIP_PRODUCTION: float = 1.25    # staging cost
const TOP_STAR_COUNT: int = 5              # the stars the locker room expects on it
const TOP_STAR_MIN_POPULARITY: int = 55
const FLAGSHIP_GREAT: float = 4.0          # average stars that count as delivering
const FLAGSHIP_FLOP: float = 3.0           # ... and as a flop


# --- Regions ---------------------------------------------------------------------------------

static func get_home_region() -> String:
	if GameState.promotion == null or normalize_region(GameState.promotion.home_region) == "":
		return "US Midwest"
	return normalize_region(GameState.promotion.home_region)


## (Phase 101) The name bank a promotion based in `region` mostly signs from (its "scout" bank), or "" for a US territory or an unknown
## one - an American promotion keeps the usual worldwide mix. A database promotion in Japan or Mexico is mostly local.
static func get_local_bank(region: String) -> String:
	var clean: String = normalize_region(region)
	if clean == "" or STARTING_REGIONS.has(clean):
		return ""
	return String(REGIONS[clean].get("scout", ""))


static func pick_home_region() -> String:
	return STARTING_REGIONS[randi() % STARTING_REGIONS.size()]


## (Phase 95) A region's current name: itself if it is a territory, the territory an old region became (LEGACY_REGIONS), or "" if unknown.
static func normalize_region(region: String) -> String:
	if REGIONS.has(region):
		return region
	return String(LEGACY_REGIONS.get(region, ""))


## (Phase 95) The territory a wrestler of `nationality` lives in outside the USA ("" for an American - they live in a US territory).
static func get_region_for_nationality(nationality: String) -> String:
	return String(NATIONALITY_REGIONS.get(nationality, ""))


## (Phase 95) The part of the world a territory is in ("" if unknown).
static func get_group(region: String) -> String:
	return String(REGIONS.get(region, {}).get("group", ""))


## (Phase 95) The territories in the same part of the world as `region` (itself included).
static func get_group_regions(region: String) -> Array[String]:
	var found: Array[String] = []
	var group: String = get_group(region)
	for other in REGIONS:
		if get_group(other) == group:
			found.append(other)
	return found


## (Phase 95) How far apart two territories are on the world map (east-west the short way round).
static func get_distance(from_region: String, to_region: String) -> float:
	if not REGIONS.has(from_region) or not REGIONS.has(to_region):
		return 0.0
	var a: Vector2 = REGIONS[from_region]["at"]
	var b: Vector2 = REGIONS[to_region]["at"]
	var dx: float = absf(a.x - b.x)
	dx = minf(dx, MAP_WIDTH - dx)
	return Vector2(dx, a.y - b.y).length()


## (Phase 95) What an away show's travel costs, as a multiplier (0 at home): 1 + distance / TRAVEL_DISTANCE_SCALE, at most TRAVEL_MAX.
static func get_travel_factor(region: String) -> float:
	var home: String = get_home_region()
	if region == home:
		return 0.0
	return minf(1.0 + get_distance(home, region) / TRAVEL_DISTANCE_SCALE, TRAVEL_MAX)


## (Phase 95) The crowd multiplier for how far from home a territory is: 1.0 at home, down by the tier's DISTANCE_DRAW_LOSS far away.
static func get_distance_draw(region: String) -> float:
	var tier: String = GameState.promotion.tier if GameState.promotion != null else "National"
	var loss: float = float(DISTANCE_DRAW_LOSS.get(tier, 0.05))
	return 1.0 - loss * minf(get_distance(get_home_region(), region) / DRAW_LOSS_DISTANCE, 1.0)


## (Phase 95) The in-ring styles a territory's crowd loves, and the one it is cold to ("" if none).
static func get_preferred_styles(region: String) -> Array:
	return REGIONS.get(region, {}).get("styles", [])


static func get_cold_style(region: String) -> String:
	return String(REGIONS.get(region, {}).get("cold", ""))


## (Phase 95) "Technical and powerhouse" - a territory's favourite styles in words.
static func describe_region_styles(region: String) -> String:
	var words: Array[String] = []
	for style in get_preferred_styles(region):
		words.append(String(style).replace("_", "-"))
	var text: String = " and ".join(PackedStringArray(words))
	return text.left(1).to_upper() + text.substr(1)


## (Phase 95) Crowd stars a match gets from the territory's taste: CULTURE_BONUS_FULL when most of its workers' best style (get_best_style)
## is one the crowd loves, CULTURE_BONUS_PART when some are; -CULTURE_PENALTY when most work the style it is cold to (0 for a Global or
## National promotion - the world knows its product). The venue's own affinity (get_venue_crowd_bonus) adds on top.
static func get_culture_crowd_bonus(region: String, match_data: Dictionary) -> float:
	if not REGIONS.has(region):
		return 0.0
	var names: Array[String] = MatchTypes.get_participants(match_data)
	if names.is_empty():
		return 0.0
	var loved: Array = get_preferred_styles(region)
	var cold: String = get_cold_style(region)
	var fits: int = 0
	var clashes: int = 0
	for wrestler_name in names:
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w == null:
			continue
		var best: String = get_best_style(w)
		if loved.has(best):
			fits += 1
		elif best == cold:
			clashes += 1
	if fits * 2 > names.size():
		return CULTURE_BONUS_FULL
	if fits > 0:
		return CULTURE_BONUS_PART
	var tier: String = GameState.promotion.tier if GameState.promotion != null else "National"
	if clashes * 2 > names.size() and not CULTURE_EXEMPT_TIERS.has(tier):
		return -CULTURE_PENALTY
	return 0.0


## (Phase 95) Renames the old six regions (LEGACY_REGIONS) wherever a loaded save keeps one - the promotion's home, shows and weekly series
## (a show in a named venue moves to that venue's territory: "Overseas" held both Tokyo and Glasgow), rivals, wrestlers, the booker - and
## merges their region reputation (two old regions becoming one keep the better), filling in the new territories. The fields are the same
## Strings, so the save format is unchanged; a save already on the new names is left alone.
static func upgrade_legacy_regions() -> void:
	var promotion: Promotion = GameState.promotion
	if promotion == null:
		return
	if normalize_region(promotion.home_region) == "":
		promotion.home_region = pick_home_region()
	else:
		promotion.home_region = normalize_region(promotion.home_region)
	for venue in promotion.custom_venues:
		if normalize_region(String(venue.get("region", ""))) != "":
			venue["region"] = normalize_region(String(venue["region"]))
	for show in GameState.events:
		if show.region != "" and not REGIONS.has(show.region):
			var named: Dictionary = find_named_venue(show.venue_name) if show.venue_name != "" else {}
			show.region = String(named["region"]) if not named.is_empty() else normalize_region(show.region)
	for series in GameState.show_series:
		if series.region != "" and not REGIONS.has(series.region):
			series.region = normalize_region(series.region)
	for rival in GameState.rivals:
		if rival.home_region != "" and not REGIONS.has(rival.home_region):
			rival.home_region = normalize_region(rival.home_region)
	for group in [GameState.roster, GameState.trainees, GameState.free_agents, GameState.other_wrestlers, GameState.alumni, GameState.prospects]:
		for w in group:
			if w.home_region != "" and not REGIONS.has(w.home_region):
				w.home_region = normalize_region(w.home_region)
	if GameState.player != null and GameState.player.home_region != "" and not REGIONS.has(GameState.player.home_region):
		GameState.player.home_region = normalize_region(GameState.player.home_region)
	# Reputation: old keys fold into their territory (keeping the better), and a territory nobody has heard of starts at the tier's away value.
	var reputation: Dictionary = {}
	for key in GameState.region_reputation:
		var region: String = normalize_region(String(key))
		if region != "":
			reputation[region] = maxf(float(reputation.get(region, 0.0)), float(GameState.region_reputation[key]))
	var fresh: Dictionary = create_reputation(promotion)
	for region in REGIONS:
		if not reputation.has(region):
			reputation[region] = float(fresh[region])
	GameState.region_reputation = reputation


## Every region, the home region first.
static func get_region_names() -> Array[String]:
	var names: Array[String] = [get_home_region()]
	for region in REGIONS:
		if region != names[0]:
			names.append(region)
	return names


## Reputation a new game starts with in every region.
static func create_reputation(promotion: Promotion) -> Dictionary:
	var home: String = normalize_region(promotion.home_region) if normalize_region(promotion.home_region) != "" else "US Midwest"
	var reputation: Dictionary = {}
	for region in REGIONS:
		var value: float = float(HOME_REPUTATION.get(promotion.tier, 50)) if region == home else float(AWAY_REPUTATION.get(promotion.tier, 10))
		# (Phase 95) Away, your name carries further next door than across an ocean: the rest of your part of the world starts a little
		# better known, a far territory a little less (never below a third of the away value).
		if region != home:
			value *= 1.2 if get_group(region) == get_group(home) else maxf(1.0 - get_distance(home, region) / 1000.0, 0.34)
		reputation[region] = float(round(value))
	return reputation


## The region a show is held in ("" means the home region).
static func get_region(show: Show) -> String:
	return show.region if show.region != "" and REGIONS.has(show.region) else get_home_region()


static func get_venue(show: Show) -> String:
	return show.venue if VENUES.has(show.venue) else DEFAULT_VENUE


static func get_reputation(region: String) -> int:
	return int(round(float(GameState.region_reputation.get(region, 10.0))))


## "Low" ... "Excellent" - how well known the promotion is there (never the number).
static func get_reputation_tier(region: String) -> String:
	return GameState.get_reputation_tier(get_reputation(region))


## The crowd multiplier from being known (or unknown) in a region - (phase 95) times how far it is from home (get_distance_draw).
static func get_pull(region: String) -> float:
	return (PULL_BASE + PULL_SPAN * get_reputation(region) / 100.0) * get_distance_draw(region)


## What an away show costs to get the company there (0 at home) - (phase 95) by the distance from home (get_travel_factor).
static func get_travel_cost(region: String) -> int:
	if region == get_home_region() or not REGIONS.has(region):
		return 0
	var production: int = int(Finances.get_tier(GameState.promotion.tier)["production"])
	return int(round(production * TRAVEL_FRACTION * get_travel_factor(region) * Staff.get_production_multiplier()))


## The day of the last completed show in a region, or -1 if there has never been one.
static func get_last_show_day(region: String) -> int:
	var last: int = -1
	for show in GameState.events:
		if show.is_completed and get_region(show) == region:
			last = maxi(last, show.scheduled_total_days)
	return last


# --- Venues --------------------------------------------------------------------------------------

## Seats for a kind of show in a venue.
static func get_venue_capacity(show_type: String, venue: String) -> int:
	var size: Dictionary = VENUES.get(venue, VENUES[DEFAULT_VENUE])
	return int(round(Finances.get_capacity(show_type) * float(size["capacity"])))


static func get_venue_cost_factor(venue: String) -> float:
	return float(VENUES.get(venue, VENUES[DEFAULT_VENUE])["cost"])


# --- Named venues (phase 60) ------------------------------------------------------------------------

## Every named venue: the built-in ones, with a mod's (Promotion.custom_venues) added - a mod venue replaces a built-in one of the same name.
static func get_named_venues() -> Array[Dictionary]:
	var custom: Array[Dictionary] = GameState.promotion.custom_venues if GameState.promotion != null else ([] as Array[Dictionary])
	var taken: Dictionary = {}
	var all: Array[Dictionary] = []
	for venue in custom:
		taken[String(venue["name"])] = true
		all.append(venue)
	for venue in NAMED_VENUES:
		if not taken.has(String(venue["name"])):
			all.append(venue)
	# (Phase 108) Your own arena, if you have built one: no hire fee (Investments.get_arena_venue).
	var arena: Dictionary = Investments.get_arena_venue()
	if not arena.is_empty():
		all.append(arena)
	return all


## The named venues in a region, biggest first.
static func get_named_venues_in(region: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for venue in get_named_venues():
		if String(venue["region"]) == region:
			found.append(venue)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["capacity"]) > int(b["capacity"]))
	return found


static func find_named_venue(venue_name: String) -> Dictionary:
	for venue in get_named_venues():
		if String(venue["name"]) == venue_name:
			return venue
	return {}


## The named venue a show is booked into ({} for a generic one - or one that isn't in the show's region any more).
static func get_show_named_venue(show: Show) -> Dictionary:
	if show.venue_name == "":
		return {}
	var venue: Dictionary = find_named_venue(show.venue_name)
	if venue.is_empty() or String(venue["region"]) != get_region(show):
		return {}
	return venue


## Seats at a show: the named venue's, or the generic size's for the kind of show.
static func get_show_capacity(show: Show) -> int:
	var named: Dictionary = get_show_named_venue(show)
	return int(named["capacity"]) if not named.is_empty() else get_venue_capacity(show.show_type, get_venue(show))


## What hiring the building costs: every seat at the named venue's rate, or the generic size's cost (the tier's rate). (Phase 70) Times
## the surcharge while the venues threaten a blacklist (Boardroom.get_venue_cost_multiplier).
static func get_show_venue_cost(show: Show) -> int:
	var named: Dictionary = get_show_named_venue(show)
	var surcharge: float = Boardroom.get_venue_cost_multiplier()
	if not named.is_empty():
		return int(round(int(named["capacity"]) * float(named["hire_per_seat"]) * surcharge))
	return int(round(get_show_capacity(show) * float(Finances.get_tier(GameState.promotion.tier)["venue_per_seat"]) * get_venue_cost_factor(get_venue(show)) * surcharge))


## What to call the building: the named venue, or the generic size.
static func get_venue_label(show: Show) -> String:
	var named: Dictionary = get_show_named_venue(show)
	return String(named["name"]) if not named.is_empty() else get_venue(show)


## A famous building sells more tickets: 1 + PRESTIGE_SPAN × (prestige - 50) / 50 (1.0 for a generic venue).
static func get_prestige_multiplier(show: Show) -> float:
	var named: Dictionary = get_show_named_venue(show)
	if named.is_empty():
		return 1.0
	return 1.0 + PRESTIGE_SPAN * (float(named.get("prestige", 50)) - 50.0) / 50.0


## Crowd stars a match gets from the venue's style affinity: VENUE_STYLE_BONUS if most of its wrestlers' best style is one the venue loves,
## half that if some are, 0 otherwise (or for a generic venue).
static func get_venue_crowd_bonus(show: Show, match_data: Dictionary) -> float:
	var named: Dictionary = get_show_named_venue(show)
	var styles: Array = named.get("styles", [])
	if styles.is_empty():
		return 0.0
	var names: Array[String] = MatchTypes.get_participants(match_data)
	if names.is_empty():
		return 0.0
	var fits: int = 0
	for wrestler_name in names:
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w != null and styles.has(get_best_style(w)):
			fits += 1
	if fits * 2 > names.size():
		return VENUE_STYLE_BONUS
	return VENUE_STYLE_BONUS * 0.5 if fits > 0 else 0.0


## Phase 64 - the language a region's crowd speaks, where it isn't English. (Phase 95: one for each non-English territory.)
const REGION_LANGUAGES: Dictionary = {
	"Japan": "Japanese", "Mexico & Central America": "Spanish", "South America": "Spanish", "Continental Europe": "German",
	"Middle East & North Africa": "Arabic", "Rest of Asia": "Mandarin",
}
## Crowd stars for each native English speaker in a match abroad who speaks the local language, and the most a match can get.
const LOCAL_LANGUAGE_BONUS: float = 0.1
const LOCAL_LANGUAGE_MAX: float = 0.25


## The language of `region`'s crowd ("English" at home and anywhere not in REGION_LANGUAGES).
static func get_local_language(region: String) -> String:
	return String(REGION_LANGUAGES.get(region, "English"))


## Phase 64: the crowd reaction a match in `region` gets from native English speakers (Wrestlers in `sides`) who speak the
## local language - LOCAL_LANGUAGE_BONUS each, up to LOCAL_LANGUAGE_MAX: {"bonus", "note"}, or {} at home / when nobody does.
static func get_language_crowd_bonus(region: String, sides: Array) -> Dictionary:
	var local: String = get_local_language(region)
	if local == "English":
		return {}
	var names: Array[String] = []
	for side in sides:
		for w: Wrestler in side:
			if Languages.get_native_language(w.nationality) == "English" and Languages.speaks(w, local):
				names.append(Personas.display_of(w))
	if names.is_empty():
		return {}
	return {
		"bonus": minf(LOCAL_LANGUAGE_BONUS * names.size(), LOCAL_LANGUAGE_MAX),
		"note": "Note: the %s crowd loved hearing %s speak %s." % [region, MatchTypes.join_names(names), local],
	}


## A wrestler's strongest in-ring style (a key of MatchEngine.STYLES).
static func get_best_style(w: Wrestler) -> String:
	var best: String = MatchEngine.STYLES[0]
	for style in MatchEngine.STYLES:
		if int(w.get(style)) > int(w.get(best)):
			best = style
	return best


## "Hardcore and brawling crowd" - the venue's affinity in words ("" for none).
static func describe_styles(venue: Dictionary) -> String:
	var words: Array[String] = []
	for style in venue.get("styles", []):
		words.append(String(style).replace("_", " "))
	if words.is_empty():
		return ""
	var text: String = "%s crowd" % " and ".join(PackedStringArray(words))
	return text.left(1).to_upper() + text.substr(1)


## How much a region will pay for a ticket, 0-1 (for Finances' ticket tiers): your reputation there, cooled by saturation, warmed by a flagship.
static func get_market_heat(show: Show, day: int) -> float:
	var heat: float = get_reputation(get_region(show)) / 100.0 * get_saturation_multiplier(show, day)
	if show.is_flagship:
		heat += 0.15
	return clampf(heat, 0.0, 1.0)


# --- Saturation ----------------------------------------------------------------------------------

## How much show there has been in `region` in the WINDOW_DAYS before `day`: completed shows, plus shows still to come
## before `day` (so a forecast counts what is on the calendar). `exclude` (the show itself) and cancelled shows
## don't count, and neither does a show that was never run.
static func get_load(region: String, day: int, exclude: Show = null) -> float:
	var today: int = GameState.get_total_days_elapsed()
	var load_total: float = 0.0
	for show in GameState.events:
		if show == exclude or show.is_cancelled or get_region(show) != region:
			continue
		var scheduled: int = show.scheduled_total_days
		if scheduled >= day or scheduled <= day - WINDOW_DAYS:
			continue
		if not show.is_completed and scheduled < today:
			continue
		load_total += float(LOAD_WEIGHTS.get(show.show_type, DEFAULT_LOAD_WEIGHT))
	return load_total


## Load compared with what the tier's market absorbs: 1.0 = exactly as much as it can take.
static func get_ratio(region: String, day: int, exclude: Show = null) -> float:
	# (Each brand of a split roster is its own product: a region can take more show before it tires.)
	# (Phase 95) ...and a big territory more than a small one (REGIONS "size").
	var appetite: float = float(APPETITE.get(GameState.promotion.tier, 7.0)) * Brands.get_market_multiplier() * get_region_size(region)
	return get_load(region, day, exclude) / appetite


## (Phase 95) How big a territory's market is (1.0 = a typical US territory).
static func get_region_size(region: String) -> float:
	return float(REGIONS.get(region, {}).get("size", 1.0))


## (Phase 95) "Huge", "Big", "Mid-sized" or "Small" - a territory's fan appetite in a word.
static func get_size_word(region: String) -> String:
	var size: float = get_region_size(region)
	if size >= 1.15:
		return "Huge"
	if size >= 0.95:
		return "Big"
	if size >= 0.75:
		return "Mid-sized"
	return "Small"


## "Fresh", "Healthy", "Busy" or "Oversaturated".
static func get_level(ratio: float) -> String:
	if ratio < FRESH_BELOW:
		return "Fresh"
	if ratio < BUSY_ABOVE:
		return "Healthy"
	if ratio < OVERSATURATED_ABOVE:
		return "Busy"
	return "Oversaturated"


static func get_level_color(level: String) -> Color:
	match level:
		"Fresh":
			return UITheme.TEAL
		"Healthy":
			return UITheme.GREEN
		"Busy":
			return UITheme.YELLOW
	return UITheme.RED


## The crowd multiplier for a show on `day`: under 1 when the region is tired of you, a little over 1 when it is
## hungry. A web show is streamed, so it is unaffected; a flagship suffers half as much.
static func get_saturation_multiplier(show: Show, day: int) -> float:
	if show.show_type == "Web Show":
		return 1.0
	var ratio: float = get_ratio(get_region(show), day, show)
	var multiplier: float = 1.0
	if ratio < FRESH_BELOW:
		multiplier = FRESH_BONUS
	elif ratio > BUSY_ABOVE:
		multiplier = 1.0 - clampf((ratio - BUSY_ABOVE) * SATURATION_SLOPE, 0.0, MAX_SATURATION_LOSS)
	if show.is_flagship and multiplier < 1.0:
		multiplier = 1.0 - (1.0 - multiplier) * 0.5
	return multiplier


## "about 12% fewer tickets" / "about 5% more tickets" / "no effect on tickets".
static func describe_multiplier(multiplier: float) -> String:
	var percent: int = int(round(absf(multiplier - 1.0) * 100.0))
	if percent == 0:
		return "no effect on tickets"
	return "about %d%% %s tickets" % [percent, "more" if multiplier > 1.0 else "fewer"]


# --- Market share (phase 95) ----------------------------------------------------------------------------

## Who owns a territory is worked out fresh each time from PRESENCE scores (get_market_share turns them into shares):
## YOU: your reputation there (x SHARE_REPUTATION), the shows you ran there in the last SHARE_WINDOW_DAYS (each its LOAD_WEIGHTS weight
##   x how good it was x SHARE_PER_SHOW, up to SHARE_SHOWS_MAX), SHARE_PER_TV for each TV deal that reaches it (up to SHARE_TV_MAX) and
##   SHARE_HQ if you are headquartered there.
## A RIVAL: its fan base, carried as far as its tier reaches (RIVAL_REACH: all of it at home, [same part of the world, elsewhere]), its
##   weekly TV show where that reaches (SHARE_PER_TV x its fan base / 100), SHARE_HQ at home - less the ground you have taken from it there (Rival.territory_losses).
## THE LOCAL INDEPENDENTS: the territory's own scene (REGIONS "indies").
## TV reach (tv_reaches): a Global promotion's TV is seen everywhere, a National one's across its part of the world, anyone else's at home.
const SHARE_WINDOW_DAYS: int = 90
const SHARE_REPUTATION: float = 1.0
const SHARE_PER_SHOW: float = 0.12
const SHARE_SHOWS_MAX: float = 1.5
const SHARE_PER_TV: float = 0.35
const SHARE_TV_MAX: float = 0.7
const SHARE_HQ: float = 0.5
const RIVAL_REACH: Dictionary = {"Global": [0.8, 0.6], "National": [0.5, 0.12], "Regional": [0.15, 0.0], "Independent": [0.05, 0.0]}
## A good show (SHARE_GAIN_STARS or better) takes up to EROSION_PER_SHOW of each rival's presence in the territory (times the show's load
## weight, at most 2), to at most MAX_EROSION; it grows back EROSION_RECOVERY a month (monthly_update).
const SHARE_GAIN_STARS: float = 3.0
const EROSION_PER_SHOW: float = 0.04
const MAX_EROSION: float = 0.6
const EROSION_RECOVERY: float = 0.03
## Market share bands for the map and the inspector.
const DOMINANT_SHARE: float = 0.5


## Whether a promotion of `tier` based in `home` has its TV seen in `region`.
static func tv_reaches(tier: String, home: String, region: String) -> bool:
	if tier == "Global" or region == home:
		return true
	return tier == "National" and get_group(region) == get_group(home)


## Your presence in a territory (see the section comment).
static func get_player_presence(region: String) -> float:
	var presence: float = get_reputation(region) / 100.0 * SHARE_REPUTATION
	var today: int = GameState.get_total_days_elapsed()
	var shows: float = 0.0
	for show in GameState.events:
		if not show.is_completed or get_region(show) != region or today - show.scheduled_total_days > SHARE_WINDOW_DAYS:
			continue
		var quality: float = 0.4 + 0.6 * clampf(show.stars / 5.0, 0.0, 1.0)
		shows += float(LOAD_WEIGHTS.get(show.show_type, DEFAULT_LOAD_WEIGHT)) * quality * SHARE_PER_SHOW
	presence += minf(shows, SHARE_SHOWS_MAX)
	if GameState.finances != null and GameState.promotion != null and tv_reaches(GameState.promotion.tier, get_home_region(), region):
		presence += minf(SHARE_PER_TV * GameState.finances.tv_deals.size(), SHARE_TV_MAX)
	if region == get_home_region():
		presence += SHARE_HQ
	return presence


## A rival's presence in a territory (see the section comment).
static func get_rival_presence(rival: Rival, region: String) -> float:
	if rival.folded:
		return 0.0
	var home: String = normalize_region(rival.home_region)
	var reach: float = 1.0
	if region != home:
		var spans: Array = RIVAL_REACH.get(rival.tier, [0.1, 0.0])
		reach = float(spans[0]) if get_group(region) == get_group(home) else float(spans[1])
	var presence: float = rival.fan_base / 100.0 * reach
	# (Its one weekly show counts for as much as people watch it: a big fan base, a big audience.)
	if tv_reaches(rival.tier, home, region):
		presence += SHARE_PER_TV * rival.fan_base / 100.0
	if region == home:
		presence += SHARE_HQ
	return presence * (1.0 - float(rival.territory_losses.get(region, 0.0)))


## Who owns a territory: {"entries": [{"kind" ("you" / "rival" / "indies"), "name", "share" (0-1), "color", "rival" (Rival or null)}],
## biggest first, "you", "rivals" (their shares added up) and "indies" (shares), and "dominant" (the first entry)}.
static func get_market_share(region: String) -> Dictionary:
	var entries: Array[Dictionary] = []
	var you_name: String = GameState.promotion.promotion_name if GameState.promotion != null else "You"
	var you_color: Color = GameState.promotion.accent_color if GameState.promotion != null else UITheme.GOLD
	entries.append({"kind": "you", "name": you_name, "presence": get_player_presence(region), "color": you_color, "rival": null})
	for rival in GameState.rivals:
		var presence: float = get_rival_presence(rival, region)
		if presence > 0.0:
			entries.append({"kind": "rival", "name": rival.rival_name, "presence": presence, "color": rival.color, "rival": rival})
	entries.append({"kind": "indies", "name": "Local independents", "presence": float(REGIONS.get(region, {}).get("indies", 0.4)), "color": UITheme.MAP_NEUTRAL, "rival": null})
	var total: float = 0.0
	for entry in entries:
		total += float(entry["presence"])
	var rivals_share: float = 0.0
	var you_share: float = 0.0
	var indie_share: float = 0.0
	for entry in entries:
		entry["share"] = float(entry["presence"]) / total if total > 0.0 else 0.0
		match String(entry["kind"]):
			"you":
				you_share = float(entry["share"])
			"rival":
				rivals_share += float(entry["share"])
			_:
				indie_share = float(entry["share"])
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["share"]) > float(b["share"]))
	return {"entries": entries, "you": you_share, "rivals": rivals_share, "indies": indie_share, "dominant": entries[0]}


## The rivals headquartered in a territory (still running).
static func get_resident_rivals(region: String) -> Array[Rival]:
	var found: Array[Rival] = []
	for rival in GameState.rivals:
		if not rival.folded and normalize_region(rival.home_region) == region:
			found.append(rival)
	return found


# --- Things that happen ---------------------------------------------------------------------------

## A show has just been run (after Finances.record_show): the region gets to know you a little better
## (more for a good show, a sell-out, a flagship, or somewhere you are still unknown), and a flagship is judged.
## (Phase 95) A good show also takes ground from the rivals there (Rival.territory_losses) - and says so when it makes you the biggest
## promotion in the territory.
## `stars` is the show's average star rating, `card_names` everyone booked on it. Returns
## {"notes": Array[String]} - lines worth telling the player.
static func after_show(show: Show, stars: float, card_names: Array) -> Dictionary:
	var notes: Array[String] = []
	var region: String = get_region(show)
	var was_dominant: bool = String(get_market_share(region)["dominant"]["kind"]) == "you"
	var reputation: float = float(GameState.region_reputation.get(region, 10.0))
	var report: Dictionary = show.finance_report
	var delta: float = 0.6 + (stars - 2.5) * 1.2
	if not report.is_empty() and int(report["capacity"]) > 0 and int(report["attendance"]) >= int(round(int(report["capacity"]) * 0.98)):
		delta += 1.0
		notes.append("A sell-out in %s." % region)
	if show.is_flagship:
		delta *= 1.5
	if region != get_home_region():
		delta *= 1.5
	if delta > 0.0:
		delta *= 1.0 - reputation / 100.0 * 0.7
	GameState.region_reputation[region] = clampf(reputation + delta, 0.0, 100.0)

	# (Phase 95) A good show wins fans from whoever else runs there.
	if stars >= SHARE_GAIN_STARS:
		var strength: float = clampf((stars - 2.5) / 2.5, 0.0, 1.0) * minf(float(LOAD_WEIGHTS.get(show.show_type, DEFAULT_LOAD_WEIGHT)), 2.0)
		for rival in GameState.rivals:
			if rival.folded or get_rival_presence(rival, region) <= 0.0:
				continue
			rival.territory_losses[region] = minf(float(rival.territory_losses.get(region, 0.0)) + EROSION_PER_SHOW * strength, MAX_EROSION)
	if not was_dominant and String(get_market_share(region)["dominant"]["kind"]) == "you":
		notes.append("You are now the biggest promotion in %s." % region)

	if show.is_flagship:
		notes.append_array(_judge_flagship(show, stars, card_names))
	return {"notes": notes}


## Monthly: a region you haven't performed in for a while forgets you a little, and (phase 95) the rivals win back some of the ground
## your shows took from them.
static func monthly_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for region in REGIONS:
		var limit: int = REPUTATION_DECAY_DAYS if region != get_home_region() else int(REPUTATION_DECAY_DAYS * 1.5)
		var last: int = get_last_show_day(region)
		if last < 0 or today - last > limit:
			GameState.region_reputation[region] = maxf(float(GameState.region_reputation.get(region, 0.0)) - 1.0, 0.0)
	for rival in GameState.rivals:
		for region in rival.territory_losses.keys():
			var left: float = float(rival.territory_losses[region]) - EROSION_RECOVERY
			if left <= 0.0:
				rival.territory_losses.erase(region)
			else:
				rival.territory_losses[region] = left


# --- Flagship events -------------------------------------------------------------------------------

## "" if this show can be your flagship, otherwise why not.
static func check_flagship(show: Show) -> String:
	if not FLAGSHIP_TYPES.has(show.show_type):
		return "Only a PPV or a Main Event can be a flagship."
	if show.is_completed or show.is_cancelled:
		return "That show is over."
	for other in GameState.events:
		if other != show and other.is_flagship and not other.is_cancelled and absi(other.scheduled_total_days - show.scheduled_total_days) < FLAGSHIP_SPACING:
			return "%s is already a flagship that close by - keep flagships at least %d days apart." % [other.show_name, FLAGSHIP_SPACING]
	return ""


## The stars the locker room expects on a flagship: the most over healthy wrestlers.
static func get_top_stars() -> Array[Wrestler]:
	var healthy: Array[Wrestler] = []
	for w in GameState.roster:
		if not w.is_injured and w.popularity >= TOP_STAR_MIN_POPULARITY:
			healthy.append(w)
	healthy.sort_custom(func(a: Wrestler, b: Wrestler): return a.popularity > b.popularity)
	var top: Array[Wrestler] = []
	top.assign(healthy.slice(0, TOP_STAR_COUNT))
	return top


## Top stars who are not among `card_names`.
static func get_excluded_stars(card_names: Array) -> Array[Wrestler]:
	var missing: Array[Wrestler] = []
	for w in get_top_stars():
		if not card_names.has(w.wrestler_name):
			missing.append(w)
	return missing


## Everyone a show has booked on it (matches and segments), by name. A dark match isn't part of what the crowd comes to see.
static func get_card_names(show: Show) -> Array[String]:
	var names: Array[String] = []
	for match_data in show.matches:
		if CardFlow.is_dark(match_data):
			continue
		for wrestler_name in MatchTypes.get_participants(match_data):
			if not names.has(wrestler_name):
				names.append(wrestler_name)
	for segment in show.segments:
		for wrestler_name in segment["wrestlers"]:
			if not names.has(wrestler_name):
				names.append(wrestler_name)
	return names


static func _judge_flagship(show: Show, stars: float, card_names: Array) -> Array[String]:
	var notes: Array[String] = []
	var left_out: Array[Wrestler] = get_excluded_stars(card_names)
	if not left_out.is_empty():
		var names: Array[String] = []
		for w in left_out:
			names.append(w.wrestler_name)
			w.morale = clampi(w.morale - 8, 0, 100)
			w.opinion_of_you = clampi(w.opinion_of_you - 4, 0, 100)
		notes.append("%s %s left off the flagship and %s not happy." % [", ".join(names), "was" if names.size() == 1 else "were", "is" if names.size() == 1 else "are"])
	if stars >= FLAGSHIP_GREAT:
		Boardroom.record_boost("fans", 6, "%s was everything a flagship should be." % show.show_name)
		Boardroom.record_boost("board", 4, "The board loved %s." % show.show_name)
		Boardroom.record_boost("sponsors", 4, "Sponsors were thrilled with %s." % show.show_name)
		notes.append("The flagship delivered: the fans, board and sponsors are delighted.")
	elif stars < FLAGSHIP_FLOP:
		Boardroom.record_hit("fans", 8, "%s was billed as a flagship and let the fans down." % show.show_name)
		Boardroom.record_hit("board", 8, "The board expected far more from %s." % show.show_name)
		Boardroom.record_hit("sponsors", 5, "Sponsors were embarrassed by %s." % show.show_name)
		notes.append("The flagship flopped: the fans, board and sponsors are unhappy.")
	return notes
