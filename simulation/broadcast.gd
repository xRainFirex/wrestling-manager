extends RefCounted
class_name Broadcast

## (Phase 78) THE BROADCAST BOOTH - pure logic, no UI. Who calls a show: a play-by-play LEAD (an Announcer on your staff) and up to two
## COLOUR analysts (an Announcer, a Manager, a retired legend or a wrestler on the roster). Kept as Show.broadcast_booth and
## ShowSeries.broadcast_booth ({"lead", "colour_1", "colour_2"}, names, "" = empty): a series' booth is the default for every episode, and
## an episode's own entries override it seat by seat (get_booth). Match by match, a Guest Commentator (MatchTypes "guest_commentator",
## see MatchEngine) sits in as well.
##
## What it does: a good booth makes the crowd at home and in the building a little hotter - get_crowd_bonus (at most MAX_CROWD_BONUS
## stars on every match, added to the crowd modifier by the event page): the lead's effective ability matters most; a colour analyst adds
## by kind (a legend's name, a wrestler's mic skills and charisma, a staff member's ability). Seats whose person has gone (fired, retired
## from legends, released) are simply empty.

const SEATS: Array[String] = ["lead", "colour_1", "colour_2"]
const SEAT_NAMES: Dictionary = {"lead": "Play-by-play", "colour_1": "Colour analyst", "colour_2": "Colour analyst"}
const MAX_CROWD_BONUS: float = 0.2
const LEAD_BONUS: float = 0.1
const COLOUR_BONUS: float = 0.05
## The show types that are broadcast (a House Show isn't).
const BROADCAST_TYPES: Array[String] = ["TV Show", "PPV", "Web Show"]


static func empty_booth() -> Dictionary:
	return {"lead": "", "colour_1": "", "colour_2": ""}


static func is_broadcast(show: Show) -> bool:
	return show != null and BROADCAST_TYPES.has(show.show_type)


## The booth for a show: its own seats, falling back seat by seat to its series' default. Anyone no longer able to sit there is left out.
static func get_booth(show: Show) -> Dictionary:
	var booth: Dictionary = empty_booth()
	var series: ShowSeries = Shows.find_series(show.series_name) if show.series_name != "" else null
	for seat in SEATS:
		var person: String = String(show.broadcast_booth.get(seat, ""))
		if person == "" and series != null:
			person = String(series.broadcast_booth.get(seat, ""))
		if person != "" and check_member(seat, person) == "":
			booth[seat] = person
	return booth


## Who can take a seat: [{"name", "kind" ("Announcer", "Manager", "Legend", "Wrestler")}]. The lead is an Announcer only.
static func get_candidates(seat: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for member in Staff.get_members("Announcer"):
		found.append({"name": member.staff_name, "kind": "Announcer"})
	if seat == "lead":
		return found
	for member in Staff.get_members("Manager"):
		found.append({"name": member.staff_name, "kind": "Manager"})
	for legend in Legends.get_legends():
		found.append({"name": legend.wrestler_name, "kind": "Legend"})
	for w in GameState.roster:
		found.append({"name": w.wrestler_name, "kind": "Wrestler"})
	return found


## What kind of booth member this is ("" if they can't sit anywhere).
static func get_kind(person: String) -> String:
	for member in Staff.get_members("Announcer"):
		if member.staff_name == person:
			return "Announcer"
	for member in Staff.get_members("Manager"):
		if member.staff_name == person:
			return "Manager"
	for legend in Legends.get_legends():
		if legend.wrestler_name == person:
			return "Legend"
	if GameState.get_wrestler_by_name(person) != null:
		return "Wrestler"
	return ""


## "" if `person` can take `seat`, or why not.
static func check_member(seat: String, person: String) -> String:
	if not SEATS.has(seat):
		return "There's no such seat."
	var kind: String = get_kind(person)
	if kind == "":
		return "%s isn't available for the booth." % person
	if seat == "lead" and kind != "Announcer":
		return "Play-by-play has to be one of your Announcers."
	return ""


## Sits `person` ("" to empty it) in `seat` on the show, or - `for_series` - as the default for every episode of its series. Returns "" or why not.
static func set_seat(show: Show, seat: String, person: String, for_series: bool = false) -> String:
	if person != "":
		var problem: String = check_member(seat, person)
		if problem != "":
			return problem
	if for_series:
		var series: ShowSeries = Shows.find_series(show.series_name)
		if series == null:
			return "This show isn't part of a weekly series."
		series.broadcast_booth[seat] = person
		show.broadcast_booth[seat] = ""
		return ""
	show.broadcast_booth[seat] = person
	return ""


## How much a booth adds to every match's crowd reaction (stars, at most MAX_CROWD_BONUS).
static func get_crowd_bonus(show: Show) -> float:
	if not is_broadcast(show):
		return 0.0
	var booth: Dictionary = get_booth(show)
	var bonus: float = 0.0
	for seat in SEATS:
		var person: String = String(booth[seat])
		if person == "":
			continue
		var weight: float = LEAD_BONUS if seat == "lead" else COLOUR_BONUS
		bonus += weight * _quality(person)
	return snappedf(minf(bonus, MAX_CROWD_BONUS), 0.01)


## How good someone is on the headset, 0-1.
static func _quality(person: String) -> float:
	match get_kind(person):
		"Announcer", "Manager":
			for member in Staff.get_staff():
				if member.staff_name == person:
					return clampf(member.get_effective_ability() / 100.0, 0.0, 1.0)
		"Legend":
			return 0.8
		"Wrestler":
			var w: Wrestler = GameState.get_wrestler_by_name(person)
			return clampf((w.mic_skills + w.charisma) / 200.0, 0.0, 1.0)
	return 0.0


## "Called by Jim Voss, with Kai Storm and Rex Vale" ("" for an empty booth).
static func describe(show: Show) -> String:
	var booth: Dictionary = get_booth(show)
	if String(booth["lead"]) == "" and String(booth["colour_1"]) == "" and String(booth["colour_2"]) == "":
		return ""
	var colour: Array[String] = []
	for seat in ["colour_1", "colour_2"]:
		if String(booth[seat]) != "":
			colour.append(String(booth[seat]))
	var lead: String = String(booth["lead"]) if String(booth["lead"]) != "" else "nobody on play-by-play"
	return "Called by %s%s" % [lead, (", with %s" % " and ".join(PackedStringArray(colour))) if not colour.is_empty() else ""]
