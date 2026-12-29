extends RefCounted
class_name MatchEngine

## Pure logic - no UI, no scene tree.
## Wrestling is a worked performance, not a competition - so the winner is
## chosen by the booker (the player), not randomly determined. This engine's
## job is to figure out how GOOD that match was, given who won.
##
## A match can be anything MatchTypes describes: a 1v1, a tag match, a
## three-way, a battle royal... under any stipulation (cage, ladder, ...).
##
## Usage:
##   var result = MatchEngine.book(match_data)             # any booked match
##   var result = MatchEngine.book_match(a, b, winner)     # shortcut for a 1v1


## Books a 1v1 with a predetermined winner (see book() for the result keys).
static func book_match(wrestler_a: Wrestler, wrestler_b: Wrestler, winner: Wrestler) -> Dictionary:
	var match_data: Dictionary = MatchTypes.make_singles(wrestler_a.wrestler_name, wrestler_b.wrestler_name, winner.wrestler_name)
	return book(match_data)


## Books any match (a Dictionary made by MatchTypes.make - every name must be a
## healthy wrestler on the roster) and returns what happened.
## Keys: "winner" (Wrestler - the first of the winning side), "loser" (Wrestler -
##       the first wrestler of the first losing side),
##       "winners" (Array[Wrestler]), "participants" (Array[Wrestler]),
##       "quality" (float 0-5 stars - technical execution),
##       "crowd_reaction" (float 0-5 stars - how hot the crowd was),
##       "overall" (float 0-5 stars - blend of the two),
##       "injured_count" (int - how many wrestlers got hurt in this match),
##       "injury_weeks" (int - total weeks of those injuries),
##       "extra_cost" (float - staging cost as a fraction of a show's production),
##       "summary" (String)
##       "audible" (Dictionary - {} unless the match went off script, see Audibles; if it overturned the finish, match_data["winner_side"] has been changed),
##       "performances" (name -> how much each wrestler did for the match, for the show report),
##       "eliminations" (phase 54 - [{"name", "eliminated_by", "by" (phase 57 - the same name), "order", "minute", "seconds"}], first out first;
##       [] if nobody is eliminated), "milestones" (phase 57 - see _milestones; {} if none),
##       "entrances" ([{"name", "number", "seconds"}] for a timed-entry or gauntlet match), "entry_interval" (seconds between timed entries, or 0),
##       "lumberjacks" (Array of the Wrestlers who were at ringside for a Lumberjack match) and, when a side mixes men and women, "mixed_tag"
##       (see Divisions.get_mixed_tag_effect), and "wear_summary" (phase 74 - name -> the condition points each wrestler lost, see
##       get_match_wear). The eliminations, entrances, interval and wear summary are also written onto match_data.
## `ctx` (optional): "crowd_mod" - stars added to the crowd reaction (the card's pacing, see Pacing); "day" - the day the match is held (default today, for Matchups); "no_matchup" - leave out the first-time / stale / rubber-match reading (see Matchups); "dark" - a dark match: popularity and momentum gains are small and nobody
## is buried (see CardFlow); "double" - names of wrestlers who have already worked tonight: they are likelier to be hurt and end the night more worn out;
## "region" (phase 64) - the show's Market region, for the local-language crowd bonus abroad (see Market.get_language_crowd_bonus).
## Working a second match in a night: injury chance x this, and this much extra condition lost.
const DOUBLE_INJURY_FACTOR: float = 1.5
const DOUBLE_WEAR: int = 6
## A Time-Limit Draw needs legs: below this average stamina the crowd is docked for a match that couldn't find a finish (up to DRAW_FATIGUE_MAX_PENALTY crowd stars).
const DRAW_STAMINA_THRESHOLD: float = 65.0
const DRAW_FATIGUE_MAX_PENALTY: float = 0.75


static func book(match_data: Dictionary, ctx: Dictionary = {}) -> Dictionary:
	var format: Dictionary = MatchTypes.get_format(match_data["type"])
	var stip: Dictionary = MatchTypes.get_stip(match_data["stipulation"])
	var sides: Array = _resolve_sides(match_data)
	var winner_side: int = int(match_data["winner_side"])
	var directive_name: String = MatchTypes.get_match_directive(match_data)
	var directive: Dictionary = MatchTypes.get_directive(directive_name)
	var finish_name: String = MatchTypes.get_match_finish(match_data)
	var finish: Dictionary = MatchTypes.get_finish(finish_name)
	var clean: bool = bool(finish["clean"])
	var is_draw: bool = bool(finish.get("draw", false))
	var related: Array[Storyline] = Storylines.find_related_sides(match_data["sides"])

	# (Phase 80) Before the bell (PreMatch): an ambush or a cheap shot takes its toll on the victim BEFORE anything else is judged, so they
	# walk in worn (likelier to be hurt, and working below par). The crowd / quality bumps, momentum and heat are applied further down.
	var pre_match: Dictionary = PreMatch.apply_pre_match_effects(match_data, match_data.get("pre_match", {}))
	var pre_victim: Wrestler = null
	if not pre_match.is_empty():
		match_data["pre_match_result"] = pre_match
		pre_victim = GameState.get_wrestler_by_name(String(pre_match["victim"]))
		if pre_victim != null and int(pre_match["condition_loss"]) > 0:
			pre_victim.change_condition(-int(pre_match["condition_loss"]))
			var ambush_body: Dictionary = pre_match["body"]
			for part in ambush_body:
				pre_victim.damage_body_part(String(part), int(ambush_body[part]))

	# Injuries are rolled first (on the condition everyone walked in with) so one suffered IN the match can force the finish to change.
	var injury_multiplier: float = float(format["injury"]) * float(stip["injury"]) * float(directive["injury"])
	var side_names_for_injury: Array = []
	for side in sides:
		side_names_for_injury.append(_names_of(side))
	injury_multiplier *= Relationships.get_injury_multiplier(side_names_for_injury)
	var already_hurt: Array[Wrestler] = []
	for side in sides:
		for w in side:
			if w.is_injured:
				already_hurt.append(w)
	var doubles: Array = ctx.get("double", [])
	# (Phase 74) The zones this match punishes: a worn-down zone it lands on is likelier to give way, and names the injury (see Medical.pick_injury).
	var body_split: Dictionary = get_body_wear_split(String(match_data["stipulation"]), directive_name)
	for side in sides:
		for w in side:
			# Working twice in a night is dangerous.
			_roll_for_injury(w, injury_multiplier * (DOUBLE_INJURY_FACTOR if doubles.has(w.wrestler_name) else 1.0), body_split)
	var new_injuries: Array[Wrestler] = []
	for side in sides:
		for w in side:
			if w.is_injured and not already_hurt.has(w):
				new_injuries.append(w)

	# Does the match go off script? (An overturned finish changes the winner from here on - the booker's plan is kept in the audible.) A Time-Limit Draw was
	# booked deliberately to have no winner, so there is nothing for an audible to overturn.
	var audible: Dictionary = {} if is_draw else Audibles.roll(match_data, sides, winner_side, new_injuries)
	var botched: bool = false
	if not audible.is_empty():
		match_data["audible"] = audible
		if audible["kind"] == "overturn":
			winner_side = int(audible["winner_side"])
			match_data["winner_side"] = winner_side
		else:
			botched = true

	# Or does someone lose their temper with a real enemy (phase 49)? The finish becomes a disqualification and they lose it - see _roll_outburst.
	var outburst: Wrestler = null
	if audible.is_empty():
		outburst = _roll_outburst(match_data, sides)
	if outburst != null:
		var planned_winner_side: int = winner_side
		for i in range(sides.size()):
			if not sides[i].has(outburst):
				winner_side = i
		match_data["winner_side"] = winner_side
		match_data["finish"] = "Disqualification"
		match_data["outburst"] = {"name": outburst.wrestler_name, "planned_winner_side": planned_winner_side, "planned_finish": finish_name}
		finish_name = "Disqualification"
		finish = MatchTypes.get_finish(finish_name)
		clean = false

	var quality: float = _quality_for_sides(sides, winner_side, format, stip, directive, finish, is_draw)
	# Ring rust (phase 58 - see Medical): anyone who hasn't worked in a while walks in rusty, and the rustiest drags the match down.
	var match_day: int = int(ctx.get("day", 0))
	if match_day <= 0:
		match_day = GameState.get_total_days_elapsed()
	var rust: float = 0.0
	var rustiest: Wrestler = null
	for side in sides:
		for w in side:
			Medical.update_rust(w, match_day)
			var penalty: float = Medical.get_rust_penalty(w)
			if penalty > rust:
				rust = penalty
				rustiest = w
	if rust > 0.0:
		quality = maxf(round((quality - rust) * 4.0) / 4.0, 0.0)
	# A tightly protected finish is a stiff, over-rehearsed one.
	if bool(match_data.get("protect_finish", false)):
		quality = maxf(quality - Audibles.PROTECT_QUALITY_COST, 0.0)
	if botched:
		quality = maxf(quality - Audibles.BOTCH_QUALITY_COST, 0.0)
	# (Phase 64) Two workers who share no language can't call spots to each other - unless someone in the match or a Translator
	# on staff bridges them (see Languages.get_match_barrier).
	var barrier: Dictionary = Languages.get_match_barrier(sides)
	if not barrier.is_empty():
		quality = maxf(quality - float(barrier["penalty"]), 0.0)
	# Men and women on the same team (phase 54): a mixed side's cohesion, tested harder by the forced switches where men only face men and women
	# only women (see Divisions.get_mixed_tag_effect).
	var mixed_tag: Dictionary = Divisions.get_mixed_tag_effect(match_data, Shows.get_match_minutes(match_data))
	if not mixed_tag.is_empty():
		quality = clampf(round((quality + float(mixed_tag["quality"]) / 20.0) * 4.0) / 4.0, 0.0, 5.0)
	# The lumberjacks (phase 54): every time they throw someone back in, the match is pulled back towards the middle - a mismatch stays
	# competitive, a runaway classic keeps getting interrupted.
	var lumberjack: Dictionary = _lumberjack_effect(match_data, sides)
	if not lumberjack.is_empty():
		quality = clampf(round((quality + (LUMBERJACK_PIVOT - quality) * float(lumberjack["pull"])) * 4.0) / 4.0, 0.0, 5.0)
	# (Phase 111) How long it was given (get_length_effect): too short to build, too long for the workers' legs, or room to tell a story.
	var length_effect: Dictionary = get_length_effect(match_data, sides, directive)
	if not length_effect.is_empty():
		quality = clampf(round((quality + float(length_effect["quality"])) * 4.0) / 4.0, 0.0, 5.0)
	# (Phase 80) A clean code of honour: a match worked in mutual respect.
	if not pre_match.is_empty() and float(pre_match["quality"]) > 0.0:
		quality = clampf(quality + float(pre_match["quality"]), 0.0, 5.0)
	if directive.has("quality_cap"):
		quality = minf(quality, float(directive["quality_cap"]))
	var crowd_reaction: float = _crowd_for_sides(sides, quality, format, stip, match_data["stipulation"], directive)
	# ...and brawls at ringside, and scores being settled, get the crowd going.
	if not lumberjack.is_empty():
		crowd_reaction = minf(crowd_reaction + float(lumberjack["heat"]), 5.0)
	# (Phase 111: only a time limit tires a team out - a No Contest can come at any time.)
	if is_draw and finish_name == MatchTypes.TIME_LIMIT_DRAW:
		crowd_reaction = maxf(crowd_reaction - _draw_fatigue_penalty(sides), 0.0)
	# (Phase 111) A No Contest: fuel for a feud the crowd is invested in; a cheat without one.
	if finish_name == MatchTypes.NO_CONTEST:
		crowd_reaction = clampf(crowd_reaction + (NO_CONTEST_FEUD_CROWD if not related.is_empty() else -NO_CONTEST_CHEAT_CROWD), 0.0, 5.0)
	if botched:
		crowd_reaction = maxf(crowd_reaction - Audibles.BOTCH_CROWD_COST, 0.0)
	# The card's pacing: a spent crowd gives less, a rested one more.
	# ...and how often the crowd has seen this very match (see Matchups): a stale rematch flattens it, a first meeting or a long-awaited rubber match lifts it. Nobody saw a dark match.
	var matchup: Dictionary = {"kind": "none", "mod": 0.0, "note": ""}
	if not bool(ctx.get("dark", false)) and not bool(ctx.get("no_matchup", false)):
		matchup = Matchups.classify(match_data["sides"], int(ctx.get("day", 0)))
	crowd_reaction = clampf(crowd_reaction + float(ctx.get("crowd_mod", 0.0)) + float(matchup["mod"]), 0.0, 5.0)
	# (Phase 80) An ambush, a promo, a spectacle entrance or a cheap shot got the crowd going before the bell.
	if not pre_match.is_empty():
		crowd_reaction = minf(crowd_reaction + float(pre_match["crowd"]), 5.0)
	# (Phase 64) Abroad, an English-speaking worker who talks to the crowd in its own language gets it on side (Market.get_language_crowd_bonus).
	var local_tongue: Dictionary = Market.get_language_crowd_bonus(String(ctx.get("region", "")), sides)
	if not local_tongue.is_empty():
		crowd_reaction = minf(crowd_reaction + float(local_tongue["bonus"]), 5.0)
	# (Phase 112) The territory's taste in characters (Gimmicks.REGION_TASTES).
	var region_taste: Dictionary = Gimmicks.get_region_crowd(String(ctx.get("region", "")), sides)
	if not region_taste.is_empty():
		crowd_reaction = clampf(crowd_reaction + float(region_taste["crowd"]), 0.0, 5.0)
	if directive.has("crowd_cap"):
		crowd_reaction = minf(crowd_reaction, float(directive["crowd_cap"]))
	# A shock finish in the middle of a storyline is exactly what the crowd came for.
	if finish_name == MatchTypes.INTERFERENCE and not related.is_empty():
		crowd_reaction = minf(crowd_reaction + 0.5, 5.0)
	# (Phase 78) A guest commentator: feuding with someone in the ring, they needle them all match - the crowd loves it (and the feud heats up,
	# see below).
	var guest: Wrestler = null
	var guest_feud: Dictionary = {}
	if String(match_data.get("guest_commentator", "")) != "":
		guest = GameState.get_wrestler_by_name(String(match_data["guest_commentator"]))
		if guest != null:
			guest_feud = _find_guest_feud(guest, sides)
			if not guest_feud.is_empty():
				crowd_reaction = minf(crowd_reaction + snappedf(randf_range(GUEST_CROWD_MIN, GUEST_CROWD_MAX), 0.05), 5.0)
	# (Phase 85) A special guest referee: a biased count (a fast one for the winner protects the loser, like a screwy finish), a ref bump
	# in a heated or violent match, and the crowd loves the drama.
	var referee: Dictionary = {} if is_draw else _resolve_referee(match_data, sides, winner_side, stip, related)
	if not referee.is_empty():
		crowd_reaction = minf(crowd_reaction + float(referee["crowd"]), 5.0)
		if String(referee["call"]) == "fast":
			clean = false
	# (Phase 100) Size: the smaller side toppling the giant pops the crowd; a squash booked for the much smaller side isn't believed.
	var size_effect: Dictionary = Physique.get_size_effect(sides, winner_side, directive_name, is_draw)
	if not size_effect.is_empty():
		crowd_reaction = clampf(crowd_reaction + float(size_effect["crowd"]), 0.0, 5.0)
	var overall: float = _calculate_overall(quality, crowd_reaction)
	# A finish that isn't clean costs the match a little, unless a storyline gives it a reason to end that way.
	if not clean and related.is_empty():
		overall = maxf(round((overall - float(finish["penalty"])) * 4.0) / 4.0, 0.0)

	var participants: Array[Wrestler] = []
	for side in sides:
		for w in side:
			participants.append(w)
	var winners: Array[Wrestler] = []
	for w in sides[winner_side]:
		winners.append(w)
	var first_loser: Wrestler = null
	for i in range(sides.size()):
		if i != winner_side and first_loser == null:
			first_loser = sides[i][0]

	# Who got involved in a shock finish (a named wrestler if they are still available).
	var interferer: Wrestler = null
	if finish_name == MatchTypes.INTERFERENCE and String(match_data.get("interferer", "")) != "":
		interferer = GameState.get_wrestler_by_name(String(match_data["interferer"]))
		if interferer != null and (interferer.is_injured or interferer.is_resting or Resistance.is_walked_out(interferer)):
			interferer = null
	# (Phase 78) Who set off a distraction or a botched interference (named, or inferred), and how the finish reads.
	var cause: Wrestler = _resolve_distractor(match_data, finish_name, sides, winner_side)
	if cause != null:
		match_data["distractor_used"] = cause.wrestler_name
	var shown_finish: Dictionary = finish
	if MatchTypes.FEUD_FINISHES.has(finish_name) and not is_draw:
		shown_finish = finish.duplicate()
		shown_finish["verb"] = _dirty_finish_verb(finish_name, cause, guest, first_loser)
	var lines: Array[String] = [
		_headline(match_data, sides, winner_side, participants.size(), shown_finish, interferer),
		"Quality: %s   Crowd: %s   Overall: %s" % [format_star_rating(quality), format_star_rating(crowd_reaction), format_star_rating(overall)],
	]
	# (Phase 80) What happened before the bell is the first note - after the headline and the ratings, which the event page reads by position.
	if not pre_match.is_empty():
		lines.append(String(pre_match["note"]))
	# A crowd, timed-entry or elimination match (phase 54): who came in when, and the order they went out in - kept on the match for the event page.
	var crowd_plan: Dictionary = {} if is_draw else _plan_crowd_match(match_data, sides, winner_side, format)
	if not crowd_plan.is_empty():
		if not (crowd_plan["eliminations"] as Array).is_empty():
			match_data["eliminations"] = crowd_plan["eliminations"]
		if not (crowd_plan["entrances"] as Array).is_empty():
			match_data["entrances"] = crowd_plan["entrances"]
		if int(crowd_plan["entry_interval"]) > 0:
			match_data["entry_interval"] = int(crowd_plan["entry_interval"])
		# The Iron Man and the most eliminations (phase 57): kept for the event page's badges, and rewarded (not in a dark match).
		if not (crowd_plan["milestones"] as Dictionary).is_empty():
			match_data["milestones"] = crowd_plan["milestones"]
			if not bool(ctx.get("dark", false)):
				_award_milestones(crowd_plan["milestones"])
	lines.append_array(_elimination_notes(crowd_plan))
	if rustiest != null:
		lines.append("Note: ring rust - %s had been out of the ring %d days, and it showed." % [Personas.display_of(rustiest), rustiest.ring_rust_days])
	if not barrier.is_empty():
		lines.append(String(barrier["note"]))
	if not local_tongue.is_empty():
		lines.append(String(local_tongue["note"]))
	if not region_taste.is_empty():
		lines.append(String(region_taste["note"]))
	if not mixed_tag.is_empty() and String(mixed_tag["note"]) != "":
		lines.append(String(mixed_tag["note"]))
	if not lumberjack.is_empty():
		lines.append(String(lumberjack["note"]))
	if not size_effect.is_empty():
		lines.append(String(size_effect["note"]))
	if not length_effect.is_empty():
		lines.append(String(length_effect["note"]))
	if finish_name == MatchTypes.NO_CONTEST:
		lines.append("Note: the match was thrown out - %s" % ("the feud boils over." if not related.is_empty() else "the fans feel short-changed."))
	# In a multi-way match only one loser is pinned; the rest were never beaten (see MatchTypes.get_fall_by). A draw is always two-sided, so there is none.
	var unpinned: Array[String] = ([] as Array[String]) if is_draw else MatchTypes.get_unpinned(match_data)
	if not unpinned.is_empty():
		lines.append("Note: %s took the fall. %s %s not pinned." % [Personas.display(MatchTypes.get_fall_by(match_data)), MatchTypes.join_names(unpinned), "was" if unpinned.size() == 1 else "were"])
	if String(matchup["note"]) != "":
		lines.append("Note: %s" % matchup["note"])
	if directive_name != MatchTypes.DEFAULT_DIRECTIVE:
		lines.append("Note: worked as a %s." % directive_name.to_lower() if directive_name != "Work Safe" else "Note: worked safe.")
	if outburst != null:
		lines.append("Note: %s lost control, attacking with a weapon and drawing a disqualification." % Personas.display_of(outburst))
	elif not clean:
		# (Phase 78) The dirty finishes tell their own story first.
		var story_note: String = _dirty_finish_note(finish_name, cause, guest, first_loser, sides[winner_side])
		if story_note != "":
			lines.append(story_note)
		lines.append("Note: the loser is protected by the finish.")
	if not referee.is_empty():
		lines.append_array(referee["notes"])
	if guest != null:
		if not guest_feud.is_empty():
			lines.append("Note: %s joined the commentary desk to antagonize %s throughout the bout." % [Personas.display_of(guest), Personas.display(String(guest_feud["rival"]))])
		else:
			lines.append("Note: %s joined the commentary desk as a guest." % Personas.display_of(guest))
	if not audible.is_empty():
		lines.append("Audible: %s" % audible["text"])
	# An Iron Man match is won on falls (phase 49): the score goes in the headline and the falls in a note.
	var iron_man: Dictionary = {}
	if String(match_data["stipulation"]) == IRON_MAN_STIP and sides.size() == 2:
		iron_man = _iron_man_score(match_data, sides, winner_side, stip, is_draw)
		lines[0] = _iron_man_headline(sides, winner_side, iron_man, Shows.get_match_minutes(match_data), finish)
		lines.append("Note: the falls - %s." % iron_man["falls_summary"])

	# Overall (not just raw quality) drives popularity/momentum - a hot crowd
	# matters just as much as good execution for a wrestler's stock.
	var wear_multiplier: float = float(format["wear"]) * float(stip["wear"]) * float(directive["wear"])
	# (Phase 74) What everyone walked in with, for the wear summary.
	var condition_before: Dictionary = {}
	for w in participants:
		condition_before[w.wrestler_name] = w.condition
	_apply_consequences(sides, winner_side, overall, injury_multiplier, wear_multiplier, {
		"clean": clean, "squash": directive_name == "Squash", "loser_wear_factor": float(directive.get("loser_wear_factor", 1.0)),
		"skip_injuries": true, "unpinned": unpinned, "dark": bool(ctx.get("dark", false)), "draw": is_draw,
		"minutes": Shows.get_match_minutes(match_data), "stip": String(match_data["stipulation"]), "directive": directive_name,
	})
	# ...and it takes more out of them.
	for side in sides:
		for w in side:
			if doubles.has(w.wrestler_name):
				w.change_condition(-DOUBLE_WEAR)
	# (Phase 74) The condition each of them actually lost (name -> points), kept on the match for the event page's wear badge.
	var wear_summary: Dictionary = {}
	for w in participants:
		wear_summary[w.wrestler_name] = int(condition_before[w.wrestler_name]) - w.condition
	# (Phase 80) ...counting what an ambush or cheap shot took out of the victim before the bell.
	if pre_victim != null and wear_summary.has(pre_victim.wrestler_name):
		wear_summary[pre_victim.wrestler_name] = int(wear_summary[pre_victim.wrestler_name]) + int(pre_match["condition_loss"])
	match_data["wear_summary"] = wear_summary
	# The ringside brawls take a little out of the lumberjacks who start them, and out of whoever they had it in for.
	if not lumberjack.is_empty():
		for brawler in lumberjack["brawlers"]:
			(brawler as Wrestler).change_condition(-LUMBERJACK_WEAR)
		for target in lumberjack["targets"]:
			(target as Wrestler).change_condition(-LUMBERJACK_TARGET_WEAR)
	_rematch_demand(unpinned, match_data)
	# Being disqualified goes on the record; whoever got involved is remembered for it. (A draw is never a disqualification.)
	if finish_name == "Disqualification" and not is_draw:
		for i in range(sides.size()):
			if i != winner_side:
				for w in sides[i]:
					w.career_dqs += 1
	if interferer != null:
		interferer.momentum = clampi(interferer.momentum + 2, -50, 50)
	# (Phase 78) The dirty finishes' fallout, and the guest commentator's night.
	if not is_draw:
		_apply_dirty_finish(finish_name, cause, guest, sides, winner_side)
	if guest != null:
		# An appearance on the show (no ring time: no wear, no injury roll).
		guest.last_match_day = GameState.get_total_days_elapsed()
		if not guest_feud.is_empty():
			var story: Storyline = guest_feud["story"]
			var heat: int = randi_range(GUEST_HEAT_MIN, GUEST_HEAT_MAX)
			story.heat = clampi(story.heat + heat, 0, 100)
			story.last_beat_day = GameState.get_total_days_elapsed()
			lines.append("Storyline: %s - heat +%d from the commentary desk" % [story.storyline_name, heat])
	# (Phase 85) The guest referee's night: an appearance (no wear, no injury roll), a winner who overcame a crooked count, and a
	# controversy that stokes the referee's own feud with the loser.
	if not referee.is_empty():
		var ref_wrestler: Wrestler = referee["wrestler"]
		if ref_wrestler != null:
			ref_wrestler.last_match_day = GameState.get_total_days_elapsed()
		if String(referee["call"]) == "slow":
			for w in sides[winner_side]:
				w.momentum = clampi(w.momentum + REF_SLOW_COUNT_MOMENTUM, -50, 50)
		var ref_story: Storyline = referee["feud"]
		if ref_story != null:
			var ref_heat: int = randi_range(REF_FEUD_HEAT_MIN, REF_FEUD_HEAT_MAX)
			ref_story.heat = clampi(ref_story.heat + ref_heat, 0, 100)
			ref_story.last_beat_day = GameState.get_total_days_elapsed()
			referee["heat"] = ref_heat
			lines.append("Storyline: %s - heat +%d: the officiating was the talk of the night" % [ref_story.storyline_name, ref_heat])
		match_data["ref_result"] = {"referee": referee["name"], "bias": int(referee["bias"]), "call": referee["call"], "bump": referee["bump"], "heat": int(referee.get("heat", 0))}
	# (Phase 80) Before the bell's fallout: an entrance's momentum, bad blood from a cheap shot, and heat for the instigator's storyline in
	# this match (with the victim, for an ambush or a cheap shot).
	if not pre_match.is_empty():
		var momentum: Dictionary = pre_match["momentum"]
		for name_text in momentum:
			var mover: Wrestler = GameState.get_wrestler_by_name(String(name_text))
			if mover != null:
				mover.momentum = clampi(mover.momentum + int(momentum[name_text]), -50, 50)
		var instigator: Wrestler = GameState.get_wrestler_by_name(String(pre_match["instigator"]))
		if pre_victim != null and instigator != null and int(pre_match["bond"]) != 0:
			Relationships.change(pre_victim, instigator, int(pre_match["bond"]), "Cheap shot")
		if int(pre_match["heat"]) > 0:
			for story in related:
				if not story.participants.has(String(pre_match["instigator"])):
					continue
				if pre_victim != null and not story.participants.has(pre_victim.wrestler_name):
					continue
				story.heat = clampi(story.heat + int(pre_match["heat"]), 0, 100)
				story.last_beat_day = GameState.get_total_days_elapsed()
				lines.append("Storyline: %s - heat +%d from before the bell" % [story.storyline_name, int(pre_match["heat"])])

	# Winning feels good, losing stings a little (nobody is buried in a crowd) -
	# this feeds the roster's confidence on the Boardroom screen.
	var small: bool = participants.size() <= 4
	var today: int = GameState.get_total_days_elapsed()
	for i in range(sides.size()):
		for w in sides[i]:
			w.last_match_day = today
			Medical.shed_rust(w)     # (phase 58: a match back takes some of the rust off)
			w.career_matches += 1
			if is_draw:
				# Preserved, not stung: a time-limit draw is a battle, not a defeat, for either side.
				w.career_draws += 1
			elif i == winner_side:
				w.morale = clampi(w.morale + 2, 0, 100)
				w.career_wins += 1
			else:
				if directive_name == "Squash":
					w.morale = clampi(w.morale - 3, 0, 100)          # being squashed hurts
				elif small and clean:
					w.morale = clampi(w.morale - 1, 0, 100)          # a protected loser doesn't mind
				w.career_losses += 1

	var injured_names: Array[String] = []
	var injured_count: int = 0
	var injury_weeks: int = 0
	for w in participants:
		if w.is_injured:
			injured_count += 1
			injury_weeks += w.injury_weeks_remaining
			injured_names.append(w.wrestler_name)
	if not injured_names.is_empty():
		if injured_names.size() == 1:
			lines.append("%s picked up an injury!" % injured_names[0])
		else:
			lines.append("%s picked up injuries!" % MatchTypes.join_names(injured_names))

	# Working together (or against each other) changes how they feel about one another.
	Relationships.on_match(sides, winner_side, overall, injured_names, is_draw)

	# Going off script rattles people: a winner who was robbed of the win is angry, a botch embarrasses everyone in it.
	if not audible.is_empty():
		if audible["kind"] == "overturn":
			for w in sides[int(audible["planned_winner_side"])]:
				w.morale = clampi(w.morale - 4, 0, 100)
		else:
			for w in participants:
				w.morale = clampi(w.morale - 2, 0, 100)

	# What each wrestler did for the match (for the show report): the match's overall rating, plus how much better than the rest they worked.
	var performances: Dictionary = {}
	var worker_total: float = 0.0
	for w in participants:
		worker_total += get_worker_rating(w, stip)
	var worker_average: float = worker_total / participants.size()
	var share: float = minf(6.0 / participants.size(), 1.0)          # a crowd match spreads the credit thin
	for w in participants:
		performances[w.wrestler_name] = maxf((overall * 10.0 + (get_worker_rating(w, stip) - worker_average) * 0.25) * share, 0.0)

	var outcome: Dictionary = {
		"winner": winners[0],
		"loser": first_loser,
		"winners": winners,
		"participants": participants,
		"quality": quality,
		"crowd_reaction": crowd_reaction,
		"matchup": matchup,
		"overall": overall,
		"injured_count": injured_count,
		"injury_weeks": injury_weeks,
		"injured_names": injured_names,
		# (Phase 80: plus a spectacle entrance's staging.)
		"extra_cost": float(format["cost"]) + float(stip["cost"]) + (float(pre_match["cost"]) if not pre_match.is_empty() else 0.0),
		# Phase 80: what happened before the bell (PreMatch.apply_pre_match_effects; {} for nothing) - also on match_data as "pre_match_result".
		"pre_match": pre_match,
		"directive": directive_name,
		"finish": finish_name,
		"clean": clean,
		"light": bool(directive.get("light", false)),
		"audible": audible,
		"performances": performances,
		"summary": "\n".join(lines),
		"outburst": outburst.wrestler_name if outburst != null else "",
		# Phase 54: the elimination order ([] for a match nobody is eliminated from), the timed / gauntlet entrances, and the lumberjacks who
		# were actually at ringside (Wrestlers - the event page pays them).
		"eliminations": crowd_plan.get("eliminations", [] as Array[Dictionary]),
		"entrances": crowd_plan.get("entrances", [] as Array[Dictionary]),
		"entry_interval": int(crowd_plan.get("entry_interval", 0)),
		"lumberjacks": lumberjack.get("crew", [] as Array[Wrestler]),
		# Phase 57: {"iron_man", "iron_man_seconds", "most_eliminations", "most_eliminations_count"} - whichever were earned ({} if none).
		"milestones": crowd_plan.get("milestones", {}),
		# Phase 74: the condition each wrestler lost in it (name -> points; also written onto match_data).
		"wear_summary": wear_summary,
		# Phase 78: who caused a distraction / backfire (a name, "" for none) and the guest commentator (a Wrestler, or null - paid for the
		# appearance by the event page, never worn down).
		"distractor": cause.wrestler_name if cause != null else "",
		"guest_commentator": guest,
		# Phase 85: a wrestler who refereed (paid for the appearance by the event page like the guest commentator; null for none or staff).
		"guest_referee": referee.get("wrestler", null),
	}
	if not mixed_tag.is_empty():
		outcome["mixed_tag"] = mixed_tag
	if not iron_man.is_empty():
		outcome["iron_man_score"] = iron_man
	return outcome


# --- Special guest referees (phase 85) --------------------------------------------------------------------------

## A biased call adds this many crowd stars; so does a ref bump.
const REF_CALL_CROWD: float = 0.15
const REF_BUMP_CROWD: float = 0.1
## A ref bump can happen in a match this violent (the stipulation's injury multiplier) or with a storyline this hot behind it...
const REF_BUMP_INJURY: float = 1.3
const REF_BUMP_HEAT: int = 60
## ...with this chance.
const REF_BUMP_CHANCE: float = 0.35
## A referee leans towards a side they are this close to (a bond), or away from one this hostile (or feuding with).
const REF_FRIEND_BOND: int = 40
const REF_ENEMY_BOND: int = -30
## Winning through slow counts is a statement: momentum for the winners.
const REF_SLOW_COUNT_MOMENTUM: int = 2
## A guest referee feuding with the loser: this much extra heat.
const REF_FEUD_HEAT_MIN: int = 8
const REF_FEUD_HEAT_MAX: int = 12


## The guest referee's part in the match, rolled (the caller applies it): {"name", "wrestler" (Wrestler or null for staff), "bias" (the
## favoured side index, -1 none), "call" ("fast" - counting quickly for the winner, the loser protected; "slow" - dragging the count for
## the loser, who still lost; ""), "bump" (bool), "crowd" (stars), "feud" (a Storyline between the referee and a loser, or null),
## "notes"}; {} when there is no (usable) guest referee.
static func _resolve_referee(match_data: Dictionary, sides: Array, winner_side: int, stip: Dictionary, related: Array[Storyline]) -> Dictionary:
	var ref_name: String = MatchTypes.get_guest_referee(match_data)
	if ref_name == "" or MatchTypes.check_guest_referee(ref_name, match_data) != "":
		return {}
	var ref_wrestler: Wrestler = GameState.get_wrestler_by_name(ref_name)
	var display: String = Personas.display_of(ref_wrestler) if ref_wrestler != null else ref_name
	var bias: int = _resolve_ref_bias(match_data, ref_wrestler, sides)
	var info: Dictionary = {"name": ref_name, "wrestler": ref_wrestler, "bias": bias, "call": "", "bump": false, "crowd": 0.0, "feud": null, "notes": [] as Array[String]}
	var notes: Array[String] = info["notes"]
	if bias >= 0 and sides.size() == 2:
		var favoured: String = MatchTypes.describe_side(_names_of(sides[bias]))
		if bias == winner_side:
			info["call"] = "fast"
			notes.append("Note: special referee %s made a suspiciously fast count for %s - the loser was robbed, and everyone saw it." % [display, favoured])
		else:
			info["call"] = "slow"
			notes.append("Note: special referee %s dragged every count for %s, but %s won anyway." % [display, favoured, MatchTypes.describe_side(_names_of(sides[winner_side]))])
		info["crowd"] = REF_CALL_CROWD
	var hot: bool = float(stip["injury"]) >= REF_BUMP_INJURY
	for story in related:
		if story.heat >= REF_BUMP_HEAT:
			hot = true
	if hot and randf() < REF_BUMP_CHANCE:
		info["bump"] = true
		info["crowd"] = float(info["crowd"]) + REF_BUMP_CROWD
		var missed: String = "a visual tap-out" if MatchTypes.get_match_finish(match_data) == "Submission" else "a clear three-count"
		notes.append("Note: Ref %s was knocked out cold during a collision, missing %s!" % [display, missed])
	if notes.is_empty():
		notes.append("Note: %s was the special guest referee." % display)
	# The referee's own feud with someone who lost.
	if ref_wrestler != null:
		for story in Storylines.get_for_wrestler(ref_name):
			if Storylines.STREAK_KINDS.has(story.kind) or story.participants.size() < 2:
				continue
			for i in range(sides.size()):
				if i == winner_side:
					continue
				for w in sides[i]:
					if story.participants.has(w.wrestler_name) and info["feud"] == null:
						info["feud"] = story
	return info


## The side (0 or 1) a guest referee favours, or -1: the booked "ref_bias" if there is one; otherwise, for a wrestler refereeing a
## two-sided match, the side they are close to (REF_FRIEND_BOND) or the other side from one they can't stand (REF_ENEMY_BOND, or a
## storyline with them). A staff referee with no booked bias is impartial.
static func _resolve_ref_bias(match_data: Dictionary, ref_wrestler: Wrestler, sides: Array) -> int:
	if sides.size() != 2:
		return -1
	if match_data.has("ref_bias"):
		return MatchTypes.bias_to_side(MatchTypes.get_referee_bias(match_data))
	if ref_wrestler == null:
		return -1
	var feuding: Array[String] = []
	for story in Storylines.get_for_wrestler(ref_wrestler.wrestler_name):
		if not Storylines.STREAK_KINDS.has(story.kind):
			feuding.append_array(story.participants)
	var best: int = -1
	var best_bond: int = REF_FRIEND_BOND - 1
	for i in range(2):
		for w in sides[i]:
			var bond: int = Relationships.get_bond(ref_wrestler, w.wrestler_name)
			if feuding.has(w.wrestler_name) or bond <= REF_ENEMY_BOND:
				return 1 - i
			if bond > best_bond:
				best_bond = bond
				best = i
	return best


# --- Distractions, backfires and the commentary desk (phase 78) ------------------------------------------------

## A guest commentator feuding with someone in the ring adds this many crowd stars, and this much heat to that storyline.
const GUEST_CROWD_MIN: float = 0.1
const GUEST_CROWD_MAX: float = 0.2
const GUEST_HEAT_MIN: int = 3
const GUEST_HEAT_MAX: int = 6
## Fallout: a botched interference sours the ally and the loser (BACKFIRE_BOND) and makes the winner's night (BACKFIRE_WIN_MOMENTUM,
## BACKFIRE_WIN_POPULARITY); a distraction or a commentary provocation sours whoever caused it and the loser (DISTRACTION_BOND).
const BACKFIRE_BOND: int = -12
const BACKFIRE_WIN_MOMENTUM: int = 3
const BACKFIRE_WIN_POPULARITY: int = 1
const DISTRACTION_BOND: int = -6


## Who set off a Distraction / Roll-up or a Backfired Interference: the booked "distractor" if they are still there, otherwise someone the
## story suggests - for a distraction, a storyline rival of a loser who isn't in the match; for a backfire, a loser's tag partner or
## stablemate who isn't in it. null if nobody (an unnamed ringside distraction / "an overeager ally").
static func _resolve_distractor(match_data: Dictionary, finish_name: String, sides: Array, winner_side: int) -> Wrestler:
	if not MatchTypes.finish_has_cause(finish_name) or MatchTypes.is_draw_finish(finish_name):
		return null
	var named: String = String(match_data.get("distractor", ""))
	if named != "" and _can_cause(named, match_data, finish_name):
		return GameState.get_wrestler_by_name(named)
	for i in range(sides.size()):
		if i == winner_side:
			continue
		for loser in sides[i]:
			if finish_name == MatchTypes.BACKFIRE:
				for faction in GameState.factions:
					if faction.members.has(loser.wrestler_name):
						for member in faction.members:
							if _can_cause(member, match_data, finish_name):
								return GameState.get_wrestler_by_name(member)
			else:
				for story in Storylines.get_for_wrestler(loser.wrestler_name):
					for participant in story.participants:
						if participant != loser.wrestler_name and _can_cause(participant, match_data, finish_name):
							return GameState.get_wrestler_by_name(participant)
	return null


static func _can_cause(wrestler_name: String, match_data: Dictionary, finish_name: String) -> bool:
	if MatchTypes.check_outsider(wrestler_name, match_data, "") != "":
		return false
	var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
	# (Running in takes a fit body; a distraction from the aisle doesn't.)
	return finish_name != MatchTypes.BACKFIRE or not (w.is_injured or Storylines.is_written_off(w))


## An active storyline between the guest commentator and someone in the match: {"story", "rival"} or {}.
static func _find_guest_feud(guest: Wrestler, sides: Array) -> Dictionary:
	for story in Storylines.get_for_wrestler(guest.wrestler_name):
		if Storylines.STREAK_KINDS.has(story.kind) or story.participants.size() < 2:
			continue
		for side in sides:
			for w in side:
				if w != guest and story.participants.has(w.wrestler_name):
					return {"story": story, "rival": w.wrestler_name}
	return {}


## How a dirty finish reads in the headline: "with a roll-up after Kai Storm distracted Rex Vale", "after Jo Lane's interference
## backfired", "after Rex Vale went after guest commentator Kai Storm".
static func _dirty_finish_verb(finish_name: String, cause: Wrestler, guest: Wrestler, loser: Wrestler) -> String:
	var loser_name: String = Personas.display_of(loser) if loser != null else "their opponent"
	match finish_name:
		MatchTypes.DISTRACTION:
			return ("with a roll-up after %s distracted %s" % [Personas.display_of(cause), loser_name]) if cause != null else "with a roll-up after a distraction at ringside"
		MatchTypes.BACKFIRE:
			return ("after %s's interference backfired" % Personas.display_of(cause)) if cause != null else "after an interference backfired"
		MatchTypes.COMMENTARY_DISTRACTION:
			return ("after %s went after guest commentator %s" % [loser_name, Personas.display_of(guest)]) if guest != null else "after a distraction at the commentary desk"
	return String(MatchTypes.get_finish(finish_name).get("verb", ""))


## The dirty finish's story, for the result ("" for any other finish).
static func _dirty_finish_note(finish_name: String, cause: Wrestler, guest: Wrestler, loser: Wrestler, winners: Array) -> String:
	var loser_name: String = Personas.display_of(loser) if loser != null else "The loser"
	var winner_name: String = MatchTypes.describe_side(_names_of(winners))
	match finish_name:
		MatchTypes.DISTRACTION:
			return "Note: %s turned to deal with %s at ringside - and %s rolled them up for a schoolboy pin before they knew it." % [loser_name, Personas.display_of(cause) if cause != null else "a commotion", winner_name]
		MatchTypes.BACKFIRE:
			return "Note: %s ran in to help %s, but it all went wrong - the shot meant for %s landed on their own ally - and %s took the biggest win of their night." % [
				Personas.display_of(cause) if cause != null else "An overeager ally", loser_name, winner_name, winner_name]
		MatchTypes.COMMENTARY_DISTRACTION:
			return "Note: %s couldn't ignore %s on commentary any longer, took the fight to the desk - and was caught by a surprise pin on the way back in." % [
				loser_name, Personas.display_of(guest) if guest != null else "the guest commentator"]
	return ""


## The fallout of a dirty finish: who caused it and the loser fall out (a backfire badly), a backfire's winner rides high, and a distraction
## gives whoever caused it a little swagger.
static func _apply_dirty_finish(finish_name: String, cause: Wrestler, guest: Wrestler, sides: Array, winner_side: int) -> void:
	if not MatchTypes.FEUD_FINISHES.has(finish_name):
		return
	var losers: Array[Wrestler] = []
	for i in range(sides.size()):
		if i != winner_side:
			for w in sides[i]:
				losers.append(w)
	match finish_name:
		MatchTypes.BACKFIRE:
			if cause != null:
				for loser in losers:
					Relationships.change(cause, loser, BACKFIRE_BOND, "cost them a match with a botched interference")
			for w in sides[winner_side]:
				w.momentum = clampi(w.momentum + BACKFIRE_WIN_MOMENTUM, -50, 50)
				w.popularity = clampi(w.popularity + BACKFIRE_WIN_POPULARITY, 0, 100)
		MatchTypes.DISTRACTION:
			if cause != null:
				cause.momentum = clampi(cause.momentum + 1, -50, 50)
				for loser in losers:
					Relationships.change(cause, loser, DISTRACTION_BOND, "distracted them into a loss")
		MatchTypes.COMMENTARY_DISTRACTION:
			if guest != null:
				for loser in losers:
					Relationships.change(guest, loser, DISTRACTION_BOND, "goaded them into a loss from the commentary desk")


# --- Iron Man falls and unscripted disqualifications (phase 49) -------------------------------------

const IRON_MAN_STIP: String = "Iron Man"
## Snapping at a real enemy: the chance per qualifying wrestler per match, and who qualifies.
const OUTBURST_CHANCE: float = 0.04
const OUTBURST_AGGRESSION: int = 75
const OUTBURST_COMPOSURE: int = 40


## Does anyone lose their temper? Only in a two-sided match (not a crowd match) booked to end in a Clean Pinfall under rules that allow a
## disqualification, with no protected finish and no time-limit draw: a wrestler with aggression OUTBURST_AGGRESSION+ and composure
## OUTBURST_COMPOSURE or less, facing someone they count as an enemy (Relationships.ENEMY), snaps OUTBURST_CHANCE of the time. The first
## one who does, or null.
static func _roll_outburst(match_data: Dictionary, sides: Array) -> Wrestler:
	if sides.size() != 2 or MatchTypes.is_royal(String(match_data["type"])) or bool(match_data.get("protect_finish", false)):
		return null
	if MatchTypes.get_match_finish(match_data) != MatchTypes.DEFAULT_FINISH:
		return null
	if not MatchTypes.get_allowed_finishes(String(match_data["type"]), String(match_data["stipulation"])).has("Disqualification"):
		return null
	for i in range(2):
		for w in sides[i]:
			if w.aggression < OUTBURST_AGGRESSION or w.composure > OUTBURST_COMPOSURE:
				continue
			var has_enemy: bool = false
			for opponent in sides[1 - i]:
				if Relationships.get_bond(w, opponent.wrestler_name) <= Relationships.ENEMY:
					has_enemy = true
			if has_enemy and randf() < OUTBURST_CHANCE:
				return w
	return null


## How an Iron Man match's falls went: {"winner_falls", "loser_falls", "falls_summary"}. The number of falls grows with the length (30
## minutes: 3-5, 60: 4-7), one fewer when the workers are short of stamina; the score is closer the more evenly matched the two sides are
## (MatchEngine.get_worker_rating under Iron Man rules), and the winner always takes the last fall. A Time-Limit Draw ends level.
static func _iron_man_score(match_data: Dictionary, sides: Array, winner_side: int, stip: Dictionary, is_draw: bool) -> Dictionary:
	var minutes: int = maxi(Shows.get_match_minutes(match_data), 10)
	var fewest: int = 2 + int(round(minutes / 30.0))
	var most: int = fewest + (3 if minutes >= 45 else 2)
	var total: int = randi_range(fewest, most)
	var stamina: float = 0.0
	var count: int = 0
	for side in sides:
		for w in side:
			stamina += w.stamina
			count += 1
	if count > 0 and stamina / count < 45.0:
		total -= 1
	total = maxi(total, 2)
	var loser_side: int = 1 - winner_side
	var winner_falls: int = 0
	var loser_falls: int = 0
	if is_draw:
		@warning_ignore("integer_division")
		winner_falls = total / 2
		loser_falls = winner_falls
	else:
		var gap: float = _side_rating(sides[winner_side], stip) - _side_rating(sides[loser_side], stip)
		var loser_share: float = clampf(0.45 - gap / 60.0, 0.0, 0.45)
		@warning_ignore("integer_division")
		loser_falls = clampi(int(round(total * loser_share)), 0, (total - 1) / 2)
		winner_falls = total - loser_falls
	# The order the falls came in (the winner's last one decides it) and when, spread over the time limit.
	var order: Array[int] = []
	for i in range(winner_falls - (0 if is_draw else 1)):
		order.append(winner_side)
	for i in range(loser_falls):
		order.append(loser_side)
	order.shuffle()
	if not is_draw:
		order.append(winner_side)
	var times: Array[int] = []
	for i in range(order.size()):
		times.append(randi_range(60, maxi(minutes * 60 - 30, 90)))
	times.sort()
	var names: Array[String] = [MatchTypes.describe_side(_names_of(sides[0])), MatchTypes.describe_side(_names_of(sides[1]))]
	var tally: Array[int] = [0, 0]
	var falls: Array[String] = []
	for i in range(order.size()):
		tally[order[i]] += 1
		@warning_ignore("integer_division")
		falls.append("%s (%d:%02d, %d–%d)" % [names[order[i]], times[i] / 60, times[i] % 60, tally[winner_side], tally[loser_side]])
	return {"winner_falls": winner_falls, "loser_falls": loser_falls, "falls_summary": ", ".join(falls) if not falls.is_empty() else "no falls"}


## "A defeated B (Score: 3–2) in a 60-minute Iron Man Match", or "A and B fought to a 2–2 draw in a 60-minute Iron Man Match".
static func _iron_man_headline(sides: Array, winner_side: int, score: Dictionary, minutes: int, finish: Dictionary) -> String:
	if bool(finish.get("draw", false)):
		return "%s and %s fought to a %d–%d draw in a %d-minute Iron Man Match" % [
			MatchTypes.describe_side(_names_of(sides[0])), MatchTypes.describe_side(_names_of(sides[1])), int(score["winner_falls"]), int(score["loser_falls"]), minutes]
	var verb: String = String(finish.get("verb", ""))
	return "%s defeated %s (Score: %d–%d) in a %d-minute Iron Man Match%s" % [
		MatchTypes.describe_side(_names_of(sides[winner_side])), MatchTypes.describe_side(_names_of(sides[1 - winner_side])),
		int(score["winner_falls"]), int(score["loser_falls"]), minutes, (", the deciding fall %s" % verb) if verb != "" else ""]


## A side's average worker rating under these rules (see get_worker_rating).
static func _side_rating(side: Array, stip: Dictionary) -> float:
	if side.is_empty():
		return 0.0
	var total: float = 0.0
	for w in side:
		total += get_worker_rating(w, stip)
	return total / side.size()


## The match's sides as arrays of Wrestlers.
static func _resolve_sides(match_data: Dictionary) -> Array:
	var sides: Array = []
	for side_names in match_data["sides"]:
		var side: Array[Wrestler] = []
		for wrestler_name in side_names:
			side.append(GameState.get_wrestler_by_name(wrestler_name))
		sides.append(side)
	return sides


static func _names_of(side: Array) -> Array[String]:
	var names: Array[String] = []
	for w in side:
		names.append(w.wrestler_name)
	return names


## "A defeated B", "A & B defeated C & D", "A defeated B and C", or for a big
## match "A & B & C won the Eight-Man Tag".
static func _headline(match_data: Dictionary, sides: Array, winner_side: int, total: int, finish: Dictionary = {}, interferer: Wrestler = null) -> String:
	if bool(finish.get("draw", false)):
		var names: Array[String] = []
		for side in sides:
			names.append(MatchTypes.describe_side(_names_of(side)))
		return "%s fought to a time-limit draw" % " and ".join(names)
	var winner_text: String = MatchTypes.describe_side(_names_of(sides[winner_side]))
	# How it ended: "by submission", "by count-out", "after outside interference" (or "after interference from X").
	var verb: String = String(finish.get("verb", ""))
	if verb == "after outside interference" and interferer != null:
		verb = "after interference from %s" % Personas.display_of(interferer)
	var ending: String = "" if verb == "" else " " + verb
	if MatchTypes.is_royal(match_data["type"]) or total > 6:
		return "%s won the %s%s" % [winner_text, match_data["type"], ending]
	var losers: Array[String] = []
	for i in range(sides.size()):
		if i != winner_side:
			losers.append(MatchTypes.describe_side(_names_of(sides[i])))
	return "%s defeated %s%s" % [winner_text, " and ".join(losers), ending]


# --- Entrances and the elimination order (phase 54) ---------------------------------------------------
##
## A crowd match (Battle Royal, Royal Rumble, Gauntlet), a spectacle with staggered entries (Elimination Chamber, War Games) or an Elimination
## Rules match is played out in order: who came in when and who put whom out. It is all flavour around the booked result - the winning side
## never goes out, and nothing here changes the ratings.

const GAUNTLET: String = "Gauntlet"
## Formats with staggered, timed entries: `start` - how many are in at the bell; the rest come in one every interval, spread over `share` of the
## match (rounded to ENTRY_ROUNDING, held between `min` and `max` seconds); `ring` - how many are in the ring at a time while the entries keep
## coming, which paces the eliminations (0: nobody is eliminated - War Games is fought to a finish once everyone is in).
const TIMED_ENTRIES: Dictionary = {
	"Royal Rumble": {"share": 0.8, "min": 60, "max": 120, "start": 2, "ring": 6},
	"Elimination Chamber": {"share": 0.6, "min": 120, "max": 300, "start": 2, "ring": 4},
	"War Games": {"share": 0.6, "min": 60, "max": 300, "start": 2, "ring": 0},
}
const ENTRY_ROUNDING: int = 30
## However long the match, the last entrant is in before this share of it has gone (the interval is squeezed below its `min` if it has to be).
const ENTRY_FIT: float = 0.9
## A battle royal's eliminations come thick and fast while the ring is crowded, then slow down (1.0 = evenly spread).
const CROWD_ELIMINATION_CURVE: float = 1.4
## Phase 57 - a booked plan (see MatchTypes' crowd-match plans): a wrestler short of their elimination goal is this much likelier to be picked
## as the eliminator (plus GOAL_PER_REMAINING for each one still to get) and GOAL_PROTECTION as likely to be the one thrown out; once there, they
## are GOAL_DONE as likely to throw out more.
const GOAL_BOOST: float = 4.0
const GOAL_PER_REMAINING: float = 2.0
const GOAL_PROTECTION: float = 0.1
const GOAL_DONE: float = 0.6
## The milestones: the fewest eliminations that count as "most eliminations", and what the Iron Man and the leader earn.
const MOST_ELIMINATIONS_MIN: int = 2
const IRON_MAN_MOMENTUM: int = 3
const IRON_MAN_POPULARITY: int = 1
const MOST_ELIMINATIONS_MOMENTUM: int = 2
const MOST_ELIMINATIONS_POPULARITY: int = 1


## Seconds between entries in a timed format (0 for any other, or when everyone starts at the bell) - see TIMED_ENTRIES. A 60-minute, 30-man
## Rumble gets 90 seconds; a 25-minute War Games two and a half minutes.
static func get_entry_interval(format_name: String, minutes: int, count: int) -> int:
	if not TIMED_ENTRIES.has(format_name):
		return 0
	var info: Dictionary = TIMED_ENTRIES[format_name]
	var staggered: int = count - int(info["start"])
	if staggered <= 0:
		return 0
	var total: float = maxi(minutes, 1) * 60.0
	var interval: int = int(round(total * float(info["share"]) / staggered / ENTRY_ROUNDING)) * ENTRY_ROUNDING
	interval = clampi(interval, int(info["min"]), int(info["max"]))
	if interval * staggered > total * ENTRY_FIT:
		interval = maxi(int(total * ENTRY_FIT / staggered / 10.0) * 10, 10)
	return interval


## "m:ss" for a match clock in seconds.
static func format_clock(seconds: int) -> String:
	var safe: int = maxi(seconds, 0)
	return "%d:%02d" % [floori(safe / 60.0), safe % 60]


## The entrances and the elimination order of a crowd, timed-entry or elimination match: {"eliminations": [{"name", "eliminated_by", "order",
## "minute", "seconds"}], "entrances": [{"name", "number", "seconds"}], "entry_interval": seconds}, or {} for any other match. `minute` is the
## match clock's minute (12:34 is minute 12) and `seconds` the clock itself. Everyone off the winning side goes out; the winning side never does.
static func _plan_crowd_match(match_data: Dictionary, sides: Array, winner_side: int, format: Dictionary) -> Dictionary:
	var format_name: String = String(match_data["type"])
	var eliminates: bool = bool(format.get("elimination", false)) or String(match_data["stipulation"]) == "Elimination Rules"
	var timed: bool = TIMED_ENTRIES.has(format_name)
	if (not eliminates and not timed) or winner_side < 0 or winner_side >= sides.size() or sides[winner_side].is_empty():
		return {}
	var total_seconds: int = maxi(Shows.get_match_minutes(match_data), 1) * 60
	var side_of: Dictionary = {}
	for i in range(sides.size()):
		for w in sides[i]:
			side_of[w.wrestler_name] = i
	var order: Array[Wrestler] = _apply_entry_spots(_draw_entry_order(format_name, sides), match_data)
	var targets: Dictionary = MatchTypes.get_target_eliminations(match_data)
	var iron: String = MatchTypes.get_iron_man(match_data)
	var plan: Dictionary = {"eliminations": [] as Array[Dictionary], "entrances": [] as Array[Dictionary], "entry_interval": 0}
	var entry_seconds: Array[int] = []
	if format_name == GAUNTLET:
		var gauntlet: Dictionary = _gauntlet(order, sides[winner_side][0], total_seconds, targets, iron)
		plan["eliminations"] = gauntlet["eliminations"]
		entry_seconds = gauntlet["entry_seconds"]
	else:
		var ring: int = 0
		var interval: int = 0
		if timed:
			var info: Dictionary = TIMED_ENTRIES[format_name]
			interval = get_entry_interval(format_name, int(total_seconds / 60.0), order.size())
			ring = int(info["ring"])
			plan["entry_interval"] = interval
			for i in range(order.size()):
				entry_seconds.append(maxi(i - int(info["start"]) + 1, 0) * interval)
		else:
			for i in range(order.size()):
				entry_seconds.append(0)
		if eliminates:
			plan["eliminations"] = _simulate_eliminations(order, entry_seconds, side_of, winner_side, total_seconds, ring if interval > 0 else 0, targets, iron)
	if timed or format_name == GAUNTLET:
		for i in range(order.size()):
			(plan["entrances"] as Array).append({"name": order[i].wrestler_name, "number": i + 1, "seconds": entry_seconds[i]})
	plan["milestones"] = _milestones(order, entry_seconds, plan["eliminations"], total_seconds, iron)
	plan["targets"] = targets
	return plan


## A booked plan's entry numbers (phase 57 - MatchTypes.get_entry_spots / get_iron_man) laid over the drawn order: each booked wrestler at
## their number, a booked Iron Man without one in the first free of the first two numbers, and everyone else in the numbers left, in the
## order they were drawn.
static func _apply_entry_spots(order: Array[Wrestler], match_data: Dictionary) -> Array[Wrestler]:
	var spots: Dictionary = MatchTypes.get_entry_spots(match_data)
	var iron: String = MatchTypes.get_iron_man(match_data)
	if spots.is_empty() and (iron == "" or not MatchTypes.takes_entry_spots(String(match_data["type"]))):
		return order
	var count: int = order.size()
	var placed: Array = []
	placed.resize(count)
	var rest: Array[Wrestler] = []
	for w in order:
		var number: int = int(spots.get(w.wrestler_name, 0))
		if number >= 1 and number <= count and placed[number - 1] == null:
			placed[number - 1] = w
		else:
			rest.append(w)
	if iron != "" and not spots.has(iron):
		for w in rest:
			if w.wrestler_name != iron:
				continue
			for i in range(mini(2, count)):
				if placed[i] == null:
					placed[i] = w
					rest.erase(w)
					break
			break
	var result: Array[Wrestler] = []
	for i in range(count):
		if placed[i] == null:
			placed[i] = rest.pop_front()
		result.append(placed[i])
	return result


## The match's milestones (phase 57): the IRON MAN - the longest time in the match, only where the entries are staggered (a timed format or a
## gauntlet; a tie goes to the booked Iron Man, then the earlier entrant) - and MOST ELIMINATIONS (at least 2; a tie to whoever got there
## first). {"iron_man", "iron_man_seconds", "most_eliminations", "most_eliminations_count"}, with only the ones earned.
static func _milestones(order: Array[Wrestler], entry_seconds: Array[int], eliminations: Array, total_seconds: int, iron: String) -> Dictionary:
	var found: Dictionary = {}
	var out_at: Dictionary = {}
	for elimination in eliminations:
		out_at[String(elimination["name"])] = int(elimination.get("seconds", int(elimination.get("minute", 0)) * 60))
	var staggered: bool = false
	for seconds in entry_seconds:
		if seconds > 0:
			staggered = true
	if staggered and order.size() == entry_seconds.size():
		var best: String = ""
		var best_time: int = -1
		for i in range(order.size()):
			var who: String = order[i].wrestler_name
			var lasted: int = int(out_at.get(who, total_seconds)) - entry_seconds[i]
			if lasted > best_time or (lasted == best_time and who == iron):
				best = who
				best_time = lasted
		if best != "":
			found["iron_man"] = best
			found["iron_man_seconds"] = best_time
	var tally: Dictionary = {}
	var leader: String = ""
	for elimination in eliminations:
		var by: String = String(elimination.get("eliminated_by", ""))
		if by == "":
			continue
		tally[by] = int(tally.get(by, 0)) + 1
		if leader == "" or int(tally[by]) > int(tally[leader]):
			leader = by
	if leader != "" and int(tally[leader]) >= MOST_ELIMINATIONS_MIN:
		found["most_eliminations"] = leader
		found["most_eliminations_count"] = int(tally[leader])
	return found


## What the milestones earn (phase 57): the Iron Man and the wrestler with the most eliminations each gain momentum and popularity (one person
## can take both). Not in a dark match.
static func _award_milestones(milestones: Dictionary) -> void:
	var iron: Wrestler = GameState.get_wrestler_by_name(String(milestones.get("iron_man", "")))
	if iron != null:
		iron.momentum = clampi(iron.momentum + IRON_MAN_MOMENTUM, -50, 50)
		iron.popularity = clampi(iron.popularity + IRON_MAN_POPULARITY, 0, 100)
	var leader: Wrestler = GameState.get_wrestler_by_name(String(milestones.get("most_eliminations", "")))
	if leader != null:
		leader.momentum = clampi(leader.momentum + MOST_ELIMINATIONS_MOMENTUM, -50, 50)
		leader.popularity = clampi(leader.popularity + MOST_ELIMINATIONS_POPULARITY, 0, 100)


## The order they come out in, drawn when the match runs: a crowd or a timed format is shuffled (the numbers are a draw); War Games starts with
## one from each team, then the team with the advantage (drawn at random) sends the next in and they alternate; anything else is in side order.
static func _draw_entry_order(format_name: String, sides: Array) -> Array[Wrestler]:
	var order: Array[Wrestler] = []
	if format_name == "War Games" and sides.size() == 2:
		var first: int = randi() % 2
		var teams: Array = [(sides[first] as Array).duplicate(), (sides[1 - first] as Array).duplicate()]
		(teams[0] as Array).shuffle()
		(teams[1] as Array).shuffle()
		for i in range(maxi(teams[0].size(), teams[1].size())):
			for team in teams:
				if i < team.size():
					order.append(team[i])
		return order
	for side in sides:
		for w in side:
			order.append(w)
	if TIMED_ENTRIES.has(format_name) or MatchTypes.is_royal(format_name):
		order.shuffle()
	return order


## A gauntlet: the first two start, and each fall puts the loser out and brings the next one in against whoever survived. The booked winner
## never loses a fall; any other pairing goes to the more established wrestler more often (the one who has been in there longest is a little
## worn down). The falls are spread over the match, the last on the bell. {"eliminations", "entry_seconds"}.
## Phase 57: a wrestler short of their elimination goal (`targets`), or the booked Iron Man (`iron`), keeps beating anyone but the winner.
static func _gauntlet(order: Array[Wrestler], winner: Wrestler, total_seconds: int, targets: Dictionary = {}, iron: String = "") -> Dictionary:
	var eliminations: Array[Dictionary] = []
	var entry_seconds: Array[int] = []
	var count: int = order.size()
	for i in range(mini(count, 2)):
		entry_seconds.append(0)
	if count < 2:
		return {"eliminations": eliminations, "entry_seconds": entry_seconds}
	var slice: float = total_seconds / float(count - 1)
	var holder: Wrestler = order[0]
	var previous: int = 0
	var tally: Dictionary = {}
	for i in range(1, count):
		var challenger: Wrestler = order[i]
		var loser: Wrestler = null
		var holder_booked: bool = holder.wrestler_name == iron or int(tally.get(holder.wrestler_name, 0)) < int(targets.get(holder.wrestler_name, 0))
		var challenger_booked: bool = challenger.wrestler_name == iron or int(tally.get(challenger.wrestler_name, 0)) < int(targets.get(challenger.wrestler_name, 0))
		if holder == winner:
			loser = challenger
		elif challenger == winner:
			loser = holder
		elif holder_booked != challenger_booked:
			loser = challenger if holder_booked else holder
		else:
			var holder_odds: float = _get_standing(holder) * 0.85 + 10.0
			var challenger_odds: float = _get_standing(challenger) + 10.0
			loser = challenger if randf() * (holder_odds + challenger_odds) < holder_odds else holder
		var survivor: Wrestler = holder if loser == challenger else challenger
		tally[survivor.wrestler_name] = int(tally.get(survivor.wrestler_name, 0)) + 1
		var at: int = total_seconds if i == count - 1 else int(slice * i + randf_range(-0.25, 0.25) * slice)
		at = maxi(at, previous + 5)
		previous = at
		eliminations.append({"name": loser.wrestler_name, "eliminated_by": survivor.wrestler_name, "by": survivor.wrestler_name, "order": i, "minute": floori(at / 60.0), "seconds": at})
		if i + 1 < count:
			entry_seconds.append(at)
		holder = survivor
	return {"eliminations": eliminations, "entry_seconds": entry_seconds}


## Everyone off the winning side goes out, one at a time. `order` is everyone in entry order and `entry_seconds` when each came in (all 0 when
## everyone starts at the bell); `ring` (timed entries only) is how many are in the ring while the entries keep coming.
## WHEN: with timed entries each elimination makes room for a later entrant (the k-th comes soon after entrant k + ring arrives), and whoever is
## left once the last one is in goes out over the rest of the match; with everyone in at the bell the eliminations are spread over the match,
## bunched early (CROWD_ELIMINATION_CURVE). The last one out goes on the bell. Nobody goes out until someone else is in there to do it.
## WHO: someone in the ring off the winning side - the less established, and the longer they have been in, the likelier.
## BY WHOM: someone else in the ring on another side - the stronger and more established the likelier, the winning side half as likely again.
## A BOOKED PLAN (phase 57): a wrestler short of their elimination goal (`targets`) is protected (GOAL_PROTECTION) and favoured as the
## eliminator (GOAL_BOOST + GOAL_PER_REMAINING each), GOAL_DONE once there; the booked Iron Man (`iron`) off the winning side is never thrown
## out while anyone else can be, so they are the last one out.
static func _simulate_eliminations(order: Array[Wrestler], entry_seconds: Array[int], side_of: Dictionary, winner_side: int, total_seconds: int, ring: int, targets: Dictionary = {}, iron: String = "") -> Array[Dictionary]:
	var eliminations: Array[Dictionary] = []
	var tally: Dictionary = {}
	var count: int = order.size()
	var victims: int = 0
	for w in order:
		if int(side_of[w.wrestler_name]) != winner_side:
			victims += 1
	if victims == 0 or count < 2:
		return eliminations
	var staggered: bool = ring >= 2 and entry_seconds[count - 1] > 0
	var last_entry: int = entry_seconds[count - 1] if staggered else 0
	var paced: int = clampi(count - ring + 1, 0, victims) if staggered else 0
	var stretch: int = victims - paced
	var span: int = maxi(total_seconds - last_entry, 0)
	var out: Dictionary = {}
	var previous: int = 0
	# (Phase 100) Strength counts for more on a bigger body, measured against everyone in the match.
	var average_mass: float = Physique.get_side_mass(order)
	for k in range(victims):
		var earliest: int = (entry_seconds[mini(k + 1, count - 1)] if staggered else 0) + 10
		var ideal: int = 0
		if k < paced:
			var slot: int = mini(k + ring - 1, count - 1)
			var gap: int = entry_seconds[mini(slot + 1, count - 1)] - entry_seconds[slot]
			ideal = entry_seconds[slot] + randi_range(0, maxi(gap - 10, 0))
		else:
			var j: int = k - paced
			var fraction: float = float(j + 1) / stretch
			if not staggered:
				fraction = pow(fraction, CROWD_ELIMINATION_CURVE)
			ideal = last_entry + int(span * fraction)
			if j < stretch - 1:
				ideal -= randi_range(0, maxi(int(span / (stretch * 3.0)), 0))
			else:
				ideal -= randi_range(0, 15)
		var at: int = maxi(maxi(ideal, earliest), previous + 5)
		if at > total_seconds:
			at = maxi(maxi(total_seconds, previous), earliest)
		previous = at

		# Who goes.
		var victim: Wrestler = null
		var candidates: Array[Wrestler] = []
		var weights: Array[float] = []
		for i in range(count):
			var w: Wrestler = order[i]
			if out.has(w.wrestler_name) or int(side_of[w.wrestler_name]) == winner_side or entry_seconds[i] > at:
				continue
			candidates.append(w)
			var victim_weight: float = maxf(110.0 - _get_standing(w), 5.0) + (at - entry_seconds[i]) / 60.0 * 2.0
			if int(tally.get(w.wrestler_name, 0)) < int(targets.get(w.wrestler_name, 0)):
				victim_weight *= GOAL_PROTECTION
			weights.append(victim_weight)
		# The booked Iron Man goes last of all.
		for i in range(candidates.size()):
			if candidates[i].wrestler_name == iron and candidates.size() > 1:
				candidates.remove_at(i)
				weights.remove_at(i)
				break
		if candidates.is_empty():
			for w in order:
				if not out.has(w.wrestler_name) and int(side_of[w.wrestler_name]) != winner_side and (w.wrestler_name != iron or victim == null):
					victim = w
					if w.wrestler_name != iron:
						break
		else:
			victim = candidates[_weighted_pick(weights)]
		if victim == null:
			break

		# Who put them out.
		var eliminator: Wrestler = null
		var by_candidates: Array[Wrestler] = []
		var by_weights: Array[float] = []
		for i in range(count):
			var w: Wrestler = order[i]
			if w == victim or out.has(w.wrestler_name) or entry_seconds[i] > at or side_of[w.wrestler_name] == side_of[victim.wrestler_name]:
				continue
			by_candidates.append(w)
			var weight: float = _get_standing(w) * 0.5 + (w.strength + w.brawling + w.powerhouse) / 3.0 * Physique.get_strength_scale(w, average_mass)
			weight *= 1.5 if int(side_of[w.wrestler_name]) == winner_side else 1.0
			# A booked elimination goal (phase 57).
			if targets.has(w.wrestler_name):
				var remaining: int = int(targets[w.wrestler_name]) - int(tally.get(w.wrestler_name, 0))
				weight *= (GOAL_BOOST + GOAL_PER_REMAINING * remaining) if remaining > 0 else GOAL_DONE
			by_weights.append(weight)
		if by_candidates.is_empty():
			for w in order:
				if int(side_of[w.wrestler_name]) == winner_side:
					eliminator = w
					break
		else:
			eliminator = by_candidates[_weighted_pick(by_weights)]

		out[victim.wrestler_name] = true
		var by_name: String = eliminator.wrestler_name if eliminator != null else ""
		if by_name != "":
			tally[by_name] = int(tally.get(by_name, 0)) + 1
		eliminations.append({
			"name": victim.wrestler_name,
			"eliminated_by": by_name,
			"by": by_name,
			"order": k + 1,
			"minute": floori(at / 60.0),
			"seconds": at,
		})
	return eliminations


## An index into `weights`, picked in proportion to them.
static func _weighted_pick(weights: Array[float]) -> int:
	var total: float = 0.0
	for weight in weights:
		total += maxf(weight, 0.0)
	var roll: float = randf() * total
	for i in range(weights.size()):
		roll -= maxf(weights[i], 0.0)
		if roll <= 0.0:
			return i
	return weights.size() - 1


## The result's notes for a crowd plan: the entry interval, the Iron Man (phase 57), who lasted longest against the winner (the last one out),
## who threw out the most, and any booked elimination goal that wasn't reached.
static func _elimination_notes(plan: Dictionary) -> Array[String]:
	var notes: Array[String] = []
	if plan.is_empty():
		return notes
	var interval: int = int(plan.get("entry_interval", 0))
	if interval > 0:
		notes.append("Note: staggered entries, a new entrant every %s." % format_clock(interval))
	var milestones: Dictionary = plan.get("milestones", {})
	if milestones.has("iron_man"):
		notes.append("Note: Iron Man - %s (%s in the match)" % [Personas.display(String(milestones["iron_man"])), format_clock(int(milestones["iron_man_seconds"]))])
	var eliminations: Array = plan.get("eliminations", [])
	if eliminations.is_empty():
		return notes
	notes.append("Note: last eliminated - %s" % Personas.display(String(eliminations[-1]["name"])))
	if milestones.has("most_eliminations"):
		notes.append("Note: most eliminations - %s (%d)" % [Personas.display(String(milestones["most_eliminations"])), int(milestones["most_eliminations_count"])])
	var tally: Dictionary = {}
	for elimination in eliminations:
		var by: String = String(elimination["eliminated_by"])
		if by != "":
			tally[by] = int(tally.get(by, 0)) + 1
	var targets: Dictionary = plan.get("targets", {})
	for goal_name in targets:
		var got: int = int(tally.get(goal_name, 0))
		if got < int(targets[goal_name]):
			notes.append("Note: %s was booked for %s and got %d." % [Personas.display(String(goal_name)), UITheme.plural(int(targets[goal_name]), "elimination"), got])
	return notes


# --- Lumberjacks (phase 54) ------------------------------------------------------------------------------

## A lumberjack with brawling this high mixes it up at ringside; one whose bond with somebody in the ring is this low (see Relationships) has a
## grudge to settle.
const LUMBERJACK_BRAWLER: int = 70
const LUMBERJACK_GRUDGE_BOND: int = -30
## Crowd stars each brawler and each grudge adds, and the most the lumberjacks can add together.
const LUMBERJACK_HEAT: float = 0.08
const LUMBERJACK_GRUDGE_HEAT: float = 0.12
const LUMBERJACK_MAX_HEAT: float = 0.5
## How likely each lumberjack is to get involved (throwing someone back in, a cheap shot), and how much likelier a brawler or a grudge makes it.
const LUMBERJACK_INVOLVE_CHANCE: float = 0.35
const LUMBERJACK_INVOLVE_BONUS: float = 0.25
## Every involvement pulls the quality this share of the way towards LUMBERJACK_PIVOT stars (at most LUMBERJACK_MAX_PULL).
const LUMBERJACK_PIVOT: float = 3.0
const LUMBERJACK_PULL: float = 0.04
const LUMBERJACK_MAX_PULL: float = 0.25
## Condition lost by a lumberjack who brawls, and by a wrestler a lumberjack had it in for.
const LUMBERJACK_WEAR: int = 3
const LUMBERJACK_TARGET_WEAR: int = 1


## What the named lumberjacks of a Lumberjack match do to it: {"crew": the Wrestlers at ringside, "heat": crowd stars, "pull": share of the way
## the quality is pulled towards LUMBERJACK_PIVOT, "interventions", "brawlers" (lumberjacks who brawled - they lose LUMBERJACK_WEAR),
## "targets" (wrestlers in the ring a lumberjack went after - LUMBERJACK_TARGET_WEAR), "note"}. {} for any other match, or one with no
## lumberjacks named (unnamed extras do nothing).
static func _lumberjack_effect(match_data: Dictionary, sides: Array) -> Dictionary:
	if String(match_data["stipulation"]) != MatchTypes.LUMBERJACK_STIP:
		return {}
	var crew: Array[Wrestler] = MatchTypes.get_active_lumberjacks(match_data)
	if crew.is_empty():
		return {}
	var heat: float = 0.0
	var brawlers: Array[Wrestler] = []
	var targets: Array[Wrestler] = []
	var interventions: int = 0
	var feud_text: String = ""
	for lumberjack in crew:
		var grudge: Wrestler = null
		for side in sides:
			for w in side:
				if grudge == null and Relationships.get_bond(lumberjack, w.wrestler_name) <= LUMBERJACK_GRUDGE_BOND:
					grudge = w
		var brawler: bool = lumberjack.brawling >= LUMBERJACK_BRAWLER
		if brawler:
			heat += LUMBERJACK_HEAT
		if grudge != null:
			heat += LUMBERJACK_GRUDGE_HEAT
			if not targets.has(grudge):
				targets.append(grudge)
			if feud_text == "":
				feud_text = " - %s went after %s at ringside" % [Personas.display_of(lumberjack), Personas.display_of(grudge)]
		if brawler or grudge != null:
			brawlers.append(lumberjack)
		var chance: float = LUMBERJACK_INVOLVE_CHANCE + (LUMBERJACK_INVOLVE_BONUS if brawler else 0.0) + (LUMBERJACK_INVOLVE_BONUS if grudge != null else 0.0)
		if randf() < chance:
			interventions += 1
	var crew_names: Array[String] = _names_of(crew)
	var involvement: String = "never had to get involved" if interventions == 0 else ("got involved once" if interventions == 1 else "got involved %d times" % interventions)
	return {
		"crew": crew,
		"heat": minf(heat, LUMBERJACK_MAX_HEAT),
		"pull": minf(interventions * LUMBERJACK_PULL, LUMBERJACK_MAX_PULL),
		"interventions": interventions,
		"brawlers": brawlers,
		"targets": targets,
		"note": "Note: the lumberjacks (%s) %s%s." % [MatchTypes.join_names(crew_names), involvement, feud_text],
	}


## Renders a 0-5 star value as actual star symbols. use_quarters=true (the
## default, used for match ratings) rounds to the nearest quarter-star,
## e.g. 3.75 -> "★★★★¾". use_quarters=false rounds to the nearest
## half-star only (no quarter symbols), e.g. 3.75 -> "★★★★" (rounds down
## to the nearest half below) - simpler/cleaner for dense tables like the
## roster screen.
static func format_star_rating(stars: float, use_quarters: bool = true) -> String:
	var rounded: float = (round(stars * 4.0) / 4.0) if use_quarters else (round(stars * 2.0) / 2.0)
	var full_stars: int = int(floor(rounded))
	var remainder: float = rounded - full_stars

	var text: String = "★".repeat(full_stars)

	if use_quarters:
		if remainder >= 0.75:
			text += "★"  # rounds the last partial star up to full
		elif remainder >= 0.5:
			text += "⯨"
		elif remainder >= 0.25:
			text += "¼"
	else:
		if remainder >= 0.5:
			text += "⯨"

	if text == "":
		text = "0"

	return text


## The six in-ring styles, in the order they appear on a Wrestler.
const STYLES: Array[String] = [
	"brawling", "technical", "submission", "high_flying", "hardcore", "powerhouse"
]

## Which physical attributes back up each style - a high-flyer needs
## aerial ability and agility, a powerhouse needs strength. Used so a
## wrestler's body is judged against the style they actually work.
const STYLE_SUPPORT: Dictionary = {
	"brawling": ["strength", "resilience"],
	"technical": ["balance", "agility"],
	"submission": ["strength", "balance"],
	"high_flying": ["aerial_ability", "agility", "balance", "speed"],
	"hardcore": ["resilience", "strength"],
	"powerhouse": ["strength", "resilience"],
}


## How good a worker this wrestler is right now, 0-100 - what they bring to
## a match's technical quality. Blends three things:
## - skill (45%): their three best in-ring styles, best weighted most. A
##   specialist isn't dragged down by styles they never work.
## - psychology (35%): work rate, selling, vision, teamwork, anticipation -
##   how well they build and tell a match with an opponent.
## - physical (20%): stamina/fitness plus the attributes their best two
##   styles depend on.
## The result is then scaled down (up to 20%) by how worn out they are -
## condition 100 costs nothing, condition 0 costs the full 20%.
static func get_performance_rating(w: Wrestler) -> float:
	var performance: float = (
		_get_skill(w) * 0.45 + _get_psychology(w) * 0.35 + _get_physical(w) * 0.20
	)
	var condition_factor: float = 0.8 + 0.2 * (w.condition / 100.0)
	return performance * condition_factor


## How well this wrestler works under a stipulation's rules: their normal
## performance, 30% blended with how they rate at what the rules test (a
## high-flyer in a ladder match, a hardcore specialist in a cage). Standard
## rules test nothing, so it's just their performance rating.
static func get_worker_rating(w: Wrestler, stip: Dictionary) -> float:
	var performance: float = get_performance_rating(w)
	var stats: Dictionary = stip.get("stats", {})
	if stats.is_empty():
		return performance
	var fit: float = 0.0
	for stat in stats:
		fit += float(w.get(stat)) * float(stats[stat])
	return performance * 0.7 + fit * 0.3


## Best-first list of this wrestler's six style names, e.g.
## ["technical", "submission", ...].
static func _get_ranked_styles(w: Wrestler) -> Array[String]:
	var ranked: Array[String] = STYLES.duplicate()
	ranked.sort_custom(func(a: String, b: String) -> bool: return w.get(a) > w.get(b))
	return ranked


static func _get_skill(w: Wrestler) -> float:
	var ranked: Array[String] = _get_ranked_styles(w)
	return (
		float(w.get(ranked[0])) * 0.45
		+ float(w.get(ranked[1])) * 0.30
		+ float(w.get(ranked[2])) * 0.25
	)


static func _get_psychology(w: Wrestler) -> float:
	return (
		w.work_rate * 0.25 + w.selling * 0.25 + w.vision * 0.20
		+ w.teamwork * 0.15 + w.anticipation * 0.15
	)


static func _get_physical(w: Wrestler) -> float:
	var endurance: float = (w.stamina + w.fitness) / 2.0
	var ranked: Array[String] = _get_ranked_styles(w)
	var athleticism: float = (
		_get_style_athleticism(w, ranked[0]) + _get_style_athleticism(w, ranked[1])
	) / 2.0
	return endurance * 0.5 + athleticism * 0.5


## Average of the physical attributes that support one style.
static func _get_style_athleticism(w: Wrestler, style: String) -> float:
	var attributes: Array = STYLE_SUPPORT[style]
	var total: float = 0.0
	for attribute in attributes:
		total += float(w.get(attribute))
	return total / attributes.size()


## How steady this wrestler is from night to night, 0-100 - the higher, the
## less their matches swing between great and poor.
static func _get_consistency(w: Wrestler) -> float:
	return (w.concentration + w.composure + w.decisions) / 3.0


## How much a wrestler is "worth" going over, 0-100: ability, plus how over
## they are with fans and how big a star they are. Used for the booking
## credibility check.
static func _get_standing(w: Wrestler) -> float:
	return w.get_overall_rating() * 0.5 + w.popularity * 0.3 + w.star_power * 0.2


## Match quality is about how GOOD the match was mechanically. Calculated
## on a 0-100 scale internally, then converted to a 0-5 star rating,
## rounded to the nearest quarter-star.
## - Base: each side's rating (the average of its wrestlers' worker ratings,
##   plus any tag team / stable chemistry bonus). The average of the sides counts
##   for 70% and the best side alone for 30%.
## - Booking credibility: penalty when the winning side is much less
##   established than the strongest losing side.
## - Random "good night / bad night" swing: how big it can get depends on
##   how consistent everyone is - steady workers have a narrow range (+/-5),
##   erratic ones a wide one (+/-15) - and referees narrow it.
## - Then road agents, the match type (big matches are messier) and the
##   stipulation add their points.
static func _quality_for_sides(sides: Array, winner_side: int, format: Dictionary, stip: Dictionary, directive: Dictionary = {}, finish: Dictionary = {}, is_draw: bool = false) -> float:
	var ratings: Array[float] = []
	var standings: Array[float] = []
	var consistency_total: float = 0.0
	var condition_total: float = 0.0
	var count: int = 0
	for side in sides:
		var rating_total: float = 0.0
		var standing_total: float = 0.0
		for w in side:
			rating_total += get_worker_rating(w, stip)
			standing_total += _get_standing(w)
			consistency_total += _get_consistency(w)
			condition_total += w.condition
			count += 1
		# Chemistry: a tag team or stable that has worked together, and friends helping each other
		# (or enemies who can't stand teaming up).
		ratings.append(rating_total / side.size() + Factions.get_side_bonus(_names_of(side)) + Relationships.get_side_bonus(_names_of(side)))
		standings.append(standing_total / side.size())

	var average: float = 0.0
	var best: float = 0.0
	for rating in ratings:
		average += rating
		best = maxf(best, rating)
	average /= ratings.size()
	var base_quality: float = average * 0.7 + best * 0.3

	# Booking credibility: if a much less established side goes over a much more
	# established one, it's a harder sell to the crowd without buildup - so it
	# costs some quality. (A time-limit draw has no winner to second-guess.)
	if not is_draw:
		var best_loser_standing: float = 0.0
		for i in range(standings.size()):
			if i != winner_side:
				best_loser_standing = maxf(best_loser_standing, standings[i])
		var standing_gap: float = best_loser_standing - standings[winner_side]
		if standing_gap > 0:
			# A finish that isn't clean (a DQ, a count-out, interference) explains the upset away, so it costs far less credibility.
			base_quality -= minf(standing_gap * 0.3, 15.0) * (1.0 if bool(finish.get("clean", true)) else 0.3)

	# Wrestlers who can't stand each other make for a stiff, uncomfortable match.
	var side_name_lists: Array = []
	for side in sides:
		side_name_lists.append(_names_of(side))
	base_quality += Relationships.get_tension(side_name_lists)

	var consistency: float = consistency_total / count
	var swing_range: float = (15.0 - 10.0 * (consistency / 100.0)) * Staff.get_swing_multiplier()
	base_quality += randf_range(-swing_range, swing_range)

	# Road agents help everyone put a better match together.
	base_quality += Staff.get_match_quality_bonus()
	base_quality += float(format["quality"]) + float(stip["quality"])
	# "Steal the show" only works if they have the legs for it: worn-out wrestlers can't give it everything.
	var directive_quality: float = float(directive.get("quality", 0.0))
	if directive_quality > 0.0:
		directive_quality *= clampf(condition_total / count / 70.0, 0.4, 1.0)
	base_quality += directive_quality

	return _to_quarter_stars(clampf(base_quality, 0.0, 100.0))


## Kept for a plain 1v1 (used by tests and older callers).
static func _calculate_match_quality(
	wrestler_a: Wrestler, wrestler_b: Wrestler, winner: Wrestler, _loser: Wrestler
) -> float:
	return _quality_for_sides(
		[[wrestler_a], [wrestler_b]], 0 if winner == wrestler_a else 1,
		MatchTypes.FORMATS["Singles"], MatchTypes.STIPULATIONS["Standard"]
	)


## Crowd reaction is about how much the crowd cared - driven by charisma,
## star power, popularity and flair, not technical skill. A charismatic,
## over wrestler can get a big reaction even in a technically average match.
## - A great match pulls the crowd along with it, a poor one drags them down.
## - Face vs heel gives the crowd someone to cheer and someone to boo (+5);
##   two faces or two heels is flatter (-3). Tweeners count as neutral. With
##   more than two sides every pair of sides is compared.
## - A hot storyline between the wrestlers adds to it.
## - A big match type (more names, more spectacle) adds to it, and a stipulation
##   adds its own bonus: spectacles (cage, Hell in a Cell) are best when they end
##   a storyline, and any gimmick loses its shine if it is overused.
## - Random swing: scales with match quality, so a poor match can only
##   disappoint a little (+/-4) but a great one can make the crowd erupt
##   or go oddly quiet (up to +/-14).
static func _crowd_for_sides(sides: Array, quality: float, format: Dictionary, stip: Dictionary, stip_name: String, directive: Dictionary = {}) -> float:
	var draw_total: float = 0.0
	var best_draw: float = 0.0
	var count: int = 0
	for side in sides:
		for w in side:
			var draw: float = _get_draw(w)
			draw_total += draw
			best_draw = maxf(best_draw, draw)
			count += 1
	var base_reaction: float = draw_total / count
	# With a crowd in the ring the biggest name matters more than the average.
	if count > 2:
		base_reaction = base_reaction * 0.6 + best_draw * 0.4

	base_reaction += _get_sides_disposition_bonus(sides)
	# Announcers put the match over.
	base_reaction += Staff.get_crowd_bonus()

	var side_names: Array = []
	for side in sides:
		side_names.append(_names_of(side))
	# A hot storyline between the wrestlers (or a hot push) has the crowd invested. (Phase 67: a stable war with more of both sides in the
	# ring counts for more - see Storylines.get_match_bonus_sides.)
	base_reaction += Storylines.get_match_bonus_sides(side_names)

	base_reaction += float(format["crowd"]) + float(directive.get("crowd", 0.0))
	var stip_crowd: float = float(stip["crowd"])
	if stip_crowd > 0.0:
		base_reaction += stip_crowd * MatchTypes.get_novelty(stip_name) * MatchTypes.get_story_factor(stip_name, side_names)

	# quality is 0-5 here, so convert its pull to the same 0-100 scale.
	var quality_pull: float = (quality - 2.5) * 8.0  # roughly -20 to +20

	var swing_range: float = 4.0 + quality * 2.0
	var random_swing: float = randf_range(-swing_range, swing_range)

	var reaction_0_to_100: float = clampf(base_reaction + quality_pull + random_swing, 0.0, 100.0)
	return _to_quarter_stars(reaction_0_to_100)


## Kept for a plain 1v1 (used by tests and older callers).
static func _calculate_crowd_reaction(wrestler_a: Wrestler, wrestler_b: Wrestler, quality: float) -> float:
	return _crowd_for_sides(
		[[wrestler_a], [wrestler_b]], quality,
		MatchTypes.FORMATS["Singles"], MatchTypes.STIPULATIONS["Standard"], "Standard"
	)


## How much of a draw a wrestler is on their own, 0-100.
static func _get_draw(w: Wrestler) -> float:
	var draw: float = w.charisma * 0.30 + w.star_power * 0.30 + w.popularity * 0.25 + w.flair * 0.15
	# A good manager speaking for a wrestler makes them more of a draw, and so does a gimmick
	# the fans love (or one they have rejected takes away).
	return draw + Staff.get_manager_draw_bonus(w) + Gimmicks.get_draw_bonus(w) - Alignment.get_confusion(w)


static func _get_disposition_bonus(wrestler_a: Wrestler, wrestler_b: Wrestler) -> float:
	return _alignment_bonus(wrestler_a.disposition, wrestler_b.disposition)


static func _alignment_bonus(a: String, b: String) -> float:
	if a == "Tweener" or b == "Tweener":
		return 0.0
	return 5.0 if a != b else -3.0


## A side's leaning: "Face" or "Heel" if most of it is, else "Tweener".
static func _side_alignment(side: Array) -> String:
	var faces: int = 0
	var heels: int = 0
	for w in side:
		if w.disposition == "Face":
			faces += 1
		elif w.disposition == "Heel":
			heels += 1
	if faces > heels:
		return "Face"
	if heels > faces:
		return "Heel"
	return "Tweener"


## The average face-vs-heel bonus over every pair of sides.
static func _get_sides_disposition_bonus(sides: Array) -> float:
	var total: float = 0.0
	var pairs: int = 0
	for i in range(sides.size()):
		for j in range(i + 1, sides.size()):
			total += _alignment_bonus(_side_alignment(sides[i]), _side_alignment(sides[j]))
			pairs += 1
	return total / pairs if pairs > 0 else 0.0


## Overall rating blends quality and crowd reaction - quality weighted
## slightly higher since it's the foundation, but a hot crowd still matters.
static func _calculate_overall(quality: float, crowd_reaction: float) -> float:
	var blended: float = quality * 0.6 + crowd_reaction * 0.4
	return round(blended * 4.0) / 4.0


## Converts a 0-100 value into a 0-5 star rating, rounded to the nearest
## quarter-star.
static func _to_quarter_stars(value_0_to_100: float) -> float:
	var stars: float = value_0_to_100 / 20.0
	stars = round(stars * 4.0) / 4.0
	return clamp(stars, 0.0, 5.0)


## Updates popularity, momentum, injury status and condition for everyone in a
## match. Mutates the Wrestler resources directly - since they're passed by
## reference, this updates the same objects stored in GameState.roster.
## rating is a 0-5 star value ("overall").
## - The winning side gains popularity (with a Writer, more) and momentum.
## - Losers lose a little - but only in matches of four or fewer: nobody is
##   buried by losing a battle royal.
## - Injury is rolled on the condition each wrestler walked in with, and only
##   THEN does the match wear them down.
## `options` (all optional): "clean" (false for a DQ, count-out or interference finish: the loser is PROTECTED and the winner gains less),
## "squash" (a one-sided squash: a big momentum boost for the winner, the loser buried a little) and "loser_wear_factor" (the losing side's
## wear is multiplied by this on top of `wear_multiplier`); and (phase 74) the match's "minutes", "stip" and "directive" names, which set
## how long the wear runs and which body zones take it (see get_match_wear - a plain 15-minute match without them).
static func _apply_consequences(sides: Array, winner_side: int, rating: float, injury_multiplier: float, wear_multiplier: float, options: Dictionary = {}) -> void:
	var clean: bool = bool(options.get("clean", true))
	var squash: bool = bool(options.get("squash", false))
	var loser_wear_factor: float = float(options.get("loser_wear_factor", 1.0))
	# Better matches boost popularity more - selling a great match matters,
	# even for a fairly plain roster spot. 2.5 stars is treated as "average".
	var quality_bonus: float = (rating - 2.5) * 2.0
	var total: int = 0
	for side in sides:
		total += side.size()
	var small: bool = total <= 4
	var unpinned: Array = options.get("unpinned", [])
	var dark: bool = bool(options.get("dark", false))
	var draw: bool = bool(options.get("draw", false))

	# A Time-Limit Draw: nobody is beaten, so popularity and momentum are left exactly as they were.
	if draw:
		if not bool(options.get("skip_injuries", false)):
			for side in sides:
				for w in side:
					_roll_for_injury(w, injury_multiplier)
		for side in sides:
			for w in side:
				_apply_wear(w, wear_multiplier * Physique.get_wear_multiplier(w, sides), options)
		return

	# Writers make the most of a result: popularity GAINS grow (losses don't).
	var writer_boost: float = Staff.get_popularity_gain_multiplier()
	for i in range(sides.size()):
		for w in sides[i]:
			if i == winner_side:
				var winner_gain: float = 3.0 + quality_bonus
				if squash:
					winner_gain = 2.0          # they beat someone easily: it makes them look strong, not popular
				elif not clean:
					winner_gain *= 0.5         # a win by DQ, count-out or interference isn't a clean victory
				if dark:
					winner_gain *= 0.3           # a dark match: nobody saw it on TV
				if winner_gain > 0.0:
					winner_gain *= writer_boost * Gimmicks.get_gain_multiplier(w)
				w.popularity = clamp(w.popularity + winner_gain, 0, 100)
				w.momentum = clamp(w.momentum + (1 if dark else (12 if squash else (5 if clean else 2))), -50, 50)
			else:
				var loser_change: float = (-1.0 + quality_bonus * 0.5) if small else maxf(quality_bonus * 0.5, 0.0)
				if dark:
					loser_change = maxf(loser_change, 0.0) * 0.3       # nobody is buried in a dark match
				elif squash:
					loser_change = -2.0        # buried
				elif (not clean or unpinned.has(w.wrestler_name)) and loser_change < 0.0:
					loser_change *= 0.4        # protected: they didn't lose clean (or, in a multi-way match, weren't the one pinned)
				if loser_change > 0.0:
					loser_change *= writer_boost * Gimmicks.get_gain_multiplier(w)
				w.popularity = clamp(w.popularity + loser_change, 0, 100)
				if dark:
					pass                       # (no momentum lost)
				elif squash:
					w.momentum = clamp(w.momentum - 6, -50, 50)
				elif small and clean and not unpinned.has(w.wrestler_name):
					w.momentum = clamp(w.momentum - 3, -50, 50)

	# (book() rolls the injuries itself, first, so it can react to them: "skip_injuries".)
	if not bool(options.get("skip_injuries", false)):
		for side in sides:
			for w in side:
				_roll_for_injury(w, injury_multiplier)
	for i in range(sides.size()):
		var side_wear: float = wear_multiplier * (loser_wear_factor if i != winner_side else 1.0)
		for w in sides[i]:
			# (Phase 100) The smaller worker absorbs more of the punishment.
			_apply_wear(w, side_wear * Physique.get_wear_multiplier(w, sides), options)


## Average of a stat across a match's participants (sides as arrays of Wrestler).
static func _average_stat_of(sides: Array, stat: String) -> float:
	var total: float = 0.0
	var count: int = 0
	for side in sides:
		for w in side:
			total += float(w.get(stat))
			count += 1
	return total / count if count > 0 else 0.0


## The same, from side name lists (for the Match Builder, before the match is booked - see Matchups).
static func get_average_stamina(side_name_lists: Array) -> float:
	var sides: Array = []
	for names in side_name_lists:
		var side: Array[Wrestler] = []
		for wrestler_name in names:
			var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
			if w != null:
				side.append(w)
		sides.append(side)
	return _average_stat_of(sides, "stamina")


## (Phase 111) A No Contest: crowd stars gained inside a storyline, lost without one.
const NO_CONTEST_FEUD_CROWD: float = 0.3
const NO_CONTEST_CHEAT_CROWD: float = 0.5
## (Phase 111) MATCH LENGTH. A match is judged against the usual length for its format (Shows.get_default_match_minutes - a title match
## a little longer): given less than LENGTH_SHORT of it, it can't build (up to LENGTH_SHORT_MAX quality off, the shorter the worse); more
## than LENGTH_LONG of it, tired workers drag it out (up to LENGTH_LONG_MAX off, less the fitter they are); LENGTH_EPIC to LENGTH_LONG of it
## with fit (LENGTH_EPIC_STAMINA stamina) hard workers (LENGTH_EPIC_WORK_RATE work rate) gives them room to tell a story (+LENGTH_EPIC_BONUS).
## Squashes and Cool-Downs (light directives, which set their own lengths) and Iron Man matches (the length is the match) are left alone.
const LENGTH_SHORT: float = 0.55
const LENGTH_SHORT_MAX: float = 0.75
const LENGTH_LONG: float = 1.7
const LENGTH_LONG_MAX: float = 0.75
const LENGTH_EPIC: float = 1.25
const LENGTH_EPIC_BONUS: float = 0.25
const LENGTH_EPIC_STAMINA: float = 70.0
const LENGTH_EPIC_WORK_RATE: float = 65.0


## {"quality": stars to add (may be negative), "note"} for how long the match was given, or {} when it makes no difference.
static func get_length_effect(match_data: Dictionary, sides: Array, directive: Dictionary) -> Dictionary:
	if bool(directive.get("light", false)) or directive.has("min_minutes") or String(match_data.get("stipulation", "")) == IRON_MAN_STIP:
		return {}
	var usual: int = Shows.get_default_match_minutes(String(match_data.get("type", "Singles")), bool(match_data.get("is_title_match", false)))
	if usual <= 0:
		return {}
	var minutes: int = Shows.get_match_minutes(match_data)
	var ratio: float = float(minutes) / usual
	var stamina: float = _average_stat_of(sides, "stamina")
	if ratio < LENGTH_SHORT:
		var short: float = -(LENGTH_SHORT - ratio) / LENGTH_SHORT * LENGTH_SHORT_MAX
		return {"quality": short, "note": "Note: at %d minutes it never had time to build (%s)." % [minutes, _stars_text(short)]}
	if ratio > LENGTH_LONG:
		var long: float = -minf((ratio - LENGTH_LONG) * (1.0 - stamina / 100.0 * 0.6), LENGTH_LONG_MAX)
		if long > -0.1:
			return {}
		return {"quality": long, "note": "Note: %d minutes was too long - they ran out of gas and it dragged (%s)." % [minutes, _stars_text(long)]}
	if ratio >= LENGTH_EPIC and stamina >= LENGTH_EPIC_STAMINA and _average_stat_of(sides, "work_rate") >= LENGTH_EPIC_WORK_RATE:
		return {"quality": LENGTH_EPIC_BONUS, "note": "Note: given %d minutes, they had the legs and the craft to tell a story (%s)." % [minutes, _stars_text(LENGTH_EPIC_BONUS)]}
	return {}


static func _stars_text(value: float) -> String:
	return "%+.2f stars" % value


## How many crowd stars a Time-Limit Draw loses for a team that doesn't have the legs for it (0 at or above DRAW_STAMINA_THRESHOLD average stamina).
static func _draw_fatigue_penalty(sides: Array) -> float:
	var average: float = _average_stat_of(sides, "stamina")
	if average >= DRAW_STAMINA_THRESHOLD:
		return 0.0
	return (DRAW_STAMINA_THRESHOLD - average) / DRAW_STAMINA_THRESHOLD * DRAW_FATIGUE_MAX_PENALTY


## An unpinned loser who is a name (popularity 50+) asks for a rematch: a message, not an obligation.
static func _rematch_demand(unpinned: Array[String], match_data: Dictionary) -> void:
	var best: Wrestler = null
	for wrestler_name in unpinned:
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w != null and w.popularity >= 50 and (best == null or w.popularity > best.popularity):
			best = w
	if best == null:
		return
	Inbox.post("Talent", "%s wants a rematch" % best.wrestler_name,
		"%s was in %s but was never pinned, and says the result doesn't count. They would like another shot at %s." % [
			best.wrestler_name, MatchTypes.describe_match(match_data), Personas.display(MatchTypes.get_fall_by(match_data)) if MatchTypes.get_fall_by(match_data) != "" else "the winner"],
		"wrestler:%s" % best.wrestler_name, "rematch:%s:%d" % [best.wrestler_name, GameState.get_total_days_elapsed()])


## Kept for a plain 1v1 (used by tests and older callers).
static func _apply_match_consequences(winner: Wrestler, loser: Wrestler, rating: float) -> void:
	_apply_consequences([[winner], [loser]], 0, rating, 1.0, 1.0)


## Chance (0-1) that this wrestler gets injured in a match, given how worn
## down they are (condition), their hidden injury_proneness, and their
## visible resilience attribute. `multiplier` is the match's own risk (a
## ladder match is riskier than a standard one).
## - proneness multiplier: 0.5x (proneness 0) up to 1.5x (proneness 100)
## - resilience multiplier: 1.5x (resilience 0) down to 0.5x (resilience 100)
## - condition multiplier: 1x at 100% condition, rising to 5x at 0%
## With average proneness and resilience (50 each) both multipliers are 1x:
## 3% fully fit, ~8% at 60% condition, ~15% at 0%.
## (Phase 74) `body_split` - the zones the match punishes (get_body_wear_split): a worn-down zone raises the chance, the more so the more the
## match lands on it (Medical.get_body_injury_multiplier - without a split, every compromised zone counts evenly).
static func get_injury_chance(w: Wrestler, multiplier: float = 1.0, body_split: Dictionary = {}) -> float:
	var proneness_multiplier: float = 0.5 + w.injury_proneness / 100.0
	var resilience_multiplier: float = 1.5 - w.resilience / 100.0
	var condition_multiplier: float = 1.0 + ((100 - w.condition) / 100.0) * 4.0
	# Physios keep everyone a little healthier.
	var chance: float = 0.03 * proneness_multiplier * resilience_multiplier * condition_multiplier
	# Rushed back from an injury, or hurt again and again this year (phase 58 - see Medical.get_reinjury_multiplier).
	chance *= Medical.get_reinjury_multiplier(w)
	chance *= Medical.get_body_injury_multiplier(w, body_split)
	# (Phase 106) ...and the medical budget (Budgets).
	return clampf(chance * Staff.get_injury_multiplier() * multiplier * Budgets.get_injury_multiplier(), 0.0, 1.0)


## Phase 74 - MATCH WEAR. A 15-minute match costs the base (see get_match_wear); longer or shorter scales it (within the length factors); a
## worker with under LOW_STAMINA stamina in a match past LONG_MATCH_MINUTES gasses out and wears far faster (up to LOW_STAMINA_MAX_FACTOR).
const WEAR_BASE_MINUTES: float = 15.0
const WEAR_MIN_LENGTH_FACTOR: float = 0.2
const WEAR_MAX_LENGTH_FACTOR: float = 4.0
const LOW_STAMINA: int = 50
const LONG_MATCH_MINUTES: int = 20
const LOW_STAMINA_MAX_FACTOR: float = 2.5
## The base wear: WEAR_BASE - (stamina + fitness) / 20, at least WEAR_FLOOR (rebalanced after the year-long playtest - matches barely
## dented anyone: about 11 for a typical worker now, was 7).
const WEAR_BASE: float = 16.0
const WEAR_FLOOR: float = 3.0
## Each point of condition lost costs this many body-health points, spread over the zones by the match's split (get_body_wear_split).
const BODY_WEAR_SCALE: float = 3.5
## Where an ordinary match lands: shares of the body wear by zone (they add up to 1).
const DEFAULT_BODY_WEAR: Dictionary = {"torso": 0.25, "back": 0.2, "legs": 0.2, "arms": 0.15, "neck": 0.1, "head": 0.1}
## Stipulations that punish particular zones: climbing and falling from ladders (legs, torso), weapons (head, back), holds (arms, neck)...
const STIP_BODY_WEAR: Dictionary = {
	"Ladder": {"legs": 0.4, "torso": 0.3, "back": 0.2, "head": 0.1},
	"Briefcase Ladder": {"legs": 0.4, "torso": 0.3, "back": 0.2, "head": 0.1},
	"TLC": {"legs": 0.3, "torso": 0.3, "back": 0.2, "head": 0.2},
	"Tables": {"back": 0.4, "torso": 0.3, "head": 0.15, "neck": 0.15},
	"Hardcore": {"head": 0.4, "back": 0.3, "torso": 0.15, "arms": 0.15},
	"Street Fight": {"head": 0.3, "back": 0.25, "torso": 0.25, "arms": 0.2},
	"Falls Count Anywhere": {"head": 0.3, "back": 0.3, "torso": 0.2, "legs": 0.2},
	"Barbed Wire": {"head": 0.35, "torso": 0.3, "arms": 0.2, "back": 0.15},
	"Hell in a Cell": {"head": 0.3, "back": 0.3, "neck": 0.2, "torso": 0.2},
	"Steel Cage": {"head": 0.25, "back": 0.25, "torso": 0.25, "legs": 0.25},
	"Last Man Standing": {"head": 0.35, "back": 0.25, "torso": 0.25, "legs": 0.15},
	"First Blood": {"head": 0.6, "torso": 0.2, "arms": 0.2},
	"Submission": {"arms": 0.45, "neck": 0.3, "legs": 0.15, "back": 0.1},
	"I Quit": {"arms": 0.35, "neck": 0.3, "head": 0.2, "back": 0.15},
	"Strap": {"back": 0.4, "torso": 0.4, "arms": 0.2},
	"Casket": {"back": 0.4, "torso": 0.3, "head": 0.3},
	"Ambulance": {"back": 0.4, "torso": 0.3, "head": 0.3},
	"Inferno": {"torso": 0.4, "arms": 0.3, "head": 0.3},
	"Iron Man": {"legs": 0.25, "back": 0.25, "torso": 0.2, "arms": 0.15, "neck": 0.15},
}
## A stipulation with no split of its own leans towards the zones its key stats work (MatchTypes.STIPULATIONS "stats"), half and half with
## DEFAULT_BODY_WEAR.
const STAT_BODY_PART: Dictionary = {
	"high_flying": "legs", "aerial_ability": "legs", "agility": "legs", "balance": "legs", "stamina": "legs",
	"hardcore": "head", "bravery": "head", "brawling": "torso", "aggression": "torso", "resilience": "back",
	"powerhouse": "back", "strength": "back", "submission": "arms", "technical": "arms", "work_rate": "torso", "teamwork": "torso",
}
## The road agent's instructions shift it too: going all out means big bumps on the head and neck.
const DIRECTIVE_BODY_WEAR: Dictionary = {
	"Steal the Show": {"neck": 0.15, "head": 0.1},
}


## How much a match takes out of this wrestler: {"condition": points of condition lost (at least 1), "parts": {zone: body-health points}}.
## The base is WEAR_BASE - (stamina + fitness) / 20 (at least WEAR_FLOOR - roughly 9-13 for a typical worker), scaled by the length (minutes / 15, within
## WEAR_MIN_LENGTH_FACTOR..WEAR_MAX_LENGTH_FACTOR) and by `multiplier` (the caller's format x stipulation x directive wear, and a squashed
## loser's factor). A low-stamina worker in a long match gasses out (see LOW_STAMINA). The zones take BODY_WEAR_SCALE x that, split by the
## stipulation and directive (get_body_wear_split) and softened for the resilient (0.75x at 100 resilience, 1.25x at 0).
static func get_match_wear(w: Wrestler, minutes: int = 15, directive: String = "", stip: String = "", multiplier: float = 1.0) -> Dictionary:
	var base_wear: float = maxf(WEAR_BASE - (w.stamina + w.fitness) / 20.0, WEAR_FLOOR)
	var wear: float = base_wear * clampf(minutes / WEAR_BASE_MINUTES, WEAR_MIN_LENGTH_FACTOR, WEAR_MAX_LENGTH_FACTOR) * multiplier
	if w.stamina < LOW_STAMINA and minutes > LONG_MATCH_MINUTES:
		var gassed: float = 1.0 + float(LOW_STAMINA - w.stamina) / LOW_STAMINA * float(minutes - LONG_MATCH_MINUTES) / 10.0
		wear *= minf(gassed, LOW_STAMINA_MAX_FACTOR)
	var parts: Dictionary = {}
	var toughness: float = 1.25 - w.resilience / 200.0
	var split: Dictionary = get_body_wear_split(stip, directive)
	for part in split:
		var amount: int = roundi(wear * float(split[part]) * BODY_WEAR_SCALE * toughness)
		if amount > 0:
			parts[part] = amount
	return {"condition": maxi(roundi(wear), 1), "parts": parts}


## The shares of a match's body wear by zone (adding up to 1) for this stipulation and directive - see STIP_BODY_WEAR, STAT_BODY_PART and
## DIRECTIVE_BODY_WEAR.
static func get_body_wear_split(stip: String, directive: String = "") -> Dictionary:
	var split: Dictionary = {}
	if STIP_BODY_WEAR.has(stip):
		split = (STIP_BODY_WEAR[stip] as Dictionary).duplicate()
	else:
		split = DEFAULT_BODY_WEAR.duplicate()
		var stats: Dictionary = MatchTypes.STIPULATIONS.get(stip, {}).get("stats", {})
		if not stats.is_empty():
			for part in split:
				split[part] = float(split[part]) * 0.5
			var stat_total: float = 0.0
			for stat in stats:
				stat_total += float(stats[stat])
			for stat in stats:
				var part: String = String(STAT_BODY_PART.get(stat, "torso"))
				split[part] = float(split.get(part, 0.0)) + 0.5 * float(stats[stat]) / stat_total
	var extra: Dictionary = DIRECTIVE_BODY_WEAR.get(directive, {})
	for part in extra:
		split[part] = float(split.get(part, 0.0)) + float(extra[part])
	var total: float = 0.0
	for part in split:
		total += float(split[part])
	for part in split:
		split[part] = float(split[part]) / total
	return split


## Takes one match's wear out of a wrestler: the condition, and each zone's share (see get_match_wear). `options` carries the match's
## "minutes", "stip" and "directive" (_apply_consequences's options).
static func _apply_wear(w: Wrestler, multiplier: float, options: Dictionary) -> void:
	var wear: Dictionary = get_match_wear(w, int(options.get("minutes", WEAR_BASE_MINUTES)), String(options.get("directive", "")), String(options.get("stip", "")), multiplier)
	w.change_condition(-int(wear["condition"]))
	var parts: Dictionary = wear["parts"]
	for part in parts:
		w.damage_body_part(part, int(parts[part]))


## The share of injuries that are serious (12-40 weeks out, and a risk to the career).
const SERIOUS_INJURY_CHANCE: float = 0.06


## (Phase 74) The injury is a named one in a body zone (Medical.pick_injury): a zone the match punishes and a worn-down zone are likelier to be
## the one that gives way, and a compromised zone (below Medical.COMPROMISED_LEVEL) is likelier to suffer its own serious injury - a Torn ACL,
## a Herniated Disc, a Concussion. Otherwise it is a knock of 1-6 weeks, or (SERIOUS_INJURY_CHANCE) that zone's serious injury anyway.
static func _roll_for_injury(w: Wrestler, multiplier: float = 1.0, body_split: Dictionary = {}) -> void:
	if w.is_injured:
		return  # already hurt, don't stack injuries

	if randf() < get_injury_chance(w, multiplier, body_split):
		w.is_injured = true
		Medical.on_injured(w)
		# The physio keeps track of who keeps getting hurt.
		w.injury_dates.append(GameState.get_total_days_elapsed())
		if w.injury_dates.size() > 6:
			w.injury_dates.remove_at(0)
		var injury: Dictionary = Medical.pick_injury(w, body_split, SERIOUS_INJURY_CHANCE)
		Medical.apply_injury(w, injury)
		# Now and then it is a serious one: months out, and sometimes the end of a career
		# (the next daily update retires them - see Lifecycle.daily_update).
		if bool(injury["serious"]):
			w.serious_injuries += 1
			if randf() < Aging.career_ending_chance(w) and w.retire_on_day < 0:
				w.retire_on_day = GameState.get_total_days_elapsed() + 1
				w.retirement_reason = "Injury"
