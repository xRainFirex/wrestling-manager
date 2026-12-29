extends Resource
class_name TitleReign

## One completed championship reign. Title.archive_current_reign() creates
## these and stores the same object in both Title.history and each holder's
## Wrestler.title_reigns.

@export var title_name: String = ""
@export var days_held: int = 0
@export var defences: int = 0
@export var start_date: String = ""
@export var end_date: String = ""
## The star rating of the match that won this reign (0 = unknown - a vacant title just awarded,
## not won in the ring). See Title.reign_start_rating / award_to, and Lineage for the timeline
## visualiser that shows it.
@export var won_rating: float = 0.0


## e.g. "WWE Heavyweight (33 days - 1 defence - Aug 2011 - Sept 2011)"
func get_display() -> String:
	var defence_word: String = "defence" if defences == 1 else "defences"
	return "%s (%d days - %d %s - %s - %s)" % [
		title_name, days_held, defences, defence_word, start_date, end_date
	]
