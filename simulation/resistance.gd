extends RefCounted
class_name Resistance

## CREATIVE RESISTANCE - pure logic, no UI. Big names have opinions about how they are booked. When you run a show, a
## Star or Icon on the losing side of a match (see Contracts.get_influence) may object:
## - "job": they are booked to lose to someone well below them in standing (a GAP of STANDING_GAP or more), or
## - "title_loss": they are the champion and are booked to lose the belt (unless they are being beaten by someone clearly better).
## Whether they object depends on how patient they are (half opinion of you, half morale): the bigger the gap, the more it takes to
## swallow it. A wrestler with a CREATIVE CONTROL clause in their contract (Wrestler.creative_control, granted in a negotiation
## for a slightly lower wage) always objects to being asked to do the job or lose the title.
## An UNBUILT upset - one no storyline between them explains - is where a HEAD BOOKER earns their keep: they sell the finish backstage,
## so the patience it takes is multiplied by Staff.get_upset_penalty_multiplier() (1.0 with none, down to 0.7; see get_upset_multiplier).
##
## The event page forecasts the objections (find_objections is pure) and, when you press Run Show, a popup asks how to handle each
## one (respond): CHANGE THE FINISH so the objector wins ("alter"), make a PROMISE ("promise": they do the job on your word), FORCE
## it through ("force": they are furious, and may WALK OUT), or SCRAP the match. Forcing it against a contract clause is a breach
## and costs far more. A walkout (Wrestler.walkout_from_day .. walkout_until_day) takes them off your roster's bookable list for
## two to four weeks (starting the next day, so they still work the show they were forced on) and shakes the locker room.
## Winners are always chosen by the booker - this is about how the wrestlers take it, never about who wins by chance.

const MIN_INFLUENCE: int = 60                 # "Star"
const STANDING_GAP: float = 15.0
const MAX_OBJECTIONS: int = 3
const CLAUSE_DISCOUNT: float = 0.07
const WALKOUT_MORALE: int = 25
const WALKOUT_DAYS_MIN: int = 14
const WALKOUT_DAYS_MAX: int = 28
## What forcing it through costs: morale and opinion lost, without and with a creative control clause (a breach).
const FORCE_COST: Dictionary = {"morale": 12, "opinion": 8}
const BREACH_COST: Dictionary = {"morale": 20, "opinion": 15}
const ALTER_DISPLACED_MORALE: int = 3
const PROMISE_MORALE: int = 2
const RETURN_MORALE: int = 8
const KINDS: Array[String] = ["job", "title_loss", "boundary"]
## (Phase 84) A BOUNDARY objection: a worker booked (with the Match Builder's "override boundaries") into something they won't do (see
## MatchTypes.check_boundaries). It is acute - always raised, whoever they are, never trimmed by MAX_OBJECTIONS - and can only be forced
## or scrapped: forcing costs BOUNDARY_FORCE_COST, unsettles the whole locker room (BOUNDARY_UNREST - morale off everyone else, and
## roster confidence), and they walk out if it leaves morale under BOUNDARY_WALKOUT_MORALE or their opinion of you under
## BOUNDARY_WALKOUT_OPINION. An ABSOLUTE boundary (MatchTypes.ABSOLUTE_BOUNDARIES) can't be booked at all, so never gets this far.
const BOUNDARY_FORCE_COST: Dictionary = {"morale": 25, "opinion": 20}
const BOUNDARY_UNREST: int = 1
const BOUNDARY_ROSTER_HIT: int = 3
const BOUNDARY_WALKOUT_MORALE: int = 40
const BOUNDARY_WALKOUT_OPINION: int = 30
## ATTITUDES: a selfless veteran (30+, high teamwork and work rate, low aggression) willingly puts over a rising star or takes a storyline loss; a selfish star
## (a Star with poor teamwork who is aggressive or thinks a lot of themselves) is harder to book: less patient, objects to smaller gaps, and walks out more easily.
const SELFLESS: String = "Selfless veteran"
const SELFISH: String = "Selfish star"
const SELFLESS_MIN_AGE: int = 30
const SELFLESS_MIN_TEAMWORK: int = 65
const SELFLESS_MIN_WORK_RATE: int = 60
const SELFLESS_MAX_AGGRESSION: int = 40
const SELFISH_MAX_TEAMWORK: int = 45
const SELFISH_PATIENCE_PENALTY: float = 10.0
const SELFISH_GAP_REDUCTION: float = 5.0
const SELFISH_WALKOUT_MARGIN: int = 10
## Even a selfless veteran with a creative control clause objects if the winner is this far below them (a real burial).
const SELFLESS_CLAUSE_GAP: float = 25.0
## A selfless veteran who loses to someone this far below them is thanked for it (see on_result).
const PUT_OVER_GAP: float = 8.0


# --- Standing and objections ---------------------------------------------------------------------

## How big a name someone is for the purpose of "who should beat whom": ability, popularity and star power.
static func get_standing(w: Wrestler) -> float:
	return w.get_overall_rating() * 0.4 + w.popularity * 0.4 + w.star_power * 0.2


static func get_patience(w: Wrestler) -> float:
	return (w.opinion_of_you + w.morale) / 2.0 - (SELFISH_PATIENCE_PENALTY if is_selfish(w) else 0.0)


## SELFLESS, SELFISH, or "" (an ordinary attitude).
static func get_attitude(w: Wrestler) -> String:
	if is_selfless(w):
		return SELFLESS
	if is_selfish(w):
		return SELFISH
	return ""


static func is_selfless(w: Wrestler) -> bool:
	return w.age >= SELFLESS_MIN_AGE and w.teamwork >= SELFLESS_MIN_TEAMWORK and w.work_rate >= SELFLESS_MIN_WORK_RATE and w.aggression <= SELFLESS_MAX_AGGRESSION


static func is_selfish(w: Wrestler) -> bool:
	return Contracts.get_influence(w) >= MIN_INFLUENCE and w.teamwork <= SELFISH_MAX_TEAMWORK and (w.aggression >= 55 or w.star_power >= 70) and not is_selfless(w)


## Would this wrestler (if selfless) happily lose to these winners? Yes to a rising star or someone on a hot streak, and to any storyline loss - unless they
## hold a creative control clause and the gap is a real burial.
static func would_put_over(w: Wrestler, winners: Array[String], match_data: Dictionary, gap: float) -> bool:
	if not is_selfless(w):
		return false
	if w.creative_control and gap >= SELFLESS_CLAUSE_GAP:
		return false
	if not Storylines.find_related_sides(match_data["sides"]).is_empty():
		return true
	for winner_name in winners:
		var winner: Wrestler = GameState.get_wrestler_by_name(winner_name)
		# ...or their own protege.
		if winner != null and (Contracts.is_rising(winner) or winner.momentum >= 10 or winner.mentor_name == w.wrestler_name):
			return true
	return false


## The objections this show would draw if it ran now, biggest names first (at most MAX_OBJECTIONS). Each is
## {"match" (the booked match itself), "wrestler", "kind", "opponents" (the winning side's names), "gap", "title",
## "clause", "influence"}. Only your own roster is considered, and only matches not yet run.
static func find_objections(show: Show) -> Array[Dictionary]:
	var found: Array[Dictionary] = _scan(show, false)
	found.sort_custom(func(a: Dictionary, b: Dictionary): return int(a["influence"]) > int(b["influence"]))
	if found.size() > MAX_OBJECTIONS:
		found.resize(MAX_OBJECTIONS)
	# (Phase 84) Boundary objections come first, and all of them.
	var acute: Array[Dictionary] = find_boundary_objections(show)
	acute.append_array(found)
	return acute


## (Phase 84) The boundary objections on a show not yet run: every overridden breach (MatchTypes.check_boundaries on a match booked with
## "override_boundaries") not already forced through. Each is an objection (see find_objections) of kind "boundary", with "boundary" (the
## key) and "text" (the refusal).
static func find_boundary_objections(show: Show) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if show.is_completed or show.is_cancelled:
		return found
	for match_data in show.matches:
		if String(match_data["result"]) != "" or not bool(match_data.get("override_boundaries", false)):
			continue
		var forced: Array = match_data.get("boundaries_forced", [])
		for breach in MatchTypes.check_boundaries(match_data):
			var w: Wrestler = GameState.get_wrestler_by_name(String(breach["wrestler"]))
			if w == null or bool(breach["absolute"]) or forced.has(w.wrestler_name):
				continue
			found.append({
				"match": match_data, "wrestler": w.wrestler_name, "kind": "boundary", "boundary": breach["key"], "text": breach["text"],
				"opponents": [] as Array[String], "gap": 0.0, "title": "", "clause": false, "influence": Contracts.get_influence(w), "willing": false,
			})
	return found


## Selfless veterans on this show who would have objected to losing but are happy to put someone over: [{"wrestler", "opponents", "title", "gap", "kind"}].
static func find_willing(show: Show) -> Array[Dictionary]:
	var willing: Array[Dictionary] = []
	for entry in _scan(show, true):
		if bool(entry["willing"]):
			willing.append(entry)
	return willing


static func _scan(show: Show, include_willing: bool) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if show.is_completed or show.is_cancelled:
		return found
	for match_data in show.matches:
		if String(match_data["result"]) != "" or MatchTypes.is_royal(match_data["type"]) or MatchTypes.is_draw(match_data):
			continue
		var winner_side: int = int(match_data["winner_side"])
		var sides: Array = match_data["sides"]
		if winner_side < 0 or winner_side >= sides.size():
			continue
		var best_standing: float = 0.0
		var winners: Array[String] = []
		for wrestler_name in sides[winner_side]:
			winners.append(wrestler_name)
			var winner: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
			if winner != null:
				best_standing = maxf(best_standing, get_standing(winner))
		for side_index in range(sides.size()):
			if side_index == winner_side:
				continue
			for wrestler_name in sides[side_index]:
				var objection: Dictionary = _check(match_data, wrestler_name, winners, best_standing, include_willing)
				if not objection.is_empty():
					found.append(objection)
	return found


## What a selfless veteran's willingness is worth once the match has been run: if they lost to a much lower-standing wrestler or a rising star they are thanked with
## a little morale and opinion, a bond with whoever they put over, and the winner gets a rub. Returns notes for the match result.
static func on_result(match_data: Dictionary) -> Array[String]:
	var notes: Array[String] = []
	if MatchTypes.is_royal(String(match_data["type"])) or MatchTypes.is_draw(match_data):
		return notes
	var sides: Array = match_data["sides"]
	var winner_side: int = int(match_data["winner_side"])
	if winner_side < 0 or winner_side >= sides.size():
		return notes
	var winners: Array[Wrestler] = []
	var best_standing: float = 0.0
	for wrestler_name in sides[winner_side]:
		var winner: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if winner != null:
			winners.append(winner)
			best_standing = maxf(best_standing, get_standing(winner))
	if winners.is_empty():
		return notes
	for i in range(sides.size()):
		if i == winner_side:
			continue
		for wrestler_name in sides[i]:
			var loser: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
			if loser == null or not is_selfless(loser):
				continue
			var gap: float = get_standing(loser) - best_standing
			var rising: bool = false
			for winner in winners:
				if Contracts.is_rising(winner) or winner.momentum >= 10:
					rising = true
			if gap < PUT_OVER_GAP and not (rising and gap > 0.0):
				continue
			loser.morale = clampi(loser.morale + 2, 0, 100)
			Contracts.change_opinion(loser, 1)
			for winner in winners:
				winner.popularity = clampi(winner.popularity + 1, 0, 100)
				Relationships.change(loser, winner, 4, "Put them over")
			notes.append("Note: %s put %s over without a fuss." % [Personas.display_of(loser), MatchTypes.join_names(sides[winner_side])])
	return notes


## `include_willing`: also report a selfless veteran who WOULD have objected but is happy to do it (marked "willing": true) - see find_willing.
static func _check(match_data: Dictionary, wrestler_name: String, winners: Array[String], winner_standing: float, include_willing: bool = false) -> Dictionary:
	var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
	if w == null or is_walked_out(w):
		return {}
	var influence: int = Contracts.get_influence(w)
	if influence < MIN_INFLUENCE:
		return {}
	var gap: float = get_standing(w) - winner_standing
	var title_name: String = ""
	var champion: bool = false
	if match_data["is_title_match"]:
		for title in GameState.titles:
			if title.title_name == match_data["title_name"] and title.is_active and not title.is_vacant and title.holder_names.has(wrestler_name):
				champion = true
				title_name = title.title_name
	# A finish that protects the loser (a DQ, a count-out, interference) is no "job", and the title doesn't change hands on a DQ or count-out:
	# booking one is how you keep a star happy while someone else gets the win.
	var finish: String = MatchTypes.get_match_finish(match_data)
	var protected_finish: bool = not MatchTypes.is_clean_finish(finish)
	var kind: String = ""
	var required: float = 0.0
	if champion and gap > -10.0:
		if not MatchTypes.finish_changes_title(finish):
			return {}
		kind = "title_loss"
		required = 70.0 + maxf(gap, 0.0) * 0.3
	elif gap >= STANDING_GAP - (SELFISH_GAP_REDUCTION if is_selfish(w) else 0.0):
		if protected_finish:
			return {}
		kind = "job"
		required = 45.0 + gap * 0.8
	else:
		return {}
	required *= get_upset_multiplier(match_data, w)
	if not w.creative_control and get_patience(w) >= required:
		return {}
	# A selfless veteran doesn't mind: no objection (find_willing reports them).
	var willing: bool = would_put_over(w, winners, match_data, gap)
	if willing and not include_willing:
		return {}
	return {
		"match": match_data, "wrestler": wrestler_name, "kind": kind, "opponents": winners, "gap": gap,
		"title": title_name, "clause": w.creative_control, "influence": influence, "willing": willing,
	}


## What the patience a loss demands is multiplied by for this match: a Head Booker's softening (Staff.get_upset_penalty_multiplier,
## 1.0 down to 0.7) when no storyline between the sides builds it up, else 1.0. A creative control clause still always objects.
## (Phase 79) With `w` given, also who is asking (Career.get_patience_multiplier): veterans respect an established booker, selfish stars
## push back on a young one who isn't yet Respected.
static func get_upset_multiplier(match_data: Dictionary, w: Wrestler = null) -> float:
	var booker: float = Career.get_patience_multiplier(w) if w != null else 1.0
	if not Storylines.find_related_sides(match_data["sides"]).is_empty():
		return booker
	return Staff.get_upset_penalty_multiplier() * booker


## "Rocco Drake doesn't want to lose to Pax Ford, who is well below him." (for the concerns card and the popup)
static func describe(objection: Dictionary) -> String:
	if objection["kind"] == "boundary":
		return "%s You overrode it when you booked %s." % [objection["text"], MatchTypes.describe_match(objection["match"])]
	var opponents: String = MatchTypes.join_names(objection["opponents"])
	if objection["kind"] == "title_loss":
		return "%s doesn't want to drop the %s to %s." % [objection["wrestler"], objection["title"], opponents]
	return "%s doesn't want to lose to %s, who is well below them in standing." % [objection["wrestler"], opponents]


## What forcing it would do to this wrestler: {"morale", "opinion" (points lost), "breach", "walkout" (would they walk out?)}.
## (Phase 84) `objection` given and a "boundary" one: BOUNDARY_FORCE_COST, and the stricter walkout test ("boundary": true in the result).
static func preview_force(w: Wrestler, objection: Dictionary = {}) -> Dictionary:
	if String(objection.get("kind", "")) == "boundary":
		var morale_left: int = w.morale - int(BOUNDARY_FORCE_COST["morale"])
		var opinion_left: int = w.opinion_of_you - int(BOUNDARY_FORCE_COST["opinion"])
		return {"morale": int(BOUNDARY_FORCE_COST["morale"]), "opinion": int(BOUNDARY_FORCE_COST["opinion"]), "breach": false, "boundary": true,
			"walkout": morale_left < BOUNDARY_WALKOUT_MORALE or opinion_left < BOUNDARY_WALKOUT_OPINION}
	var cost: Dictionary = BREACH_COST if w.creative_control else FORCE_COST
	var morale_after: int = w.morale - int(cost["morale"])
	var opinion_after: int = w.opinion_of_you - int(cost["opinion"])
	var walkout: bool = morale_after < WALKOUT_MORALE + (SELFISH_WALKOUT_MARGIN if is_selfish(w) else 0) or (w.creative_control and opinion_after < 40)
	return {"morale": int(cost["morale"]), "opinion": int(cost["opinion"]), "breach": w.creative_control, "walkout": walkout}


# --- Handling an objection ------------------------------------------------------------------------

## Carries out the booker's answer. `response`: "alter", "promise" (with `promise_kind`, one of Promises.get_offerable_kinds), "force" or
## "scrap". Returns {"ok": bool, "text": String, "walked_out": bool}.
static func respond(show: Show, objection: Dictionary, response: String, promise_kind: String = "") -> Dictionary:
	var w: Wrestler = GameState.get_wrestler_by_name(objection["wrestler"])
	var match_data: Dictionary = objection["match"]
	if w == null:
		return {"ok": false, "text": "They are no longer on the roster.", "walked_out": false}
	# (Phase 84) A boundary can only be forced through or the match scrapped.
	if objection["kind"] == "boundary":
		if response == "force":
			return _force_boundary(w, objection)
		if response != "scrap":
			return {"ok": false, "text": "Nothing will change their mind: force it or scrap the match.", "walked_out": false}
	match response:
		"alter":
			var sides: Array = match_data["sides"]
			for side_index in range(sides.size()):
				if sides[side_index].has(w.wrestler_name):
					# Whoever was going to win is left disappointed.
					for winner_name in objection["opponents"]:
						var displaced: Wrestler = GameState.get_wrestler_by_name(winner_name)
						if displaced != null:
							displaced.morale = clampi(displaced.morale - ALTER_DISPLACED_MORALE, 0, 100)
					match_data["winner_side"] = side_index
					return {"ok": true, "text": "The finish is changed: %s goes over." % w.wrestler_name, "walked_out": false}
			return {"ok": false, "text": "They aren't in that match.", "walked_out": false}
		"promise":
			if not Promises.get_offerable_kinds().has(promise_kind):
				return {"ok": false, "text": "Choose what to promise.", "walked_out": false}
			Promises.make(w, promise_kind)
			w.morale = clampi(w.morale - PROMISE_MORALE, 0, 100)
			return {"ok": true, "text": "%s will do the job, on your word: %s." % [w.wrestler_name, String(Promises.KINDS[promise_kind]["text"])], "walked_out": false}
		"force":
			var preview: Dictionary = preview_force(w)
			w.morale = clampi(w.morale - int(preview["morale"]), 0, 100)
			Contracts.change_opinion(w, -int(preview["opinion"]))
			w.momentum = clampi(w.momentum - 5, -50, 50)
			var text: String = "%s does the job, furious." % w.wrestler_name
			if bool(preview["breach"]):
				text = "You overrode %s's creative control: a breach of contract. They do the job, livid." % w.wrestler_name
				Boardroom.record_hit("roster", 3, "%s's creative control was ignored." % w.wrestler_name)
			var walked: bool = bool(preview["walkout"])
			if walked:
				_walk_out(w)
				text += " They will walk out after the show."
			return {"ok": true, "text": text, "walked_out": walked}
		"scrap":
			show.matches.erase(match_data)
			return {"ok": true, "text": "The match is scrapped.", "walked_out": false}
	return {"ok": false, "text": "Unknown answer.", "walked_out": false}


## (Phase 84) Forcing a worker across a boundary: BOUNDARY_FORCE_COST, momentum, the locker room's unrest (everyone else's morale and the
## roster's confidence), maybe a walkout; the match remembers they were forced so it isn't raised again.
static func _force_boundary(w: Wrestler, objection: Dictionary) -> Dictionary:
	var preview: Dictionary = preview_force(w, objection)
	w.morale = clampi(w.morale - int(preview["morale"]), 0, 100)
	Contracts.change_opinion(w, -int(preview["opinion"]))
	w.momentum = clampi(w.momentum - 5, -50, 50)
	var match_data: Dictionary = objection["match"]
	var forced: Array = match_data.get("boundaries_forced", [])
	forced.append(w.wrestler_name)
	match_data["boundaries_forced"] = forced
	for other in GameState.roster:
		if other != w:
			other.morale = clampi(other.morale - BOUNDARY_UNREST, 0, 100)
	Boardroom.record_hit("roster", BOUNDARY_ROSTER_HIT, "You forced %s to %s." % [w.wrestler_name, Wrestler.BOUNDARY_ACTIONS.get(String(objection["boundary"]), "cross a line")])
	var text: String = "%s goes through with it, livid - and the whole locker room heard about it." % w.wrestler_name
	var walked: bool = bool(preview["walkout"])
	if walked:
		_walk_out(w)
		text += " They will walk out after the show."
	return {"ok": true, "text": text, "walked_out": walked}


# --- Walkouts ---------------------------------------------------------------------------------------

## They will walk out from tomorrow, for two to four weeks.
static func _walk_out(w: Wrestler) -> void:
	var today: int = GameState.get_total_days_elapsed()
	w.walkout_from_day = today + 1
	w.walkout_until_day = w.walkout_from_day + randi_range(WALKOUT_DAYS_MIN, WALKOUT_DAYS_MAX)
	Boardroom.record_hit("roster", 4, "%s walked out on the promotion." % w.wrestler_name)
	Boardroom.record_hit("board", 2, "%s's walkout embarrassed the board." % w.wrestler_name)
	Inbox.post("Roster", "%s has walked out" % w.wrestler_name,
		"%s is refusing to work until %s. They can't be booked until then, and the locker room is watching how you handle it." % [w.wrestler_name, GameState.get_date_from_total_days(w.walkout_until_day)],
		"wrestler:%s" % w.wrestler_name, "walkout:%s:%d" % [w.wrestler_name, today])


static func is_walked_out(w: Wrestler) -> bool:
	var today: int = GameState.get_total_days_elapsed()
	return w.walkout_from_day >= 0 and today >= w.walkout_from_day and today < w.walkout_until_day


static func get_walkout_days_left(w: Wrestler) -> int:
	return maxi(w.walkout_until_day - GameState.get_total_days_elapsed(), 0)


## Every day: a wrestler who has walked out comes back, calmer.
static func daily_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for w in GameState.roster:
		if w.walkout_until_day >= 0 and today >= w.walkout_until_day:
			w.walkout_from_day = -1
			w.walkout_until_day = -1
			w.morale = clampi(w.morale + RETURN_MORALE, 0, 100)
			Inbox.post("Roster", "%s is back" % w.wrestler_name,
				"%s has ended their walkout and is ready to be booked again." % w.wrestler_name,
				"wrestler:%s" % w.wrestler_name, "walkback:%s:%d" % [w.wrestler_name, today])
