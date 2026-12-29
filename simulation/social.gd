extends RefCounted
class_name Social

## WRESTLERS ON SOCIAL MEDIA - pure logic, no UI. Now and then a wrestler goes online and causes trouble. Every Monday (weekly_update)
## each wrestler on your roster has a small chance of posting something you have to deal with, higher for the unhappy
## (low morale or opinion of you), the aggressive and the famous, and lower for anyone you have already warned. It becomes an INCIDENT
## in GameState.incidents:
##   {"id", "day", "date", "wrestler", "kind", "target" (a name or ""), "text", "status" ("open" / "resolved"), "response", "outcome",
##    "handled_day"}
## and GameState.incident_raised is emitted, so the main layout can pop up the decision (IncidentPopup). The kinds are:
## - "callout": they challenge a champion or a bigger name; - "rant": they vent about how they are booked or paid;
## - "slam": they run the promotion down in public;        - "shoot": they spill backstage secrets.
## You have four answers (respond): CHANNEL it into a storyline (a Feud with the person they called out, or a suitable opponent: they feel heard,
## the fans are intrigued), FINE them (money in, their mood and opinion of you out, the board approves of discipline), give an OFFICIAL WARNING
## (a small cost, and they think twice next time), or IGNORE it (free now, but a slam or a shoot embarrasses the board and sponsors, and a shoot
## leaks to the dirt sheets). An incident left for a week is ignored for you. The fans react in the Fan Feed either way.
## Nothing here decides who wins a match: this is about how wrestlers behave, not how they perform.
##
## INCIDENT CHAINS (phase 56): while an incident is open it plays out over the following days as a THREAD - its original post and every
## reply carry "thread" (the incident id), and each reply "reply_to" (the original post's id; the Internet screen nests them). One beat a
## day (_advance_chain): (1) someone answers - the wrestler called out fires back (or laughs it off if they are friends), or someone with
## strong feelings about the poster backs them or piles on; (2) the day after a reply, the fans take sides (the side more of them back gains a
## little popularity); (3) left unanswered for ESCALATE_AFTER_DAYS, a hostile exchange spills over backstage (the pair's bond drops and a
## Discipline "brawl" is raised, if discipline incidents are on) and an unanswered slam or shoot is picked up by the dirt sheets. Answering
## the incident ends the chain. Extra incident keys: "thread_post", "responder", "hostile", "reply_day", "no_reply", "backing"
## ({name: fans}), "sides_taken", "escalated" (all read with .get - incidents from before phase 56 have none and don't chain).

const KINDS: Array[String] = ["callout", "rant", "slam", "shoot"]
const KIND_LABELS: Dictionary = {"callout": "Called someone out", "rant": "Vented about their booking", "slam": "Slammed the promotion", "shoot": "Spilled backstage secrets"}
const MAX_OPEN: int = 2
const LEAVE_OPEN_DAYS: int = 7
const WARNING_FADE_DAYS: int = 90
const FINE_SHOWS: int = 2
const QUOTES: Dictionary = {
	"callout": ["\"%s, you're all talk. Put your spot where your mouth is.\"", "\"Everyone knows I'm the one who should be facing %s.\"", "\"%s, I'm coming for you. Don't blink.\""],
	"rant": ["\"Some of us carry this place and get nothing back for it.\"", "\"I've had it with how I'm being used. Enough.\"", "\"Ask anyone in that locker room who sells the tickets.\""],
	"slam": ["\"This company has no idea what it's doing.\"", "\"Best thing about working here is the exit.\"", "\"They'd ruin a wet dream. Watch this space.\""],
	"shoot": ["\"You wouldn't believe what goes on behind that curtain.\"", "\"Want to know who really makes the decisions? Not who you think.\"", "\"I could tell you a few things about this place. Maybe I will.\""],
}
## Incident chains (phase 56): the replies (%s = the original poster), how long before someone answers, and when an unanswered one escalates.
const REPLIES: Dictionary = {
	"fire_back": ["\"%s, you want me? Come and get me. I'll be waiting.\"", "\"Big words from %s. Let's see you back them up.\"", "\"%s must have mistaken me for someone who cares.\""],
	"laugh_off": ["\"Ha! Anytime, %s. Name the place.\"", "\"Love you, %s, but you're not ready for me.\""],
	"support": ["\"Got your back, %s. Always.\"", "\"%s isn't wrong. Some of us have been saying it for months.\""],
	"pile_on": ["\"Here's %s crying online again. Some of us just do our jobs.\"", "\"Maybe if %s worked as hard as they post...\""],
}
## What fans taking a side say ({backed}, {other}).
const SIDE_LINES: Array[String] = [
	"Team {backed} all the way. {other} had that coming.", "{backed} is right and everyone knows it.", "Sorry {other}, {backed} won this one.",
	"{other} picked the wrong fight. #{backed}", "Honestly? {backed}. Not even close.",
]
const REPLY_AFTER_DAYS: int = 1
const ESCALATE_AFTER_DAYS: int = 4


# --- Reading ---------------------------------------------------------------------------------------

static func get_open() -> Array[Dictionary]:
	var open: Array[Dictionary] = []
	for incident in GameState.incidents:
		if incident["status"] == "open":
			open.append(incident)
	return open


static func get_handle(w: Wrestler) -> String:
	return "@" + w.wrestler_name.replace(" ", "")


## How likely this wrestler is to cause trouble in a week.
static func get_chance(w: Wrestler) -> float:
	var chance: float = 0.004
	if w.morale < 40:
		chance += 0.02
	elif w.morale < 55:
		chance += 0.006
	if w.opinion_of_you < 40:
		chance += 0.015
	if w.aggression >= 70:
		chance += 0.006
	if w.popularity >= 60:
		chance += 0.004
	# A respected Locker Room Leader keeps the young ones in line (see LockerRoom).
	return chance * maxf(0.25, 1.0 - 0.2 * w.warnings) * LockerRoom.get_social_multiplier(w)


# --- Every week: outbursts ---------------------------------------------------------------------------

## Every Monday: at most one wrestler goes online and causes trouble (and now and then a happy one thanks the fans).
static func weekly_update() -> void:
	if GameState.roster.is_empty() or get_open().size() >= MAX_OPEN:
		return
	var order: Array[Wrestler] = GameState.roster.duplicate()
	order.shuffle()
	for w in order:
		if Resistance.is_walked_out(w) or w.retire_on_day >= 0:
			continue
		if randf() < get_chance(w):
			var incident: Dictionary = _create(w)
			if not incident.is_empty():
				return
	# Nobody blew up: a happy star may say something nice.
	for w in order:
		if w.morale >= 75 and w.popularity >= 50 and randf() < 0.05:
			Internet.add_post("social", get_handle(w), "\"Thank you to every single one of you. Best fans in wrestling.\"", w.wrestler_name, 1)
			return


## Picks what they post, builds the incident, and tells the world.
static func _create(w: Wrestler) -> Dictionary:
	var unhappy: bool = w.morale < 45 or w.opinion_of_you < 40
	var target: String = ""
	var kind: String
	var roll: float = randf()
	if unhappy:
		kind = "rant" if roll < 0.5 else ("slam" if roll < 0.8 or w.opinion_of_you >= 45 else "shoot")
	else:
		kind = "callout" if roll < 0.7 else "rant"
	if kind == "callout":
		target = _pick_target(w)
		if target == "":
			kind = "rant"
	var quotes: Array = QUOTES[kind]
	var quote: String = String(quotes[randi() % quotes.size()])
	if kind == "callout":
		quote = quote % target
	var today: int = GameState.get_total_days_elapsed()
	var incident: Dictionary = {
		"id": int(GameState.internet_state.get("next_incident", 1)), "day": today, "date": GameState.get_date_from_total_days(today),
		"wrestler": w.wrestler_name, "kind": kind, "target": target, "text": quote,
		"status": "open", "response": "", "outcome": "", "handled_day": -1,
	}
	GameState.internet_state["next_incident"] = int(incident["id"]) + 1
	GameState.incidents.append(incident)
	while GameState.incidents.size() > 30:
		GameState.incidents.pop_front()
	# The original post starts the incident's thread (see INCIDENT CHAINS above).
	var root: Dictionary = Internet.add_post("social", get_handle(w), quote, w.wrestler_name, -1 if kind != "callout" else 0, {"thread": int(incident["id"])})
	incident["thread_post"] = int(root["id"])
	_fans_react(incident)
	Inbox.post("Roster", "%s is making noise online" % w.wrestler_name,
		"%s %s: %s. It's in the fans' feeds. Decide what to do about it." % [w.wrestler_name, String(KIND_LABELS[kind]).to_lower(), quote],
		"res://ui/screens/internet_screen.tscn", "incident:%d" % int(incident["id"]), "Media Monitoring")
	GameState.incident_raised.emit(incident)
	return incident


## The champion or the biggest name the wrestler isn't: someone worth calling out.
static func _pick_target(w: Wrestler) -> String:
	var candidates: Array[Wrestler] = []
	for other in GameState.roster:
		if other != w and not other.is_injured and not Resistance.is_walked_out(other) and Contracts.get_influence(other) >= Contracts.get_influence(w):
			candidates.append(other)
	if candidates.is_empty():
		return ""
	# The champions first.
	var champions: Array[Wrestler] = []
	for other in candidates:
		if Contracts.is_champion(other):
			champions.append(other)
	var pool: Array[Wrestler] = champions if not champions.is_empty() else candidates
	return pool[randi() % pool.size()].wrestler_name


## Fans have opinions about a wrestler who goes online.
static func _fans_react(incident: Dictionary) -> void:
	var name: String = incident["wrestler"]
	var target: String = incident["target"] if incident["target"] != "" else "the boss"
	var lines: Dictionary = {}
	match incident["kind"]:
		"callout":
			lines = {
				"Mark": {"text": "%s calling out %s?! Book it NOW." % [name, target], "tone": 1},
				"Purist": {"text": "%s vs %s could be a great match. Finally, a reason to care." % [name, target], "tone": 1},
				"Hater": {"text": "%s is all talk and everyone knows it." % name, "tone": -1},
				"Insider": {"text": "Hearing %s's post wasn't cleared with anyone." % name, "tone": 0},
			}
		"rant":
			lines = {
				"Mark": {"text": "Whatever %s's problem is, I hope %s sorts it out." % [name, GameState.promotion.promotion_name], "tone": 0},
				"Hater": {"text": "Even %s can't stand working there. Says it all." % name, "tone": -1},
				"Casual": {"text": "Wait, is %s unhappy? What happened?" % name, "tone": 0},
				"Insider": {"text": "Word is %s has been unhappy for weeks." % name, "tone": -1},
			}
		"slam":
			lines = {
				"Hater": {"text": "%s is right. %s has no idea what it's doing." % [name, GameState.promotion.promotion_name], "tone": -1},
				"Mark": {"text": "How dare %s bury the company that pays them?!" % name, "tone": -1},
				"Old-timer": {"text": "In my day nobody would dare say that in public, %s." % name, "tone": -1},
				"Insider": {"text": "Hearing management is furious about %s's post." % name, "tone": -1},
			}
		"shoot":
			lines = {
				"Insider": {"text": "%s is opening a can of worms. Grab the popcorn." % name, "tone": 0},
				"Hater": {"text": "%s telling the truth about this place for once." % name, "tone": -1},
				"Casual": {"text": "Backstage secrets? Now I'm interested.", "tone": 0},
				"Mark": {"text": "Not cool of %s to air dirty laundry." % name, "tone": -1},
			}
	Internet.fan_reaction(lines, name, -1, 3, _reply_keys(incident))


## The keys that make a post a reply in an incident's thread ({} for an incident made before phase 56).
static func _reply_keys(incident: Dictionary) -> Dictionary:
	if not incident.has("thread_post"):
		return {}
	return {"thread": int(incident["id"]), "reply_to": int(incident["thread_post"])}


# --- Answering ---------------------------------------------------------------------------------------

## The person a storyline could be built with: who they called out, or a suitable opponent. "" if there is nobody.
static func suggest_partner(incident: Dictionary) -> String:
	var w: Wrestler = GameState.get_wrestler_by_name(incident["wrestler"])
	if w == null:
		return ""
	if incident["target"] != "" and GameState.get_wrestler_by_name(incident["target"]) != null:
		return incident["target"]
	var best: String = ""
	var best_score: float = -999.0
	for other in GameState.roster:
		if other == w or other.is_injured or Resistance.is_walked_out(other):
			continue
		var pair: Array[String] = [w.wrestler_name, other.wrestler_name]
		if Storylines.check_can_start("Feud", pair) != "":
			continue
		# A rival of similar standing, preferably on the other side.
		var score: float = -absf(Resistance.get_standing(w) - Resistance.get_standing(other))
		if other.disposition != w.disposition and other.disposition != "Tweener":
			score += 15.0
		if score > best_score:
			best_score = score
			best = other.wrestler_name
	return best


static func get_fine(w: Wrestler) -> int:
	return maxi(w.salary_per_show * FINE_SHOWS, 100)


## The answers on offer: [{"id", "label", "hint", "enabled", "reason"}].
static func get_options(incident: Dictionary) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	var w: Wrestler = GameState.get_wrestler_by_name(incident["wrestler"])
	if w == null:
		return options
	var partner: String = suggest_partner(incident)
	var story_error: String = ""
	if partner == "":
		story_error = "There is nobody suitable to build a feud with (or your storylines are full)."
	else:
		story_error = Storylines.check_can_start("Feud", [w.wrestler_name, partner] as Array[String])
	options.append({
		"id": "storyline", "label": "Channel it into a storyline%s" % (": feud with %s" % partner if partner != "" else ""),
		"hint": "They feel heard and the fans are intrigued: a new Feud starts warm. Uses a storyline slot.",
		"enabled": story_error == "", "reason": story_error,
	})
	options.append({"id": "fine", "label": "Fine them %s" % UITheme.money(get_fine(w)), "hint": "Money for the promotion and the board approves, but they will resent it.", "enabled": true, "reason": ""})
	options.append({"id": "warn", "label": "Official warning (%s so far)" % UITheme.plural(w.warnings, "warning"), "hint": "A small dent to their mood. They will think twice next time.", "enabled": true, "reason": ""})
	options.append({"id": "ignore", "label": "Ignore it", "hint": "Free now. A slam or a shoot embarrasses the board and sponsors, and a shoot leaks to the dirt sheets.", "enabled": true, "reason": ""})
	return options


## Carries out an answer. Returns {"ok": bool, "text": String}.
static func respond(incident: Dictionary, response: String) -> Dictionary:
	if incident["status"] != "open":
		return {"ok": false, "text": "That has already been dealt with."}
	var w: Wrestler = GameState.get_wrestler_by_name(incident["wrestler"])
	var text: String = ""
	if w == null:
		text = "They are no longer with the promotion."
	else:
		var star: bool = Contracts.get_influence(w) >= Resistance.MIN_INFLUENCE
		match response:
			"storyline":
				var partner: String = suggest_partner(incident)
				var pair: Array[String] = [w.wrestler_name, partner]
				var error: String = Storylines.check_can_start("Feud", pair) if partner != "" else "There is nobody to feud with."
				if error != "":
					return {"ok": false, "text": error}
				var story: Storyline = Storylines.start("Feud", pair)
				if story == null:
					return {"ok": false, "text": "The storyline couldn't be started."}
				story.heat = mini(story.heat + 8, 100)
				w.morale = clampi(w.morale + 6, 0, 100)
				Contracts.change_opinion(w, 3)
				var other: Wrestler = GameState.get_wrestler_by_name(partner)
				if other != null:
					other.morale = clampi(other.morale + 2, 0, 100)
				Boardroom.record_boost("fans", 1, "The fans are buzzing about %s's online feud." % w.wrestler_name)
				Internet.fan_reaction({
					"Mark": {"text": "%s vs %s is happening?! Take my money." % [w.wrestler_name, partner], "tone": 1},
					"Purist": {"text": "Turning %s's outburst into a proper feud with %s: smart booking." % [w.wrestler_name, partner], "tone": 1},
				}, w.wrestler_name, 1, 2, _reply_keys(incident))
				text = "You turned it into a feud with %s. %s feels heard." % [partner, w.wrestler_name.split(" ")[0]]
			"fine":
				var amount: int = get_fine(w)
				Finances.record_income("Fines", amount, "Fine - %s" % w.wrestler_name)
				w.morale = clampi(w.morale - int(round(8.0 * (1.5 if star else 1.0))), 0, 100)
				Contracts.change_opinion(w, -int(round(6.0 * (1.5 if star else 1.0))))
				if incident["kind"] == "slam" or incident["kind"] == "shoot":
					Boardroom.record_boost("board", 1, "The board approves of you disciplining %s." % w.wrestler_name)
				Boardroom.record_hit("roster", 1, "The locker room noted %s being fined." % w.wrestler_name)
				text = "%s is fined %s. They are not happy." % [w.wrestler_name, UITheme.money(amount)]
			"warn":
				w.warnings += 1
				w.last_warning_day = GameState.get_total_days_elapsed()
				w.morale = clampi(w.morale - 3, 0, 100)
				Contracts.change_opinion(w, -2)
				text = "%s is given an official warning (%s now)." % [w.wrestler_name, UITheme.plural(w.warnings, "warning")]
			"ignore":
				w.morale = clampi(w.morale + 1, 0, 100)
				text = "You let it slide."
				if incident["kind"] == "slam" or incident["kind"] == "shoot":
					Boardroom.record_hit("board", 1, "The board didn't like %s's online outburst going unanswered." % w.wrestler_name)
					Boardroom.record_hit("sponsors", 1, "Sponsors noticed %s's outburst." % w.wrestler_name)
					text += " The board and the sponsors noticed."
				if incident["kind"] == "shoot":
					Internet.add_post("dirt", "Backstage Whispers", "Sources say: %s has been spilling backstage secrets online, and nobody has stopped them." % w.wrestler_name, w.wrestler_name, -1, {"rumour": false})
			_:
				return {"ok": false, "text": "Unknown answer."}
	incident["status"] = "resolved"
	incident["response"] = response
	incident["outcome"] = text
	incident["handled_day"] = GameState.get_total_days_elapsed()
	return {"ok": true, "text": text}


# --- Time passing ------------------------------------------------------------------------------------

## Every day: an incident left for a week is ignored for you; a younger open one plays out one more beat of its chain.
static func daily_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for incident in get_open():
		if today - int(incident["day"]) >= LEAVE_OPEN_DAYS:
			var result: Dictionary = respond(incident, "ignore")
			if result["ok"]:
				incident["outcome"] = "Left for a week, so it was ignored. " + String(incident["outcome"])
			continue
		_advance_chain(incident, today)


# --- Incident chains (phase 56) -------------------------------------------------------------------------

## One beat of an open incident's chain (see INCIDENT CHAINS at the top): a reply, then the fans taking sides, then escalation.
static func _advance_chain(incident: Dictionary, today: int) -> void:
	if not incident.has("thread_post"):
		return
	var poster: Wrestler = GameState.get_wrestler_by_name(incident["wrestler"])
	if poster == null:
		return
	var age: int = today - int(incident["day"])
	var responder: Wrestler = GameState.get_wrestler_by_name(String(incident.get("responder", "")))
	if responder == null and not bool(incident.get("no_reply", false)) and age >= REPLY_AFTER_DAYS:
		_post_reply(incident, poster, today)
		return
	if responder != null and not bool(incident.get("sides_taken", false)) and today > int(incident.get("reply_day", today)):
		_fans_take_sides(incident, poster, responder)
		return
	if not bool(incident.get("escalated", false)) and age >= ESCALATE_AFTER_DAYS:
		_escalate(incident, poster, responder)


## Someone answers the post: the wrestler called out (firing back, or laughing it off with a friend), or else whoever on the roster feels
## most strongly about the poster (a friend backs them, someone who dislikes them piles on). Nobody with strong feelings: nobody answers.
static func _post_reply(incident: Dictionary, poster: Wrestler, today: int) -> void:
	var responder: Wrestler = null
	var called_out: bool = String(incident["target"]) != ""
	if called_out:
		responder = GameState.get_wrestler_by_name(incident["target"])
	if responder == null:
		called_out = false
		var strongest: int = 0
		for other in GameState.roster:
			if other == poster or Resistance.is_walked_out(other):
				continue
			var feeling: int = absi(Relationships.get_bond(other, poster.wrestler_name))
			if feeling >= Relationships.FRIEND and feeling > strongest:
				strongest = feeling
				responder = other
	if responder == null:
		incident["no_reply"] = true
		return
	var bond: int = Relationships.get_bond(responder, poster.wrestler_name)
	var style: String
	if called_out:
		style = "laugh_off" if bond >= Relationships.FRIEND else "fire_back"
	else:
		style = "support" if bond >= Relationships.FRIEND else "pile_on"
	var hostile: bool = style == "fire_back" or style == "pile_on"
	var lines: Array = REPLIES[style]
	var text: String = String(lines[randi() % lines.size()]) % poster.wrestler_name
	var keys: Dictionary = _reply_keys(incident)
	Internet.add_post("social", get_handle(responder), text, poster.wrestler_name, -1 if hostile else 1, keys)
	Relationships.change(poster, responder, -5 if hostile else 2, "an online exchange")
	incident["responder"] = responder.wrestler_name
	incident["hostile"] = hostile
	incident["reply_day"] = today


## The day after a reply the fans pick a side (the more popular one tends to win them over); the side more of them back gains a point of
## popularity and the other loses one.
static func _fans_take_sides(incident: Dictionary, poster: Wrestler, responder: Wrestler) -> void:
	incident["sides_taken"] = true
	var backing: Dictionary = {poster.wrestler_name: 0, responder.wrestler_name: 0}
	var poster_weight: float = 10.0 + poster.popularity
	var responder_weight: float = 10.0 + responder.popularity
	var keys: Dictionary = _reply_keys(incident)
	for i in range(randi_range(2, 4)):
		var backs_poster: bool = randf() * (poster_weight + responder_weight) < poster_weight
		var backed: Wrestler = poster if backs_poster else responder
		var other: Wrestler = responder if backs_poster else poster
		backing[backed.wrestler_name] = int(backing[backed.wrestler_name]) + 1
		var fan_type: String = Internet.FAN_TYPES[randi() % Internet.FAN_TYPES.size()]
		var handles: Array = Internet.FAN_HANDLES[fan_type]
		var text: String = SIDE_LINES[randi() % SIDE_LINES.size()].format({"backed": backed.wrestler_name, "other": other.wrestler_name})
		var extra: Dictionary = keys.duplicate()
		extra["type"] = fan_type
		extra["backs"] = backed.wrestler_name
		var post: Dictionary = Internet.add_post("fan", handles[randi() % handles.size()], text, poster.wrestler_name, 0, extra)
		Internet._gen_votes(post, 0)
	incident["backing"] = backing
	var poster_fans: int = int(backing[poster.wrestler_name])
	var responder_fans: int = int(backing[responder.wrestler_name])
	if poster_fans != responder_fans:
		var winner: Wrestler = poster if poster_fans > responder_fans else responder
		var loser: Wrestler = responder if winner == poster else poster
		winner.popularity = clampi(winner.popularity + 1, 0, 100)
		loser.popularity = clampi(loser.popularity - 1, 0, 100)


## Left unanswered too long: a hostile exchange spills over backstage (their bond drops, an Insider hears about it and - with discipline
## incidents on and room for one - a Discipline "brawl" is raised); an unanswered slam or shoot is picked up by the dirt sheets.
static func _escalate(incident: Dictionary, poster: Wrestler, responder: Wrestler) -> void:
	incident["escalated"] = true
	var keys: Dictionary = _reply_keys(incident)
	if responder != null and bool(incident.get("hostile", false)):
		Relationships.change(poster, responder, -10, "an online spat that went backstage")
		var extra: Dictionary = keys.duplicate()
		extra["type"] = "Insider"
		var handles: Array = Internet.FAN_HANDLES["Insider"]
		Internet.add_post("fan", handles[randi() % handles.size()], "Hearing %s and %s had to be separated backstage after their online spat." % [poster.wrestler_name, responder.wrestler_name], poster.wrestler_name, -1, extra)
		if Settings.get_value("discipline_incidents") and Discipline.get_open().size() < Discipline.MAX_OPEN:
			Discipline._create("brawl", poster, responder.wrestler_name, "%s and %s's online spat spilled over into a backstage brawl." % [poster.wrestler_name, responder.wrestler_name])
	elif incident["kind"] == "slam" or incident["kind"] == "shoot":
		var extra: Dictionary = keys.duplicate()
		extra["rumour"] = false
		Internet.add_post("dirt", "The Mat Insider", "EXCLUSIVE: %s's online outburst is still up days later, and nobody at %s has said a word." % [poster.wrestler_name, GameState.promotion.promotion_name], poster.wrestler_name, -1, extra)


## A short read on how an incident's thread has gone, for the Internet screen ("" if it hasn't gone anywhere yet).
static func describe_chain(incident: Dictionary) -> String:
	var bits: Array[String] = []
	var responder: String = String(incident.get("responder", ""))
	if responder != "":
		bits.append("%s %s" % [responder, "fired back" if bool(incident.get("hostile", false)) else "answered"])
	var backing: Dictionary = incident.get("backing", {})
	if not backing.is_empty():
		var parts: Array[String] = []
		for backed_name in backing:
			parts.append("%s %d" % [backed_name, int(backing[backed_name])])
		bits.append("fans backing " + " / ".join(parts))
	if bool(incident.get("escalated", false)):
		bits.append("it has escalated")
	return ", ".join(bits)


## Every month: warnings fade.
static func monthly_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for w in GameState.roster:
		if w.warnings > 0 and today - w.last_warning_day >= WARNING_FADE_DAYS:
			w.warnings -= 1
			w.last_warning_day = today
