extends Resource
class_name StaffState

## The saved staff side of the game: who is employed, who is on the job
## market, and a short feed of staff news. Held on GameState.staff_state;
## created by Staff.create_state() and changed only by the Staff logic class
## (simulation/staff.gd).

## Everyone currently employed.
@export var staff: Array[StaffMember] = []

## Candidates available to hire. Refreshed every month.
@export var market: Array[StaffMember] = []

## Staff news, oldest first (last 15):
## {"date": "14 March 2026", "text": String, "good": bool}
@export var log: Array[Dictionary] = []

## (Phase 117) Jobs handed to staff (see Delegation): {"areas": {area id: true}, "notes": [{"day", "area", "text"}] (newest last, the
## last Delegation.NOTES_KEPT), "month": [area id -> count of this month's decisions, for the digest]}. A defaulted export.
@export var delegation: Dictionary = {}
