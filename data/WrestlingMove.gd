extends Resource
class_name WrestlingMove

## A single move: a name plus a type. Used for finisher and signature moves.

const MOVE_TYPES: Array[String] = [
	"Impact", "Ground", "Submission", "Corner", "Top Rope", "Top Rope Standing"
]

@export var move_name: String = ""
@export var move_type: String = "Impact"


## (Phase 83) A move with this name and type (an unknown type falls back to Impact) - what NamePool builds from moves.json.
static func make(name_text: String, type_text: String) -> WrestlingMove:
	var move := WrestlingMove.new()
	move.move_name = name_text
	move.move_type = type_text if MOVE_TYPES.has(type_text) else "Impact"
	return move


## e.g. "Stone Cold Stunner (Impact)", or "None" if no name is set.
func get_display() -> String:
	if move_name == "":
		return "None"
	return "%s (%s)" % [move_name, move_type]
