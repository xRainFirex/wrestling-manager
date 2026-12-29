extends RefCounted
class_name Reports

## (After phase 99, the user's idea) THE WRITTEN REPORT on any wrestler - pure logic, no UI; the wrestler profile's Report tab draws it.
## - Someone you haven't signed gets a SCOUTING REPORT, filed by your Scout (the one assigned to them, else your best). What it can say
##   follows what the scouts know (Scouting.get_knowledge): below Scouting.BAND_MIN nothing about their in-ring work, only what anyone can
##   see; style, mental and character attributes once knowledge reaches Scouting.STYLE_BAND_MIN (hedged - "looks", "seems" - until
##   Scouting.STYLE_EXACT_MIN); the ceiling only as far as the scouts' estimate goes; injury-proneness only from a good judge. It ends with a
##   RECOMMENDATION measured against your roster.
## - One of yours gets the TRAINER'S REPORT, filed by your Head Trainer (else another coach): everything known, plus their condition and
##   body, morale, how they rank on your roster, and what to work on.
## Write it with write(w) -> {"kind" ("scout" / "trainer"), "title", "author", "author_line", "confidence" ("" for a trainer), "summary",
## "sections": [{"title", "lines": [String]}], "verdict"}. The wording is fixed per wrestler (no dice), so a report reads the same each
## time you open it - until something about them, or what you know, changes.

const LEVEL_WORDS: Array = [[85, "elite"], [75, "excellent"], [65, "very good"], [55, "solid"], [45, "average"], [35, "below par"], [0, "poor"]]
const STRENGTH_AT: int = 65
const WEAKNESS_AT: int = 40
const MAX_STRENGTHS: int = 5
const MAX_WEAKNESSES: int = 4
## Who can be described at all (anyone can see these): physical attributes.
const PHYSICAL: Array[String] = ["strength", "stamina", "fitness", "balance", "aerial_ability", "speed", "agility", "resilience"]
## What the fog hides until the scouts have seen enough: styles, the mental side and character.
const STYLES: Array[String] = ["brawling", "technical", "submission", "high_flying", "hardcore", "powerhouse"]
const MENTAL: Array[String] = ["teamwork", "work_rate", "vision", "selling", "flair", "leadership", "determination", "decisions", "concentration",
	"composure", "bravery", "anticipation", "aggression"]
const CHARACTER: Array[String] = ["charisma", "mic_skills", "star_power"]
const LABELS: Dictionary = {
	"brawling": "brawling", "technical": "technical wrestling", "submission": "submission work", "high_flying": "high-flying",
	"hardcore": "hardcore work", "powerhouse": "power wrestling", "strength": "strength", "stamina": "stamina", "fitness": "fitness",
	"balance": "balance", "aerial_ability": "aerial ability", "speed": "speed", "agility": "agility", "resilience": "resilience",
	"teamwork": "teamwork", "work_rate": "work rate", "vision": "ring vision", "selling": "selling", "flair": "flair", "leadership": "leadership",
	"determination": "determination", "decisions": "decision-making", "concentration": "concentration", "composure": "composure",
	"bravery": "bravery", "anticipation": "anticipation", "aggression": "aggression", "charisma": "charisma", "mic_skills": "mic skills",
	"star_power": "star power",
}
const STYLE_NOUNS: Dictionary = {
	"brawling": "a brawler", "technical": "a technician", "submission": "a submission specialist", "high_flying": "a high-flyer",
	"hardcore": "a hardcore wrestler", "powerhouse": "a powerhouse",
}
const TRAINER_ROLES: Array[String] = ["Head Trainer", "Development Coach", "Strength Coach", "Promo Coach"]


static func level_word(value: int) -> String:
	for entry in LEVEL_WORDS:
		if value >= int(entry[0]):
			return String(entry[1])
	return "poor"


static func write(w: Wrestler) -> Dictionary:
	if GameState.roster.has(w):
		return _trainer_report(w)
	return _scout_report(w)


# --- The scouting report ---------------------------------------------------------------------------------------

static func _scout_report(w: Wrestler) -> Dictionary:
	var known: int = Scouting.get_knowledge(w)
	var fog: bool = Scouting.is_fog_active()
	var sees_work: bool = not fog or known >= Scouting.STYLE_BAND_MIN
	var sure: bool = not fog or known >= Scouting.STYLE_EXACT_MIN
	var author_name: String = Scouting.get_assigned_scout(w)
	var scouts: Array[StaffMember] = Staff.get_members("Scout")
	if author_name == "" and not scouts.is_empty():
		var best: StaffMember = scouts[0]
		for scout in scouts:
			if scout.get_effective_ability() > best.get_effective_ability():
				best = scout
		author_name = best.staff_name
	var report: Dictionary = {
		"kind": "scout", "title": "Scouting Report",
		"author": author_name, "author_line": ("Filed by %s, Scout" % author_name) if author_name != "" else "Pieced together by the office - you have no Scout on staff",
		"confidence": _confidence_line(known, fog), "sections": [],
	}
	var seems: String = "" if sure else "seems "
	var looks: String = "is" if sure else "looks"

	# The summary: who, what, and the headline about their work.
	var summary: Array[String] = ["%s is a %d-year-old %s %s from %s." % [w.wrestler_name, w.age, w.nationality, "woman" if w.is_female() else "man", Contracts.get_home_region(w)]]
	var shown_ca: Dictionary = Scouting.get_scouted_display_ca(w)
	if sees_work:
		summary.append("Works mainly as %s, and %s %s worker overall%s." % [STYLE_NOUNS[_ranked(w, STYLES, true)[0]], looks,
			with_article(level_word(int(round(FreeAgency.estimate_ability(w) if fog else w.get_overall_rating())))), "" if sure else " on what we've seen"])
	else:
		summary.append("We haven't seen enough of their matches to judge their work yet - assign a Scout or book a tryout.")
	report["summary"] = " ".join(summary)

	# Strengths and weaknesses among what can be judged.
	var judged: Array[String] = PHYSICAL.duplicate()
	if sees_work:
		judged.append_array(STYLES)
		judged.append_array(MENTAL)
		judged.append_array(CHARACTER)
	report["sections"].append({"title": "Strengths", "lines": _strengths(w, judged, seems)})
	report["sections"].append({"title": "Weaknesses", "lines": _weaknesses(w, judged, seems)})

	# In the ring.
	var ring: Array[String] = []
	if sees_work:
		ring.append(_style_line(w, seems))
		ring.append("Their finisher is the %s." % w.finisher.move_name if w.finisher != null and w.finisher.move_name != "" else "No signature finisher to speak of yet.")
	else:
		ring.append("No reliable read on their in-ring style yet.")
	report["sections"].append({"title": "In the Ring", "lines": ring})

	# Character.
	var character: Array[String] = []
	if not fog or known >= 55:
		character.append("A %s personality, by all accounts." % w.personality.to_lower())
	if sees_work:
		character.append("On the mic they %s %s; charisma %s %s." % ["are" if sure else "seem", level_word(_seen(w, "mic_skills")), "is" if sure else "looks", level_word(_seen(w, "charisma"))])
	var interest: int = TalentMarket.get_wrestler_interest(w)
	if GameState.free_agents.has(w):
		character.append("Interest in joining us: %s." % TalentMarket.get_interest_word(interest).to_lower())
	if character.is_empty():
		character.append("We know little about them as a person yet.")
	report["sections"].append({"title": "Character", "lines": character})

	# Physical and health (anyone can see their build; proneness takes a good judge).
	# (Phase 100) The build names the division, and the scale its attributes are rated on.
	var physical: Array[String] = ["%s. %s" % [Physique.describe_build(w), Physique.describe_scale(w)]]
	# A build-defying athlete is plain to see (physical attributes aren't fogged).
	if Physique.describe_athleticism(w) != "":
		physical.append(Physique.describe_athleticism(w))
	if (not fog or Staff.get_judging("judging_ability") >= 0.4 or known >= Scouting.EXACT_MIN) and w.injury_proneness >= 65:
		physical.append("Injury-prone: would need careful handling.")
	if w.is_injured:
		physical.append("Currently injured.")
	report["sections"].append({"title": "Physical", "lines": physical})

	# Outlook.
	var outlook: Array[String] = []
	var shown_pa: Dictionary = Scouting.get_scouted_display_pa(w)
	if String(shown_pa["display"]) == Scouting.UNKNOWN:
		outlook.append("Too early to say how good they could become.")
	else:
		var potential: float = FreeAgency.estimate_potential(w) if fog else w.potential_rating
		outlook.append(_ceiling_line(potential, sure))
		var ability: float = FreeAgency.estimate_ability(w) if fog else w.get_overall_rating()
		if w.age <= 25 and potential - ability >= 8.0:
			outlook.append("Still young and still improving: the best years are ahead.")
		elif w.age >= 34:
			outlook.append("A veteran: what you see now is about what you'll get, for a few more years.")
	if Families.has_relatives(w):
		outlook.append("Comes from a wrestling family.")
	report["sections"].append({"title": "Outlook", "lines": outlook})
	report["verdict"] = _recommendation(w, known, fog, shown_ca)
	return report


static func _confidence_line(known: int, fog: bool) -> String:
	if not fog:
		return "Full information (Fog of War off)."
	var depth: String = Scouting.get_depth_label(known)
	match depth:
		"None":
			return "Depth: none - this is from tape and hearsay."
		"Rumoured":
			return "Depth: rumoured - a few looks; treat the details with caution."
		"Scouted":
			return "Depth: scouted - a good read, with some margin for error."
	return "Depth: verified - we know exactly what they can do."


## What we'd do: measured against your roster's average and what they'd cost.
static func _recommendation(w: Wrestler, known: int, fog: bool, shown_ca: Dictionary) -> String:
	if fog and known < Scouting.BAND_MIN:
		return "We need to see more before recommending anything: assign a Scout or book a tryout."
	if Bidding.is_rival_talent(w):
		return "Under contract with %s. %s" % [w.employer, "They can be approached now." if Bidding.is_poachable(w) else "Keep them on the shortlist until their deal nears its end."]
	var average: float = _roster_average()
	var ability: float = FreeAgency.estimate_ability(w) if fog else w.get_overall_rating()
	var potential: float = FreeAgency.estimate_potential(w) if fog else w.potential_rating
	if ability >= average + 5.0:
		return "Recommend signing: they'd go straight onto the card, above most of our roster."
	if potential >= average + 10.0 and w.age <= 26:
		return "A project with real upside - worth a tryout, and a signing if they impress."
	if ability >= average - 5.0:
		return "A useful depth signing if the price is right."
	return "Not at the level we need. A pass - unless you want a cheap body for the opening matches."


# --- The trainer's report -----------------------------------------------------------------------------------------

static func _trainer_report(w: Wrestler) -> Dictionary:
	var author_name: String = ""
	var author_role: String = ""
	for role in TRAINER_ROLES:
		var members: Array[StaffMember] = Staff.get_members(role)
		if not members.is_empty():
			author_name = members[0].staff_name
			author_role = role
			break
	var report: Dictionary = {
		"kind": "trainer", "title": "Trainer's Report", "author": author_name,
		"author_line": ("Filed by %s, %s" % [author_name, author_role]) if author_name != "" else "Written up by the office - you have no trainers on staff",
		"confidence": "", "sections": [],
	}
	var rank: int = _roster_rank(w)
	report["summary"] = "%s, %d, works as %s and is %s worker overall - %s on our roster of %d." % [
		w.get_display_name(), w.age, STYLE_NOUNS[Market.get_best_style(w)], with_article(level_word(int(round(w.get_overall_rating())))), _ordinal(rank), GameState.roster.size()]
	var everything: Array[String] = PHYSICAL.duplicate()
	everything.append_array(STYLES)
	everything.append_array(MENTAL)
	everything.append_array(CHARACTER)
	report["sections"].append({"title": "Strengths", "lines": _strengths(w, everything, "")})
	report["sections"].append({"title": "Weaknesses", "lines": _weaknesses(w, everything, "")})
	report["sections"].append({"title": "In the Ring", "lines": [_style_line(w, ""), "Finisher: %s." % w.finisher.move_name if w.finisher != null and w.finisher.move_name != "" else "No finisher set."] as Array[String]})

	var character: Array[String] = ["A %s personality; morale is %s." % [w.personality.to_lower(), GameState.get_reputation_tier(w.morale).to_lower()]]
	character.append("On the mic they're %s; charisma is %s; star power %s." % [level_word(w.mic_skills), level_word(w.charisma), level_word(w.star_power)])
	if w.warnings > 0:
		character.append("Has %s on file for backstage trouble." % UITheme.plural(w.warnings, "warning"))
	report["sections"].append({"title": "Character", "lines": character})

	var health: Array[String] = ["%s. Condition %d%%." % [Physique.describe_build(w), w.condition], Physique.describe_scale(w)]
	if Physique.describe_athleticism(w) != "":
		health.append(Physique.describe_athleticism(w))
	var weakest: String = Medical.get_weakest_part(w)
	var zone: int = w.get_body_part_condition(weakest)
	if zone < 70:
		health.append("Their %s is worn (%d%%) - go easy on matches that punish it." % [Medical.get_part_label(weakest).to_lower(), zone])
	if w.is_injured:
		health.append("Injured: %s, %s to go." % [Medical.describe_injury(w), UITheme.plural(w.injury_weeks_remaining, "week")])
	if w.injury_proneness >= 65:
		health.append("Injury-prone - manage their workload.")
	report["sections"].append({"title": "Health", "lines": health})

	var development: Array[String] = [_ceiling_line(w.potential_rating, true)]
	var gap: float = w.potential_rating - w.get_overall_rating()
	if gap >= 8.0 and w.age <= 30:
		development.append("Still has %s to grow - the reps will come with time on the card." % ("a lot" if gap >= 15.0 else "some room"))
	elif w.age >= 35:
		development.append("Past their peak: expect the decline to start showing.")
	else:
		development.append("Close to the finished article.")
	development.append("Training focus: their %s." % LABELS[_focus_attribute(w)])
	report["sections"].append({"title": "Development", "lines": development})
	report["verdict"] = _card_place(rank, GameState.roster.size())
	return report


## Where they belong on the card, by their place in the roster.
static func _card_place(rank: int, size: int) -> String:
	var share: float = float(rank) / maxf(float(size), 1.0)
	if rank <= 3:
		return "One of our very best - main-event material."
	if share <= 0.15:
		return "Upper card: should be in the main-event picture or close to it."
	if share <= 0.45:
		return "Midcard: dependable, with room to move up."
	if share <= 0.75:
		return "Lower midcard: useful in the right spot."
	return "Opening matches and depth for now."


## The attribute most worth working on: the weakest among their best style's partner skills (stamina, work rate, selling, the style).
static func _focus_attribute(w: Wrestler) -> String:
	var candidates: Array[String] = [Market.get_best_style(w), "stamina", "work_rate", "selling", "vision", "mic_skills"]
	var worst: String = candidates[0]
	for key in candidates:
		if int(w.get(key)) < int(w.get(worst)):
			worst = key
	return worst


# --- Shared pieces --------------------------------------------------------------------------------------------------

## What the report goes by for an attribute: the true value for one of yours (or with the fog off, or for the physical side, which anyone
## can see); otherwise the middle of the range the scouts can give (Scouting.get_scouted_style) - so the words never say more than the
## Attributes tab shows. -1 for one they can't judge at all.
static func _seen(w: Wrestler, key: String) -> int:
	var value: int = int(w.get(key))
	if GameState.roster.has(w) or not Scouting.is_fog_active() or PHYSICAL.has(key):
		return value
	var shown: String = Scouting.get_scouted_style(w, value)
	if shown == Scouting.UNKNOWN:
		return -1
	var parts: PackedStringArray = shown.split("–")
	if parts.size() == 2:
		return int(round((int(parts[0]) + int(parts[1])) / 2.0))
	return int(shown)


static func _strengths(w: Wrestler, judged: Array[String], seems: String) -> Array[String]:
	var picked: Array[String] = _ranked(w, judged, true)
	var lines: Array[String] = []
	for key in picked:
		if _seen(w, key) < STRENGTH_AT or lines.size() >= MAX_STRENGTHS:
			break
		lines.append(_phrase(w, key, seems != "", true))
	if lines.is_empty():
		lines.append("Nothing that stands out%s." % ("" if seems == "" else " so far"))
	return lines


static func _weaknesses(w: Wrestler, judged: Array[String], seems: String) -> Array[String]:
	var picked: Array[String] = _ranked(w, judged, false)
	var lines: Array[String] = []
	for key in picked:
		if _seen(w, key) < 0 or _seen(w, key) > WEAKNESS_AT or lines.size() >= MAX_WEAKNESSES:
			break
		lines.append(_phrase(w, key, seems != "", false))
	if lines.is_empty():
		lines.append("No real holes in their game%s." % ("" if seems == "" else " that we've seen"))
	return lines


## `keys` by what the report can see of them (best or worst first); attributes it can't judge go last either way.
static func _ranked(w: Wrestler, keys: Array[String], best_first: bool) -> Array[String]:
	var sorted: Array[String] = keys.duplicate()
	sorted.sort_custom(func(a: String, b: String) -> bool:
		var va: int = _seen(w, a)
		var vb: int = _seen(w, b)
		if va < 0 or vb < 0:
			return vb < 0 and va >= 0
		return va > vb if best_first else va < vb)
	return sorted


## "Lightning quick (excellent speed)" / "Gasses out quickly (stamina looks poor)" - Scouting's standout / weak phrases where there is
## one; otherwise "Excellent composure." or, hedged, "Composure looks excellent."
static func _phrase(w: Wrestler, key: String, hedged: bool, strength: bool) -> String:
	var level: String = level_word(_seen(w, key))
	var label: String = String(LABELS[key])
	# (The physical side is plain to see - no hedging.)
	hedged = hedged and not PHYSICAL.has(key)
	var words: String = ("%s looks %s" % [label, level]) if hedged else ("%s %s" % [level, label])
	var lead: String = String(Scouting.STANDOUT.get(key, "")) if strength else String(Scouting.WEAK.get(key, ""))
	if lead != "":
		return "%s (%s)." % [lead, words]
	return words.left(1).to_upper() + words.substr(1) + "."


static func _style_line(w: Wrestler, seems: String) -> String:
	var ranked: Array[String] = _ranked(w, STYLES, true)
	var first: String = ranked[0]
	var second: String = ranked[1]
	var line: String = "Best as %s (%s%s)" % [STYLE_NOUNS[first], "looks " if seems != "" else "", level_word(_seen(w, first))]
	if _seen(w, second) >= 55:
		line += ", with %s %s side" % [with_article(level_word(_seen(w, second))), LABELS[second]]
	var worst: String = ranked[ranked.size() - 1]
	if _seen(w, worst) < 0:
		return line + "."
	return line + "; %s is not their game." % LABELS[worst]


## "an average", "a solid".
static func with_article(word: String) -> String:
	return ("an " if word.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + word


static func _ceiling_line(potential: float, sure: bool) -> String:
	var hedge: String = "" if sure else "Could have "
	if potential >= 80.0:
		return "%s the makings of a top star." % ("Has" if sure else hedge.strip_edges())
	if potential >= 65.0:
		return "%s an upper-card ceiling." % ("Has" if sure else hedge.strip_edges())
	if potential >= 50.0:
		return "A solid midcard hand at best."
	return "Likely a depth wrestler."


static func _roster_average() -> float:
	if GameState.roster.is_empty():
		return 50.0
	var total: float = 0.0
	for other in GameState.roster:
		total += other.get_overall_rating()
	return total / GameState.roster.size()


## 1 = the best overall rating on your roster.
static func _roster_rank(w: Wrestler) -> int:
	var rank: int = 1
	for other in GameState.roster:
		if other != w and other.get_overall_rating() > w.get_overall_rating():
			rank += 1
	return rank


static func _ordinal(n: int) -> String:
	var suffix: String = "th"
	if n % 100 < 11 or n % 100 > 13:
		match n % 10:
			1:
				suffix = "st"
			2:
				suffix = "nd"
			3:
				suffix = "rd"
	return "%d%s" % [n, suffix]
