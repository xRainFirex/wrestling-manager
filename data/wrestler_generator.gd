extends RefCounted
class_name WrestlerGenerator

## Generates randomized Wrestler resources.
## Usage: WrestlerGenerator.generate_roster(30)

## Archetypes bias which stats roll higher, so generated wrestlers feel
## distinct instead of every stat being pure random noise. Added
## SUBMISSION, HARDCORE and POWERHOUSE alongside the original three, to
## match the expanded in-ring style list.
enum Archetype {
	BRAWLER, TECHNICIAN, SUBMISSION_SPECIALIST, HIGH_FLYER,
	HARDCORE, POWERHOUSE, CHARISMATIC, ALL_ROUNDER
}


## favoured_archetypes: Archetype values this roster should lean towards (a
## promotion's house style) - about half the wrestlers are drawn from these,
## the rest from all archetypes. Empty = an even mix.
## Every wrestler gets a unique name (names are used to look wrestlers up).
## A women's division (see Divisions.get_starting_women) makes that many of them women, mixed in at random.
## (Phase 101) `local_bank` (a NamePool bank - Market.get_local_bank): LOCAL_SHARE of the roster are drawn from it (a promotion based in
## Japan is mostly Japanese); "" = the usual worldwide mix.
const LOCAL_SHARE: float = 0.75


static func generate_roster(count: int, favoured_archetypes: Array[int] = [], women: int = 0, local_bank: String = "") -> Array[Wrestler]:
	var roster: Array[Wrestler] = []
	var used_names: Dictionary = {}
	for i in range(count):
		var bank: String = local_bank if local_bank != "" and randf() < LOCAL_SHARE else ""
		var w: Wrestler = generate_wrestler(favoured_archetypes, 20, 45, "Female" if i < women else "Male", bank)
		# Collisions happen across a roster this size - re-roll the name (and the nationality
		# that came with it, so the two still agree) until it's free.
		var attempts: int = 0
		while used_names.has(w.wrestler_name) and attempts < 50:
			var identity: Dictionary = NamePool.get_random_identity_from(bank, w.gender) if bank != "" else NamePool.get_random_identity(w.gender)
			w.wrestler_name = String(identity["name"])
			w.nationality = String(identity["nationality"])
			attempts += 1
		used_names[w.wrestler_name] = true
		roster.append(w)
	if women > 0:
		roster.shuffle()
	return roster


## (Phase 94) THE CARD PYRAMID. A big roster isn't forty main-eventers: past the tier's CORE_ROSTER (the names a promotion that size
## builds its shows around), the rest are DEPTH - lower-carders, enhancement talent and the developmental call-ups a 150-wrestler roster
## really is made of. Ranked by ability and popularity, everyone past the core loses DEPTH_POPULARITY_CUT popularity (less over, so -
## Contracts.get_market_wage - cheaper, and not counted among the board's main eventers). A roster no bigger than its core is untouched.
const CORE_ROSTER: Dictionary = {"Global": 48, "National": 36, "Regional": 26, "Independent": 16}
const DEPTH_POPULARITY_CUT: Array[int] = [10, 22]
const DEPTH_POPULARITY_FLOOR: int = 5


static func shape_card(roster: Array[Wrestler], tier: String) -> void:
	var core: int = int(CORE_ROSTER.get(tier, CORE_ROSTER["National"]))
	if roster.size() <= core:
		return
	var ranked: Array[Wrestler] = roster.duplicate()
	ranked.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.get_overall_rating() + a.popularity > b.get_overall_rating() + b.popularity)
	for i in range(core, ranked.size()):
		var w: Wrestler = ranked[i]
		w.popularity = maxi(w.popularity - randi_range(DEPTH_POPULARITY_CUT[0], DEPTH_POPULARITY_CUT[1]), DEPTH_POPULARITY_FLOOR)


## min_age / max_age: the range their age is drawn from (fresh talent is young). gender: "Male" or
## "Female" ("" = a random one, see Divisions.roll_gender - all men when the women's division is off).
## forced_pool: "" picks a demographic bank at random (NamePool.get_random_pool); otherwise a
## specific bank ("anglo"/"latino"/"japanese"/"german") - a scouted territory biasing who turns up
## in the free-agent pool (see FreeAgency._pick_territory_bias / Scouting).
static func generate_wrestler(favoured_archetypes: Array[int] = [], min_age: int = 20, max_age: int = 45, gender: String = "", forced_pool: String = "") -> Wrestler:
	var w := Wrestler.new()
	w.gender = gender if gender != "" else Divisions.roll_gender()

	# Name and nationality come from the same demographic bank, so they always agree (see NamePool).
	var identity: Dictionary = NamePool.get_random_identity_from(forced_pool, w.gender) if forced_pool != "" else NamePool.get_random_identity(w.gender)
	w.wrestler_name = String(identity["name"])
	w.nationality = String(identity["nationality"])

	# (Phase 83) Moves come with their real type from moves.json (a random one only for the built-in fallback names); the nickname is
	# picked once the gimmick is known, at the end.
	w.finisher = NamePool.get_random_finisher_move()
	w.signature_moves = []
	for move in NamePool.get_random_signature_move_list(2):
		w.signature_moves.append(move)

	var archetype: Archetype = Archetype.values()[randi() % Archetype.size()]
	if not favoured_archetypes.is_empty() and randf() < 0.55:
		archetype = favoured_archetypes[randi() % favoured_archetypes.size()] as Archetype
	# (After phase 100) The build comes first - leaning the way the archetype does - and shapes the physical attributes.
	if not legacy_builds:
		_roll_build(w, archetype)
	_apply_archetype_stats(w, archetype)
	if not legacy_builds:
		_apply_build(w)
	_apply_mental_stats(w)
	w.personality = Personalities.roll(w)

	# Disposition: mostly faces and heels, a smaller chance of a tweener
	# (someone who doesn't clearly play either side).
	var disposition_roll: int = randi_range(1, 100)
	if disposition_roll <= 45:
		w.disposition = "Face"
	elif disposition_roll <= 90:
		w.disposition = "Heel"
	else:
		w.disposition = "Tweener"

	# Status fields start neutral-ish with a little randomness
	w.popularity = randi_range(20, 60)
	w.morale = randi_range(50, 80)
	w.momentum = 0
	w.condition = 100
	w.is_injured = false
	w.injury_weeks_remaining = 0

	# Physical profile
	w.age = randi_range(min_age, max_age)
	w.birth_month = randi_range(1, 12)
	# (After phase 100) The build was rolled with the attributes (_roll_build); only the legacy generator rolls it here.
	if legacy_builds:
		if w.gender == "Female":
			w.height_inches = randi_range(60, 72)  # 5'0" to 6'0"
			w.weight_lbs = randi_range(115, 190)
		else:
			w.height_inches = randi_range(66, 78)  # 5'6" to 6'6"
			w.weight_lbs = randi_range(180, 300)

	# Hidden injury-proneness: random for everyone, with veterans a bit more
	# fragile on average.
	w.injury_proneness = clampi(randi_range(20, 80) + (10 if w.age >= 35 else 0), 0, 100)

	# Potential is the current overall rating plus some random headroom -
	# younger wrestlers get a wider possible range, since they have more
	# room left to develop (older wrestlers are closer to their ceiling).
	var headroom_max: int = 25 if w.age < 28 else (12 if w.age < 35 else 3)
	w.potential_rating = clamp(w.get_overall_rating() + randi_range(0, headroom_max), 0, 100)

	w.salary_per_show = randi_range(300, 1200)
	w.contract_weeks_remaining = randi_range(26, 104)
	w.contract_type = "Written"

	# A gimmick that suits them (and the fans' and their own feelings about it).
	Gimmicks.initialize(w)
	# (Phase 83) ...and a nickname in the gimmick's flavor (nicknames.json), now that there is one.
	w.nickname = NamePool.get_random_nickname(NamePool.get_gimmick_flavor(w.gimmick))
	# (Phase 84) What they will and won't do in the ring.
	roll_boundaries(w)

	return w


## (Phase 84) Rolls a wrestler's boundaries (Wrestler.boundaries) from who they are: brawlers and hardcore workers will bleed and fight
## in the extreme stipulations; technical purists often won't, nor do the novelty matches; a masked worker guards the mask; veterans (35+)
## and big stars won't be squashed, and a big star may refuse an unprotected job; the timid avoid high-risk bumps. Bra & Panties (women
## only) is OPT-IN: rare for serious, technical or top-of-the-card workers, likelier for entertainers and rookies.
static func roll_boundaries(w: Wrestler) -> void:
	var b: Dictionary = {}
	var brawler: bool = w.hardcore >= 60 or w.brawling >= 65
	var purist: bool = w.technical >= 65 and w.hardcore < 45
	var star: bool = w.popularity >= 70 or w.star_power >= 75
	b["blade"] = randf() < (0.95 if brawler else (0.4 if purist else 0.7))
	b["hardcore"] = randf() < (0.95 if w.hardcore >= 60 else (0.35 if purist else 0.7))
	b["hair"] = randf() < (0.6 if w.charisma >= 70 else 0.8)
	b["mask"] = randf() < (0.15 if w.masked else 0.7)
	b["intergender"] = randf() < (0.8 if w.is_female() else 0.7)
	b["high_risk"] = randf() < (0.4 if w.bravery < 40 else 0.9)
	b["squash"] = randf() < (0.3 if (w.age >= 35 or star) else 0.9)
	b["job"] = randf() < (0.6 if star else 0.97)
	if w.is_female():
		var chance: float = 0.2
		if purist or star or w.get_overall_rating() >= 70:
			chance = 0.05
		elif (w.charisma >= 65 and w.technical < 55) or w.age <= 24:
			chance = 0.45
		b["bra_and_panties"] = randf() < chance
	w.boundaries = b


## (After phase 100) BUILD SHAPES THE BODY. A wrestler's size within their division (Physique.get_bulk, -1 smallest to +1 biggest)
## moves their physical attributes: the big are stronger, more powerful and harder to hurt but slower, less agile, less at home in the
## air and with less gas; the small the other way round (BUILD_EFFECTS, points at full bulk). The archetype leans the build
## (ARCHETYPE_BUILD: a powerhouse rolls heavy, a high flyer light), so a light powerhouse or a heavy high flyer is possible but unusual.
## GENETIC FREAKS (FREAK_CHANCE): a rare few keep their build's strengths without its costs and get FREAK_BONUS on top of the stats their
## build normally costs - a 300-pounder who moves like a cruiserweight. Physique.describe_athleticism names them in the reports.
## `legacy_builds`: the pre-build generator (an independent height / weight roll, no build effects), for TalentMarket records made before
## this existed - they are rebuilt from their seed and must come out as the same person.
static var legacy_builds: bool = false
const FREAK_CHANCE: float = 0.03
const FREAK_BONUS: Array[int] = [8, 15]
## stat -> points added at bulk +1 (taken away at -1).
const BUILD_EFFECTS: Dictionary = {
	"strength": 12, "powerhouse": 8, "resilience": 6,
	"speed": -12, "agility": -12, "aerial_ability": -10, "high_flying": -15, "balance": -5, "stamina": -5,
}
## archetype -> [low, high] of the weight roll (0 = the division's lightest, 1 = its heaviest); unlisted archetypes roll the full range.
const ARCHETYPE_BUILD: Dictionary = {
	Archetype.POWERHOUSE: [0.45, 1.0], Archetype.BRAWLER: [0.25, 1.0], Archetype.HARDCORE: [0.2, 1.0],
	Archetype.HIGH_FLYER: [0.0, 0.5], Archetype.TECHNICIAN: [0.0, 0.8], Archetype.SUBMISSION_SPECIALIST: [0.0, 0.8],
}
## How far height can wander from the weight's place in the range (a tall, lean worker or a short, stocky one).
const HEIGHT_SPREAD: float = 0.45


static func _roll_build(w: Wrestler, archetype: Archetype) -> void:
	var heights: Array[int] = Physique.WOMEN_HEIGHT if w.is_female() else Physique.MEN_HEIGHT
	var weights: Array[int] = Physique.WOMEN_WEIGHT if w.is_female() else Physique.MEN_WEIGHT
	var lean: Array = ARCHETYPE_BUILD.get(archetype, [0.0, 1.0])
	var weight_t: float = randf_range(float(lean[0]), float(lean[1]))
	var height_t: float = clampf(weight_t + randf_range(-HEIGHT_SPREAD, HEIGHT_SPREAD), 0.0, 1.0)
	w.weight_lbs = int(round(lerpf(float(weights[0]), float(weights[1]), weight_t)))
	w.height_inches = int(round(lerpf(float(heights[0]), float(heights[1]), height_t)))


static func _apply_build(w: Wrestler) -> void:
	var bulk: float = Physique.get_bulk(w)
	var freak: bool = randf() < FREAK_CHANCE
	for stat in BUILD_EFFECTS:
		var change: float = float(BUILD_EFFECTS[stat]) * bulk
		if freak and change < 0.0:
			# What the build would have cost them, they have in abundance.
			change = float(randi_range(FREAK_BONUS[0], FREAK_BONUS[1]))
		w.set(stat, clampi(int(w.get(stat)) + int(round(change)), 1, 99))


## In-ring style ratings, biased by archetype so each wrestler feels
## distinct. Also lightly biases a few related physical attributes -
## e.g. a Powerhouse gets high Strength, a High Flyer gets high Balance/
## Aerial Ability - without hand-tuning every single stat per archetype.
static func _apply_archetype_stats(w: Wrestler, archetype: Archetype) -> void:
	# Baseline: everyone gets modest random stats across the board...
	w.brawling = randi_range(30, 60)
	w.technical = randi_range(30, 60)
	w.submission = randi_range(30, 60)
	w.high_flying = randi_range(30, 60)
	w.hardcore = randi_range(30, 60)
	w.powerhouse = randi_range(30, 60)
	w.charisma = randi_range(30, 60)
	w.mic_skills = randi_range(30, 60)
	w.star_power = randi_range(20, 50)

	w.strength = randi_range(30, 60)
	w.stamina = randi_range(40, 70)
	w.fitness = randi_range(40, 70)
	w.balance = randi_range(30, 60)
	w.aerial_ability = randi_range(20, 50)
	w.speed = randi_range(30, 60)
	w.agility = randi_range(30, 60)
	w.resilience = randi_range(30, 60)

	# ...then the archetype pushes a few stats into a higher range.
	match archetype:
		Archetype.BRAWLER:
			w.brawling = randi_range(65, 95)
			w.strength = randi_range(60, 90)
			w.stamina = randi_range(55, 85)
		Archetype.TECHNICIAN:
			w.technical = randi_range(65, 95)
			w.stamina = randi_range(60, 85)
		Archetype.SUBMISSION_SPECIALIST:
			w.submission = randi_range(65, 95)
			w.technical = randi_range(50, 80)
		Archetype.HIGH_FLYER:
			w.high_flying = randi_range(65, 95)
			w.balance = randi_range(60, 90)
			w.aerial_ability = randi_range(65, 95)
			w.agility = randi_range(60, 90)
			w.stamina = randi_range(60, 90)
		Archetype.HARDCORE:
			w.hardcore = randi_range(65, 95)
			w.resilience = randi_range(60, 90)
		Archetype.POWERHOUSE:
			w.powerhouse = randi_range(65, 95)
			w.strength = randi_range(70, 95)
		Archetype.CHARISMATIC:
			w.charisma = randi_range(65, 95)
			w.mic_skills = randi_range(65, 95)
			w.star_power = randi_range(50, 80)
		Archetype.ALL_ROUNDER:
			w.brawling = randi_range(50, 75)
			w.technical = randi_range(50, 75)
			w.high_flying = randi_range(50, 75)
			w.charisma = randi_range(50, 75)


## Mental attributes are treated as general personality/professionalism
## traits, not tied to in-ring archetype - so everyone gets an independent
## random roll across a broad range.
static func _apply_mental_stats(w: Wrestler) -> void:
	w.teamwork = randi_range(30, 80)
	w.work_rate = randi_range(30, 80)
	w.vision = randi_range(30, 80)
	w.selling = randi_range(30, 80)
	w.flair = randi_range(30, 80)
	w.leadership = randi_range(20, 80)
	w.determination = randi_range(30, 80)
	w.decisions = randi_range(30, 80)
	w.concentration = randi_range(30, 80)
	w.composure = randi_range(30, 80)
	w.bravery = randi_range(30, 80)
	w.anticipation = randi_range(30, 80)
	w.aggression = randi_range(20, 80)
