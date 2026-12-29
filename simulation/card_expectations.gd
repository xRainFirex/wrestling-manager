extends RefCounted
class_name CardExpectations

## CARD EXPECTATIONS - how well a card fits the promotion's house style (Promotion.style, a key of PromotionPresets.STYLES). Pure logic, no UI. Fans of a Sports
## Entertainment promotion want a night that is 30-40% promos and segments; a Hardcore crowd wants a third or more of the matches under a specialty stipulation
## (a cage, a street fight...); a Technical crowd wants the opposite, mat wrestling with hardly any gimmick matches. Two measures, each with a RANGE per style:
##  - segment_share: promos, interviews, confrontations and ambushes (not post-match angles, and not the pre-show) as a fraction of everything on the main card.
##  - spectacle_share: matches under a stipulation that isn't Standard, as a fraction of the matches on the main card.
## BALANCED has no real expectation (its range is the whole 0-1) and never disconnects. `evaluate(show)` is what the event page shows before the show runs;
## `apply_show_penalty(show)` is called once, when it is run - a real miss costs a little fan confidence (see Boardroom), never more than MAX_PENALTY.

## [min, max] for each style, as a fraction (0-1) of the card.
const RANGES: Dictionary = {
	"Balanced": {"segment": [0.0, 1.0], "spectacle": [0.0, 1.0]},
	"Sports Entertainment": {"segment": [0.30, 0.40], "spectacle": [0.05, 0.40]},
	"Technical": {"segment": [0.05, 0.20], "spectacle": [0.0, 0.15]},
	"High-Flying": {"segment": [0.10, 0.25], "spectacle": [0.10, 0.35]},
	"Hardcore": {"segment": [0.05, 0.20], "spectacle": [0.25, 0.60]},
	"Power": {"segment": [0.10, 0.25], "spectacle": [0.10, 0.30]},
}
## What each style's crowd is actually looking for, in words (for the indicator).
const BLURBS: Dictionary = {
	"Balanced": "No particular expectation: whatever you put on, your fans will take it as it comes.",
	"Sports Entertainment": "Big characters and big promos: about a third of the night should be talking, not wrestling.",
	"Technical": "Mat wrestling and submissions: keep the gimmick matches rare and let the wrestling do the talking.",
	"High-Flying": "Fast and acrobatic, with the odd spectacle (a ladder, a cage) to raise the stakes.",
	"Hardcore": "Violent and loud: a card of nothing but Standard matches feels tame to this crowd.",
	"Power": "Big men and slugfests: a little spectacle goes a long way, but it's mostly about the fight.",
}
## A miss under this many points (of a 0-1 share) doesn't register at all - normal variation, not a real mismatch.
const MISS_FLOOR: float = 0.15
## Confidence points lost at the worst miss (both measures maxed out).
const MAX_PENALTY: int = 3


static func get_style() -> String:
	var promotion: Promotion = GameState.promotion
	return String(promotion.style) if promotion != null and RANGES.has(promotion.style) else "Balanced"


static func get_range(style: String) -> Dictionary:
	return RANGES.get(style, RANGES["Balanced"])


## The card as booked right now (dark matches and empty slots don't count): {"segment_share", "match_count", "segment_count", "spectacle_share", "spectacle_count"}.
static func measure(show: Show) -> Dictionary:
	var segment_count: int = 0
	var match_count: int = 0
	var spectacle_count: int = 0
	for item in CardFlow.get_running_order(show):
		if item["dark"]:
			continue
		if item["kind"] == "segment":
			segment_count += 1
		elif item["kind"] == "match":
			match_count += 1
			if String(item["entry"]["stipulation"]) != "Standard":
				spectacle_count += 1
	var total: int = segment_count + match_count
	return {
		"segment_count": segment_count, "match_count": match_count, "spectacle_count": spectacle_count,
		"segment_share": float(segment_count) / total if total > 0 else 0.0,
		"spectacle_share": float(spectacle_count) / match_count if match_count > 0 else 0.0,
	}


## How far outside its range a share is (0 = inside it), as a fraction of the range's own width so a narrow range isn't impossibly easy to miss.
static func _miss(share: float, span: Array) -> float:
	var low: float = float(span[0])
	var high: float = float(span[1])
	if share < low:
		return low - share
	if share > high:
		return share - high
	return 0.0


## How this card reads against the promotion's house style, for the event page: {"style", "blurb", "segment_share", "segment_range", "spectacle_share",
## "spectacle_range", "segment_miss", "spectacle_miss", "fits" (bool), "note"}.
static func evaluate(show: Show) -> Dictionary:
	var style: String = get_style()
	var range_info: Dictionary = get_range(style)
	var measured: Dictionary = measure(show)
	var segment_miss: float = _miss(float(measured["segment_share"]), range_info["segment"])
	var spectacle_miss: float = _miss(float(measured["spectacle_share"]), range_info["spectacle"])
	var fits: bool = segment_miss <= MISS_FLOOR and spectacle_miss <= MISS_FLOOR
	var note: String = "This card fits the %s style." % style if fits or style == "Balanced" else _describe_miss(style, measured, range_info, segment_miss, spectacle_miss)
	return {
		"style": style, "blurb": String(BLURBS.get(style, BLURBS["Balanced"])), "fits": fits or style == "Balanced", "note": note,
		"segment_share": measured["segment_share"], "segment_range": range_info["segment"], "segment_miss": segment_miss,
		"spectacle_share": measured["spectacle_share"], "spectacle_range": range_info["spectacle"], "spectacle_miss": spectacle_miss,
	}


static func _describe_miss(style: String, measured: Dictionary, range_info: Dictionary, segment_miss: float, spectacle_miss: float) -> String:
	var parts: Array[String] = []
	if segment_miss > MISS_FLOOR:
		var low: float = float(range_info["segment"][0])
		parts.append("too little talking" if float(measured["segment_share"]) < low else "too much talking, not enough wrestling")
	if spectacle_miss > MISS_FLOOR:
		var low: float = float(range_info["spectacle"][0])
		parts.append("not enough spectacle" if float(measured["spectacle_share"]) < low else "too many gimmick matches")
	return "This doesn't feel like a %s card: %s." % [style, " and ".join(parts)]


## The show has just been run: a real miss from the house style costs a little fan confidence. Returns "" or a note for the show report.
static func apply_show_penalty(show: Show) -> String:
	var reading: Dictionary = evaluate(show)
	if bool(reading["fits"]):
		return ""
	var worst_miss: float = maxf(float(reading["segment_miss"]), float(reading["spectacle_miss"]))
	var points: int = clampi(int(round(worst_miss * MAX_PENALTY / (1.0 - MISS_FLOOR))), 1, MAX_PENALTY)
	Boardroom.record_hit("fans", points, "%s didn't feel like a %s card." % [show.show_name, String(reading["style"])])
	return "Card identity: %s Fans who follow a %s promotion noticed." % [String(reading["note"]), String(reading["style"])]
