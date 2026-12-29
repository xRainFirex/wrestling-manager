extends RefCounted
class_name StaffMeeting

## THE MONTHLY STAFF MEETING - pure logic, no UI. On the 1st of every month your department heads report to you in one Inbox message (category Staff, from "Staff Meeting"):
##  - Head Trainer:     who isn't developing, who is nearing their ceiling, and which veterans could mentor which youngsters (see Mentorship)
##  - Physio:           who is run down, who keeps getting hurt, and (with a good physio) who is injury-prone
##  - Talent Relations: the locker room's mood and how it has moved since last month, the unhappiest people, brewing arguments and unhappy characters
##  - Production Manager: your production values against what the TV networks expect (see Production)
##  - Head Booker (phase 62, only if you have one): card-layout advice for the next show (an opener, a main event, a cool-down, a death spot,
##    double bookings - CardFlow) and booking suggestions (a hot storyline whose payoff is due, a cold one to feed, a vacant title, a top
##    star with nothing to do). A better Head Booker spots more.
## A department you haven't staffed says so - you're flying blind there. How much they can tell you depends on how good they are: a weak Head Trainer only notices that
## "some of the youngsters" aren't improving, a strong one names them. Names in the message are links (see Inbox).

const MAX_LISTED: int = 4
const RUN_DOWN_BELOW: int = 60
const RECURRING_DAYS: int = 90
const RECURRING_COUNT: int = 2
const ARGUMENT_BELOW: int = -25
const MORALE_MOVE: int = 2


## The month's meeting: [{"role": String, "who": String (the person, or ""), "lines": Array[String]}], one section per department.
static func build_sections() -> Array[Dictionary]:
	var sections: Array[Dictionary] = []
	for role in ["Head Trainer", "Physio", "Talent Relations"]:
		var members: Array[StaffMember] = Staff.get_members(role)
		var section: Dictionary = {"role": role, "who": "", "lines": [] as Array[String]}
		if members.is_empty():
			section["lines"].append(_missing_line(role))
		else:
			section["who"] = members[0].staff_name
			var strength: float = Staff.get_strength(role)
			match role:
				"Head Trainer":
					section["lines"] = _head_trainer_lines(strength)
				"Physio":
					section["lines"] = _physio_lines(strength)
				_:
					section["lines"] = _talent_relations_lines(strength)
		sections.append(section)
	var producers: Array[StaffMember] = Staff.get_members("Production Manager")
	if not producers.is_empty():
		sections.append({"role": "Production Manager", "who": producers[0].staff_name, "lines": _production_lines()})
	var bookers: Array[StaffMember] = Staff.get_members("Head Booker")
	if not bookers.is_empty():
		sections.append({"role": "Head Booker", "who": bookers[0].staff_name, "lines": _head_booker_lines(Staff.get_strength("Head Booker"))})
	return sections


# --- Head Booker (phase 62) ------------------------------------------------------------------------

## Card-layout advice for the next show still to run, then booking suggestions - up to _listed(strength) of the latter.
static func _head_booker_lines(strength: float) -> Array[String]:
	var lines: Array[String] = []
	var upcoming: Array[Show] = Storylines.get_upcoming_shows(1)
	if upcoming.is_empty():
		lines.append("There's nothing on the calendar - we need a show booked before I can plan a card.")
	else:
		var next: Show = upcoming[0]
		var main: Array[Dictionary] = CardFlow.get_main_card_matches(next)
		if main.is_empty():
			lines.append("%s has no matches yet. Start with the main event and build down: a hot opener, then your best storyline match last." % next.show_name)
		else:
			# The match with the most star power should close the show.
			var biggest: Dictionary = {}
			var biggest_draw: float = -1.0
			for match_data in main:
				var draw: float = _star_power(match_data)
				if draw > biggest_draw:
					biggest_draw = draw
					biggest = match_data
			if main.size() >= 3 and not is_same(biggest, main[-1]):
				lines.append("Card layout: on %s, %s has the most star power - it should be the main event, not %s." % [next.show_name, MatchTypes.describe_match(biggest), MatchTypes.describe_match(main[-1])])
			var risk: String = CardFlow.get_death_spot_risk(next)
			if risk != "":
				lines.append("Card layout: %s" % risk)
			if not CardFlow.get_double_bookings(next).is_empty():
				lines.append("Card layout: somebody is working twice on %s - that wears them down and the crowd notices." % next.show_name)
			var talking: int = 0
			for segment in next.segments:
				if CardFlow.TALKING_SEGMENTS.has(String(segment.get("kind", ""))):
					talking += 1
			if main.size() >= 4 and talking == 0:
				lines.append("Card layout: put a promo or an interview between the big matches on %s to let the crowd breathe." % next.show_name)
	# Booking suggestions.
	var suggestions: Array[String] = []
	for story in Storylines.get_active():
		if Storylines.is_payoff_stage(story) and story.heat >= 60:
			suggestions.append("%s is red hot and ready for its payoff - book it on a big show." % story.storyline_name)
		elif Storylines.get_days_unfed(story) >= 21:
			suggestions.append("%s hasn't been fed for %d days - a segment would stop it going cold." % [story.storyline_name, Storylines.get_days_unfed(story)])
	for title in GameState.titles:
		if title.is_active and title.is_vacant:
			suggestions.append("The %s is vacant - a tournament or a title match would crown someone." % title.title_name)
	var busy: Array[String] = []
	for show in Storylines.get_upcoming_shows(2):
		busy.append_array(Market.get_card_names(show))
	for star in Market.get_top_stars():
		if not busy.has(star.wrestler_name) and Storylines.get_for_wrestler(star.wrestler_name).is_empty():
			suggestions.append("%s is one of our biggest names and has nothing to do - no storyline, and not on the next cards." % star.wrestler_name)
	lines.append_array(suggestions.slice(0, _listed(strength)))
	if lines.is_empty():
		lines.append("The cards look right and the storylines are ticking over. Keep it up.")
	return lines


## The average popularity of a match's wrestlers - how big a draw it is.
static func _star_power(match_data: Dictionary) -> float:
	var total: float = 0.0
	var names: Array[String] = MatchTypes.get_participants(match_data)
	for wrestler_name in names:
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w != null:
			total += w.popularity
	return total / maxf(names.size(), 1.0)


static func _missing_line(role: String) -> String:
	match role:
		"Head Trainer":
			return "You have no Head Trainer, so nobody is keeping an eye on training. Hire one from the Staff job market."
		"Physio":
			return "You have no Physio, so nobody is watching the wrestlers' health. Hire one from the Staff job market."
	return "You have no Talent Relations officer, so nobody is watching the locker room's mood. Hire one from the Staff job market."


## How many names a department can bring itself to list: 1 for a poor one, up to MAX_LISTED for an excellent one.
static func _listed(strength: float) -> int:
	return clampi(1 + int(round(3.0 * strength)), 1, MAX_LISTED)


# --- Head Trainer --------------------------------------------------------------------------------

static func _head_trainer_lines(strength: float) -> Array[String]:
	var lines: Array[String] = []
	var slackers: Array[Wrestler] = []
	var at_ceiling: Array[Wrestler] = []
	for w in GameState.roster:
		if not Training.can_train(w):
			continue
		var gap: float = Training.get_potential_gap(w)
		if w.age <= 33 and gap >= 7.0 and w.gains_last_month == 0:
			slackers.append(w)
		elif w.age <= 31 and gap < 2.0:
			at_ceiling.append(w)
	slackers.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return Training.get_potential_gap(a) > Training.get_potential_gap(b))
	if not slackers.is_empty():
		if strength < 0.3:
			lines.append("Some of the wrestlers with room to grow didn't improve at all this month (%d of them)." % slackers.size())
		else:
			for w in slackers.slice(0, _listed(strength)):
				lines.append("%s made no progress in training this month, with plenty of room to grow (%s)%s." % [
					w.wrestler_name, Training.get_gap_label(w).to_lower(), " - on Light training" if w.training_intensity == "Light" else ""])
	if not at_ceiling.is_empty() and strength >= 0.3:
		var names: Array[String] = []
		for w in at_ceiling.slice(0, _listed(strength)):
			names.append(w.wrestler_name)
		lines.append("%s %s reached about all they will ever be: more training won't do much." % [MatchTypes.join_names(names), "has" if names.size() == 1 else "have"])
	for pair in Mentorship.get_suggestions(1 + int(round(2.0 * strength))):
		lines.append("Suggestion: pair %s (%s) with %s, who has a lot to learn. Mentoring makes youngsters train better." % [
			pair["mentor"].wrestler_name, Mentorship.get_quality_word(pair["mentor"]).to_lower(), pair["mentee"].wrestler_name])
	for w in GameState.roster:
		if w.mentor_name != "" and Mentorship.is_mentored(w):
			var mentor_of: Wrestler = Mentorship.get_mentor(w)
			if Mentorship.is_troubled(mentor_of, w):
				lines.append("%s and %s are not getting on (%s: %s) - it is doing %s more harm than good. Consider ending it." % [
					w.mentor_name, w.wrestler_name, Mentorship.get_compatibility_word(mentor_of, w).to_lower(), String(Mentorship.get_compatibility(mentor_of, w)["reasons"][0]).trim_suffix("."), w.wrestler_name])
			else:
				lines.append("%s is learning from %s: %d gain%s last month." % [w.wrestler_name, w.mentor_name, w.gains_last_month, "" if w.gains_last_month == 1 else "s"])
			if lines.size() > 6:
				break
	if lines.is_empty():
		lines.append("Training is going smoothly: nobody is stuck and nobody needs a mentor.")
	return lines


# --- Physio --------------------------------------------------------------------------------------

static func _physio_lines(strength: float) -> Array[String]:
	var lines: Array[String] = []
	var run_down: Array[Wrestler] = []
	var recurring: Array[Wrestler] = []
	var fragile: Array[Wrestler] = []
	var today: int = GameState.get_total_days_elapsed()
	for w in GameState.roster:
		if not w.is_injured and w.condition < RUN_DOWN_BELOW:
			run_down.append(w)
		var recent: int = 0
		for day in w.injury_dates:
			if today - day <= RECURRING_DAYS:
				recent += 1
		if recent >= RECURRING_COUNT:
			recurring.append(w)
		elif w.injury_proneness >= 70 and not w.is_injured:
			fragile.append(w)
	run_down.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.condition < b.condition)
	if not run_down.is_empty():
		if strength < 0.3:
			lines.append("A few wrestlers look run down (%d of them). Rest or lighter booking would help." % run_down.size())
		else:
			for w in run_down.slice(0, _listed(strength)):
				lines.append("%s is run down (condition %d%%): a worn-out wrestler is much likelier to get hurt." % [w.wrestler_name, w.condition])
	for w in recurring.slice(0, _listed(strength)):
		var count: int = 0
		for day in w.injury_dates:
			if today - day <= RECURRING_DAYS:
				count += 1
		lines.append("%s has been hurt %d times in three months: a recurring problem, be careful with them." % [w.wrestler_name, count])
	if strength >= 0.5:
		for w in fragile.slice(0, _listed(strength) - 1):
			lines.append("%s is naturally injury-prone. Book them carefully." % w.wrestler_name)
	var injured: int = 0
	for w in GameState.roster:
		if w.is_injured:
			injured += 1
	if injured > 0:
		lines.append("%d wrestler%s currently injured (see the Medical screen for treatment)." % [injured, " is" if injured == 1 else "s are"])
	if lines.is_empty():
		lines.append("Everybody is healthy and fresh.")
	return lines


# --- Talent Relations ----------------------------------------------------------------------------

static func _talent_relations_lines(strength: float) -> Array[String]:
	var lines: Array[String] = []
	var total: float = 0.0
	for w in GameState.roster:
		total += w.morale
	var average: int = int(round(total / maxf(GameState.roster.size(), 1.0)))
	var state: Dictionary = GameState.inbox_state
	var previous: int = int(state.get("meeting_morale", -1))
	state["meeting_morale"] = average
	var mood: String = GameState.get_reputation_tier(average)
	if previous < 0:
		lines.append("The locker room's mood is %s." % mood.to_lower())
	elif average >= previous + MORALE_MOVE:
		lines.append("The locker room's mood is %s and improving (up %d on last month)." % [mood.to_lower(), average - previous])
	elif average <= previous - MORALE_MOVE:
		lines.append("The locker room's mood is %s and slipping (down %d on last month)." % [mood.to_lower(), previous - average])
	else:
		lines.append("The locker room's mood is %s and steady." % mood.to_lower())
	var unhappy: Array[Wrestler] = []
	for w in GameState.roster:
		if w.morale < 40:
			unhappy.append(w)
	unhappy.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.morale < b.morale)
	for w in unhappy.slice(0, _listed(strength)):
		var why: String = ""
		if w.gimmick_liking < 30:
			why = " - they hate their gimmick"
		elif GameState.get_total_days_elapsed() - w.last_match_day > LockerRoom.get_idle_limit(w):
			why = " - they haven't worked for weeks"
		elif w.opinion_of_you < 40:
			why = " - they've lost faith in you"
		lines.append("%s is unhappy (morale %s)%s." % [w.wrestler_name, GameState.get_reputation_tier(w.morale).to_lower(), why])
	if strength >= 0.3:
		var feuds: Array[Dictionary] = []
		for i in range(GameState.roster.size()):
			for j in range(i + 1, GameState.roster.size()):
				var bond: int = Relationships.get_bond(GameState.roster[i], GameState.roster[j].wrestler_name)
				if bond <= ARGUMENT_BELOW:
					feuds.append({"a": GameState.roster[i], "b": GameState.roster[j], "bond": bond})
		feuds.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["bond"]) < int(y["bond"]))
		for entry in feuds.slice(0, _listed(strength) - 1):
			lines.append("%s and %s are at each other's throats (%s): an argument is brewing." % [entry["a"].wrestler_name, entry["b"].wrestler_name, Relationships.get_word(int(entry["bond"])).to_lower()])
	return lines


# --- Production Manager --------------------------------------------------------------------------

static func _production_lines() -> Array[String]:
	var lines: Array[String] = []
	lines.append("Production values: %d of %d (%s a month to keep up)." % [Production.get_score(), Production.MAX_SCORE, UITheme.money(Production.get_monthly_upkeep())])
	var below: Array[String] = []
	for deal in GameState.finances.tv_deals:
		var required: int = Production.get_required(deal)
		if Production.get_score() < required:
			below.append("%s wants %d" % [deal["network"], required])
	if below.is_empty():
		lines.append("The TV networks are satisfied with how the show looks.")
	else:
		lines.append("Not good enough for the networks: %s. Their fee is docked until we spend more on production." % ", ".join(below))
	return lines


# --- The message ----------------------------------------------------------------------------------

## The meeting as one Inbox message body.
static func format(sections: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	for section in sections:
		var heading: String = String(section["role"]).to_upper()
		if String(section["who"]) != "":
			heading += " - %s" % section["who"]
		var text: String = heading
		for line in section["lines"]:
			text += "\n- %s" % line
		parts.append(text)
	return "\n\n".join(parts)


## The 1st of the month: hold the meeting and post the report.
static func monthly_update() -> void:
	if GameState.roster.is_empty() or GameState.finances == null:
		return
	var label: String = "%s %d" % [GameState.MONTH_NAMES[GameState.current_month - 1], GameState.current_year]
	var body: String = "The department heads reported this month.\n\n" + format(build_sections())
	Inbox.post("Staff", "Staff meeting - %s" % label, body, "res://ui/screens/staff_screen.tscn", "meeting:%d" % (GameState.current_year * 12 + GameState.current_month), "Staff Meeting")
