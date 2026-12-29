extends RefCounted
class_name Politics

## (Phase 109) BACKSTAGE POLITICS - pure logic, no UI. Builds on Relationships' bonds and Contracts.get_influence:
##
## - AGENDAS (Wrestler.agenda): now and then (AGENDA_CHANCE a month) a wrestler with POLITICS_MIN influence lobbies you - to PUSH a friend
##   (bond FRIEND+) who is getting nowhere, or to BURY someone they can't stand (bond DISLIKE or worse) who is doing well. It runs
##   AGENDA_DAYS; your booking answers it (on_match counts the target's wins and losses): a push wants AGENDA_WINS wins, a burial
##   AGENDA_WINS losses and no wins. Satisfied, the politician (and, for a push, the friend) is pleased; ignored, they resent you - and so
##   does their clique. Burying someone also tells the victim who was behind it. Ambitious wrestlers lobby more, Professionals less.
## - CLIQUES (get_cliques - worked out, not stored): an influential leader (CLIQUE_LEADER_MIN) and the roster friends who are also friends
##   with each other - at least CLIQUE_MIN_SIZE in all. A clique's morale pulls together each month (CLIQUE_PULL), releasing a member upsets
##   the rest (on_released), and its leader's agendas carry the clique's weight.
## - GROUP SPLITS (monthly): a tag team, trio or stable with two members who are bitter enemies may throw the less influential one out
##   (SPLIT_CHANCE) - or break up, if that leaves too few.
## - REAL HEAT (get_real_heat_factor): a storyline between people who genuinely dislike each other gains heat faster (Storylines).
## - FRIENDSHIP CHEMISTRY (get_chemistry_bonus): a group whose members are friends gels faster after a match together (Factions).

const POLITICS_MIN: int = 60
const AGENDA_CHANCE: float = 0.2
const AGENDA_DAYS: int = 35
const AGENDA_WINS: int = 2
const PERSONALITY_POLITICS: Dictionary = {"Ambitious": 1.5, "Volatile": 1.2, "Loyal": 1.0, "Laid-back": 0.6, "Professional": 0.5}
const CLIQUE_LEADER_MIN: int = 55
const CLIQUE_MIN_SIZE: int = 3
const CLIQUE_PULL: float = 0.2
const CLIQUE_RELEASE_MORALE: int = 4
const SPLIT_CHANCE: float = 0.3


# --- Cliques --------------------------------------------------------------------------------------------------------

## The roster's cliques: [{"leader": Wrestler, "members": Array[Wrestler] (the leader first)}], biggest first. A wrestler belongs to the
## first (most influential leader's) clique that takes them.
static func get_cliques() -> Array[Dictionary]:
	var leaders: Array[Wrestler] = GameState.roster.filter(func(w: Wrestler) -> bool: return Contracts.get_influence(w) >= CLIQUE_LEADER_MIN)
	leaders.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return Contracts.get_influence(a) > Contracts.get_influence(b))
	var taken: Array[Wrestler] = []
	var cliques: Array[Dictionary] = []
	for leader in leaders:
		if taken.has(leader):
			continue
		var members: Array[Wrestler] = [leader]
		for entry in Relationships.get_bonds(leader, Relationships.FRIEND):
			if int(entry["v"]) < Relationships.FRIEND:
				continue
			var friend: Wrestler = GameState.get_wrestler_by_name(String(entry["name"]))
			if friend == null or not GameState.roster.has(friend) or taken.has(friend):
				continue
			# Everyone in a clique gets on with everyone else in it.
			var fits: bool = true
			for member in members:
				if member != leader and Relationships.get_bond(friend, member.wrestler_name) < Relationships.FRIEND:
					fits = false
					break
			if fits:
				members.append(friend)
		if members.size() >= CLIQUE_MIN_SIZE:
			taken.append_array(members)
			cliques.append({"leader": leader, "members": members})
	return cliques


## The clique a wrestler is in, or {}.
static func get_clique_of(w: Wrestler) -> Dictionary:
	for clique in get_cliques():
		if (clique["members"] as Array).has(w):
			return clique
	return {}


## Someone with a circle of friends has been released (from Relationships.on_released - they are off the roster by then, so their clique
## is the friends they leave behind, if there are enough of them to be one): the circle takes it personally, on top of the usual upset.
static func on_released(w: Wrestler) -> void:
	var circle: Array[Wrestler] = GameState.roster.filter(func(other: Wrestler) -> bool: return Relationships.get_bond(w, other.wrestler_name) >= Relationships.FRIEND)
	if circle.size() < CLIQUE_MIN_SIZE - 1:
		return
	for member in circle:
		member.morale = maxi(member.morale - CLIQUE_RELEASE_MORALE, 0)
		Contracts.change_opinion(member, -2)


# --- Agendas ---------------------------------------------------------------------------------------------------------

## Who is lobbying for what right now: [{"politician": Wrestler, "agenda": Dictionary}].
static func get_agendas() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for w in GameState.roster:
		if not w.agenda.is_empty():
			list.append({"politician": w, "agenda": w.agenda})
	return list


## "Wants Kai Storm pushed - 1 of 2 wins so far, 20 days left".
static func describe_agenda(agenda: Dictionary) -> String:
	var left: int = maxi(int(agenda["until_day"]) - GameState.get_total_days_elapsed(), 0)
	if String(agenda["kind"]) == "push":
		return "Wants %s pushed - %d of %d wins so far, %s left." % [agenda["target"], int(agenda["wins"]), AGENDA_WINS, UITheme.plural(left, "day")]
	return "Wants %s taken down a peg - %d of %d losses so far%s, %s left." % [agenda["target"], int(agenda["losses"]), AGENDA_WINS,
		(" (but %d %s won)" % [int(agenda["wins"]), "match" if int(agenda["wins"]) == 1 else "matches"]) if int(agenda["wins"]) > 0 else "", UITheme.plural(left, "day")]


## A match has been run (from Relationships.on_match): every agenda whose target worked it counts the result.
static func on_match(sides: Array, winner_side: int, is_draw: bool) -> void:
	if is_draw:
		return
	for entry in get_agendas():
		var agenda: Dictionary = entry["agenda"]
		for i in range(sides.size()):
			for w in sides[i]:
				if w.wrestler_name == String(agenda["target"]):
					if i == winner_side:
						agenda["wins"] = int(agenda["wins"]) + 1
					else:
						agenda["losses"] = int(agenda["losses"]) + 1


## A politician picks an agenda (or nothing): a friend going nowhere to push, or a disliked rival doing well to bury.
static func _pick_agenda(w: Wrestler) -> Dictionary:
	var options: Array[Dictionary] = []
	for entry in Relationships.get_bonds(w, Relationships.FRIEND):
		var other: Wrestler = GameState.get_wrestler_by_name(String(entry["name"]))
		if other == null or not GameState.roster.has(other) or other.is_injured:
			continue
		var value: int = int(entry["v"])
		if value >= Relationships.FRIEND and other.momentum <= 0 and Contracts.get_influence(other) < Contracts.get_influence(w) - 10:
			options.append({"kind": "push", "target": other.wrestler_name})
		elif value <= Relationships.DISLIKE and other.popularity >= 40:
			options.append({"kind": "bury", "target": other.wrestler_name})
	if options.is_empty():
		return {}
	var pick: Dictionary = options[randi() % options.size()]
	var today: int = GameState.get_total_days_elapsed()
	pick.merge({"since_day": today, "until_day": today + AGENDA_DAYS, "wins": 0, "losses": 0})
	return pick


## The agenda's month is up: did your booking give them what they wanted?
static func _settle(w: Wrestler) -> void:
	var agenda: Dictionary = w.agenda
	var target: Wrestler = GameState.get_wrestler_by_name(String(agenda["target"]))
	w.agenda = {}
	if target == null or not GameState.roster.has(target):
		return
	var clique: Dictionary = get_clique_of(w)
	var weight: int = 2 if not clique.is_empty() and clique["leader"] == w else 1
	var push: bool = String(agenda["kind"]) == "push"
	var satisfied: bool = int(agenda["wins"]) >= AGENDA_WINS if push else (int(agenda["losses"]) >= AGENDA_WINS and int(agenda["wins"]) == 0)
	if satisfied:
		w.morale = mini(w.morale + 6, 100)
		Contracts.change_opinion(w, 4)
		if push:
			target.morale = mini(target.morale + 4, 100)
			Inbox.post("Roster", "%s is grateful" % w.wrestler_name, "%s lobbied for %s to get a push, and you delivered. They won't forget it." % [w.wrestler_name, target.wrestler_name],
				"wrestler:%s" % w.wrestler_name, "", w.wrestler_name)
		else:
			target.morale = maxi(target.morale - 4, 0)
			Relationships.change(target, w, -10, "knows who had them buried")
			Inbox.post("Roster", "%s got their way" % w.wrestler_name, "%s wanted %s taken down a peg, and you obliged. %s has worked out who was behind it." % [w.wrestler_name, target.wrestler_name, target.wrestler_name],
				"wrestler:%s" % w.wrestler_name, "", w.wrestler_name)
		return
	w.morale = maxi(w.morale - 6 * weight, 0)
	Contracts.change_opinion(w, -4 * weight)
	if weight > 1:
		for member: Wrestler in clique["members"]:
			if member != w:
				member.morale = maxi(member.morale - 2, 0)
	Inbox.post("Roster", "%s feels ignored" % w.wrestler_name, "%s lobbied you %s, and you didn't listen.%s" % [w.wrestler_name,
		("to push %s" % target.wrestler_name) if push else ("to cut %s down to size" % target.wrestler_name),
		(" Their clique is unhappy too.") if weight > 1 else ""], "wrestler:%s" % w.wrestler_name, "", w.wrestler_name)


# --- Real heat and friendship ------------------------------------------------------------------------------------------

## How much faster a storyline's heat builds from its two leads' real feelings: +0.5 for bitter enemies, +0.25 if they dislike each other.
static func get_real_heat_factor(participants: Array) -> float:
	if participants.size() < 2:
		return 0.0
	var value: int = Relationships.get_bond_between(String(participants[0]), String(participants[1]))
	if value <= Relationships.ENEMY:
		return 0.5
	if value <= Relationships.DISLIKE:
		return 0.25
	return 0.0


## Extra chemistry a group gains from a match together when its members are friends: +1 if they average FRIEND, +2 at CLOSE.
static func get_chemistry_bonus(member_names: Array) -> int:
	if member_names.size() < 2:
		return 0
	var total: float = 0.0
	var pairs: int = 0
	for i in range(member_names.size()):
		for j in range(i + 1, member_names.size()):
			total += Relationships.get_bond_between(String(member_names[i]), String(member_names[j]))
			pairs += 1
	var average: float = total / maxf(pairs, 1.0)
	return 2 if average >= Relationships.CLOSE else (1 if average >= Relationships.FRIEND else 0)


## How likely two people are to argue, from their personalities (Personalities.get_pair_score - clashing ones argue more): an extra chance
## (may be negative) added to Relationships' monthly argument roll.
static func get_argument_modifier(a: Wrestler, b: Wrestler) -> float:
	var score: int = mini(Personalities.get_pair_score(a.personality, b.personality), Personalities.get_pair_score(b.personality, a.personality))
	return -score / 400.0


# --- The 1st of the month ------------------------------------------------------------------------------------------------

## Agendas settle or start, cliques pull together, and groups with bitter enemies in them may split. From Relationships.monthly_update.
static func monthly_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for w in GameState.roster:
		if not w.agenda.is_empty() and today >= int(w.agenda["until_day"]):
			_settle(w)
	for w in GameState.roster:
		if not w.agenda.is_empty() or Contracts.get_influence(w) < POLITICS_MIN:
			continue
		if randf() >= AGENDA_CHANCE * float(PERSONALITY_POLITICS.get(w.personality, 1.0)):
			continue
		var agenda: Dictionary = _pick_agenda(w)
		if agenda.is_empty():
			continue
		w.agenda = agenda
		var push: bool = String(agenda["kind"]) == "push"
		Inbox.post("Roster", ("%s is lobbying for %s" if push else "%s wants %s cut down to size") % [w.wrestler_name, agenda["target"]],
			("%s, one of the most influential people backstage, wants their friend %s to get a run: %d wins in the next %d days would keep them happy." if push
			else "%s, one of the most influential people backstage, can't stand %s and wants them losing: %d defeats (and no wins) in the next %d days would keep them happy - though %s may work out who is behind it.") % (
			[w.wrestler_name, agenda["target"], AGENDA_WINS, AGENDA_DAYS] if push else [w.wrestler_name, agenda["target"], AGENDA_WINS, AGENDA_DAYS, agenda["target"]]),
			"res://ui/screens/locker_room_screen.tscn", "agenda:%s:%d" % [w.wrestler_name, today], w.wrestler_name)
	# Cliques pull together.
	for clique in get_cliques():
		var members: Array = clique["members"]
		var average: float = 0.0
		for member: Wrestler in members:
			average += member.morale
		average /= members.size()
		for member: Wrestler in members:
			member.morale = clampi(int(round(member.morale + (average - member.morale) * CLIQUE_PULL)), 0, 100)
	# (Phase 110) Stable leadership challenges.
	Factions.check_leadership()
	# Groups with bitter enemies in them.
	for faction in GameState.factions.duplicate():
		var members: Array = faction.members
		var done: bool = false
		for i in range(members.size()):
			if done:
				break
			for j in range(i + 1, members.size()):
				if Relationships.get_bond_between(String(members[i]), String(members[j])) > Relationships.ENEMY or randf() >= SPLIT_CHANCE:
					continue
				var a: Wrestler = GameState.get_wrestler_by_name(String(members[i]))
				var b: Wrestler = GameState.get_wrestler_by_name(String(members[j]))
				if a == null or b == null:
					continue
				var out: Wrestler = a if Contracts.get_influence(a) < Contracts.get_influence(b) else b
				var other: Wrestler = b if out == a else a
				var group_name: String = faction.faction_name
				var survives: bool = Factions.remove_member(faction, out.wrestler_name, "was thrown out after falling out with %s" % other.wrestler_name)
				Inbox.post("Roster", ("%s has thrown out %s" % [group_name, out.wrestler_name]) if survives else ("%s has split up" % group_name),
					"%s and %s couldn't stand each other any longer. %s" % [out.wrestler_name, other.wrestler_name,
					("%s is out of %s." % [out.wrestler_name, group_name]) if survives else ("%s is no more." % group_name)],
					"res://ui/screens/tag_teams_screen.tscn", "split:%s:%d" % [group_name, today])
				done = true
				break
