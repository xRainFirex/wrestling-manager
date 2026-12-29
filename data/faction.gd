extends Resource
class_name Faction

## A group of wrestlers who work together: a Tag Team (2), a Trio (3) or a
## Stable (3 to 8). The rules live in simulation/factions.gd (Factions); this is
## just the data, held on GameState.factions and saved with the game. Only
## @export fields are saved.
##
## Wrestlers point back at their group by name: Wrestler.tag_team_name for a
## Tag Team or Trio (a wrestler is in at most one of those) and
## Wrestler.stable_name for a Stable (at most one of those too).

@export var faction_name: String = ""
## One of Factions.KINDS: "Tag Team", "Trio" or "Stable".
@export var kind: String = "Tag Team"
## Wrestler names.
@export var members: Array[String] = []
## The name of the member who leads the group ("" = none).
@export var leader: String = ""
## (Phase 93) Who manages the group ("" = nobody): one of your staff Managers - who then speaks for every member (Staff.get_manager_for,
## their draw at GROUP_MANAGER_SHARE each) and manages nobody else - or a wrestler from outside the group (on screen only, no effect).
@export var manager: String = ""

## How well they work together, 0-100. Grows with matches teaming up, fades when
## they are kept apart, and makes the group better in the ring (see
## Factions.get_side_bonus). Shown to the player as a word, not a number.
@export_range(0, 100) var chemistry: int = 30

## (Phase 110) The group's own standing with the fans, 0-100 - separate from its members' popularity: it climbs with wins together and
## while it holds a title, slips with losses, and drifts back towards STANDING_REST when they are kept apart. A bigger draw when they all
## appear (Factions.get_draw_bonus). And its double-team finishing move ("" = not named yet - Factions.get_finisher names one), which lifts
## a well-gelled group's matches (Factions.get_side_bonus). Defaulted exports.
@export_range(0, 100) var standing: int = 30
@export var finisher: String = ""

@export var matches: int = 0
@export var wins: int = 0
@export var losses: int = 0
@export var draws: int = 0
@export var created_total_days: int = 0
@export var last_together_day: int = 0     # last day they worked a match on the same side

## Group news, oldest first: {"date": String, "text": String, "good": bool}.
@export var log: Array[Dictionary] = []


func get_members_text() -> String:
	return MatchTypes.join_names(members)
