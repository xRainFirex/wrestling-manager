extends RefCounted
class_name Personalities

## WRESTLER PERSONALITY - pure logic, no UI. Each wrestler has a `personality` (Wrestler.personality), one of the five below, rolled when they are generated from their mental
## attributes (a determined one is Ambitious, an aggressive, rattled one Volatile...). It is who they are backstage, and for now what decides how well two people get on when
## one teaches the other: see Mentorship.get_compatibility, which scores a mentor and a mentee on personality (PAIR_SCORES), side (face / heel) and preferred in-ring style.
## (Staff have their own personalities: StaffProfile.PERSONALITIES.)

const NAMES: Array[String] = ["Professional", "Ambitious", "Loyal", "Volatile", "Laid-back"]
const DEFAULT: String = "Professional"

const DESCRIPTIONS: Dictionary = {
	"Professional": "Turns up, does the job and helps others do theirs. Steady with almost anyone.",
	"Ambitious": "Hungry to get to the top. Learns fast from someone they respect and can't stand being held back or overshadowed.",
	"Loyal": "Sticks by the people who back them. Works well with almost anyone.",
	"Volatile": "Hot-headed and unpredictable: brilliant one day, impossible the next. Clashes with proud, hungry types.",
	"Laid-back": "Nothing fazes them and nothing hurries them. Easy company, but not a driven teacher or student.",
}

## How a MENTOR of one personality (the outer key) gets on with a MENTEE of another (the inner key): -50 (a clash) to +50 (a natural fit).
const PAIR_SCORES: Dictionary = {
	"Professional": {"Professional": 25, "Ambitious": 30, "Loyal": 20, "Volatile": 5, "Laid-back": 10},
	"Ambitious": {"Professional": 5, "Ambitious": -25, "Loyal": 5, "Volatile": -10, "Laid-back": 0},
	"Loyal": {"Professional": 20, "Ambitious": 20, "Loyal": 25, "Volatile": 15, "Laid-back": 15},
	"Volatile": {"Professional": -15, "Ambitious": -45, "Loyal": -5, "Volatile": -40, "Laid-back": -20},
	"Laid-back": {"Professional": 0, "Ambitious": -25, "Loyal": 10, "Volatile": -5, "Laid-back": 5},
}


## A personality for this wrestler, weighted by their mental attributes (call after they are set).
static func roll(w: Wrestler) -> String:
	var scores: Dictionary = {
		"Professional": 30.0 + (w.work_rate + w.composure + w.concentration) / 3.0 * 0.6,
		"Ambitious": 15.0 + w.determination * 0.6 + w.aggression * 0.2,
		"Loyal": 20.0 + w.teamwork * 0.5 + w.leadership * 0.2,
		"Volatile": 10.0 + w.aggression * 0.5 + (100 - w.composure) * 0.4,
		"Laid-back": 20.0 + (100 - w.determination) * 0.5 + (100 - w.aggression) * 0.2,
	}
	var total: float = 0.0
	for personality in NAMES:
		scores[personality] = float(scores[personality]) * float(scores[personality])
		total += float(scores[personality])
	var pick: float = randf() * total
	for personality in NAMES:
		pick -= float(scores[personality])
		if pick <= 0.0:
			return personality
	return DEFAULT


static func get_description(personality: String) -> String:
	return String(DESCRIPTIONS.get(personality, ""))


## The mentor / mentee personality score (0 for a personality it doesn't know).
static func get_pair_score(mentor_personality: String, mentee_personality: String) -> int:
	return int(PAIR_SCORES.get(mentor_personality, {}).get(mentee_personality, 0))
