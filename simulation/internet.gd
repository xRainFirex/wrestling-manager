extends RefCounted
class_name Internet

## THE INTERNET - pure logic, no UI. What the wrestling press and the fans make of your promotion, written as posts in
## GameState.internet (newest last). A post is a Dictionary:
##   {"id", "kind" ("dirt", "fan" or "social"), "day", "date", "author", "type" (fan archetype id, or ""), "text", "subject",
##    "tone" (-1, 0, 1), "up", "down" (votes from other readers), "voted" (your vote: -1, 0, 1),
##    "rumour" (bool), "true" (bool: was the rumour right?), "verdict" ("", "Proved true", "Proved false")}
##
## - DIRT SHEETS (weekly_update): five outlets, each with a reliability and a slant, write up to three stories a week from what
##   really happened - your shows, contracts running out, unhappy stars, rivals, ratings battles, titles, money - plus the odd
##   invented rumour from the less careful ones. A rumour is marked, and after four weeks is Proved true or Proved false. Stories that reflect
##   badly (or well) on the promotion nudge the sponsors and the fans a little (at most 2 points a week).
## - THE FAN FEED (on_show_run, weekly_update): after a show, fans of six archetypes (Mark, Purist, Casual, Hater, Old-timer, Insider)
##   post about it; their tone follows how good the show really was and who they are. Other readers vote up or down on each post (more
##   for a post that matches reality), and so can you (vote): the votes are the fans' pulse, and a month of viral good (bad) talk is
##   "buzz" that lifts (dents) the fans and the sponsors (monthly_update).
## - Wrestlers' own posts and the fans' reactions to them come from Social.
## - THREADS (phase 56): a post may carry "thread" (a Social incident's id) and, if it is a reply, "reply_to" (the id of the thread's
##   original post) - and a fan who takes a side in it "backs" (a wrestler's name). get_thread / get_replies read them; the Internet screen
##   nests replies under the post they answer instead of listing them on their own.

const POSTS_KEPT: int = 140
const WINDOW_DAYS: int = 28
const VERDICT_DAYS: int = 28
const MAX_WEEKLY_IMPACT: int = 2
const BUZZ_THRESHOLD: float = 6.0

## reliability: how often it gets a rumour right (and how often it publishes only what it has confirmed); slant: -1 harsh .. 1 friendly.
const OUTLETS: Dictionary = {
	"Ringside Report": {"reliability": 0.85, "slant": 0.0, "color": "#4aa3ff", "prefix": ""},
	"The Mat Insider": {"reliability": 0.6, "slant": -0.4, "color": "#e5534b", "prefix": "EXCLUSIVE: "},
	"Backstage Whispers": {"reliability": 0.5, "slant": 0.0, "color": "#a882ff", "prefix": "Sources say: "},
	"Pin Fall Weekly": {"reliability": 0.75, "slant": 0.4, "color": "#4cc98a", "prefix": ""},
	"Cageside Confidential": {"reliability": 0.65, "slant": -0.2, "color": "#f0873a", "prefix": "INSIDE: "},
}

const FAN_TYPES: Array[String] = ["Mark", "Purist", "Casual", "Hater", "Old-timer", "Insider"]
const FAN_HANDLES: Dictionary = {
	"Mark": ["@BellToBellBob", "@PopForEverything", "@MarkedOutMel", "@ChantsAllNight"],
	"Purist": ["@FiveStarFred", "@MatWorkMatters", "@ThreeCountTheo", "@GrappleGirl"],
	"Casual": ["@JustHereForFun", "@SundayViewer", "@TookMyKidsToOne", "@ChannelSurfer"],
	"Hater": ["@BuryThisPlace", "@CancelTheShow", "@WorstEver99", "@BitterBrad"],
	"Old-timer": ["@BackInMyDay", "@RememberWhen80s", "@ClassicCorner", "@TheOldGuard"],
	"Insider": ["@HeardFromAGuy", "@BackstageBen", "@MyCousinKnows", "@InTheKnow"],
}
## What each archetype says: FAN_LINES[type][tone] = templates. {show} {star} {bad} {champ} {promo} {stars}.
const FAN_LINES: Dictionary = {
	"Mark": {
		"1": ["{show} was UNREAL. {star} is the greatest of all time and I will not be taking questions.", "Best show of the year, and {promo} does it again. Standing ovation from my sofa!"],
		"0": ["Not everything landed on {show} but I still love this company.", "Okay, {bad} wasn't great, but I'm here every week."],
		"-1": ["Rough night but I'll defend {promo} to the end.", "Don't listen to the haters, {show} was fine!"],
	},
	"Purist": {
		"1": ["{star}'s work on {show} was a clinic. That's how you build a match.", "Genuinely good wrestling on {show}: {stars} well earned."],
		"0": ["Some good work on {show}, some filler. Tighten the card and it's excellent.", "{star} was great but the booking around them kept holding things back."],
		"-1": ["{show} had no structure: {bad} got no build, no story, nothing.", "Booking like this wastes real talent. Sort out {show}, {promo}."],
	},
	"Casual": {
		"1": ["Took the family to {show} and we all loved it. {star} was brilliant!", "Had a great night out. Will definitely go again."],
		"0": ["{show} was fine. Some good bits, some long bits.", "Decent night. Nothing I'd rave about."],
		"-1": ["Honestly a bit boring. Checked my phone through half of {show}.", "Wasn't for me, {show} dragged."],
	},
	"Hater": {
		"1": ["Fine, {show} wasn't terrible. Doesn't fix everything wrong with {promo}.", "One good show doesn't make {promo} good. Talk to me in a month."],
		"0": ["{show}: overrated, again. {champ} is a joke.", "Same old {promo}. Nothing changes."],
		"-1": ["{show} was a DISASTER. {promo} is finished. Cancel it.", "Worst show I've seen all year. {bad} should be fired."],
	},
	"Old-timer": {
		"1": ["Reminds me of the good old days. {star} would have fit right in.", "Now THAT is wrestling. Took them long enough."],
		"0": ["{show} was alright, but it's not what it was.", "Too much talking, not enough wrestling. Not like the old days."],
		"-1": ["Back in my day {promo} would never have put on a show like {show}.", "{bad}? In my day they'd have been booed out of the building."],
	},
	"Insider": {
		"1": ["Hearing {star} is thrilled with the reaction to {show}. Big things ahead.", "Word is management is delighted with {show}."],
		"0": ["Hearing there were changes to {show} at the last minute. Make of that what you will.", "Some backstage chatter about who's being pushed next. Watch this space."],
		"-1": ["Word is people backstage weren't happy with how {show} went.", "Hearing {champ} isn't happy about the direction. Just saying."],
	},
}

# --- Writing posts ------------------------------------------------------------------------------------

## Adds a post and trims the list (each kind keeps its own share). Returns it.
static func add_post(kind: String, author: String, text: String, subject: String = "", tone: int = 0, extra: Dictionary = {}) -> Dictionary:
	var today: int = GameState.get_total_days_elapsed()
	var post: Dictionary = {
		"id": int(GameState.internet_state.get("next_id", 1)), "kind": kind, "day": today, "date": GameState.get_date_from_total_days(today),
		"author": author, "type": "", "text": text, "subject": subject, "tone": tone, "up": 0, "down": 0, "voted": 0,
		"rumour": false, "true": true, "verdict": "",
	}
	GameState.internet_state["next_id"] = int(post["id"]) + 1
	for key in extra:
		post[key] = extra[key]
	GameState.internet.append(post)
	_trim()
	return post


static func _trim() -> void:
	while GameState.internet.size() > POSTS_KEPT:
		GameState.internet.pop_front()


static func get_posts(kinds: Array) -> Array[Dictionary]:
	var posts: Array[Dictionary] = []
	for i in range(GameState.internet.size() - 1, -1, -1):
		if kinds.has(GameState.internet[i]["kind"]):
			posts.append(GameState.internet[i])
	return posts


## Is this post a reply in a thread (phase 56)?
static func is_reply(post: Dictionary) -> bool:
	return post.has("reply_to")


## The replies to a thread's original post, oldest first, of any kind (a dirt sheet can pick a thread up too).
static func get_replies(root: Dictionary) -> Array[Dictionary]:
	var replies: Array[Dictionary] = []
	for post in GameState.internet:
		if int(post.get("reply_to", -1)) == int(root["id"]):
			replies.append(post)
	return replies


## How many readers are out there (bigger promotion, bigger audience).
static func get_audience() -> int:
	return int({"Global": 900, "National": 320, "Regional": 100, "Independent": 30}.get(GameState.promotion.tier, 100))


static func _gen_votes(post: Dictionary, reality: int) -> void:
	var tone: int = int(post["tone"])
	var agree: float = 1.0 if tone == reality else (0.55 if tone == 0 or reality == 0 else 0.2)
	var audience: float = float(get_audience())
	post["up"] = int(audience * randf_range(0.15, 0.6) * agree)
	post["down"] = int(audience * randf_range(0.05, 0.35) * (1.25 - agree))


## You vote on a post: +1 (agree) or -1 (disagree); voting the same way again takes it back. Your vote adds to the count.
static func vote(post: Dictionary, direction: int) -> void:
	var previous: int = int(post["voted"])
	if previous == 1:
		post["up"] = int(post["up"]) - 1
	elif previous == -1:
		post["down"] = int(post["down"]) - 1
	if previous == direction:
		post["voted"] = 0
		return
	post["voted"] = direction
	if direction == 1:
		post["up"] = int(post["up"]) + 1
	else:
		post["down"] = int(post["down"]) + 1


# --- The fan feed -----------------------------------------------------------------------------------

## The tone (-1, 0, 1) an archetype takes on a show of this quality (`reality`: 1 good, 0 middling, -1 bad).
static func _fan_tone(fan_type: String, reality: int) -> int:
	match fan_type:
		"Mark":
			return 1 if reality >= 0 else (1 if randf() < 0.6 else 0)
		"Purist":
			if reality > 0:
				return 1 if randf() < 0.7 else 0
			return -1 if reality < 0 else (-1 if randf() < 0.5 else 0)
		"Casual":
			return reality
		"Hater":
			return 0 if reality > 0 else -1
		"Old-timer":
			return 0 if reality > 0 else -1
	return 0     # the Insider deals in rumour, not opinion


## Fans post about a show that has just been run. `stars` is its average rating.
static func on_show_run(show: Show, stars: float) -> void:
	var reality: int = 1 if stars >= 3.75 else (-1 if stars < 2.75 else 0)
	var names: Dictionary = _show_context(show)
	names["stars"] = MatchEngine.format_star_rating(stars, false)
	var types: Array[String] = FAN_TYPES.duplicate()
	types.shuffle()
	for i in range(mini(randi_range(4, 6), types.size())):
		_fan_post(types[i], reality, names, show.show_name)


## The names a show's fan posts can mention.
static func _show_context(show: Show) -> Dictionary:
	var context: Dictionary = {"show": show.show_name, "star": "the champ", "bad": "the booking", "champ": "the champ", "promo": GameState.promotion.promotion_name}
	var best: float = -1.0
	var worst: float = 99.0
	for match_data in show.matches:
		if String(match_data["result"]) == "" or String(match_data["result"]).begins_with("Match cancelled"):
			continue
		var rating: float = float(match_data.get("rating", 2.5))
		if rating > best:
			best = rating
			context["star"] = MatchTypes.get_winning_side(match_data)[0]
		if rating < worst:
			worst = rating
			var loser_side: Array = match_data["sides"][1 - int(match_data["winner_side"])] if match_data["sides"].size() == 2 else match_data["sides"][0]
			context["bad"] = loser_side[0]
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and not title.holder_names.is_empty():
			context["champ"] = title.holder_names[0]
			break
	return context


static func _fan_post(fan_type: String, reality: int, context: Dictionary, subject: String) -> Dictionary:
	var tone: int = _fan_tone(fan_type, reality)
	var lines: Array = FAN_LINES[fan_type][str(tone)]
	var handles: Array = FAN_HANDLES[fan_type]
	var text: String = String(lines[randi() % lines.size()]).format(context)
	var post: Dictionary = add_post("fan", handles[randi() % handles.size()], text, subject, tone, {"type": fan_type})
	_gen_votes(post, reality)
	return post


## The fans react to something that isn't a show (a wrestler's outburst, a big result): `tone` is how the story reads. `extra` keys go on
## every post (e.g. Social's "thread" / "reply_to", to make them replies in an incident's thread).
static func fan_reaction(text_by_type: Dictionary, subject: String, reality: int, count: int = 3, extra: Dictionary = {}) -> void:
	var types: Array = text_by_type.keys()
	types.shuffle()
	for i in range(mini(count, types.size())):
		var fan_type: String = types[i]
		var entry: Dictionary = text_by_type[fan_type]
		var handles: Array = FAN_HANDLES[fan_type]
		var keys: Dictionary = extra.duplicate()
		keys["type"] = fan_type
		var post: Dictionary = add_post("fan", handles[randi() % handles.size()], String(entry["text"]), subject, int(entry["tone"]), keys)
		_gen_votes(post, reality)


## The pulse of the fans: per archetype over the last WINDOW_DAYS, {"type", "mood" (-1..1), "posts", "word"}.
static func get_pulse() -> Array[Dictionary]:
	var today: int = GameState.get_total_days_elapsed()
	var sums: Dictionary = {}
	var weights: Dictionary = {}
	var counts: Dictionary = {}
	for post in GameState.internet:
		if post["kind"] != "fan" or today - int(post["day"]) > WINDOW_DAYS:
			continue
		var fan_type: String = post["type"]
		var weight: float = 1.0 + maxf(float(int(post["up"]) - int(post["down"])), 0.0)
		sums[fan_type] = float(sums.get(fan_type, 0.0)) + int(post["tone"]) * weight
		weights[fan_type] = float(weights.get(fan_type, 0.0)) + weight
		counts[fan_type] = int(counts.get(fan_type, 0)) + 1
	var pulse: Array[Dictionary] = []
	for fan_type in FAN_TYPES:
		if not counts.has(fan_type):
			continue
		var mood: float = float(sums[fan_type]) / float(weights[fan_type])
		pulse.append({"type": fan_type, "mood": mood, "posts": int(counts[fan_type]), "word": get_mood_word(mood)})
	return pulse


static func get_mood_word(mood: float) -> String:
	if mood >= 0.6:
		return "Delighted"
	if mood >= 0.2:
		return "Positive"
	if mood > -0.2:
		return "Mixed"
	if mood > -0.6:
		return "Negative"
	return "Furious"


## How much good (or bad) talk there has been lately: each fan post's tone times how many people backed it (a log scale).
static func get_buzz() -> float:
	var today: int = GameState.get_total_days_elapsed()
	var buzz: float = 0.0
	for post in GameState.internet:
		if post["kind"] == "fan" and today - int(post["day"]) <= WINDOW_DAYS:
			buzz += int(post["tone"]) * log(1.0 + maxf(float(int(post["up"]) - int(post["down"])), 0.0))
	return buzz


# --- Every week: the dirt sheets -----------------------------------------------------------------------

## Every Monday: last week's stories from each outlet, a couple of fans chatting, and old rumours settled.
static func weekly_update() -> void:
	if GameState.promotion == null:
		return
	_settle_verdicts()
	var today: int = GameState.get_total_days_elapsed()
	var candidates: Array[Dictionary] = _collect_stories(today - 7, today)
	candidates.shuffle()
	var used: Dictionary = {}
	var impact: Dictionary = {}
	for outlet in OUTLETS:
		var info: Dictionary = OUTLETS[outlet]
		var wanted: int = randi_range(1, 3)
		var published: int = 0
		for candidate in candidates:
			if published >= wanted:
				break
			var key: String = String(candidate["text"])
			if int(used.get(key, 0)) >= 2:
				continue
			# A rumour only gets in if this outlet has it right; a hard fact any outlet can print.
			if candidate["rumour"] and randf() > float(info["reliability"]):
				continue
			used[key] = int(used.get(key, 0)) + 1
			var tone: int = int(candidate["tone"])
			# A harsh outlet turns a neutral story sour, a friendly one turns it sweet.
			if tone == 0 and absf(float(info["slant"])) >= 0.3 and randf() < 0.5:
				tone = signi(int(round(float(info["slant"]) * 2.0)))
			add_post("dirt", outlet, String(info["prefix"]) + key, String(candidate["subject"]), tone, {"rumour": candidate["rumour"], "true": true})
			published += 1
			if candidate.has("impact") and outlet == "Ringside Report":
				var stakeholder: String = candidate["impact"]["who"]
				impact[stakeholder] = int(impact.get(stakeholder, 0)) + int(candidate["impact"]["points"])
		# The less careful outlets sometimes invent a rumour.
		if randf() < (1.0 - float(info["reliability"])) * 0.6:
			var fake: Dictionary = _false_rumour()
			if not fake.is_empty():
				add_post("dirt", outlet, String(info["prefix"]) + String(fake["text"]), String(fake["subject"]), 0, {"rumour": true, "true": false})
	_apply_impact(impact)
	# A little fan chatter that isn't about a show.
	_weekly_chatter()


## What happened last week that is worth writing about: [{"text", "subject", "tone", "rumour", "impact"?}].
static func _collect_stories(from_day: int, to_day: int) -> Array[Dictionary]:
	var stories: Array[Dictionary] = []
	var promo: String = GameState.promotion.promotion_name

	# Your latest show.
	var latest: Show = null
	for show in GameState.events:
		if show.is_completed and show.stars > 0.0 and show.scheduled_total_days >= from_day and show.scheduled_total_days < to_day:
			if latest == null or show.scheduled_total_days > latest.scheduled_total_days:
				latest = show
	if latest != null:
		var attendance: String = UITheme.number(int(latest.finance_report.get("attendance", 0))) if not latest.finance_report.is_empty() else "a decent crowd"
		var verdict: String = "a triumph" if latest.stars >= 4.0 else ("solid" if latest.stars >= 3.0 else ("underwhelming" if latest.stars >= 2.25 else "a disaster"))
		var tone: int = 1 if latest.stars >= 3.75 else (-1 if latest.stars < 2.5 else 0)
		var story: Dictionary = {"text": "REVIEW: %s was %s (%s), with %s in the building." % [latest.show_name, verdict, MatchEngine.format_star_rating(latest.stars, false), attendance], "subject": latest.show_name, "tone": tone, "rumour": false}
		if tone != 0:
			story["impact"] = {"who": "fans", "points": tone}
		stories.append(story)

	# (Phase 79) What the booker told the press at a post-show scrum - the memorable soundbites first.
	var soundbites: Array = Media.get_soundbites(from_day, to_day)
	soundbites.sort_custom(func(a, b): return bool(a["memorable"]) and not bool(b["memorable"]))
	for bite in soundbites.slice(0, 2):
		stories.append({"text": "SOUNDBITE: the %s booker told %s after %s: \"%s\"" % [promo, bite["outlet"], bite["show"], bite["quote"]],
			"subject": String(bite["subject"]) if String(bite["subject"]) != "" else String(bite["show"]), "tone": int(bite["tone"]), "rumour": false})

	# Wrestlers: courted, contracts, unrest, walkouts, turns.
	for w in GameState.roster:
		var influence: int = Contracts.get_influence(w)
		for offer in Bidding.get_offers(w):
			stories.append({"text": "%s is being courted by %s, and %s isn't saying no." % [w.wrestler_name, offer["rival"], w.wrestler_name.split(" ")[0]], "subject": w.wrestler_name, "tone": -1, "rumour": true})
			break
		if influence >= 45 and w.contract_weeks_remaining > 0 and w.contract_weeks_remaining <= 8:
			stories.append({"text": "Will %s re-sign? Their deal with %s runs out in %s." % [w.wrestler_name, promo, UITheme.plural(w.contract_weeks_remaining, "week")], "subject": w.wrestler_name, "tone": 0, "rumour": true})
		if influence >= 45 and w.morale < 40:
			stories.append({"text": "Unrest at %s: %s is said to be unhappy with how they are being used." % [promo, w.wrestler_name], "subject": w.wrestler_name, "tone": -1, "rumour": true})
		if w.walkout_from_day >= from_day and w.walkout_from_day < to_day + 1 and w.walkout_from_day >= 0:
			stories.append({"text": "%s has walked out on %s. How long before they return?" % [w.wrestler_name, promo], "subject": w.wrestler_name, "tone": -1, "rumour": false, "impact": {"who": "sponsors", "points": -1}})
		if w.last_turn_day >= from_day and w.last_turn_day < to_day:
			stories.append({"text": "SHOCK TURN: %s changes sides at %s and the fans don't know what to think." % [w.wrestler_name, promo], "subject": w.wrestler_name, "tone": 0, "rumour": false})

	# Titles.
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and title.reign_start_total_days >= from_day and title.reign_start_total_days < to_day:
			stories.append({"text": "NEW CHAMPION: %s captures the %s." % [title.get_holder_display(), title.title_name], "subject": title.title_name, "tone": 1, "rumour": false})

	# Storylines.
	for story in Storylines.get_active():
		if story.heat >= 70:
			stories.append({"text": "The %s storyline is red hot: %s." % [story.storyline_name, story.get_participants_text()], "subject": story.storyline_name, "tone": 1, "rumour": false})
			break

	# Rivals: ratings battles and what they have been up to.
	var latest_week: Dictionary = Ratings.get_latest()
	if not latest_week.is_empty():
		for battle in latest_week["battles"]:
			if battle["result"] == "won":
				stories.append({"text": "RATINGS WAR: %s beat %s on %s night." % [battle["show"], battle["rival"], GameState.WEEKDAY_NAMES[int(battle["night"])]], "subject": battle["rival"], "tone": 1, "rumour": false})
			elif battle["result"] == "lost":
				stories.append({"text": "RATINGS WAR: %s lost to %s on %s night." % [battle["show"], battle["rival"], GameState.WEEKDAY_NAMES[int(battle["night"])]], "subject": battle["rival"], "tone": -1, "rumour": false})
	var recent_dates: Array[String] = []
	for day in range(from_day, to_day + 1):
		recent_dates.append(GameState.get_date_from_total_days(day))
	for rival in GameState.rivals:
		if not rival.log.is_empty() and recent_dates.has(String(rival.log[-1]["date"])):
			stories.append({"text": "%s: %s" % [rival.rival_name, rival.log[-1]["text"]], "subject": rival.rival_name, "tone": 0, "rumour": false})

	# Money.
	if GameState.finances != null and GameState.finances.balance < 0:
		stories.append({"text": "Money worries at %s: the promotion is in the red." % promo, "subject": promo, "tone": -1, "rumour": true, "impact": {"who": "sponsors", "points": -1}})

	# Online incidents - and an exchange that turned into a war of words (phase 56).
	for incident in GameState.incidents:
		if int(incident["day"]) >= from_day and int(incident["day"]) < to_day:
			stories.append({"text": "%s went online and %s%s." % [incident["wrestler"], "called out %s" % incident["target"] if incident["target"] != "" else "sounded off", ""], "subject": incident["wrestler"], "tone": -1, "rumour": false})
			if bool(incident.get("hostile", false)):
				stories.append({"text": "WAR OF WORDS: %s and %s are going at it online, and the fans are picking sides." % [incident["wrestler"], incident.get("responder", "")], "subject": incident["wrestler"], "tone": 0, "rumour": false})
	return stories


## An invented rumour: not true.
static func _false_rumour() -> Dictionary:
	if GameState.roster.is_empty():
		return {}
	var w: Wrestler = GameState.roster[randi() % GameState.roster.size()]
	var rivals: Array[Rival] = Rivals.get_active()
	var options: Array[Dictionary] = [
		{"text": "%s is said to be on the verge of a shock heel turn." % w.wrestler_name, "subject": w.wrestler_name},
		{"text": "Fears for %s's health after a scary moment backstage." % w.wrestler_name, "subject": w.wrestler_name},
		{"text": "%s is reportedly unhappy and looking for a way out." % w.wrestler_name, "subject": w.wrestler_name},
	]
	if not rivals.is_empty():
		options.append({"text": "%s to jump ship to %s?" % [w.wrestler_name, rivals[randi() % rivals.size()].rival_name], "subject": w.wrestler_name})
	return options[randi() % options.size()]


## A rumour that has been around long enough is Proved true or false (a true one was written from real news).
static func _settle_verdicts() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for post in GameState.internet:
		if post["kind"] == "dirt" and post["rumour"] and post["verdict"] == "" and today - int(post["day"]) >= VERDICT_DAYS:
			post["verdict"] = "Proved true" if post["true"] else "Proved false"


## Stakeholders hear what the press says: at most MAX_WEEKLY_IMPACT points in a week.
static func _apply_impact(impact: Dictionary) -> void:
	for who in impact:
		var points: int = clampi(int(impact[who]), -MAX_WEEKLY_IMPACT, MAX_WEEKLY_IMPACT)
		if points > 0:
			Boardroom.record_boost(who, points, "Good press in the dirt sheets.")
		elif points < 0:
			Boardroom.record_hit(who, -points, "Bad press in the dirt sheets.")


## Fans chatting about the promotion in general (not a show).
static func _weekly_chatter() -> void:
	var context: Dictionary = {"show": "last week's show", "star": "the champ", "bad": "the booking", "champ": "the champ", "promo": GameState.promotion.promotion_name, "stars": ""}
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and not title.holder_names.is_empty():
			context["champ"] = title.holder_names[0]
			context["star"] = title.holder_names[0]
			break
	var fans: float = float(GameState.boardroom.confidence["fans"]) / 100.0
	var reality: int = 1 if fans >= 0.65 else (-1 if fans < 0.35 else 0)
	var types: Array[String] = FAN_TYPES.duplicate()
	types.shuffle()
	for i in range(2):
		_fan_post(types[i], reality, context, GameState.promotion.promotion_name)


# --- Every month: buzz ------------------------------------------------------------------------------------

## Viral good (or bad) talk moves the fans and the sponsors a little.
static func monthly_update() -> void:
	var buzz: float = get_buzz()
	if buzz >= BUZZ_THRESHOLD:
		Boardroom.record_boost("fans", 1, "The fans are talking: it's all good buzz online.")
		Boardroom.record_boost("sponsors", 1, "Sponsors like the buzz around the promotion.")
	elif buzz <= -BUZZ_THRESHOLD:
		Boardroom.record_hit("fans", 1, "The buzz online is bad and it is spreading.")
