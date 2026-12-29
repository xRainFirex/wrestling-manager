extends RefCounted
class_name Discipline

## BACKSTAGE DISCIPLINE - pure logic, no UI. Three things land you in front of the tribunal, each raised at the moment it happens:
##  - NO-SHOW: a wrestler booked for tonight simply doesn't turn up (check_no_show, called from the event page's _prepare_match). Their match is
##    cancelled like any other unavailability, but it was a choice, not bad luck, so you're asked what to do about it.
##  - STIFF WORK: an aggressive worker (especially one told to Steal the Show) leaves an opponent with a real injury (check_stiff_work, called right
##    after MatchEngine.book). Only a two-sided match (never a crowd match) names an aggressor.
##  - BRAWL: two wrestlers who already can't stand each other come to blows backstage (weekly_update).
## Every incident goes in GameState.discipline_incidents (the same shape as Social's online incidents: {id, day, date, wrestler, kind, target, text,
## status, response, outcome, handled_day}) and GameState.discipline_incident_raised is emitted, so MainLayout can pop up the decision (DisciplinePopup).
## Five answers (respond): WARN (a small dent to their mood), FINE (a show or two's wages, more for a serious offence), SUSPEND (SUSPEND_DAYS without
## pay - see Wrestler.suspended_until_day; they can't be booked until it lifts), TERMINATE (their contract ends for cause, at half the usual severance)
## or IGNORE (free, but the room notices what you tolerate). An incident left a week is ignored for you. A Locker Room Leader makes a brawl less likely
## (LockerRoom.get_argument_multiplier); nothing here softens a no-show or stiff work - that's on the wrestler, not the room.

const KINDS: Array[String] = ["no_show", "stiff_work", "brawl"]
const KIND_LABELS: Dictionary = {"no_show": "Didn't show up", "stiff_work": "Worked stiff and hurt someone", "brawl": "Backstage brawl"}
const MAX_OPEN: int = 3
const LEAVE_OPEN_DAYS: int = 7
const SUSPEND_DAYS: int = 30
## The fine is this many shows' wages - a no-show costs less than working someone over or throwing punches.
const FINE_SHOWS: Dictionary = {"no_show": 1, "stiff_work": 2, "brawl": 2}
const NO_SHOW_BASE: float = 0.006
const STIFF_BASE_CHANCE: float = 0.10
const STIFF_RECKLESS_MULT: float = 2.0
const BRAWL_BASE_CHANCE: float = 0.05


# --- Reading -----------------------------------------------------------------------------------

static func get_open() -> Array[Dictionary]:
	var open: Array[Dictionary] = []
	for incident in GameState.discipline_incidents:
		if incident["status"] == "open":
			open.append(incident)
	return open


static func is_suspended(w: Wrestler) -> bool:
	return w != null and w.suspended_until_day >= 0 and GameState.get_total_days_elapsed() < w.suspended_until_day


static func get_suspension_days_left(w: Wrestler) -> int:
	return maxi(w.suspended_until_day - GameState.get_total_days_elapsed(), 0)


static func get_fine(w: Wrestler, kind: String) -> int:
	return maxi(w.salary_per_show * int(FINE_SHOWS.get(kind, 1)), 150)


# --- No-shows ------------------------------------------------------------------------------------

## They were booked and otherwise available, but might just not turn up. Call once per booked wrestler at show-run time (see _prepare_match); true means
## the match must treat them as unavailable, and it also raises the incident.
static func check_no_show(w: Wrestler, show: Show) -> bool:
	if not Settings.get_value("discipline_incidents") or get_open().size() >= MAX_OPEN or randf() >= _no_show_chance(w):
		return false
	_create("no_show", w, "", "%s was booked for %s and simply didn't turn up." % [w.wrestler_name, show.show_name])
	return true


static func _no_show_chance(w: Wrestler) -> float:
	var chance: float = NO_SHOW_BASE
	if w.morale < 35:
		chance += 0.05
	elif w.morale < 50:
		chance += 0.02
	if w.opinion_of_you < 35:
		chance += 0.035
	return chance * maxf(0.25, 1.0 - 0.2 * w.warnings)


# --- Stiff work ------------------------------------------------------------------------------------

## Someone was hurt in this match - maybe bad luck, maybe the wrestler across from them worked them over. Call right after MatchEngine.book.
static func check_stiff_work(match_data: Dictionary, result: Dictionary) -> void:
	if not Settings.get_value("discipline_incidents") or get_open().size() >= MAX_OPEN or MatchTypes.is_royal(String(match_data["type"])) or match_data["sides"].size() != 2:
		return
	var injured_names: Array = result.get("injured_names", [])
	if injured_names.is_empty():
		return
	var reckless: bool = MatchTypes.get_match_directive(match_data) == "Steal the Show"
	for victim_name in injured_names:
		var victim: Wrestler = GameState.get_wrestler_by_name(String(victim_name))
		if victim == null:
			continue
		var aggressor: Wrestler = _find_aggressor(match_data, String(victim_name))
		if aggressor == null:
			continue
		var chance: float = STIFF_BASE_CHANCE * (STIFF_RECKLESS_MULT if reckless else 1.0) * clampf(aggressor.aggression / 60.0, 0.4, 2.2)
		if randf() < chance:
			_create("stiff_work", aggressor, victim.wrestler_name, "%s worked stiff, and %s came out of it with a real injury." % [aggressor.wrestler_name, victim.wrestler_name])
			return


## The most aggressive member of the side opposite the victim.
static func _find_aggressor(match_data: Dictionary, victim_name: String) -> Wrestler:
	var victim_side: int = -1
	for i in range(match_data["sides"].size()):
		if match_data["sides"][i].has(victim_name):
			victim_side = i
	if victim_side < 0:
		return null
	var best: Wrestler = null
	for i in range(match_data["sides"].size()):
		if i == victim_side:
			continue
		for wrestler_name in match_data["sides"][i]:
			var w: Wrestler = GameState.get_wrestler_by_name(String(wrestler_name))
			if w != null and (best == null or w.aggression > best.aggression):
				best = w
	return best


# --- Brawls ------------------------------------------------------------------------------------------

## Every Monday: a pair who already can't stand each other may come to blows. A respected Locker Room Leader makes it less likely.
static func weekly_update() -> void:
	if not Settings.get_value("discipline_incidents") or get_open().size() >= MAX_OPEN:
		return
	var multiplier: float = LockerRoom.get_argument_multiplier()
	var pairs: Array[Dictionary] = Relationships.get_roster_pairs(Relationships.FRIEND)
	pairs.shuffle()
	for pair in pairs:
		if int(pair["v"]) > Relationships.DISLIKE:
			continue
		if randf() < BRAWL_BASE_CHANCE * multiplier:
			var a: Wrestler = pair["a"]
			var b: Wrestler = pair["b"]
			# The more volatile (or more aggressive) of the two throws the first punch.
			var starter: Wrestler = a if a.aggression >= b.aggression else b
			var other: Wrestler = b if starter == a else a
			_create("brawl", starter, other.wrestler_name, "%s and %s came to blows backstage." % [starter.wrestler_name, other.wrestler_name])
			return


# --- Creating and answering -----------------------------------------------------------------------------

static func _create(kind: String, w: Wrestler, target: String, text: String) -> Dictionary:
	var today: int = GameState.get_total_days_elapsed()
	var incident: Dictionary = {
		"id": int(GameState.discipline_state.get("next_id", 1)), "day": today, "date": GameState.get_date_from_total_days(today),
		"wrestler": w.wrestler_name, "kind": kind, "target": target, "text": text,
		"status": "open", "response": "", "outcome": "", "handled_day": -1,
	}
	GameState.discipline_state["next_id"] = int(incident["id"]) + 1
	GameState.discipline_incidents.append(incident)
	while GameState.discipline_incidents.size() > 30:
		GameState.discipline_incidents.pop_front()
	Inbox.post("Roster", "%s: %s" % [KIND_LABELS[kind], w.wrestler_name], "%s Decide how to handle it." % text,
		"res://ui/screens/locker_room_screen.tscn", "discipline:%d" % int(incident["id"]), "Talent Relations")
	GameState.discipline_incident_raised.emit(incident)
	return incident


## The answers on offer: [{"id", "label", "hint", "enabled", "reason"}].
static func get_options(incident: Dictionary) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	var w: Wrestler = GameState.get_wrestler_by_name(incident["wrestler"])
	if w == null:
		return options
	var kind: String = String(incident["kind"])
	options.append({"id": "warn", "label": "Official warning (%s so far)" % UITheme.plural(w.warnings, "warning"), "hint": "A small dent to their mood. They will think twice next time.", "enabled": true, "reason": ""})
	options.append({"id": "fine", "label": "Fine them %s" % UITheme.money(get_fine(w, kind)), "hint": "Money for the promotion, and the board approves of discipline - but they will resent it.", "enabled": true, "reason": ""})
	options.append({"id": "suspend", "label": "Suspend for %d days, without pay" % SUSPEND_DAYS, "hint": "They can't be booked until it's over, and earn nothing while it lasts. A real dent to their mood and their opinion of you.", "enabled": true, "reason": ""})
	options.append({"id": "terminate", "label": "Terminate their contract", "hint": "Let them go for cause, at half the usual severance. The locker room still feels it, the way any release lands.", "enabled": true, "reason": ""})
	options.append({"id": "ignore", "label": "Let it go", "hint": "Free now, but the room notices what you tolerate.", "enabled": true, "reason": ""})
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
		match response:
			"warn":
				w.warnings += 1
				w.last_warning_day = GameState.get_total_days_elapsed()
				w.morale = clampi(w.morale - 3, 0, 100)
				Contracts.change_opinion(w, -2)
				text = "%s is given an official warning (%s now)." % [w.wrestler_name, UITheme.plural(w.warnings, "warning")]
			"fine":
				var amount: int = get_fine(w, String(incident["kind"]))
				Finances.record_income("Fines", amount, "Fine - %s" % w.wrestler_name)
				w.morale = clampi(w.morale - 8, 0, 100)
				Contracts.change_opinion(w, -6)
				Boardroom.record_boost("board", 1, "The board approves of you disciplining %s." % w.wrestler_name)
				text = "%s is fined %s. They are not happy." % [w.wrestler_name, UITheme.money(amount)]
			"suspend":
				w.suspended_until_day = GameState.get_total_days_elapsed() + SUSPEND_DAYS
				w.morale = clampi(w.morale - 15, 0, 100)
				Contracts.change_opinion(w, -12)
				Boardroom.record_boost("board", 1, "The board approves of you disciplining %s." % w.wrestler_name)
				text = "%s is suspended without pay until %s." % [w.wrestler_name, GameState.get_date_from_total_days(w.suspended_until_day)]
			"terminate":
				var impact: Dictionary = Contracts.get_release_impact(w)
				impact["severance"] = int(impact["severance"] / 2)
				Finances.record_expense("Wages", int(impact["severance"]), "Severance (for cause) - %s" % w.wrestler_name)
				FreeAgency.remove_from_roster(w, "was let go for cause")
				Contracts.apply_release_impact(w, impact)
				FreeAgency.add_to_pool(w)
				Career.on_released(w)
				text = "%s's contract is terminated for cause." % w.wrestler_name
			"ignore":
				w.morale = clampi(w.morale + 1, 0, 100)
				text = "You let it go."
			_:
				return {"ok": false, "text": "Unknown answer."}
	incident["status"] = "resolved"
	incident["response"] = response
	incident["outcome"] = text
	incident["handled_day"] = GameState.get_total_days_elapsed()
	return {"ok": true, "text": text}


# --- Time passing -----------------------------------------------------------------------------------

## Every day: an incident left for a week is ignored for you, and a finished suspension lifts.
static func daily_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for incident in get_open():
		if today - int(incident["day"]) >= LEAVE_OPEN_DAYS:
			var result: Dictionary = respond(incident, "ignore")
			if result["ok"]:
				incident["outcome"] = "Left for a week, so it was ignored. " + String(incident["outcome"])
	for w in GameState.roster:
		if w.suspended_until_day >= 0 and today >= w.suspended_until_day:
			w.suspended_until_day = -1
