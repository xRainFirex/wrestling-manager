extends RefCounted
class_name PromotionPresets

## The promotions a player can take over, and the recipe for creating a new
## one. Static functions only. Built in code (no .tres files), like everything
## else in the game.

## Wrestling styles for a NEW promotion. Each nudges the generated roster
## towards certain wrestler archetypes. "archetypes" are WrestlerGenerator.Archetype values.
const STYLES: Dictionary = {
	"Balanced": {
		"description": "A bit of everything - no particular house style.",
		"archetypes": [],
	},
	"Sports Entertainment": {
		"description": "Big characters, big promos, big crowds.",
		"archetypes": [WrestlerGenerator.Archetype.CHARISMATIC, WrestlerGenerator.Archetype.ALL_ROUNDER],
	},
	"Technical": {
		"description": "Mat wrestling and submissions - the purist's choice.",
		"archetypes": [WrestlerGenerator.Archetype.TECHNICIAN, WrestlerGenerator.Archetype.SUBMISSION_SPECIALIST],
	},
	"High-Flying": {
		"description": "Fast, acrobatic, and always in the air.",
		"archetypes": [WrestlerGenerator.Archetype.HIGH_FLYER, WrestlerGenerator.Archetype.TECHNICIAN],
	},
	"Hardcore": {
		"description": "Brutal, chaotic and violent.",
		"archetypes": [WrestlerGenerator.Archetype.HARDCORE, WrestlerGenerator.Archetype.BRAWLER],
	},
	"Power": {
		"description": "Big men, heavy hitters, slugfests.",
		"archetypes": [WrestlerGenerator.Archetype.POWERHOUSE, WrestlerGenerator.Archetype.BRAWLER],
	},
}

## Where each preset is based (see Market.REGIONS). A custom promotion is given a random home region. (Phase 95: the old six regions became
## fourteen world territories - the presets stay in the four US ones they were in.)
const PRESET_REGIONS: Dictionary = {
	"GWA": "US East Coast", "MWE": "US South", "ACW": "US Midwest", "NPW": "US South", "PRPW": "US West Coast", "ICH": "US East Coast",
	"UWA": "US South",
}

## Starting roster sizes offered for a new promotion.
const CUSTOM_ROSTER_SIZES: Array[int] = [12, 18, 24]

## Accent colours offered for a new promotion.
const CUSTOM_COLORS: Array[Color] = [
	Color("#d4a017"), Color("#4aa3ff"), Color("#e5534b"), Color("#35c2b5"),
	Color("#a882ff"), Color("#4cc98a"), Color("#f0873a"), Color("#ff7eb6"),
]


## The ready-made promotions, biggest first. (Phase 94) Sized from real active rosters (see Promotion.ROSTER_RANGES): two Global - one
## run as a single roster, one split into two brands from the start - two National at either end of that tier's range, two Regional and
## an Independent. Their indices: 0 GWA (Global), 1 MWE (Global, split), 2 ACW (National, large), 3 NPW (National, small), 4 PRPW and
## 5 ICH (Regional), 6 UWA (Independent).
static func get_presets() -> Array[Promotion]:
	var presets: Array[Promotion] = []

	presets.append(_make_preset(
		"Global Wrestling Alliance", "GWA", "Global", Color("#d4a017"),
		"The biggest name in the business. A deep roster of household names under one roof and a stacked title picture - but the expectations are sky-high.",
		150, [WrestlerGenerator.Archetype.CHARISMATIC, WrestlerGenerator.Archetype.ALL_ROUNDER],
		12, 2.2, 75, 80, 70,
		[
			{"name": "GWA World Heavyweight Championship", "type": "Singles", "prestige": 95, "holders": 1},
			{"name": "GWA International Championship", "type": "Singles", "prestige": 80, "holders": 1},
			{"name": "GWA Tag Team Championship", "type": "Tag Team", "prestige": 72, "holders": 2},
			{"name": "GWA Cruiserweight Championship", "type": "Lightweight", "prestige": 62, "holders": 1},
		],
		"Sports Entertainment"
	))
	# (Phase 94) The biggest of all, and split into two brands from day one - each with its own weekly TV show and its own belts.
	var mwe: Promotion = _make_preset(
		"Monarch Wrestling Entertainment", "MWE", "Global", Color("#e5534b"),
		"A juggernaut with the deepest roster in the world, split into two brands - Crown and Vanguard - each with its own weekly TV show and its own champions. Two shows to fill every week, and a board that expects both to win.",
		190, [WrestlerGenerator.Archetype.CHARISMATIC, WrestlerGenerator.Archetype.POWERHOUSE],
		14, 2.4, 80, 85, 75,
		[
			{"name": "MWE Crown Championship", "type": "Singles", "prestige": 95, "holders": 1, "brand": "Crown"},
			{"name": "MWE Vanguard Championship", "type": "Singles", "prestige": 93, "holders": 1, "brand": "Vanguard"},
			{"name": "MWE National Championship", "type": "Singles", "prestige": 78, "holders": 1, "brand": "Crown"},
			{"name": "MWE United Championship", "type": "Singles", "prestige": 78, "holders": 1, "brand": "Vanguard"},
			{"name": "MWE Crown Tag Team Championship", "type": "Tag Team", "prestige": 70, "holders": 2, "brand": "Crown"},
			{"name": "MWE Vanguard Tag Team Championship", "type": "Tag Team", "prestige": 70, "holders": 2, "brand": "Vanguard"},
			{"name": "MWE Crown Women's Championship", "type": "Singles", "prestige": 85, "holders": 1, "brand": "Crown", "division": Divisions.WOMEN},
			{"name": "MWE Vanguard Women's Championship", "type": "Singles", "prestige": 84, "holders": 1, "brand": "Vanguard", "division": Divisions.WOMEN},
		],
		"Sports Entertainment"
	)
	mwe.start_brands.assign([{"name": "Crown", "color": Color("#e5534b")}, {"name": "Vanguard", "color": Color("#4aa3ff")}])
	mwe.start_tv_deals = 2
	presets.append(mwe)
	presets.append(_make_preset(
		"American Championship Wrestling", "ACW", "National", Color("#4aa3ff"),
		"A respected national promotion with a big roster and a proud history. A well-balanced place to make your name.",
		100, [WrestlerGenerator.Archetype.BRAWLER, WrestlerGenerator.Archetype.POWERHOUSE],
		4, 1.3, 60, 60, 55,
		[
			{"name": "ACW World Heavyweight Championship", "type": "Singles", "prestige": 90, "holders": 1},
			{"name": "ACW Tag Team Championship", "type": "Tag Team", "prestige": 70, "holders": 2},
			{"name": "ACW Cruiserweight Championship", "type": "Lightweight", "prestige": 60, "holders": 1},
		],
		"Power"
	))
	# (Phase 94) The small end of National: a tight, hard-hitting roster.
	presets.append(_make_preset(
		"Northern Pro Wrestling", "NPW", "National", Color("#4cc98a"),
		"A lean national promotion built on hard-hitting, technical wrestling. A smaller roster than its rivals, but every one of them can go.",
		60, [WrestlerGenerator.Archetype.TECHNICIAN, WrestlerGenerator.Archetype.BRAWLER],
		2, 1.1, 58, 55, 55,
		[
			{"name": "NPW Heavyweight Championship", "type": "Singles", "prestige": 88, "holders": 1},
			{"name": "NPW Tag Team Championship", "type": "Tag Team", "prestige": 65, "holders": 2},
			{"name": "NPW Junior Heavyweight Championship", "type": "Lightweight", "prestige": 62, "holders": 1},
		],
		"Technical"
	))
	presets.append(_make_preset(
		"Pacific Rim Pro Wrestling", "PRPW", "Regional", Color("#35c2b5"),
		"A fast, athletic regional promotion known for technical wrestling and high flyers. Small but proud.",
		38, [WrestlerGenerator.Archetype.HIGH_FLYER, WrestlerGenerator.Archetype.TECHNICIAN],
		0, 1.0, 50, 48, 50,
		[
			{"name": "PRPW Pacific Championship", "type": "Singles", "prestige": 68, "holders": 1},
			{"name": "PRPW Tag Team Championship", "type": "Tag Team", "prestige": 55, "holders": 2},
		],
		"High-Flying"
	))
	presets.append(_make_preset(
		"Iron City Hardcore", "ICH", "Regional", Color("#e5534b"),
		"Violent, loud and loved by a small, loyal crowd. Not for the squeamish - and a rough ride for anyone's roster.",
		32, [WrestlerGenerator.Archetype.HARDCORE, WrestlerGenerator.Archetype.BRAWLER],
		-2, 0.9, 45, 35, 50,
		[
			{"name": "ICH Iron City Championship", "type": "Singles", "prestige": 62, "holders": 1},
			{"name": "ICH Hardcore Championship", "type": "Hardcore", "prestige": 52, "holders": 1},
		],
		"Hardcore"
	))
	presets.append(_make_preset(
		"Underground Wrestling Alliance", "UWA", "Independent", Color("#a882ff"),
		"A tiny independent scene with big dreams: a handful of wrestlers, a single belt, and nothing to lose.",
		16, [WrestlerGenerator.Archetype.TECHNICIAN, WrestlerGenerator.Archetype.SUBMISSION_SPECIALIST],
		-10, 0.5, 30, 25, 35,
		[
			{"name": "UWA Underground Championship", "type": "Singles", "prestige": 45, "holders": 1},
		],
		"Technical"
	))
	return presets


## The promotion used when nothing else is chosen (e.g. old saves, tests): the first "National" preset (ACW), which matches how the game
## behaved before promotions existed. (Phase 94: found by tier, not position - the list grew.)
static func get_default() -> Promotion:
	for preset in get_presets():
		if preset.tier == "National":
			return preset
	return get_presets()[0]


## (Phase 98) The longest abbreviation a customised preset may have.
const MAX_ABBREVIATION: int = 6


## (Phase 98) "" if a preset can be renamed to `new_name` / `new_abbreviation`, or why not.
static func check_customization(new_name: String, new_abbreviation: String) -> String:
	if new_name.strip_edges().length() < 3:
		return "Give the promotion a name (at least 3 characters)."
	var abbreviation: String = new_abbreviation.strip_edges()
	if abbreviation.is_empty() or abbreviation.length() > MAX_ABBREVIATION:
		return "The abbreviation needs 1 to %d characters." % MAX_ABBREVIATION
	if not RegEx.create_from_string("^[A-Za-z0-9]+$").search(abbreviation):
		return "The abbreviation can only use letters and numbers."
	return ""


## (Phase 98) A preset taken over under a new identity (the New Game wizard's customiser): its name, abbreviation (upper-cased) and
## accent colour change, and so do its starter titles - the old name, or the old abbreviation as a whole word, becomes the new one
## ("ACW Tag Team Championship" -> "XYZ Tag Team Championship"). Everything else (tier, roster, home region - fixed by the original
## abbreviation when the preset was built - brands, reputation) stays the preset's. Changes `promo` in place and returns it.
static func customize(promo: Promotion, new_name: String, new_abbreviation: String, new_color: Color) -> Promotion:
	var old_name: String = promo.promotion_name
	var old_abbreviation: String = promo.abbreviation
	var clean_name: String = new_name.strip_edges()
	var clean_abbreviation: String = new_abbreviation.strip_edges().to_upper()
	if clean_name != "":
		promo.promotion_name = clean_name
	if clean_abbreviation != "":
		promo.abbreviation = clean_abbreviation
	promo.accent_color = new_color
	var abbreviation_word: RegEx = RegEx.create_from_string("\\b%s\\b" % old_abbreviation)
	var titles: Array[Dictionary] = []
	for spec in promo.starter_titles:
		var renamed: Dictionary = spec.duplicate()
		var title_name: String = String(renamed.get("name", ""))
		title_name = title_name.replace(old_name, promo.promotion_name)
		if old_abbreviation != "" and old_abbreviation != promo.abbreviation:
			title_name = abbreviation_word.sub(title_name, promo.abbreviation, true)
		renamed["name"] = title_name
		titles.append(renamed)
	promo.starter_titles = titles
	return promo


## Builds a brand new player-created promotion: small, low reputation, one title.
static func create_custom(
	promotion_name: String, style: String, roster_size: int, accent_color: Color
) -> Promotion:
	var promo := Promotion.new()
	promo.promotion_name = promotion_name.strip_edges()
	promo.abbreviation = Promotion.make_abbreviation(promo.promotion_name)
	promo.tier = "Independent"
	promo.accent_color = accent_color
	promo.is_custom = true
	promo.description = "Your own promotion, built from nothing."

	promo.roster_size = roster_size
	var style_info: Dictionary = STYLES.get(style, STYLES["Balanced"])
	var archetypes: Array[int] = []
	archetypes.assign(style_info["archetypes"])
	promo.favoured_archetypes = archetypes
	promo.style = style if STYLES.has(style) else "Balanced"
	promo.popularity_offset = -8
	promo.salary_multiplier = 0.5
	promo.start_fan_reputation = 30
	promo.start_tv_reputation = 25
	promo.start_venue_reputation = 30

	var spec: Array[Dictionary] = [
		{"name": "%s Championship" % promo.promotion_name, "type": "Singles", "prestige": 45, "holders": 1},
	]
	promo.starter_titles = spec
	return promo


static func _make_preset(
	promotion_name: String, abbreviation: String, tier: String, accent_color: Color, description: String,
	roster_size: int, favoured: Array, popularity_offset: int, salary_multiplier: float,
	fan_rep: int, tv_rep: int, venue_rep: int, titles: Array, style: String = "Balanced"
) -> Promotion:
	var promo := Promotion.new()
	promo.promotion_name = promotion_name
	promo.abbreviation = abbreviation
	promo.tier = tier
	promo.accent_color = accent_color
	promo.description = description
	promo.roster_size = roster_size
	promo.style = style
	promo.favoured_archetypes.assign(favoured)
	promo.popularity_offset = popularity_offset
	promo.salary_multiplier = salary_multiplier
	promo.start_fan_reputation = fan_rep
	promo.start_tv_reputation = tv_rep
	promo.start_venue_reputation = venue_rep
	promo.starter_titles.assign(titles)
	promo.home_region = PRESET_REGIONS.get(abbreviation, "")
	return promo
