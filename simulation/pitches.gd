extends RefCounted
class_name Pitches

## WRESTLERS' PITCHES - pure logic, no UI. Creative or ambitious wrestlers now and then bring you an idea of their own, as a request in the Inbox (they go through
## the same machinery as the other requests, see Requests: one open request per wrestler, they expire after 45 days and nobody asks again for two months):
##
## - pitch_feud:   "I should feud with X" (someone they clash with, or a natural rival of similar standing, opposite side): accepting starts a Feud.
## - pitch_push:   "Give me a push": accepting starts a Push storyline for them.
## - pitch_team:   "Let me team with my friend X": accepting forms a Tag Team.
## - pitch_stable: "Let me lead a stable with X and Y": accepting forms a Stable with them as leader.
##
## Who pitches: creative (vision, mic skills, charisma and leadership average PITCH_MIN_CREATIVITY or better) or driven (determination 65+ and some standing) wrestlers who are
## in a decent mood and not walked out; each eligible wrestler pitches with only PITCH_CHANCE in a week. Accepting pleases them (morale, opinion); turning it down stings a little.
## Nothing here is checked twice for you: `accept` re-validates the idea at the moment you approve it (a storyline slot may have filled since) and, if it can't go ahead,
## says why and leaves the pitch open.

## (Phase 96) BACKSTAGE GROUP IDEAS (weekly_update, from Factions.weekly_update):
## - pitch_team now needs a real bond (TEAM_BOND, 40+) or a mentor and pupil who get on (Mentorship); approving it gives the new team
##   TEAM_CHEMISTRY_BONUS chemistry and both partners TEAM_MORALE morale ("[Name] and I would like to form an official tag team.").
## - suggest_team: with fewer than one tag team per TEAMS_PER_WORKERS workers, the Head Booker (or a Road Agent) suggests the best 1-2
##   pairings (get_team_suggestions: shared or complementary styles, close ages, a bond, the same alignment) - at most once every
##   SUGGEST_EVERY_WEEKS weeks.
## - suggest_stable: a Writer pitches a 3-4 worker stable of top stars in no stable, all faces or all heels, with gimmicks of different
##   flavours (get_stable_concept) - at most once a month.
## Both are requests like the others (Approve / Turn it down); they come from staff, so turning one down stings nobody.
const KINDS: Array[String] = ["pitch_feud", "pitch_push", "pitch_team", "pitch_stable", "suggest_team", "suggest_stable"]
const STAFF_KINDS: Array[String] = ["suggest_team", "suggest_stable"]
const TEAM_BOND: int = 40
const TEAM_CHEMISTRY_BONUS: int = 5
const TEAM_MORALE: int = 4
const TEAMS_PER_WORKERS: int = 8
const SUGGEST_EVERY_WEEKS: int = 4
## How many of the roster's most popular free workers are paired up (keeps the search small on a 190-strong roster).
const SUGGEST_POOL: int = 40
## Styles that make a classic pairing (either way round): power and speed, mat wrestler and submission artist, brawler and hardcore.
const STYLE_PAIRS: Array = [["powerhouse", "high_flying"], ["technical", "submission"], ["brawling", "hardcore"]]
## A stable concept's members must be at least this popular.
const STABLE_MIN_POPULARITY: int = 55
const PITCH_CHANCE: float = 0.30
const PITCH_MIN_CREATIVITY: float = 52.0
const MIN_MORALE: int = 40
const MIN_OPINION: int = 40
const ACCEPT_MORALE: int = 6
const ACCEPT_OPINION: int = 3
const DECLINE_MORALE: int = 3
const DECLINE_OPINION: int = 1
## A feud pitch needs the two to be at most this far apart in standing (unless they actively dislike each other).
const FEUD_STANDING_GAP: float = 25.0


static func is_pitch(kind: String) -> bool:
	return KINDS.has(kind)


## How creative a wrestler is: the average of vision, mic skills, charisma and leadership.
static func get_creativity(w: Wrestler) -> float:
	return (w.vision + w.mic_skills + w.charisma + w.leadership) / 4.0


## Could this wrestler bring you an idea (ignoring the weekly chance)?
static func can_pitch(w: Wrestler) -> bool:
	if w.morale < MIN_MORALE or w.opinion_of_you < MIN_OPINION or Resistance.is_walked_out(w) or Alignment.is_repackaging(w) or w.is_injured:
		return false
	return get_creativity(w) >= PITCH_MIN_CREATIVITY or (w.determination >= 65 and w.popularity >= 45)


## The ideas this wrestler could pitch this week (empty most weeks: only PITCH_CHANCE of the eligible ones): [{"wrestler": Wrestler, "kind", "target": String, "members": Array[String]}].
static func get_options(w: Wrestler) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if not can_pitch(w) or randf() >= PITCH_CHANCE:
		return options
	var feud: Dictionary = _feud_idea(w)
	if not feud.is_empty():
		options.append(feud)
	if w.determination >= 60 and w.popularity < 75 and Storylines.check_can_start("Push", [w.wrestler_name] as Array[String]) == "":
		options.append({"wrestler": w, "kind": "pitch_push", "target": "", "members": [] as Array[String]})
	var team: Dictionary = _team_idea(w)
	if not team.is_empty():
		options.append(team)
	var stable: Dictionary = _stable_idea(w)
	if not stable.is_empty():
		options.append(stable)
	return options


static func _feud_idea(w: Wrestler) -> Dictionary:
	var best: Wrestler = null
	var best_score: float = -1000.0
	for other in GameState.roster:
		if other == w or other.is_injured:
			continue
		if Storylines.check_can_start("Feud", [w.wrestler_name, other.wrestler_name] as Array[String]) != "":
			continue
		var bond: int = Relationships.get_bond(w, other.wrestler_name)
		var opposite: bool = w.disposition != other.disposition and w.disposition != "Tweener" and other.disposition != "Tweener"
		var close: bool = absf(Resistance.get_standing(w) - Resistance.get_standing(other)) <= FEUD_STANDING_GAP
		if bond > Relationships.DISLIKE and not (opposite and close):
			continue
		# Real bad blood is the best reason; otherwise the closest match in standing.
		var score: float = -bond * 2.0 - absf(Resistance.get_standing(w) - Resistance.get_standing(other))
		if score > best_score:
			best_score = score
			best = other
	if best == null:
		return {}
	return {"wrestler": w, "kind": "pitch_feud", "target": best.wrestler_name, "members": [] as Array[String]}


static func _team_idea(w: Wrestler) -> Dictionary:
	if Factions.get_team_of(w.wrestler_name) != null:
		return {}
	var best: Wrestler = null
	var best_bond: int = -1000
	for other in GameState.roster:
		if other == w or Factions.get_team_of(other.wrestler_name) != null:
			continue
		# Only a promotion that does it freely has wrestlers pitching a mixed team.
		if other.gender != w.gender and Divisions.get_policy() != "Freely":
			continue
		var bond: int = Relationships.get_bond(w, other.wrestler_name)
		# (Phase 96) A strong friendship (TEAM_BOND), or a mentor and pupil whose pairing is working.
		if bond < TEAM_BOND and not _is_good_mentorship(w, other):
			continue
		if bond > best_bond and Factions.check_can_create("Tag Team", Factions.default_name("Tag Team", [w.wrestler_name, other.wrestler_name]), [w.wrestler_name, other.wrestler_name]) == "":
			best_bond = bond
			best = other
	if best == null:
		return {}
	return {"wrestler": w, "kind": "pitch_team", "target": best.wrestler_name, "members": [w.wrestler_name, best.wrestler_name] as Array[String]}


static func _stable_idea(w: Wrestler) -> Dictionary:
	if w.leadership < 55 or w.popularity < 45 or Factions.get_stable_of(w.wrestler_name) != null:
		return {}
	var friends: Array[Wrestler] = []
	for other in GameState.roster:
		if other != w and Factions.get_stable_of(other.wrestler_name) == null and Relationships.get_bond(w, other.wrestler_name) >= Relationships.FRIEND:
			friends.append(other)
	friends.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return Relationships.get_bond(w, a.wrestler_name) > Relationships.get_bond(w, b.wrestler_name))
	if friends.size() < 2:
		return {}
	var members: Array[String] = [w.wrestler_name, friends[0].wrestler_name, friends[1].wrestler_name]
	if Factions.check_can_create("Stable", Factions.default_name("Stable", members), members) != "":
		return {}
	return {"wrestler": w, "kind": "pitch_stable", "target": friends[0].wrestler_name, "members": members}


# --- What the message says ---------------------------------------------------------------------------

## {"subject", "body"} for a pitch's inbox message.
static func describe(w: Wrestler, kind: String, target: String, members: Array) -> Dictionary:
	match kind:
		"pitch_feud":
			return {"subject": "%s pitches a feud with %s" % [w.wrestler_name, target],
				"body": "%s has an idea: a feud with %s. \"The fans would buy it, boss.\" It would start a Feud storyline between the two of them." % [w.wrestler_name, target]}
		"pitch_push":
			return {"subject": "%s asks for a push" % w.wrestler_name,
				"body": "%s feels ready for more and has a plan for their rise. Approving would start a Push storyline: every win builds them up." % w.wrestler_name}
		"pitch_team":
			var why: String = "have been learning the ropes together" if _is_good_mentorship(w, GameState.get_wrestler_by_name(target)) else "are close friends"
			return {"subject": "%s pitches a tag team with %s" % [w.wrestler_name, target],
				"body": "\"%s and I would like to form an official tag team.\" %s and %s %s and think they'd make a great team. Approving would form them into a Tag Team." % [target, w.wrestler_name, target, why]}
	var others: Array[String] = []
	for member in members:
		if member != w.wrestler_name:
			others.append(String(member))
	return {"subject": "%s pitches a stable" % w.wrestler_name,
		"body": "%s wants to lead a stable with %s. Approving would form them into a Stable with %s as its leader." % [w.wrestler_name, MatchTypes.join_names(others), w.wrestler_name]}


## The one-line "what happens if you say yes" for the popup.
static func get_effect_text(kind: String) -> String:
	match kind:
		"pitch_feud":
			return "Starts a Feud storyline (uses a storyline slot). They will be delighted."
		"pitch_push":
			return "Starts a Push storyline for them (uses a storyline slot). They will be delighted."
		"pitch_team":
			return "Forms a Tag Team with a head start on chemistry (+%d). Both will be delighted, and closer to each other." % TEAM_CHEMISTRY_BONUS
		"suggest_team":
			return "Forms the pair into a Tag Team with a head start on chemistry (+%d); both get a little morale lift." % TEAM_CHEMISTRY_BONUS
		"suggest_stable":
			return "Forms a Stable led by the most popular of them."
	return "Forms a Stable led by them. They will be delighted."


# --- Answering -----------------------------------------------------------------------------------------

## "" if the pitch could go ahead right now, or why it can't.
static func check_can_accept(request: Dictionary) -> String:
	var w: Wrestler = GameState.get_wrestler_by_name(String(request["wrestler"]))
	if w == null:
		return "They are no longer here."
	var target: String = String(request.get("target", ""))
	var members: Array = request.get("members", [])
	match String(request["kind"]):
		"pitch_feud":
			return Storylines.check_can_start("Feud", [w.wrestler_name, target] as Array[String])
		"pitch_push":
			return Storylines.check_can_start("Push", [w.wrestler_name] as Array[String])
		"pitch_team", "suggest_team":
			return Factions.check_can_create("Tag Team", Factions.default_name("Tag Team", members), members)
	return Factions.check_can_create("Stable", Factions.default_name("Stable", members), members)


## Approves the pitch. Returns {"ok": bool, "text": String}. If the idea can't go ahead any more it says why and the pitch stays open.
static func accept(message: Dictionary) -> Dictionary:
	var request: Dictionary = message["request"]
	var problem: String = check_can_accept(request)
	if problem != "":
		return {"ok": false, "text": "That can't happen right now: %s" % problem}
	var w: Wrestler = GameState.get_wrestler_by_name(String(request["wrestler"]))
	var target: String = String(request.get("target", ""))
	var members: Array = request.get("members", [])
	var text: String = ""
	match String(request["kind"]):
		"pitch_feud":
			var story: Storyline = Storylines.start("Feud", [w.wrestler_name, target] as Array[String])
			text = "%s and %s are now in a feud: %s." % [w.wrestler_name, target, story.storyline_name]
		"pitch_push":
			var push: Storyline = Storylines.start("Push", [w.wrestler_name] as Array[String])
			text = "%s is being pushed: %s." % [w.wrestler_name, push.storyline_name]
		"pitch_team", "suggest_team":
			# (Phase 96) A team the two of them wanted (or the office matched) starts with a little chemistry and a morale lift.
			var team: Faction = Factions.create("Tag Team", Factions.default_name("Tag Team", members), members)
			team.chemistry = clampi(team.chemistry + TEAM_CHEMISTRY_BONUS, 0, 100)
			_bond(members)
			for member in members:
				var partner: Wrestler = GameState.get_wrestler_by_name(String(member))
				if partner != null:
					partner.morale = clampi(partner.morale + TEAM_MORALE, 0, 100)
			if String(request["kind"]) == "pitch_team":
				Contracts.change_opinion(w, ACCEPT_OPINION)
			Requests.resolve(message)
			return {"ok": true, "text": "%s are now a tag team: %s." % [MatchTypes.join_names(members), team.faction_name]}
		"suggest_stable":
			var concept: Faction = Factions.create("Stable", Factions.default_name("Stable", members), members, target)
			_bond(members)
			Requests.resolve(message)
			return {"ok": true, "text": "%s now leads a stable: %s (%s)." % [target, concept.faction_name, MatchTypes.join_names(members)]}
		_:
			var stable: Faction = Factions.create("Stable", Factions.default_name("Stable", members), members, w.wrestler_name)
			_bond(members)
			text = "%s now leads a stable: %s." % [w.wrestler_name, stable.faction_name]
	Requests.resolve(message)
	w.morale = clampi(w.morale + ACCEPT_MORALE, 0, 100)
	Contracts.change_opinion(w, ACCEPT_OPINION)
	for member in members:
		var m: Wrestler = GameState.get_wrestler_by_name(String(member))
		if m != null and m != w:
			m.morale = clampi(m.morale + 3, 0, 100)
	return {"ok": true, "text": text}


## (Phase 96) A mentor and pupil (either way round) whose pairing is working (Mentorship.is_troubled says it isn't struggling).
static func _is_good_mentorship(a: Wrestler, b: Wrestler) -> bool:
	if a == null or b == null:
		return false
	if a.mentor_name == b.wrestler_name:
		return not Mentorship.is_troubled(b, a)
	if b.mentor_name == a.wrestler_name:
		return not Mentorship.is_troubled(a, b)
	return false


# --- Backstage group ideas (phase 96) --------------------------------------------------------------------

## Weekly (from Factions.weekly_update): the Head Booker's tag team suggestions when teams are thin, and a Writer's stable concept.
static func weekly_update() -> void:
	var week: int = floori(GameState.get_total_days_elapsed() / 7.0)
	if week % SUGGEST_EVERY_WEEKS == 0 and is_short_of_teams() and not _has_open(["suggest_team"]):
		var adviser: StaffMember = _get_team_adviser()
		if adviser != null:
			for pair in get_team_suggestions(2):
				_post_staff_idea("suggest_team", adviser, pair, "", "team:%d:%s" % [week, "+".join(PackedStringArray(pair))])
	var month: int = GameState.current_year * 12 + GameState.current_month
	var writers: Array[StaffMember] = Staff.get_members("Writer")
	if not writers.is_empty() and not _has_open(["suggest_stable"]):
		var concept: Dictionary = get_stable_concept()
		if not concept.is_empty():
			_post_staff_idea("suggest_stable", writers[0], concept["members"], String(concept["leader"]), "stable_concept:%d" % month)


## Fewer than one tag team per TEAMS_PER_WORKERS workers on the roster?
static func is_short_of_teams() -> bool:
	var teams: int = 0
	for faction in GameState.factions:
		if faction.kind == "Tag Team":
			teams += 1
	return teams * TEAMS_PER_WORKERS < GameState.roster.size()


## The Head Booker, or else a Road Agent (null with neither).
static func _get_team_adviser() -> StaffMember:
	for role in ["Head Booker", "Road Agent"]:
		var members: Array[StaffMember] = Staff.get_members(role)
		if not members.is_empty():
			return members[0]
	return null


static func _has_open(kinds: Array) -> bool:
	for message in GameState.inbox:
		if Requests.is_open(message) and kinds.has(String(message["request"]["kind"])):
			return true
	return false


## How well two free workers would team (higher is better; -INF-ish when they can't): styles that match or complement, close ages, a
## bond, and the same alignment (a face and a heel together is a non-starter).
static func get_pair_score(a: Wrestler, b: Wrestler) -> float:
	var bond: int = Relationships.get_bond(a, b.wrestler_name)
	if bond <= Relationships.DISLIKE:
		return -1000.0
	var score: float = bond * 0.5 - absi(a.age - b.age) * 0.8
	var style_a: String = Market.get_best_style(a)
	var style_b: String = Market.get_best_style(b)
	if style_a == style_b:
		score += 10.0
	for pair in STYLE_PAIRS:
		if pair.has(style_a) and pair.has(style_b) and style_a != style_b:
			score += 15.0
	if a.disposition == b.disposition:
		score += 10.0
	elif a.disposition != "Tweener" and b.disposition != "Tweener":
		score -= 30.0
	return score


## The best 1-`count` pairings of free, healthy workers (from the SUGGEST_POOL most popular), no one in two: [[name, name]].
static func get_team_suggestions(count: int = 2) -> Array:
	var pool: Array[Wrestler] = []
	for w in GameState.roster:
		if not w.is_injured and Factions.get_team_of(w.wrestler_name) == null and not Resistance.is_walked_out(w):
			pool.append(w)
	pool.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
	pool = pool.slice(0, SUGGEST_POOL)
	var scored: Array[Dictionary] = []
	for i in range(pool.size()):
		for j in range(i + 1, pool.size()):
			var a: Wrestler = pool[i]
			var b: Wrestler = pool[j]
			if a.gender != b.gender and Divisions.get_policy() != "Freely":
				continue
			var score: float = get_pair_score(a, b)
			if score > -100.0:
				scored.append({"a": a.wrestler_name, "b": b.wrestler_name, "score": score})
	scored.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["score"]) > float(y["score"]))
	var picked: Array = []
	var used: Dictionary = {}
	for entry in scored:
		if picked.size() >= count:
			break
		if used.has(entry["a"]) or used.has(entry["b"]):
			continue
		var names: Array[String] = [String(entry["a"]), String(entry["b"])]
		if Factions.check_can_create("Tag Team", Factions.default_name("Tag Team", names), names) != "":
			continue
		used[entry["a"]] = true
		used[entry["b"]] = true
		picked.append(names)
	return picked


## A Writer's stable concept: 3-4 top stars (STABLE_MIN_POPULARITY+) in no stable, all faces or all heels, each with a gimmick of a different
## flavour, led by the most popular: {"members": Array[String], "leader"} or {} if the roster has no such group.
static func get_stable_concept() -> Dictionary:
	for side in ["Heel", "Face"]:
		var stars: Array[Wrestler] = []
		for w in GameState.roster:
			if w.disposition == side and w.popularity >= STABLE_MIN_POPULARITY and not w.is_injured and Factions.get_stable_of(w.wrestler_name) == null:
				stars.append(w)
		stars.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
		var members: Array[String] = []
		var flavours: Dictionary = {}
		for w in stars:
			var flavour: String = Gimmicks.get_flavor(w.gimmick)
			if flavours.has(flavour):
				continue
			if not members.is_empty() and Relationships.get_bond(w, members[0]) <= Relationships.DISLIKE:
				continue
			flavours[flavour] = true
			members.append(w.wrestler_name)
			if members.size() >= 4:
				break
		if members.size() >= 3 and Factions.check_can_create("Stable", Factions.default_name("Stable", members), members) == "":
			return {"members": members, "leader": members[0]}
	return {}


## Posts a staff member's group idea as a request (the popup's Approve / Turn it down), keyed so it is never posted twice.
static func _post_staff_idea(kind: String, member: StaffMember, names: Array, leader: String, key: String) -> void:
	var subject: String
	var body: String
	if kind == "suggest_team":
		var a: Wrestler = GameState.get_wrestler_by_name(String(names[0]))
		var b: Wrestler = GameState.get_wrestler_by_name(String(names[1]))
		subject = "%s suggests a tag team: %s" % [member.role, MatchTypes.join_names(names)]
		body = "We're thin on tag teams - fewer than one for every %d workers. %s and %s would click: %s and %s styles, %s, and backstage they're %s. Approve and I'll put them together." % [
			TEAMS_PER_WORKERS, names[0], names[1], Market.get_best_style(a).replace("_", "-"), Market.get_best_style(b).replace("_", "-"),
			"much the same age" if absi(a.age - b.age) <= 5 else "an old hand and a younger one", Relationships.get_word(Relationships.get_bond(a, b.wrestler_name)).to_lower()]
	else:
		subject = "Your writers pitch a stable around %s" % leader
		body = "The writing team has an idea: %s leading %s. They're all %s, none of them is in a stable, and their characters would play off each other. Approve and it's a stable." % [
			leader, MatchTypes.join_names(names.slice(1)), String(GameState.get_wrestler_by_name(leader).disposition).to_lower() + "s"]
	var message: Dictionary = Inbox.post("Storylines", subject, body + " Open this message and choose how to respond.", "wrestler:%s" % names[0], key, member.staff_name)
	if message.is_empty():
		return
	message["request"] = {
		"kind": kind, "wrestler": String(names[0]), "target": leader, "members": names.duplicate(), "staff": member.staff_name,
		"status": "open", "expires_day": GameState.get_total_days_elapsed() + Requests.EXPIRY_DAYS,
	}


static func _bond(members: Array) -> void:
	for i in range(members.size()):
		for j in range(i + 1, members.size()):
			var a: Wrestler = GameState.get_wrestler_by_name(String(members[i]))
			var b: Wrestler = GameState.get_wrestler_by_name(String(members[j]))
			if a != null and b != null:
				Relationships.change(a, b, 2, "Working together")


## Turns the pitch down: it stings a little (they had hoped). Returns the outcome in words.
static func decline(message: Dictionary) -> String:
	var request: Dictionary = message["request"]
	var w: Wrestler = GameState.get_wrestler_by_name(String(request["wrestler"]))
	Requests.resolve(message)
	# (Phase 96) A staff idea turned down stings nobody.
	if STAFF_KINDS.has(String(request["kind"])):
		return "%s shrugs and files the idea away." % String(request.get("staff", "The office"))
	if w == null:
		return "They are no longer here."
	w.morale = maxi(w.morale - DECLINE_MORALE, 0)
	Contracts.change_opinion(w, -DECLINE_OPINION)
	return "%s takes it well enough, though they were hoping you'd say yes." % w.wrestler_name
