extends RefCounted
class_name Alignment

## Turning a wrestler face or heel ON PURPOSE - pure logic, no UI. (A Betrayal storyline also turns
## someone, and does it properly: see Storylines._do_the_turn. This is the booker's button.)
##
## A turn with no build-up confuses the fans. Two ways to do it:
## - TURN ON THE SPOT: their alignment changes now. The fans are baffled for CONFUSION_DAYS: the wrestler's draw
##   is cut by a penalty that starts at INSTANT_CONFUSION points and fades to nothing (get_confusion, used by
##   MatchEngine._get_draw); they lose popularity, momentum and the fans' faith in their gimmick, and
##   every storyline they are in (except a Betrayal) cools.
## - REPACKAGE: they are taken off TV for 2-4 weeks (can't be booked) and come back with the new alignment
##   cleanly: only a small confusion penalty, nearly no popularity loss, and no cooldown on changing their
##   gimmick (so it can be made to fit). Their storylines cool a little while they are away.
##
## A wrestler can't turn again for COOLDOWN_DAYS. A gimmick that only suits one side (see Gimmicks.CATALOGUE)
## stops fitting when the alignment changes - the preview tells you before you commit. Called from: the
## wrestler's profile (TurnPopup), MatchEngine, MatchTypes.validate, the event screen and GameState.advance_day().

const COOLDOWN_DAYS: int = 90
const CONFUSION_DAYS: int = 42
const REPACKAGE_WEEKS_MIN: int = 2
const REPACKAGE_WEEKS_MAX: int = 4
const INSTANT_CONFUSION: int = 14
const REPACKAGE_CONFUSION: int = 4
## Days the small confusion of a repackage lasts after they return.
const REPACKAGE_AFTERGLOW: int = 14


## What this wrestler could turn into.
static func get_options(w: Wrestler) -> Array[String]:
	match w.disposition:
		"Face":
			return ["Heel", "Tweener"] as Array[String]
		"Heel":
			return ["Face", "Tweener"] as Array[String]
	return ["Face", "Heel"] as Array[String]


static func is_repackaging(w: Wrestler) -> bool:
	return w.repackaged_until_day > GameState.get_total_days_elapsed()


static func get_repackage_days_left(w: Wrestler) -> int:
	return maxi(w.repackaged_until_day - GameState.get_total_days_elapsed(), 0)


## Points taken off the wrestler's draw right now because the fans are still confused by a turn.
static func get_confusion(w: Wrestler) -> float:
	var remaining: int = w.confusion_until_day - GameState.get_total_days_elapsed()
	if remaining <= 0 or w.confusion_strength <= 0:
		return 0.0
	return float(w.confusion_strength) * minf(float(remaining) / CONFUSION_DAYS, 1.0)


## "" if this wrestler can turn now, otherwise why not.
static func check_can_turn(w: Wrestler) -> String:
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	if is_repackaging(w):
		return "%s is already being repackaged (%s to go)." % [w.wrestler_name, UITheme.plural(get_repackage_days_left(w), "day")]
	var wait: int = COOLDOWN_DAYS - (GameState.get_total_days_elapsed() - w.last_turn_day)
	if wait > 0:
		return "%s only just changed sides: wait %s." % [w.wrestler_name, UITheme.plural(wait, "more day")]
	return ""


## What a turn would mean, for the preview: {"fit_before", "fit_after" (how well their gimmick suits them),
## "storylines" (names of running storylines that would cool), "booked" (upcoming shows they are booked on),
## "groups" (tag teams / stables they are in)}.
static func get_preview(w: Wrestler, new_alignment: String) -> Dictionary:
	var before: int = Gimmicks.get_fit(w, w.gimmick)
	var old_side: String = w.disposition
	w.disposition = new_alignment
	var after: int = Gimmicks.get_fit(w, w.gimmick)
	w.disposition = old_side

	var stories: Array[String] = []
	for story in Storylines.get_for_wrestler(w.wrestler_name):
		if story.kind != "Betrayal":
			stories.append(story.storyline_name)
	var booked: Array[String] = []
	for show in GameState.events:
		if show.is_completed or show.is_cancelled:
			continue
		if Market.get_card_names(show).has(w.wrestler_name):
			booked.append(show.show_name)
	var groups: Array[String] = []
	for faction in GameState.factions:
		if faction.members.has(w.wrestler_name):
			groups.append(faction.faction_name)
	return {"fit_before": before, "fit_after": after, "storylines": stories, "booked": booked, "groups": groups}


## Turns a wrestler. `repackage`: take them off TV for a few weeks and do it cleanly (see above).
## Returns {"ok": bool, "text": String}.
static func turn(w: Wrestler, new_alignment: String, repackage: bool) -> Dictionary:
	var error: String = check_can_turn(w)
	if error != "":
		return {"ok": false, "text": error}
	if not get_options(w).has(new_alignment):
		return {"ok": false, "text": "%s is already a %s." % [w.wrestler_name, new_alignment.to_lower()]}

	var today: int = GameState.get_total_days_elapsed()
	var first_name: String = w.wrestler_name.split(" ")[0]
	w.disposition = new_alignment
	w.last_turn_day = today

	var heat_loss: int = 8 if repackage else 12
	if repackage:
		var weeks: int = randi_range(REPACKAGE_WEEKS_MIN, REPACKAGE_WEEKS_MAX)
		w.repackaged_until_day = today + weeks * 7
		w.confusion_strength = REPACKAGE_CONFUSION
		w.confusion_until_day = w.repackaged_until_day + REPACKAGE_AFTERGLOW
		w.popularity = maxi(w.popularity - 1, 0)
		w.momentum = 0
		w.gimmick_over = maxi(w.gimmick_over - 3, 0)
		w.last_gimmick_change_day = -999      # free to give them a character that fits
	else:
		w.confusion_strength = INSTANT_CONFUSION
		w.confusion_until_day = today + CONFUSION_DAYS
		w.popularity = maxi(w.popularity - 4, 0)
		w.momentum = clampi(w.momentum - 8, -50, 50)
		w.gimmick_over = maxi(w.gimmick_over - 10, 0)

	for story in Storylines.get_for_wrestler(w.wrestler_name):
		if story.kind != "Betrayal":
			story.heat = maxi(story.heat - heat_loss, 0)
			Storylines._note(story, "%s changed sides%s and the fans are unsure what to make of it (heat -%d)." % [w.wrestler_name, " and is off TV" if repackage else " with no build-up", heat_loss], false)
	# A tag team or stable with a member on the other side no longer fits together.
	for faction in GameState.factions:
		if faction.members.has(w.wrestler_name) and faction.members.size() >= 2:
			faction.chemistry = maxi(faction.chemistry - 6, 0)

	var text: String
	if repackage:
		text = "%s is off TV for a few weeks to be repackaged as a %s. They will be back on %s." % [w.wrestler_name, new_alignment.to_lower(), GameState.get_date_from_total_days(w.repackaged_until_day)]
	else:
		text = "%s is now a %s. The fans are confused, and it will take about %d weeks for them to buy it." % [first_name, new_alignment.to_lower(), int(CONFUSION_DAYS / 7.0)]
	return {"ok": true, "text": text}


## Every day: a repackaged wrestler comes back.
static func daily_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	for w in GameState.roster:
		if w.repackaged_until_day >= 0 and today >= w.repackaged_until_day:
			w.repackaged_until_day = -1
			Inbox.post("Roster", "%s is back on TV" % w.wrestler_name,
				"%s has finished being repackaged and is ready to be booked as a %s." % [w.wrestler_name, w.disposition.to_lower()],
				"wrestler:%s" % w.wrestler_name)
