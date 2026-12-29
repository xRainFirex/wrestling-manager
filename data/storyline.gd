extends Resource
class_name Storyline

## One running storyline (angle): a Feud, Title Chase, Betrayal or Push. The
## rules live in simulation/storylines.gd (Storylines); this is just the data,
## held on GameState.storylines and saved with the game. Only @export fields
## are saved.

@export var storyline_name: String = ""
## One of Storylines.KINDS.
@export var kind: String = "Feud"
## Wrestler names. participants[0] is the "lead": the betrayer (Betrayal), the
## challenger (Title Chase) or the wrestler being pushed (Push). Feud, Betrayal
## and Title Chase have two participants (for Title Chase the second is the
## champion at the time it started); Push has one.
@export var participants: Array[String] = []
## Title Chase only: the belt being chased.
@export var title_name: String = ""
## Cross-Promotional Invasion only (phase 56): the rival promotion being targeted (a Rival.rival_name). Storylines.start takes it in the
## `title_name` argument for this kind, so every caller keeps one signature.
@export var rival_name: String = ""
## Tag / Faction War only (phase 62): the two groups at war (faction names) and where the participants split between them - participants
## [0, split) are the first group's members, [split, end) the second's. (Phase 67) Every GROUP storyline (Storylines.GROUP_KINDS) uses
## them: an Invasion's [invading group, defending group or Storylines.LOCKER_ROOM]; a Mutiny's [the stable] alone, with the challenger at
## participants[0] and the leader always at participants[split].
@export var groups: Array[String] = []
@export var split: int = 0

## Index into Storylines.KINDS[kind]["stages"].
@export var stage: int = 0
## Beats (segments / matches that count) completed in the current stage.
@export var beats_in_stage: int = 0
## How much the fans care right now, 0-100. Shown to the player as a tier.
@export_range(0, 100) var heat: int = 25

## "Active", "Completed" or "Cancelled".
@export var status: String = "Active"
## "Classic", "Success", "Mixed" or "Flop" once completed; "" otherwise.
@export var grade: String = ""
## A one-line summary of how it ended (completed / cancelled storylines).
@export var outcome: String = ""

@export var start_total_days: int = 0
@export var last_beat_day: int = 0     # last day a segment or match fed it
@export var end_total_days: int = 0
@export var total_segments: int = 0
@export var total_matches: int = 0
## Betrayal only: true once the turn has happened.
@export var turned: bool = false
## Set when "fans are losing interest" has been logged, so it isn't repeated.
@export var went_cold_noted: bool = false

## Storyline news, oldest first: {"date": String, "text": String, "good": bool}.
@export var log: Array[Dictionary] = []


func is_active() -> bool:
	return status == "Active"


## The participant names as "A vs B" (or just the one name for a Push; the two groups' names for a Faction War or an Invasion; "A vs B vs C"
## for a triangle; "Challenger vs Leader (Stable)" for a Mutiny - phase 67).
func get_participants_text() -> String:
	if groups.size() == 2:
		return " vs ".join(groups)
	if groups.size() == 1 and participants.size() > split and split > 0:
		return "%s vs %s (%s)" % [participants[0], participants[split], groups[0]]
	if participants.size() == 1:
		return participants[0]
	return " vs ".join(participants)
