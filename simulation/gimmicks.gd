extends RefCounted
class_name Gimmicks

## The rules for gimmicks (a wrestler's on-screen character) - pure logic, no UI. Each
## wrestler has one gimmick, and three separate things say how it is going:
##
## - FIT: how well the character suits the wrestler - their attributes (a Technical Purist
##   needs technical skill), face/heel alignment, age and build. Worked out on demand
##   (get_fit), shown as Poor / Weak / Decent / Good / Perfect. A "None" gimmick is a plain wrestler:
##   never a misfit, never a hit.
## - FANS (`gimmick_over`, 0-100): how the crowd feels about it. It creeps towards a target
##   made of the fit and how HOT that character is with fans right now (a slowly drifting
##   trend per gimmick - see monthly_update), and goes stale after about 18 months in the
##   same gimmick. A new gimmick starts cold. Good fan reaction adds to the wrestler's draw in
##   matches and makes their popularity gains bigger (Wrestler over -> get_draw_bonus,
##   get_gain_multiplier); a rejected gimmick does the opposite.
## - THE WRESTLER'S VIEW (`gimmick_liking`, 0-100): how they feel about it themselves - the fit,
##   the fans' reaction, and whether it's their dream character (see get_dream). Unhappy
##   wrestlers lose morale every week and, after a while, ask you to change it (Requests).
##
## Changing a gimmick (change) costs three shows' wages for the new look, can only be done every 90
## days, makes the fans start cold, and pleases or upsets the wrestler depending on how they
## feel about the new character. Called from: MatchEngine (draw, popularity), GameState (weekly
## / monthly), Requests, the gimmick popup and the profile.

## (Phase 112) DEEPER GIMMICKS:
## - FATIGUE (get_saturation_penalty): a big roster naturally repeats characters, so a few are free - one per SATURATION_FREE_PER
##   wrestlers on the roster, at least SATURATION_FREE_MIN; every one past that costs each of them SATURATION_PER of fan target (up to
##   SATURATION_MAX) - the crowd tires of a promotion full of the same character.
## - NOSTALGIA AND OVEREXPOSURE (monthly_update): a gimmick nobody on your roster works drifts NOSTALGIA_DRIFT hotter each month; one that
##   OVEREXPOSED or more of them work drifts colder.
## - REGIONAL TASTES (REGION_TASTES, get_region_crowd): each territory's crowd loves some flavours of character (+REGION_LOVE crowd stars
##   for a match of them) and dislikes others (-REGION_DISLIKE) - MatchEngine, at a show in that territory.
## - CATCHPHRASES (Wrestler.catchphrase): a line the crowd can chant adds up to CATCHPHRASE_MAX fan target, scaled by their mic skills.
##   suggest_catchphrases offers lines by the gimmick's flavour (CATCHPHRASES); set_catchphrase sets one (free).
## - EVOLUTION (get_evolutions / evolve): after EVOLVE_MIN_MONTHS, a character can grow into a related one (the same flavour, a side that
##   fits them) instead of starting over - EVOLVE_KEEP of the fans' reaction carries over, it costs EVOLVE_COST of a change, and the
##   staleness clock restarts.
## (Tuned on a new 107-strong National roster, whose generated gimmicks bunch up - 17 Rising Powerhouses, 11 Wrecking Machines: one free
## copy per 20 wrestlers at 6 a copy penalised 56 of them before a show was run; one per 10 at 3 a copy flags only the most overdone.)
const SATURATION_PER: float = 3.0
const SATURATION_MAX: float = 12.0
const SATURATION_FREE_PER: int = 10
const SATURATION_FREE_MIN: int = 2
const NOSTALGIA_DRIFT: int = 1
const OVEREXPOSED: int = 3
const REGION_LOVE: float = 0.15
const REGION_DISLIKE: float = 0.1
const CATCHPHRASE_MAX: float = 6.0
const EVOLVE_MIN_MONTHS: int = 6
const EVOLVE_KEEP: float = 0.75
const EVOLVE_COST: float = 0.5
const REGION_TASTES: Dictionary = {
	"US East Coast": {"love": ["outlaw", "menace"], "dislike": ["technical"]},
	"US Midwest": {"love": ["technical", "hero"], "dislike": ["showman"]},
	"US South": {"love": ["hero", "menace"], "dislike": ["mystery"]},
	"US West Coast": {"love": ["showman", "outlaw"], "dislike": ["plain"]},
	"Canada": {"love": ["technical", "hero"], "dislike": []},
	"Mexico & Central America": {"love": ["mystery", "showman"], "dislike": ["plain"]},
	"UK & Ireland": {"love": ["technical", "showman"], "dislike": []},
	"Continental Europe": {"love": ["technical", "mystery"], "dislike": []},
	"Middle East & North Africa": {"love": ["hero", "showman"], "dislike": ["outlaw"]},
	"Japan": {"love": ["technical", "menace"], "dislike": ["showman"]},
	"Rest of Asia": {"love": ["hero", "showman"], "dislike": []},
	"Australia & New Zealand": {"love": ["outlaw", "menace"], "dislike": []},
	"South America": {"love": ["hero", "mystery"], "dislike": []},
}
const CATCHPHRASES: Dictionary = {
	"hero": ["Never stop fighting!", "This one's for you!", "Stand up and believe!", "Heart over everything!"],
	"menace": ["Nobody is safe.", "Feel the pain.", "Bow down or break.", "I'm the last thing you'll see."],
	"showman": ["You can't handle the show!", "The spotlight finds me.", "Better than you - and you know it!", "Hold your applause!"],
	"technical": ["Respect the mat.", "Precision beats power.", "Three moves ahead.", "Every hold tells a story."],
	"outlaw": ["No rules, no mercy!", "I do what I want!", "Burn it all down!", "Raise some hell!"],
	"mystery": ["The truth is coming.", "Who am I? You'll see.", "Follow the light.", "The shadows remember."],
	"plain": ["Let's go to work!", "Ring the bell!", "All business."],
}

const CHANGE_COOLDOWN_DAYS: int = 90
const STALE_AFTER_MONTHS: int = 18
const CHANGE_COST_SHOWS: int = 3

## side: "Face", "Heel", "Tweener" or "Either" (a mismatch costs fit - Tweener is a partial mismatch
## against Face or Heel, not the full clash Face and Heel are against each other). needs: attribute -> weight (sum 1).
## Optional: age_min / age_max, weight_min / weight_max (lbs), nationality ("American" or "not American").
## (Phase 83) This is the BUILT-IN FALLBACK: the live catalogue (CATALOGUE, below) is loaded from res://data/pools/gimmicks.json - and a
## mod's gimmicks.json on top - by ensure_loaded(); this table is only used where those can't be read.
const BUILTIN_CATALOGUE: Dictionary = {
	"None": {"blurb": "No character: just a wrestler. Safe, but the fans never fall in love.", "side": "Either", "needs": {}},
	"Charismatic Showman": {"blurb": "Larger than life, works the crowd and lives for the spotlight.", "side": "Either",
		"needs": {"charisma": 0.35, "mic_skills": 0.35, "star_power": 0.15, "flair": 0.15}},
	"Cocky Veteran": {"blurb": "Been there, done that, and will tell you all about it.", "side": "Heel", "age_min": 32,
		"needs": {"mic_skills": 0.3, "star_power": 0.3, "composure": 0.2, "leadership": 0.2}},
	"Underdog": {"blurb": "Smaller, scrappier and never says die. The crowd roots for them.", "side": "Face", "weight_max": 235,
		"needs": {"determination": 0.4, "bravery": 0.3, "selling": 0.3}},
	"Silent Enforcer": {"blurb": "Says nothing, hits hard, and stares.", "side": "Heel",
		"needs": {"brawling": 0.3, "powerhouse": 0.3, "aggression": 0.2, "strength": 0.2}},
	"Monster Heel": {"blurb": "An unstoppable, terrifying giant.", "side": "Heel", "weight_min": 240,
		"needs": {"powerhouse": 0.35, "strength": 0.35, "aggression": 0.15, "star_power": 0.15}},
	"Technical Purist": {"blurb": "A serious student of the mat who respects the craft.", "side": "Either",
		"needs": {"technical": 0.35, "submission": 0.25, "composure": 0.2, "work_rate": 0.2}},
	"Hardcore Icon": {"blurb": "Bleeds for the fans and will fight anywhere.", "side": "Either",
		"needs": {"hardcore": 0.4, "bravery": 0.25, "resilience": 0.2, "aggression": 0.15}},
	"Masked Mystery": {"blurb": "Nobody knows who is under the mask. Everyone wants to.", "side": "Either",
		"needs": {"flair": 0.3, "agility": 0.2, "aerial_ability": 0.2, "charisma": 0.3}},
	"Corporate Suit": {"blurb": "Smooth, arrogant, and always at the top of the food chain.", "side": "Heel",
		"needs": {"mic_skills": 0.4, "charisma": 0.3, "leadership": 0.3}},
	"Rebel Outsider": {"blurb": "Plays by nobody's rules, and the crowd loves them for it.", "side": "Either",
		"needs": {"charisma": 0.3, "aggression": 0.3, "bravery": 0.2, "star_power": 0.2}},
	"High-Flying Daredevil": {"blurb": "Flips, dives and takes the risks no one else will.", "side": "Face", "age_max": 33,
		"needs": {"high_flying": 0.35, "aerial_ability": 0.25, "agility": 0.2, "bravery": 0.2}},
	"Fan Favourite": {"blurb": "The genuine article: the good guy everyone wants to win.", "side": "Face",
		"needs": {"charisma": 0.3, "star_power": 0.3, "determination": 0.2, "selling": 0.2}},
	"Foreign Menace": {"blurb": "An outsider with a sneer, who looks down on the local heroes.", "side": "Heel", "nationality": "not American",
		"needs": {"aggression": 0.3, "technical": 0.2, "mic_skills": 0.2, "star_power": 0.3}},
	"Patriot": {"blurb": "Wraps themselves in the flag and the crowd salutes.", "side": "Face", "nationality": "American",
		"needs": {"charisma": 0.3, "mic_skills": 0.25, "determination": 0.25, "strength": 0.2}},
	"Comedy Act": {"blurb": "Gets the laughs, and is much better than they look.", "side": "Either",
		"needs": {"charisma": 0.4, "mic_skills": 0.3, "flair": 0.3}},
	"Cult Leader": {"blurb": "Speaks softly, and a whole following hangs on every word.", "side": "Heel",
		"needs": {"mic_skills": 0.35, "charisma": 0.3, "leadership": 0.2, "star_power": 0.15}},
	"Street Brawler": {"blurb": "Tough as nails, from the wrong side of town.", "side": "Either",
		"needs": {"brawling": 0.4, "aggression": 0.3, "resilience": 0.3}},
	"Ring General": {"blurb": "The smartest man in the ring: always ten moves ahead.", "side": "Either",
		"needs": {"vision": 0.3, "work_rate": 0.3, "selling": 0.2, "leadership": 0.2}},
	"Living Legend": {"blurb": "A name from another era, still here and still respected.", "side": "Face", "age_min": 36,
		"needs": {"star_power": 0.4, "mic_skills": 0.3, "composure": 0.3}},
	"Submission Hunter": {"blurb": "Locks it in and waits for the tap - there's no escaping the hold once it's on.", "side": "Either",
		"needs": {"submission": 0.45, "technical": 0.25, "composure": 0.15, "aggression": 0.15}},
	"Wrecking Machine": {"blurb": "A blunt instrument built to run through people.", "side": "Heel",
		"needs": {"strength": 0.35, "powerhouse": 0.3, "brawling": 0.2, "aggression": 0.15}},
	"Anti-Hero": {"blurb": "Doesn't play by anyone's rulebook, but the crowd is on their side anyway.", "side": "Tweener",
		"needs": {"charisma": 0.3, "aggression": 0.25, "determination": 0.25, "bravery": 0.2}},
	"Trickster": {"blurb": "Mischief and misdirection - you never quite know which way they'll jump.", "side": "Tweener",
		"needs": {"flair": 0.35, "agility": 0.25, "charisma": 0.2, "composure": 0.2}},
	"Veteran Mentor": {"blurb": "The wise old head who has seen it all and is happy to pass it on.", "side": "Face", "age_min": 38,
		"needs": {"leadership": 0.35, "composure": 0.3, "star_power": 0.2, "determination": 0.15}},
	"Vicious Sadist": {"blurb": "Enjoys the damage more than the win.", "side": "Heel",
		"needs": {"aggression": 0.4, "hardcore": 0.25, "brawling": 0.2, "resilience": 0.15}},
	"Weapon Master": {"blurb": "A chair, a table, a ladder - whatever's nearest becomes the weapon of choice.", "side": "Heel",
		"needs": {"hardcore": 0.35, "aggression": 0.3, "flair": 0.2, "bravery": 0.15}},
	"Prodigy": {"blurb": "Too good, too young, and already being talked about as the future.", "side": "Face", "age_max": 25,
		"needs": {"star_power": 0.3, "work_rate": 0.3, "determination": 0.25, "charisma": 0.15}},
	"Old-School Grinder": {"blurb": "A throwback to a rougher era, and not shy about saying so.", "side": "Heel", "age_min": 34,
		"needs": {"technical": 0.3, "resilience": 0.3, "composure": 0.2, "aggression": 0.2}},
	"Glamorous Diva": {"blurb": "Too beautiful, too important, and always happy to remind you.", "side": "Heel",
		"needs": {"flair": 0.4, "charisma": 0.3, "composure": 0.3}},
	"Fired-Up Brawler": {"blurb": "Runs on heart and adrenaline, and never backs down from a fight.", "side": "Face",
		"needs": {"aggression": 0.3, "bravery": 0.3, "brawling": 0.25, "determination": 0.15}},
	"Chaotic Wildcard": {"blurb": "Nobody - the fans, the opponent, even themselves - knows what they'll do next.", "side": "Tweener",
		"needs": {"flair": 0.3, "aggression": 0.25, "charisma": 0.25, "bravery": 0.2}},
	"Company Man": {"blurb": "Follows the rules, respects the office, and always does it the right way.", "side": "Face",
		"needs": {"composure": 0.3, "leadership": 0.25, "mic_skills": 0.25, "determination": 0.2}},
	"Aerial Assassin": {"blurb": "Flies just as high as anyone, but lands with malice.", "side": "Heel",
		"needs": {"aerial_ability": 0.35, "high_flying": 0.25, "aggression": 0.2, "agility": 0.2}},
	"Foreign Aristocrat": {"blurb": "Looks down on the locals from a great and expensive height.", "side": "Heel", "nationality": "not American",
		"needs": {"mic_skills": 0.3, "charisma": 0.25, "composure": 0.25, "flair": 0.2}},
	"Rising Powerhouse": {"blurb": "Big, athletic, and only getting started.", "side": "Either",
		"needs": {"powerhouse": 0.35, "strength": 0.3, "work_rate": 0.2, "determination": 0.15}},
	"Cerebral Assassin": {"blurb": "Plans three moves ahead and never breaks a sweat doing it.", "side": "Heel",
		"needs": {"vision": 0.35, "technical": 0.3, "composure": 0.2, "aggression": 0.15}},
}

## (Phase 83) The live catalogue: gimmicks.json's "gimmicks" (each entry checked by _valid_entry - a bad one is skipped), then the
## active mod's gimmicks.json merged on top (its entries add to or replace the defaults; "replace_all": true swaps the whole catalogue).
## "None" is always there. Read it through the functions below, which make sure it is loaded.
static var CATALOGUE: Dictionary = BUILTIN_CATALOGUE.duplicate(true)
static var _loaded_generation: int = 0
const SIDES: Array[String] = ["Face", "Heel", "Tweener", "Either"]
const FLAVORS: Array[String] = ["plain", "menace", "showman", "technical", "outlaw", "mystery", "hero"]


static func ensure_loaded() -> void:
	if _loaded_generation != DataPools.generation:
		reload()


static func reload() -> void:
	_loaded_generation = DataPools.generation
	var catalogue: Dictionary = {}
	var base: Variant = DataPools._load(DataPools.POOL_DIR + "gimmicks.json")
	_merge_entries(catalogue, base, "res://data/pools/gimmicks.json")
	if catalogue.size() <= 1:
		catalogue = BUILTIN_CATALOGUE.duplicate(true)
	if DataPools.mod_has("gimmicks.json"):
		var modded: Variant = DataPools.read("gimmicks.json")
		if modded is Dictionary and bool((modded as Dictionary).get("replace_all", false)):
			var own: Dictionary = {}
			_merge_entries(own, modded, "the mod's gimmicks.json")
			if own.size() >= 1:
				catalogue = own
		else:
			_merge_entries(catalogue, modded, "the mod's gimmicks.json")
	if not catalogue.has("None"):
		catalogue["None"] = BUILTIN_CATALOGUE["None"].duplicate(true)
	CATALOGUE = catalogue


static func _merge_entries(into: Dictionary, data: Variant, source: String) -> void:
	if not (data is Dictionary) or not ((data as Dictionary).get("gimmicks", null) is Dictionary):
		return
	var entries: Dictionary = data["gimmicks"]
	for gimmick_name in entries:
		var problem: String = _valid_entry(entries[gimmick_name])
		if problem != "":
			DataPools._problem(source, "gimmick \"%s\" %s" % [gimmick_name, problem], "skipped")
			continue
		var entry: Dictionary = (entries[gimmick_name] as Dictionary).duplicate(true)
		# JSON numbers are floats: the age / weight rules are whole numbers.
		for key in ["age_min", "age_max", "weight_min", "weight_max"]:
			if entry.has(key):
				entry[key] = int(entry[key])
		into[String(gimmick_name)] = entry


## "" if a gimmicks.json entry can be used, or what is wrong with it.
static func _valid_entry(entry: Variant) -> String:
	if not (entry is Dictionary):
		return "is not an object"
	var d: Dictionary = entry
	if not (d.get("blurb", null) is String):
		return "has no blurb"
	if not SIDES.has(String(d.get("side", ""))):
		return "needs a side (one of %s)" % [SIDES]
	if not (d.get("needs", null) is Dictionary):
		return "needs a \"needs\" object (attribute -> weight)"
	var probe := Wrestler.new()
	for attribute in d["needs"]:
		if not (probe.get(String(attribute)) is int) or not (d["needs"][attribute] is float or d["needs"][attribute] is int):
			return "has an unknown attribute or weight: %s" % attribute
	for key in ["age_min", "age_max", "weight_min", "weight_max"]:
		if d.has(key) and not (d[key] is float or d[key] is int):
			return "has a non-number %s" % key
	if d.has("nationality") and not ["American", "not American"].has(String(d["nationality"])):
		return "has a nationality rule other than \"American\" / \"not American\""
	if d.has("flavor") and not FLAVORS.has(String(d["flavor"])):
		return "has an unknown flavor (one of %s)" % [FLAVORS]
	return ""


## Whether `gimmick_name` is in the (loaded) catalogue.
static func has_gimmick(gimmick_name: String) -> bool:
	ensure_loaded()
	return CATALOGUE.has(gimmick_name)


## A gimmick's flavor tag from gimmicks.json ("" if it has none - NamePool then uses its own table).
static func get_flavor(gimmick_name: String) -> String:
	ensure_loaded()
	return String(CATALOGUE.get(gimmick_name, {}).get("flavor", ""))


const FIT_WORDS: Array[String] = ["Poor", "Weak", "Decent", "Good", "Perfect"]
const TREND_WORDS: Array[String] = ["Cold", "Cool", "Warm", "Hot", "Red hot"]
const FANS_WORDS: Array[String] = ["Rejected", "Cold", "Lukewarm", "Popular", "Adored"]
const LIKING_WORDS: Array[String] = ["Hates it", "Unhappy", "Fine", "Happy", "Loves it"]


static func get_names() -> Array[String]:
	ensure_loaded()
	var names: Array[String] = []
	for gimmick_name in CATALOGUE:
		names.append(gimmick_name)
	return names


static func get_blurb(gimmick_name: String) -> String:
	ensure_loaded()
	return String(CATALOGUE.get(gimmick_name, CATALOGUE["None"])["blurb"])


# --- Fit ---------------------------------------------------------------------------------------

## How well a gimmick suits a wrestler right now (0-100).
static func get_fit(w: Wrestler, gimmick_name: String) -> int:
	ensure_loaded()
	if gimmick_name == "None" or not CATALOGUE.has(gimmick_name):
		return 50
	var info: Dictionary = CATALOGUE[gimmick_name]
	var score: float = 0.0
	for attribute in info["needs"]:
		score += float(w.get(attribute)) * float(info["needs"][attribute])
	# Most wrestlers score near 50: stretch it so the good and bad fits stand out.
	score = 50.0 + (score - 48.0) * 1.4
	var side: String = info["side"]
	if side != "Either" and w.disposition != side:
		# A Tweener gimmick on a Face/Heel (or vice versa) is a partial mismatch, not the full
		# Face-vs-Heel clash - Tweener sits between the two, not opposite either of them.
		score -= 6.0 if (w.disposition == "Tweener" or side == "Tweener") else 22.0
	if info.has("age_min") and w.age < int(info["age_min"]):
		score -= (int(info["age_min"]) - w.age) * 3.0
	if info.has("age_max") and w.age > int(info["age_max"]):
		score -= (w.age - int(info["age_max"])) * 3.0
	if info.has("weight_min") and w.weight_lbs < int(info["weight_min"]):
		score -= (int(info["weight_min"]) - w.weight_lbs) * 0.4
	if info.has("weight_max") and w.weight_lbs > int(info["weight_max"]):
		score -= (w.weight_lbs - int(info["weight_max"])) * 0.4
	if info.has("nationality"):
		var is_american: bool = w.nationality == "American"
		var wanted_american: bool = info["nationality"] == "American"
		score += 8.0 if is_american == wanted_american else -8.0
	return clampi(int(round(score)), 0, 100)


static func get_fit_word(fit: int) -> String:
	return FIT_WORDS[0 if fit < 30 else (1 if fit < 45 else (2 if fit < 60 else (3 if fit < 75 else 4)))]


static func get_fit_index(fit: int) -> int:
	return 0 if fit < 30 else (1 if fit < 45 else (2 if fit < 60 else (3 if fit < 75 else 4)))


## Every gimmick ranked by how well it suits this wrestler, best first: [{"name", "fit"}].
static func get_ranked(w: Wrestler) -> Array[Dictionary]:
	ensure_loaded()
	var ranked: Array[Dictionary] = []
	for gimmick_name in CATALOGUE:
		ranked.append({"name": gimmick_name, "fit": get_fit(w, gimmick_name)})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["fit"] > b["fit"])
	return ranked


## The character they would love to play: one of the three that suit them best (not "None"),
## chosen in a way that is always the same for the same wrestler.
static func get_dream(w: Wrestler) -> String:
	var options: Array[String] = []
	for entry in get_ranked(w):
		if entry["name"] != "None":
			options.append(entry["name"])
		if options.size() == 3:
			break
	return options[absi(hash(w.wrestler_name)) % options.size()]


## A fitting gimmick for a new wrestler: mostly one of the best few, sometimes none at all.
static func pick_for(w: Wrestler) -> String:
	if randf() < 0.08:
		return "None"
	var top: Array[Dictionary] = []
	for entry in get_ranked(w):
		if entry["name"] != "None":
			top.append(entry)
		if top.size() == 5:
			break
	var total: float = 0.0
	for entry in top:
		total += pow(float(entry["fit"]), 2.0)
	var roll: float = randf() * total
	for entry in top:
		roll -= pow(float(entry["fit"]), 2.0)
		if roll <= 0.0:
			return entry["name"]
	return top[0]["name"]


## Sets a brand-new wrestler up with a gimmick the fans and the wrestler already have some
## feeling about. Called by the generator.
## `forced_gimmick`: skip the usual "fits and fans already have a feeling about it" pick and use
## this one instead (a mod's Importer overriding a generated wrestler's character) - "" (default)
## picks one the normal way.
static func initialize(w: Wrestler, forced_gimmick: String = "") -> void:
	w.gimmick = forced_gimmick if has_gimmick(forced_gimmick) else pick_for(w)
	var fit: int = get_fit(w, w.gimmick)
	w.gimmick_since_day = -randi_range(0, 360)
	w.gimmick_over = clampi(int(round(fit * 0.6 + 20.0 + randf_range(-10.0, 10.0))), 5, 95)
	w.gimmick_liking = clampi(int(round(fit * 0.7 + w.gimmick_over * 0.3 + randf_range(-6.0, 6.0))), 5, 95)
	w.last_gimmick_change_day = -999


# --- Fans and the wrestler's view --------------------------------------------------------------

static func get_months_in_gimmick(w: Wrestler) -> int:
	return maxi(int((GameState.get_total_days_elapsed() - w.gimmick_since_day) / 30.0), 0)


static func get_staleness(w: Wrestler) -> float:
	return minf(maxf(get_months_in_gimmick(w) - STALE_AFTER_MONTHS, 0) * 1.2, 20.0)


## Where the fans' reaction is heading: the fit and the gimmick's trend, less staleness - (phase 112) less the roster's fatigue with the
## character, plus a catchphrase that has caught on.
static func get_fan_target(w: Wrestler) -> float:
	if w.gimmick == "None":
		return 45.0
	return get_fit(w, w.gimmick) * 0.55 + get_trend(w.gimmick) * 0.35 + 10.0 - get_staleness(w) - get_saturation_penalty(w) + get_catchphrase_bonus(w)


## (Phase 112) How many others on the roster work the same gimmick, and what it costs (see the notes at the top).
static func get_roster_count(gimmick_name: String) -> int:
	var count: int = 0
	for other in GameState.roster:
		if other.gimmick == gimmick_name:
			count += 1
	return count


static func get_saturation_penalty(w: Wrestler) -> float:
	if w.gimmick == "None" or not GameState.roster.has(w):
		return 0.0
	return clampf((get_roster_count(w.gimmick) - get_free_copies()) * SATURATION_PER, 0.0, SATURATION_MAX)


## How many wrestlers can work one character before the crowd tires of it (see the notes at the top).
static func get_free_copies() -> int:
	return maxi(int(round(GameState.roster.size() / float(SATURATION_FREE_PER))), SATURATION_FREE_MIN)


static func get_catchphrase_bonus(w: Wrestler) -> float:
	if w.catchphrase == "":
		return 0.0
	return CATCHPHRASE_MAX * clampf(w.mic_skills / 100.0, 0.2, 1.0)


## (Phase 112) Lines that would suit their character (by its flavour), for the profile's catchphrase picker.
static func suggest_catchphrases(w: Wrestler) -> Array[String]:
	var flavor: String = get_flavor(w.gimmick)
	var lines: Array[String] = []
	lines.assign(CATCHPHRASES.get(flavor if flavor != "" else "plain", CATCHPHRASES["plain"]))
	return lines


static func set_catchphrase(w: Wrestler, line: String) -> void:
	w.catchphrase = line.strip_edges().left(60)


## (Phase 112) The crowd's taste in characters at a show in `region`, for a match: {"crowd": stars, "note"} or {} when nobody in it is a
## character the region loves or dislikes (see REGION_TASTES).
static func get_region_crowd(region: String, sides: Array) -> Dictionary:
	var taste: Dictionary = REGION_TASTES.get(region, {})
	if taste.is_empty():
		return {}
	var loved: Array[String] = []
	var disliked: Array[String] = []
	var people: int = 0
	for side in sides:
		for w: Wrestler in side:
			people += 1
			var flavor: String = get_flavor(w.gimmick) if w.gimmick != "None" else ""
			if flavor == "":
				continue
			if (taste["love"] as Array).has(flavor):
				loved.append(Personas.display_of(w))
			elif (taste["dislike"] as Array).has(flavor):
				disliked.append(Personas.display_of(w))
	if people == 0 or (loved.is_empty() and disliked.is_empty()):
		return {}
	var crowd: float = (REGION_LOVE * loved.size() - REGION_DISLIKE * disliked.size()) / sqrt(float(people))
	if absf(crowd) < 0.05:
		return {}
	var note: String = ("Note: the %s crowd loves a character like %s." % [region, MatchTypes.join_names(loved)]) if crowd > 0.0 else ("Note: the %s crowd doesn't care for a character like %s." % [region, MatchTypes.join_names(disliked)])
	return {"crowd": snappedf(crowd, 0.05), "note": note}


## (Phase 112) What their character could grow into: gimmicks of the same flavour (not None, not this one) whose side suits them.
static func get_evolutions(w: Wrestler) -> Array[String]:
	var flavor: String = get_flavor(w.gimmick)
	var found: Array[String] = []
	if w.gimmick == "None" or flavor == "":
		return found
	for gimmick_name in get_names():
		if gimmick_name == w.gimmick or gimmick_name == "None" or get_flavor(gimmick_name) != flavor:
			continue
		var side: String = String(CATALOGUE[gimmick_name].get("side", "Either"))
		if side == "Either" or side == w.disposition or side == "Tweener" or w.disposition == "Tweener":
			found.append(gimmick_name)
	return found


## (Phase 112) Why they can't evolve into `new_gimmick` now ("" if they can).
static func check_can_evolve(w: Wrestler, new_gimmick: String) -> String:
	var problem: String = check_can_change(w)
	if problem != "":
		return problem
	if get_months_in_gimmick(w) < EVOLVE_MIN_MONTHS:
		return "%s has only been %s for %s - a character needs %d months to grow." % [w.wrestler_name, w.gimmick, UITheme.plural(get_months_in_gimmick(w), "month"), EVOLVE_MIN_MONTHS]
	if not get_evolutions(w).has(new_gimmick):
		return "%s isn't a natural next step for %s." % [new_gimmick, w.gimmick]
	return ""


## (Phase 112) Grows their character into a related one, keeping most of the fans (see the notes at the top). Returns {"ok", "text"}.
static func evolve(w: Wrestler, new_gimmick: String) -> Dictionary:
	var problem: String = check_can_evolve(w, new_gimmick)
	if problem != "":
		return {"ok": false, "text": problem}
	var old: String = w.gimmick
	var kept: int = int(round(w.gimmick_over * EVOLVE_KEEP))
	if GameState.finances != null:
		Finances.record_expense("Production", int(round(get_change_cost(w) * EVOLVE_COST)), "Evolved look - %s" % w.wrestler_name)
	w.gimmick = new_gimmick
	w.gimmick_since_day = GameState.get_total_days_elapsed()
	w.last_gimmick_change_day = GameState.get_total_days_elapsed()
	w.gimmick_over = clampi(kept, 10, 100)
	w.gimmick_liking = clampi(int(round(get_fit(w, new_gimmick) * 0.7 + (15.0 if new_gimmick == get_dream(w) else 0.0) + 5.0)), 5, 100)
	return {"ok": true, "text": "%s has grown from %s into %s - the fans came along with them." % [w.wrestler_name, old, new_gimmick]}


static func get_liking_target(w: Wrestler) -> float:
	var target: float = get_fit(w, w.gimmick) * 0.7 + w.gimmick_over * 0.3
	if w.gimmick != "None" and w.gimmick == get_dream(w):
		target += 12.0
	return target


static func get_fans_word(over: int) -> String:
	return FANS_WORDS[0 if over < 25 else (1 if over < 45 else (2 if over < 60 else (3 if over < 75 else 4)))]


static func get_fans_index(over: int) -> int:
	return 0 if over < 25 else (1 if over < 45 else (2 if over < 60 else (3 if over < 75 else 4)))


static func get_liking_word(liking: int) -> String:
	return LIKING_WORDS[0 if liking < 25 else (1 if liking < 45 else (2 if liking < 65 else (3 if liking < 82 else 4)))]


## How a wrestler would feel about a gimmick if they took it on (the same words as their
## liking): the fit, with a bonus if it is their dream character.
static func get_predicted_liking(w: Wrestler, gimmick_name: String) -> int:
	return clampi(int(round(get_fit(w, gimmick_name) * 0.7 + (15.0 if gimmick_name == get_dream(w) else 0.0))), 0, 100)


static func get_liking_index(liking: int) -> int:
	return 0 if liking < 25 else (1 if liking < 45 else (2 if liking < 65 else (3 if liking < 82 else 4)))


## Extra (or lost) points of draw in a match from how the fans feel about this character.
static func get_draw_bonus(w: Wrestler) -> float:
	return (w.gimmick_over - 50) * 0.2


## Popularity GAINS scale with it: x0.8 (rejected) to x1.2 (adored).
static func get_gain_multiplier(w: Wrestler) -> float:
	return 0.8 + w.gimmick_over / 250.0


# --- Trends -----------------------------------------------------------------------------------------

static func create_trends() -> Dictionary:
	ensure_loaded()
	var trends: Dictionary = {}
	for gimmick_name in CATALOGUE:
		trends[gimmick_name] = randi_range(30, 70)
	return trends


## How hot this gimmick is with the fans right now (0-100).
static func get_trend(gimmick_name: String) -> int:
	if gimmick_name == "None":
		return 40
	if not GameState.gimmick_trends.has(gimmick_name):
		GameState.gimmick_trends[gimmick_name] = randi_range(30, 70)
	return int(GameState.gimmick_trends[gimmick_name])


static func get_trend_word(trend: int) -> String:
	return TREND_WORDS[0 if trend < 30 else (1 if trend < 45 else (2 if trend < 60 else (3 if trend < 75 else 4)))]


static func get_trend_index(trend: int) -> int:
	return 0 if trend < 30 else (1 if trend < 45 else (2 if trend < 60 else (3 if trend < 75 else 4)))


# --- Time passing ---------------------------------------------------------------------------------------

## Every 1st of the month: fans' tastes drift. Each gimmick's heat wanders (and is pulled back
## towards the middle, so nothing stays hot or cold forever).
static func monthly_update() -> void:
	ensure_loaded()
	for gimmick_name in CATALOGUE:
		if gimmick_name == "None":
			continue
		var heat: int = get_trend(gimmick_name)
		heat += randi_range(-6, 6) + int(round((50 - heat) * 0.1))
		# (Phase 112) Absence makes the heart grow fonder; everyone doing it wears it out.
		var count: int = get_roster_count(gimmick_name)
		if count == 0:
			heat += NOSTALGIA_DRIFT
		elif count >= OVEREXPOSED:
			heat -= count - OVEREXPOSED + 1
		GameState.gimmick_trends[gimmick_name] = clampi(heat, 10, 95)


## Every Monday: the fans' reaction and the wrestler's own view move a little towards where
## they are heading; an unhappy wrestler's morale suffers.
static func weekly_update() -> void:
	var week: int = int(GameState.get_total_days_elapsed() / 7.0)
	for w in GameState.roster:
		update_week(w, week)


## One wrestler's week: the fans' reaction and their own view of the gimmick they are working (their ACTIVE persona, if they have several) move a little.
static func update_week(w: Wrestler, week: int) -> void:
	w.gimmick_over = clampi(w.gimmick_over + clampi(int(round(get_fan_target(w) - w.gimmick_over)), -3, 3), 0, 100)
	w.gimmick_liking = clampi(w.gimmick_liking + clampi(int(round(get_liking_target(w) - w.gimmick_liking)), -3, 3), 0, 100)
	if w.gimmick_liking < 25:
		w.morale = maxi(w.morale - 2, 0)
	elif w.gimmick_liking < 45:
		w.morale = maxi(w.morale - 1, 0)
	elif w.gimmick_liking >= 82:
		w.morale = mini(w.morale + 1, 100)
	if get_months_in_gimmick(w) == STALE_AFTER_MONTHS and w.gimmick != "None":
		Inbox.post("Roster", "%s's gimmick is getting stale" % w.wrestler_name,
			"The fans have seen %s as %s for a year and a half, and the reaction is cooling. A change could freshen things up." % [w.wrestler_name, w.gimmick],
			"wrestler:%s" % w.wrestler_name, "stale:%s:%s" % [w.wrestler_name, w.gimmick])
	if w.gimmick_over < 30 and w.gimmick != "None" and get_months_in_gimmick(w) >= 3:
		Inbox.post("Roster", "The fans have turned on %s's gimmick" % w.wrestler_name,
			"The crowd isn't buying %s as %s. It's costing them popularity. Consider changing it." % [w.wrestler_name, w.gimmick],
			"wrestler:%s" % w.wrestler_name, "rejected:%s:%d" % [w.wrestler_name, int(week / 8.0)])


# --- Changing a gimmick -------------------------------------------------------------------------------

static func get_change_cost(w: Wrestler) -> int:
	return w.salary_per_show * CHANGE_COST_SHOWS


## "" if the gimmick can be changed now, or the reason it can't.
static func check_can_change(w: Wrestler, wrestler_asked: bool = false) -> String:
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	if not wrestler_asked:
		var days_left: int = CHANGE_COOLDOWN_DAYS - (GameState.get_total_days_elapsed() - w.last_gimmick_change_day)
		if days_left > 0:
			return "%s only just changed gimmick: wait %s." % [w.wrestler_name, UITheme.plural(days_left, "more day")]
		if GameState.finances != null and GameState.finances.balance < get_change_cost(w):
			return "You can't afford the %s for a new look." % UITheme.money(get_change_cost(w))
	return ""


## Gives a wrestler a new gimmick. `wrestler_asked`: they requested it (no wait, no cost).
## Returns {"ok": bool, "text": String}. The fans start cold; the wrestler is pleased or
## upset depending on how they feel about the new character.
static func change(w: Wrestler, new_gimmick: String, wrestler_asked: bool = false) -> Dictionary:
	var error: String = check_can_change(w, wrestler_asked)
	if error != "":
		return {"ok": false, "text": error}
	if new_gimmick == w.gimmick or not has_gimmick(new_gimmick):
		return {"ok": false, "text": "That is what they already are."}
	var old_fit: int = get_fit(w, w.gimmick)
	var new_fit: int = get_fit(w, new_gimmick)
	if not wrestler_asked and GameState.finances != null:
		Finances.record_expense("Production", get_change_cost(w), "New look - %s" % w.wrestler_name)
	w.gimmick = new_gimmick
	w.gimmick_since_day = GameState.get_total_days_elapsed()
	w.last_gimmick_change_day = GameState.get_total_days_elapsed()
	# The fans need time to buy in; better if it fits.
	w.gimmick_over = clampi(int(round(25.0 + (new_fit - 50) * 0.2)), 10, 45)
	w.gimmick_liking = clampi(int(round(new_fit * 0.7 + (15.0 if new_gimmick == get_dream(w) else 0.0) + (10.0 if wrestler_asked else 0.0))), 5, 100)
	var mood: int = 0
	if new_gimmick == get_dream(w) or wrestler_asked:
		mood = 8
	elif new_fit < old_fit - 10:
		mood = -6
	elif new_fit > old_fit + 10:
		mood = 4
	w.morale = clampi(w.morale + mood, 0, 100)
	var text: String = "%s is now \"%s\". The fans will need time to get used to it." % [w.wrestler_name, new_gimmick]
	if mood > 0:
		text += " %s is pleased with the change." % w.wrestler_name.split(" ")[0]
	elif mood < 0:
		text += " %s isn't happy: it doesn't suit them." % w.wrestler_name.split(" ")[0]
	return {"ok": true, "text": text}
