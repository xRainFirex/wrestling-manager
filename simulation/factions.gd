extends RefCounted
class_name Factions

## The rules for tag teams and stables - pure logic, no UI. The groups live in
## GameState.factions (Faction resources); the Tag Teams and Stables screens
## display them.
##
## Three kinds of group share one system (they are "pretty similar"):
## - Tag Team: exactly two wrestlers.
## - Trio: exactly three (for Trios titles and six-man matches).
## - Stable: three to eight - a faction rather than a team.
## A wrestler can be in at most one Tag Team/Trio and at most one Stable.
##
## The gist:
## - CHEMISTRY (0-100) makes a group better in the ring: when two or more of its
##   members are on the same side of a match, that side gets extra match quality
##   (a Tag Team up to +12 points, a Trio +11, a Stable +8, scaled by how many of
##   them are there). It grows every time they work together, fades if kept
##   apart for a month, and drops while the group has both faces and heels in it.
## - A group whose members are ALL on a show sells more tickets.
## - Unhappy members can walk out; a group that shrinks below its minimum size
##   breaks up. A Betrayal storyline's Turn breaks a betrayer away from a victim
##   in the same group.
## - Groups have records and can hold team titles (Tag Team / Trios / Stable
##   titles - see MatchTypes.title_fits).
##
## Called from: the group screens, MatchEngine (side bonus), the event screen
## (record_match), Finances (draw bonus), GameState._process_new_week
## (weekly_update), FreeAgency (a released wrestler leaves), Storylines (the Turn).

## min/max: members. bonus: match-quality points at 100 chemistry.
const KINDS: Dictionary = {
	"Tag Team": {"min": 2, "max": 2, "bonus": 12.0, "slot": "team",
		"blurb": "Two wrestlers who work as a unit. The classic tag team."},
	"Trio": {"min": 3, "max": 3, "bonus": 11.0, "slot": "team",
		"blurb": "Three wrestlers working as one - built for six-man matches and Trios titles."},
	"Stable": {"min": 3, "max": 8, "bonus": 8.0, "slot": "stable",
		"blurb": "A faction of three to eight. Looser than a team, but a bigger draw when they all turn up."},
}

## (Phase 110) GROUP STANDING, FINISHERS AND LEADERSHIP:
## - STANDING (Faction.standing): +STANDING_WIN for a win together (+1 more for a 3.5-star match), -STANDING_LOSS for a loss, +1 a week
##   while the group holds a title; kept apart for DECAY_AFTER_DAYS it drifts back towards STANDING_REST. Adds to the draw when everyone
##   appears (get_draw_bonus).
## - A TEAM FINISHER (get_finisher - named from TEAM_FINISHERS the first time it's asked for): when the whole group is on one side and
##   its chemistry is FINISHER_CHEMISTRY or more, the side gets FINISHER_BONUS more quality (get_side_bonus).
## - LEADERSHIP CHALLENGES (check_leadership, monthly from Politics): an Ambitious or Volatile stable member LEADER_CHALLENGE_GAP more
##   influential than the leader may challenge them; the stronger claim (influence, the leader's helped by the group's chemistry) wins -
##   a new leader, or a challenger who storms out (half the time) or sulks.
## - MANAGERS ON THE ROAD: a group with one of your staff Managers keeps its chemistry while it is kept apart.
const STANDING_WIN: int = 3
const STANDING_LOSS: int = 2
const STANDING_REST: int = 30
const FINISHER_CHEMISTRY: int = 50
const FINISHER_BONUS: float = 2.0
const LEADER_CHALLENGE_GAP: int = 10
const LEADER_CHALLENGE_CHANCE: float = 0.35
const TEAM_FINISHERS: Array[String] = ["Double Powerbomb", "Tandem Neckbreaker", "Assisted Moonsault", "Spike Piledriver", "Pop-up Powerbomb",
	"Tandem Superkick", "Flapjack Cutter", "Elevated DDT", "Double Stomp Combo", "Aided Lariat", "Sandwich Dropkick", "Doomsday Bulldog",
	"Tandem Brainbuster", "Total Elimination Kick", "Wheelbarrow Facebuster"]

const START_CHEMISTRY: int = 30
const CHEMISTRY_PER_MATCH: int = 2
const CHEMISTRY_GOOD_MATCH_BONUS: int = 1       # for a 3.5+ star match
const CHEMISTRY_FLOOR: int = 10
const DECAY_AFTER_DAYS: int = 28
const LOG_LENGTH: int = 20


# --- Reading -----------------------------------------------------------------------------

static func find_by_name(faction_name: String) -> Faction:
	for faction in GameState.factions:
		if faction.faction_name == faction_name:
			return faction
	return null


## The group these wrestlers are exactly (same members, any order), or null.
static func find_exact(names: Array) -> Faction:
	for faction in GameState.factions:
		if faction.members.size() != names.size():
			continue
		var same: bool = true
		for member in faction.members:
			if not names.has(member):
				same = false
		if same:
			return faction
	return null


## The Tag Team / Trio this wrestler is in, or null.
static func get_team_of(wrestler_name: String) -> Faction:
	for faction in GameState.factions:
		if KINDS[faction.kind]["slot"] == "team" and faction.members.has(wrestler_name):
			return faction
	return null


## The Stable this wrestler is in, or null.
static func get_stable_of(wrestler_name: String) -> Faction:
	for faction in GameState.factions:
		if KINDS[faction.kind]["slot"] == "stable" and faction.members.has(wrestler_name):
			return faction
	return null


## Every group of the listed kinds, in the order they were formed.
static func get_of_kinds(kinds: Array) -> Array[Faction]:
	var found: Array[Faction] = []
	for faction in GameState.factions:
		if kinds.has(faction.kind):
			found.append(faction)
	return found


## Wrestlers who could join a new (or existing) group of this kind: on the roster
## and not already in that kind of slot.
static func get_available(kind: String) -> Array[Wrestler]:
	var available: Array[Wrestler] = []
	var slot: String = KINDS[kind]["slot"]
	for w in GameState.roster:
		var taken: bool = get_team_of(w.wrestler_name) != null if slot == "team" else get_stable_of(w.wrestler_name) != null
		if not taken:
			available.append(w)
	return available


static func get_chemistry_index(chemistry: int) -> int:
	return GameState.get_tier_index(chemistry)


static func get_chemistry_label(chemistry: int) -> String:
	return ["Poor", "Fair", "Good", "Great", "Perfect"][get_chemistry_index(chemistry)]


## The group's overall alignment from its members: "Face", "Heel", "Tweener" or
## "Mixed" (both faces and heels).
static func get_alignment(faction: Faction) -> String:
	var faces: int = 0
	var heels: int = 0
	for member in faction.members:
		var w: Wrestler = GameState.get_wrestler_by_name(member)
		if w == null:
			continue
		if w.disposition == "Face":
			faces += 1
		elif w.disposition == "Heel":
			heels += 1
	if faces > 0 and heels > 0:
		return "Mixed"
	if faces > 0:
		return "Face"
	if heels > 0:
		return "Heel"
	return "Tweener"


## Average popularity of the members (0-100).
static func get_popularity(faction: Faction) -> int:
	var total: float = 0.0
	var count: int = 0
	for member in faction.members:
		var w: Wrestler = GameState.get_wrestler_by_name(member)
		if w != null:
			total += w.popularity
			count += 1
	return int(round(total / count)) if count > 0 else 0


## Titles this group currently holds: a team title whose holders are all members.
static func get_titles_held(faction: Faction) -> Array[String]:
	var held: Array[String] = []
	for title in GameState.titles:
		if not title.is_active or title.is_vacant or not title.is_team_title() or title.holder_names.is_empty():
			continue
		var all_members: bool = true
		for holder in title.holder_names:
			if not faction.members.has(holder):
				all_members = false
		if all_members:
			held.append(title.title_name)
	return held


# --- Effects in matches ----------------------------------------------------------------------

## Extra match-quality points (0-100 scale) for a side made up of these
## wrestlers: the best group with two or more members among them. Scaled by
## chemistry and by how much of the group is on the side.
static func get_side_bonus(side_names: Array) -> float:
	if side_names.size() < 2:
		return 0.0
	var best: float = 0.0
	for faction in GameState.factions:
		var present: int = 0
		for member in faction.members:
			if side_names.has(member):
				present += 1
		if present < 2:
			continue
		var full: float = float(present) / faction.members.size()
		var bonus: float = faction.chemistry / 100.0 * float(KINDS[faction.kind]["bonus"]) * full
		# (Phase 110) The whole group, gelled: their team finisher.
		if present == faction.members.size() and faction.chemistry >= FINISHER_CHEMISTRY:
			bonus += FINISHER_BONUS
		best = maxf(best, bonus)
	return best


## (Phase 110) The group's double-team finisher, named the first time it is asked for.
static func get_finisher(faction: Faction) -> String:
	if faction.finisher == "":
		faction.finisher = TEAM_FINISHERS[absi(faction.faction_name.hash()) % TEAM_FINISHERS.size()]
	return faction.finisher


## (Phase 110) A word for a group's standing.
static func get_standing_label(standing: int) -> String:
	return ["Unknown", "Lower card", "Established", "Top act", "The top group"][GameState.get_tier_index(standing)]


## Phase 64: whether some members of this group share no language and nobody - another member or a Translator - bridges them.
static func has_language_barrier(faction: Faction) -> bool:
	var people: Array = []
	for member in faction.members:
		var w: Wrestler = GameState.get_wrestler_by_name(member)
		if w != null:
			people.append(w)
	return not Languages.get_unbridged_pair(people).is_empty()


## Extra draw (0-0.1, on the 0-1 average-popularity scale) for a show on which
## every member of some group appears. Stronger with better chemistry.
static func get_draw_bonus(wrestler_names: Array[String]) -> float:
	var total: float = 0.0
	for faction in GameState.factions:
		var everyone: bool = true
		for member in faction.members:
			if not wrestler_names.has(member):
				everyone = false
		if everyone:
			# (Phase 110) ...and a group the fans rate draws more (Faction.standing).
			total += 0.02 + faction.chemistry / 100.0 * 0.03 + faction.standing / 100.0 * 0.03
	return minf(total, 0.12)


# --- Making and changing groups ------------------------------------------------------------------

## A sensible default name from the members' surnames.
static func default_name(kind: String, member_names: Array) -> String:
	var surnames: Array[String] = []
	for member in member_names:
		var parts: PackedStringArray = String(member).split(" ")
		surnames.append(parts[parts.size() - 1])
	if surnames.is_empty():
		return ""
	if kind == "Stable":
		return "%s's Army" % surnames[0] if surnames.size() > 0 else ""
	return MatchTypes.join_names(surnames)


## Returns "" if this group could be formed, or the reason it can't.
static func check_can_create(kind: String, faction_name: String, member_names: Array) -> String:
	if not KINDS.has(kind):
		return "Pick a kind of group."
	if faction_name.strip_edges() == "":
		return "Give it a name."
	if find_by_name(faction_name.strip_edges()) != null:
		return "There is already a group called %s." % faction_name.strip_edges()
	var info: Dictionary = KINDS[kind]
	if member_names.size() < int(info["min"]) or member_names.size() > int(info["max"]):
		if int(info["min"]) == int(info["max"]):
			return "A %s needs exactly %s." % [kind, UITheme.plural(int(info["min"]), "wrestler")]
		return "A %s needs %d to %d wrestlers." % [kind, int(info["min"]), int(info["max"])]
	for member in member_names:
		var w: Wrestler = GameState.get_wrestler_by_name(member)
		if w == null:
			return "%s isn't on your roster." % member
		var existing: Faction = get_team_of(member) if info["slot"] == "team" else get_stable_of(member)
		if existing != null:
			return "%s is already in %s." % [member, existing.faction_name]
	var refusal: String = Relationships.get_refusal(member_names)
	if refusal != "":
		return refusal
	return Divisions.check_group(kind, member_names)


## Forms a group (call check_can_create first). Returns it.
static func create(kind: String, faction_name: String, member_names: Array, leader: String = "") -> Faction:
	var faction := Faction.new()
	faction.kind = kind
	faction.faction_name = faction_name.strip_edges()
	for member in member_names:
		faction.members.append(member)
	faction.leader = leader if faction.members.has(leader) else faction.members[0] if kind == "Stable" else ""
	faction.created_total_days = GameState.get_total_days_elapsed()
	faction.last_together_day = faction.created_total_days
	faction.chemistry = get_starting_chemistry(faction.members)

	GameState.factions.append(faction)
	for member in faction.members:
		_link(member, faction)
	_note(faction, "%s formed." % _describe(faction), true)
	return faction


## The chemistry a new group of these wrestlers starts with: good team workers start warmer (their average Teamwork), and (phase 64)
## countrymen, or at least people who can talk to each other, click sooner - a group that can't talk starts cold.
static func get_starting_chemistry(member_names: Array) -> int:
	var teamwork: float = 0.0
	var count: int = 0
	for member in member_names:
		var w: Wrestler = GameState.get_wrestler_by_name(String(member))
		if w != null:
			teamwork += w.teamwork
			count += 1
	var chemistry: int = clampi(START_CHEMISTRY + int(round(teamwork / maxi(count, 1) * 0.15)) - 5, 20, 60)
	return clampi(chemistry + Languages.get_chemistry_modifier(member_names), 15, 66)


## (Phase 92) FORECAST for a group of these wrestlers (the Group Builder page): everything a booker wants to know before teaming them,
## from the rules this group would live under. `faction` is the group being edited (its current chemistry stands; null for a new one).
## Returns {
##   "chemistry" (what it starts on - get_starting_chemistry - or the edited group's own), "label" (Poor...Perfect),
##   "match_bonus" (match-quality points when they all team, at that chemistry - KINDS "bonus"), "max_bonus" (at 100),
##   "teamwork" (their average), "language" (Languages.get_chemistry_modifier), "barrier" ([a, b] who can't talk, or []),
##   "alignment" (Face / Heel / Tweener / Mixed), "popularity" (their average), "draw" (the ticket boost when all of them are on a show),
##   "pairs" ([{"a", "b", "v", "word", "why"}] - every pair, strongest feeling first), "notes" ([{"text", "tone": good / warn / bad}]),
##   "problem" (why it can't be formed - the members only; "" if it can)}.
## (Phase 93) `manager_name`: the manager chosen for it - a note on what a staff Manager adds (each member's draw, at
## Staff.GROUP_MANAGER_SHARE, better the more they like them) and "manager_pairs" ([{"a" (the member), "b" (the manager), "v", "word",
## "why"}]) - how each member feels about them.
static func forecast_group(kind: String, member_names: Array, faction: Faction = null, manager_name: String = "") -> Dictionary:
	var people: Array[Wrestler] = []
	for member in member_names:
		var w: Wrestler = GameState.get_wrestler_by_name(String(member))
		if w != null:
			people.append(w)
	var info: Dictionary = KINDS.get(kind, KINDS["Tag Team"])
	var chemistry: int = faction.chemistry if faction != null else get_starting_chemistry(member_names)
	var teamwork: float = 0.0
	var popularity: float = 0.0
	var faces: int = 0
	var heels: int = 0
	for w in people:
		teamwork += w.teamwork
		popularity += w.popularity
		if w.disposition == "Face":
			faces += 1
		elif w.disposition == "Heel":
			heels += 1
	var count: float = maxf(float(people.size()), 1.0)
	var alignment: String = "Mixed" if faces > 0 and heels > 0 else ("Face" if faces > 0 else ("Heel" if heels > 0 else "Tweener"))
	var pairs: Array[Dictionary] = []
	for i in range(people.size()):
		for j in range(i + 1, people.size()):
			var value: int = Relationships.get_bond(people[i], people[j].wrestler_name)
			pairs.append({"a": people[i].wrestler_name, "b": people[j].wrestler_name, "v": value, "word": Relationships.get_word(value),
				"why": Relationships.get_why(people[i], people[j].wrestler_name)})
	pairs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return absi(int(x["v"])) > absi(int(y["v"])))
	var barrier: Array = Languages.get_unbridged_pair(people) if people.size() >= 2 else []
	var result: Dictionary = {
		"chemistry": chemistry, "label": get_chemistry_label(chemistry),
		"match_bonus": chemistry / 100.0 * float(info["bonus"]), "max_bonus": float(info["bonus"]),
		"teamwork": teamwork / count, "language": Languages.get_chemistry_modifier(member_names), "barrier": barrier,
		"alignment": alignment, "popularity": int(round(popularity / count)), "draw": 0.02 + chemistry / 100.0 * 0.03,
		"pairs": pairs, "notes": [] as Array[Dictionary], "problem": check_members(kind, member_names, faction),
		"manager_pairs": [] as Array[Dictionary],
	}
	var notes: Array[Dictionary] = result["notes"]
	if people.size() < 2:
		return result
	# Chemistry and what it buys.
	notes.append({"tone": "good" if chemistry >= 45 else "warn", "text": "%s %s chemistry (%d): +%.1f match quality whenever they team up - up to +%d as they gel (+%d a match together, more for a good one)." % [
		"Has" if faction != null else "Starts on", get_chemistry_label(chemistry).to_lower(), chemistry, float(result["match_bonus"]), int(info["bonus"]), CHEMISTRY_PER_MATCH]})
	# Teamwork.
	var avg_teamwork: float = float(result["teamwork"])
	if avg_teamwork >= 70:
		notes.append({"tone": "good", "text": "Natural team workers (Teamwork %d): they start warmer." % int(round(avg_teamwork))})
	elif avg_teamwork < 45:
		notes.append({"tone": "warn", "text": "Poor team workers (Teamwork %d): they start colder." % int(round(avg_teamwork))})
	# Language.
	if not barrier.is_empty():
		notes.append({"tone": "bad", "text": "Language barrier: %s and %s can't talk to each other and nobody bridges them - a colder start, slower to gel, and it shows in their matches. A Translator helps." % [
			(barrier[0] as Wrestler).wrestler_name, (barrier[1] as Wrestler).wrestler_name]})
	elif int(result["language"]) > 0:
		notes.append({"tone": "good", "text": "%s: they click sooner (+%d chemistry)." % ["Countrymen" if int(result["language"]) == Languages.CHEMISTRY_SAME_NATION else "They share a language", int(result["language"])]})
	# Faces and heels.
	if alignment == "Mixed":
		notes.append({"tone": "warn", "text": "Faces and heels together: the group's chemistry slips every week until they are all on one side."})
	else:
		notes.append({"tone": "good", "text": "All %s: no tension over sides." % ("faces" if alignment == "Face" else ("heels" if alignment == "Heel" else "tweeners"))})
	# How they feel about each other.
	for pair in pairs:
		var value: int = int(pair["v"])
		if value <= Relationships.ENEMY:
			continue
		if value <= Relationships.DISLIKE:
			notes.append({"tone": "warn", "text": "%s and %s dislike each other%s - it could turn into a feud." % [pair["a"], pair["b"], (" (%s)" % pair["why"]) if String(pair["why"]) != "" else ""]})
		elif value >= Relationships.FRIEND:
			notes.append({"tone": "good", "text": "%s and %s are %s%s." % [pair["a"], pair["b"], String(pair["word"]).to_lower(), (" (%s)" % pair["why"]) if String(pair["why"]) != "" else ""]})
	# Unhappy members walk out of a group that isn't gelling.
	for w in people:
		if w.morale < 25:
			notes.append({"tone": "warn", "text": "%s is unhappy (morale %d): while chemistry is under 35, they may walk out." % [w.wrestler_name, w.morale]})
	# Brands.
	if Brands.is_split():
		var brands: Array[String] = []
		for w in people:
			if not brands.has(w.brand):
				brands.append(w.brand)
		if brands.size() > 1:
			notes.append({"tone": "warn", "text": "They're on different brands (%s): they can only team up where the others appear as guests." % ", ".join(brands)})
	notes.append({"tone": "good", "text": "Average popularity %d. With all of them on a show it draws a little better (+%d%% on the draw)." % [int(result["popularity"]), int(round(float(result["draw"]) * 100.0))]})
	# (Phase 93) The manager.
	var manager_pairs: Array[Dictionary] = result["manager_pairs"]
	if manager_name != "":
		for w in people:
			var value: int = Relationships.get_bond(w, manager_name)
			manager_pairs.append({"a": w.wrestler_name, "b": manager_name, "v": value, "word": Relationships.get_word(value), "why": Relationships.get_why(w, manager_name)})
		var staff_manager: StaffMember = null
		for member in Staff.get_members("Manager"):
			if member.staff_name == manager_name:
				staff_manager = member
		if staff_manager != null:
			var share: float = float(Staff.GROUP_MANAGER_SHARE.get(kind, 0.3))
			notes.append({"tone": "good", "text": "%s speaks for them: each member draws up to +%d (a %s shares its manager - a manager of their own would give one wrestler +%d). Members who like the manager get more from them." % [
				manager_name, int(round(staff_manager.get_effective_ability() * 0.15 * share)), kind.to_lower(), int(round(staff_manager.get_effective_ability() * 0.15))]})
		else:
			notes.append({"tone": "warn", "text": "%s is an on-screen mouthpiece only: hire a Manager on the Staff screen for a real draw boost." % manager_name})
		for pair in manager_pairs:
			if int(pair["v"]) <= Relationships.DISLIKE:
				notes.append({"tone": "warn", "text": "%s %s the manager - they'll get less from them." % [pair["a"], "can't stand" if int(pair["v"]) <= Relationships.ENEMY else "dislikes"]})
	return result


## Why these members can't be a `kind` (ignoring the name): the size, anyone already in that kind of group (other than `faction` itself),
## enemies who refuse to work together, and the division rules. "" if they can.
static func check_members(kind: String, member_names: Array, faction: Faction = null) -> String:
	if not KINDS.has(kind):
		return "Pick a kind of group."
	var info: Dictionary = KINDS[kind]
	if member_names.size() < int(info["min"]) or member_names.size() > int(info["max"]):
		if int(info["min"]) == int(info["max"]):
			return "A %s needs exactly %s." % [kind, UITheme.plural(int(info["min"]), "wrestler")]
		return "A %s needs %d to %d wrestlers." % [kind, int(info["min"]), int(info["max"])]
	for member in member_names:
		if GameState.get_wrestler_by_name(String(member)) == null:
			return "%s isn't on your roster." % member
		var existing: Faction = get_team_of(String(member)) if info["slot"] == "team" else get_stable_of(String(member))
		if existing != null and existing != faction:
			return "%s is already in %s." % [member, existing.faction_name]
	var refusal: String = Relationships.get_refusal(member_names)
	if refusal != "":
		return refusal
	return Divisions.check_group(kind, member_names)


## (Phase 92) Applies an edited member list to a group (the Group Builder page) in one go - the whole new line-up is checked first
## (check_members), so a swap never passes through a size the group can't be (add_member refuses a third tag partner; remove_member
## breaks up a team left with one). Newcomers cost chemistry as add_member's do; the leader stays a member. Returns "" or why not.
static func set_members(faction: Faction, member_names: Array) -> String:
	var problem: String = check_members(faction.kind, member_names, faction)
	if problem != "":
		return problem
	for member in faction.members.duplicate():
		if not member_names.has(member):
			faction.members.erase(member)
			_unlink(member, faction)
			_note(faction, "%s was dropped." % member, false)
	for member in member_names:
		if not faction.members.has(String(member)):
			faction.members.append(String(member))
			_link(String(member), faction)
			faction.chemistry = maxi(faction.chemistry - 5, CHEMISTRY_FLOOR)
			_note(faction, "%s joined." % member, true)
	if faction.leader != "" and not faction.members.has(faction.leader):
		faction.leader = faction.members[0] if faction.kind == "Stable" else ""
	return ""


static func rename(faction: Faction, new_name: String) -> String:
	new_name = new_name.strip_edges()
	if new_name == "":
		return "Give it a name."
	var existing: Faction = find_by_name(new_name)
	if existing != null and existing != faction:
		return "There is already a group called %s." % new_name
	var old_name: String = faction.faction_name
	faction.faction_name = new_name
	for member in faction.members:
		var w: Wrestler = GameState.get_wrestler_by_name(member)
		if w == null:
			continue
		if w.tag_team_name == old_name:
			w.tag_team_name = new_name
		if w.stable_name == old_name:
			w.stable_name = new_name
	# (Phase 67) The group storylines it is part of know it by name.
	for story in GameState.storylines:
		for i in range(story.groups.size()):
			if story.groups[i] == old_name:
				story.groups[i] = new_name
	_note(faction, "Renamed from %s." % old_name, true)
	return ""


## (Phase 67) The running group storylines (a war, an invasion, a mutiny - Storylines.GROUP_KINDS) this group is a side of.
static func get_wars(faction: Faction) -> Array[Storyline]:
	var found: Array[Storyline] = []
	for story in Storylines.get_active():
		if Storylines.GROUP_KINDS.has(story.kind) and story.groups.has(faction.faction_name):
			found.append(story)
	return found


static func can_add_member(faction: Faction, wrestler_name: String) -> String:
	var info: Dictionary = KINDS[faction.kind]
	if faction.members.size() >= int(info["max"]):
		return "A %s can have at most %d members." % [faction.kind, int(info["max"])]
	var existing: Faction = get_team_of(wrestler_name) if info["slot"] == "team" else get_stable_of(wrestler_name)
	if existing != null:
		return "%s is already in %s." % [wrestler_name, existing.faction_name]
	if GameState.get_wrestler_by_name(wrestler_name) == null:
		return "%s isn't on your roster." % wrestler_name
	var refusal: String = Relationships.get_refusal(faction.members + [wrestler_name])
	if refusal != "":
		return refusal
	return Divisions.check_group(faction.kind, faction.members + [wrestler_name])


static func add_member(faction: Faction, wrestler_name: String) -> String:
	var error: String = can_add_member(faction, wrestler_name)
	if error != "":
		return error
	faction.members.append(wrestler_name)
	_link(wrestler_name, faction)
	# A newcomer takes a little getting used to.
	faction.chemistry = maxi(faction.chemistry - 5, CHEMISTRY_FLOOR)
	_note(faction, "%s joined." % wrestler_name, true)
	return ""


## Removes a member. A group that falls below its minimum size breaks up. Returns
## true if the group still exists afterwards.
static func remove_member(faction: Faction, wrestler_name: String, reason: String = "left") -> bool:
	if not faction.members.has(wrestler_name):
		return true
	faction.members.erase(wrestler_name)
	_unlink(wrestler_name, faction)
	if faction.leader == wrestler_name:
		faction.leader = faction.members[0] if not faction.members.is_empty() and faction.kind == "Stable" else ""
	if faction.members.size() < int(KINDS[faction.kind]["min"]):
		disband(faction, "%s %s and %s is no more." % [wrestler_name, reason, faction.faction_name])
		return false
	_note(faction, "%s %s." % [wrestler_name, reason], false)
	if reason.contains("walked") or reason.contains("turned"):
		Inbox.post("Roster", "%s has left %s" % [wrestler_name, faction.faction_name], "%s %s." % [wrestler_name, reason], "faction:%s" % faction.faction_name)
	return true


static func set_leader(faction: Faction, wrestler_name: String) -> void:
	if faction.members.has(wrestler_name):
		faction.leader = wrestler_name
		_note(faction, "%s is now the leader." % wrestler_name, true)


## (Phase 93) GROUP MANAGERS. A group's manager (Faction.manager) is a staff Manager - one person speaks for one client, a wrestler or a
## group, so a Manager already looking after someone else can't take it - or a wrestler outside the group (an on-screen mouthpiece, no
## effect). "" = nobody. Returns "" or why not.
static func check_manager(faction: Faction, manager_name: String, member_names: Array = []) -> String:
	if manager_name == "":
		return ""
	var members: Array = member_names if not member_names.is_empty() else (faction.members if faction != null else [])
	if members.has(manager_name):
		return "%s is in the group - a manager speaks for it from outside." % manager_name
	if Staff.is_staff_manager(manager_name):
		var client: String = Staff.get_manager_client(manager_name, faction)
		if client != "":
			return "%s already manages %s." % [manager_name, client]
		return ""
	if GameState.get_wrestler_by_name(manager_name) == null:
		return "%s isn't one of your Managers or wrestlers." % manager_name
	return ""


static func set_manager(faction: Faction, manager_name: String) -> String:
	var problem: String = check_manager(faction, manager_name)
	if problem != "":
		return problem
	if faction.manager != manager_name:
		faction.manager = manager_name
		_note(faction, ("%s now manages the group." % manager_name) if manager_name != "" else "The group has no manager now.", true)
	return ""


## The group a person manages, or null.
static func get_managed_group(manager_name: String) -> Faction:
	if manager_name == "":
		return null
	for faction in GameState.factions:
		if faction.manager == manager_name:
			return faction
	return null


## Breaks a group up. Its news is kept on the object but it leaves the game.
static func disband(faction: Faction, why: String = "") -> void:
	# (Phase 93) Its manager is free again (the field goes with the group).
	faction.manager = ""
	for member in faction.members.duplicate():
		_unlink(member, faction)
	GameState.factions.erase(faction)
	if GameState.selected_faction == faction:
		GameState.selected_faction = null
	# A group's news isn't shown once it is gone, but the reason is worth a line
	# for the Boardroom-style log elsewhere; keep it simple.
	if why != "":
		_note(faction, why, false)
		if why.contains("walked") or why.contains("turned"):
			Inbox.post("Roster", "%s has broken up" % faction.faction_name, why, "res://ui/screens/tag_teams_screen.tscn")


## A wrestler has left the promotion (released).
static func on_wrestler_left(wrestler_name: String) -> void:
	for faction in GameState.factions.duplicate():
		if faction.members.has(wrestler_name):
			remove_member(faction, wrestler_name, "left the promotion")


## The Betrayal storyline's Turn: a betrayer who is in the same group as the
## victim walks out.
static func on_betrayal(betrayer_name: String, victim_name: String) -> void:
	for faction in GameState.factions.duplicate():
		if faction.members.has(betrayer_name) and faction.members.has(victim_name):
			remove_member(faction, betrayer_name, "turned on %s and walked out" % victim_name)


# --- A new game's groups ---------------------------------------------------------------------

const TEAM_NAMES: Array[String] = [
	"The Iron Brothers", "Night Riders", "Steel Dynasty", "Thunder & Lightning", "The Wrecking Crew",
	"Bad Company", "Dark Alliance", "Blood Brothers", "Twin Fury", "Fallen Angels", "The Hitmen",
	"Skull Squad", "The Enforcers", "Crimson Tide", "Rough Justice", "Brass Knuckle Boys",
	"The Bounty Hunters", "Rising Sun", "Motor City Machine", "The Untouchables",
]
const STABLE_NAMES: Array[String] = [
	"The Order", "Blackout", "The Syndicate", "Dominion", "The Brotherhood", "Legacy", "The Cartel",
	"Ironclad", "The Collective", "New Regime", "Vanguard", "The Inner Circle",
]


## Forms the tag teams, trios and stables a new game starts with, sized to the roster
## (about one team for every seven wrestlers, a trio for every 25, a stable for every
## 18). Members share an alignment (a face team, a heel stable...) and a similar
## standing, and each group starts with some history: a record, and chemistry from
## having worked together. Called from GameState.start_new_game, before the titles are
## handed out, so a tag title can go to a real tag team.
## (Phase 87) With STARTING_HEEL_STABLE_ROSTER+ workers the first stable is a cohesive heel one (so The Mole can start on a fresh roster -
## Storylines.get_mole_targets), and afterwards a face and a heel group are made sure of (a tag team of the missing alignment), so a
## Corporate Mandate has its authority and its rebels.
static func create_starting_groups() -> void:
	var count: int = GameState.roster.size()
	# (Phase 94) Capped for the big rosters: a 190-wrestler promotion runs about a dozen tag teams and a handful of stables, not 27 and 10.
	var teams: int = clampi(roundi(count / 7.0), 0, STARTING_MAX["teams"])
	var trios: int = mini(floori(count / 25.0), STARTING_MAX["trios"])
	var stables: int = mini(floori(count / 18.0), STARTING_MAX["stables"])
	var used_names: Array[String] = []
	for i in range(stables):
		_start_group("Stable", used_names, [], "Heel" if i == 0 and count >= STARTING_HEEL_STABLE_ROSTER else "")
	if count >= STARTING_HEEL_STABLE_ROSTER and Storylines.get_mole_targets().is_empty():
		_start_group("Stable", used_names, [], "Heel")
	for i in range(trios):
		_start_group("Trio", used_names)
	# Relatives on the roster make natural tag teams: form those first.
	var family_teams: int = 0
	for pair in Families.get_roster_pairs():
		if family_teams >= teams:
			break
		if pair[0].gender != pair[1].gender:
			continue
		var duo: Array[Wrestler] = [pair[0], pair[1]]
		duo[1].disposition = duo[0].disposition
		_start_group("Tag Team", used_names, duo)
		family_teams += 1
	for i in range(teams - family_teams):
		_start_group("Tag Team", used_names)
	# (Phase 87) At least one face group and one heel group.
	# (A few tries: a team is one gender, and a randomly picked anchor may have no partner of theirs.)
	for alignment in ["Face", "Heel"]:
		for attempt in range(6):
			if _has_group_of(alignment) or _start_group("Tag Team", used_names, [], alignment) != null:
				break


## (Phase 94) The most of each kind a new game starts with (the counts otherwise follow the roster's size).
const STARTING_MAX: Dictionary = {"teams": 14, "trios": 3, "stables": 6}


## (Phase 87) The roster size from which a new game's first stable is a heel one.
const STARTING_HEEL_STABLE_ROSTER: int = 20


## (Phase 87) Is any group mostly of this alignment (Storylines.get_group_alignment)?
static func _has_group_of(alignment: String) -> bool:
	for faction in GameState.factions:
		if Storylines.get_group_alignment(faction.members) == alignment:
			return true
	return false


## `forced`: the exact wrestlers to use (a family team) instead of picking a fitting group.
## (Phase 87) `alignment`: "Face" or "Heel" to make the group that alignment for sure - its own people first, tweeners to fill it, who
## take the group's side so it is cohesive. "" picks whichever alignment has enough people. Returns the group (null if none could form).
static func _start_group(kind: String, used_names: Array[String], forced: Array[Wrestler] = [], alignment: String = "") -> Faction:
	var info: Dictionary = KINDS[kind]
	var size: int = int(info["min"]) if int(info["min"]) == int(info["max"]) else randi_range(3, 5)
	var available: Array[Wrestler] = get_available(kind)

	var members: Array[Wrestler] = []
	if not forced.is_empty():
		members = forced
	else:
		# A face group or a heel group, whichever has enough people (tweeners fit either).
		var alignments: Array[String] = ["Face", "Heel"]
		alignments.shuffle()
		if alignment != "":
			alignments = [alignment] as Array[String]
		var candidates: Array[Wrestler] = []
		for side in alignments:
			candidates = available.filter(func(w: Wrestler) -> bool: return w.disposition == side or w.disposition == "Tweener")
			if candidates.size() >= size:
				break
		if candidates.size() < size:
			return null

		# Similar names in the business: the anchor plus the people closest to them in standing.
		var anchor: Wrestler = candidates[randi() % candidates.size()]
		# Teams and trios are all men or all women (a stable can be any mix).
		if kind != "Stable":
			candidates = candidates.filter(func(w: Wrestler) -> bool: return w.gender == anchor.gender)
			if candidates.size() < size:
				return null
		candidates.sort_custom(func(a: Wrestler, b: Wrestler) -> bool:
			return absf(MatchEngine._get_standing(a) - MatchEngine._get_standing(anchor)) < absf(MatchEngine._get_standing(b) - MatchEngine._get_standing(anchor))
		)
		members = candidates.slice(0, size)
		# (Phase 87) A group made for an alignment is cohesive: its tweeners take its side (before you took over).
		if alignment != "":
			for w in members:
				if w.disposition == "Tweener":
					w.disposition = alignment
	var member_names: Array[String] = []
	var leader: Wrestler = members[0]
	for w in members:
		member_names.append(w.wrestler_name)
		if MatchEngine._get_standing(w) > MatchEngine._get_standing(leader):
			leader = w

	var group_name: String = _pick_name(kind, member_names, used_names)
	var faction: Faction = create(kind, group_name, member_names, leader.wrestler_name if kind == "Stable" else "")

	# They have been around: a bit of history, and chemistry to match.
	var today: int = GameState.get_total_days_elapsed()
	faction.created_total_days = today - randi_range(40, 500)
	faction.matches = randi_range(2, 14)
	faction.wins = randi_range(0, faction.matches)
	faction.losses = faction.matches - faction.wins
	faction.last_together_day = today - randi_range(0, 21)
	faction.chemistry = clampi(faction.chemistry + randi_range(5, 30), 25, 75)
	faction.log.clear()
	_note(faction, "%s were together before you took over." % group_name, true)
	return faction


static func _pick_name(kind: String, member_names: Array, used_names: Array[String]) -> String:
	var pool: Array[String] = STABLE_NAMES if kind == "Stable" else TEAM_NAMES
	var free: Array[String] = []
	for candidate in pool:
		if not used_names.has(candidate) and find_by_name(candidate) == null:
			free.append(candidate)
	var group_name: String = free[randi() % free.size()] if not free.is_empty() else default_name(kind, member_names)
	used_names.append(group_name)
	return group_name

# --- Matches and weeks --------------------------------------------------------------------------

## A match has been run. `sides` are name arrays, `winner_side` the winning index
## and `stars` the match's overall rating. Groups with two or more members on the
## same side gain chemistry and a win, a loss or (a Time-Limit Draw) a draw.
static func record_match(sides: Array, winner_side: int, stars: float, is_draw: bool = false) -> void:
	var today: int = GameState.get_total_days_elapsed()
	for faction in GameState.factions:
		for i in range(sides.size()):
			var present: int = 0
			for member in faction.members:
				if sides[i].has(member):
					present += 1
			if present < 2:
				continue
			faction.matches += 1
			faction.last_together_day = today
			if is_draw:
				faction.draws += 1
			elif i == winner_side:
				faction.wins += 1
				faction.standing = mini(faction.standing + STANDING_WIN + (1 if stars >= 3.5 else 0), 100)
			else:
				faction.losses += 1
				faction.standing = maxi(faction.standing - STANDING_LOSS, 0)
			var gain: int = CHEMISTRY_PER_MATCH + (CHEMISTRY_GOOD_MATCH_BONUS if stars >= 3.5 else 0)
			# (Phase 64) Partners who can't talk to each other (and nobody bridges them) gel more slowly.
			if has_language_barrier(faction):
				gain = maxi(gain - 1, 0)
			# (Phase 109) Friends gel faster (Politics.get_chemistry_bonus).
			gain += Politics.get_chemistry_bonus(faction.members)
			faction.chemistry = clampi(faction.chemistry + gain, 0, 100)
			break


## From GameState._process_new_week: chemistry fades when a group is kept apart
## or split between faces and heels, and unhappy members may walk out.
static func weekly_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for faction in GameState.factions.duplicate():
		# Kept apart - (phase 110) unless one of your Managers keeps them together on the road; their standing drifts back to the pack.
		var apart: bool = today - faction.last_together_day >= DECAY_AFTER_DAYS
		if apart and faction.chemistry > CHEMISTRY_FLOOR and not (faction.manager != "" and Staff.is_staff_manager(faction.manager)):
			faction.chemistry = maxi(faction.chemistry - 2, CHEMISTRY_FLOOR)
		if apart and faction.standing != STANDING_REST:
			faction.standing += signi(STANDING_REST - faction.standing)
		# (Phase 110) Champions are talked about.
		if not get_titles_held(faction).is_empty():
			faction.standing = mini(faction.standing + 1, 100)
		# Faces and heels in the same group don't gel.
		if get_alignment(faction) == "Mixed":
			faction.chemistry = maxi(faction.chemistry - 1, CHEMISTRY_FLOOR)
			if faction.log.is_empty() or not String(faction.log[-1]["text"]).begins_with("Tension"):
				_note(faction, "Tension: the group has both faces and heels in it.", false)

		# Unhappy members walk out.
		for member in faction.members.duplicate():
			var w: Wrestler = GameState.get_wrestler_by_name(member)
			if w != null and w.morale < 25 and faction.chemistry < 35 and randf() < 0.15:
				remove_member(faction, member, "walked out unhappy")
				break
	# (Phase 96) The office's group ideas: tag team pairings when teams are thin, and a writer's stable concept (see Pitches).
	Pitches.weekly_update()


## (Phase 110) The 1st of the month (from Politics.monthly_update): an ambitious stable member may challenge the leader (see the notes at
## the top).
static func check_leadership() -> void:
	for faction in GameState.factions.duplicate():
		if faction.kind != "Stable" or faction.leader == "":
			continue
		var leader: Wrestler = GameState.get_wrestler_by_name(faction.leader)
		if leader == null:
			continue
		var leader_claim: int = Contracts.get_influence(leader)
		for member in faction.members:
			var w: Wrestler = GameState.get_wrestler_by_name(member)
			if w == null or w == leader or not ["Ambitious", "Volatile"].has(w.personality):
				continue
			var claim: int = Contracts.get_influence(w)
			if claim < leader_claim + LEADER_CHALLENGE_GAP or randf() >= LEADER_CHALLENGE_CHANCE:
				continue
			# The stronger claim wins: the leader is helped by a group that works.
			var challenger_wins: bool = claim + randi_range(-10, 10) > leader_claim + faction.chemistry / 5 + randi_range(-10, 10)
			var group_name: String = faction.faction_name
			if challenger_wins:
				set_leader(faction, w.wrestler_name)
				leader.morale = maxi(leader.morale - 8, 0)
				Relationships.change(leader, w, -12, "took the leadership of %s" % group_name)
				Inbox.post("Roster", "%s has taken over %s" % [w.wrestler_name, group_name],
					"%s challenged %s for the leadership of %s - and won. %s isn't taking it well." % [w.wrestler_name, leader.wrestler_name, group_name, leader.wrestler_name],
					"faction:%s" % group_name)
			elif randf() < 0.5:
				remove_member(faction, w.wrestler_name, "challenged %s for the leadership, lost, and stormed out" % leader.wrestler_name)
				Inbox.post("Roster", "%s has left %s" % [w.wrestler_name, group_name],
					"%s challenged %s for the leadership of %s, lost, and stormed out." % [w.wrestler_name, leader.wrestler_name, group_name], "faction:%s" % group_name)
			else:
				w.morale = maxi(w.morale - 8, 0)
				Relationships.change(w, leader, -8, "lost a leadership challenge")
				_note(faction, "%s challenged %s for the leadership and lost." % [w.wrestler_name, leader.wrestler_name], false)
			break


# --- Internals --------------------------------------------------------------------------------------

static func _describe(faction: Faction) -> String:
	return "%s (%s)" % [faction.faction_name, MatchTypes.join_names(faction.members)]


static func _link(wrestler_name: String, faction: Faction) -> void:
	var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
	if w == null:
		return
	if KINDS[faction.kind]["slot"] == "team":
		w.tag_team_name = faction.faction_name
	else:
		w.stable_name = faction.faction_name


static func _unlink(wrestler_name: String, faction: Faction) -> void:
	var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
	if w == null:
		return
	if w.tag_team_name == faction.faction_name:
		w.tag_team_name = ""
	if w.stable_name == faction.faction_name:
		w.stable_name = ""


static func _note(faction: Faction, text: String, good: bool) -> void:
	faction.log.append({
		"date": GameState.get_date_from_total_days(GameState.get_total_days_elapsed()),
		"text": text,
		"good": good,
	})
	while faction.log.size() > LOG_LENGTH:
		faction.log.pop_front()
