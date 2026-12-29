extends RefCounted
class_name Media

## MEDIA APPEARANCES - pure logic, no UI. Outside the ring, the media want your wrestlers: talk shows, podcasts, magazine covers, charity events, video game licences.
## An OFFER (GameState.media, newest last) is a Dictionary:
##   {"id", "kind" (a key of KINDS), "outlet", "status" ("offer", "booked", "done", "cancelled", "declined" or "expired"), "offered_day", "expires_day",
##    "fee" (what the outlet pays you), "wrestler" (who you sent, or ""), "happens_day" (-1 until booked), "result": {} (filled in when it happens:
##    {"verdict" ("Great", "Good", "Flat", "Disaster"), "income", "popularity", "text"})}
## - OFFERS arrive on the 1st of each month (up to MAX_OPEN open at a time) and lapse after OFFER_DAYS; the fee scales with the size of the promotion.
## - You SEND one wrestler (book): they need the popularity the outlet wants, must be fit and free, and it happens LEAD_DAYS later (daily_update).
## - THE RESULT depends on the wrestler (mic skills, charisma, composure, morale) and a little luck; a loose cannon can have a DISASTER (they say
##   something on air): popularity and sponsors drop and the dirt sheets have it. A great one lifts the wrestler, the fans and the sponsors. If the wrestler
##   is hurt or gone by the day, it falls through and the sponsors mind.
## A wrestler can only do one of each kind every 90 days (a video game every year).
##
## POST-SHOW MEDIA SCRUMS (phase 79 - see the section further down): after a PPV, a flagship show or a TV episode with a title change,
## the booker can face the dirt sheets. Three questions (about a dirty finish, a title change or upset, an injury, a star left off the
## card or a disgruntled worker), three answers each (Candid / Diplomatic / Confrontational / Deflect); each answer moves the fan segments,
## the morale of whoever it was about, and sometimes baits a rival into answering back. The soundbites run in the next Monday's dirt sheets
## (Internet._collect_stories) and the Fan Feed, and the most memorable goes in the booker's journal. Held once per show, stored on
## Show.report["scrum"]; the recent soundbites live in GameState.media_state["soundbites"].

const OFFER_DAYS: int = 28
const LEAD_DAYS: int = 7
const MAX_OPEN: int = 4
const MAX_KEPT: int = 40
const KINDS: Dictionary = {
	"Morning Show": {"min_pop": 40, "fee": 0.9, "reach": 4, "risk": 0.10, "cooldown": 90, "outlets": ["Good Morning Metro", "Sunrise Live", "The Daily Couch"],
		"blurb": "A friendly chat on breakfast TV. Reaches casual fans; safe if they keep their cool."},
	"Podcast": {"min_pop": 25, "fee": 0.3, "reach": 3, "risk": 0.20, "cooldown": 90, "outlets": ["Mat Talk Radio", "The Squared Circle Pod", "Shoot the Breeze"],
		"blurb": "A long, loose conversation. Great for a talker, dangerous for a loose cannon."},
	"Magazine Cover": {"min_pop": 55, "fee": 1.2, "reach": 5, "risk": 0.04, "cooldown": 90, "outlets": ["Pro Wrestling Monthly", "Ring Life", "Sports & Slams"],
		"blurb": "A cover shoot and an interview. Pays well and lifts a wrestler's name."},
	"Charity Event": {"min_pop": 20, "fee": 0.0, "reach": 2, "risk": 0.02, "cooldown": 90, "outlets": ["Children's Hospital Appeal", "Food Bank Gala", "Toys For Tots Drive"],
		"blurb": "No fee, but the fans and the sponsors love it."},
	"Video Game": {"min_pop": 65, "fee": 3.0, "reach": 6, "risk": 0.0, "cooldown": 360, "outlets": ["Slam City Studios", "Turnbuckle Interactive", "Pinfall Games"],
		"blurb": "Motion capture and a likeness deal for a wrestling video game. Big money for a proper star."},
}


# --- Reading -------------------------------------------------------------------------------------------------

static func _next_id() -> int:
	var id: int = int(GameState.media_state.get("next_id", 1))
	GameState.media_state["next_id"] = id + 1
	return id


static func get_open() -> Array[Dictionary]:
	return _with_status("offer")


static func get_booked() -> Array[Dictionary]:
	return _with_status("booked")


## Appearances that have happened (newest first).
static func get_history() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for i in range(GameState.media.size() - 1, -1, -1):
		if ["done", "cancelled"].has(GameState.media[i]["status"]):
			found.append(GameState.media[i])
	return found


static func _with_status(status: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for offer in GameState.media:
		if offer["status"] == status:
			found.append(offer)
	return found


static func get_info(offer: Dictionary) -> Dictionary:
	return KINDS[offer["kind"]]


## How well this wrestler would do in front of the cameras, 0-1: mic skills, charisma, composure and morale.
static func get_suitability(w: Wrestler) -> float:
	return (w.mic_skills * 0.3 + w.charisma * 0.3 + w.composure * 0.2 + w.morale * 0.2) / 100.0


static func get_suitability_word(w: Wrestler) -> String:
	var s: float = get_suitability(w)
	if s >= 0.75:
		return "A natural"
	if s >= 0.6:
		return "Comfortable"
	if s >= 0.45:
		return "Awkward"
	return "A liability"


## "" or why this wrestler can't take this offer.
static func check_can_send(offer: Dictionary, w: Wrestler) -> String:
	if offer["status"] != "offer":
		return "That offer is no longer open."
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	var info: Dictionary = get_info(offer)
	if w.popularity < int(info["min_pop"]):
		return "%s isn't well enough known for this." % w.wrestler_name
	if w.is_injured:
		return "%s is injured." % w.wrestler_name
	if w.is_resting:
		return "%s is resting." % w.wrestler_name
	if Resistance.is_walked_out(w):
		return "%s has walked out." % w.wrestler_name
	if Alignment.is_repackaging(w):
		return "%s is being repackaged." % w.wrestler_name
	var today: int = GameState.get_total_days_elapsed()
	for other in GameState.media:
		if other["wrestler"] != w.wrestler_name:
			continue
		if other["status"] == "booked":
			return "%s already has an appearance booked." % w.wrestler_name
		if other["status"] == "done" and other["kind"] == offer["kind"] and today - int(other["happens_day"]) < int(info["cooldown"]):
			return "%s did a %s recently." % [w.wrestler_name, String(offer["kind"]).to_lower()]
	return ""


## The wrestlers who could take an offer, best suited first: [{"wrestler": Wrestler, "problem": String}] (problem "" = fine).
static func get_candidates(offer: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for w in GameState.roster:
		found.append({"wrestler": w, "problem": check_can_send(offer, w)})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a["problem"] == "") != (b["problem"] == ""):
			return a["problem"] == ""
		return get_suitability(a["wrestler"]) > get_suitability(b["wrestler"]))
	return found


# --- Sending someone ----------------------------------------------------------------------------------------------

static func book(offer: Dictionary, w: Wrestler) -> String:
	var problem: String = check_can_send(offer, w)
	if problem != "":
		return problem
	offer["status"] = "booked"
	offer["wrestler"] = w.wrestler_name
	offer["happens_day"] = GameState.get_total_days_elapsed() + LEAD_DAYS
	return ""


static func decline(offer: Dictionary) -> void:
	if offer["status"] == "offer":
		offer["status"] = "declined"


## Takes a booked appearance off (the wrestler is not sent); the outlet is a little put out.
static func cancel(offer: Dictionary) -> void:
	if offer["status"] == "booked":
		offer["status"] = "cancelled"
		offer["result"] = {"verdict": "Cancelled", "income": 0, "popularity": 0, "text": "You pulled %s out of the %s." % [offer["wrestler"], String(offer["kind"]).to_lower()]}
		Boardroom.record_hit("sponsors", 1, "You pulled a wrestler out of a media appearance.")


# --- Time passing -------------------------------------------------------------------------------------------------

## Every 1st of the month: one or two new offers (up to MAX_OPEN), for kinds the roster could actually fill.
static func monthly_update() -> void:
	if GameState.promotion == null or GameState.roster.is_empty():
		return
	var today: int = GameState.get_total_days_elapsed()
	var count: int = randi_range(1, 2)
	if GameState.promotion.tier == "Independent":
		count = 1
	for i in range(count):
		if get_open().size() >= MAX_OPEN:
			break
		var kind: String = _pick_kind()
		if kind == "":
			break
		var info: Dictionary = KINDS[kind]
		var outlets: Array = info["outlets"]
		var offer: Dictionary = {
			"id": _next_id(), "kind": kind, "outlet": outlets[randi() % outlets.size()], "status": "offer", "offered_day": today, "expires_day": today + OFFER_DAYS,
			"fee": int(round(Production.get_unit() * float(info["fee"]) * randf_range(0.8, 1.2) / 10.0)) * 10, "wrestler": "", "happens_day": -1, "result": {},
		}
		GameState.media.append(offer)
		_trim()
		Inbox.post("Talent", "%s wants one of your wrestlers" % offer["outlet"],
			"%s (%s) would like one of your wrestlers%s. It has to be answered within %s. See the Media tab of the Internet screen." % [
				offer["outlet"], String(offer["kind"]).to_lower(), (" and would pay %s" % UITheme.money(int(offer["fee"]))) if int(offer["fee"]) > 0 else " for charity", UITheme.plural(OFFER_DAYS, "day")],
			"res://ui/screens/internet_screen.tscn", "media_offer:%d" % int(offer["id"]))


## A kind of offer somebody on the roster is well known enough to do.
static func _pick_kind() -> String:
	var top: int = 0
	for w in GameState.roster:
		top = maxi(top, w.popularity)
	var options: Array[String] = []
	for kind in KINDS:
		if int(KINDS[kind]["min_pop"]) <= top:
			options.append(kind)
	if options.is_empty():
		return ""
	return options[randi() % options.size()]


## Every day: offers lapse, and booked appearances happen on their day.
static func daily_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for offer in GameState.media.duplicate():
		if offer["status"] == "offer" and today > int(offer["expires_day"]):
			offer["status"] = "expired"
		elif offer["status"] == "booked" and today >= int(offer["happens_day"]):
			resolve(offer)


static func _trim() -> void:
	# Keep the open and booked ones; drop the oldest finished ones past MAX_KEPT.
	while GameState.media.size() > MAX_KEPT:
		var dropped: bool = false
		for i in range(GameState.media.size()):
			if not ["offer", "booked"].has(GameState.media[i]["status"]):
				GameState.media.remove_at(i)
				dropped = true
				break
		if not dropped:
			break


## A booked appearance happens.
static func resolve(offer: Dictionary) -> void:
	var w: Wrestler = GameState.get_wrestler_by_name(String(offer["wrestler"]))
	var info: Dictionary = get_info(offer)
	if w == null or w.is_injured or Resistance.is_walked_out(w):
		offer["status"] = "cancelled"
		offer["result"] = {"verdict": "Cancelled", "income": 0, "popularity": 0, "text": "%s couldn't make it, and %s were not impressed." % [offer["wrestler"], offer["outlet"]]}
		Boardroom.record_hit("sponsors", 2, "%s let down a media outlet." % offer["wrestler"])
		Inbox.post("Talent", "%s appearance fell through" % offer["outlet"], String(offer["result"]["text"]), "res://ui/screens/internet_screen.tscn", "media_result:%d" % int(offer["id"]))
		return
	var quality: float = get_suitability(w) + randf_range(-0.15, 0.15)
	var disaster_chance: float = float(info["risk"]) * clampf(1.5 - w.composure / 100.0, 0.5, 1.5)
	var verdict: String = "Flat"
	if randf() < disaster_chance:
		verdict = "Disaster"
	elif quality >= 0.75:
		verdict = "Great"
	elif quality >= 0.5:
		verdict = "Good"
	var reach: int = int(info["reach"])
	var gain: int = 0
	var income: int = 0
	var text: String = ""
	match verdict:
		"Great":
			gain = reach
			income = int(offer["fee"])
			Boardroom.record_boost("fans", 1, "%s starred on %s." % [w.wrestler_name, offer["outlet"]])
			if offer["kind"] == "Charity Event" or offer["kind"] == "Magazine Cover":
				Boardroom.record_boost("sponsors", 2, "%s was a hit on %s." % [w.wrestler_name, offer["outlet"]])
			text = "%s was brilliant on %s (%s). Fans loved it." % [w.wrestler_name, offer["outlet"], String(offer["kind"]).to_lower()]
		"Good":
			gain = int(ceil(reach / 2.0))
			income = int(offer["fee"])
			text = "%s did a solid job on %s." % [w.wrestler_name, offer["outlet"]]
		"Flat":
			gain = 1 if reach >= 3 else 0
			income = int(round(int(offer["fee"]) * 0.5))
			text = "%s was nervous and stiff on %s. Nobody will remember it, and %s only paid half." % [w.wrestler_name, offer["outlet"], offer["outlet"]]
		"Disaster":
			gain = -4
			text = "%s went off script on %s and said things nobody at %s wanted said. The clip is everywhere." % [w.wrestler_name, offer["outlet"], GameState.promotion.promotion_name]
			w.morale = clampi(w.morale - 5, 0, 100)
			Boardroom.record_hit("sponsors", 3, "%s embarrassed the promotion on %s." % [w.wrestler_name, offer["outlet"]])
			Internet.add_post("dirt", "Ringside Report", "%s went rogue on %s: 'That is not the kind of thing you say in public.'" % [w.wrestler_name, offer["outlet"]], w.wrestler_name, -1)
	w.popularity = clampi(w.popularity + gain, 0, 100)
	if income > 0:
		Finances.record_income("Appearances", income, "%s on %s" % [w.wrestler_name, offer["outlet"]])
	elif offer["kind"] == "Charity Event" and verdict != "Disaster":
		Boardroom.record_boost("sponsors", 2, "%s helped at a charity event." % w.wrestler_name)
		Boardroom.record_boost("fans", 1, "%s gave their time to charity." % w.wrestler_name)
	offer["status"] = "done"
	offer["result"] = {"verdict": verdict, "income": income, "popularity": gain, "text": text}
	Inbox.post("Talent", "%s: %s" % [offer["outlet"], verdict], text + (" It earned %s." % UITheme.money(income) if income > 0 else ""), "res://ui/screens/internet_screen.tscn", "media_result:%d" % int(offer["id"]))


# --- Post-show media scrums (phase 79) -----------------------------------------------------------------------------

## The dirt sheets that turn up, in the order they get a question in.
const SCRUM_OUTLETS: Array[String] = ["Ringside Report", "The Mat Insider", "Backstage Whispers"]
const SCRUM_QUESTIONS: int = 3
## A scrum is held straight after the show: up to this many days after it ran.
const SCRUM_WINDOW_DAYS: int = 1
## An upset: the winner's popularity at least this far under the loser's.
const UPSET_GAP: int = 15
## A star left off the card is someone at least this popular.
const LEFT_OFF_POPULARITY: int = 60
## A disgruntled worker: morale under this, with influence enough for the press to care (Contracts.get_influence).
const DISGRUNTLED_MORALE: int = 35
const DISGRUNTLED_INFLUENCE: int = 45
## Fan-segment moves towards the fans who share the booker's style (Career.get_style_segments) count this much more.
const STYLE_TRUST: float = 1.5
const SOUNDBITES_KEPT: int = 20
## Stance -> the label on its button.
const STANCES: Dictionary = {"candid": "Candid", "diplomatic": "Diplomatic", "confrontational": "Confrontational", "deflect": "Deflect"}

## The questions by topic, each with its three answers. {placeholders} are filled from the topic's context (_fill). An answer's effects:
## fan segment ids -> mood points; "subject" / "other" -> morale for the person asked about (and the second person, e.g. the old
## champion); "opinion" -> the subject's opinion of you; "roster" -> locker-room confidence points; "bait" -> the chance a rival answers
## back in public; "note" -> the feedback line.
const SCRUM_TOPICS: Dictionary = {
	"finish": {
		"question": "{match} ended with a {finish}. People paid for a decisive result - why go that way?",
		"answers": [
			{"stance": "candid", "text": "It protects {subject}. That story isn't finished, and I wasn't going to waste it.", "online": 2, "hardcore": -1, "subject": 3,
				"note": "Online buzz surged: the smart fans respected the honesty about protecting {subject}."},
			{"stance": "diplomatic", "text": "Every finish serves the story. Stay tuned - there's a lot more to come.", "casual": 1, "online": -1,
				"note": "Casual viewers are intrigued; the dirt-sheet readers rolled their eyes."},
			{"stance": "confrontational", "text": "If you hated that finish, the heels did their job. Go watch someone else's show if you want it tidy.", "hardcore": 2, "online": -2, "families": -1, "bait": 0.5,
				"note": "Hardcore fans loved the fire; online fans called it arrogant."},
		],
	},
	"title": {
		"question": "{subject} is the new {title} champion. Was that always the plan, or a reaction to {other}?",
		"answers": [
			{"stance": "candid", "text": "{subject} earned it the hard way, and {other} is a pro who understood the moment.", "online": 1, "subject": 2, "other": 3,
				"note": "The locker room appreciated the credit you gave {other}."},
			{"stance": "diplomatic", "text": "Champions are built over months. Tonight was simply the right night.", "casual": 2, "families": 1,
				"note": "The casual audience bought it - a new champion to tune in for."},
			{"stance": "deflect", "text": "You'll have to watch next week to find out.", "casual": 1, "online": -2,
				"note": "Fans are skeptical of your explanation."},
		],
	},
	"upset": {
		"question": "Nobody saw {subject} beating {other}. Is {other} being punished?",
		"answers": [
			{"stance": "candid", "text": "Nobody is being punished. {subject} earned that win, full stop.", "online": 2, "subject": 3,
				"note": "Online buzz surged around {subject}."},
			{"stance": "diplomatic", "text": "{other} is as important to us as anyone. Upsets happen - that's why we watch.", "casual": 1, "other": 3,
				"note": "{other} appreciated you standing up for them."},
			{"stance": "confrontational", "text": "Ask {other} why they lost. I don't hand out wins.", "hardcore": 1, "online": -1, "other": -6,
				"note": "{other} is fuming about being hung out to dry in public."},
		],
	},
	"injury": {
		"question": "{subject} was hurt tonight ({injury}). Are you working your talent too hard?",
		"answers": [
			{"stance": "candid", "text": "We'll look at the schedule. {subject}'s health comes before any match.", "families": 2, "online": 1, "subject": 4, "roster": 1,
				"note": "The locker room appreciated your defence of {subject}.", "memorable": true},
			{"stance": "diplomatic", "text": "It's a contact sport, and our medical team is the best in the business.", "casual": 1,
				"note": "A safe answer. Nobody will remember it."},
			{"stance": "deflect", "text": "Injuries happen. Next question.", "families": -2, "online": -1, "subject": -4, "roster": -1,
				"note": "Fans thought you sounded cold, and the locker room noticed."},
		],
	},
	"left_off": {
		"question": "{subject} wasn't on the card tonight. Is there trouble backstage?",
		"answers": [
			{"stance": "candid", "text": "{subject} and I have things to work out, and we will.", "online": 2, "subject": 2,
				"note": "Online fans liked the straight answer."},
			{"stance": "diplomatic", "text": "{subject} is a huge part of our plans. Nothing to see here.", "casual": 1, "online": -1, "subject": 3,
				"note": "{subject} appreciated the public vote of confidence."},
			{"stance": "confrontational", "text": "Nobody is bigger than this company. Not {subject}, not anybody.", "hardcore": 1, "subject": -8, "opinion": -5, "bait": 0.35,
				"note": "{subject} is fuming - and the rivals heard every word.", "memorable": true},
		],
	},
	"disgruntled": {
		"question": "We hear {subject} is unhappy with how they're being used. Any truth in that?",
		"answers": [
			{"stance": "candid", "text": "{subject} wants more, and I respect that. We're talking.", "online": 2, "subject": 4,
				"note": "The locker room appreciated your defence of {subject}."},
			{"stance": "deflect", "text": "I don't comment on locker-room gossip.", "online": -1,
				"note": "Fans are skeptical of your explanation."},
			{"stance": "confrontational", "text": "If {subject} is unhappy, the door is right there.", "hardcore": 1, "families": -1, "subject": -8, "opinion": -6, "bait": 0.5,
				"note": "{subject} is fuming, and the rival promotions are circling.", "memorable": true},
		],
	},
	"night": {
		"question": "{show} is done. How would you sum it up, in your own words?",
		"answers": [
			{"stance": "candid", "text": "{verdict}", "online": 1,
				"note": "Online fans liked a booker who calls it as it is."},
			{"stance": "diplomatic", "text": "I'm proud of everyone who worked tonight.", "casual": 1, "roster": 1,
				"note": "The locker room appreciated the thanks."},
			{"stance": "confrontational", "text": "Best show in the business. Show me anyone doing it better.", "hardcore": 1, "online": -1, "bait": 0.5,
				"note": "Big talk - and the rivals will have heard it.", "memorable": true},
		],
	},
}


## "" if a scrum can be held after this show, or why not: it has run, it is a PPV, a flagship or a TV episode where a title changed
## hands, it hasn't had one, it is within SCRUM_WINDOW_DAYS of running, and a taping has aired.
static func check_can_hold_scrum(show: Show) -> String:
	if show == null or not show.is_completed or show.is_cancelled or show.report.is_empty():
		return "The show hasn't been run."
	if show.report.has("scrum"):
		return "You have already faced the press about %s." % show.show_name
	if not is_scrum_show(show):
		return "The press only turns up after a PPV, a flagship show or a big TV night."
	if show.broadcast_pending:
		return "The taping hasn't aired yet - facing the press now would spoil it."
	var ran_day: int = show.taped_day if show.is_taped and show.taped_day >= 0 else show.scheduled_total_days
	if GameState.get_total_days_elapsed() - ran_day > SCRUM_WINDOW_DAYS:
		return "The press has moved on."
	return ""


## A show the press cares about: a PPV, a flagship, or a TV episode with a title change.
static func is_scrum_show(show: Show) -> bool:
	if show.show_type == "PPV" or show.is_flagship:
		return true
	if show.show_type == "TV Show":
		for match_data in show.matches:
			if bool(match_data.get("title_change", false)):
				return true
	return false


## Starts the scrum (marks it held, so it only happens once) and returns its questions: [{"topic", "outlet", "question", "subject",
## "answers": [{"index", "stance", "label", "text"}]}].
static func begin_scrum(show: Show) -> Array[Dictionary]:
	var topics: Array[Dictionary] = _find_scrum_topics(show)
	var questions: Array[Dictionary] = []
	for i in range(mini(topics.size(), SCRUM_QUESTIONS)):
		var context: Dictionary = topics[i]
		var topic: Dictionary = SCRUM_TOPICS[context["topic"]]
		var answers: Array[Dictionary] = []
		for a in range((topic["answers"] as Array).size()):
			var answer: Dictionary = topic["answers"][a]
			answers.append({"index": a, "stance": answer["stance"], "label": STANCES[answer["stance"]], "text": _fill(String(answer["text"]), context)})
		questions.append({"topic": context["topic"], "outlet": SCRUM_OUTLETS[i % SCRUM_OUTLETS.size()], "question": _fill(String(topic["question"]), context),
			"subject": String(context.get("subject", "")), "other": String(context.get("other", "")), "context": context, "answers": answers})
	show.report["scrum"] = {"day": GameState.get_total_days_elapsed(), "answers": [], "summary": []}
	return questions


## What the press wants to ask about, most newsworthy first, topped up with a general question so there are always SCRUM_QUESTIONS.
static func _find_scrum_topics(show: Show) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var on_card: Array[String] = []
	var finish_topic: Dictionary = {}
	var title_topic: Dictionary = {}
	var upset_topic: Dictionary = {}
	var injury_topic: Dictionary = {}
	for match_data in show.matches:
		var result: String = String(match_data.get("result", ""))
		if result == "" or result.begins_with("Match cancelled"):
			continue
		on_card.append_array(MatchTypes.get_participants(match_data))
		var sides: Array = match_data["sides"]
		var winner_side: int = int(match_data["winner_side"])
		if MatchTypes.is_draw(match_data) or winner_side < 0 or winner_side >= sides.size():
			continue
		var winners: Array = sides[winner_side]
		var losers: Array = []
		for i in range(sides.size()):
			if i != winner_side:
				losers.append_array(sides[i])
		if winners.is_empty() or losers.is_empty():
			continue
		var finish: String = MatchTypes.get_match_finish(match_data)
		if finish_topic.is_empty() and not MatchTypes.is_clean_finish(finish):
			finish_topic = {"topic": "finish", "match": MatchTypes.describe_match(match_data), "finish": finish.to_lower(), "subject": String(losers[0]), "other": String(winners[0])}
		if title_topic.is_empty() and bool(match_data.get("title_change", false)):
			title_topic = {"topic": "title", "title": String(match_data.get("title_name", "")), "subject": MatchTypes.join_names(winners), "other": MatchTypes.join_names(losers)}
		elif upset_topic.is_empty() and _popularity(winners) + UPSET_GAP <= _popularity(losers):
			upset_topic = {"topic": "upset", "subject": String(winners[0]), "other": String(losers[0])}
		if injury_topic.is_empty() and not (match_data.get("injuries", []) as Array).is_empty():
			var hurt: Dictionary = match_data["injuries"][0]
			injury_topic = {"topic": "injury", "subject": String(hurt["name"]), "injury": String(hurt.get("injury", "")) if String(hurt.get("injury", "")) != "" else "an injury"}
	for segment in show.segments:
		for segment_name in segment.get("wrestlers", []):
			on_card.append(String(segment_name))
	for topic in [finish_topic, title_topic, upset_topic, injury_topic]:
		if not topic.is_empty():
			found.append(topic)
	# A star left off the card (on the show's brand, fit and working), else a disgruntled worker.
	var left_off: Wrestler = null
	var disgruntled: Wrestler = null
	for w in GameState.roster:
		if on_card.has(w.wrestler_name) or w.is_injured or Resistance.is_walked_out(w):
			continue
		if show.brand != "Unassigned" and show.brand != "" and w.brand != "" and w.brand != show.brand:
			continue
		if w.popularity >= LEFT_OFF_POPULARITY and (left_off == null or w.popularity > left_off.popularity):
			left_off = w
		if w.morale < DISGRUNTLED_MORALE and Contracts.get_influence(w) >= DISGRUNTLED_INFLUENCE and (disgruntled == null or w.morale < disgruntled.morale):
			disgruntled = w
	if left_off != null:
		found.append({"topic": "left_off", "subject": left_off.wrestler_name})
	elif disgruntled != null:
		found.append({"topic": "disgruntled", "subject": disgruntled.wrestler_name})
	if found.size() < SCRUM_QUESTIONS:
		var verdict: String = "Honestly? Not our best night. We'll be better." if show.stars < 2.75 else ("One of the best nights this company has had." if show.stars >= 3.75 else "A solid night's work, with things to tighten up.")
		found.append({"topic": "night", "show": show.show_name, "verdict": verdict})
	# Still short (a quiet night): a second general question is fine - the press asks about the disgruntled too if they can.
	if found.size() < SCRUM_QUESTIONS and disgruntled != null and left_off != null:
		found.append({"topic": "disgruntled", "subject": disgruntled.wrestler_name})
	return found


static func _popularity(names: Array) -> int:
	var best: int = 0
	for name_text in names:
		var w: Wrestler = GameState.get_wrestler_by_name(String(name_text))
		if w != null:
			best = maxi(best, w.popularity)
	return best


static func _fill(text: String, context: Dictionary) -> String:
	var values: Dictionary = {"promo": GameState.promotion.promotion_name if GameState.promotion != null else "the promotion"}
	for key in context:
		values[key] = str(context[key])
	return text.format(values)


## The booker answers `question` (from begin_scrum) with its answer `index`: the fans, the people it was about and maybe a rival react.
## Returns {"note" (the feedback line), "changes" (["Online +2", ...]), "tone" (1 good, 0 mixed, -1 bad), "rival" (a rival's reply, or "")}.
static func answer_scrum(show: Show, question: Dictionary, index: int) -> Dictionary:
	var topic: Dictionary = SCRUM_TOPICS[question["topic"]]
	var answer: Dictionary = topic["answers"][clampi(index, 0, (topic["answers"] as Array).size() - 1)]
	var context: Dictionary = question["context"]
	var quote: String = _fill(String(answer["text"]), context)
	var changes: Array[String] = []
	var total: int = 0
	var style_segments: Array = Career.get_style_segments()
	for id in FanSegments.SEGMENTS:
		var points: float = float(answer.get(id, 0))
		# The fans who share the booker's style take their word for it (Career.get_style_segments).
		if points > 0.0 and style_segments.has(id):
			points *= STYLE_TRUST
		if points == 0.0:
			continue
		var change: int = FanSegments.nudge(id, points, "%s: \"%s\" (the booker after %s)" % [FanSegments.segment_name(id), quote, show.show_name])
		if change != 0:
			changes.append("%s %+d" % [String(FanSegments.INFO[id]["short"]), change])
			total += change
	for key in ["subject", "other"]:
		var delta: int = int(answer.get(key, 0))
		var w: Wrestler = GameState.get_wrestler_by_name(String(context.get(key, "")))
		if delta == 0 or w == null:
			continue
		w.morale = clampi(w.morale + delta, 0, 100)
		changes.append("%s morale %+d" % [w.wrestler_name, delta])
		if key == "subject" and int(answer.get("opinion", 0)) != 0:
			Contracts.change_opinion(w, int(answer["opinion"]))
	var roster: int = int(answer.get("roster", 0))
	if roster > 0:
		Boardroom.record_boost("roster", roster, "The locker room liked what you told the press after %s." % show.show_name)
	elif roster < 0:
		Boardroom.record_hit("roster", -roster, "The locker room didn't like what you told the press after %s." % show.show_name)
	var rival_reply: String = ""
	if randf() < float(answer.get("bait", 0.0)):
		rival_reply = _rival_responds(show, quote)
	var tone: int = 1 if total > 0 else (-1 if total < 0 else 0)
	var soundbite: Dictionary = {"day": GameState.get_total_days_elapsed(), "show": show.show_name, "outlet": question["outlet"], "quote": quote,
		"stance": answer["stance"], "subject": String(context.get("subject", "")), "tone": tone, "memorable": bool(answer.get("memorable", false)) or absi(total) >= 3}
	(show.report["scrum"]["answers"] as Array).append(soundbite)
	var note: String = _fill(String(answer["note"]), context)
	(show.report["scrum"]["summary"] as Array).append(note)
	var soundbites: Array = GameState.media_state.get("soundbites", [])
	soundbites.append(soundbite)
	while soundbites.size() > SOUNDBITES_KEPT:
		soundbites.pop_front()
	GameState.media_state["soundbites"] = soundbites
	return {"note": note, "changes": changes, "tone": tone, "rival": rival_reply, "quote": quote}


## A rival takes the bait and answers back in public: the strongest rival still in business, in its log and the dirt sheets. The feud
## gets the online fans talking. Returns the reply ("" if there is nobody to answer).
static func _rival_responds(show: Show, quote: String) -> String:
	var rival: Rival = null
	for candidate in GameState.rivals:
		if not candidate.folded and (rival == null or candidate.fan_base > rival.fan_base):
			rival = candidate
	if rival == null:
		return ""
	var promo: String = GameState.promotion.promotion_name if GameState.promotion != null else "them"
	var lines: Array[String] = [
		"%s's booker should spend less time talking and more time booking." % promo,
		"Big words from %s. Our fans know where the real show is." % promo,
		"We heard what %s said after %s. We'll let our show do the talking." % [promo, show.show_name],
	]
	var reply: String = lines[randi() % lines.size()]
	Rivals.add_log(rival, "Answered %s's booker in the press: \"%s\"" % [promo, reply])
	Internet.add_post("dirt", "Backstage Whispers", "%s FIRES BACK: after %s's booker said \"%s\", %s replied: \"%s\"" % [rival.rival_name.to_upper(), promo, quote, rival.rival_name, reply], rival.rival_name, 0)
	FanSegments.nudge("online", 1.0, "Online fans are loving the war of words with %s." % rival.rival_name)
	Inbox.post("Around the World", "%s answers back" % rival.rival_name,
		"%s took the bait. After your comments at the %s media scrum, they told the press: \"%s\"" % [rival.rival_name, show.show_name, reply],
		"res://ui/screens/internet_screen.tscn", "scrum_rival:%s:%s" % [show.show_name, rival.rival_name])
	return "%s answered back: \"%s\"" % [rival.rival_name, reply]


## The scrum is over (or walked out of): the Fan Feed reacts, the best soundbite goes in the journal and the inbox gets a summary.
## Returns the summary lines.
static func finish_scrum(show: Show) -> Array[String]:
	var summary: Array[String] = []
	if not show.report.has("scrum"):
		return summary
	var scrum: Dictionary = show.report["scrum"]
	var answers: Array = scrum["answers"]
	for line in scrum["summary"]:
		summary.append(String(line))
	if answers.is_empty():
		return summary
	var total_tone: int = 0
	var best: Dictionary = {}
	for bite in answers:
		total_tone += int(bite["tone"])
		if bool(bite["memorable"]) and best.is_empty():
			best = bite
	var reality: int = signi(total_tone)
	var headline: Dictionary = answers[0] if best.is_empty() else best
	var quote: String = String(headline["quote"])
	Internet.fan_reaction({
		"Mark": {"text": "The booker after %s: \"%s\" LOVE IT." % [show.show_name, quote], "tone": 1},
		"Insider": {"text": "Hearing the locker room had plenty to say about the booker's scrum after %s." % show.show_name, "tone": 0},
		"Hater": {"text": "\"%s\" - listen to this guy. Unbelievable." % quote, "tone": -1},
		"Purist": {"text": "Say what you like about the booker, at least they faced the press after %s." % show.show_name, "tone": 1 if reality >= 0 else -1},
	}, "%s media scrum" % show.show_name, reality, 3)
	if not best.is_empty():
		Career.journal("Told %s after %s: \"%s\"" % [best["outlet"], show.show_name, quote])
	Inbox.post("Shows", "Media scrum: %s" % show.show_name,
		"You faced %s after %s.\n\n%s\n\nThe best soundbites will be in Monday's dirt sheets." % [
			", ".join(PackedStringArray(SCRUM_OUTLETS)), show.show_name, "\n".join(PackedStringArray(summary))],
		"event:%s" % show.show_name, "scrum:%s" % show.show_name)
	return summary


## Soundbites from scrums between `from_day` and `to_day` for the Monday dirt sheets (Internet._collect_stories).
static func get_soundbites(from_day: int, to_day: int) -> Array:
	var found: Array = []
	for bite in GameState.media_state.get("soundbites", []):
		if int(bite["day"]) >= from_day and int(bite["day"]) < to_day:
			found.append(bite)
	return found
