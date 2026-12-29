extends Resource
class_name BoardroomState

## The saved numbers behind the Boardroom screen: how each stakeholder feels
## about the promotion, plus the little bit of history the board judges you
## on. Held on GameState.boardroom; created by Boardroom.create_state() and
## changed only by the Boardroom logic class (simulation/boardroom.gd).
##
## Every stakeholder (see Boardroom.STAKEHOLDERS) has two 0-100 values:
## - reputation: long-term trust. Moves slowly.
## - confidence: current mood. Moves fast, and drifts back towards reputation.
## The raw numbers are NEVER shown to the player - screens go through
## GameState.get_reputation_tier() / get_confidence_tier().

## stakeholder id ("board", "fans", "tv", ...) -> 0-100
@export var reputation: Dictionary = {}
@export var confidence: Dictionary = {}

## stakeholder id -> Array of weekly confidence snapshots, oldest first.
## Used to work out whether someone's confidence is rising or falling.
@export var history: Dictionary = {}

## What has moved things lately, oldest first:
## {"date": "14 March 2026", "stakeholder": "fans", "text": String, "good": bool}
@export var log: Array[Dictionary] = []

## Average overall star rating of each recent show (oldest first, last 10).
@export var show_ratings: Array[float] = []
## Absolute day numbers (GameState.get_total_days_elapsed) of recently run and
## cancelled shows.
@export var completed_show_days: Array[int] = []
@export var cancelled_show_days: Array[int] = []
## Day the most recent show was run - the start of the game counts as day 0,
## which gives a new booker a grace period before "no shows" starts to hurt.
@export var last_show_day: int = 0
## Phase 62 - stakeholder CRISES (see Boardroom's crises), open and settled, oldest first (the last CRISES_KEPT):
## {"kind" ("tv" / "sponsors" / "roster"), "started_day", "deadline_day", "demand" (what averts it, in words), "status" ("open" /
## "averted" / "failed"), "deal_id" (tv only), "outcome"}. A defaulted @export, so an older save simply has none.
@export var crises: Array[Dictionary] = []
## FAN SEGMENTS (see simulation/fan_segments.gd): {"segments": {id: {"mood": int 0-100, "share": float, "last_change": int}}, "log":
## [{"date", "segment", "text", "good"}]}. Empty until FanSegments.ensure fills it in (a new game, or an older save the first time it is
## read) - a defaulted export, so no save-version change.
@export var fan_segments: Dictionary = {}
## Phase 75 - BOARD REQUESTS: {"history": [{"day", "date", "id", "label", "accepted": bool, "reason"}] (newest last), "last_facility_day": int,
## "rejected": {request id: day turned down}}; and ROSTER QUOTAS: {"warned": {breach key: day first warned}, "last_memo_month": int}.
## Both filled in lazily - defaulted exports, no save-version change.
@export var board_requests: Dictionary = {}
@export var quota_state: Dictionary = {}
