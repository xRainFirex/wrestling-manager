extends RefCounted
class_name Physique

## (Phase 100) SIZE, and what the attribute scale means - pure logic, no UI.
##
## THE SCALE: every attribute (strength, speed, powerhouse...) is rated WITHIN THE WRESTLER'S DIVISION. Men and women are generated on the
## same 0-100 ranges (WrestlerGenerator), so a 90-strength woman is among the strongest women, not as strong as a 90-strength man. What
## differs between them is SIZE - height and weight - and size is what the ring sees when bodies of very different builds meet, men
## against men as much as men against women:
## - get_mass: a wrestler's size in one number - their weight, plus HEIGHT_LBS_PER_INCH for every inch over (or under) 5'10".
## - GIANT-KILLING (get_size_effect, from MatchEngine.book): in a two-sided match, a winning side at least UNDERDOG_RATIO smaller than the
##   side it beat gets UNDERDOG_CROWD crowd stars (more for faces - the crowd loves the little one toppling the giant); a SQUASH booked for
##   the much smaller side falls flat (IMPLAUSIBLE_SQUASH off the crowd - nobody buys it).
## - WEAR (get_wear_multiplier, from MatchEngine's consequences): the smaller worker absorbs more - up to SIZE_WEAR_MAX extra once the
##   opponents are SIZE_WEAR_FULL_RATIO bigger.
## - STRENGTH IN A CROWD (get_strength_scale, from MatchEngine's elimination credit): strength counts for more on a bigger body, measured
##   against the match's average size.
## - WEIGHT CLASSES (get_weight_class, read by Wrestler.get_weight_class): the women's division has its own bands (WOMEN_CLASSES), the men
##   keep theirs (MEN_CLASSES) - a 5'3", 118 lb woman is a women's lightweight, not a "cruiserweight".
## The Match Builder names a big size gap (describe_size_gap, through Divisions.describe_match).

const HEIGHT_LBS_PER_INCH: float = 3.0
const AVERAGE_HEIGHT: int = 70
## [upper weight (lbs, inclusive), name]; the last applies above every bound.
const MEN_CLASSES: Array = [[219, "Cruiserweight"], [260, "Heavyweight"], [9999, "Super Heavyweight"]]
const WOMEN_CLASSES: Array = [[134, "Lightweight"], [165, "Middleweight"], [9999, "Heavyweight"]]
const UNDERDOG_RATIO: float = 1.3
const UNDERDOG_CROWD: float = 0.15
const UNDERDOG_CROWD_HEEL: float = 0.05
const IMPLAUSIBLE_SQUASH: float = 0.3
const SIZE_WEAR_MAX: float = 0.25
const SIZE_WEAR_FULL_RATIO: float = 1.6
const STRENGTH_SCALE_MIN: float = 0.7
const STRENGTH_SCALE_MAX: float = 1.3
## A size gap worth a Match Builder hint.
const NOTABLE_GAP_LBS: int = 60
## (After phase 100) Each division's generated build ranges, [min, max] (WrestlerGenerator rolls within them; get_bulk reads them).
const MEN_HEIGHT: Array[int] = [66, 78]
const MEN_WEIGHT: Array[int] = [180, 300]
const WOMEN_HEIGHT: Array[int] = [60, 72]
const WOMEN_WEIGHT: Array[int] = [115, 190]
## How heavy (weight) and tall (height) feed get_bulk.
const BULK_WEIGHT_SHARE: float = 0.75
## get_bulk past which describe_athleticism notices a build-defying athlete, and the stat that counts as defying it.
const ATHLETE_BULK: float = 0.4
const ATHLETE_STAT: int = 70
## The largest BUILD_EFFECTS magnitude (a full lean), how much a fully opposed build cuts training gains, and how far it moves aging.
const BUILD_EFFECT_FULL: float = 12.0
const TRAIN_RESIST: float = 0.6
const AGE_LEAN: float = 0.4


static func get_weight_class(w: Wrestler) -> String:
	var classes: Array = WOMEN_CLASSES if w.is_female() else MEN_CLASSES
	for band in classes:
		if w.weight_lbs <= int(band[0]):
			return String(band[1])
	return String(classes[-1][1])


static func get_division_word(w: Wrestler) -> String:
	return "women's" if w.is_female() else "men's"


## "5'4", 125 lbs - women's lightweight", for the written reports.
static func describe_build(w: Wrestler) -> String:
	return "%s, %d lbs - %s %s" % [w.get_height_display(), w.weight_lbs, get_division_word(w), get_weight_class(w).to_lower()]


## The line that says what the attribute numbers are measured against (the Attributes tab and the reports).
static func describe_scale(w: Wrestler) -> String:
	return "Physical attributes are rated against the %s division; size is what tells across divisions." % get_division_word(w)


## (After phase 100) How big a build is FOR THEIR DIVISION, -1 (the smallest the division has) to +1 (the biggest): mostly weight, partly
## height. WrestlerGenerator shapes the physical attributes from it.
static func get_bulk(w: Wrestler) -> float:
	var heights: Array[int] = WOMEN_HEIGHT if w.is_female() else MEN_HEIGHT
	var weights: Array[int] = WOMEN_WEIGHT if w.is_female() else MEN_WEIGHT
	var weight_t: float = inverse_lerp(float(weights[0]), float(weights[1]), float(w.weight_lbs))
	var height_t: float = inverse_lerp(float(heights[0]), float(heights[1]), float(w.height_inches))
	return clampf((weight_t * BULK_WEIGHT_SHARE + height_t * (1.0 - BULK_WEIGHT_SHARE)) * 2.0 - 1.0, -1.0, 1.0)


## A report line for someone whose athleticism defies their build ("" for everyone else): a big body that moves fast, or a small one
## with a big worker's strength - the rare genetic freaks (WrestlerGenerator.FREAK_CHANCE).
static func describe_athleticism(w: Wrestler) -> String:
	var bulk: float = get_bulk(w)
	if bulk >= ATHLETE_BULK and maxi(w.speed, w.agility) >= ATHLETE_STAT:
		return "A rare athlete: moves like someone far smaller than they are."
	if bulk <= -ATHLETE_BULK and maxi(w.strength, w.powerhouse) >= ATHLETE_STAT:
		return "Far stronger than their frame suggests."
	return ""


## (After phase 100) BUILD IN TRAINING AND AGING. How far a wrestler's build favours (+) or works against (-) a physical attribute, -1..1:
## their bulk times the attribute's WrestlerGenerator.BUILD_EFFECTS, scaled so the strongest effect is 1 (0 for anything build doesn't
## touch). A build-defying athlete (describe_athleticism) is never held back by their build - only helped by it.
static func get_build_lean(w: Wrestler, stat: String) -> float:
	if not WrestlerGenerator.BUILD_EFFECTS.has(stat):
		return 0.0
	var lean: float = get_bulk(w) * float(WrestlerGenerator.BUILD_EFFECTS[stat]) / BUILD_EFFECT_FULL
	if lean < 0.0 and describe_athleticism(w) != "":
		return 0.0
	return clampf(lean, -1.0, 1.0)


## The chance (0-1) that a training gain or a young body's natural growth in `stat` actually lands: the build fights the attributes it
## costs (down to 1 - TRAIN_RESIST at full lean) - a 300-pounder can drill speed, but it comes slowly.
static func get_gain_chance(w: Wrestler, stat: String) -> float:
	return 1.0 + TRAIN_RESIST * minf(get_build_lean(w, stat), 0.0)


## The scale on an aging decline in `stat`: what the build costs goes first (up to 1 + AGE_LEAN), what it gives lasts (down to 1 - AGE_LEAN)
## - the big man's speed leaves him early, his strength stays.
static func get_decline_scale(w: Wrestler, stat: String) -> float:
	return 1.0 - AGE_LEAN * get_build_lean(w, stat)


static func get_mass(w: Wrestler) -> float:
	return float(w.weight_lbs) + (w.height_inches - AVERAGE_HEIGHT) * HEIGHT_LBS_PER_INCH


static func get_side_mass(side: Array) -> float:
	if side.is_empty():
		return 0.0
	var total: float = 0.0
	for w in side:
		total += get_mass(w)
	return total / side.size()


## What size does to a finished two-sided match: {"crowd": stars, "note": String} ({} when it changes nothing). `sides`: Arrays of
## Wrestlers; `directive`: the match's directive name (a "Squash" booked for the smaller side is the implausible one).
static func get_size_effect(sides: Array, winner_side: int, directive_name: String, is_draw: bool) -> Dictionary:
	if sides.size() != 2 or is_draw or winner_side < 0 or winner_side > 1:
		return {}
	var winners: Array = sides[winner_side]
	var losers: Array = sides[1 - winner_side]
	var winner_mass: float = get_side_mass(winners)
	var loser_mass: float = get_side_mass(losers)
	if winner_mass <= 0.0 or loser_mass < winner_mass * UNDERDOG_RATIO:
		return {}
	var names: Array[String] = []
	for w in winners:
		names.append(Personas.display_of(w))
	if directive_name == "Squash":
		return {"crowd": -IMPLAUSIBLE_SQUASH, "note": "Note: nobody bought %s squashing someone that much bigger." % MatchTypes.join_names(names)}
	var faces: int = 0
	for w in winners:
		if w.disposition == "Face":
			faces += 1
	var face_side: bool = faces * 2 >= winners.size()
	return {"crowd": UNDERDOG_CROWD if face_side else UNDERDOG_CROWD_HEEL,
		"note": "Note: %s - the crowd loved the smaller %s toppling the giant." % [MatchTypes.join_names(names), "worker" if winners.size() == 1 else "side"]}


## How much more wear `w` takes for being smaller than the opponents they faced (1.0 when they're not).
static func get_wear_multiplier(w: Wrestler, sides: Array) -> float:
	var opponents: Array = []
	for side in sides:
		if not side.has(w):
			opponents.append_array(side)
	if opponents.is_empty():
		return 1.0
	var ratio: float = get_side_mass(opponents) / maxf(get_mass(w), 1.0)
	if ratio <= 1.0:
		return 1.0
	return 1.0 + SIZE_WEAR_MAX * clampf((ratio - 1.0) / (SIZE_WEAR_FULL_RATIO - 1.0), 0.0, 1.0)


## Strength on a bigger body counts for more: their size against the match's `average_mass`, kept within STRENGTH_SCALE_MIN..MAX.
static func get_strength_scale(w: Wrestler, average_mass: float) -> float:
	if average_mass <= 0.0:
		return 1.0
	return clampf(get_mass(w) / average_mass, STRENGTH_SCALE_MIN, STRENGTH_SCALE_MAX)


## A Match Builder hint for a big size gap between two sides ("" if none): who outweighs whom, and what it means.
static func describe_size_gap(sides: Array) -> String:
	var people: Array = []
	for side in sides:
		var resolved: Array = []
		for wrestler_name in side:
			var w: Wrestler = GameState.get_wrestler_by_name(String(wrestler_name))
			if w != null:
				resolved.append(w)
		if not resolved.is_empty():
			people.append(resolved)
	if people.size() != 2:
		return ""
	var a: float = get_side_mass(people[0])
	var b: float = get_side_mass(people[1])
	if absf(a - b) < NOTABLE_GAP_LBS:
		return ""
	var big: int = 0 if a > b else 1
	var big_names: Array[String] = []
	for w in people[big]:
		big_names.append(Personas.display_of(w))
	return "A big size gap: %s %s the other side by about %d lbs. The smaller side winning plays as an upset the crowd enjoys (a squash won't be believed), and the smaller workers take more punishment." % [
		MatchTypes.join_names(big_names), "outweighs" if big_names.size() == 1 else "outweigh", int(round(absf(a - b)))]
