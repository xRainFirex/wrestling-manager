extends RefCounted
class_name Personas

## RING NAMES AND ALTER-EGOS ("the Mick Foley dynamic") - pure logic, no UI.
##
## A wrestler is one person with a real name (`wrestler_name`, the internal identity that every match, title, bond and storyline refers to - it NEVER
## changes) and, on the screen, a RING NAME (`ring_name`; "" means they use their real name). They may also have alternate PERSONAS: the same person
## working a different character, each with its own ring name, gimmick, face/heel side and its own fans. So instead of duplicating a worker you give them
## a second, third persona and choose which one works each show.
##
## How it is stored: the wrestler's live fields (`ring_name`, `gimmick`, `disposition`, `gimmick_liking`, `gimmick_over`, `gimmick_since_day`) always
## belong to the ACTIVE persona, so the match engine, the gimmick rules, turns and the rest read them exactly as before. `Wrestler.personas` holds every
## persona as a Dictionary {name, gimmick, disposition, liking, over, since, used_day} (empty for an ordinary wrestler); the entry of the active one is
## only refreshed when it is switched out (`switch`). `Wrestler.active_persona` says which is live.
##
## - What the audience sees uses the display name (`display`, `display_of`): match cards and results, segments, angles, the show report, title holders.
##   The business side (the roster, contracts, the inbox) keeps real names.
## - You choose who works a show in `Show.personas` ({real name: persona index}); `apply_for_show` switches them in when it is run and `restore` puts
##   things back. While the event page is being built `context_show` makes `display` preview the persona chosen for that show.
## - Each persona has its own fans and staleness. The active one moves with the fans every week (Gimmicks.update_week); another that worked a show in
##   the last RECENT_DAYS does too; one that is resting is frozen (its staleness doesn't grow) and its fans slowly forget it.
## - A NAME CHANGE (`change_ring_name`) is display-only: the fans have to learn the new name, so the persona loses some of its fans.
## - `suggest_ring_names` offers gimmick-aware alias candidates (see NamePool.suggest_ring_names) for the persona/rename popup's "Suggest a name" button.

const MAX_PERSONAS: int = 3
const MAX_NAME_LENGTH: int = 40
const NAME_CHANGE_COOLDOWN_DAYS: int = 90
const NAME_CHANGE_FAN_LOSS: int = 8
## How over a brand-new persona starts, before how well it suits them (0.2 points per point of fit above or below 50).
const NEW_PERSONA_OVER: int = 35
## A persona that worked a show within this many days keeps moving with the fans while it is not the default.
const RECENT_DAYS: int = 30
## Resting personas' fans drift towards this.
const FORGOTTEN_OVER: int = 40
const DISPOSITIONS: Array[String] = ["Face", "Heel", "Tweener"]

## While set, display() shows the persona chosen for this show (the event page sets it while it builds a page). null = the wrestler's default.
static var context_show: Show = null


# --- Names ---------------------------------------------------------------------------------------

## What the fans call this wrestler, given their real name (a name not on your roster - a rival's wrestler, a relative - is left alone).
static func display(real_name: String) -> String:
	var w: Wrestler = GameState.get_wrestler_by_name(real_name)
	return real_name if w == null else display_of(w)


## What the fans call this wrestler: the persona chosen for the show being previewed (context_show), or the one they are using.
static func display_of(w: Wrestler) -> String:
	if context_show != null and context_show.personas.has(w.wrestler_name):
		var index: int = int(context_show.personas[w.wrestler_name])
		if index >= 0 and index < w.personas.size() and index != w.active_persona:
			var stored: String = String(w.personas[index]["name"])
			return stored if stored != "" else w.wrestler_name
	return w.get_display_name()


## Display names for a list of real names.
static func display_list(names: Array) -> Array[String]:
	var shown: Array[String] = []
	for real_name in names:
		shown.append(display(String(real_name)))
	return shown


## Up to `count` gimmick-aware ring name suggestions for a wrestler (see NamePool.suggest_ring_names)
## - already filtered so every one of them would actually validate (unique, not too long). Empty if
## the name bank couldn't come up with enough clean ones. `gimmick_name`: "" uses their current gimmick.
static func suggest_ring_names(w: Wrestler, gimmick_name: String = "", count: int = 6) -> Array[String]:
	var gimmick: String = gimmick_name if gimmick_name != "" else w.gimmick
	var raw: Array[String] = NamePool.suggest_ring_names(w.wrestler_name, gimmick, count * 3)
	var clean: Array[String] = []
	for candidate in raw:
		if validate_name(w, candidate) == "" and not clean.has(candidate):
			clean.append(candidate)
		if clean.size() >= count:
			break
	return clean


## "" if `new_name` could be this wrestler's ring name, or why it can't. It has to be unique, so nobody is confused for anybody else.
static func validate_name(w: Wrestler, new_name: String, ignore_index: int = -1) -> String:
	var cleaned: String = new_name.strip_edges()
	if cleaned == "":
		return "A ring name can't be empty."
	if cleaned.length() > MAX_NAME_LENGTH:
		return "That name is too long (%d letters at most)." % MAX_NAME_LENGTH
	if cleaned == w.wrestler_name:
		return ""
	var other: Wrestler = GameState.find_wrestler_anywhere(cleaned)
	if other != null and other != w:
		return "%s already exists." % cleaned
	for candidate in GameState.roster:
		if candidate == w:
			continue
		if candidate.ring_name == cleaned:
			return "%s is already known as that." % candidate.wrestler_name
		for persona in candidate.personas:
			if String(persona["name"]) == cleaned:
				return "%s already works as that." % candidate.wrestler_name
	for i in range(w.personas.size()):
		if i != ignore_index and i != w.active_persona and String(w.personas[i]["name"]) == cleaned:
			return "One of their other personas already has that name."
	return ""


# --- Reading personas ----------------------------------------------------------------------------

## Every name they are known by: the ring name of each persona (for search and links).
static func get_all_names(w: Wrestler) -> Array[String]:
	var names: Array[String] = []
	for persona in get_all(w):
		var shown: String = String(persona["name"])
		if shown != w.wrestler_name and not names.has(shown):
			names.append(shown)
	return names


static func has_alternates(w: Wrestler) -> bool:
	return w.personas.size() > 1


static func get_count(w: Wrestler) -> int:
	return maxi(w.personas.size(), 1)


static func _live(w: Wrestler, used_day: int) -> Dictionary:
	return {
		"name": w.ring_name, "gimmick": w.gimmick, "disposition": w.disposition, "liking": w.gimmick_liking, "over": w.gimmick_over,
		"since": w.gimmick_since_day, "used_day": used_day, "masked": w.masked,
	}


static func _load(w: Wrestler, persona: Dictionary) -> void:
	w.ring_name = String(persona["name"])
	w.gimmick = String(persona["gimmick"])
	w.disposition = String(persona["disposition"])
	w.gimmick_liking = int(persona["liking"])
	w.gimmick_over = int(persona["over"])
	w.gimmick_since_day = int(persona["since"])
	w.masked = bool(persona.get("masked", false))


## Every persona in order, as they are RIGHT NOW (the active one from the live fields): [{"index", "name" (what the fans call them), "gimmick", "disposition",
## "liking", "over", "since", "used_day", "active": bool}]. An ordinary wrestler has one.
static func get_all(w: Wrestler) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if w.personas.is_empty():
		var only: Dictionary = _live(w, -999)
		only["index"] = 0
		only["active"] = true
		only["name"] = w.get_display_name()
		found.append(only)
		return found
	for i in range(w.personas.size()):
		var persona: Dictionary = _live(w, int(w.personas[i].get("used_day", -999))) if i == w.active_persona else w.personas[i].duplicate()
		persona["index"] = i
		persona["active"] = i == w.active_persona
		persona["name"] = String(persona["name"]) if String(persona["name"]) != "" else w.wrestler_name
		found.append(persona)
	return found


## How many days since this persona last worked a show (a big number if never).
static func get_days_since_used(persona: Dictionary) -> int:
	return GameState.get_total_days_elapsed() - int(persona.get("used_day", -999))


# --- Managing personas ---------------------------------------------------------------------------

## "" if this wrestler could take on another persona now, or why not.
static func check_can_add(w: Wrestler) -> String:
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	if get_count(w) >= MAX_PERSONAS:
		return "%s already has as many personas as they can handle (%d)." % [w.wrestler_name, MAX_PERSONAS]
	if Alignment.is_repackaging(w):
		return "%s is being repackaged." % w.wrestler_name
	if GameState.finances != null and GameState.finances.balance < Gimmicks.get_change_cost(w):
		return "You can't afford the %s to build a new character." % UITheme.money(Gimmicks.get_change_cost(w))
	return ""


## Gives a wrestler another persona: a ring name, a gimmick and a side. The first alter-ego turns their current character into persona 1. It costs what a new
## gimmick costs (paid as Production); the fans start cold on it (how cold depends on how well the character suits them). Returns {"ok": bool, "text": String}.
static func add_persona(w: Wrestler, persona_name: String, new_gimmick: String, new_disposition: String, new_masked: bool = false) -> Dictionary:
	var error: String = check_can_add(w)
	if error == "":
		error = validate_name(w, persona_name)
	if error == "" and not Gimmicks.has_gimmick(new_gimmick):
		error = "Pick a gimmick."
	if error == "" and not DISPOSITIONS.has(new_disposition):
		error = "Pick face, heel or tweener."
	if error != "":
		return {"ok": false, "text": error}
	var cleaned: String = persona_name.strip_edges()
	if w.personas.is_empty():
		w.personas = [_live(w, -999)] as Array[Dictionary]
		w.active_persona = 0
	var fit: int = Gimmicks.get_fit(w, new_gimmick)
	var today: int = GameState.get_total_days_elapsed()
	w.personas.append({
		"name": cleaned if cleaned != w.wrestler_name else "", "gimmick": new_gimmick, "disposition": new_disposition,
		"liking": clampi(Gimmicks.get_predicted_liking(w, new_gimmick) + (10 if new_gimmick == Gimmicks.get_dream(w) else 0), 5, 100),
		"over": clampi(int(round(NEW_PERSONA_OVER + (fit - 50) * 0.2)), 10, 45), "since": today, "used_day": -999, "masked": new_masked,
	})
	if GameState.finances != null:
		Finances.record_expense("Production", Gimmicks.get_change_cost(w), "New character - %s" % w.wrestler_name)
	if new_gimmick == Gimmicks.get_dream(w):
		w.morale = clampi(w.morale + 5, 0, 100)
	return {"ok": true, "text": "%s now also works as %s. The fans will need time to get to know the new character." % [w.wrestler_name, cleaned]}


## Makes another persona the one they use by default (the live fields are swapped). Costs nothing.
static func switch(w: Wrestler, index: int) -> void:
	if w.personas.size() < 2 or index < 0 or index >= w.personas.size() or index == w.active_persona:
		return
	w.personas[w.active_persona] = _live(w, int(w.personas[w.active_persona].get("used_day", -999)))
	_load(w, w.personas[index])
	w.active_persona = index


## Retires a persona (not the last one). Any show that had it chosen goes back to their default. Returns "" or why not.
static func remove_persona(w: Wrestler, index: int) -> String:
	if w.personas.size() < 2:
		return "%s has only one persona." % w.wrestler_name
	if index < 0 or index >= w.personas.size():
		return "There is no such persona."
	if index == w.active_persona:
		switch(w, 0 if index != 0 else 1)
	w.personas.remove_at(index)
	if index < w.active_persona:
		w.active_persona -= 1
	forget_choices(w)
	if w.personas.size() == 1:
		w.personas = [] as Array[Dictionary]
		w.active_persona = 0
	return ""


## Shows still to be run drop a wrestler's chosen persona (after their personas were changed the indexes may no longer mean the same thing).
static func forget_choices(w: Wrestler) -> void:
	for show in GameState.events:
		if not show.is_completed and show.personas.has(w.wrestler_name):
			show.personas.erase(w.wrestler_name)


# --- Name changes --------------------------------------------------------------------------------

## "" if their ring name can be changed now, or why not.
static func check_can_rename(w: Wrestler) -> String:
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	var days_left: int = NAME_CHANGE_COOLDOWN_DAYS - (GameState.get_total_days_elapsed() - w.last_name_change_day)
	if days_left > 0:
		return "%s only just changed their name: wait %s." % [w.wrestler_name, UITheme.plural(days_left, "more day")]
	return ""


## Gives the persona they are working as a new ring name (their real name gets them back to it). Display-only, but the fans have to learn it: they lose
## NAME_CHANGE_FAN_LOSS of their fan reaction. Costs a show's wage. Returns {"ok": bool, "text": String}.
static func change_ring_name(w: Wrestler, new_name: String) -> Dictionary:
	var error: String = check_can_rename(w)
	if error == "":
		error = validate_name(w, new_name, w.active_persona if w.personas.size() > 0 else -1)
	var cleaned: String = new_name.strip_edges()
	if error == "" and cleaned == w.get_display_name():
		error = "That is already their name."
	if error != "":
		return {"ok": false, "text": error}
	var old_name: String = w.get_display_name()
	w.ring_name = "" if cleaned == w.wrestler_name else cleaned
	w.last_name_change_day = GameState.get_total_days_elapsed()
	w.gimmick_over = clampi(w.gimmick_over - NAME_CHANGE_FAN_LOSS, 0, 100)
	if w.personas.size() > 0:
		w.personas[w.active_persona]["name"] = w.ring_name
	if GameState.finances != null:
		Finances.record_expense("Production", w.salary_per_show, "New ring name - %s" % w.wrestler_name)
	return {"ok": true, "text": "%s is now %s. The fans will need a while to get used to it." % [old_name, w.get_display_name()]}


# --- Masks ---------------------------------------------------------------------------------------

## The fans lose this much of their reaction to a character when it is unmasked (and the wrestler's own liking of it drops a little).
const UNMASK_FAN_LOSS: int = 15
const UNMASK_LIKING_LOSS: int = 10


## "" if their persona could go under a mask (`on`) or come out from under it now, or why not. Nobody in a masked storyline can change: the story depends on it.
static func check_can_mask(w: Wrestler, on: bool) -> String:
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	if w.masked == on:
		return "%s is already %s." % [w.wrestler_name, "masked" if on else "unmasked"]
	for story in Storylines.get_for_wrestler(w.wrestler_name):
		if story.kind == Storylines.UNMASKING or story.kind == Storylines.MYSTERY:
			return "%s is in a masked storyline: it has to run its course first." % w.wrestler_name
	return ""


## Puts the persona they are working as under a mask (or takes it off). A mask is free: what matters is the story you tell with it (see Storylines.MYSTERY and
## Storylines.UNMASKING). "" or why it can't be changed.
static func set_masked(w: Wrestler, on: bool) -> String:
	var problem: String = check_can_mask(w, on)
	if problem != "":
		return problem
	w.masked = on
	if w.personas.size() > 0:
		w.personas[w.active_persona]["masked"] = on
	return ""


## They lose their mask for good (a masked storyline's payoff): the persona goes bare, its fans are let down a little, and you are prompted in the Inbox to give them a new
## look. Returns a sentence about it for the storyline's note.
static func unmask(w: Wrestler, why: String) -> String:
	w.masked = false
	if w.personas.size() > 0:
		w.personas[w.active_persona]["masked"] = false
	w.gimmick_over = clampi(w.gimmick_over - UNMASK_FAN_LOSS, 0, 100)
	w.gimmick_liking = clampi(w.gimmick_liking - UNMASK_LIKING_LOSS, 0, 100)
	if w.personas.size() > 0:
		w.personas[w.active_persona]["over"] = w.gimmick_over
		w.personas[w.active_persona]["liking"] = w.gimmick_liking
	var text: String = "%s has been unmasked (%s)." % [w.get_display_name(), why]
	Inbox.post("Talent", "%s has been unmasked" % w.get_display_name(),
		"%s The character the fans knew is gone and %s liking of it has dropped. Consider a new gimmick, a new ring name or a fresh persona for them (their profile, Gimmick and Personas)." % [text, w.wrestler_name],
		"wrestler:%s" % w.wrestler_name, "unmask:%s:%d" % [w.wrestler_name, GameState.get_total_days_elapsed()], "Talent Relations")
	return text


## Someone loses a Mask vs. Hair match without a mask to lose: their head is shaved. The look is gone, the fans notice, and it stings a little.
## Their hair state changes too (Wrestler.hair_style, growing back like a Hair vs. Hair loss - see MatchTypes.HAIR_REGROW_DAYS). Returns a sentence about it.
static func shave_head(w: Wrestler) -> String:
	if w.has_hair_to_lose():
		w.hair_style = "Bald / Shaved"
		w.shaved_until_day = GameState.get_total_days_elapsed() + MatchTypes.HAIR_REGROW_DAYS
	w.morale = clampi(w.morale - 6, 0, 100)
	w.gimmick_over = clampi(w.gimmick_over - 8, 0, 100)
	if w.personas.size() > 0:
		w.personas[w.active_persona]["over"] = w.gimmick_over
	var text: String = "%s lost their hair (a shaved head)." % w.get_display_name()
	Inbox.post("Talent", "%s had their head shaved" % w.get_display_name(),
		"%s The old look is gone. Consider a new gimmick or ring name to go with it (their profile, Gimmick and Personas)." % text,
		"wrestler:%s" % w.wrestler_name, "shave:%s:%d" % [w.wrestler_name, GameState.get_total_days_elapsed()], "Talent Relations")
	return text


# --- Working a show ------------------------------------------------------------------------------

## Switches in the persona chosen for each wrestler on this show (and marks the persona everyone works as used today). Returns what to hand to restore() afterwards.
static func apply_for_show(show: Show) -> Array[Dictionary]:
	var undo: Array[Dictionary] = []
	var today: int = GameState.get_total_days_elapsed()
	var names: Array[String] = Market.get_card_names(show)
	for real_name in show.personas:
		if not names.has(String(real_name)):
			names.append(String(real_name))
	for real_name in names:
		var w: Wrestler = GameState.get_wrestler_by_name(real_name)
		if w == null or not has_alternates(w):
			continue
		var wanted: int = int(show.personas.get(real_name, w.active_persona))
		if wanted < 0 or wanted >= w.personas.size():
			wanted = w.active_persona
		w.personas[wanted]["used_day"] = today
		if wanted != w.active_persona:
			undo.append({"wrestler": w, "previous": w.active_persona})
			switch(w, wanted)
	return undo


## Puts everyone back on the persona they were using before apply_for_show.
static func restore(undo: Array[Dictionary]) -> void:
	for i in range(undo.size() - 1, -1, -1):
		switch(undo[i]["wrestler"], int(undo[i]["previous"]))


# --- Time passing --------------------------------------------------------------------------------

## Every Monday: a persona that isn't the default but worked a show recently keeps moving with the fans (and with the wrestler's own view of it); one that is
## resting is frozen - its staleness doesn't grow - and its fans slowly forget it.
static func weekly_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	var week: int = int(today / 7.0)
	for w in GameState.roster:
		if not has_alternates(w):
			continue
		var default_index: int = w.active_persona
		for i in range(w.personas.size()):
			if i == default_index:
				continue
			var persona: Dictionary = w.personas[i]
			if today - int(persona.get("used_day", -999)) <= RECENT_DAYS:
				switch(w, i)
				Gimmicks.update_week(w, week)
				switch(w, default_index)
			else:
				persona["over"] = clampi(int(persona["over"]) + clampi(FORGOTTEN_OVER - int(persona["over"]), -1, 1), 0, 100)
				persona["since"] = int(persona["since"]) + 7
