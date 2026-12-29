extends RefCounted
class_name Languages

## NATIONALITIES AND LANGUAGES (phase 64) - pure logic, no UI. Every wrestler and member of staff has a nationality (already)
## and now the LANGUAGES they speak (Wrestler.languages / StaffMember.languages). Those are filled in lazily the first time
## anything asks (ensure): their native language (from NATIONALITY_INFO), and sometimes a second one - a foreign worker has
## often picked up English on the road, and a sharp or well-travelled native English speaker may speak Spanish, Japanese...
## A Translator (a Support staff role) speaks two or three.
##
## What it does:
## - A MATCH where two workers share no language (and nobody in it, nor a Translator on staff, speaks a language of each)
##   loses COMM_PENALTY stars of quality - they can't call spots (get_match_barrier, from MatchEngine.book).
## - A GROUP starts with a little more chemistry when its members share a nationality or a language, and less when they
##   can't talk (get_chemistry_modifier, from Factions.create); a team that can't talk also gels more slowly (Factions.record_match).
## - FRIENDSHIPS form more easily between people who share a language, and countrymen far from home bond (Relationships).
## - On an OVERSEAS show, a native English speaker who speaks the local language gets a hotter crowd (Market.get_language_crowd_bonus).
## - LANGUAGE COURSES (Training.start_language_course) teach a wrestler a new one.

## Nationality -> the country code shown on the roster table and the native language.
const NATIONALITY_INFO: Dictionary = {
	"American": {"code": "USA", "language": "English"}, "Argentine": {"code": "ARG", "language": "Spanish"},
	"Australian": {"code": "AUS", "language": "English"}, "Brazilian": {"code": "BRA", "language": "Portuguese"},
	"British": {"code": "UK", "language": "English"}, "Canadian": {"code": "CAN", "language": "English"},
	"Chinese": {"code": "CHN", "language": "Mandarin"}, "Dutch": {"code": "NED", "language": "Dutch"},
	"Filipino": {"code": "PHI", "language": "Filipino"}, "French": {"code": "FRA", "language": "French"},
	"German": {"code": "GER", "language": "German"}, "Indian": {"code": "IND", "language": "Hindi"},
	"Irish": {"code": "IRL", "language": "English"}, "Italian": {"code": "ITA", "language": "Italian"},
	"Jamaican": {"code": "JAM", "language": "English"}, "Japanese": {"code": "JPN", "language": "Japanese"},
	"Korean": {"code": "KOR", "language": "Korean"}, "Mexican": {"code": "MEX", "language": "Spanish"},
	"New Zealander": {"code": "NZL", "language": "English"}, "Nigerian": {"code": "NGA", "language": "English"},
	"Polish": {"code": "POL", "language": "Polish"}, "Puerto Rican": {"code": "PUR", "language": "Spanish"},
	"Russian": {"code": "RUS", "language": "Russian"}, "Scottish": {"code": "SCO", "language": "English"},
	"South African": {"code": "RSA", "language": "English"}, "Spanish": {"code": "ESP", "language": "Spanish"},
	"Swedish": {"code": "SWE", "language": "Swedish"}, "Welsh": {"code": "WAL", "language": "English"},
	# (Phase 99) For the world talent market's Middle East and Africa territories.
	"Egyptian": {"code": "EGY", "language": "Arabic"}, "Moroccan": {"code": "MAR", "language": "Arabic"},
	"Saudi": {"code": "KSA", "language": "Arabic"}, "Ghanaian": {"code": "GHA", "language": "English"},
}
## The languages a course can teach (Training.start_language_course) and a Translator may know.
const LEARNABLE: Array[String] = ["English", "Spanish", "Japanese", "German", "French", "Portuguese", "Italian", "Mandarin", "Korean"]
## The second language a native English speaker picks up, weighted (the wrestling world's big foreign circuits).
const SECOND_LANGUAGE_WEIGHTS: Dictionary = {"Spanish": 50.0, "Japanese": 30.0, "German": 10.0, "French": 10.0}
## Stars of match quality lost when two workers in a match can't talk and nobody bridges the gap.
const COMM_PENALTY: float = 0.25
## Starting chemistry for a new group: everyone from one country, everyone able to talk, somebody who can't.
const CHEMISTRY_SAME_NATION: int = 6
const CHEMISTRY_SHARED_LANGUAGE: int = 3
const CHEMISTRY_BARRIER: int = -4


# --- Who speaks what -----------------------------------------------------------------------------

## "USA", "JPN", "MEX"... for a nationality (the first three letters for one we don't know; "-" for none).
static func get_code(nationality: String) -> String:
	if NATIONALITY_INFO.has(nationality):
		return String(NATIONALITY_INFO[nationality]["code"])
	return nationality.substr(0, 3).to_upper() if nationality != "" else "-"


static func get_native_language(nationality: String) -> String:
	return String(NATIONALITY_INFO.get(nationality, {}).get("language", "English"))


## Fills in a wrestler's or staff member's languages if they have none yet (new people and older saves alike): their native
## language, and a roll for more. For a wrestler the roll leans on their smarts (vision, decisions, anticipation) and years on
## the road; for staff on adaptability. A Translator always speaks two or three.
static func ensure(person: Object) -> void:
	var spoken: Array[String] = person.languages
	if not spoken.is_empty():
		return
	var native: String = get_native_language(String(person.nationality))
	spoken.append(native)
	var smarts: float = 50.0
	if person is Wrestler:
		var w: Wrestler = person
		smarts = (w.vision + w.decisions + w.anticipation) / 3.0
	elif person is StaffMember:
		smarts = float((person as StaffMember).attributes.get("adaptability", 50))
	var travelled: bool = int(person.age) >= 30
	if person is StaffMember and (person as StaffMember).role == "Translator":
		if native != "English":
			spoken.append("English")
		for i in range(randi_range(1, 2) if native == "English" else randi_range(0, 1)):
			_add_random(spoken)
		return
	if native != "English":
		# A foreign worker has usually picked up English on the circuit.
		if randf() < 0.45 + smarts / 250.0 + (0.1 if travelled else 0.0):
			spoken.append("English")
	elif randf() < 0.04 + maxf(smarts - 55.0, 0.0) / 150.0 + (0.08 if travelled else 0.0):
		spoken.append(_pick_second_language())


static func get_languages(person: Object) -> Array[String]:
	ensure(person)
	return person.languages


static func speaks(person: Object, language: String) -> bool:
	return get_languages(person).has(language)


static func is_multilingual(person: Object) -> bool:
	return get_languages(person).size() >= 2


static func share_language(a: Object, b: Object) -> bool:
	for language in get_languages(a):
		if get_languages(b).has(language):
			return true
	return false


## "English, Spanish" for a profile or table.
static func describe(person: Object) -> String:
	return ", ".join(PackedStringArray(get_languages(person)))


# --- Communication -------------------------------------------------------------------------------

## Whether `bridge` can translate between `a` and `b`: they speak a language of each.
static func bridges(bridge: Object, a: Object, b: Object) -> bool:
	var of_a: bool = false
	var of_b: bool = false
	for language in get_languages(bridge):
		of_a = of_a or get_languages(a).has(language)
		of_b = of_b or get_languages(b).has(language)
	return of_a and of_b


## A Translator on your staff who can bridge a and b, or null.
static func find_translator(a: Object, b: Object) -> StaffMember:
	for member in Staff.get_members("Translator"):
		if bridges(member, a, b):
			return member
	return null


## The first pair among `people` (Wrestlers) who can't talk and whom nobody bridges - another of `people` or a Translator -
## as [a, b], or [] if everyone can make themselves understood.
static func get_unbridged_pair(people: Array) -> Array:
	for i in range(people.size()):
		for j in range(i + 1, people.size()):
			var a: Object = people[i]
			var b: Object = people[j]
			if share_language(a, b):
				continue
			var bridged: bool = find_translator(a, b) != null
			for other in people:
				if not bridged and other != a and other != b and bridges(other, a, b):
					bridged = true
			if not bridged:
				return [a, b]
	return []


## A match's language barrier (MatchEngine.book): {"penalty": COMM_PENALTY, "note": String} if two of the workers (any sides)
## can't talk and nobody bridges them, else {}.
static func get_match_barrier(sides: Array) -> Dictionary:
	var people: Array = []
	for side in sides:
		for w in side:
			people.append(w)
	var pair: Array = get_unbridged_pair(people)
	if pair.is_empty():
		return {}
	return {
		"penalty": COMM_PENALTY,
		"note": "Note: language barrier - %s (%s) and %s (%s) couldn't call the match to each other, and it showed. A Translator would help." % [
			Personas.display_of(pair[0]), describe(pair[0]), Personas.display_of(pair[1]), describe(pair[1])],
	}


## Starting chemistry for a new group of these wrestlers (by name): +CHEMISTRY_SAME_NATION if they are all from one country,
## +CHEMISTRY_SHARED_LANGUAGE if they can all talk to each other, CHEMISTRY_BARRIER if some can't (and nobody bridges them).
static func get_chemistry_modifier(member_names: Array) -> int:
	var people: Array = []
	for member in member_names:
		var w: Wrestler = GameState.get_wrestler_by_name(String(member))
		if w != null:
			people.append(w)
	if people.size() < 2:
		return 0
	if not get_unbridged_pair(people).is_empty():
		return CHEMISTRY_BARRIER
	var nation: String = (people[0] as Wrestler).nationality
	for w: Wrestler in people:
		if w.nationality != nation:
			return CHEMISTRY_SHARED_LANGUAGE
	return CHEMISTRY_SAME_NATION


## Whether two wrestlers are countrymen away from home - the same nationality, and not the promotion's usual one (American).
static func are_countrymen_abroad(a: Wrestler, b: Wrestler) -> bool:
	return a.nationality == b.nationality and a.nationality != "American" and a.nationality != ""


# --- Helpers -------------------------------------------------------------------------------------

static func _pick_second_language() -> String:
	var total: float = 0.0
	for key in SECOND_LANGUAGE_WEIGHTS:
		total += float(SECOND_LANGUAGE_WEIGHTS[key])
	var roll: float = randf() * total
	for key in SECOND_LANGUAGE_WEIGHTS:
		roll -= float(SECOND_LANGUAGE_WEIGHTS[key])
		if roll <= 0.0:
			return String(key)
	return "Spanish"


static func _add_random(spoken: Array[String]) -> void:
	var options: Array[String] = []
	for language in LEARNABLE:
		if not spoken.has(language):
			options.append(language)
	if not options.is_empty():
		spoken.append(options[randi() % options.size()])
