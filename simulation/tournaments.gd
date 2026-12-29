extends RefCounted
class_name Tournaments

## Tournaments and round-robin leagues (phase 55) - pure logic, no UI. A tournament is a Tournament resource (data/tournament.gd) in
## GameState.tournaments; its bouts are Dictionaries in Tournament.bracket_matches (the shape is documented there).
##
## A bout is fought as an ordinary booked match (always Singles) carrying "tournament_id" and "tournament_match_index"
## (MatchTypes.set_tournament_keys): the Match Builder offers the bouts a show can host (get_allowed_tournament_matches_for_show),
## MatchTypes.validate refuses a match that no longer fits its bout (check_match), and event_detail_screen._run_show hands every run match
## to record_match_result_for_show, which moves the bracket on or updates the league table there and then. Whether a bout is booked is
## never stored: it is booked while an unrun match on a show still to happen carries its keys (find_booking) - so taking it off the card,
## cancelling the show or a called-off match all free it again with no bookkeeping.
##
##  - Single Elimination: 4, 8 or 16 entrants in seed order (the New Tournament tab seeds by popularity), paired so the top seeds meet as
##    late as possible. The winner of round r, slot s goes to round r + 1, slot s / 2, side s % 2. A draw settles nothing - the bout has to
##    be booked again. The final's winner wins the tournament.
##  - Round Robin: one or two blocks of BLOCK_MIN-BLOCK_MAX, everyone meeting everyone in their block once (the circle method; an odd block
##    has a bye each matchday). WIN_POINTS for a win, DRAW_POINTS each for a time-limit draw. When every fixture is done: with two blocks the
##    block winners meet in a Final; with one, the leader wins - unless two or more are level on points at the top, when the top two meet
##    in a Tiebreak Final. Table order (get_table): points, wins, head-to-head, fewer losses, name.
##  - The prize (Tournament.title_reward): none, a title-shot briefcase for any singles title (REWARD_BRIEFCASE), or a singles title -
##    a vacant one is awarded to the winner, a held one gives the winner a briefcase good for a shot at it (see MatchTypes' briefcase).
##  - (Phase 68) ONE-NIGHT TOURNAMENTS: a later bracket bout can be booked before its line-up is known, as long as the bouts that decide it
##    (get_feeder_bouts) are booked on the same card or on an earlier show. Such a booking keeps an EMPTY side for each wrestler still to be
##    decided (booked side i is always the bout's side i, so "side 0 wins" means "the winner of the first feeder wins"); is_unresolved says so.
##    When a feeder is decided, _fill_bookings writes the winner straight into every booking of the next bout - on the same card, later that
##    night - and marks it "tournament_resolved" so the event page re-checks the whole match before it runs. On the card a feeder has to run
##    before the bout it feeds (get_card_problems; CardFlow refuses a move that breaks that). A booking still unresolved when its turn comes
##    is called off (get_unresolved_reason), and the bout has to be booked again.

const BRACKET_SIZES: Array[int] = [4, 8, 16]
## Entrants per league block.
const BLOCK_MIN: int = 4
const BLOCK_MAX: int = 10
const MAX_BLOCKS: int = 2
const BLOCK_NAMES: Array[String] = ["A", "B"]
const WIN_POINTS: int = 2
const DRAW_POINTS: int = 1
const LOSS_POINTS: int = 0
const REWARD_NONE: String = ""
const REWARD_BRIEFCASE: String = "Briefcase"
## What winning a tournament does for the winner.
const WINNER_POPULARITY: int = 3
const WINNER_MORALE: int = 8

const STAGE_BRACKET: String = "bracket"
const STAGE_LEAGUE: String = "league"
const STAGE_FINAL: String = "final"
const PENDING: String = "pending"
const DONE: String = "done"


# --- Looking things up ------------------------------------------------------------------------------

static func find_by_id(tournament_id: String) -> Tournament:
	if tournament_id == "":
		return null
	for t in GameState.tournaments:
		if t.tournament_id == tournament_id:
			return t
	return null


static func get_active() -> Array[Tournament]:
	var found: Array[Tournament] = []
	for t in GameState.tournaments:
		if t.is_active():
			found.append(t)
	return found


## Completed and abandoned tournaments, the most recently finished first.
static func get_finished() -> Array[Tournament]:
	var found: Array[Tournament] = []
	for t in GameState.tournaments:
		if not t.is_active():
			found.append(t)
	found.sort_custom(func(a: Tournament, b: Tournament) -> bool: return a.completed_day > b.completed_day)
	return found


## How many rounds a bracket has (log2 of its size), or how many matchdays a league's biggest block has (its final not counted).
static func get_round_count(t: Tournament) -> int:
	if t.is_league():
		var most: int = 0
		for bout in t.bracket_matches:
			if String(bout["stage"]) == STAGE_LEAGUE:
				most = maxi(most, int(bout["round"]) + 1)
		return most
	var rounds: int = 0
	var remaining: int = t.size
	while remaining > 1:
		remaining = remaining >> 1
		rounds += 1
	return rounds


## "Round 1", "Quarter Final", "Semi Final" or "Final" in a bracket; "Matchday 3" in a league.
static func get_round_name(t: Tournament, round_index: int) -> String:
	if t.is_league():
		return "Matchday %d" % (round_index + 1)
	var from_end: int = get_round_count(t) - 1 - round_index
	if from_end == 0:
		return "Final"
	if from_end == 1:
		return "Semi Final"
	if from_end == 2:
		return "Quarter Final"
	return "Round %d" % (round_index + 1)


## "Block A" - or "League" when there is only one block.
static func get_block_label(t: Tournament, block: String) -> String:
	return "Block %s" % block if t.block_count > 1 else "League"


## What a bout is within its tournament: "Semi Final", "Block A", "Tiebreak Final" ... ("" for no such bout).
static func get_bout_label(t: Tournament, index: int) -> String:
	if t == null or index < 0 or index >= t.bracket_matches.size():
		return ""
	var bout: Dictionary = t.bracket_matches[index]
	var stage: String = String(bout["stage"])
	if stage == STAGE_FINAL:
		return String(bout.get("label", "Final"))
	if stage == STAGE_LEAGUE:
		return get_block_label(t, String(bout["block"]))
	return get_round_name(t, int(bout["round"]))


## "A vs B" for a bout in ring names ("TBD" for a side not decided yet).
static func describe_sides(bout: Dictionary) -> String:
	var names: Array[String] = []
	for side_name in bout["sides"]:
		names.append(Personas.display(String(side_name)) if String(side_name) != "" else "TBD")
	return " vs ".join(names)


## "King of the Ring - Semi Final: A vs B" - how a bout reads in a pick list. (Phase 68: a side still to be decided reads "Winner of
## Quarter Final 2" - see describe_bout_sides.)
static func describe_bout(t: Tournament, index: int) -> String:
	return "%s - %s: %s" % [t.tournament_name, get_bout_label(t, index), describe_bout_sides(t, index)]


## (Phase 68) A bout's own name, told apart from the others in its round: "Quarter Final 2", "Semi Final 1", "Final" (a league's bouts by
## get_bout_label).
static func get_bout_name(t: Tournament, index: int) -> String:
	if t == null or index < 0 or index >= t.bracket_matches.size():
		return ""
	var bout: Dictionary = t.bracket_matches[index]
	if String(bout["stage"]) != STAGE_BRACKET:
		return get_bout_label(t, index)
	var round_index: int = int(bout["round"])
	var bout_name: String = get_round_name(t, round_index)
	if (t.size >> (round_index + 1)) > 1:
		bout_name += " %d" % (int(bout["slot"]) + 1)
	return bout_name


## (Phase 68) One side of a bout as it reads now: the wrestler's ring name, "Winner of Semi Final 1" while the bout that decides it is still
## to be fought, or "TBD".
static func describe_bout_side(t: Tournament, index: int, side: int) -> String:
	var entrant: String = String(t.bracket_matches[index]["sides"][side])
	if entrant != "":
		return Personas.display(entrant)
	var feeder: int = get_feeder_bouts(t, index)[side]
	return ("Winner of %s" % get_bout_name(t, feeder)) if feeder >= 0 else "TBD"


## (Phase 68) "A vs Winner of Semi Final 2" - both sides by describe_bout_side.
static func describe_bout_sides(t: Tournament, index: int) -> String:
	return "%s vs %s" % [describe_bout_side(t, index, 0), describe_bout_side(t, index, 1)]


## "King of the Ring - Semi Final" / "G1 Climax - Block A" for a booked or run match that is a tournament bout ("" for any other match, or
## one whose tournament is gone).
static func describe_match_context(match_data: Dictionary) -> String:
	var t: Tournament = find_by_id(MatchTypes.get_tournament_id(match_data))
	var index: int = MatchTypes.get_tournament_match_index(match_data)
	if t == null or index < 0 or index >= t.bracket_matches.size():
		return ""
	return "%s - %s" % [t.tournament_name, get_bout_label(t, index)]


## The prize in words, e.g. "A shot at the World Heavyweight Championship".
static func describe_reward(title_reward: String) -> String:
	if title_reward == REWARD_NONE:
		return "The glory"
	if title_reward == REWARD_BRIEFCASE:
		return "A title-shot briefcase (any singles title)"
	var title: Title = _find_title(title_reward)
	if title != null and title.is_vacant:
		return "The vacant %s" % title_reward
	return "A shot at the %s" % title_reward


## Where the tournament has got to: "Semi Final", "Matchday 2", "Tiebreak Final", "Won by X" or "Abandoned".
static func get_stage_text(t: Tournament) -> String:
	if t.status == Tournament.COMPLETED:
		return "Won by %s" % Personas.display(t.winner)
	if t.status == Tournament.ABANDONED:
		return "Abandoned"
	for bout in t.bracket_matches:
		if String(bout["stage"]) == STAGE_FINAL and String(bout["status"]) == PENDING:
			return String(bout.get("label", "Final"))
	return get_round_name(t, t.current_round)


## What is riding on a bout, for the Match Builder: where the winner goes, or the points on offer.
static func describe_stakes(t: Tournament, index: int) -> String:
	var bout: Dictionary = t.bracket_matches[index]
	if String(bout["stage"]) == STAGE_LEAGUE:
		return "A %s fixture in %s: %s for a win, %s each for a time-limit draw." % [
			get_block_label(t, String(bout["block"])), t.tournament_name, UITheme.plural(WIN_POINTS, "point"), UITheme.plural(DRAW_POINTS, "point")]
	if _is_deciding_bout(t, bout):
		return "The winner wins %s - prize: %s. A knockout bout needs a winner - no draws." % [t.tournament_name, describe_reward(t.title_reward)]
	return "The winner goes through to the %s of %s. A knockout bout needs a winner - no draws." % [get_round_name(t, int(bout["round"]) + 1), t.tournament_name]


## A bout whose winner wins the tournament (a bracket's final, or a league's final).
static func _is_deciding_bout(t: Tournament, bout: Dictionary) -> bool:
	var stage: String = String(bout["stage"])
	return stage == STAGE_FINAL or (stage == STAGE_BRACKET and int(bout["round"]) == get_round_count(t) - 1)


# --- Starting a tournament ------------------------------------------------------------------------------

## "" if a tournament like this can be started, or the reason it can't. `participants` are real names in seed order.
static func check_can_create(tournament_name: String, format: String, participants: Array, title_reward: String = REWARD_NONE, block_count: int = 1) -> String:
	var clean_name: String = tournament_name.strip_edges()
	if clean_name == "":
		return "Give the tournament a name."
	for t in get_active():
		if t.tournament_name.to_lower() == clean_name.to_lower():
			return "%s is already running." % t.tournament_name
	var seen: Dictionary = {}
	for entrant in participants:
		var entrant_name: String = String(entrant)
		if seen.has(entrant_name):
			return "%s is entered twice." % entrant_name
		seen[entrant_name] = true
		if GameState.get_wrestler_by_name(entrant_name) == null:
			return "%s isn't on your roster." % entrant_name
	var count: int = participants.size()
	if format == Tournament.SINGLE_ELIMINATION:
		if not BRACKET_SIZES.has(count):
			return "A knockout bracket needs 4, 8 or 16 entrants (you have %d)." % count
	elif format == Tournament.ROUND_ROBIN:
		if block_count < 1 or block_count > MAX_BLOCKS:
			return "A league has one or two blocks."
		if count < BLOCK_MIN * block_count or count > BLOCK_MAX * block_count:
			return "%s needs %d to %d entrants (you have %d)." % ["A league" if block_count == 1 else "A league of two blocks", BLOCK_MIN * block_count, BLOCK_MAX * block_count, count]
	else:
		return "Pick a format."
	if title_reward != REWARD_NONE and title_reward != REWARD_BRIEFCASE:
		var title: Title = _find_title(title_reward)
		if title == null or not title.is_active:
			return "Pick a title for the prize."
		if title.is_team_title():
			return "Tournament bouts are singles matches: the prize can't be a team title."
		for entrant in participants:
			var w: Wrestler = GameState.get_wrestler_by_name(String(entrant))
			if w != null and not Divisions.can_hold(w, title):
				return "%s can't hold the %s, so can't enter a tournament for it." % [String(entrant), title.title_name]
	return ""


## Starts a knockout bracket (participants in seed order) and adds it to GameState.tournaments. Null (and nothing started) if
## check_can_create refuses it.
static func create_single_elimination(tournament_name: String, participants: Array, title_reward: String = REWARD_NONE) -> Tournament:
	if check_can_create(tournament_name, Tournament.SINGLE_ELIMINATION, participants, title_reward) != "":
		return null
	var t: Tournament = _new_tournament(tournament_name, Tournament.SINGLE_ELIMINATION, participants, title_reward)
	var seeds: Array[int] = _seed_order(t.size)
	for round_index in range(get_round_count(t)):
		for slot in range(t.size >> (round_index + 1)):
			var sides: Array = ["", ""]
			if round_index == 0:
				sides = [t.participants[seeds[slot * 2]], t.participants[seeds[slot * 2 + 1]]]
			t.bracket_matches.append(_new_bout(round_index, slot, STAGE_BRACKET, "", sides))
	GameState.tournaments.append(t)
	return t


## Starts a round-robin league of one or two blocks (participants in seed order - two blocks are dealt out A, B, B, A ... so the top seeds
## are split) and adds it to GameState.tournaments. Null (and nothing started) if check_can_create refuses it.
@warning_ignore("integer_division")
static func create_round_robin(tournament_name: String, participants: Array, title_reward: String = REWARD_NONE, block_count: int = 1) -> Tournament:
	if check_can_create(tournament_name, Tournament.ROUND_ROBIN, participants, title_reward, block_count) != "":
		return null
	var t: Tournament = _new_tournament(tournament_name, Tournament.ROUND_ROBIN, participants, title_reward)
	t.block_count = block_count
	var blocks: Array = []
	for b in range(block_count):
		blocks.append([])
	for i in range(t.participants.size()):
		var lap: int = i / block_count
		var b: int = i % block_count if lap % 2 == 0 else block_count - 1 - (i % block_count)
		blocks[b].append(t.participants[i])
		t.league_standings[t.participants[i]] = {"played": 0, "wins": 0, "losses": 0, "draws": 0, "points": 0, "block": BLOCK_NAMES[b]}
	# Matchday by matchday, block A's fixtures before block B's.
	var schedules: Array = []
	var most_rounds: int = 0
	for b in range(block_count):
		var schedule: Array = _round_robin_schedule(blocks[b])
		schedules.append(schedule)
		most_rounds = maxi(most_rounds, schedule.size())
	for round_index in range(most_rounds):
		for b in range(block_count):
			if round_index >= schedules[b].size():
				continue
			var slot: int = 0
			for pair in schedules[b][round_index]:
				t.bracket_matches.append(_new_bout(round_index, slot, STAGE_LEAGUE, BLOCK_NAMES[b], pair))
				slot += 1
	GameState.tournaments.append(t)
	return t


static func _new_tournament(tournament_name: String, format: String, participants: Array, title_reward: String) -> Tournament:
	var t := Tournament.new()
	t.tournament_id = _new_id()
	t.tournament_name = tournament_name.strip_edges()
	t.format = format
	for entrant in participants:
		t.participants.append(String(entrant))
	t.size = t.participants.size()
	t.title_reward = title_reward
	t.created_day = GameState.get_total_days_elapsed()
	t.status = Tournament.ACTIVE
	t.current_round = 0
	return t


static func _new_id() -> String:
	var number: int = GameState.tournaments.size() + 1
	while find_by_id("tournament_%d" % number) != null:
		number += 1
	return "tournament_%d" % number


static func _new_bout(round_index: int, slot: int, stage: String, block: String, sides: Array) -> Dictionary:
	return {
		"round": round_index, "slot": slot, "stage": stage, "block": block,
		"sides": [String(sides[0]), String(sides[1])],
		"status": PENDING, "winner": "", "draw": false, "walkover": false,
		"show_name": "", "show_day": -1, "rating": 0.0,
	}


## Bracket positions for seeds 0..size-1 so that consecutive pairs are the first round: 1 v 8, 4 v 5, 2 v 7, 3 v 6 for eight.
static func _seed_order(bracket_size: int) -> Array[int]:
	var order: Array[int] = [0, 1]
	while order.size() < bracket_size:
		var doubled: int = order.size() * 2
		var next: Array[int] = []
		for seed in order:
			next.append(seed)
			next.append(doubled - 1 - seed)
		order = next
	return order


## Everyone in a block meets everyone else once: an Array of matchdays, each an Array of [name, name] pairs (the circle method; an odd block
## gets a bye each matchday, which is simply left out).
@warning_ignore("integer_division")
static func _round_robin_schedule(names: Array) -> Array:
	var pool: Array = names.duplicate()
	if pool.size() % 2 == 1:
		pool.append("")
	var count: int = pool.size()
	var rounds: Array = []
	for round_index in range(count - 1):
		var pairs: Array = []
		for i in range(count / 2):
			var home: String = String(pool[i])
			var away: String = String(pool[count - 1 - i])
			if home != "" and away != "":
				pairs.append([home, away])
		rounds.append(pairs)
		# Everyone but the first moves round one place.
		pool.insert(1, pool.pop_back())
	return rounds


# --- Booking -------------------------------------------------------------------------------------------

## The bouts that could be fought now: still to be decided, with both wrestlers known (indexes into bracket_matches, earliest first).
static func get_pending_matches(t: Tournament) -> Array[int]:
	var found: Array[int] = []
	if t == null or not t.is_active():
		return found
	for i in range(t.bracket_matches.size()):
		var bout: Dictionary = t.bracket_matches[i]
		if String(bout["status"]) == PENDING and not Array(bout["sides"]).has(""):
			found.append(i)
	return found


## The show a bout is booked on (an unrun match on a show still to happen carries its keys), or null. `ignore` is a match that doesn't
## count (the one being edited).
static func find_booking(t: Tournament, index: int, ignore: Dictionary = {}) -> Show:
	for show in GameState.events:
		if show.is_completed or show.is_cancelled:
			continue
		for match_data in show.matches:
			if is_same(match_data, ignore) or String(match_data.get("result", "")) != "":
				continue
			if MatchTypes.get_tournament_id(match_data) == t.tournament_id and MatchTypes.get_tournament_match_index(match_data) == index:
				return show
	return null


## The tournament bouts this show could host: every pending bout of every running tournament that isn't booked anywhere yet (the match being
## edited, `editing`, doesn't count as a booking). [{"tournament": Tournament, "index": int, "label": String, "problem": String,
## "unresolved": bool}] - a bout with a "problem" (someone hurt, suspended, on another brand ...) is listed but can't be booked tonight.
## (Phase 68) A bracket bout whose line-up isn't decided yet is listed too ("unresolved") once the bouts that decide it are booked on this
## card or an earlier show (check_feeders_for_show): its known wrestler, if any, is checked; the rest are decided on the night.
static func get_allowed_tournament_matches_for_show(show: Show, editing: Dictionary = {}) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if show != null and (show.is_completed or show.is_cancelled):
		return found
	for t in get_active():
		var bookable: Array[int] = get_pending_matches(t)
		for index in range(t.bracket_matches.size()):
			if not bookable.has(index) and String(t.bracket_matches[index]["status"]) == PENDING and Array(t.bracket_matches[index]["sides"]).has("") \
					and check_feeders_for_show(t, index, show) == "":
				bookable.append(index)
		bookable.sort()
		for index in bookable:
			if find_booking(t, index, editing) != null:
				continue
			var problem: String = ""
			for side_name in t.bracket_matches[index]["sides"]:
				if String(side_name) == "":
					continue
				var w: Wrestler = GameState.get_wrestler_by_name(String(side_name))
				if w == null:
					problem = "%s is no longer on the roster" % String(side_name)
					break
				var ringside: String = MatchTypes.get_ringside_problem(w)
				if ringside != "":
					problem = "%s is %s" % [w.get_display_name(), ringside if ringside != "walked out" else "on a walkout"]
					break
				if show != null and not Brands.belongs_on(w, show):
					problem = "%s works another brand" % w.get_display_name()
					break
			found.append({"tournament": t, "index": index, "label": describe_bout(t, index), "problem": problem,
				"unresolved": Array(t.bracket_matches[index]["sides"]).has("")})
	return found


# --- One-night tournaments (phase 68) ------------------------------------------------------------------------

## The bouts whose winners fill this bout's two sides, in side order: [side 0's, side 1's], -1 for a side nothing feeds (a first-round bout,
## a league fixture, a league's final). The winner of round r, slot s goes to round r + 1, slot s / 2, side s % 2 - so the bout at round r,
## slot s is fed by round r - 1's slots 2s and 2s + 1.
static func get_feeder_bouts(t: Tournament, bout_index: int) -> Array[int]:
	var feeders: Array[int] = [-1, -1]
	if t == null or bout_index < 0 or bout_index >= t.bracket_matches.size():
		return feeders
	var bout: Dictionary = t.bracket_matches[bout_index]
	if String(bout["stage"]) != STAGE_BRACKET or int(bout["round"]) == 0:
		return feeders
	for side in [0, 1]:
		feeders[side] = _find_bracket_index(t, int(bout["round"]) - 1, int(bout["slot"]) * 2 + side)
	return feeders


## Is this booked match a tournament bout with a side still to be decided (an empty side - see the header)?
static func is_unresolved(match_data: Dictionary) -> bool:
	if not MatchTypes.is_tournament_match(match_data):
		return false
	for side in match_data["sides"]:
		if Array(side).is_empty():
			return true
	return false


## "" if every undecided side of this bout will be settled before `show` runs it: the bout that decides it is booked on this card or on a
## show on an earlier day. Otherwise why not. (The order on the card itself is get_card_problems'.)
static func check_feeders_for_show(t: Tournament, index: int, show: Show) -> String:
	if t == null or index < 0 or index >= t.bracket_matches.size():
		return "Pick a tournament bout."
	var bout: Dictionary = t.bracket_matches[index]
	var feeders: Array[int] = get_feeder_bouts(t, index)
	for side in [0, 1]:
		if String(bout["sides"][side]) != "":
			continue
		var feeder: int = feeders[side]
		if feeder < 0:
			return "That %s bout's line-up isn't decided yet." % t.tournament_name
		var feeder_name: String = get_bout_name(t, feeder)
		var booked: Show = find_booking(t, feeder)
		if booked == null:
			return "Book the %s first (on this card or an earlier show): its winner fills this bout." % feeder_name
		if show != null and booked != show and booked.scheduled_total_days >= show.scheduled_total_days:
			return "The %s is booked on %s (%s), which doesn't run before this show." % [feeder_name, booked.show_name, booked.get_scheduled_display()]
	return ""


## What is wrong with the one-night tournament bouts on an unrun card: an unresolved bout that runs before a bout deciding its line-up, or
## whose deciding bout is no longer booked in time. One line each (for CardFlow.get_warnings); [] when it's all in order.
static func get_card_problems(show: Show) -> Array[String]:
	var problems: Array[String] = []
	if show == null or show.is_completed or show.is_cancelled:
		return problems
	var order: Array[Dictionary] = CardFlow.get_running_order(show)
	var places: Dictionary = {}     # "tournament_id:index" -> place in the running order, for every unrun bout on the card
	for i in range(order.size()):
		var entry: Dictionary = order[i]["entry"]
		if order[i]["kind"] == "match" and MatchTypes.is_tournament_match(entry) and String(entry.get("result", "")) == "":
			places["%s:%d" % [MatchTypes.get_tournament_id(entry), MatchTypes.get_tournament_match_index(entry)]] = i
	for i in range(order.size()):
		var match_data: Dictionary = order[i]["entry"]
		if order[i]["kind"] != "match" or String(match_data.get("result", "")) != "" or not is_unresolved(match_data):
			continue
		var t: Tournament = find_by_id(MatchTypes.get_tournament_id(match_data))
		var index: int = MatchTypes.get_tournament_match_index(match_data)
		if t == null or not t.is_active() or index < 0 or index >= t.bracket_matches.size():
			continue
		var feeders: Array[int] = get_feeder_bouts(t, index)
		for side in [0, 1]:
			if not Array(match_data["sides"][side]).is_empty() or feeders[side] < 0:
				continue
			var key: String = "%s:%d" % [t.tournament_id, feeders[side]]
			var feeder_name: String = get_bout_name(t, feeders[side])
			if places.has(key):
				if int(places[key]) > i:
					problems.append("The %s of %s runs before the %s that decides its line-up: move it later on the card." % [get_bout_name(t, index), t.tournament_name, feeder_name])
			else:
				var problem: String = check_feeders_for_show(t, index, show)
				if problem != "":
					problems.append("%s %s: %s" % [t.tournament_name, get_bout_name(t, index), problem])
				break
	return problems


## The first of get_card_problems ("" for none) - what CardFlow checks a reordering against.
static func check_card_order(show: Show) -> String:
	var problems: Array[String] = get_card_problems(show)
	return problems[0] if not problems.is_empty() else ""


## The "Match cancelled - ..." text for a bout whose turn has come with its line-up still not decided (a bout before it on the card was
## called off, or never ran). "" if it is a whole line-up.
static func get_unresolved_reason(match_data: Dictionary) -> String:
	if not is_unresolved(match_data):
		return ""
	var t: Tournament = find_by_id(MatchTypes.get_tournament_id(match_data))
	var index: int = MatchTypes.get_tournament_match_index(match_data)
	if t == null or index < 0 or index >= t.bracket_matches.size():
		return "Match cancelled - its tournament is gone, and nobody knew who was in it."
	var waiting: Array[String] = []
	var feeders: Array[int] = get_feeder_bouts(t, index)
	for side in [0, 1]:
		if Array(match_data["sides"][side]).is_empty() and feeders[side] >= 0:
			waiting.append(get_bout_name(t, feeders[side]))
	return "Match cancelled - the %s of %s had no line-up: %s produced no winner. Book the bout again." % [
		get_bout_name(t, index), t.tournament_name, " and ".join(waiting) if not waiting.is_empty() else "the bout before it"]


## Writes a bout's decided sides into its bookings on upcoming shows that were made before they were known (booked side i is the bout's
## side i) - including one later on the card that is running right now. A booking whose line-up this completes is marked
## "tournament_resolved", so the event page re-checks the whole match (MatchTypes.validate) before it runs.
static func _fill_bookings(t: Tournament, index: int) -> void:
	if index < 0 or index >= t.bracket_matches.size():
		return
	var bout: Dictionary = t.bracket_matches[index]
	for show in GameState.events:
		if show.is_completed or show.is_cancelled:
			continue
		for match_data in show.matches:
			if String(match_data.get("result", "")) == "" and MatchTypes.get_tournament_id(match_data) == t.tournament_id \
					and MatchTypes.get_tournament_match_index(match_data) == index:
				_fill_from_bout(match_data, bout)


## Fills an unresolved booking from its bout as it stands now (the event page calls it as the bout's turn comes, in case a side was decided
## some way _fill_bookings didn't see). True if its line-up is now whole.
static func resolve_booking(match_data: Dictionary) -> bool:
	if not is_unresolved(match_data):
		return true
	var t: Tournament = find_by_id(MatchTypes.get_tournament_id(match_data))
	var index: int = MatchTypes.get_tournament_match_index(match_data)
	if t == null or index < 0 or index >= t.bracket_matches.size():
		return false
	_fill_from_bout(match_data, t.bracket_matches[index])
	return not is_unresolved(match_data)


static func _fill_from_bout(match_data: Dictionary, bout: Dictionary) -> void:
	if not is_unresolved(match_data):
		return
	var sides: Array = match_data["sides"]
	for side in range(mini(2, sides.size())):
		var entrant: String = String(bout["sides"][side])
		if entrant != "" and Array(sides[side]).is_empty():
			sides[side] = [entrant]
	if not is_unresolved(match_data):
		match_data["tournament_resolved"] = true


## Can this bout end in a time-limit draw? Only a league fixture can (a knockout bout, or any final, needs a winner).
static func allows_draw(t: Tournament, index: int) -> bool:
	if t == null or index < 0 or index >= t.bracket_matches.size():
		return true
	return String(t.bracket_matches[index]["stage"]) == STAGE_LEAGUE


## The rules a match that is a tournament bout has to keep (from MatchTypes.validate; "" for any other match): its tournament is still
## running, the bout is still to be decided, and it is the bout's two wrestlers, one on one - with no draw in a knockout bout.
static func check_match(match_data: Dictionary) -> String:
	var tournament_id: String = MatchTypes.get_tournament_id(match_data)
	if tournament_id == "":
		return ""
	var t: Tournament = find_by_id(tournament_id)
	if t == null:
		return "That tournament no longer exists."
	if not t.is_active():
		return "%s is over: its bouts can't be booked any more." % t.tournament_name
	var index: int = MatchTypes.get_tournament_match_index(match_data)
	if index < 0 or index >= t.bracket_matches.size():
		return "Pick a tournament bout."
	var bout: Dictionary = t.bracket_matches[index]
	if String(bout["status"]) != PENDING:
		return "That %s bout has already been decided." % t.tournament_name
	# (Phase 68) A bout booked before its line-up is known: checked side by side against the bout.
	if is_unresolved(match_data) or Array(bout["sides"]).has(""):
		return _check_unresolved_match(t, index, match_data)
	if String(match_data["type"]) != "Singles":
		return "A %s bout is a singles match." % t.tournament_name
	var names: Array[String] = MatchTypes.get_participants(match_data)
	if names.size() != 2 or not names.has(String(bout["sides"][0])) or not names.has(String(bout["sides"][1])):
		return "This is the %s bout %s: the line-up can't be changed." % [get_bout_label(t, index), describe_sides(bout)]
	if MatchTypes.is_draw(match_data) and not allows_draw(t, index):
		return "A knockout bout needs a winner: it can't end in a time-limit draw."
	return ""


## (Phase 68) check_match for a bout whose line-up isn't all known yet (MatchTypes.validate hands it straight here - the rest of its checks
## wait until the line-up is decided on the night, see the event page's _run_show). A singles match whose side i is the bout's side i: the
## known wrestler exactly, an EMPTY side for one still to be decided. A knockout needs a winner, and a title can only be on the line when it
## is vacant or its champion is already in the bout.
static func _check_unresolved_match(t: Tournament, index: int, match_data: Dictionary) -> String:
	var bout: Dictionary = t.bracket_matches[index]
	var sides: Array = match_data["sides"]
	var line_up: String = "This is the %s bout %s: the line-up can't be changed." % [get_bout_label(t, index), describe_bout_sides(t, index)]
	if String(match_data["type"]) != "Singles":
		return "A %s bout is a singles match." % t.tournament_name
	if sides.size() != 2:
		return line_up
	for side in [0, 1]:
		var entrant: String = String(bout["sides"][side])
		var booked: Array = sides[side]
		if entrant == "":
			if not booked.is_empty():
				return "The %s is decided on the night: leave that side to the winner of the bout before it." % describe_bout_side(t, index, side)
			if get_feeder_bouts(t, index)[side] < 0:
				return "That %s bout's line-up isn't decided yet." % t.tournament_name
		elif booked.size() != 1 or String(booked[0]) != entrant:
			return line_up
		else:
			var problem: String = MatchTypes.get_ringside_problem(GameState.get_wrestler_by_name(entrant))
			if problem != "":
				return "%s is %s and can't be booked." % [Personas.display(entrant), problem]
	if MatchTypes.is_draw(match_data):
		return "A knockout bout needs a winner: it can't end in a time-limit draw."
	var winner_side: int = int(match_data["winner_side"])
	if winner_side < 0 or winner_side > 1:
		return "Pick a winner."
	if bool(match_data.get("is_title_match", false)):
		var title: Title = _find_title(String(match_data["title_name"]))
		if title == null or not title.is_active:
			return "Pick a title."
		if title.is_team_title():
			return "A tournament bout is a singles match: the %s can't be on the line." % title.title_name
		if not title.is_vacant:
			var champion_in: bool = false
			for holder in title.holder_names:
				if MatchTypes.get_participants(match_data).has(holder):
					champion_in = true
			if not champion_in:
				return "The %s champion isn't in this bout yet: put the title on the line once the line-up is known." % title.title_name
	return ""


## The show-level rule (validate has no show): a bout can only be booked once. "" if fine. `ignore` is the match being edited.
## (Phase 68) A bout booked before its line-up is known also needs the bouts that decide it booked in time (check_feeders_for_show).
static func check_booking(match_data: Dictionary, show: Show, ignore: Dictionary = {}) -> String:
	var t: Tournament = find_by_id(MatchTypes.get_tournament_id(match_data))
	if t == null:
		return ""
	if is_unresolved(match_data):
		var feeder_problem: String = check_feeders_for_show(t, MatchTypes.get_tournament_match_index(match_data), show)
		if feeder_problem != "":
			return feeder_problem
	var booked: Show = find_booking(t, MatchTypes.get_tournament_match_index(match_data), ignore)
	if booked == null:
		return ""
	if booked == show:
		return "That %s bout is already on this card." % t.tournament_name
	return "That %s bout is already booked on %s (%s)." % [t.tournament_name, booked.show_name, booked.get_scheduled_display()]


# --- Results -------------------------------------------------------------------------------------------

## A run match: if it is a tournament bout, records it (see record_match_result). Returns the "Tournament: ..." lines to add to its result.
static func record_match_result_for_show(match_data: Dictionary, show: Show) -> Array[String]:
	var t: Tournament = find_by_id(MatchTypes.get_tournament_id(match_data))
	if t == null:
		return [] as Array[String]
	return record_match_result(t, match_data, show)


## Records a run bout: in a bracket the winner moves into the next round's slot (or, in the final, is crowned); in a league the table is
## updated, and once every fixture is done the block winners (or a tiebreak) go to a final, or the leader is crowned. A draw in a knockout
## bout settles nothing - it has to be booked again. A called-off match, or one that no longer fits its bout, changes nothing.
## Returns lines to add to the match's result, each starting "Tournament:".
static func record_match_result(t: Tournament, match_data: Dictionary, show: Show = null) -> Array[String]:
	var notes: Array[String] = []
	if t == null or not t.is_active() or MatchTypes.get_tournament_id(match_data) != t.tournament_id:
		return notes
	var result: String = String(match_data.get("result", ""))
	if result == "" or result.begins_with("Match cancelled"):
		return notes
	var index: int = MatchTypes.get_tournament_match_index(match_data)
	if index < 0 or index >= t.bracket_matches.size():
		return notes
	var bout: Dictionary = t.bracket_matches[index]
	var names: Array[String] = MatchTypes.get_participants(match_data)
	if String(bout["status"]) != PENDING or names.size() != 2 or not names.has(String(bout["sides"][0])) or not names.has(String(bout["sides"][1])):
		notes.append("Tournament: this result doesn't count towards %s (the bout was already decided, or its line-up changed)." % t.tournament_name)
		return notes
	bout["show_name"] = show.show_name if show != null else ""
	bout["show_day"] = show.scheduled_total_days if show != null else GameState.get_total_days_elapsed()
	bout["rating"] = float(match_data.get("rating", 0.0))
	var is_draw: bool = MatchTypes.is_draw(match_data)
	var winner_name: String = "" if is_draw else String(match_data["sides"][int(match_data["winner_side"])][0])
	_decide(t, index, winner_name, is_draw, notes)
	return notes


## "" if a walkover can be awarded in this bout (it is still to be decided and both wrestlers are known), or the reason it can't.
static func check_walkover(t: Tournament, index: int) -> String:
	if t == null or not t.is_active():
		return "The tournament is over."
	if index < 0 or index >= t.bracket_matches.size():
		return "Pick a bout."
	var bout: Dictionary = t.bracket_matches[index]
	if String(bout["status"]) != PENDING:
		return "That bout has already been decided."
	if Array(bout["sides"]).has(""):
		return "That bout's line-up isn't decided yet."
	return ""


## Decides a bout without a match (one of them can't wrestle, or has left): `winner_name` goes through, or takes the points. A booking of the
## bout on an upcoming show becomes an ordinary match. Returns the "Tournament: ..." lines ([] if check_walkover refuses it).
static func record_walkover(t: Tournament, index: int, winner_name: String) -> Array[String]:
	var notes: Array[String] = []
	if check_walkover(t, index) != "" or not Array(t.bracket_matches[index]["sides"]).has(winner_name):
		return notes
	_unbook(t, index)
	t.bracket_matches[index]["walkover"] = true
	_decide(t, index, winner_name, false, notes)
	return notes


# --- Emergency substitutions and byes (phase 72) --------------------------------------------------------------

## Can this entrant not wrestle right now - gone from the roster, hurt, resting, walked out, suspended or being repackaged?
static func is_unfit(entrant: String) -> bool:
	return entrant != "" and MatchTypes.get_ringside_problem(GameState.get_wrestler_by_name(entrant)) != ""


## Why an entrant can't wrestle ("" if they can), for the UI: "is injured", "has left the promotion"...
static func describe_unfit(entrant: String) -> String:
	var w: Wrestler = GameState.get_wrestler_by_name(entrant)
	if w == null:
		return "has left the promotion"
	var problem: String = MatchTypes.get_ringside_problem(w)
	return ("is " + problem) if problem != "" else ""


## The still-pending bouts `entrant` is named in (indexes).
static func get_pending_bouts_for(t: Tournament, entrant: String) -> Array[int]:
	var found: Array[int] = []
	for i in range(t.bracket_matches.size()):
		var bout: Dictionary = t.bracket_matches[i]
		if String(bout["status"]) == PENDING and Array(bout["sides"]).has(entrant):
			found.append(i)
	return found


## "" if `new_worker` could take `old_worker`'s place in the tournament, or why not: the tournament is running, `old_worker` still has a bout
## to fight, and `new_worker` is on the roster, fit, not already entered and able to hold a title prize.
static func check_substitute(t: Tournament, old_worker: String, new_worker: String) -> String:
	if t == null or not t.is_active():
		return "The tournament is over."
	if not t.participants.has(old_worker):
		return "%s isn't in %s." % [old_worker, t.tournament_name]
	if get_pending_bouts_for(t, old_worker).is_empty():
		return "%s has no bout left in %s - there's nobody to replace." % [Personas.display(old_worker), t.tournament_name]
	var w: Wrestler = GameState.get_wrestler_by_name(new_worker)
	if w == null:
		return "%s isn't on your roster." % new_worker
	var problem: String = MatchTypes.get_ringside_problem(w)
	if problem != "":
		return "%s is %s." % [w.get_display_name(), problem]
	if t.participants.has(new_worker):
		return "%s is already in %s." % [w.get_display_name(), t.tournament_name]
	if t.title_reward != REWARD_NONE and t.title_reward != REWARD_BRIEFCASE:
		var title: Title = _find_title(t.title_reward)
		if title != null and not Divisions.can_hold(w, title):
			return "%s can't hold the %s, so can't enter a tournament for it." % [w.get_display_name(), title.title_name]
	# The substitute inherits every unrun booking of those bouts: each show's brand rules must allow them (Brands.check_swap).
	var bouts: Array[int] = get_pending_bouts_for(t, old_worker)
	for show in GameState.events:
		if show.is_completed or show.is_cancelled:
			continue
		for match_data in show.matches:
			if String(match_data.get("result", "")) == "" and MatchTypes.get_tournament_id(match_data) == t.tournament_id \
					and bouts.has(MatchTypes.get_tournament_match_index(match_data)):
				var brand_problem: String = Brands.check_swap(show, old_worker, new_worker)
				if brand_problem != "":
					return brand_problem
	return ""


## Puts `new_worker` in `old_worker`'s place (phase 72): their seed in `participants`, every pending bout they are named in (decided bouts
## keep who really fought them), a league's points so far (the substitute carries on the record), and every unrun booking of those bouts on
## upcoming shows - so a one-night tournament's later bout picks the substitute up too. Returns "" or why not (check_substitute).
static func substitute_participant(t: Tournament, old_worker: String, new_worker: String) -> String:
	var problem: String = check_substitute(t, old_worker, new_worker)
	if problem != "":
		return problem
	t.participants[t.participants.find(old_worker)] = new_worker
	if t.league_standings.has(old_worker):
		t.league_standings[new_worker] = t.league_standings[old_worker]
		t.league_standings.erase(old_worker)
	var bouts: Array[int] = get_pending_bouts_for(t, old_worker)
	for index in bouts:
		var sides: Array = t.bracket_matches[index]["sides"]
		sides[sides.find(old_worker)] = new_worker
		t.bracket_matches[index]["sub_for"] = old_worker
	for show in GameState.events:
		if show.is_completed or show.is_cancelled:
			continue
		for match_data in show.matches:
			if String(match_data.get("result", "")) != "" or MatchTypes.get_tournament_id(match_data) != t.tournament_id:
				continue
			if not bouts.has(MatchTypes.get_tournament_match_index(match_data)):
				continue
			for side in match_data["sides"]:
				var at: int = Array(side).find(old_worker)
				if at >= 0:
					side[at] = new_worker
	var note: String = "%s replaces %s in %s." % [Personas.display(new_worker), Personas.display(old_worker), t.tournament_name]
	Inbox.post("Shows", "Tournament substitution", note + (" %s %s." % [Personas.display(old_worker), describe_unfit(old_worker)] if describe_unfit(old_worker) != "" else ""),
		"res://ui/screens/tournaments_screen.tscn")
	return ""


## "" if a bye can be given in this bout, or why not: it is pending with both wrestlers known, and exactly one of them can't wrestle (with both
## fit, book it or give a walkover; with neither, substitute one first).
static func check_bye(t: Tournament, bout_index: int) -> String:
	var problem: String = check_walkover(t, bout_index)
	if problem != "":
		return problem
	var sides: Array = t.bracket_matches[bout_index]["sides"]
	var unfit: int = 0
	for side_name in sides:
		if is_unfit(String(side_name)):
			unfit += 1
	if unfit == 0:
		return "Both of them can wrestle - book the bout (or award a walkover by hand)."
	if unfit == 2:
		return "Neither of them can wrestle: substitute one of them first."
	return ""


## A bye (phase 72): the fit wrestler goes through (a bracket) or takes the WIN_POINTS of a forfeit (a league) without a match. The bout is
## decided as a walkover and its booking comes off every upcoming card. Returns "" or why not (check_bye).
static func award_bye(t: Tournament, bout_index: int) -> String:
	var problem: String = check_bye(t, bout_index)
	if problem != "":
		return problem
	var sides: Array = t.bracket_matches[bout_index]["sides"]
	var winner_name: String = String(sides[0]) if is_unfit(String(sides[1])) else String(sides[1])
	var loser_name: String = String(sides[1]) if winner_name == String(sides[0]) else String(sides[0])
	_unbook(t, bout_index, true)
	t.bracket_matches[bout_index]["walkover"] = true
	t.bracket_matches[bout_index]["bye"] = true
	var notes: Array[String] = []
	_decide(t, bout_index, winner_name, false, notes)
	var reason: String = describe_unfit(loser_name)
	Inbox.post("Shows", "Tournament bye", "%s gets a bye in the %s of %s: %s %s. %s" % [
		Personas.display(winner_name), get_bout_label(t, bout_index), t.tournament_name, Personas.display(loser_name), reason if reason != "" else "can't go",
		" ".join(PackedStringArray(notes)).replace("Tournament: ", "")], "res://ui/screens/tournaments_screen.tscn")
	return ""


## Calls a running tournament off. Its bouts still booked on upcoming shows become ordinary matches.
static func abandon(t: Tournament) -> void:
	if t == null or not t.is_active():
		return
	_unbook(t, -1)
	t.status = Tournament.ABANDONED
	t.completed_day = GameState.get_total_days_elapsed()


## The standings of a league (one block, or every block with ""), in table order: points, wins, head-to-head, fewer losses, name.
## Rows: {"name", "played", "wins", "losses", "draws", "points", "block"}.
static func get_table(t: Tournament, block: String = "") -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entrant in t.participants:
		var record: Dictionary = t.league_standings.get(entrant, {})
		if record.is_empty() or (block != "" and String(record.get("block", "")) != block):
			continue
		rows.append({
			"name": entrant, "played": int(record["played"]), "wins": int(record["wins"]), "losses": int(record["losses"]),
			"draws": int(record["draws"]), "points": int(record["points"]), "block": String(record.get("block", "")),
		})
	rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _ranks_above(t, x, y))
	return rows


static func _ranks_above(t: Tournament, x: Dictionary, y: Dictionary) -> bool:
	if int(x["points"]) != int(y["points"]):
		return int(x["points"]) > int(y["points"])
	if int(x["wins"]) != int(y["wins"]):
		return int(x["wins"]) > int(y["wins"])
	var beat: String = _head_to_head(t, String(x["name"]), String(y["name"]))
	if beat != "":
		return beat == String(x["name"])
	if int(x["losses"]) != int(y["losses"]):
		return int(x["losses"]) < int(y["losses"])
	return String(x["name"]) < String(y["name"])


## Who won the league fixture between two wrestlers ("" if they haven't met, or drew).
static func _head_to_head(t: Tournament, a: String, b: String) -> String:
	for bout in t.bracket_matches:
		if String(bout["stage"]) == STAGE_LEAGUE and String(bout["status"]) == DONE and Array(bout["sides"]).has(a) and Array(bout["sides"]).has(b):
			return String(bout["winner"])
	return ""


## Settles a bout: `winner_name` ("" with is_draw) - see record_match_result.
@warning_ignore("integer_division")
static func _decide(t: Tournament, index: int, winner_name: String, is_draw: bool, notes: Array[String]) -> void:
	var bout: Dictionary = t.bracket_matches[index]
	var stage: String = String(bout["stage"])
	if is_draw and stage != STAGE_LEAGUE:
		bout["show_name"] = ""
		bout["show_day"] = -1
		notes.append("Tournament: a draw settles nothing - the %s bout of %s has to be booked again." % [get_bout_label(t, index), t.tournament_name])
		return
	bout["status"] = DONE
	bout["winner"] = winner_name
	bout["draw"] = is_draw
	var context: String = "%s (%s)" % [t.tournament_name, get_bout_label(t, index)]
	if stage == STAGE_LEAGUE:
		_score_fixture(t, bout, winner_name, is_draw)
		if is_draw:
			notes.append("Tournament: a draw - a point each in %s." % context)
		else:
			var record: Dictionary = t.league_standings.get(winner_name, {})
			notes.append("Tournament: %s for %s in %s (%s, %d played)." % [
				UITheme.plural(WIN_POINTS, "point"), Personas.display(winner_name), context,
				UITheme.plural(int(record.get("points", 0)), "point"), int(record.get("played", 0))])
		_after_league_result(t, notes)
	elif _is_deciding_bout(t, bout):
		_complete(t, winner_name, float(bout.get("rating", 0.0)), notes)
	else:
		var slot: int = int(bout["slot"])
		var next_index: int = _find_bracket_index(t, int(bout["round"]) + 1, slot / 2)
		var next: Dictionary = t.bracket_matches[next_index] if next_index >= 0 else {}
		if not next.is_empty():
			next["sides"][slot % 2] = winner_name
			# (Phase 68) ...and straight into the next bout's booking if it was made before its line-up was known - later on this very card.
			_fill_bookings(t, next_index)
			var opponent: String = String(next["sides"][1 - slot % 2])
			notes.append("Tournament: %s goes through to the %s of %s%s." % [
				Personas.display(winner_name), get_round_name(t, int(bout["round"]) + 1), t.tournament_name,
				(" to face %s" % Personas.display(opponent)) if opponent != "" else ""])
	_refresh_round(t)


static func _score_fixture(t: Tournament, bout: Dictionary, winner_name: String, is_draw: bool) -> void:
	for side_name in bout["sides"]:
		var record: Dictionary = t.league_standings.get(String(side_name), {})
		if record.is_empty():
			continue
		record["played"] = int(record["played"]) + 1
		if is_draw:
			record["draws"] = int(record["draws"]) + 1
			record["points"] = int(record["points"]) + DRAW_POINTS
		elif String(side_name) == winner_name:
			record["wins"] = int(record["wins"]) + 1
			record["points"] = int(record["points"]) + WIN_POINTS
		else:
			record["losses"] = int(record["losses"]) + 1
			record["points"] = int(record["points"]) + LOSS_POINTS


## After a league fixture: once every fixture is done, sets up the final (block winners, or a tiebreak between leaders level on points)
## or crowns the leader.
static func _after_league_result(t: Tournament, notes: Array[String]) -> void:
	for bout in t.bracket_matches:
		if String(bout["stage"]) == STAGE_FINAL:
			return
		if String(bout["stage"]) == STAGE_LEAGUE and String(bout["status"]) == PENDING:
			return
	var final_round: int = get_round_count(t)
	if t.block_count > 1:
		var leaders: Array[String] = []
		for b in range(t.block_count):
			var block_table: Array[Dictionary] = get_table(t, BLOCK_NAMES[b])
			if not block_table.is_empty():
				leaders.append(String(block_table[0]["name"]))
		if leaders.size() >= 2:
			_add_final(t, leaders[0], leaders[1], "Final", final_round)
			notes.append("Tournament: %s and %s win their blocks and meet in the final of %s." % [Personas.display(leaders[0]), Personas.display(leaders[1]), t.tournament_name])
			return
		if leaders.size() == 1:
			_complete(t, leaders[0], 0.0, notes)
		return
	var table: Array[Dictionary] = get_table(t)
	if table.is_empty():
		return
	if table.size() >= 2 and int(table[0]["points"]) == int(table[1]["points"]):
		_add_final(t, String(table[0]["name"]), String(table[1]["name"]), "Tiebreak Final", final_round)
		notes.append("Tournament: %s and %s finish level on %s at the top of %s - a tiebreak final decides it." % [
			Personas.display(String(table[0]["name"])), Personas.display(String(table[1]["name"])), UITheme.plural(int(table[0]["points"]), "point"), t.tournament_name])
		return
	_complete(t, String(table[0]["name"]), 0.0, notes)


static func _add_final(t: Tournament, a: String, b: String, label: String, round_index: int) -> void:
	var bout: Dictionary = _new_bout(round_index, 0, STAGE_FINAL, "", [a, b])
	bout["label"] = label
	t.bracket_matches.append(bout)


## The index in bracket_matches of the bracket bout at this round and slot (-1 if there is none).
static func _find_bracket_index(t: Tournament, round_index: int, slot: int) -> int:
	for i in range(t.bracket_matches.size()):
		var bout: Dictionary = t.bracket_matches[i]
		if String(bout["stage"]) == STAGE_BRACKET and int(bout["round"]) == round_index and int(bout["slot"]) == slot:
			return i
	return -1


## The earliest round / matchday that still has a bout to decide.
static func _refresh_round(t: Tournament) -> void:
	if not t.is_active():
		return
	var lowest: int = -1
	for bout in t.bracket_matches:
		if String(bout["status"]) == PENDING and (lowest < 0 or int(bout["round"]) < lowest):
			lowest = int(bout["round"])
	if lowest >= 0:
		t.current_round = lowest


## The tournament is won: the winner is crowned (a little popularity and morale), gets the prize, and the Inbox announces it.
static func _complete(t: Tournament, winner_name: String, rating: float, notes: Array[String]) -> void:
	t.status = Tournament.COMPLETED
	t.winner = winner_name
	t.completed_day = GameState.get_total_days_elapsed()
	var shown: String = Personas.display(winner_name)
	var prize: String = ""
	var w: Wrestler = GameState.find_wrestler_anywhere(winner_name)
	if w != null:
		w.popularity = clampi(w.popularity + WINNER_POPULARITY, 0, 100)
		w.morale = clampi(w.morale + WINNER_MORALE, 0, 100)
		prize = _grant_reward(t, w, rating)
	notes.append("Tournament: %s wins %s!%s" % [shown, t.tournament_name, (" " + prize) if prize != "" else ""])
	Inbox.post("Shows", "%s wins %s" % [shown, t.tournament_name],
		"%s has won %s, the %s tournament that began on %s.%s" % [
			shown, t.tournament_name, t.format.to_lower(), GameState.get_date_from_total_days(t.created_day), (" " + prize) if prize != "" else ""],
		"wrestler:%s" % winner_name)


## Hands over the prize (see Tournament.title_reward). Returns the sentence saying what they won ("" for no prize).
static func _grant_reward(t: Tournament, w: Wrestler, rating: float) -> String:
	if t.title_reward == REWARD_NONE:
		return ""
	if t.title_reward == REWARD_BRIEFCASE:
		if _give_briefcase(w, MatchTypes.BRIEFCASE_ANY):
			return "They earn a title-shot briefcase, good for any singles championship within a year."
		return "They already hold a briefcase, so the title shot they earned goes unclaimed."
	var title: Title = _find_title(t.title_reward)
	if title == null or not title.is_active or not Divisions.can_hold(w, title):
		return ""
	if title.is_vacant:
		var names: Array[String] = [w.wrestler_name]
		title.award_to(names, rating)
		return "They are crowned the new %s champion." % title.title_name
	if title.holder_names.has(w.wrestler_name):
		return "They already hold the %s." % title.title_name
	if _give_briefcase(w, title.title_name):
		return "They earn a shot at the %s, to be cashed in within a year." % title.title_name
	return "They already hold a briefcase, so the shot at the %s goes unclaimed." % title.title_name


static func _give_briefcase(w: Wrestler, target: String) -> bool:
	if w.has_briefcase():
		return false
	var today: int = GameState.get_total_days_elapsed()
	w.briefcase_title = target
	w.briefcase_won_day = today
	w.briefcase_deadline_day = today + MatchTypes.BRIEFCASE_DAYS
	return true


## Turns a bout's bookings on upcoming shows (every bout's with index -1) back into ordinary matches. (Phase 68) A booking whose line-up
## was still to be decided can't be an ordinary match - it comes off the card (and any angle after it with it). (Phase 72) So does every
## booking of it with `remove` (a bye: the match isn't happening).
static func _unbook(t: Tournament, index: int, remove: bool = false) -> void:
	for show in GameState.events:
		if show.is_completed or show.is_cancelled:
			continue
		for i in range(show.matches.size() - 1, -1, -1):
			var match_data: Dictionary = show.matches[i]
			if String(match_data.get("result", "")) != "" or MatchTypes.get_tournament_id(match_data) != t.tournament_id:
				continue
			if index >= 0 and MatchTypes.get_tournament_match_index(match_data) != index:
				continue
			if remove or is_unresolved(match_data):
				show.matches.remove_at(i)
				Angles.on_match_removed(show, i)
			else:
				MatchTypes.clear_tournament_keys(match_data)
				match_data.erase("tournament_resolved")


static func _find_title(title_name: String) -> Title:
	for title in GameState.titles:
		if title.title_name == title_name:
			return title
	return null
