extends RefCounted
class_name ShowReport

## THE SHOW REPORT - the story of a night, written when a show has been run. Pure logic, no UI. The event page gathers what happened while it runs the card
## (new_run, add_match, add_angle) and asks build() for the finished report, which is kept on Show.report and shown in the Show Report card:
##   "pacing"      - notes on how the crowd's energy held up (see Pacing)
##   "curve"       - the crowd's reaction across the night: [{"label", "crowd" (stars), "kind" ("match" / "angle"), "main" (bool), "directive"}]
##   "crowd"       - {"opening", "peak", "peak_label", "low", "low_label", "closing", "average", "word"} (stars, and Electric / Hot / Warm / Flat)
##   "mvp"         - {"name", "score", "why"} (or {} if nobody worked)
##   "standouts"   - up to three more good performers: [{"name", "score", "why"}]
##   "lowlight"    - the night's worst match, if it was bad: {"desc", "overall"} (or {})
##   "narrative"   - a few sentences on how the night went
## Performances come from MatchEngine.book ("performances": name -> score), plus what each wrestler did in the angles.

const ELECTRIC: float = 4.0
const HOT: float = 3.25
const WARM: float = 2.5
const STANDOUT_MIN_SCORE: float = 20.0
const LOWLIGHT_BELOW: float = 2.25
const ANGLE_SCORE_PER_STAR: float = 5.0


static func new_run() -> Dictionary:
	return {"performances": {}, "best": {}, "matches": [] as Array[Dictionary], "audibles": [] as Array[Dictionary], "angles": [] as Array[Dictionary], "pacing": Pacing.new_state()}


## Records a match that has been run (`index`: its place on the card; `is_main`: it was the main event).
static func add_match(run: Dictionary, index: int, match_data: Dictionary, result: Dictionary, is_main: bool) -> void:
	var desc: String = MatchTypes.describe_match(match_data)
	var overall: float = float(result["overall"])
	for wrestler_name in result.get("performances", {}):
		_credit(run, String(wrestler_name), float(result["performances"][wrestler_name]), "%s (%s)" % [desc, MatchEngine.format_star_rating(overall)])
	var is_draw: bool = MatchTypes.is_draw(match_data)
	(run["matches"] as Array[Dictionary]).append({
		"index": index, "desc": desc, "overall": overall, "crowd": float(result["crowd_reaction"]), "quality": float(result["quality"]),
		"main": is_main, "directive": String(result.get("directive", "Standard")), "finish": String(result.get("finish", "Clean Pinfall")),
		"winner": "Draw" if is_draw else MatchTypes.describe_side(match_data["sides"][int(match_data["winner_side"])]), "draw": is_draw,
	})
	var audible: Dictionary = result.get("audible", {})
	if not audible.is_empty():
		(run["audibles"] as Array[Dictionary]).append({"desc": desc, "text": String(audible["text"]), "kind": String(audible["kind"]), "main": is_main})


## Records a post-match angle that has been run.
static func add_angle(run: Dictionary, segment: Dictionary, outcome: Dictionary, after_desc: String) -> void:
	var stars: float = float(outcome["stars"])
	var helper: String = String(segment.get("helper", ""))
	for w in outcome["wrestlers"]:
		var score: float = stars * ANGLE_SCORE_PER_STAR * (1.5 if w.wrestler_name == helper else 1.0)
		_credit(run, w.wrestler_name, score, "the %s after %s (%s)" % [String(segment["kind"]).to_lower(), after_desc, MatchEngine.format_star_rating(stars)])
	(run["angles"] as Array[Dictionary]).append({"kind": String(segment["kind"]), "stars": stars, "after": after_desc})
	Pacing.record_angle(run["pacing"], String(segment["kind"]), stars)


static func _credit(run: Dictionary, wrestler_name: String, score: float, why: String) -> void:
	var performances: Dictionary = run["performances"]
	performances[wrestler_name] = float(performances.get(wrestler_name, 0.0)) + score
	var best: Dictionary = run["best"]
	if not best.has(wrestler_name) or score > float(best[wrestler_name]["score"]):
		best[wrestler_name] = {"score": score, "why": why}


## The finished report for the show (see the top of this file for its keys).
static func build(run: Dictionary) -> Dictionary:
	var pacing: Dictionary = run["pacing"]
	var curve: Array[Dictionary] = pacing["curve"]
	var report: Dictionary = {"pacing": (pacing["notes"] as Array[String]).duplicate(), "curve": curve.duplicate(true), "crowd": _crowd_summary(curve), "mvp": {}, "standouts": [], "lowlight": {}, "narrative": []}

	# Who did the most for the show.
	var ranked: Array[Dictionary] = []
	for wrestler_name in run["performances"]:
		ranked.append({"name": wrestler_name, "score": snappedf(float(run["performances"][wrestler_name]), 0.1), "why": String(run["best"][wrestler_name]["why"])})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	if not ranked.is_empty():
		var top: Dictionary = ranked[0]
		report["mvp"] = {"name": top["name"], "score": top["score"], "why": "Best work of the night: %s." % top["why"]}
		for i in range(1, mini(ranked.size(), 4)):
			if float(ranked[i]["score"]) >= STANDOUT_MIN_SCORE:
				report["standouts"].append({"name": ranked[i]["name"], "score": ranked[i]["score"], "why": "Best work: %s." % ranked[i]["why"]})

	var matches: Array[Dictionary] = run["matches"]
	if matches.size() >= 2:
		var worst: Dictionary = matches[0]
		for m in matches:
			if float(m["overall"]) < float(worst["overall"]):
				worst = m
		if float(worst["overall"]) < LOWLIGHT_BELOW:
			report["lowlight"] = {"desc": worst["desc"], "overall": worst["overall"]}

	report["narrative"] = _narrative(run, report)
	return report


static func get_crowd_word(average: float) -> String:
	if average >= ELECTRIC:
		return "Electric"
	if average >= HOT:
		return "Hot"
	if average >= WARM:
		return "Warm"
	return "Flat"


static func _crowd_summary(curve: Array[Dictionary]) -> Dictionary:
	if curve.is_empty():
		return {}
	var peak: Dictionary = curve[0]
	var low: Dictionary = curve[0]
	var total: float = 0.0
	for entry in curve:
		total += float(entry["crowd"])
		if float(entry["crowd"]) > float(peak["crowd"]):
			peak = entry
		if float(entry["crowd"]) < float(low["crowd"]):
			low = entry
	var average: float = total / curve.size()
	return {
		"opening": float(curve[0]["crowd"]), "peak": float(peak["crowd"]), "peak_label": String(peak["label"]), "low": float(low["crowd"]), "low_label": String(low["label"]),
		"closing": float(curve[-1]["crowd"]), "average": average, "word": get_crowd_word(average),
	}


## A few sentences on how the night went.
static func _narrative(run: Dictionary, report: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var matches: Array[Dictionary] = run["matches"]
	var crowd: Dictionary = report["crowd"]
	if matches.is_empty():
		lines.append("There were no matches on the card.")
		return lines
	var opener: Dictionary = matches[0]
	lines.append("The night opened with %s, and the crowd was %s (%s)." % [
		opener["desc"], "on its feet straight away" if float(opener["crowd"]) >= 3.5 else ("warm" if float(opener["crowd"]) >= 2.5 else "slow to warm up"), MatchEngine.format_star_rating(float(opener["crowd"]))])
	if not crowd.is_empty() and (report["curve"] as Array).size() >= 3:
		lines.append("The crowd was %s overall, peaking at %s (%s)%s." % [
			String(crowd["word"]).to_lower(), String(crowd["peak_label"]).to_lower(), MatchEngine.format_star_rating(float(crowd["peak"])),
			" and at its lowest during %s (%s)" % [String(crowd["low_label"]).to_lower(), MatchEngine.format_star_rating(float(crowd["low"]))] if float(crowd["low"]) < float(crowd["peak"]) - 0.5 else ""])
	var main: Dictionary = matches[-1]
	if matches.size() >= 3 or bool(main["main"]):
		var verdict: String = "delivered" if float(main["overall"]) >= 4.0 else ("did its job" if float(main["overall"]) >= 3.0 else "fell flat")
		lines.append("The main event, %s, %s (%s)." % [main["desc"], verdict, MatchEngine.format_star_rating(float(main["overall"]))])
	for audible in run["audibles"]:
		lines.append("Off script in %s: %s" % [audible["desc"], audible["text"]])
	for angle in run["angles"]:
		var stars: float = float(angle["stars"])
		lines.append("The %s after %s %s (%s)." % [String(angle["kind"]).to_lower(), angle["after"].trim_prefix("After the match: "), "brought the house down" if stars >= 4.0 else ("got the crowd buzzing" if stars >= 3.0 else "landed flat"), MatchEngine.format_star_rating(stars)])
	return lines
