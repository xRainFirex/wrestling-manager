extends RefCounted
class_name Requests

## Things wrestlers ask of you - pure logic, no UI. Now and then (never more than one a
## week) a wrestler comes to you with a request, which arrives as a message in the Inbox
## with a "Respond" button. There are three kinds:
##
## - "raise": they have become worth much more than you pay them and want a new contract.
##   You can negotiate one, refuse, or promise them something instead.
## - "leave": they want out - either they are deeply unhappy, or a star has outgrown a
##   small promotion and wants a bigger stage. You can let them go (they sign with a rival,
##   no severance, no hard feelings), hold them to their contract (which they resent), or
##   try to talk them round with a raise or a promise.
## - "sign": they ask you to sign their relative or a good friend, a free agent. You can open
##   negotiations (signing them delights the wrestler) or decline.
## - "gimmick": they are unhappy with their gimmick and want to play the character they would
##   love (Gimmicks.get_dream). You can let them, talk them into staying as they are, or refuse.
## - "pitch_feud" / "pitch_push" / "pitch_team" / "pitch_stable": a creative or ambitious wrestler's own idea for a storyline, a tag team or a stable (see
##   Pitches). You can approve it (it happens, and they are delighted) or turn it down.
##
## An unanswered request expires after 45 days and counts as a refusal. Nobody asks again
## for two months. Called weekly from GameState. The window that answers them is
## ui/request_popup.gd.
##
## A request lives on its message: message["request"] = {"kind", "wrestler", "target"
## (the relative, for "sign"), "status" ("open" / "resolved" / "expired" / "closed"),
## "expires_day"}.
##
## CREATIVE DEMANDS (phase 50) - a wrestler with an agenda of their own, at most one a month (see the section at the end):
## - "demand_feud": an ambitious, volatile or unhappy wrestler with no storyline, who can't stand someone on the roster, demands a feud with
##   them. Accepting starts it (no Writer needed, and their dislike is the point); refusing sours them.
## - "demand_push": a wrestler on a hot streak (momentum 12+) with no storyline demands a push. Accepting starts one; refusing kills the streak.
## A demand lives on its message as message["demand"] (same shape as a request, plus "month") - NOT "request", because the Inbox's request
## card doesn't know these kinds: it's answered on the Storylines screen (Schedule & Card Flow tab), where the message links.

## Every kind of request and demand.
## (Phase 96) "suggest_team" / "suggest_stable": a staff member's group idea (Pitches.weekly_update) - on a request message like the pitches,
## with "wrestler" the first member and "staff" who suggested it.
const KINDS: Array[String] = ["raise", "leave", "sign", "gimmick", "pitch_feud", "pitch_push", "pitch_team", "pitch_stable", "suggest_team", "suggest_stable", "demand_feud", "demand_push"]
const DEMAND_KINDS: Array[String] = ["demand_feud", "demand_push"]
## The chance, each week, that a wrestler who qualifies raises a demand (never more than one a month).
const DEMAND_CHANCE_PER_WEEK: float = 0.4
const DEMAND_PUSH_MOMENTUM: int = 12
const DEMAND_UNHAPPY_MORALE: int = 40

const EXPIRY_DAYS: int = 45
const COOLDOWN_DAYS: int = 60
const CHANCE_PER_WEEK: float = 0.6
## How much more than their wage they must be worth before they ask for a raise.
const RAISE_RATIO: float = 1.3


static func get_request(message: Dictionary) -> Dictionary:
	return message.get("request", {})


static func is_open(message: Dictionary) -> bool:
	var request: Dictionary = get_request(message)
	return not request.is_empty() and request["status"] == "open"


## The open request (or creative demand) of this wrestler, as its message, or {}.
static func find_open_for(wrestler_name: String) -> Dictionary:
	for message in GameState.inbox:
		if is_open(message) and message["request"]["wrestler"] == wrestler_name:
			return message
		if is_demand_open(message) and message["demand"]["wrestler"] == wrestler_name:
			return message
	return {}


# --- Every week ---------------------------------------------------------------------------------------

static func weekly_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	# Requests nobody answered count as refusals.
	for message in GameState.inbox:
		if is_open(message) and today >= int(message["request"]["expires_day"]):
			_expire(message)
		elif is_demand_open(message) and today >= int(message["demand"]["expires_day"]):
			_expire_demand(message)

	# A wrestler with an agenda (phase 50): at most one creative demand a month, alongside the usual requests.
	_maybe_create_demand(today)

	if randf() > CHANCE_PER_WEEK:
		return
	var options: Array[Dictionary] = []
	for w in GameState.roster:
		if w.next_request_day > today or not find_open_for(w.wrestler_name).is_empty():
			continue
		if wants_raise(w):
			options.append({"wrestler": w, "kind": "raise", "target": ""})
		if wants_out(w):
			options.append({"wrestler": w, "kind": "leave", "target": ""})
		if wants_new_gimmick(w):
			options.append({"wrestler": w, "kind": "gimmick", "target": Gimmicks.get_dream(w)})
		for entry in Families.get_relatives(w):
			if entry["person"] != null and GameState.free_agents.has(entry["person"]):
				options.append({"wrestler": w, "kind": "sign", "target": entry["name"]})
		for friend in Relationships.get_free_agent_friends(w):
			options.append({"wrestler": w, "kind": "sign", "target": friend.wrestler_name})
		# Creative or ambitious wrestlers now and then bring an idea of their own (see Pitches).
		options.append_array(Pitches.get_options(w))
	if options.is_empty():
		return
	var pick: Dictionary = options[randi() % options.size()]
	_create(pick["wrestler"], pick["kind"], pick["target"], pick.get("members", []))


## They have become worth a lot more than they are paid, with time left on the deal.
static func wants_raise(w: Wrestler) -> bool:
	return w.contract_weeks_remaining > 8 and float(Contracts.get_market_wage(w)) >= w.salary_per_show * RAISE_RATIO and w.morale <= 75


## Unhappy with their character for a while now.
static func wants_new_gimmick(w: Wrestler) -> bool:
	return w.gimmick_liking < 30 and Gimmicks.get_months_in_gimmick(w) >= 2 and w.gimmick != Gimmicks.get_dream(w)


## Deeply unhappy, or a star who has outgrown a small promotion - (phase 114) or jealous, homesick or badly underpaid (get_leave_reason).
static func wants_out(w: Wrestler) -> bool:
	return get_leave_reason(w) != ""


## (Phase 114) Why they want out ("" = they don't), as the sentence their request opens with:
## - deeply unhappy (morale under 25);
## - a star who has outgrown a small promotion;
## - JEALOUS: someone of their own standing (popularity within JEALOUSY_GAP, same division) holds a title or is on a hot streak while they
##   have neither, and they are unhappy enough (morale under 50) and influential enough (50+) to make it an issue;
## - HOMESICK: from another part of the world than your home territory, with nobody from their country on the roster, 30 or older, and low
##   (morale under 45);
## - MONEY: paid UNDERPAID or less of what they're worth, and not happy about it (morale under 55).
const JEALOUSY_GAP: int = 10
const UNDERPAID: float = 0.6


static func get_leave_reason(w: Wrestler) -> String:
	if w.contract_weeks_remaining <= 4:
		return ""
	if w.morale < 25:
		return "%s is deeply unhappy with how things are going and has asked to be released from their contract." % w.wrestler_name
	var small: bool = GameState.promotion != null and ["Regional", "Independent"].has(GameState.promotion.tier)
	if small and w.popularity >= 70 and w.get_overall_rating() >= 60.0 and w.morale < 55:
		return "%s has become a star and feels %s is too small for them. They've asked to be released so they can join a bigger promotion." % [w.wrestler_name, GameState.promotion.promotion_name]
	if w.morale < 50 and Contracts.get_influence(w) >= 50 and Contracts.get_titles_held(w).is_empty() and w.momentum < 15:
		for other in GameState.roster:
			if other == w or other.is_female() != w.is_female() or absi(other.popularity - w.popularity) > JEALOUSY_GAP:
				continue
			if not Contracts.get_titles_held(other).is_empty() or other.momentum >= 15:
				return "%s is fed up watching %s get the push they feel they've earned, and has asked to be released." % [w.wrestler_name, other.wrestler_name]
	if w.morale < 45 and w.age >= 30:
		var their_group: String = Market.get_group(Market.get_region_for_nationality(w.nationality))
		if their_group != "" and their_group != Market.get_group(Market.get_home_region()):
			var countrymen: bool = GameState.roster.any(func(other: Wrestler) -> bool: return other != w and other.nationality == w.nationality)
			if not countrymen:
				return "%s is homesick - a long way from home, with nobody else from there in the locker room - and has asked to be released." % w.wrestler_name
	if w.morale < 55 and w.salary_per_show <= Contracts.get_market_wage(w) * UNDERPAID:
		return "%s knows they're worth far more than the %s a show you pay them, and has asked to be released so they can earn it elsewhere." % [w.wrestler_name, UITheme.money(w.salary_per_show)]
	return ""


static func _create(w: Wrestler, kind: String, target: String, members: Array = []) -> void:
	var subject: String
	var body: String
	var category: String = "Talent"
	if Pitches.is_pitch(kind):
		var pitch: Dictionary = Pitches.describe(w, kind, target, members)
		subject = String(pitch["subject"])
		body = String(pitch["body"])
		category = "Storylines"
	match kind:
		"raise":
			subject = "%s wants a new contract" % w.wrestler_name
			body = "%s feels they've outgrown their deal (%s a show) and wants a new contract with more money. They're worth about %s a show now." % [
				w.wrestler_name, UITheme.money(w.salary_per_show), UITheme.money(Contracts.get_market_wage(w))]
		"leave":
			subject = "%s wants to leave" % w.wrestler_name
			# (Phase 114) Whatever their reason is.
			body = get_leave_reason(w)
		"pitch_feud", "pitch_push", "pitch_team", "pitch_stable":
			pass
		"gimmick":
			subject = "%s wants a new gimmick" % w.wrestler_name
			body = "%s is unhappy playing \"%s\" and feels it doesn't suit them. They'd love to play \"%s\" instead." % [w.wrestler_name, w.gimmick, target]
		_:
			subject = "%s asks you to sign %s" % [w.wrestler_name, target]
			var kin: String = "relative" if Families.get_relative_names(w).has(target) else "friend"
			body = "%s has asked you to sign their %s, %s, who is looking for work. It would mean a lot to them." % [w.wrestler_name, kin, target]
	var message: Dictionary = Inbox.post(category, subject, body + " Open this message and choose how to respond.", "wrestler:%s" % w.wrestler_name, "", w.wrestler_name)
	message["request"] = {
		"kind": kind, "wrestler": w.wrestler_name, "target": target, "members": members.duplicate(),
		"status": "open", "expires_day": GameState.get_total_days_elapsed() + EXPIRY_DAYS,
	}
	w.next_request_day = GameState.get_total_days_elapsed() + COOLDOWN_DAYS


static func _expire(message: Dictionary) -> void:
	var request: Dictionary = message["request"]
	request["status"] = "expired"
	var w: Wrestler = GameState.get_wrestler_by_name(request["wrestler"])
	# (Phase 96) A staff idea nobody answered just lapses.
	if w == null or Pitches.STAFF_KINDS.has(String(request["kind"])):
		return
	# An idea nobody answered is just a shrug: no message, a little less keenness.
	if Pitches.is_pitch(String(request["kind"])):
		w.morale = maxi(w.morale - 1, 0)
		Contracts.change_opinion(w, -1)
		return
	match request["kind"]:
		"raise":
			w.morale = maxi(w.morale - 6, 0)
		"leave":
			w.morale = maxi(w.morale - 10, 0)
		"sign":
			w.morale = maxi(w.morale - 2, 0)
		"gimmick":
			w.morale = maxi(w.morale - 5, 0)
	Contracts.change_opinion(w, -3)
	Inbox.post("Talent", "%s feels ignored" % w.wrestler_name,
		"You never answered %s's request, and they took that as a no." % w.wrestler_name, "wrestler:%s" % w.wrestler_name, "", w.wrestler_name)


## A wrestler has left: whatever they asked for is moot.
static func close_for(wrestler_name: String) -> void:
	for message in GameState.inbox:
		if is_open(message) and message["request"]["wrestler"] == wrestler_name:
			message["request"]["status"] = "closed"
		if is_demand_open(message) and message["demand"]["wrestler"] == wrestler_name:
			message["demand"]["status"] = "closed"


# --- Answering ---------------------------------------------------------------------------------------------

## Marks the request finished (the answer has been dealt with).
static func resolve(message: Dictionary) -> void:
	if not get_request(message).is_empty():
		message["request"]["status"] = "resolved"


## "No." Returns the outcome in words.
static func refuse(message: Dictionary) -> String:
	var request: Dictionary = message["request"]
	var w: Wrestler = GameState.get_wrestler_by_name(request["wrestler"])
	if Pitches.is_pitch(String(request["kind"])):
		return Pitches.decline(message)
	resolve(message)
	if w == null:
		return "They are no longer here."
	match request["kind"]:
		"raise":
			w.morale = maxi(w.morale - 8, 0)
			Contracts.change_opinion(w, -6)
			return "%s isn't happy, but they'll stick to their contract." % w.wrestler_name
		"leave":
			w.morale = maxi(w.morale - 15, 0)
			Contracts.change_opinion(w, -10)
			return "%s will stay, but they resent being held to the deal." % w.wrestler_name
		"gimmick":
			w.morale = maxi(w.morale - 6, 0)
			Contracts.change_opinion(w, -4)
			return "%s isn't happy, but they'll keep playing \"%s\"." % [w.wrestler_name, w.gimmick]
	w.morale = maxi(w.morale - 4, 0)
	return "%s is disappointed." % w.wrestler_name


## Lets a wrestler who is unhappy with their gimmick become the character they wanted. No cost, no
## waiting: they asked. Returns the outcome in words.
static func grant_gimmick(message: Dictionary) -> String:
	var request: Dictionary = message["request"]
	var w: Wrestler = GameState.get_wrestler_by_name(request["wrestler"])
	resolve(message)
	if w == null:
		return "They are no longer here."
	return String(Gimmicks.change(w, String(request["target"]), true)["text"])


## Lets a wrestler who wants out go: their contract is torn up (no severance) and they sign
## with a rival. The locker room notices a little, in proportion to how big a name they were.
static func grant_release(message: Dictionary) -> String:
	var request: Dictionary = message["request"]
	var w: Wrestler = GameState.get_wrestler_by_name(request["wrestler"])
	resolve(message)
	if w == null:
		return "They are no longer here."
	var influence: int = Contracts.get_influence(w)
	FreeAgency.remove_from_roster(w, "left the promotion")
	Lifecycle.sign_elsewhere(w)
	Contracts.change_opinion(w, 5)          # you let them go: no bad blood
	for other in GameState.roster:
		other.morale = maxi(other.morale - int(influence / 25.0), 0)
	return "%s has left to join %s. There are no hard feelings." % [w.wrestler_name, w.employer]


## Tries to talk a wrestler round with a promise (a Promises kind) - or with a 20% raise on
## the spot (`kind` = "raise"). Returns {"ok": bool, "text": String}. It can fail.
static func convince(message: Dictionary, kind: String) -> Dictionary:
	var request: Dictionary = message["request"]
	var w: Wrestler = GameState.get_wrestler_by_name(request["wrestler"])
	if w == null:
		resolve(message)
		return {"ok": false, "text": "They are no longer here."}
	var chance: float = 0.45 + w.morale / 200.0 + (w.opinion_of_you - 50) / 200.0
	if kind == "raise":
		chance += 0.15
	if request["kind"] == "raise":
		chance += 0.10       # they only want more: easier to placate
	resolve(message)
	if randf() < chance:
		if kind == "raise":
			w.salary_per_show = int(round(w.salary_per_show * 1.2 / 10.0) * 10.0)
		else:
			Promises.make(w, kind)
		w.morale = clampi(maxi(w.morale, 50) + 6, 0, 100)
		Contracts.change_opinion(w, 3)
		return {"ok": true, "text": "%s is persuaded and agrees to stay%s." % [w.wrestler_name, "" if kind == "raise" else " - but will hold you to your word"]}
	w.morale = maxi(w.morale - 4, 0)
	Contracts.change_opinion(w, -4)
	return {"ok": false, "text": "%s isn't convinced. They still want out." % w.wrestler_name}


# --- Creative demands (phase 50) ---------------------------------------------------------------------

static func get_demand(message: Dictionary) -> Dictionary:
	return message.get("demand", {})


static func is_demand_open(message: Dictionary) -> bool:
	var demand: Dictionary = get_demand(message)
	return not demand.is_empty() and demand["status"] == "open"


## Every open demand, oldest first, as messages.
static func get_open_demands() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for message in GameState.inbox:
		if is_demand_open(message):
			found.append(message)
	found.reverse()
	return found


## The month number a demand was raised in (year * 12 + month) - demands are capped at one a month.
static func _this_month() -> int:
	return GameState.current_year * 12 + GameState.current_month


## Has a demand been raised this month already?
static func _demanded_this_month() -> bool:
	for message in GameState.inbox:
		var demand: Dictionary = get_demand(message)
		if not demand.is_empty() and int(demand.get("month", -1)) == _this_month():
			return true
	return false


## The feud this wrestler would demand: someone on the roster they dislike (DISLIKE or worse) whom a feud could be started with, or null.
## Only an ambitious or volatile wrestler, or an unhappy one, with no storyline of their own asks.
static func get_feud_demand_target(w: Wrestler) -> Wrestler:
	if not Storylines.get_for_wrestler(w.wrestler_name).is_empty():
		return null
	if not (w.personality == "Ambitious" or w.personality == "Volatile" or w.morale < DEMAND_UNHAPPY_MORALE):
		return null
	for entry in Relationships.get_bonds(w, absi(Relationships.DISLIKE)):
		if int(entry["v"]) > Relationships.DISLIKE:
			continue
		var target: Wrestler = GameState.get_wrestler_by_name(String(entry["name"]))
		if target == null:
			continue
		var pair: Array[String] = [w.wrestler_name, target.wrestler_name]
		if Storylines.check_can_start("Feud", pair, "", true) == "":
			return target
	return null


## A wrestler on a hot streak with no storyline, who could be given a push right now.
static func wants_push(w: Wrestler) -> bool:
	if w.momentum < DEMAND_PUSH_MOMENTUM or not Storylines.get_for_wrestler(w.wrestler_name).is_empty():
		return false
	var solo: Array[String] = [w.wrestler_name]
	return Storylines.check_can_start("Push", solo) == ""


## Now and then (DEMAND_CHANCE_PER_WEEK, and never a second one in the same month) someone who qualifies raises a demand.
static func _maybe_create_demand(today: int) -> void:
	if _demanded_this_month() or randf() > DEMAND_CHANCE_PER_WEEK:
		return
	var options: Array[Dictionary] = []
	for w in GameState.roster:
		if w.next_request_day > today or not find_open_for(w.wrestler_name).is_empty():
			continue
		var target: Wrestler = get_feud_demand_target(w)
		if target != null:
			options.append({"wrestler": w, "kind": "demand_feud", "target": target.wrestler_name})
		if wants_push(w):
			options.append({"wrestler": w, "kind": "demand_push", "target": ""})
	if options.is_empty():
		return
	var pick: Dictionary = options[randi() % options.size()]
	create_demand(pick["wrestler"], pick["kind"], pick["target"])


## Raises a demand: an Inbox message (linking to the Storylines screen, where it's answered) carrying message["demand"]. Returns the message.
static func create_demand(w: Wrestler, kind: String, target: String) -> Dictionary:
	var subject: String
	var body: String
	if kind == "demand_feud":
		subject = "%s demands a feud with %s" % [w.wrestler_name, target]
		body = "%s is frustrated with backstage tension and demands a formal program/feud with %s to settle it in the ring." % [w.wrestler_name, target]
	else:
		subject = "%s demands a push" % w.wrestler_name
		body = "%s feels they are on a career hot streak and demands a dedicated singles push." % w.wrestler_name
	var message: Dictionary = Inbox.post("Storylines", subject, body + " Answer it on the Storylines screen (Schedule & Card Flow).", "res://ui/screens/storylines_screen.tscn", "", w.wrestler_name)
	message["demand"] = {
		"kind": kind, "wrestler": w.wrestler_name, "target": target, "status": "open",
		"expires_day": GameState.get_total_days_elapsed() + EXPIRY_DAYS, "month": _this_month(),
	}
	w.next_request_day = GameState.get_total_days_elapsed() + COOLDOWN_DAYS
	return message


## Why a demand can't be granted right now ("" if it can): the storyline it asks for has to be startable.
static func check_can_grant_demand(message: Dictionary) -> String:
	var demand: Dictionary = get_demand(message)
	if GameState.get_wrestler_by_name(String(demand["wrestler"])) == null:
		return "%s is no longer on your roster." % demand["wrestler"]
	if demand["kind"] == "demand_feud":
		var pair: Array[String] = [String(demand["wrestler"]), String(demand["target"])]
		return Storylines.check_can_start("Feud", pair, "", true)
	var solo: Array[String] = [String(demand["wrestler"])]
	return Storylines.check_can_start("Push", solo)


## "Yes": starts the Feud (the wrestler is delighted: +8 morale, +6 opinion) or the Push. {"ok": bool, "text": String} - it stays open if
## the storyline can't start right now.
static func grant_demand(message: Dictionary) -> Dictionary:
	var problem: String = check_can_grant_demand(message)
	if problem != "":
		return {"ok": false, "text": problem}
	var demand: Dictionary = get_demand(message)
	var w: Wrestler = GameState.get_wrestler_by_name(String(demand["wrestler"]))
	demand["status"] = "resolved"
	if demand["kind"] == "demand_feud":
		var pair: Array[String] = [w.wrestler_name, String(demand["target"])]
		var story: Storyline = Storylines.start("Feud", pair)
		w.morale = clampi(w.morale + 8, 0, 100)
		Contracts.change_opinion(w, 6)
		return {"ok": true, "text": "%s gets their feud with %s: \"%s\" has started." % [w.wrestler_name, demand["target"], story.storyline_name]}
	var solo: Array[String] = [w.wrestler_name]
	var push: Storyline = Storylines.start("Push", solo)
	return {"ok": true, "text": "%s gets their push: \"%s\" has started." % [w.wrestler_name, push.storyline_name]}


## "No." A refused feud: -10 morale, -8 opinion, and their frustration goes on record in the Inbox. A refused push: their momentum is gone
## and -8 morale. Returns the outcome in words.
static func refuse_demand(message: Dictionary) -> String:
	var demand: Dictionary = get_demand(message)
	demand["status"] = "resolved"
	var w: Wrestler = GameState.get_wrestler_by_name(String(demand["wrestler"]))
	if w == null:
		return "They are no longer here."
	_apply_demand_refusal(w, demand)
	if demand["kind"] == "demand_feud":
		return "%s is furious that you won't give them %s." % [w.wrestler_name, demand["target"]]
	return "%s's hot streak fizzles out, and they blame you." % w.wrestler_name


static func _apply_demand_refusal(w: Wrestler, demand: Dictionary) -> void:
	if demand["kind"] == "demand_feud":
		w.morale = maxi(w.morale - 10, 0)
		Contracts.change_opinion(w, -8)
		Inbox.post("Talent", "%s is frustrated" % w.wrestler_name,
			"%s wanted to settle things with %s in the ring and you said no. The tension backstage isn't going anywhere." % [w.wrestler_name, demand["target"]],
			"wrestler:%s" % w.wrestler_name, "", w.wrestler_name)
	else:
		w.momentum = 0
		w.morale = maxi(w.morale - 8, 0)


## An unanswered demand counts as a refusal, and they feel ignored.
static func _expire_demand(message: Dictionary) -> void:
	var demand: Dictionary = get_demand(message)
	demand["status"] = "expired"
	var w: Wrestler = GameState.get_wrestler_by_name(String(demand["wrestler"]))
	if w == null:
		return
	_apply_demand_refusal(w, demand)
	Inbox.post("Talent", "%s feels ignored" % w.wrestler_name,
		"You never answered %s's demand, and they took that as a no." % w.wrestler_name, "wrestler:%s" % w.wrestler_name, "", w.wrestler_name)
