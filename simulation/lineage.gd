extends RefCounted
class_name Lineage

## THE CHAMPIONSHIP LINEAGE for one title - pure logic, no UI. A TitleReign doesn't store who
## held it (the same object is shared between Title.history and each holder's own
## Wrestler.title_reigns - see TitleReign.gd), so get_holders looks it up the same way
## titles_screen.gd's history tab already does. get_timeline turns a title's past reigns AND its
## current one (if any) into one ordered list, ready for the timeline visualiser
## (ui/lineage_timeline.gd) and title_detail_screen.gd's history card.

## Who held a completed reign: the wrestlers whose own reign list contains this very TitleReign
## object. "Unknown" if nobody in the world has it any more (they were deleted, not just retired).
static func get_holders(reign: TitleReign) -> String:
	var names: Array[String] = []
	for group in [GameState.roster, GameState.free_agents, GameState.other_wrestlers, GameState.alumni, GameState.trainees]:
		for w in group:
			if w.title_reigns.has(reign):
				names.append(Personas.display_of(w))
	return ", ".join(names) if not names.is_empty() else "Unknown"


## Every reign this title has had, oldest first, with the current one (if it isn't vacant) last:
## {"champion", "days_held", "defences", "start_date", "end_date", "won_rating", "current": bool}.
static func get_timeline(title: Title) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for reign in title.history:
		entries.append({
			"champion": get_holders(reign), "days_held": reign.days_held, "defences": reign.defences,
			"start_date": reign.start_date, "end_date": reign.end_date, "won_rating": reign.won_rating, "current": false,
		})
	if not title.is_vacant and not title.holder_names.is_empty():
		entries.append({
			"champion": title.get_holder_display(), "days_held": title.get_days_held(), "defences": title.defences,
			"start_date": title.reign_start_display, "end_date": "Present", "won_rating": title.reign_start_rating, "current": true,
		})
	return entries
