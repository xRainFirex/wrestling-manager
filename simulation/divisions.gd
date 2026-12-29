extends RefCounted
class_name Divisions

## THE WOMEN'S DIVISION - pure logic, no UI. Wrestlers are "Male" or "Female" (Wrestler.gender); a match is a Men's match, a Women's match or an INTERGENDER one
## (anybody of a different gender than somebody else in it, including mixed tag teams). Whether you may book intergender matches at all depends on the size of the
## promotion: small promotions do it freely, big ones rarely (Promotion.intergender_policy, filled in from the tier when a game starts and editable on the Titles screen):
##  - Never:  refused by MatchTypes.validate (and a mixed tag team can't be formed).
##  - Rarely: allowed, but a big-name crowd only buys it as a special attraction - crowd -RARE_PENALTY stars unless a storyline between the wrestlers is behind it
##            (then +RARE_STORY_BONUS).
##  - Freely: no fuss.
## Tag rules (phase 54): a MIXED TAG TEAM (MatchTypes.MIXED_TAG) is one man and one woman a side, and only men face men and women face women -
## tag in a partner of the other gender and the other side must switch too. Under Rarely the same MATCHED-LEGAL rule holds for every tag-style
## match with men and women in it (so each gender on a side needs someone of that gender on every other side to face), and the crowd's
## objection is halved (MATCHED_RARE_SHARE). A side that mixes men and women is judged on its cohesion (see get_mixed_tag_effect).
## Titles have a division (Title.division): a Men's title only takes men, a Women's title only women, an Open title anyone. The Settings switch "womens_division" decides whether
## new games and new wrestlers include women at all (off = an all-male world; headless test runs default to off).

const MEN: String = "Men's"
const WOMEN: String = "Women's"
const OPEN: String = "Open"
const INTERGENDER: String = "Intergender"
const DIVISIONS: Array[String] = [MEN, WOMEN, OPEN]

const POLICIES: Array[String] = ["Never", "Rarely", "Freely"]
const POLICY_BLURBS: Dictionary = {
	"Never": "Men and women never work matches against each other or as a team. Nobody can book one.",
	"Rarely": "Intergender matches are a special attraction: the crowd only really buys one when a storyline is behind it, and it falls flat otherwise.",
	"Freely": "Anybody can work anybody. The crowd doesn't mind.",
}
## What a promotion of each size does by default: the small ones do it, the big global ones rarely.
const DEFAULT_POLICY: Dictionary = {"Global": "Rarely", "National": "Rarely", "Regional": "Freely", "Independent": "Freely"}
const RARE_PENALTY: float = 0.5
const RARE_STORY_BONUS: float = 0.25

## The share of a starting roster (and of new arrivals) who are women, by tier.
const WOMEN_SHARE: Dictionary = {"Global": 0.30, "National": 0.30, "Regional": 0.28, "Independent": 0.30}
## Prestige of the women's title a new game starts with, by tier.
const TITLE_PRESTIGE: Dictionary = {"Global": 70, "National": 62, "Regional": 52, "Independent": 42}
const MIN_WOMEN_FOR_TITLE: int = 3


# --- Who is in the game ----------------------------------------------------------------------------

static func is_enabled() -> bool:
	return bool(Settings.get_value("womens_division"))


static func get_share() -> float:
	var tier: String = GameState.promotion.tier if GameState.promotion != null else "National"
	return float(WOMEN_SHARE.get(tier, 0.3))


## The gender of a newly made wrestler: "Female" about a third of the time (never, with the division switched off).
static func roll_gender() -> String:
	return "Female" if is_enabled() and randf() < get_share() else "Male"


## How many women a new roster of `count` has (0 with the division off).
static func get_starting_women(count: int, tier: String) -> int:
	if not is_enabled() or count < 8:
		return 0
	var share: float = float(WOMEN_SHARE.get(tier, 0.3))
	return clampi(int(round(count * share)), 4 if count >= 20 else MIN_WOMEN_FOR_TITLE, floori(count / 2.0))


## The men and the women on your roster.
static func get_men() -> Array[Wrestler]:
	return filter_gender(GameState.roster, "Male")


static func get_women() -> Array[Wrestler]:
	return filter_gender(GameState.roster, "Female")


## The wrestlers of `gender` ("Male" or "Female") in any group.
static func filter_gender(group: Array, gender: String) -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for w in group:
		if w.gender == gender:
			found.append(w)
	return found


## Men's / Women's - which division a wrestler belongs in.
static func get_division_of(w: Wrestler) -> String:
	return WOMEN if w.is_female() else MEN


static func get_gender_of(wrestler_name: String) -> String:
	var w: Wrestler = GameState.find_wrestler_anywhere(wrestler_name)
	return w.gender if w != null else "Male"


## The average popularity of a group (0 for an empty one).
static func get_average_popularity(group: Array) -> int:
	if group.is_empty():
		return 0
	var total: int = 0
	for w in group:
		total += w.popularity
	return int(round(total / float(group.size())))


# --- The policy -------------------------------------------------------------------------------------

static func get_default_policy(tier: String) -> String:
	return String(DEFAULT_POLICY.get(tier, "Freely"))


static func get_policy() -> String:
	if GameState.promotion == null or not POLICIES.has(GameState.promotion.intergender_policy):
		return "Freely"
	return GameState.promotion.intergender_policy


## "" or why the policy can't be changed to this.
static func set_policy(policy: String) -> String:
	if not POLICIES.has(policy):
		return "Pick Never, Rarely or Freely."
	GameState.promotion.intergender_policy = policy
	return ""


# --- Matches ---------------------------------------------------------------------------------------

## "Men's", "Women's" or "Intergender" ("" for nobody).
static func get_kind(names: Array) -> String:
	var men: int = 0
	var women: int = 0
	for wrestler_name in names:
		if get_gender_of(String(wrestler_name)) == "Female":
			women += 1
		else:
			men += 1
	if men > 0 and women > 0:
		return INTERGENDER
	if women > 0:
		return WOMEN
	return MEN if men > 0 else ""


static func is_mixed(names: Array) -> bool:
	return get_kind(names) == INTERGENDER


static func get_match_kind(match_data: Dictionary) -> String:
	return get_kind(MatchTypes.get_participants(match_data))


## "" if these wrestlers could work together as far as gender goes, or why not (the policy).
static func check_mixed(names: Array) -> String:
	if not is_mixed(names):
		return ""
	if get_policy() == "Never":
		return "%s doesn't book men against women (or in mixed teams). You can change that on the Titles screen (Divisions)." % GameState.promotion.promotion_name
	return ""


## "" or why these wrestlers can't compete for this title (its division).
static func check_title_entrants(title: Title, names: Array) -> String:
	for wrestler_name in names:
		var female: bool = get_gender_of(String(wrestler_name)) == "Female"
		if title.division == MEN and female:
			return "The %s is a men's title: %s can't compete for it." % [title.title_name, Personas.display(String(wrestler_name))]
		if title.division == WOMEN and not female:
			return "The %s is a women's title: %s can't compete for it." % [title.title_name, Personas.display(String(wrestler_name))]
	return ""


## Can these wrestlers form a tag team / trio? (Stables can be any mix.)
static func check_group(kind: String, names: Array) -> String:
	if kind == "Stable":
		return ""
	return check_mixed(names)


## Everything about a booking that has to do with gender: "" if it's fine, or why not.
static func check_match(match_data: Dictionary) -> String:
	var names: Array[String] = MatchTypes.get_participants(match_data)
	if is_mixed_tag(match_data) and get_policy() == "Never":
		return "%s doesn't book mixed tag matches. You can change that on the Titles screen (Divisions)." % GameState.promotion.promotion_name
	var problem: String = check_mixed(names)
	if problem != "":
		return problem
	# Who can face whom in a tag match (phase 54).
	if is_mixed_tag(match_data):
		problem = check_mixed_tag_sides(match_data["sides"])
	elif uses_matched_legals(match_data):
		problem = check_legal_pairings(match_data["sides"])
	if problem != "":
		return problem
	if bool(match_data["is_title_match"]):
		for title in GameState.titles:
			if title.title_name == match_data["title_name"]:
				return check_title_entrants(title, names)
	return ""


## Stars added to the crowd reaction by what the crowd thinks of men against women in this promotion. (A tag match where men only face men
## and women only women is an easier sell: MATCHED_RARE_SHARE of the penalty.)
static func get_crowd_modifier(match_data: Dictionary) -> float:
	if get_match_kind(match_data) != INTERGENDER or get_policy() != "Rarely":
		return 0.0
	if not Storylines.find_related_sides(match_data["sides"]).is_empty():
		return RARE_STORY_BONUS
	return -RARE_PENALTY * (MATCHED_RARE_SHARE if uses_matched_legals(match_data) else 1.0)


## Hints for the match builder: sentences about the mix of genders in the sides, a title's division and (given the format) the tag rules.
static func describe_match(sides: Array, title: Title = null, format_name: String = "") -> Array[String]:
	var hints: Array[String] = []
	var names: Array = []
	var clean_sides: Array = []
	for side in sides:
		var clean_side: Array = []
		for wrestler_name in side:
			if String(wrestler_name) != "":
				names.append(wrestler_name)
				clean_side.append(wrestler_name)
		clean_sides.append(clean_side)
	if format_name == MatchTypes.MIXED_TAG:
		if get_policy() == "Never" and GameState.promotion != null:
			hints.append("%s doesn't book mixed tag matches (its intergender policy is Never - change it on the Titles screen)." % GameState.promotion.promotion_name)
			return hints
		hints.append("Mixed tag rules: a man and a woman a side, and men only face men, women only women - a tag to the other gender forces the other side to switch. A close-knit pair handles it best.")
	if names.is_empty():
		return hints
	var probe: Dictionary = {"type": format_name, "sides": clean_sides}
	var matched: bool = format_name != "" and uses_matched_legals(probe)
	if format_name == MatchTypes.MIXED_TAG:
		var composition: String = check_mixed_tag_sides(clean_sides)
		if composition != "":
			hints.append(composition)
	elif matched:
		hints.append("Intergender tag matches here keep men against men and women against women: every man or woman on a side needs someone of the same gender to face.")
		var pairing: String = check_legal_pairings(clean_sides)
		if pairing != "":
			hints.append(pairing)
	if is_mixed(names):
		match get_policy():
			"Never":
				hints.append("Men and women can't be booked together in %s." % GameState.promotion.promotion_name)
			"Rarely":
				if Storylines.find_related_sides(sides).is_empty():
					hints.append("An intergender match is rare here: with no storyline behind it the crowd won't buy it (-%.2f stars)." % (RARE_PENALTY * (MATCHED_RARE_SHARE if matched else 1.0)))
				else:
					hints.append("An intergender match is rare here - with a storyline behind it, a special attraction (+%.2f stars)." % RARE_STORY_BONUS)
			_:
				hints.append("An intergender match.")
		for side in clean_sides:
			if side.size() >= 2 and is_mixed(side):
				var cohesion: float = get_side_cohesion(side)
				if cohesion >= MIXED_COHESION_BASE + 12.0:
					hints.append("%s work well together as a mixed team." % MatchTypes.join_names(side))
				elif cohesion <= MIXED_COHESION_BASE - 12.0:
					hints.append("%s aren't a natural mixed team: expect a few crossed wires on the tags." % MatchTypes.join_names(side))
	# (Phase 100) A big size gap between two sides changes how the result plays (Physique).
	var size_gap: String = Physique.describe_size_gap(clean_sides)
	if size_gap != "":
		hints.append(size_gap)
	if title != null:
		var problem: String = check_title_entrants(title, names)
		if problem != "":
			hints.append(problem)
	return hints


# --- Mixed tag rules (phase 54) ----------------------------------------------------------------------

## A side's cohesion (roughly 0-100): its average teamwork plus twice its tag team / stable and friendship chemistry. A mixed side is judged
## against MIXED_COHESION_BASE: (cohesion - base) x MIXED_COHESION_SCALE quality points (0-100 scale), x MATCHED_LEGAL_FACTOR when the forced
## switches of matched-legal rules test it, never more than MIXED_COHESION_MAX either way.
const MIXED_COHESION_BASE: float = 60.0
const MIXED_COHESION_SCALE: float = 0.12
const MIXED_COHESION_MAX: float = 5.0
const MATCHED_LEGAL_FACTOR: float = 1.5
## Under Rarely, a tag match where men only face men and women only women costs this share of RARE_PENALTY without a storyline.
const MATCHED_RARE_SHARE: float = 0.5
## Each tag by a mixed side brings in the other gender this often, forcing the opponents to switch.
const SWITCH_CHANCE: float = 0.5


static func is_mixed_tag(match_data: Dictionary) -> bool:
	return String(match_data.get("type", "")) == MatchTypes.MIXED_TAG


## A match with a side of two or more - where a tag decides who is legal.
static func _is_team_bout(sides: Array) -> bool:
	for side in sides:
		if side.size() >= 2:
			return true
	return false


## Do men only face men and women only women in this match? Always in a Mixed Tag Team; in any other tag-style match (a side of two or more, not a
## crowd match) that has men and women in it when the policy is Rarely. (Under Freely anybody can face anybody.)
static func uses_matched_legals(match_data: Dictionary) -> bool:
	if is_mixed_tag(match_data):
		return true
	if MatchTypes.is_royal(String(match_data.get("type", ""))) or get_policy() != "Rarely":
		return false
	var names: Array = []
	for side in match_data["sides"]:
		names.append_array(side)
	return _is_team_bout(match_data["sides"]) and is_mixed(names)


## A Mixed Tag Team's sides: exactly one man and one woman each. "" or why not.
static func check_mixed_tag_sides(sides: Array) -> String:
	for i in range(sides.size()):
		var men: int = 0
		var women: int = 0
		for wrestler_name in sides[i]:
			if get_gender_of(String(wrestler_name)) == "Female":
				women += 1
			else:
				men += 1
		if men != 1 or women != 1:
			return "Side %d of a Mixed Tag Team needs one man and one woman." % (i + 1)
	return ""


## Under matched-legal rules every man or woman on a side needs someone of the same gender on each other side to face (a lone woman against two men
## would never be legal). "" or why not.
static func check_legal_pairings(sides: Array) -> String:
	for i in range(sides.size()):
		for wrestler_name in sides[i]:
			var gender: String = get_gender_of(String(wrestler_name))
			for j in range(sides.size()):
				if j == i:
					continue
				var has_match: bool = false
				for other_name in sides[j]:
					if get_gender_of(String(other_name)) == gender:
						has_match = true
				if not has_match:
					return "%s has no %s to face on side %d: in a tag match here men only face men and women only women." % [
						Personas.display(String(wrestler_name)), "woman" if gender == "Female" else "man", j + 1]
	return ""


## How well a side works together (see MIXED_COHESION_BASE): average teamwork plus twice the tag team / stable and friendship chemistry.
static func get_side_cohesion(side: Array) -> float:
	var names: Array[String] = []
	var total: float = 0.0
	var count: int = 0
	for wrestler_name in side:
		names.append(String(wrestler_name))
		var w: Wrestler = GameState.find_wrestler_anywhere(String(wrestler_name))
		if w != null:
			total += w.teamwork
			count += 1
	var teamwork: float = total / count if count > 0 else 50.0
	return teamwork + (Factions.get_side_bonus(names) + Relationships.get_side_bonus(names)) * 2.0


## What mixed teams do to a tag-style match: {"quality": points on the 0-100 scale (see MIXED_COHESION_BASE), "switches": the forced switches
## (0 unless matched-legal rules apply), "matched": whether they do, "note": a "Note: ..." line or ""}. {} for a match with no side mixing men
## and women (a singles or multi-way match, a crowd match, or single-gender teams). `minutes` sets how many tags there are (one every two minutes,
## 2-20).
static func get_mixed_tag_effect(match_data: Dictionary, minutes: int) -> Dictionary:
	var sides: Array = match_data["sides"]
	if MatchTypes.is_royal(String(match_data.get("type", ""))) or not _is_team_bout(sides):
		return {}
	var effect: float = 0.0
	var mixed_sides: Array = []
	for side in sides:
		if side.size() >= 2 and is_mixed(side):
			mixed_sides.append(side)
			effect += (get_side_cohesion(side) - MIXED_COHESION_BASE) * MIXED_COHESION_SCALE
	if mixed_sides.is_empty():
		return {}
	effect /= mixed_sides.size()
	var matched: bool = uses_matched_legals(match_data)
	var switches: int = 0
	if matched:
		effect *= MATCHED_LEGAL_FACTOR
		# Every tag by a mixed side may bring in the other gender - and then the opponents have to switch to match.
		var tags: int = clampi(int(minutes / 2.0), 2, 20)
		for i in range(tags):
			var tagging: Array = sides[randi() % sides.size()]
			if tagging.size() >= 2 and is_mixed(tagging) and randf() < SWITCH_CHANCE:
				switches += 1
	effect = clampf(effect, -MIXED_COHESION_MAX, MIXED_COHESION_MAX)
	var parts: Array[String] = []
	if matched:
		parts.append("mixed tag rules, men against men and women against women - %d forced switch%s" % [switches, "" if switches == 1 else "es"])
	if effect >= 1.5:
		parts.append("the mixed %s gelled" % ("team" if mixed_sides.size() == 1 else "teams"))
	elif effect <= -1.5:
		parts.append("the mixed %s never clicked" % ("pairing" if mixed_sides.size() == 1 else "pairings"))
	return {
		"quality": effect,
		"switches": switches,
		"matched": matched,
		"note": ("Note: %s." % "; ".join(parts)) if not parts.is_empty() else "",
	}


# --- Titles -----------------------------------------------------------------------------------------

static func get_titles(division: String) -> Array[Title]:
	var found: Array[Title] = []
	for title in GameState.titles:
		if title.division == division:
			found.append(title)
	return found


## Could this wrestler hold a title of this division?
static func can_hold(w: Wrestler, title: Title) -> bool:
	return title.division == OPEN or (title.division == WOMEN) == w.is_female()


## The wrestlers who could hold a title of `division` from a group.
static func get_eligible(group: Array, division: String) -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for w in group:
		if division == OPEN or (division == WOMEN) == w.is_female():
			found.append(w)
	return found
