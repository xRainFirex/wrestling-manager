extends RefCounted
class_name HallOfFame

## THE HALL OF FAME - pure logic, no UI. Retired wrestlers (the alumni) who did enough - matches, title reigns, popularity, years with you - can be
## inducted, and YOU choose who, once a year:
##  - SEASON: from 1 November to 31 December (WINDOW_MONTHS). On 1 November the staff nominate the strongest cases in the Inbox ("X should be in the Hall
##    this year") and the fans start talking about them on the fan feed. You PICK up to MAX_CLASS legends (pick / withdraw) while the window is open.
##  - CEREMONY: on 1 January (monthly_update) the picks are inducted as the class of the year just ended. Inducting somebody delights the fans and the
##    sponsors a little, warms the legend to you (and to your shows: see Legends) and gets a fan reaction.
##  - SNUBS: a DESERVING legend (score >= DESERVE_SCORE) you leave out of the class is snubbed: the fans (and a little the sponsors) mark you down, the
##    legend's opinion of you drops, and the fans say so online. It grows each time the same person is passed over (Wrestler.hall_snubs), up to a cap per year.
## A candidate must have been retired for WAIT_DAYS and score MIN_SCORE. State: GameState.hall_of_fame (the inductees) and GameState.hall_state
## ({"season_year": int, "pending": Array[String] (this season's picks), "nominated": Array[String]}).

const WAIT_DAYS: int = 360
const MIN_SCORE: float = 45.0
const DESERVE_SCORE: float = 70.0
const MAX_CLASS: int = 3
const NOMINATIONS: int = 3
const WINDOW_MONTHS: Array[int] = [11, 12]
const SNUB_FANS: int = 3
const SNUB_SPONSORS: int = 1
const MAX_SNUB_HIT: int = 9
const SNUB_OPINION: int = 15
const INDUCT_OPINION: int = 30
const NOMINATORS: Array[String] = ["Talent Relations", "Head Trainer", "Road Agent"]


# --- Reading ----------------------------------------------------------------------------------------

static func _state() -> Dictionary:
	var state: Dictionary = GameState.hall_state
	if not state.has("pending"):
		state["pending"] = []
	if not state.has("nominated"):
		state["nominated"] = []
	if not state.has("season_year"):
		state["season_year"] = 0
	return state


## How strong a legend's case is (about 0-110): matches worked, title reigns and defences, how over they were, and time with you.
static func get_score(w: Wrestler) -> float:
	var defences: int = 0
	for reign in w.title_reigns:
		defences += reign.defences
	var score: float = minf(w.career_matches / 40.0, 30.0)
	score += minf(w.title_reigns.size() * 9.0 + defences / 2.0, 36.0)
	score += w.popularity / 4.0
	if w.ever_yours:
		score += 6.0
	return score


static func get_case_word(score: float) -> String:
	if score >= 90.0:
		return "A certainty"
	if score >= DESERVE_SCORE:
		return "A very strong case"
	if score >= 58.0:
		return "A good case"
	return "Borderline"


static func is_deserving(w: Wrestler) -> bool:
	return get_score(w) >= DESERVE_SCORE


static func is_member(w: Wrestler) -> bool:
	return w.hall_of_fame_year > 0


## Could this retired wrestler be inducted (ignoring whether the window is open)?
static func is_eligible(w: Wrestler) -> bool:
	if not w.retired or is_member(w) or not GameState.alumni.has(w):
		return false
	if GameState.get_total_days_elapsed() - w.retired_total_days < WAIT_DAYS:
		return false
	return get_score(w) >= MIN_SCORE


## The legends who could be inducted now, strongest case first.
static func get_candidates() -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for w in GameState.alumni:
		if is_eligible(w):
			found.append(w)
	found.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return get_score(a) > get_score(b))
	return found


static func is_window_open() -> bool:
	return WINDOW_MONTHS.has(GameState.current_month)


## The year this season's class belongs to (the ceremony is on 1 January after it).
static func get_class_year() -> int:
	return GameState.current_year


static func get_pending() -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for wrestler_name in _state()["pending"]:
		var w: Wrestler = GameState.find_wrestler_anywhere(wrestler_name)
		if w != null and not is_member(w):
			found.append(w)
	return found


static func is_pending(w: Wrestler) -> bool:
	return _state()["pending"].has(w.wrestler_name)


## Everyone in the Hall, newest class first (strongest case first within a class).
static func get_members() -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for entry in GameState.hall_of_fame:
		var w: Wrestler = GameState.find_wrestler_anywhere(entry["name"])
		if w != null:
			found.append(w)
	found.reverse()
	return found


## "A 3 time champion, 850 matches, ..." - why a legend is in the frame.
static func get_reasons(w: Wrestler) -> String:
	var parts: Array[String] = []
	if not w.title_reigns.is_empty():
		parts.append("%s" % UITheme.plural(w.title_reigns.size(), "title reign"))
	parts.append(UITheme.plural(w.career_matches, "match"))
	if w.popularity >= 65:
		parts.append("one of the most popular names of their day")
	if w.ever_yours:
		parts.append("worked for %s" % GameState.promotion.promotion_name)
	return ", ".join(parts)


# --- Your choice --------------------------------------------------------------------------------------

## "" or why this legend can't be picked for this year's class.
static func check_can_pick(w: Wrestler) -> String:
	if not is_window_open():
		return "Inductions are chosen in November and December."
	if is_pending(w):
		return "%s is already in this year's class." % w.wrestler_name
	if not is_eligible(w):
		return "%s isn't eligible (the case isn't strong enough, or they retired too recently)." % w.wrestler_name
	if _state()["pending"].size() >= MAX_CLASS:
		return "A class has at most %d inductees." % MAX_CLASS
	return ""


static func pick(w: Wrestler) -> String:
	var problem: String = check_can_pick(w)
	if problem != "":
		return problem
	_state()["pending"].append(w.wrestler_name)
	return ""


static func withdraw(w: Wrestler) -> String:
	if not is_window_open():
		return "The class is settled once the window closes."
	_state()["pending"].erase(w.wrestler_name)
	return ""


# --- The year ----------------------------------------------------------------------------------------------

## Every 1st of the month (after Career, which posts the year's awards on 1 January).
static func monthly_update() -> void:
	if GameState.promotion == null:
		return
	match GameState.current_month:
		11:
			open_season()
		12:
			_remind()
		1:
			hold_ceremony(GameState.current_year - 1)


## 1 November: a fresh list of picks, and the staff put their favourites forward.
static func open_season() -> void:
	var state: Dictionary = _state()
	state["season_year"] = GameState.current_year
	state["pending"] = []
	state["nominated"] = []
	var candidates: Array[Wrestler] = get_candidates()
	if candidates.is_empty():
		return
	for i in range(mini(NOMINATIONS, candidates.size())):
		var w: Wrestler = candidates[i]
		state["nominated"].append(w.wrestler_name)
		var score: float = get_score(w)
		var body: String = "%s should be in the Hall of Fame this year. %s: %s. %s" % [
			w.wrestler_name, get_case_word(score), get_reasons(w),
			"Leaving them out again would be a slap in the face to everyone who remembers them." if is_deserving(w) and w.hall_snubs > 0 else
			("Everybody in the locker room expects to see them get the call." if is_deserving(w) else "It would be a nice gesture, though there are stronger names.")]
		body += " You choose the class for %d (up to %d legends) on the Alumni screen, Hall of Fame tab, until the end of December." % [GameState.current_year, MAX_CLASS]
		Inbox.post("Talent", "%s should be in the Hall of Fame" % w.wrestler_name, body, "res://ui/screens/alumni_screen.tscn",
			"hall_nom:%d:%s" % [GameState.current_year, w.wrestler_name], NOMINATORS[i % NOMINATORS.size()])
	_fans_talk(candidates[0], "nominated")


## 1 December: a last reminder if the class is still empty and somebody deserving is waiting.
static func _remind() -> void:
	var state: Dictionary = _state()
	if int(state["season_year"]) != GameState.current_year or not state["pending"].is_empty():
		return
	for w in get_candidates():
		if is_deserving(w):
			Inbox.post("Talent", "The Hall of Fame class is still empty",
				"The window closes at the end of the month and nobody has been chosen. %s and others are waiting on your decision, and the fans are watching." % w.wrestler_name,
				"res://ui/screens/alumni_screen.tscn", "hall_remind:%d" % GameState.current_year, "Talent Relations")
			return


## 1 January: the ceremony. The picks go in; a deserving legend left out is snubbed.
static func hold_ceremony(year: int) -> void:
	var state: Dictionary = _state()
	if int(state["season_year"]) != year:
		return       # there was no season (a game that began after November)
	var inducted: Array[Wrestler] = []
	for wrestler_name in state["pending"].duplicate():
		var w: Wrestler = GameState.find_wrestler_anywhere(wrestler_name)
		if w != null and not is_member(w):
			induct(w, year)
			inducted.append(w)
	# Deserving legends who were left out.
	var hit: int = 0
	var snubbed: Array[Wrestler] = []
	for w in get_candidates():
		if is_deserving(w) and not inducted.has(w):
			snubbed.append(w)
	for w in snubbed:
		var points: int = mini(SNUB_FANS + w.hall_snubs, MAX_SNUB_HIT - hit)
		w.hall_snubs += 1
		w.opinion_of_you = clampi(w.opinion_of_you - SNUB_OPINION, 0, 100)
		if points <= 0:
			continue
		hit += points
		Boardroom.record_hit("fans", points, "The fans were angry that %s was left out of the Hall of Fame." % w.wrestler_name)
		Boardroom.record_hit("sponsors", SNUB_SPONSORS, "Sponsors disliked the Hall of Fame snub of %s." % w.wrestler_name)
		_fans_talk(w, "snubbed")
	var lines: Array[String] = []
	for w in inducted:
		lines.append("%s (%s)" % [w.wrestler_name, get_reasons(w)])
	var body: String = "The Hall of Fame class of %d: %s." % [year, "; ".join(lines)] if not lines.is_empty() else "The Hall of Fame held no induction ceremony for %d." % year
	if not snubbed.is_empty():
		var names: Array[String] = []
		for w in snubbed:
			names.append(w.wrestler_name)
		body += " Passed over: %s. The fans noticed." % ", ".join(names)
	Inbox.post("Board", "Hall of Fame class of %d" % year, body, "res://ui/screens/alumni_screen.tscn", "hall_class:%d" % year)
	state["pending"] = []
	state["nominated"] = []


## Makes a legend a Hall of Famer: fans and sponsors are pleased and the legend warms to you.
static func induct(w: Wrestler, year: int) -> void:
	w.hall_of_fame_year = year
	w.opinion_of_you = clampi(w.opinion_of_you + INDUCT_OPINION, 0, 100)
	GameState.hall_of_fame.append({"name": w.wrestler_name, "year": year, "score": int(round(get_score(w)))})
	Boardroom.record_boost("fans", 2, "%s was inducted into the Hall of Fame." % w.wrestler_name)
	Boardroom.record_boost("sponsors", 1, "%s's Hall of Fame induction reflected well on the promotion." % w.wrestler_name)
	_fans_talk(w, "inducted")


# --- The fans ------------------------------------------------------------------------------------------------

## The fans on the internet have something to say about a legend: `mood` is "nominated", "inducted" or "snubbed".
static func _fans_talk(w: Wrestler, mood: String) -> void:
	var name_text: String = w.wrestler_name
	var promo: String = GameState.promotion.promotion_name
	var lines: Dictionary = {}
	match mood:
		"inducted":
			lines = {
				"Old-timer": {"text": "%s in the Hall of Fame. Finally. That's the best thing %s has done all year." % [name_text, promo], "tone": 1},
				"Mark": {"text": "%s is a HALL OF FAMER! I am not crying, you are crying." % name_text, "tone": 1},
				"Purist": {"text": "Nobody worked a better match than %s in their day. Well deserved." % name_text, "tone": 1},
			}
		"snubbed":
			lines = {
				"Old-timer": {"text": "%s still not in the Hall of Fame? What are they waiting for? A miracle? Disgraceful, %s." % [name_text, promo], "tone": -1},
				"Hater": {"text": "%s snubbed %s again. Of course they did." % [promo, name_text], "tone": -1},
				"Purist": {"text": "Leaving %s out of the Hall of Fame tells you everything about how %s treats its history." % [name_text, promo], "tone": -1},
				"Insider": {"text": "Hearing %s is hurt about being passed over. Just saying." % name_text, "tone": -1},
			}
		_:
			lines = {
				"Old-timer": {"text": "If %s isn't in the Hall of Fame this year there is no justice in this business." % name_text, "tone": 1},
				"Mark": {"text": "Put %s in the Hall of Fame, %s! Do it!" % [name_text, promo], "tone": 1},
				"Insider": {"text": "Word is the staff are pushing for %s to go into the Hall this year." % name_text, "tone": 0},
			}
	Internet.fan_reaction(lines, "Hall of Fame: %s" % name_text, int(lines.values()[0]["tone"]), 3)
