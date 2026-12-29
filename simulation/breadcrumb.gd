extends RefCounted
class_name Breadcrumb

## What the top bar says about the page you are on (see UIManager.set_context) - pure logic, no UI. Each function returns
## {"category": String, "title": String, "subtitle": String}, shown as `[CATEGORY]  Name  •  Subtitle`: the category is the kind of page
## ("Wrestler"), the title the thing's name, the subtitle what it is ("ACW World Heavyweight Champion - 34 yrs"). (Phase 66: the name is on
## its own now, since the screens no longer repeat it in a hero card.) A screen passes one straight on: `UIManager.set_crumb(Breadcrumb.for_wrestler(w))`.


## "WRESTLER  Jack Steele  •  ACW World Heavyweight Champion - 34 yrs": a champion is described by their belt, anybody else by where they
## are (or their side and gimmick on your roster).
static func for_wrestler(w: Wrestler) -> Dictionary:
	var middle: String = ""
	var held: Array[String] = []
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and title.holder_names.has(w.wrestler_name):
			held.append(title.title_name.trim_suffix(" Championship"))
	if not held.is_empty():
		middle = "%s Champion" % held[0]
	elif w.retired:
		middle = "Hall of Fame legend" if HallOfFame.is_member(w) else "Retired legend"
	elif GameState.roster.has(w):
		middle = w.disposition if w.gimmick == "None" or w.gimmick == "" else "%s - %s" % [w.disposition, w.gimmick]
	elif GameState.trainees.has(w):
		middle = "Academy trainee"
	elif GameState.free_agents.has(w):
		middle = "Free agent"
	elif GameState.other_wrestlers.has(w):
		middle = "Works for %s" % w.employer
	else:
		middle = "Prospect"
	return {"category": "Wrestler", "title": w.get_display_name(), "subtitle": "%s - %d yrs" % [middle, w.age]}


## "CHAMPIONSHIP  ACW World Heavyweight Championship  •  Men's Singles - Held by X".
static func for_title(title: Title) -> Dictionary:
	var held: String = "Vacant" if title.is_vacant or title.holder_names.is_empty() else "Held by %s" % title.get_holder_display()
	if not title.is_active:
		held = "Retired"
	return {"category": "Championship", "title": title.title_name, "subtitle": "%s %s - %s" % [title.division, title.title_type, held]}


## "STORYLINE  Storyline name  •  Feud - Stage".
static func for_storyline(story: Storyline) -> Dictionary:
	return {"category": "Storyline", "title": story.storyline_name, "subtitle": "%s - %s" % [story.kind, String(Storylines.get_stage(story)["name"])]}


## "TAG TEAM  Group name  •  2 members".
static func for_faction(faction: Faction) -> Dictionary:
	return {"category": faction.kind, "title": faction.faction_name, "subtitle": UITheme.plural(faction.members.size(), "member")}


## (Phase 102) "PROMOTION  All Elite Wrestling  •  Global - US South - rival".
static func for_rival(rival: Rival) -> Dictionary:
	return {"category": "Promotion", "title": rival.rival_name, "subtitle": "%s - %s - %s" % [rival.tier, rival.home_region, "folded" if rival.folded else "rival"]}


## "STAFF  Name  •  Head Trainer - 45 yrs".
static func for_staff(member: StaffMember) -> Dictionary:
	return {"category": "Staff", "title": member.staff_name, "subtitle": "%s - %d yrs" % [member.role, member.age]}


## "SHOW  Show name  •  TV Show - 14 March 2026 - Upcoming".
static func for_show(show: Show) -> Dictionary:
	return {"category": "Show", "title": show.show_name, "subtitle": "%s - %s - %s" % [show.show_type, show.get_scheduled_display(), show.get_status()]}
