extends RefCounted
class_name Search

## The top bar's search: find a wrestler, title, storyline, tag team / stable,
## show, member of staff, free agent or academy prospect by typing part of its
## name - pure logic (plus the navigation in open()). MainLayout shows the results.
##
## A result: {"kind": String, "label": String, "detail": String, "payload": Variant}.

const MAX_RESULTS: int = 12
const MIN_LENGTH: int = 2
const PROMOTION_PAGE: String = "res://ui/screens/promotion_detail_screen.tscn"


## Results for what has been typed, best matches first (names that START with the
## text come before names that merely contain it). At most `limit` (the rich search overlay - phase 60 - asks for more).
static func query(text: String, limit: int = MAX_RESULTS) -> Array[Dictionary]:
	var needle: String = text.strip_edges().to_lower()
	var results: Array[Dictionary] = []
	if needle.length() < MIN_LENGTH or GameState.promotion == null:
		return results

	for w in GameState.roster:
		_consider(results, needle, "Wrestler", w.wrestler_name, "%s  -  %s" % [w.disposition, w.nickname] if w.nickname != "" else w.disposition, w, " ".join([w.nickname] + Personas.get_all_names(w)))
	for title in GameState.titles:
		_consider(results, needle, "Title", title.title_name, "%s  -  %s" % [title.title_type, title.get_holder_display()], title)
	for story in GameState.storylines:
		if story.is_active():
			_consider(results, needle, "Storyline", story.storyline_name, story.kind, story)
	for faction in GameState.factions:
		_consider(results, needle, faction.kind, faction.faction_name, faction.get_members_text(), faction)
	for show in GameState.events:
		_consider(results, needle, "Show", show.show_name, "%s  -  %s" % [show.show_type, show.get_scheduled_display()], show)
	for member in Staff.get_staff():
		_consider(results, needle, "Staff", member.staff_name, member.role, member, member.role)
	for w in GameState.free_agents:
		_consider(results, needle, "Free agent", w.wrestler_name, "Free Agency", w)
	for w in GameState.trainees:
		_consider(results, needle, "Trainee", w.wrestler_name, "Academy", w)
	for w in GameState.prospects:
		_consider(results, needle, "Prospect", w.wrestler_name, "Academy", w)
	for w in GameState.alumni:
		_consider(results, needle, "Alumni", w.wrestler_name, "Retired %s" % w.retired_on, w)
	# (Phase 103) The rest of the business: the rival promotions (by name or abbreviation), their wrestlers and their championships.
	for rival in GameState.rivals:
		if rival.folded:
			continue
		_consider(results, needle, "Promotion", rival.rival_name, "%s  -  %s  -  %s" % [rival.tier, rival.home_region, Rivals.get_show_name(rival, "weekly")], rival, rival.abbreviation)
		for title in rival.titles:
			var holder: String = String(title["holder"])
			_consider(results, needle, "Rival title", String(title["name"]), "%s  -  %s" % [rival.rival_name, holder if holder != "" else "Vacant"], rival)
	for w in GameState.other_wrestlers:
		if w.employer != "" and not w.retired and Rivals.find(w.employer) != null:
			_consider(results, needle, "Rival worker", w.wrestler_name, w.employer, w, w.nickname)

	# Names that start with the text first, then the rest, keeping the order found.
	var starts: Array[Dictionary] = []
	var contains: Array[Dictionary] = []
	for result in results:
		# (Phase 103) A promotion found by its abbreviation ("wwe") counts as a name that starts with the text.
		if String(result["label"]).to_lower().begins_with(needle) or (result["kind"] == "Promotion" and (result["payload"] as Rival).abbreviation.to_lower().begins_with(needle)):
			starts.append(result)
		else:
			contains.append(result)
	starts.append_array(contains)
	return starts.slice(0, limit)


static func _consider(results: Array[Dictionary], needle: String, kind: String, label: String, detail: String, payload: Variant, extra: String = "") -> void:
	if label.to_lower().contains(needle) or (extra != "" and extra.to_lower().contains(needle)):
		results.append({"kind": kind, "label": label, "detail": detail, "payload": payload})


## Goes to a result's page.
static func open(result: Dictionary) -> void:
	var payload: Variant = result["payload"]
	match result["kind"]:
		"Wrestler":
			GameState.selected_wrestler = payload
			UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")
		"Title":
			GameState.selected_title = payload
			UIManager.show_screen("res://ui/screens/title_detail_screen.tscn")
		"Storyline":
			GameState.selected_storyline = payload
			UIManager.show_screen("res://ui/screens/storyline_detail_screen.tscn")
		"Tag Team", "Trio", "Stable":
			GameState.selected_faction = payload
			UIManager.show_screen("res://ui/screens/faction_detail_screen.tscn")
		"Show":
			GameState.selected_event = payload
			UIManager.show_screen("res://ui/screens/event_detail_screen.tscn")
		"Staff":
			GameState.selected_staff = payload
			UIManager.show_screen("res://ui/screens/staff_detail_screen.tscn")
		"Free agent":
			UIManager.show_section("res://ui/screens/free_agency_screen.tscn")
		"Trainee", "Prospect":
			UIManager.show_section("res://ui/screens/development_screen.tscn")
		"Alumni", "Rival worker":
			GameState.selected_wrestler = payload
			UIManager.show_screen("res://ui/screens/wrestler_detail_screen.tscn")
		# (Phase 103) A promotion opens its profile; one of its titles, the profile's Championships tab.
		"Promotion", "Rival title":
			GameState.selected_rival = payload
			UIManager.set_tab(PROMOTION_PAGE, "Championships" if result["kind"] == "Rival title" else "Overview")
			UIManager.show_screen(PROMOTION_PAGE)
