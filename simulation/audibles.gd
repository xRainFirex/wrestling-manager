extends RefCounted
class_name Audibles

## AUDIBLES - matches that go off script. Wrestling is a worked performance and YOU choose the winner, but on the night things happen: a wrestler
## goes down hurt and the finish has to be called on the fly, the ring psychology slips, someone misses a cue. Pure logic, no UI.
##
## Called from MatchEngine.book once the injuries have been rolled. Two kinds:
##  - "overturn": the planned winner does NOT win. Either an in-match injury forced it (a hurt winner can't finish: their opponents go over) or, less
##    often, a miscommunication. TITLE MATCHES ARE NOT EXEMPT.
##  - "botch": the finish is fluffed (quality -1 star, crowd -0.5, and everyone is a little rattled) but the result stands.
##
## How likely: BASE_CHANCE, higher for shaky workers (low composure and concentration), an all-out match (Steal the Show), a fiddly interference finish,
## and lower for a good referee, a squash or a cool-down. An in-match injury makes an audible far more likely. The player stays in control:
##  - the Settings toggle "audibles" turns them off entirely;
##  - a match booked with "Protect the finish" (match_data["protect_finish"]) can't be overturned by a miscommunication (an injury still can force it, since
##    a hurt wrestler can't finish) and botches are much rarer - at the price of a slightly stiff, over-rehearsed match (PROTECT_QUALITY_COST stars).
## The engine records what happened in match_data["audible"] and the event page posts an incident report to the Inbox.

const BASE_CHANCE: float = 0.02
const INJURY_CHANCE: float = 0.55
## Of the audibles that aren't caused by an injury, the share that overturn the winner (the rest are botches).
const OVERTURN_SHARE: float = 0.4
const PROTECT_BOTCH_FACTOR: float = 0.4
const PROTECT_QUALITY_COST: float = 0.25
const BOTCH_QUALITY_COST: float = 1.0
const BOTCH_CROWD_COST: float = 0.5

const BOTCH_REASONS: Array[String] = [
	"a missed cue", "a mistimed kick-out", "a fluffed finisher", "the referee losing count", "a miscommunication about the spot",
]


static func is_enabled() -> bool:
	return bool(Settings.get_value("audibles"))


## The chance (0-1) that this match goes off script for a reason other than an injury.
static func get_chance(match_data: Dictionary, sides: Array) -> float:
	if not is_enabled() or MatchTypes.is_royal(String(match_data.get("type", ""))):
		return 0.0
	var poise: float = 0.0
	var count: int = 0
	for side in sides:
		for w in side:
			poise += (w.composure + w.concentration) / 2.0
			count += 1
	if count == 0:
		return 0.0
	poise /= count
	var chance: float = BASE_CHANCE * clampf(1.8 - poise / 50.0, 0.3, 1.8)
	chance *= 1.0 - 0.5 * Staff.get_strength("Referee")
	match MatchTypes.get_match_directive(match_data):
		"Steal the Show":
			chance *= 1.5
		"Squash", "Cool-Down":
			chance *= 0.5
	if MatchTypes.get_match_finish(match_data) == MatchTypes.INTERFERENCE:
		chance *= 1.5
	return chance


## Decides whether this match goes off script. `new_injuries` are the wrestlers hurt IN this match. Returns {} (nothing happened) or
## {"kind": "overturn" | "botch", "cause": "injury" | "chaos", "winner_side": int (the new winner; the planned one for a botch), "planned_winner_side": int,
## "text": String, "wrestlers": Array[String] (the people it involved)}.
static func roll(match_data: Dictionary, sides: Array, winner_side: int, new_injuries: Array[Wrestler]) -> Dictionary:
	if not is_enabled() or MatchTypes.is_royal(String(match_data.get("type", ""))):
		return {}
	var protect: bool = bool(match_data.get("protect_finish", false))

	# A wrestler who is hurt in the match: the finish has to change on the spot.
	if not new_injuries.is_empty():
		var referee_help: float = 1.0 - 0.5 * Staff.get_strength("Referee")
		if randf() < INJURY_CHANCE * referee_help:
			return _injury_audible(sides, winner_side, new_injuries)

	var chance: float = get_chance(match_data, sides)
	if protect:
		chance *= PROTECT_BOTCH_FACTOR
	if chance <= 0.0 or randf() >= chance:
		return {}
	if not protect and randf() < OVERTURN_SHARE and sides.size() >= 2:
		return _overturn(sides, winner_side, [] as Array[Wrestler])
	return _botch(sides, winner_side)


static func _injury_audible(sides: Array, winner_side: int, hurt: Array[Wrestler]) -> Dictionary:
	var hurt_winner: Wrestler = null
	for w in sides[winner_side]:
		if hurt.has(w):
			hurt_winner = w
	if hurt_winner != null and sides.size() >= 2:
		var overturned: Dictionary = _overturn(sides, winner_side, hurt)
		overturned["cause"] = "injury"
		overturned["text"] = "%s went down hurt and the finish had to be called on the fly: %s went over instead of %s." % [
			Personas.display_of(hurt_winner), MatchTypes.describe_side(_names(sides[int(overturned["winner_side"])])), MatchTypes.describe_side(_names(sides[winner_side]))]
		var names: Array[String] = [hurt_winner.wrestler_name]
		overturned["wrestlers"] = names
		return overturned
	# The hurt wrestler was on the losing side (or it is a crowd of them): the finish is rushed.
	var botched: Dictionary = _botch(sides, winner_side)
	botched["cause"] = "injury"
	botched["text"] = "%s got hurt and the finish was rushed: the result stands, but it was ragged." % MatchTypes.join_names(_names(hurt))
	var hurt_names: Array[String] = _names(hurt)
	botched["wrestlers"] = hurt_names
	return botched


## The planned winner doesn't win: another side (not one with an injured wrestler) goes over, the more established side likelier.
static func _overturn(sides: Array, winner_side: int, hurt: Array[Wrestler]) -> Dictionary:
	var candidates: Array[int] = []
	var weights: Array[float] = []
	var total: float = 0.0
	for i in range(sides.size()):
		if i == winner_side:
			continue
		var has_hurt: bool = false
		var standing: float = 0.0
		for w in sides[i]:
			if hurt.has(w):
				has_hurt = true
			standing += MatchEngine._get_standing(w)
		if has_hurt:
			continue
		candidates.append(i)
		weights.append(standing / sides[i].size() + 10.0)
		total += weights[-1]
	if candidates.is_empty():
		return _botch(sides, winner_side)
	var roll: float = randf() * total
	var pick: int = candidates[0]
	for k in range(candidates.size()):
		roll -= weights[k]
		if roll <= 0.0:
			pick = candidates[k]
			break
	var planned_text: String = MatchTypes.describe_side(_names(sides[winner_side]))
	var actual_text: String = MatchTypes.describe_side(_names(sides[pick]))
	var involved: Array[String] = []
	involved.append_array(_names(sides[winner_side]))
	involved.append_array(_names(sides[pick]))
	return {
		"kind": "overturn", "cause": "chaos", "winner_side": pick, "planned_winner_side": winner_side,
		"text": "The finish went wrong: %s were booked to go over, but %s ended up winning." % [planned_text, actual_text],
		"wrestlers": involved,
	}


static func _botch(sides: Array, winner_side: int) -> Dictionary:
	var involved: Array[String] = []
	for side in sides:
		involved.append_array(_names(side))
	return {
		"kind": "botch", "cause": "chaos", "winner_side": winner_side, "planned_winner_side": winner_side,
		"text": "The finish was botched: %s. The crowd noticed." % BOTCH_REASONS[randi() % BOTCH_REASONS.size()],
		"wrestlers": involved,
	}


static func _names(group: Array) -> Array[String]:
	var names: Array[String] = []
	for w in group:
		names.append(w.wrestler_name if w is Wrestler else String(w))
	return names
