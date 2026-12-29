extends RefCounted
class_name TitleGenerator

## Creates a starter set of championships when a new game begins, each
## assigned to a random roster member (weighted toward higher popularity,
## since champions are usually established names, not random jobbers).
##
## PRE-GAME LINEAGE (phase 63): so the Championship Lineage isn't blank on day one, every starter title also gets
## HISTORY_REIGNS_MIN-HISTORY_REIGNS_MAX backdated past reigns, chained backwards from the current reign into 2024-2025
## (each ends the month the next began), with defences and a winning-match star rating. Past champions are the roster's
## veterans, alumni who were still active then, or - when neither fits - a generated past holder who has since retired
## (added to GameState.alumni, so Lineage.get_holders can still name them). Each TitleReign goes into Title.history and
## every holder's Wrestler.title_reigns, exactly as Title.archive_current_reign would have put it.

## The titles a game starts with when nothing else is specified.
const DEFAULT_SPECS: Array[Dictionary] = [
	{"name": "World Heavyweight Championship", "type": "Singles", "prestige": 90, "holders": 1},
	{"name": "Tag Team Championship", "type": "Tag Team", "prestige": 70, "holders": 2},
	{"name": "Cruiserweight Championship", "type": "Lightweight", "prestige": 60, "holders": 1},
]

## Backdated history (phase 63): how many past reigns each starter title gets, how long each lasted, and how far back
## the lineage may reach (day -720 = 1 January 2024 on the 360-day calendar).
const HISTORY_REIGNS_MIN: int = 1
const HISTORY_REIGNS_MAX: int = 3
const HISTORY_REIGN_DAYS: Array[int] = [45, 320]
const HISTORY_START_DAY: int = -720
## A past reign needs at least this many days of room before the earliest allowed date, or the lineage stops there.
const HISTORY_MIN_DAYS: int = 30
## The current champion's reign began this many days before the game starts.
const CURRENT_REIGN_DAYS: Array[int] = [30, 240]
## Roster members at least this old count as veterans who could have held a belt before the game began.
const VETERAN_AGE: int = 31
## Where each past holder comes from (a roll against these, falling back down the list): a roster veteran, an alumnus, a
## generated (now retired) past champion.
const VETERAN_SHARE: float = 0.55
const ALUMNI_SHARE: float = 0.2


## Builds one Title per spec ({"name", "type", "prestige", "holders"} - see
## Promotion.starter_titles) and hands each to roster members.
static func generate_starter_titles(
	roster: Array[Wrestler], specs: Array[Dictionary] = DEFAULT_SPECS
) -> Array[Title]:
	var titles: Array[Title] = []
	for spec in specs:
		# (Phase 94) A title of one starting brand ("brand" in the spec): its champion comes from that brand, and it is that brand's belt.
		var brand_name: String = String(spec.get("brand", ""))
		var pool: Array[Wrestler] = roster
		if brand_name != "" and Brands.get_brand(brand_name) != null:
			pool = []
			for w in roster:
				if w.brand == brand_name:
					pool.append(w)
		var title: Title = _create_title(
			spec["name"], spec["type"], int(spec["prestige"]), pool, int(spec["holders"]), String(spec.get("division", Divisions.MEN)), brand_name
		)
		if brand_name != "" and Brands.get_brand(brand_name) != null:
			title.brand = brand_name
		generate_history(title, pool, int(spec["holders"]))
		titles.append(title)
	# A promotion with a women's division has a women's title (a spec can also ask for one).
	var has_womens: bool = titles.any(func(t: Title) -> bool: return t.division == Divisions.WOMEN)
	if not has_womens and Divisions.filter_gender(roster, "Female").size() >= Divisions.MIN_WOMEN_FOR_TITLE:
		var prestige: int = int(Divisions.TITLE_PRESTIGE.get(GameState.promotion.tier, 50)) if GameState.promotion != null else 50
		# Named like the promotion's other belts ("ACW World Heavyweight Championship" -> "ACW Women's Championship").
		var prefix: String = "%s " % GameState.promotion.abbreviation if GameState.promotion != null and GameState.promotion.abbreviation != "" and not specs.is_empty() and String(specs[0]["name"]).begins_with(GameState.promotion.abbreviation + " ") else ""
		var womens: Title = _create_title(prefix + "Women's Championship", "Singles", prestige, roster, 1, Divisions.WOMEN)
		generate_history(womens, roster, 1)
		titles.append(womens)
	return titles


## A group that could hold this kind of team title: a Tag Team for a Tag Team title, a
## Trio for a Trios title, a Stable for a Stable title - one of the more popular ones - all of the right gender for the title's division.
static func _pick_team_for(type_name: String, holder_count: int, division: String = Divisions.OPEN, brand_name: String = "") -> Faction:
	var kind: String = {"Tag Team": "Tag Team", "Trios": "Trio", "Stable": "Stable"}.get(type_name, "")
	if kind == "":
		return null
	var groups: Array[Faction] = []
	for faction in GameState.factions:
		if faction.kind == kind and (kind == "Stable" or faction.members.size() == holder_count):
			var fits: bool = true
			for member in faction.members:
				var w: Wrestler = GameState.get_wrestler_by_name(member)
				if w != null and division != Divisions.OPEN and (division == Divisions.WOMEN) != w.is_female():
					fits = false
				# (Phase 94) A brand's team title goes to a team on that brand.
				if w != null and brand_name != "" and w.brand != brand_name:
					fits = false
			if fits:
				groups.append(faction)
	if groups.is_empty():
		return null
	groups.sort_custom(func(a: Faction, b: Faction) -> bool: return Factions.get_popularity(a) > Factions.get_popularity(b))
	return groups[randi() % mini(3, groups.size())]


static func _create_title(
	name: String, type_name: String, prestige: int, roster: Array[Wrestler], holder_count: int, division: String = Divisions.MEN,
	brand_name: String = ""
) -> Title:
	var title := Title.new()
	title.title_name = name
	title.title_type = type_name
	title.division = division
	title.prestige = prestige
	title.fan_opinion = randi_range(40, 80)
	# (Phase 63) The current reign began some months ago: its start month is that real (backdated) month rather than
	# today's, it has defences to match its length, and it was won in a match of its own.
	var held: int = randi_range(CURRENT_REIGN_DAYS[0], CURRENT_REIGN_DAYS[1])
	title.reign_start_total_days = GameState.get_total_days_elapsed() - held
	title.reign_start_display = GameState.get_month_year_from_total_days(title.reign_start_total_days)
	title.defences = clampi(int(held / 30.0 * randf_range(0.4, 1.0)), 0, 8)
	title.reign_start_rating = _past_match_rating(prestige)

	# Team titles belong to a real tag team / trio / stable if the promotion has one.
	var team: Faction = _pick_team_for(type_name, holder_count, division, brand_name)
	if team != null:
		for member in team.members:
			title.holder_names.append(member)
		return title

	# Bias holder selection toward more popular wrestlers - sorted by
	# popularity descending, pick from the upper portion of the roster.
	var sorted_roster: Array[Wrestler] = Divisions.get_eligible(roster, division)
	sorted_roster.sort_custom(func(a, b): return a.popularity > b.popularity)

	var pool_size: int = max(holder_count, min(8, sorted_roster.size()))
	var candidates: Array[Wrestler] = sorted_roster.slice(0, pool_size)
	candidates.shuffle()

	for i in range(min(holder_count, candidates.size())):
		title.holder_names.append(candidates[i].wrestler_name)

	return title


# --- Pre-game lineage (phase 63) -----------------------------------------------------------------

## Gives a brand-new title its backdated past reigns (see the header): chained backwards from the current reign's start,
## each held by different people from the reign after it, never reaching before HISTORY_START_DAY.
static func generate_history(title: Title, roster: Array[Wrestler], holder_count: int) -> void:
	var has_holder: bool = not title.is_vacant and not title.holder_names.is_empty()
	var end_day: int = title.reign_start_total_days if has_holder else GameState.get_total_days_elapsed()
	var after: Array[String] = title.holder_names.duplicate()
	var entries: Array[Dictionary] = []   # newest first while building: {"reign": TitleReign, "holders": Array[Wrestler]}
	for i in range(randi_range(HISTORY_REIGNS_MIN, HISTORY_REIGNS_MAX)):
		var room: int = end_day - HISTORY_START_DAY
		if room < HISTORY_MIN_DAYS:
			break
		var days: int = mini(randi_range(HISTORY_REIGN_DAYS[0], HISTORY_REIGN_DAYS[1]), room)
		var start_day: int = end_day - days
		var holders: Array[Wrestler] = _pick_past_holders(title, roster, maxi(holder_count, 1), after, end_day)
		if holders.is_empty():
			break
		var reign := TitleReign.new()
		reign.title_name = title.title_name
		reign.days_held = days
		reign.defences = clampi(int(days / 30.0 * randf_range(0.3, 1.0)), 0, 10)
		reign.start_date = GameState.get_month_year_from_total_days(start_day)
		reign.end_date = GameState.get_month_year_from_total_days(end_day)
		reign.won_rating = _past_match_rating(title.prestige)
		entries.append({"reign": reign, "holders": holders})
		after = []
		for w in holders:
			after.append(w.wrestler_name)
		end_day = start_day
	# Oldest first, as Title.history and Lineage.get_timeline expect.
	entries.reverse()
	for entry in entries:
		var reign: TitleReign = entry["reign"]
		title.history.append(reign)
		for w: Wrestler in entry["holders"]:
			w.title_reigns.append(reign)


## The star rating of the (never-seen) match that won a past reign: better for a more prestigious belt.
static func _past_match_rating(prestige: int) -> float:
	return snappedf(clampf(2.4 + prestige / 100.0 * 1.4 + randf_range(-0.6, 0.6), 1.5, 5.0), 0.25)


## Who held one past reign ending on `end_day`: a group of the right kind for a team title now and then, otherwise one
## holder per slot - a roster veteran, an alumnus still active back then, or a generated past champion. Never anyone in
## `exclude` (the holders of the reign that came after it). Empty if nobody could be found.
static func _pick_past_holders(title: Title, roster: Array[Wrestler], holder_count: int, exclude: Array[String], end_day: int) -> Array[Wrestler]:
	var chosen: Array[Wrestler] = []
	if title.is_team_title() and randf() < 0.5:
		var team: Faction = _pick_past_team(title, holder_count, exclude)
		if team != null:
			for member in team.members:
				var w: Wrestler = GameState.get_wrestler_by_name(member)
				if w != null:
					chosen.append(w)
			if chosen.size() >= holder_count:
				return chosen
			chosen.clear()
	var veterans: Array[Wrestler] = []
	for w in Divisions.get_eligible(roster, title.division):
		if w.age >= VETERAN_AGE and not exclude.has(w.wrestler_name):
			veterans.append(w)
	veterans.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
	veterans = veterans.slice(0, 8)
	veterans.shuffle()
	var alumni: Array[Wrestler] = []
	for w in Divisions.get_eligible(GameState.alumni, title.division):
		# Only someone still wrestling when this reign ended.
		if w.retired_total_days >= end_day and not exclude.has(w.wrestler_name):
			alumni.append(w)
	alumni.shuffle()
	for slot in range(holder_count):
		var roll: float = randf()
		var pick: Wrestler = null
		if roll < VETERAN_SHARE and not veterans.is_empty():
			pick = veterans.pop_back()
		elif roll < VETERAN_SHARE + ALUMNI_SHARE and not alumni.is_empty():
			pick = alumni.pop_back()
		if pick == null:
			pick = _make_past_holder(title.division, end_day)
		if pick == null:
			return []
		chosen.append(pick)
	return chosen


## A group of the right kind for a team title (see _pick_team_for) other than the one that followed it, or null.
static func _pick_past_team(title: Title, holder_count: int, exclude: Array[String]) -> Faction:
	var kind: String = {"Tag Team": "Tag Team", "Trios": "Trio", "Stable": "Stable"}.get(title.title_type, "")
	var options: Array[Faction] = []
	for faction in GameState.factions:
		if faction.kind != kind or (kind != "Stable" and faction.members.size() != holder_count):
			continue
		var fits: bool = true
		for member in faction.members:
			var w: Wrestler = GameState.get_wrestler_by_name(member)
			if exclude.has(member) or (w != null and title.division != Divisions.OPEN and (title.division == Divisions.WOMEN) != w.is_female()):
				fits = false
		if fits:
			options.append(faction)
	return options[randi() % options.size()] if not options.is_empty() else null


## A past champion who has since retired: a once-popular name, retired some time between their reign and the start of the
## game, kept in GameState.alumni so the lineage (and the Hall of Fame) can still find them. Null if no unique name was found.
static func _make_past_holder(division: String, end_day: int) -> Wrestler:
	var gender: String = "Female" if division == Divisions.WOMEN else "Male"
	var w: Wrestler = WrestlerGenerator.generate_wrestler([], 34, 44, gender)
	var attempts: int = 0
	while GameState.find_wrestler_anywhere(w.wrestler_name) != null and attempts < 60:
		w.wrestler_name = NamePool.get_random_full_name(w.gender)
		attempts += 1
	if GameState.find_wrestler_anywhere(w.wrestler_name) != null:
		return null
	var today: int = GameState.get_total_days_elapsed()
	w.retired = true
	w.retirement_reason = "Injury" if randf() < 0.25 else "Age"
	w.retired_total_days = randi_range(mini(end_day, today - 1), today - 1)
	w.retired_on = GameState.get_date_from_total_days(w.retired_total_days)
	w.popularity = randi_range(50, 80)
	w.ever_yours = true
	w.career_matches = randi_range(250, 1200)
	w.career_wins = int(round(w.career_matches * randf_range(0.5, 0.65)))
	w.career_losses = w.career_matches - w.career_wins
	GameState.alumni.append(w)
	return w
