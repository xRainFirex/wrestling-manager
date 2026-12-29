extends Resource
class_name Tournament

## A tournament (phase 55): a knockout bracket ("Single Elimination") or a points league ("Round Robin", in one or two blocks). Plain data -
## the rules live in simulation/tournaments.gd (Tournaments), which is the only code that should change these fields. Every field is
## @export, so a Tournament in GameState.tournaments is saved with the game.
##
## Every bout - a bracket match, a league fixture or a league's final - is one Dictionary in `bracket_matches`, and a booked match that is
## a bout carries its tournament_id and its index here (see MatchTypes.get_tournament_id / get_tournament_match_index):
##   {
##     "round": 0,               # bracket round (0 = the first), or league matchday (0-based); a league's final comes after the last matchday
##     "slot": 0,                # place within the round (bracket: the winner of slot s goes to slot s / 2 of the next round, side s % 2)
##     "stage": "bracket",       # "bracket", "league" (a block fixture) or "final" (a league's final - block winners, or a tiebreak)
##     "block": "",              # league fixtures only: "A" or "B"
##     "label": "",              # league finals only: "Final" or "Tiebreak Final"
##     "sides": ["A", "B"],      # the two wrestlers (real names; "" = not decided yet - a later bracket round)
##     "status": "pending",      # "pending" or "done" (whether it is booked on a show is never stored - see Tournaments.find_booking)
##     "winner": "",             # real name ("" for a draw, or not decided yet)
##     "draw": false,            # a league fixture that ended in a time-limit draw (a point each)
##     "walkover": false,        # decided without a match (Tournaments.record_walkover)
##     "show_name": "", "show_day": -1,   # the show it was decided on (-1 = not yet / a walkover)
##     "rating": 0.0,            # the match's overall star rating
##   }

const SINGLE_ELIMINATION: String = "Single Elimination"
const ROUND_ROBIN: String = "Round Robin"
const FORMATS: Array[String] = [SINGLE_ELIMINATION, ROUND_ROBIN]

const ACTIVE: String = "Active"
const COMPLETED: String = "Completed"
const ABANDONED: String = "Abandoned"

## Unique for the whole game; what a booked match's "tournament_id" points at.
@export var tournament_id: String = ""
@export var tournament_name: String = ""
@export var format: String = SINGLE_ELIMINATION
## How many entrants: 4, 8 or 16 in a bracket; 4-10 a block in a league (see Tournaments.BLOCK_MIN / BLOCK_MAX).
@export var size: int = 8
## Real names, in seed order (the first is the top seed).
@export var participants: Array[String] = []
@export var status: String = ACTIVE
## The earliest round (bracket) or matchday (league) with a bout still to be decided.
@export var current_round: int = 0
## The prize: "" (none), "Briefcase" (a title shot at any singles title), or a singles title's name (a vacant title is awarded to the
## winner; a held one gives them a title shot at it). See Tournaments.describe_reward.
@export var title_reward: String = ""
@export var created_day: int = -1
@export var completed_day: int = -1
## Round Robin only: 1 or 2 blocks (with two, the block winners meet in a final).
@export var block_count: int = 1
## Who won it (real name), once Completed.
@export var winner: String = ""

## The bouts (shape above), in the order they were created: a bracket's rounds first to last, a league's fixtures matchday by matchday
## (block A before block B), then any final. Indexes never change - a booked match refers to its bout by index.
@export var bracket_matches: Array[Dictionary] = []
## Round Robin only: worker name -> {"played", "wins", "losses", "draws", "points", "block"} (a win is 2 points, a draw 1, a loss 0).
@export var league_standings: Dictionary = {}


func is_active() -> bool:
	return status == ACTIVE


func is_league() -> bool:
	return format == ROUND_ROBIN
