extends RefCounted
class_name Relationships

## Who likes and dislikes whom - pure logic, no UI. Wrestlers (and some of the staff who work
## with them) have BONDS with each other, kept in `Wrestler.relationships` as
## {"Name": {"v": -100..100, "why": String, "day": int, "med": int}}. For two wrestlers the
## bond is stored on both sides. Any non-zero bond is kept, but each wrestler holds at most
## MAX_PER_WRESTLER: when there are more, the weakest are forgotten.
##
## - Bond levels: +60 close friends, +25 friends, -25 dislike each other, -60 (ENEMY) bitter
##   enemies - who REFUSE to work together.
## - REFUSING: enemies can't be booked into a match together (as opponents or partners), can't
##   be in the same tag team, trio or stable, and can't be given a storyline together
##   (MatchTypes.validate, Factions and Storylines call get_refusal). If a bond falls to the
##   refusal level while matches are booked, those matches are cancelled.
## - DISLIKE (-25 to -60): they will work together, but the match is stiffer: quality falls up to
##   6 points and injury risk rises up to 25% (get_tension / get_injury_multiplier). FRIENDS
##   on the same side make each other better (get_side_bonus, up to +3) and opponents who are
##   friends look after each other (injury risk down a little).
## - HOW BONDS CHANGE: a good match together (3.5 stars) builds respect (+2 to +3), a poor one
##   sours it; blaming an opponent for an injury (-10); a star made to lose cleanly to a lesser
##   name resents the winner (-8); teammates and stablemates grow closer every week; a
##   Betrayal turn makes bitter enemies (-80); once a month there may be a backstage argument
##   or a moment of bonding. Left alone, bad feeling fades: each week there is a chance it
##   improves a point (better with a good Talent Relations department) - and you can SIT THEM
##   DOWN (mediate) to try to end it.
## - FRIENDS AND STAFF: releasing someone upsets their friends on the roster; signing them cheers
##   them up; a staff member (a Manager, Road Agent...) a wrestler is fond of makes them a little
##   happier each week, and losing them hurts.
## Called from MatchEngine, MatchTypes, Factions, Storylines, Contracts, FreeAgency, GameState.

const FRIEND: int = 25
const CLOSE: int = 60
const DISLIKE: int = -25
const ENEMY: int = -60
const MAX_PER_WRESTLER: int = 6
const MEDIATE_COOLDOWN_DAYS: int = 30
const STAFF_BOND_ROLES: Array[String] = ["Manager", "Road Agent", "Head Trainer", "Referee", "Announcer", "Talent Relations"]


# --- Reading ----------------------------------------------------------------------------------

static func get_bond(a: Wrestler, other_name: String) -> int:
	if a == null or not a.relationships.has(other_name):
		return 0
	return int(a.relationships[other_name]["v"])


static func get_bond_between(name_a: String, name_b: String) -> int:
	var a: Wrestler = GameState.find_wrestler_anywhere(name_a)
	return get_bond(a, name_b) if a != null else 0


static func get_why(a: Wrestler, other_name: String) -> String:
	if a == null or not a.relationships.has(other_name):
		return ""
	return String(a.relationships[other_name].get("why", ""))


## A short phrase for a bond: "Close friends", "Friends", "Neutral", "Dislike each other",
## "Bitter enemies".
static func get_word(value: int) -> String:
	if value >= CLOSE:
		return "Close friends"
	if value >= FRIEND:
		return "Friends"
	if value <= ENEMY:
		return "Bitter enemies"
	if value <= DISLIKE:
		return "Dislike each other"
	return "Neutral"


static func get_tier_color(value: int) -> Color:
	if value >= CLOSE:
		return UITheme.GREEN
	if value >= FRIEND:
		return UITheme.LIME
	if value <= ENEMY:
		return UITheme.RED
	if value <= DISLIKE:
		return UITheme.ORANGE
	return UITheme.TEXT_DIM


## The wrestlers' bonds sorted by strength (strongest first): [{"name", "v", "why"}], optionally
## only the ones at least `min_strength` either way.
static func get_bonds(w: Wrestler, min_strength: int = 0) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for other_name in w.relationships:
		var entry: Dictionary = w.relationships[other_name]
		if absi(int(entry["v"])) >= min_strength:
			list.append({"name": other_name, "v": int(entry["v"]), "why": String(entry.get("why", ""))})
	list.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return absi(int(x["v"])) > absi(int(y["v"])))
	return list


## Every notable pair among the people on your roster: [{"a": Wrestler, "b": Wrestler, "v", "why"}],
## the strongest first. `min_strength` filters (friends/enemies are 25).
static func get_roster_pairs(min_strength: int = FRIEND) -> Array[Dictionary]:
	var pairs: Array[Dictionary] = []
	for w in GameState.roster:
		for other_name in w.relationships:
			if other_name <= w.wrestler_name:
				continue
			var other: Wrestler = GameState.get_wrestler_by_name(other_name)
			if other == null:
				continue
			var value: int = int(w.relationships[other_name]["v"])
			if absi(value) >= min_strength:
				pairs.append({"a": w, "b": other, "v": value, "why": String(w.relationships[other_name].get("why", ""))})
	pairs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return absi(int(x["v"])) > absi(int(y["v"])))
	return pairs


## The friends of a wrestler that are on the market as free agents (bond of at least 40).
static func get_free_agent_friends(w: Wrestler) -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for entry in get_bonds(w, 40):
		if int(entry["v"]) >= 40:
			var other: Wrestler = GameState.find_wrestler_anywhere(entry["name"])
			if other != null and GameState.free_agents.has(other):
				found.append(other)
	return found


# --- Changing ------------------------------------------------------------------------------------

## Sets a bond to an exact value on both sides (two wrestlers). Zero forgets it. Use change() for
## events.
static func set_bond(a: Wrestler, b: Wrestler, value: int, why: String = "") -> void:
	_store(a, b.wrestler_name, value, why)
	_store(b, a.wrestler_name, value, why)


static func _store(w: Wrestler, other_name: String, value: int, why: String) -> void:
	value = clampi(value, -100, 100)
	if value == 0:
		w.relationships.erase(other_name)
		return
	var entry: Dictionary = w.relationships.get(other_name, {"v": 0, "why": "", "day": 0, "med": -999})
	entry["v"] = value
	if why != "":
		entry["why"] = why
	entry["day"] = GameState.get_total_days_elapsed()
	w.relationships[other_name] = entry
	# Keep only the strongest few.
	while w.relationships.size() > MAX_PER_WRESTLER:
		var weakest: String = ""
		var weakest_value: int = 1000
		for key in w.relationships:
			if key != other_name and absi(int(w.relationships[key]["v"])) < weakest_value:
				weakest_value = absi(int(w.relationships[key]["v"]))
				weakest = key
		if weakest == "":
			break
		w.relationships.erase(weakest)
		# The bond is gone on both sides (staff bonds only ever exist on the wrestler's).
		var other: Wrestler = GameState.find_wrestler_anywhere(weakest)
		if other != null:
			other.relationships.erase(w.wrestler_name)


## Moves a bond by `delta` (both sides), noting the reason, and reacts if it crosses into or out
## of "refuse to work together".
static func change(a: Wrestler, b: Wrestler, delta: int, why: String = "") -> void:
	var before: int = get_bond(a, b.wrestler_name)
	var after: int = clampi(before + delta, -100, 100)
	set_bond(a, b, after, why)
	if before > ENEMY and after <= ENEMY:
		_became_enemies(a, b)
	elif before > DISLIKE and after <= DISLIKE and GameState.roster.has(a) and GameState.roster.has(b):
		Inbox.post("Roster", "%s and %s have fallen out" % [a.wrestler_name, b.wrestler_name],
			"%s and %s can't stand each other%s. They'll still work together, but expect stiff matches." % [a.wrestler_name, b.wrestler_name, (" (" + why + ")") if why != "" else ""],
			"res://ui/screens/locker_room_screen.tscn", "fallout:%s|%s:%d" % [a.wrestler_name, b.wrestler_name, int(GameState.get_total_days_elapsed() / 60.0)])
	elif before <= ENEMY and after > ENEMY and GameState.roster.has(a) and GameState.roster.has(b):
		Inbox.post("Roster", "%s and %s have buried the hatchet" % [a.wrestler_name, b.wrestler_name],
			"%s and %s are willing to work together again." % [a.wrestler_name, b.wrestler_name],
			"res://ui/screens/locker_room_screen.tscn", "peace:%s|%s:%d" % [a.wrestler_name, b.wrestler_name, int(GameState.get_total_days_elapsed() / 60.0)])


## Bitter enemies: they refuse to work together, so their booked matches together fall through
## and any group they share suffers.
static func _became_enemies(a: Wrestler, b: Wrestler) -> void:
	if not (GameState.roster.has(a) and GameState.roster.has(b)):
		return
	var cancelled: int = 0
	# (Two people working a feud together are professionals about it: the angle goes on.)
	var working_an_angle: bool = Rivalries._find_storyline(a.wrestler_name, b.wrestler_name) != null
	for show in GameState.events:
		if show.is_completed or show.is_cancelled or working_an_angle:
			continue
		for match_data in show.matches:
			if match_data["result"] == "":
				var names: Array[String] = MatchTypes.get_participants(match_data)
				if names.has(a.wrestler_name) and names.has(b.wrestler_name):
					match_data["result"] = "Match cancelled - %s and %s refused to work together." % [a.wrestler_name, b.wrestler_name]
					cancelled += 1
	var shared: Faction = null
	for faction in GameState.factions:
		if faction.members.has(a.wrestler_name) and faction.members.has(b.wrestler_name):
			faction.chemistry = maxi(faction.chemistry - 12, 0)
			shared = faction
	var body: String = "%s and %s have had a serious falling out and refuse to work together." % [a.wrestler_name, b.wrestler_name]
	if cancelled > 0:
		body += " %s booked for them together %s been cancelled." % [UITheme.plural(cancelled, "match"), "has" if cancelled == 1 else "have"]
	if shared != null:
		body += " They are both in %s, whose chemistry has taken a hit." % shared.faction_name
	body += " Give it time, or sit them down on the Locker Room screen."
	Inbox.post("Roster", "%s and %s refuse to work together" % [a.wrestler_name, b.wrestler_name], body,
		"res://ui/screens/locker_room_screen.tscn", "enemies:%s|%s:%d" % [a.wrestler_name, b.wrestler_name, int(GameState.get_total_days_elapsed() / 60.0)])


# --- Refusing and effects in the ring ---------------------------------------------------------------

## "" if these people would all work together, or "A refuses to work with B." for the first
## pair of enemies - unless they are working a feud, Betrayal or title chase storyline together
## (you put them in it on purpose, and professionals work the angle). (Phase 86: likewise a Mentor's Shadow or a Co-Exist - their Turn
## makes the two bitter enemies right before the payoff match between them.)
static func get_refusal(names: Array) -> String:
	for i in range(names.size()):
		var a: Wrestler = GameState.get_wrestler_by_name(names[i])
		if a == null:
			continue
		for j in range(i + 1, names.size()):
			if get_bond(a, names[j]) <= ENEMY and Rivalries._find_storyline(names[i], names[j]) == null and not _in_teamed_story(names[i], names[j]):
				return "%s refuses to work with %s." % [names[i], names[j]]
	return ""


## (Phase 86) Are these two the pair in a running Mentor's Shadow or Can They Co-Exist? storyline?
static func _in_teamed_story(name_a: String, name_b: String) -> bool:
	for story in Storylines.get_active():
		if (story.kind == Storylines.MENTOR or story.kind == Storylines.COEXIST) and story.participants.has(name_a) and story.participants.has(name_b):
			return true
	return false


## Plain-English notes for the match builder about how the chosen wrestlers feel about each other
## (sides are arrays of names): who refuses, who will make it stiff, who will work well together.
static func describe_match(sides: Array) -> Array[String]:
	var notes: Array[String] = []
	var everyone: Array = []
	for side in sides:
		everyone.append_array(side)
	var refusal: String = get_refusal(everyone)
	if refusal != "":
		notes.append("%s You can't book this." % refusal)
	for i in range(sides.size()):
		for j in range(sides.size()):
			for name_a in sides[i]:
				var a: Wrestler = GameState.get_wrestler_by_name(name_a)
				if a == null:
					continue
				for name_b in sides[j]:
					if name_a >= name_b:
						continue
					var value: int = get_bond(a, name_b)
					if i != j and value <= DISLIKE and value > ENEMY:
						notes.append("%s and %s don't get on: expect a stiffer, riskier match." % [name_a, name_b])
					elif i == j and value >= FRIEND:
						notes.append("%s and %s are friends and work well as partners." % [name_a, name_b])
					elif i == j and value <= DISLIKE and value > ENEMY:
						notes.append("%s and %s can't stand each other: they'll be a poor team." % [name_a, name_b])
	return notes


## A side's bonus (or penalty) from how its members feel about each other: friends up to +3,
## enemies (who somehow ended up on the same side) down to -8.
static func get_side_bonus(names: Array) -> float:
	if names.size() < 2:
		return 0.0
	var total: float = 0.0
	var pairs: int = 0
	for i in range(names.size()):
		var a: Wrestler = GameState.get_wrestler_by_name(names[i])
		if a == null:
			continue
		for j in range(i + 1, names.size()):
			var value: int = get_bond(a, names[j])
			total += value / 100.0 * (3.0 if value > 0 else 8.0)
			pairs += 1
	return clampf(total / pairs, -8.0, 3.0) if pairs > 0 else 0.0


## Points off a match's quality (0 or negative) when opponents dislike each other.
static func get_tension(side_name_lists: Array) -> float:
	var worst: float = 0.0
	for i in range(side_name_lists.size()):
		for j in range(i + 1, side_name_lists.size()):
			for name_a in side_name_lists[i]:
				var a: Wrestler = GameState.get_wrestler_by_name(name_a)
				if a == null:
					continue
				for name_b in side_name_lists[j]:
					var value: int = get_bond(a, name_b)
					if value <= DISLIKE:
						worst = minf(worst, value / 100.0 * 6.0)
	return worst


## x1.0 to x1.25 injury risk when opponents dislike each other; x0.9 if they are friends.
static func get_injury_multiplier(side_name_lists: Array) -> float:
	var multiplier: float = 1.0
	for i in range(side_name_lists.size()):
		for j in range(i + 1, side_name_lists.size()):
			for name_a in side_name_lists[i]:
				var a: Wrestler = GameState.get_wrestler_by_name(name_a)
				if a == null:
					continue
				for name_b in side_name_lists[j]:
					var value: int = get_bond(a, name_b)
					if value <= DISLIKE:
						multiplier = maxf(multiplier, 1.0 + minf(absf(value) / 100.0, 1.0) * 0.25)
					elif value >= FRIEND and multiplier <= 1.0:
						multiplier = 0.9
	return multiplier


## Called after every match (MatchEngine.book): the wrestlers' feelings move. `is_draw`: a Time-Limit Draw - nobody lost, so nobody resents the result.
static func on_match(sides: Array, winner_side: int, rating: float, injured_names: Array[String], is_draw: bool = false) -> void:
	# Partners and opponents: a good match brings respect, a poor one sours it. (Crowded
	# matches like a battle royal are too big for anyone to get to know each other.)
	var total: int = 0
	for side in sides:
		total += side.size()
	if total > 6:
		return
	for i in range(sides.size()):
		for j in range(i, sides.size()):
			for a in sides[i]:
				for b in sides[j]:
					if a == b or (i == j and a.wrestler_name > b.wrestler_name):
						continue
					if i == j:
						if rating >= 3.5:
							change(a, b, 1, "worked well together")
					elif rating >= 3.5:
						change(a, b, 3 if get_bond(a, b.wrestler_name) <= DISLIKE else 2, "put on a great match together")
					elif rating < 2.0:
						change(a, b, -1, "a poor match together")
	# Somebody got hurt: their opponents may be blamed.
	for i in range(sides.size()):
		for hurt in sides[i]:
			if not injured_names.has(hurt.wrestler_name):
				continue
			for j in range(sides.size()):
				if j == i:
					continue
				for other in sides[j]:
					if get_bond(hurt, other.wrestler_name) < FRIEND and randf() < 0.3:
						change(hurt, other, -10, "blames %s for the injury" % other.wrestler_name)
	# A star made to lose cleanly to a lesser name resents it. (Nobody lost a draw.)
	if sides.size() == 2 and not is_draw:
		for loser in sides[1 - winner_side]:
			for winner in sides[winner_side]:
				if MatchEngine._get_standing(loser) - MatchEngine._get_standing(winner) > 15.0 and get_bond(loser, winner.wrestler_name) < FRIEND:
					change(loser, winner, -8, "resents losing to %s" % winner.wrestler_name)
	# (Phase 109) Lobbying agendas count their targets' results (Politics).
	Politics.on_match(sides, winner_side, is_draw)


## A Betrayal storyline's Turn: the two are bitter enemies from now on.
static func on_betrayal(betrayer: Wrestler, victim: Wrestler) -> void:
	set_bond(betrayer, victim, -80, "betrayal")
	if GameState.roster.has(betrayer) and GameState.roster.has(victim):
		_became_enemies(betrayer, victim)


# --- Time passing ---------------------------------------------------------------------------------------

## Every Monday: closeness within a group, the slow healing of bad feeling, and how the
## staff a wrestler is fond of (or hates) affect their mood.
static func weekly_update() -> void:
	var healing: float = 0.35 + 0.4 * minf(Staff.get_strength("Talent Relations"), 1.0)
	for w in GameState.roster:
		for other_name in w.relationships.keys():
			var entry: Dictionary = w.relationships[other_name]
			var value: int = int(entry["v"])
			var other: Wrestler = GameState.get_wrestler_by_name(other_name)
			if other != null:
				if other_name <= w.wrestler_name:
					continue       # (each pair is handled once, from one side)
				var together: bool = _share_group(w, other)
				var new_value: int = value
				if together and value < TEAMMATE_CAP:
					new_value = value + 1                           # closer every week
				elif value < 0 and randf() < healing:
					new_value = value + 1                           # time heals
				elif value > 0 and not together and randf() < 0.1:
					new_value = value - 1                           # drift apart
				if new_value != value:
					set_bond(w, other, new_value)
			else:
				# A staff member (or someone who has gone): staff bonds are one-sided.
				if not _is_staff(other_name):
					w.relationships.erase(other_name)
				elif value < 0 and randf() < healing * 0.5:
					_store(w, other_name, value + 1, "")
		_staff_mood(w)


## Teammates grow closer every week, up to this (close friends).
const TEAMMATE_CAP: int = 60


static func _share_group(a: Wrestler, b: Wrestler) -> bool:
	for faction in GameState.factions:
		if faction.members.has(a.wrestler_name) and faction.members.has(b.wrestler_name):
			return true
	return false


static func _is_staff(name_text: String) -> bool:
	for member in Staff.get_staff():
		if member.staff_name == name_text:
			return true
	return false


## Fond of somebody on the payroll: a little happier; a staff member they can't stand: a little
## less.
static func _staff_mood(w: Wrestler) -> void:
	var mood: int = 0
	for other_name in w.relationships:
		if _is_staff(other_name):
			var value: int = int(w.relationships[other_name]["v"])
			if value >= FRIEND:
				mood += 1
			elif value <= DISLIKE:
				mood -= 1
	if mood != 0:
		w.morale = clampi(w.morale + clampi(mood, -2, 2), 0, 100)


## Every 1st of the month: a backstage argument or a moment of bonding, now and then.
static func monthly_update() -> void:
	if GameState.roster.size() < 2:
		return
	# Arguments happen between people who are tense: low morale, aggressive, opposite sides.
	for i in range(2):
		var a: Wrestler = GameState.roster[randi() % GameState.roster.size()]
		var b: Wrestler = GameState.roster[randi() % GameState.roster.size()]
		if a == b or get_bond(a, b.wrestler_name) >= FRIEND:
			continue
		var tension: float = 0.06 + (60 - a.morale) * 0.002 + (60 - b.morale) * 0.002 + (a.aggression + b.aggression - 100) * 0.0008
		if a.disposition != b.disposition and a.disposition != "Tweener" and b.disposition != "Tweener":
			tension += 0.03
		# (Phase 109) Clashing personalities argue more (Politics.get_argument_modifier).
		tension += Politics.get_argument_modifier(a, b)
		if randf() < clampf(tension, 0.02, 0.35):
			change(a, b, -randi_range(10, 25), "a backstage argument")
	# Bonding: teammates and stablemates share a moment.
	for faction in GameState.factions:
		if faction.members.size() >= 2 and randf() < 0.25:
			var first: Wrestler = GameState.get_wrestler_by_name(faction.members[randi() % faction.members.size()])
			var second: Wrestler = GameState.get_wrestler_by_name(faction.members[randi() % faction.members.size()])
			if first != null and second != null and first != second:
				change(first, second, randi_range(4, 10), "close on the road")
	# (Phase 64) Countrymen far from home find each other now and then.
	var a_home: Wrestler = GameState.roster[randi() % GameState.roster.size()]
	var b_home: Wrestler = GameState.roster[randi() % GameState.roster.size()]
	if a_home != b_home and Languages.are_countrymen_abroad(a_home, b_home) and get_bond(a_home, b_home.wrestler_name) < FRIEND and randf() < 0.35:
		change(a_home, b_home, randi_range(4, 8), "a taste of home")
	# Forget people who have gone.
	for w in GameState.roster:
		for other_name in w.relationships.keys():
			if GameState.find_wrestler_anywhere(other_name) == null and not _is_staff(other_name):
				w.relationships.erase(other_name)
	# (Phase 109) Backstage politics: agendas, cliques, groups splitting.
	Politics.monthly_update()


# --- Mediating ---------------------------------------------------------------------------------------------

## The chance (0-1) that sitting two enemies down works.
static func get_mediate_chance(a: Wrestler, b: Wrestler) -> float:
	var chance: float = 0.4 + 0.3 * minf(Staff.get_strength("Talent Relations"), 1.0)
	if _share_group(a, b):
		chance += 0.15
	chance -= (absf(float(get_bond(a, b.wrestler_name))) - 25.0) / 200.0
	return clampf(chance, 0.1, 0.85)


## "" if you can sit them down, or the reason you can't.
static func check_can_mediate(a: Wrestler, b: Wrestler) -> String:
	if not (GameState.roster.has(a) and GameState.roster.has(b)):
		return "They both need to be on your roster."
	if get_bond(a, b.wrestler_name) > DISLIKE:
		return "They don't have a problem with each other."
	var entry: Dictionary = a.relationships[b.wrestler_name]
	var days_left: int = MEDIATE_COOLDOWN_DAYS - (GameState.get_total_days_elapsed() - int(entry.get("med", -999)))
	if days_left > 0:
		return "You talked to them recently: give it %s." % UITheme.plural(days_left, "more day")
	return ""


## Sits two people who don't get on down together. It may work (+20, morale up) or make things
## worse (-4, morale down). Returns {"ok": bool, "text": String}.
static func mediate(a: Wrestler, b: Wrestler) -> Dictionary:
	var error: String = check_can_mediate(a, b)
	if error != "":
		return {"ok": false, "text": error}
	for pair in [[a, b], [b, a]]:
		pair[0].relationships[pair[1].wrestler_name]["med"] = GameState.get_total_days_elapsed()
	if randf() < get_mediate_chance(a, b):
		change(a, b, 20, "made up after a sit-down")
		a.morale = mini(a.morale + 2, 100)
		b.morale = mini(b.morale + 2, 100)
		return {"ok": true, "text": "It worked. %s and %s have talked it out and things are better between them." % [a.wrestler_name, b.wrestler_name]}
	change(a, b, -4, "a sit-down that went badly")
	a.morale = maxi(a.morale - 2, 0)
	b.morale = maxi(b.morale - 2, 0)
	return {"ok": false, "text": "It didn't go well. %s and %s left the room angrier than they went in." % [a.wrestler_name, b.wrestler_name]}


# --- People coming and going ----------------------------------------------------------------------------

## A wrestler was released: their friends on the roster take it hard, their enemies don't.
## (`influence_scale`: how big a deal the release is.)
static func on_released(w: Wrestler) -> void:
	for entry in get_bonds(w, FRIEND):
		if int(entry["v"]) < FRIEND:
			continue
		var other: Wrestler = GameState.get_wrestler_by_name(entry["name"])
		if other == null or not GameState.roster.has(other):
			continue
		other.morale = maxi(other.morale - 3 - int(int(entry["v"]) / 15.0), 0)
		Contracts.change_opinion(other, -int(int(entry["v"]) / 8.0))
	for entry in get_bonds(w, 1):
		if int(entry["v"]) <= ENEMY:
			var enemy: Wrestler = GameState.get_wrestler_by_name(entry["name"])
			if enemy != null and GameState.roster.has(enemy):
				enemy.morale = mini(enemy.morale + 3, 100)
	# (Phase 109) A whole circle of friends takes it harder (Politics).
	Politics.on_released(w)


## A wrestler was signed: their friends on the roster are pleased.
static func on_signed(w: Wrestler) -> void:
	for entry in get_bonds(w, FRIEND):
		if int(entry["v"]) < FRIEND:
			continue
		var other: Wrestler = GameState.get_wrestler_by_name(entry["name"])
		if other != null and GameState.roster.has(other) and other != w:
			other.morale = mini(other.morale + 4, 100)
			Contracts.change_opinion(other, 4)


## A member of staff was let go: the wrestlers who were fond of them are upset.
static func on_staff_released(member: StaffMember) -> void:
	for w in GameState.roster:
		var value: int = get_bond(w, member.staff_name)
		if value >= FRIEND:
			w.morale = maxi(w.morale - 6, 0)
			Contracts.change_opinion(w, -8)
			w.relationships.erase(member.staff_name)
		elif value != 0:
			w.relationships.erase(member.staff_name)


## How much a wrestler's bond with their assigned manager changes the manager's draw bonus
## (x0.7 for enemies to x1.3 for close friends).
static func get_manager_factor(w: Wrestler) -> float:
	# (Phase 93) Their own manager, or their group's.
	var manager_name: String = Staff.get_manager_name_for(w)
	if manager_name == "":
		return 1.0
	return 1.0 + get_bond(w, manager_name) / 200.0 * 0.6


# --- A new game's relationships ----------------------------------------------------------------------------

## The likes and dislikes a new game starts with: family, teammates, friends, a few grudges, a
## couple of free agents the roster is fond of, and staff the wrestlers get on with. Called
## after the roster, families and groups exist.
static func create_starting() -> void:
	var roster: Array[Wrestler] = GameState.roster
	if roster.size() < 4:
		return

	# Family is usually close - and sometimes estranged.
	for group in [roster, GameState.free_agents, GameState.alumni]:
		for w in group:
			for entry in w.family:
				var other: Wrestler = GameState.find_wrestler_anywhere(entry["name"])
				if other == null or get_bond(w, other.wrestler_name) != 0:
					continue
				var roll: float = randf()
				if roll < 0.75:
					set_bond(w, other, randi_range(35, 70), "family")
				elif roll < 0.9 and not other.retired and not w.retired:
					set_bond(w, other, -randi_range(30, 55), "a family feud")

	# Teammates and stablemates have worked together.
	for faction in GameState.factions:
		var low: int = 30 if faction.kind != "Stable" else 20
		for i in range(faction.members.size()):
			for j in range(i + 1, faction.members.size()):
				var a: Wrestler = GameState.get_wrestler_by_name(faction.members[i])
				var b: Wrestler = GameState.get_wrestler_by_name(faction.members[j])
				if a != null and b != null and get_bond(a, b.wrestler_name) == 0:
					set_bond(a, b, randi_range(low, low + 30), "teammates")

	# Friends: people of a similar age on the same side tend to get on.
	var friend_pairs: int = int(roster.size() * 0.6)
	var attempts: int = 0
	while friend_pairs > 0 and attempts < 400:
		attempts += 1
		var a: Wrestler = roster[randi() % roster.size()]
		var b: Wrestler = roster[randi() % roster.size()]
		if a == b or get_bond(a, b.wrestler_name) != 0 or a.relationships.size() >= 3 or b.relationships.size() >= 3:
			continue
		if a.disposition != b.disposition and randf() < 0.7:
			continue
		if absi(a.age - b.age) > 10 and randf() < 0.7:
			continue
		# (Phase 64) It's hard to become friends with someone you can't talk to; countrymen far from home stick together.
		if not Languages.share_language(a, b) and randf() < 0.6:
			continue
		if Languages.are_countrymen_abroad(a, b):
			set_bond(a, b, randi_range(35, 70), "a taste of home")
			friend_pairs -= 1
			continue
		set_bond(a, b, randi_range(25, 65), ["came up together", "shared a locker room for years", "old friends", "travel buddies"][randi() % 4])
		friend_pairs -= 1

	# Grudges: a few pairs don't get on, mostly opposites, and one or two refuse to work together.
	var grudges: int = maxi(int(roster.size() / 5.0), 3)
	var refusers: int = int(roster.size() / 20.0)
	attempts = 0
	while grudges > 0 and attempts < 400:
		attempts += 1
		var a: Wrestler = roster[randi() % roster.size()]
		var b: Wrestler = roster[randi() % roster.size()]
		if a == b or get_bond(a, b.wrestler_name) != 0 or _share_group(a, b):
			continue
		if a.disposition == b.disposition and randf() < 0.6:
			continue
		var strength: int = -randi_range(60, 85) if refusers > 0 else -randi_range(25, 55)
		if refusers > 0:
			refusers -= 1
		set_bond(a, b, strength, ["an old feud", "a locker-room argument", "a stolen spot", "a disagreement over money", "personality clash"][randi() % 5])
		grudges -= 1

	# A few free agents the roster is fond of (someone might ask you to sign them).
	var mates: int = maxi(int(roster.size() / 10.0), 1)
	attempts = 0
	while mates > 0 and attempts < 60 and not GameState.free_agents.is_empty():
		attempts += 1
		var a: Wrestler = roster[randi() % roster.size()]
		var f: Wrestler = GameState.free_agents[randi() % GameState.free_agents.size()]
		if get_bond(a, f.wrestler_name) == 0:
			set_bond(a, f, randi_range(40, 70), "old friends")
			mates -= 1

	# Staff: some of the crew are close to some of the wrestlers (and a few clash).
	var eligible: Array[StaffMember] = []
	var close_bonds: int = 0
	for member in Staff.get_staff():
		if STAFF_BOND_ROLES.has(member.role):
			eligible.append(member)
	for member in eligible:
		if randf() < 0.6:
			var friend: Wrestler = roster[randi() % roster.size()]
			_store(friend, member.staff_name, randi_range(30, 65), "trusts them")
			close_bonds += 1
		if randf() < 0.15:
			var foe: Wrestler = roster[randi() % roster.size()]
			if get_bond(foe, member.staff_name) == 0:
				_store(foe, member.staff_name, -randi_range(30, 55), "clashes with them")
	# Somebody on the crew always has a favourite.
	if close_bonds == 0 and not eligible.is_empty():
		_store(roster[randi() % roster.size()], eligible[0].staff_name, randi_range(30, 65), "trusts them")
