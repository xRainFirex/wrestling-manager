extends RefCounted
class_name Tryouts

## TRYOUT MATCHES - pure logic, no UI. A free agent can work ONE dark match on a TV Show or PPV's
## pre-show to be seen before you sign anything: a classic "try before you buy". Booking one
## (book) just adds a normal dark singles match to the show, tagged "tryout": true - nothing else
## changes until the show is actually run.
##
## The match pipeline (MatchEngine, _prepare_match, ...) only ever looks a wrestler up on
## GameState.roster, so a free agent can't work a match as a free agent. Running the show
## (event_detail_screen._run_show) lends them a roster spot for just that night (apply_for_show /
## restore - the same swap-in/swap-out shape as Personas.apply_for_show) so the whole pipeline can
## find them, then puts them straight back in the free-agent pool - a little better scouted for
## having been seen work (see restore). They are never signed, never paid a signing fee, and never
## count against the roster cap: their usual show wage (already on the free agent, see
## FreeAgency._refill) IS the one-night fee, paid exactly like any other participant's.

## Seeing them work narrows how far a scouting report on their potential can be off (shrinks
## Wrestler.scouting_error towards 0) - the same idea as a better Scout's reports being clearer.
const SCOUTING_CLARITY: float = 0.4
## PRESTIGE: an established name (Contracts.get_influence) is insulted by a tryout unless they are desperate (low morale) or think
## the world of you; a star, an icon or a former champion always is.
const ESTABLISHED_INFLUENCE: int = 50
const STAR_INFLUENCE: int = 65
const DESPERATE_MORALE: int = 35
const DEVOTED_OPINION: int = 75


## "" if this free agent would accept a tryout at all, or why they are insulted by the offer (see PRESTIGE above).
static func get_prestige_refusal(w: Wrestler) -> String:
	var influence: int = Contracts.get_influence(w)
	var insulted: bool = influence >= STAR_INFLUENCE or w.title_reigns.size() > 0
	if not insulted and influence >= ESTABLISHED_INFLUENCE:
		insulted = w.morale >= DESPERATE_MORALE and w.opinion_of_you < DEVOTED_OPINION
	if insulted:
		return "%s considers themselves an established name and is insulted by the offer of a dark match tryout. Offer a proper contract instead." % w.wrestler_name
	return ""


## "" if a tryout between free agent `w` and roster wrestler `opponent`, on `show`'s pre-show,
## could be booked now - or why not.
static func check_can_book(w: Wrestler, opponent: Wrestler, show: Show) -> String:
	if not GameState.free_agents.has(w):
		return "%s isn't a free agent." % w.wrestler_name
	var prestige: String = get_prestige_refusal(w)
	if prestige != "":
		return prestige
	if not GameState.roster.has(opponent):
		return "%s isn't on your roster." % opponent.wrestler_name
	if show == null or show.is_completed:
		return "That show has already run."
	if not CardFlow.allows_dark(show):
		return "%s can't take a dark match." % show.show_name
	for other_show in GameState.events:
		if other_show.is_completed:
			continue
		for match_data in other_show.matches:
			if bool(match_data.get("tryout", false)) and String(match_data.get("result", "")) == "" and MatchTypes.get_participants(match_data).has(w.wrestler_name):
				return "%s already has a tryout booked." % w.wrestler_name
	return ""


## Books it: a singles dark match on the pre-show, with no title match, no signing fee - just
## their usual wage when the show runs. `tryout_wins`: who the booker wants to win (a worked
## performance - see MatchTypes.make_singles). Returns {"ok": bool, "text": String}.
static func book(w: Wrestler, opponent: Wrestler, show: Show, tryout_wins: bool = false) -> Dictionary:
	var error: String = check_can_book(w, opponent, show)
	if error != "":
		return {"ok": false, "text": error}
	var winner_name: String = w.wrestler_name if tryout_wins else opponent.wrestler_name
	var match_data: Dictionary = MatchTypes.make_singles(w.wrestler_name, opponent.wrestler_name, winner_name)
	match_data["dark"] = true
	match_data["tryout"] = true
	CardFlow.place_at_end(show, match_data)
	show.matches.append(match_data)
	return {"ok": true, "text": "%s is booked for a tryout against %s on the %s pre-show." % [w.wrestler_name, opponent.wrestler_name, show.show_name]}


## Every free agent with an open (unrun) tryout match on this show.
static func get_names(show: Show) -> Array[String]:
	var names: Array[String] = []
	for match_data in show.matches:
		if bool(match_data.get("tryout", false)) and String(match_data.get("result", "")) == "":
			for wrestler_name in MatchTypes.get_participants(match_data):
				if GameState.get_wrestler_by_name(wrestler_name) == null and not names.has(wrestler_name):
					names.append(wrestler_name)
	return names


## Lends every free agent with an open tryout on this show a roster spot, so the match pipeline
## (which only knows GameState.roster) can find them. Returns who was lent one, for restore().
## Someone already signed elsewhere by now (a rival, or you) is simply skipped - the usual
## "no longer available" handling in _prepare_match takes it from there.
static func apply_for_show(show: Show) -> Array[Wrestler]:
	var lent: Array[Wrestler] = []
	for wrestler_name in get_names(show):
		for w in GameState.free_agents:
			if w.wrestler_name == wrestler_name:
				GameState.free_agents.erase(w)
				GameState.roster.append(w)
				lent.append(w)
				break
	return lent


## Puts everyone lent a spot (apply_for_show) back in the free-agent pool - whether or not their
## match actually ran - a little better scouted for having been seen work.
static func restore(lent: Array[Wrestler]) -> void:
	for w in lent:
		GameState.roster.erase(w)
		if not GameState.free_agents.has(w):
			GameState.free_agents.append(w)
		w.scouting_error = int(round(w.scouting_error * (1.0 - SCOUTING_CLARITY)))
