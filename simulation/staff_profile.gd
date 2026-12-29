extends RefCounted
class_name StaffProfile

## What a member of staff is actually GOOD at - pure logic, no UI. Every StaffMember
## has an `attributes` Dictionary (attribute key -> 0-100), grouped like a Football
## Manager staff profile: Coaching, Scouting, Mental and Knowledge. Each ROLE cares
## about a handful of them (ROLE_KEYS, with weights): a person's overall `ability`
## (the stars you see in tables, and what most staff effects scale with) is the weighted
## average of the attributes their role cares about. The rest of the profile still
## matters where a system uses it - see the notes on each attribute - and makes people
## with the same stars different: a Head Trainer who is a technical specialist and
## great with youngsters is a different hire from a brawling specialist who works
## best with veterans.
##
## Staff.gd asks this class for the profile and uses it in the rules; the Staff
## profile screen displays it.

## The attributes, by group. (Key names are what is stored.)
const GROUPS: Dictionary = {
	"Coaching": ["brawling", "technical", "submission", "high_flying", "hardcore", "powerhouse",
		"psychology", "fitness", "promos", "young", "veterans"],
	"Scouting": ["judging_ability", "judging_potential"],
	"Mental": ["adaptability", "determination", "discipline", "motivating", "people_management"],
	"Knowledge": ["wrestling_knowledge", "medical_knowledge", "sports_science", "creativity",
		"presentation", "officiating", "negotiating", "finance", "marketing"],
}

## Display names.
const NAMES: Dictionary = {
	"brawling": "Brawling", "technical": "Technical", "submission": "Submission",
	"high_flying": "High Flying", "hardcore": "Hardcore", "powerhouse": "Powerhouse",
	"psychology": "Ring Psychology", "fitness": "Fitness", "promos": "Promos & Character",
	"young": "Working with Youngsters", "veterans": "Working with Veterans",
	"judging_ability": "Judging Ability", "judging_potential": "Judging Potential",
	"adaptability": "Adaptability", "determination": "Determination", "discipline": "Discipline",
	"motivating": "Motivating", "people_management": "People Management",
	"wrestling_knowledge": "Wrestling Knowledge", "medical_knowledge": "Physiotherapy",
	"sports_science": "Sports Science", "creativity": "Creativity", "presentation": "Presentation",
	"officiating": "Officiating", "negotiating": "Negotiating", "finance": "Financial Acumen",
	"marketing": "Marketing",
}

## What each attribute does (shown as a tooltip on the profile).
const BLURBS: Dictionary = {
	"brawling": "How well they coach the brawling style. A trainer is likelier to develop the styles they know best.",
	"technical": "How well they coach the technical style.",
	"submission": "How well they coach the submission style.",
	"high_flying": "How well they coach the high-flying style.",
	"hardcore": "How well they coach the hardcore style.",
	"powerhouse": "How well they coach the powerhouse style.",
	"psychology": "Teaching selling, vision, teamwork and how to tell a match.",
	"fitness": "Conditioning and physical development.",
	"promos": "Teaching charisma, mic skills and presence.",
	"young": "How well they develop wrestlers under 25 (and academy trainees). Below 50 they hold them back.",
	"veterans": "How well they work with wrestlers of 32 and over, who are harder to teach.",
	"judging_ability": "How accurately they read a wrestler's CURRENT ability when scouting.",
	"judging_potential": "How accurately they read a wrestler's POTENTIAL when scouting.",
	"adaptability": "How quickly a new hire settles in (everyone is a little rusty for their first three months).",
	"determination": "Keeps going when times are hard: morale falls less when the promotion loses money.",
	"discipline": "Holds standards up: low morale hurts their work less.",
	"motivating": "Coaches with a high rating drive their wrestlers to work harder, so they develop faster.",
	"people_management": "Handling egos and keeping people happy.",
	"wrestling_knowledge": "Understanding of the business: booking, match structure, what works.",
	"medical_knowledge": "Treating and preventing injuries.",
	"sports_science": "Training loads, recovery and conditioning science.",
	"creativity": "Coming up with storylines and angles people want to see.",
	"presentation": "Production values, on-camera polish and delivery.",
	"officiating": "Refereeing: consistency, awareness and control of a match.",
	"negotiating": "Getting good deals with sponsors, staff and suppliers.",
	"finance": "Keeping the books tight.",
	"marketing": "Selling the product to fans and sponsors.",
}

## The six wrestling styles among the coaching attributes.
const STYLES: Array[String] = ["brawling", "technical", "submission", "high_flying", "hardcore", "powerhouse"]

## Which attributes each role is judged on, and how much each counts. "styles" is
## shorthand for "all six wrestling styles together" (its weight is split six ways).
const ROLE_KEYS: Dictionary = {
	"Road Agent": {"wrestling_knowledge": 0.35, "psychology": 0.25, "people_management": 0.2, "adaptability": 0.1, "discipline": 0.1},
	"Referee": {"officiating": 0.45, "discipline": 0.2, "wrestling_knowledge": 0.2, "determination": 0.15},
	"Announcer": {"presentation": 0.4, "wrestling_knowledge": 0.25, "promos": 0.2, "adaptability": 0.15},
	"Head Booker": {"creativity": 0.35, "wrestling_knowledge": 0.3, "psychology": 0.2, "people_management": 0.15},
	"Writer": {"creativity": 0.45, "wrestling_knowledge": 0.3, "presentation": 0.15, "adaptability": 0.1},
	"Interviewer": {"promos": 0.35, "presentation": 0.3, "adaptability": 0.2, "people_management": 0.15},
	"Production Manager": {"presentation": 0.4, "adaptability": 0.2, "discipline": 0.2, "negotiating": 0.1, "creativity": 0.1},
	"Manager": {"promos": 0.35, "presentation": 0.25, "motivating": 0.2, "wrestling_knowledge": 0.2},
	"Head Trainer": {"styles": 0.35, "psychology": 0.2, "wrestling_knowledge": 0.15, "motivating": 0.1, "discipline": 0.1, "young": 0.05, "veterans": 0.05},
	"Strength Coach": {"fitness": 0.5, "sports_science": 0.25, "discipline": 0.15, "motivating": 0.1},
	"Promo Coach": {"promos": 0.5, "presentation": 0.15, "motivating": 0.15, "people_management": 0.1, "young": 0.05, "veterans": 0.05},
	"Development Coach": {"young": 0.35, "judging_potential": 0.15, "styles": 0.2, "psychology": 0.1, "motivating": 0.1, "determination": 0.1},
	"Physio": {"medical_knowledge": 0.5, "sports_science": 0.25, "adaptability": 0.15, "discipline": 0.1},
	"Talent Relations": {"people_management": 0.5, "motivating": 0.2, "adaptability": 0.15, "negotiating": 0.15},
	"Scout": {"judging_ability": 0.35, "judging_potential": 0.35, "wrestling_knowledge": 0.15, "adaptability": 0.15},
	# (Phase 64) What makes a translator good backstage: they work between people.
	"Translator": {"people_management": 0.4, "adaptability": 0.3, "presentation": 0.15, "discipline": 0.15},
	"Marketing Manager": {"marketing": 0.5, "negotiating": 0.2, "creativity": 0.15, "presentation": 0.15},
	"Accountant": {"finance": 0.55, "negotiating": 0.2, "discipline": 0.15, "adaptability": 0.1},
}

## Personalities. Each does something small but real (see Staff).
const PERSONALITIES: Dictionary = {
	"Professional": "Keeps their head down when the money is tight: morale barely falls while the promotion is in the red.",
	"Ambitious": "Wants to get on. Asks for a 10% rise (not 5%) when a contract is renewed.",
	"Loyal": "Sticks by you. Happy to renew their contract even when morale is fairly low.",
	"Volatile": "Moods swing week to week (up or down by a few points).",
	"Laid-back": "Nothing bothers them. Their morale settles a little higher than most.",
}


## The attribute -> weight map for a role, with "styles" spread over the six styles.
static func expand_keys(role: String) -> Dictionary:
	var keys: Dictionary = {}
	var spec: Dictionary = ROLE_KEYS.get(role, {})
	for key in spec:
		if key == "styles":
			for style in STYLES:
				keys[style] = float(spec[key]) / STYLES.size()
		else:
			keys[key] = float(spec[key])
	return keys


static func is_key(role: String, attribute: String) -> bool:
	return expand_keys(role).has(attribute)


## A person's overall ability (0-100): the weighted average of what their role cares about.
static func compute_ability(role: String, attributes: Dictionary) -> int:
	var keys: Dictionary = expand_keys(role)
	if keys.is_empty() or attributes.is_empty():
		return 50
	var total: float = 0.0
	var weights: float = 0.0
	for key in keys:
		total += float(attributes.get(key, 0)) * float(keys[key])
		weights += float(keys[key])
	return clampi(int(round(total / weights)), 1, 99)


## A fresh profile for a person in `role` who should end up roughly `target` in ability.
static func generate(role: String, target: int) -> Dictionary:
	var keys: Dictionary = expand_keys(role)
	var attributes: Dictionary = {}
	for group in GROUPS:
		for key in GROUPS[group]:
			if keys.has(key):
				attributes[key] = clampi(target + randi_range(-9, 9), 5, 99)
			elif group == "Mental":
				attributes[key] = clampi(randi_range(28, 68), 5, 99)
			else:
				# Things outside their job: a bit of general knack, usually well below their trade.
				attributes[key] = clampi(randi_range(10, 42), 5, 99)

	# Coaches specialise: one or two styles they know best, the rest weaker.
	var coaches_styles: bool = false
	for style in STYLES:
		if keys.has(style):
			coaches_styles = true
	if coaches_styles:
		var favourites: Array[String] = []
		var favourite_count: int = randi_range(1, 2)
		while favourites.size() < favourite_count:
			var pick: String = STYLES[randi() % STYLES.size()]
			if not favourites.has(pick):
				favourites.append(pick)
		for style in STYLES:
			if favourites.has(style):
				attributes[style] = clampi(target + randi_range(8, 20), 5, 99)
			else:
				attributes[style] = clampi(target - randi_range(4, 16), 5, 99)

	# Some are better with youngsters, some with veterans.
	if keys.has("young") or keys.has("veterans"):
		var lean: int = randi_range(-14, 14)
		attributes["young"] = clampi(int(attributes["young"]) + lean, 5, 99)
		attributes["veterans"] = clampi(int(attributes["veterans"]) - lean, 5, 99)
	return attributes


static func random_personality() -> String:
	var names: Array = PERSONALITIES.keys()
	return names[randi() % names.size()]


## One attribute of a person; `fallback` if they have no profile (e.g. hand-made in tests).
static func get_attr(member: StaffMember, key: String, fallback: int = 0) -> int:
	return int(member.attributes.get(key, fallback))


## The style this person coaches best ("" if they have no style skills).
static func get_best_style(member: StaffMember) -> String:
	var best: String = ""
	var best_value: int = -1
	for style in STYLES:
		var value: int = get_attr(member, style, -1)
		if value > best_value:
			best_value = value
			best = style
	return best if best_value >= 0 else ""


## Their strongest attributes overall, best first: [{"key", "name", "value"}]. A quick
## "best at" summary for tables.
static func get_top_attributes(member: StaffMember, count: int = 2) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	# What they are best at WITHIN their trade (the attributes their role is judged on);
	# a profile with no role keys (hand-made) considers everything.
	var keys: Dictionary = expand_keys(member.role)
	for key in member.attributes:
		if keys.is_empty() or keys.has(key):
			list.append({"key": key, "name": NAMES.get(key, key), "value": int(member.attributes[key])})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["value"] > b["value"])
	return list.slice(0, count)


## "Technical, Working with Youngsters" for tables.
static func get_summary(member: StaffMember) -> String:
	var names: Array[String] = []
	for entry in get_top_attributes(member, 2):
		names.append(entry["name"])
	return ", ".join(names)


## A word for an attribute value (like Football Manager's poor / average / good ...).
static func get_level_word(value: int) -> String:
	if value >= 85:
		return "Elite"
	if value >= 70:
		return "Excellent"
	if value >= 55:
		return "Good"
	if value >= 40:
		return "Average"
	if value >= 25:
		return "Poor"
	return "Very poor"
