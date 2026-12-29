extends RefCounted
class_name Families

## The rules for wrestling families - pure logic, no UI. Wrestling runs in families, so
## wrestlers can be related: a father and his son, brothers, cousins. A wrestler's
## `family` list holds each relative's name and relationship, and the two sides always
## agree (if Rick is Jake's father, Jake is Rick's son). Relatives share a surname and can
## be anywhere in the world: on your roster, free agents, working for a rival, retired
## (an alumnus - the legends who came before) or in the academy.
##
## What it does:
## - A new game starts with a few legends who have retired (some of their children are on
##   your roster), some brothers, and a free agent who is related to someone you employ.
## - Fresh talent arriving each month is sometimes the child or brother of someone already
##   in the game (see maybe_make_relative). A second generation starts a little more over.
## - Relatives take it personally when you release someone (their morale and opinion of
##   you fall), and are pleased when you sign a relative (see Contracts, FreeAgency).
## - Relatives on the roster make natural tag teams (see Factions.create_starting_groups).

const MAX_RELATIVES: int = 3
const LEGEND_TITLES: Array[String] = ["World Championship", "Heavyweight Championship", "Tag Team Championship", "National Championship"]

## What the OTHER person becomes when you describe yourself: if B is A's "Father", A is B's
## "Son" (or "Daughter"). Keyed by relation, then gender of the one being described.
const INVERSE: Dictionary = {
	"Father": {"Male": "Son", "Female": "Daughter"},
	"Mother": {"Male": "Son", "Female": "Daughter"},
	"Son": {"Male": "Father", "Female": "Mother"},
	"Daughter": {"Male": "Father", "Female": "Mother"},
	"Brother": {"Male": "Brother", "Female": "Sister"},
	"Sister": {"Male": "Brother", "Female": "Sister"},
	"Uncle": {"Male": "Nephew", "Female": "Niece"},
	"Nephew": {"Male": "Uncle", "Female": "Aunt"},
	"Cousin": {"Male": "Cousin", "Female": "Cousin"},
}


# --- Reading -------------------------------------------------------------------------------

## Adds the relationship both ways: `relation` is what B is to A ("Father": B is A's father).
static func link(a: Wrestler, relation: String, b: Wrestler) -> void:
	_add(a, relation, b.wrestler_name)
	_add(b, INVERSE[relation][a.gender], a.wrestler_name)


## "Son" or "Daughter" - what `child` is to their parent.
static func child_relation(child: Wrestler) -> String:
	return "Daughter" if child.is_female() else "Son"


## "Brother" or "Sister" - what `sibling` is to their brother or sister.
static func sibling_relation(sibling: Wrestler) -> String:
	return "Sister" if sibling.is_female() else "Brother"


static func _add(w: Wrestler, relation: String, other_name: String) -> void:
	for entry in w.family:
		if entry["name"] == other_name:
			return
	w.family.append({"relation": relation, "name": other_name})


## Each relative: {"relation", "name", "person" (the Wrestler, or null), "where" (a sentence)}.
static func get_relatives(w: Wrestler) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for entry in w.family:
		var person: Wrestler = GameState.find_wrestler_anywhere(entry["name"])
		found.append({"relation": entry["relation"], "name": entry["name"], "person": person, "where": where_is(person)})
	return found


static func get_relative_names(w: Wrestler) -> Array[String]:
	var names: Array[String] = []
	for entry in w.family:
		names.append(entry["name"])
	return names


## Where a wrestler is right now, in words.
static func where_is(w: Wrestler) -> String:
	if w == null:
		return "Not in the game"
	if w.retired:
		return "Retired"
	if GameState.roster.has(w):
		return "On your roster"
	if GameState.trainees.has(w):
		return "In your academy"
	if GameState.free_agents.has(w):
		return "Free agent"
	if GameState.other_wrestlers.has(w):
		return "Working for %s" % w.employer
	return "Somewhere in the business"


static func has_relatives(w: Wrestler) -> bool:
	return not w.family.is_empty()


# --- Effects -----------------------------------------------------------------------------------

## A wrestler was released: their relatives take it personally.
static func on_relative_released(w: Wrestler) -> void:
	for entry in get_relatives(w):
		var person: Wrestler = entry["person"]
		if person == null:
			continue
		if GameState.roster.has(person):
			person.morale = maxi(person.morale - 8, 0)
			Contracts.change_opinion(person, -10)
			Inbox.post("Talent", "%s is upset" % person.wrestler_name,
				"%s took it badly that you released their %s, %s. Expect it to stay with them for a while." % [person.wrestler_name, String(entry["relation"]).to_lower(), w.wrestler_name],
				"wrestler:%s" % person.wrestler_name)
		else:
			Contracts.change_opinion(person, -20)


## A wrestler was signed: relatives on the roster are delighted, and elsewhere warm to you.
static func on_relative_signed(w: Wrestler) -> void:
	for entry in get_relatives(w):
		var person: Wrestler = entry["person"]
		if person == null:
			continue
		if GameState.roster.has(person):
			person.morale = mini(person.morale + 8, 100)
			Contracts.change_opinion(person, 6)
		else:
			Contracts.change_opinion(person, 8)


## Pairs of relatives who are both on the roster and not yet in a tag team: [[A, B], ...].
static func get_roster_pairs() -> Array:
	var pairs: Array = []
	for w in GameState.roster:
		if Factions.get_team_of(w.wrestler_name) != null:
			continue
		for entry in w.family:
			var other: Wrestler = GameState.get_wrestler_by_name(entry["name"])
			if other == null or Factions.get_team_of(other.wrestler_name) != null:
				continue
			var duplicate: bool = false
			for pair in pairs:
				if pair.has(w) and pair.has(other):
					duplicate = true
			if not duplicate:
				pairs.append([w, other])
	return pairs


# --- Making families -----------------------------------------------------------------------------

## Renames a wrestler to share a surname, keeping their first name if that leaves the name
## unique (otherwise a new first name). Returns true if it worked.
static func share_surname(w: Wrestler, surname: String) -> bool:
	var first: String = w.wrestler_name.split(" ")[0]
	var candidate: String = "%s %s" % [first, surname]
	var attempts: int = 0
	while attempts < 60:
		var taken: Wrestler = GameState.find_wrestler_anywhere(candidate)
		if taken == null or taken == w:
			w.wrestler_name = candidate
			w.nationality = NamePool.get_nationality_for_surname(surname)
			return true
		candidate = NamePool.get_full_name_with_surname(surname, w.gender)
		attempts += 1
	return false


## Sets up the families a new game starts with. Called by GameState.start_new_game after the
## roster and the free agents exist, and before the groups and titles use the names.
## `protected_names`: never picked (a mod's Importer gave these their identity - the family
## system shouldn't rename them, or tangle them into a generated relative neither the mod nor the
## player asked for).
static func create_starting_families(protected_names: Array[String] = []) -> void:
	var roster: Array[Wrestler] = GameState.roster
	if roster.size() < 4:
		return

	# Legends who retired, some of whom have a child on the roster.
	var legends: int = clampi(floori(roster.size() / 5.0), 3, 9)
	for i in range(legends):
		var legend: Wrestler = _make_legend()
		if legend == null:
			continue
		GameState.alumni.append(legend)
		if randf() < 0.6:
			var child: Wrestler = _pick_unlinked(roster, 0, 36, null, protected_names)
			if child != null and share_surname(child, NamePool.get_surname(legend.wrestler_name)):
				link(legend, child_relation(child), child)
				_apply_legacy(child)

	# Brothers on the roster (and they work well as a tag team).
	var brothers: int = clampi(floori(roster.size() / 14.0), 1, 3)
	for i in range(brothers):
		var older: Wrestler = _pick_unlinked(roster, 0, 99, null, protected_names)
		if older == null:
			continue
		var younger: Wrestler = _pick_unlinked(roster, older.age - 8, older.age + 8, older, protected_names)
		if younger != null and share_surname(younger, NamePool.get_surname(older.wrestler_name)):
			link(older, sibling_relation(younger), younger)
			younger.disposition = older.disposition

	# A free agent related to somebody you employ.
	var outside: int = clampi(floori(roster.size() / 12.0), 1, 3)
	for i in range(outside):
		var employee: Wrestler = _pick_unlinked(roster, 0, 99, null, protected_names)
		var relative: Wrestler = _pick_unlinked(GameState.free_agents, 0, 99)
		if employee != null and relative != null and share_surname(relative, NamePool.get_surname(employee.wrestler_name)):
			link(employee, [sibling_relation(relative), "Cousin"][randi() % 2], relative)


## A wrestler who retired long ago: old, once a name, a career record and a couple of
## title reigns. Not on the roster - an alumnus.
static func _make_legend() -> Wrestler:
	var w: Wrestler = WrestlerGenerator.generate_wrestler([], 50, 68)
	var attempts: int = 0
	while GameState.find_wrestler_anywhere(w.wrestler_name) != null and attempts < 60:
		w.wrestler_name = NamePool.get_random_full_name(w.gender)
		attempts += 1
	if GameState.find_wrestler_anywhere(w.wrestler_name) != null:
		return null
	for i in range(6):
		Aging.annual_change(w)      # they are old: the years have taken their toll
	w.retired = true
	w.retirement_reason = "Age"
	var years_ago: int = randi_range(2, 20)
	w.retired_on = "%s %d" % [GameState.MONTH_NAMES[randi() % 12], GameState.EPOCH_YEAR - years_ago]
	w.retired_total_days = -years_ago * 360 + randi_range(0, 300)
	w.popularity = randi_range(45, 85)
	w.ever_yours = randf() < 0.5
	w.career_matches = randi_range(300, 2500)
	w.career_wins = int(round(w.career_matches * randf_range(0.50, 0.68)))
	w.career_losses = w.career_matches - w.career_wins
	w.career_dqs = randi_range(0, 12)
	for i in range(randi_range(0, 3)):
		var reign := TitleReign.new()
		reign.title_name = LEGEND_TITLES[randi() % LEGEND_TITLES.size()]
		reign.days_held = randi_range(30, 400)
		reign.defences = randi_range(0, 8)
		reign.start_date = "%s %d" % [GameState.MONTH_NAMES[randi() % 12], GameState.EPOCH_YEAR - randi_range(5, 25)]
		reign.end_date = reign.start_date
		w.title_reigns.append(reign)
	return w


## A second-generation wrestler starts a little more over than a newcomer.
static func _apply_legacy(w: Wrestler) -> void:
	w.popularity = mini(w.popularity + 6, 100)
	w.star_power = mini(w.star_power + 5, 100)
	w.potential_rating = minf(w.potential_rating + 4.0, 100.0)


## A random wrestler from `group` with no relatives yet, aged between the limits, or null.
static func _pick_unlinked(group: Array, min_age: int, max_age: int, exclude: Wrestler = null, protected_names: Array[String] = []) -> Wrestler:
	var options: Array[Wrestler] = []
	for w in group:
		if w != exclude and w.family.is_empty() and w.age >= min_age and w.age <= max_age and not protected_names.has(w.wrestler_name):
			options.append(w)
	return options[randi() % options.size()] if not options.is_empty() else null


## For a wrestler just made as fresh talent (not in the game yet): sometimes make them the
## child or brother of someone already in it. They take that person's surname.
static func maybe_make_relative(w: Wrestler) -> void:
	var roll: float = randf()
	if roll < 0.10:
		# The child of an alumnus, or of somebody still in the business who is old enough.
		var parents: Array[Wrestler] = []
		for group in [GameState.alumni, GameState.roster, GameState.other_wrestlers, GameState.free_agents]:
			for p in group:
				if p.age >= w.age + 18 and p.family.size() < MAX_RELATIVES:
					parents.append(p)
		if parents.is_empty():
			return
		var parent: Wrestler = parents[randi() % parents.size()]
		if share_surname(w, NamePool.get_surname(parent.wrestler_name)):
			link(parent, child_relation(w), w)
			_apply_legacy(w)
	elif roll < 0.18:
		var siblings: Array[Wrestler] = []
		for group in [GameState.roster, GameState.other_wrestlers, GameState.free_agents]:
			for s in group:
				if absi(s.age - w.age) <= 10 and s.family.size() < MAX_RELATIVES:
					siblings.append(s)
		if siblings.is_empty():
			return
		var sibling: Wrestler = siblings[randi() % siblings.size()]
		if share_surname(w, NamePool.get_surname(sibling.wrestler_name)):
			link(sibling, sibling_relation(w), w)
