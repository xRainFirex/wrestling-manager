extends RefCounted
class_name PreMatch

## PRE-MATCH INCIDENTS (phase 80 - the task called it phase 79) - pure logic, no UI. What happens before the bell: an ambush on the
## ramp, a promo on the mic, an entrance with all the trimmings, or a code-of-honour handshake (or a staredown that turns into a cheap
## shot). One per match, stored on the match Dictionary as "pre_match" (see make):
##   {"kind" (a key of INCIDENTS), "instigator" (a name in the match), "minutes", "fake_out" (bool - Code of Honor only), "victim"
##    (optional - who an ambush / cheap shot is aimed at; "" = worked out: a storyline rival, else the first of the other side)}
## When the show runs, MatchEngine.book reads it through apply_pre_match_effects (pure: it rolls the numbers but changes nothing) and
## applies what comes back - the victim's lost condition and body wear BEFORE the match is rated, the crowd / quality bumps, momentum and
## storyline heat - and writes "Before the bell: ..." into the result as the first note (after the headline and the ratings line, which
## the event page reads by position) and the outcome onto the match as "pre_match_result". The minutes count towards the show's running
## time (Shows.get_timing, get_minutes) and a spectacle's staging cost is added to the show's production (the event page's _run_show).

const AMBUSH: String = "Jump Start / Entrance Ambush"
const PROMO: String = "In-Ring Promo / Mic Drop"
const SPECTACLE: String = "Spectacle Entrance"
const CODE_OF_HONOR: String = "Code of Honor / Tense Staredown"

## Each incident: minutes allowed (min / max, default), whether it needs an opponent to act on ("target"), and the blurb.
const INCIDENTS: Dictionary = {
	AMBUSH: {"min": 1, "max": 4, "default": 2, "target": true,
		"blurb": "The instigator jumps their opponent on the ramp before the bell. The victim starts 10-20% down on condition and takes a little body wear; the crowd gets hot (+0.10 to +0.25 crowd stars)."},
	PROMO: {"min": 1, "max": 4, "default": 3, "target": false,
		"blurb": "The instigator cuts a promo on the way in. Judged on mic skills and charisma: +0.15 to +0.30 crowd stars, and +3 to +5 heat to a storyline they are in."},
	SPECTACLE: {"min": 2, "max": 3, "default": 2, "target": false,
		"blurb": "Pyro, special music, an entourage. Costs a little production money and 2-3 minutes; the worker gains +2 momentum and the crowd is hyped."},
	CODE_OF_HONOR: {"min": 1, "max": 2, "default": 1, "target": true,
		"blurb": "A handshake or a nose-to-nose staredown. Clean: +0.20 match quality. Fake-out: the instigator blindsides their opponent as the bell rings - a hotter crowd, a worn victim and bad blood."},
}
const AMBUSH_CONDITION_MIN: int = 10
const AMBUSH_CONDITION_MAX: int = 20
const AMBUSH_BODY_MIN: int = 4
const AMBUSH_BODY_MAX: int = 8
const AMBUSH_CROWD_MIN: float = 0.10
const AMBUSH_CROWD_MAX: float = 0.25
const PROMO_CROWD_MIN: float = 0.15
const PROMO_CROWD_MAX: float = 0.30
const PROMO_HEAT_MIN: int = 3
const PROMO_HEAT_MAX: int = 5
const SPECTACLE_MOMENTUM: int = 2
const SPECTACLE_CROWD_MIN: float = 0.10
const SPECTACLE_CROWD_MAX: float = 0.20
## A spectacle's staging, as a share of the show's production cost (added to the show's extra production).
const SPECTACLE_COST: float = 0.03
const HONOR_QUALITY: float = 0.2
const FAKE_OUT_CONDITION_MIN: int = 5
const FAKE_OUT_CONDITION_MAX: int = 8
const FAKE_OUT_CROWD_MIN: float = 0.10
const FAKE_OUT_CROWD_MAX: float = 0.20
const FAKE_OUT_BOND: int = -5
## An ambush in a storyline adds this much heat (a cheap shot half of it).
const AMBUSH_HEAT_MIN: int = 2
const AMBUSH_HEAT_MAX: int = 4
## Where an ambush lands: the steel steps, the barricade, the ramp.
const AMBUSH_SPOTS: Array[Dictionary] = [
	{"part": "back", "text": "slamming them into the steel ring steps"},
	{"part": "head", "text": "driving them head-first into the barricade"},
	{"part": "torso", "text": "hurling them off the entrance ramp"},
]


## The incidents this match can have: a promo or an entrance anywhere; an ambush or a code of honour needs someone on another side to
## act on, and not a crowd match (a battle royal's "opponent" is everybody).
static func get_allowed_incidents(match_data: Dictionary) -> Array[String]:
	var kinds: Array[String] = [PROMO, SPECTACLE]
	var sides: Array = match_data.get("sides", [])
	var filled: int = 0
	for side in sides:
		if not (side as Array).is_empty():
			filled += 1
	if filled >= 2 and not MatchTypes.is_royal(String(match_data.get("type", "Singles"))):
		kinds.insert(0, AMBUSH)
		kinds.append(CODE_OF_HONOR)
	return kinds


## A pre-match incident, ready to go on a match as "pre_match". Minutes are kept within the kind's range; only a Code of Honor can be a fake-out.
static func make(kind: String, instigator: String, minutes: int, fake_out: bool = false) -> Dictionary:
	var info: Dictionary = INCIDENTS.get(kind, INCIDENTS[PROMO])
	return {"kind": kind, "instigator": instigator, "minutes": clampi(minutes, int(info["min"]), int(info["max"])), "fake_out": fake_out and kind == CODE_OF_HONOR, "victim": ""}


## "" if `pre_match` fits `match_data`, or why not.
static func check(match_data: Dictionary, pre_match: Dictionary) -> String:
	var kind: String = String(pre_match.get("kind", ""))
	if not INCIDENTS.has(kind):
		return "Choose what happens before the bell."
	if not get_allowed_incidents(match_data).has(kind):
		return "A %s needs an opponent to face - not in this match." % kind.to_lower()
	if not MatchTypes.get_participants(match_data).has(String(pre_match.get("instigator", ""))):
		return "Choose who starts it - someone in the match."
	return ""


## The show minutes a match's pre-match incident takes (0 for none).
static func get_minutes(match_data: Dictionary) -> int:
	var pre_match: Dictionary = match_data.get("pre_match", {})
	return int(pre_match.get("minutes", 0)) if not pre_match.is_empty() else 0


## Who an ambush or a cheap shot is aimed at: the one named, else someone on another side the instigator is in a storyline with, else the
## first of the first other side.
static func get_victim(match_data: Dictionary, pre_match: Dictionary) -> String:
	var instigator: String = String(pre_match.get("instigator", ""))
	var named: String = String(pre_match.get("victim", ""))
	var opponents: Array[String] = []
	for side in match_data["sides"]:
		if not (side as Array).has(instigator):
			for name_text in side:
				opponents.append(String(name_text))
	if named != "" and opponents.has(named):
		return named
	for story in Storylines.get_active():
		if story.participants.has(instigator):
			for name_text in opponents:
				if story.participants.has(name_text):
					return name_text
	return opponents[0] if not opponents.is_empty() else ""


## What the incident does, rolled but not yet applied (MatchEngine.book applies it): {"kind", "instigator", "victim", "condition_loss"
## (the victim's), "body" ({zone: points} for the victim), "crowd" (stars), "quality" (stars), "momentum" ({name: points}), "heat" (for a
## storyline between them / the instigator's), "bond" (between instigator and victim), "cost" (share of production), "minutes", "note"}.
## {} when it no longer fits the match (the line-up changed).
static func apply_pre_match_effects(match_data: Dictionary, pre_match: Dictionary) -> Dictionary:
	if pre_match.is_empty() or check(match_data, pre_match) != "":
		return {}
	var kind: String = String(pre_match["kind"])
	var instigator_name: String = String(pre_match["instigator"])
	var instigator: Wrestler = GameState.get_wrestler_by_name(instigator_name)
	var effects: Dictionary = {
		"kind": kind, "instigator": instigator_name, "victim": "", "condition_loss": 0, "body": {}, "crowd": 0.0, "quality": 0.0,
		"momentum": {}, "heat": 0, "bond": 0, "cost": 0.0, "minutes": int(pre_match.get("minutes", 0)), "note": "",
	}
	var who: String = Personas.display(instigator_name)
	match kind:
		AMBUSH:
			var victim: String = get_victim(match_data, pre_match)
			var spot: Dictionary = AMBUSH_SPOTS[randi() % AMBUSH_SPOTS.size()]
			effects["victim"] = victim
			effects["condition_loss"] = randi_range(AMBUSH_CONDITION_MIN, AMBUSH_CONDITION_MAX)
			effects["body"] = {spot["part"]: randi_range(AMBUSH_BODY_MIN, AMBUSH_BODY_MAX)}
			effects["crowd"] = snappedf(randf_range(AMBUSH_CROWD_MIN, AMBUSH_CROWD_MAX), 0.05)
			effects["heat"] = randi_range(AMBUSH_HEAT_MIN, AMBUSH_HEAT_MAX)
			effects["note"] = "Before the bell: %s ambushed %s during their entrance, %s!" % [who, Personas.display(victim), spot["text"]]
		PROMO:
			var skill: float = 0.5
			if instigator != null:
				skill = clampf((instigator.mic_skills + instigator.charisma) / 200.0, 0.0, 1.0)
			effects["crowd"] = snappedf(lerpf(PROMO_CROWD_MIN, PROMO_CROWD_MAX, skill), 0.05)
			effects["heat"] = PROMO_HEAT_MIN + int(round(skill * (PROMO_HEAT_MAX - PROMO_HEAT_MIN)))
			effects["note"] = "Before the bell: %s grabbed a microphone on the way to the ring and %s." % [who,
				"had the whole building hanging on every word" if skill >= 0.7 else ("got the crowd going" if skill >= 0.45 else "stumbled through it, but the crowd still reacted")]
		SPECTACLE:
			effects["crowd"] = snappedf(randf_range(SPECTACLE_CROWD_MIN, SPECTACLE_CROWD_MAX), 0.05)
			effects["momentum"] = {instigator_name: SPECTACLE_MOMENTUM}
			effects["cost"] = SPECTACLE_COST
			effects["note"] = "Before the bell: %s made a spectacle entrance - pyro, special music and an entourage - and the crowd ate it up." % who
		CODE_OF_HONOR:
			var victim: String = get_victim(match_data, pre_match)
			effects["victim"] = victim
			if bool(pre_match.get("fake_out", false)):
				effects["condition_loss"] = randi_range(FAKE_OUT_CONDITION_MIN, FAKE_OUT_CONDITION_MAX)
				effects["crowd"] = snappedf(randf_range(FAKE_OUT_CROWD_MIN, FAKE_OUT_CROWD_MAX), 0.05)
				effects["heat"] = int(ceil(randi_range(AMBUSH_HEAT_MIN, AMBUSH_HEAT_MAX) / 2.0))
				effects["bond"] = FAKE_OUT_BOND
				effects["note"] = "Before the bell: %s offered %s a handshake - then blindsided them as the bell rang!" % [who, Personas.display(victim)]
			else:
				effects["quality"] = HONOR_QUALITY
				effects["note"] = "Before the bell: %s and %s shook hands under the code of honour, and the match that followed was all respect." % [who, Personas.display(victim)]
	return effects


## One line for the card's badge tooltip: what is booked, and who does it.
static func describe(match_data: Dictionary) -> String:
	var pre_match: Dictionary = match_data.get("pre_match", {})
	if pre_match.is_empty():
		return ""
	var kind: String = String(pre_match["kind"])
	var text: String = "%s by %s (%s)." % [kind, Personas.display(String(pre_match["instigator"])), UITheme.plural(int(pre_match["minutes"]), "minute")]
	if bool(INCIDENTS.get(kind, {}).get("target", false)):
		text += " Aimed at %s." % Personas.display(get_victim(match_data, pre_match))
	if bool(pre_match.get("fake_out", false)):
		text += " A fake-out: a cheap shot at the bell."
	return text + "\n" + String(INCIDENTS.get(kind, {}).get("blurb", ""))
