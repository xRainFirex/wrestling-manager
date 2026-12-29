extends Resource
class_name Title

## A championship belt. title_type is free text rather than an enum, so
## new types (Hardcore, 24/7, Trios, etc.) can be added without code
## changes - just type a new value in.

@export var title_name: String = ""
@export var title_type: String = "Singles"   # Singles, Tag Team, Trios, Stable, Women's, Lightweight, Hardcore, 24/7, etc.
@export var brand: String = "Unassigned"     # only meaningful once a brand-split system exists
## Who can hold and challenge for it (see Divisions): "Men's", "Women's" or "Open" (anyone).
@export var division: String = "Men's"

@export var is_active: bool = true    # false = retired
@export var is_vacant: bool = false

@export var holder_names: Array[String] = []  # 1 name for Singles, 2+ for Tag/Trios/Stable
@export var reign_start_total_days: int = 0    # absolute day count (GameState.get_total_days_elapsed())
@export var reign_start_display: String = ""   # e.g. "August 2026", for showing when the reign began
## The star rating of the match that won the CURRENT reign (0 = not won in the ring - a vacant
## title just handed out, or a save from before this existed). Carried into TitleReign.won_rating
## when the reign is archived - see award_to() and Lineage.
@export var reign_start_rating: float = 0.0
@export var defences: int = 0

@export_range(0, 100) var prestige: int = 50      # the belt's overall importance/history
@export_range(0, 100) var fan_opinion: int = 50   # how much fans currently care about the CURRENT reign

@export var history: Array[TitleReign] = []   # completed past reigns


func get_holder_display() -> String:
	if is_vacant or holder_names.is_empty():
		return "Vacant"
	return ", ".join(Personas.display_list(holder_names))


func get_status() -> String:
	if not is_active:
		return "Retired"
	if is_vacant:
		return "Vacant"
	return "Active"


func get_days_held() -> int:
	if is_vacant:
		return 0
	return GameState.get_total_days_elapsed() - reign_start_total_days


## Title types that are held by more than one wrestler at once. They are defended
## in matches whose sides fit the title (see MatchTypes.title_fits): Tag Team sides of
## two, Trios sides of three, Stable sides of three or more.
const TEAM_TYPES: Array[String] = ["Tag Team", "Trios", "Stable"]


func is_team_title() -> bool:
	return TEAM_TYPES.has(title_type)


## Archives the current reign (if there is one) into this title's history
## AND into each current holder's own title_reigns, so it shows up on their
## profile page too. Does nothing if the title is vacant. Used by vacate(),
## award_to() and retire() - the title's holders/defences are left untouched
## here, callers reset those themselves.
func archive_current_reign() -> void:
	if is_vacant or holder_names.is_empty():
		return

	var reign := TitleReign.new()
	reign.title_name = title_name
	reign.days_held = get_days_held()
	reign.defences = defences
	reign.start_date = reign_start_display
	reign.end_date = GameState.get_month_year_string()
	reign.won_rating = reign_start_rating
	history.append(reign)

	for holder_name in holder_names:
		var holder: Wrestler = GameState.get_wrestler_by_name(holder_name)
		if holder != null:
			holder.title_reigns.append(reign)


## Retires the title: archives the current reign and marks it inactive.
func retire() -> void:
	archive_current_reign()
	is_active = false


## "Staff opinion" text. (Phase 69) With a Head Booker on staff it is their real read on the title - who should hold it next and why
## (Staff.get_head_booker_title_advice); without one, a readable reflection of fan_opinion / defences.
func get_staff_opinion() -> String:
	if Staff.get_head_booker() != null:
		return Staff.get_head_booker_title_advice(self)
	if is_vacant:
		return "Staff feel the title needs a new champion soon."
	if fan_opinion >= 70:
		return "Staff are happy with the current run - fans are into it."
	elif fan_opinion >= 45:
		if defences >= 3:
			return "Staff think the champion has proven themselves, but a fresh challenger could reignite interest."
		return "Staff are neutral on the reign - not hurting the title, not elevating it either."
	else:
		return "Staff feel this reign has gone stale and recommend dropping the title soon."


## Records a successful defence by the current holder(s) - used when a
## title match's winner is the existing champion.
func record_defence() -> void:
	defences += 1


## Ends the current reign and leaves the title vacant, WITHOUT crowning a
## new holder (that happens separately when the vacant-title match runs).
## reason distinguishes two cases:
## - "unavailable": champion is long-term injured or no longer on the
##   roster - a natural circumstance, not a booking failure. Small
##   prestige hit, no penalty to the champion.
## - "arbitrary": champion is healthy and available, but got bypassed by
##   booking a title match involving neither current holder. Bigger
##   prestige hit, and the outgoing champion takes a popularity/momentum
##   penalty for effectively being stripped without a proper storyline.
func vacate(reason: String) -> void:
	var previous_holders: Array[String] = holder_names.duplicate()

	archive_current_reign()

	holder_names = []
	is_vacant = true
	defences = 0
	reign_start_rating = 0.0

	if reason == "unavailable":
		prestige = clamp(prestige - 5, 0, 100)
	else:
		prestige = clamp(prestige - 15, 0, 100)
		for holder_name in previous_holders:
			var champion: Wrestler = GameState.get_wrestler_by_name(holder_name)
			if champion != null:
				champion.popularity = clamp(champion.popularity - 10, 0, 100)
				champion.momentum = clamp(champion.momentum - 10, -50, 50)
				champion.morale = clampi(champion.morale - 8, 0, 100)


## True if any of the current holder(s) are long-term injured (4+ weeks
## remaining) or no longer found on the roster - used to decide which
## vacate() reason applies automatically.
func has_unavailable_holder() -> bool:
	for holder_name in holder_names:
		var holder: Wrestler = GameState.get_wrestler_by_name(holder_name)
		if holder == null:
			return true
		if holder.is_injured and holder.injury_weeks_remaining >= 4:
			return true
	return false


## Ends the current reign (archiving it to history, if there was one) and
## starts a new one for new_holder_names - used when a title match's
## winner is NOT the existing champion. won_rating: the star rating of the match that won it
## (0 if awarded outside a match - see reign_start_rating).
func award_to(new_holder_names: Array[String], won_rating: float = 0.0) -> void:
	archive_current_reign()

	holder_names = new_holder_names
	# Winning the title is a big morale boost for the new champion(s).
	for holder_name in new_holder_names:
		var new_champion: Wrestler = GameState.get_wrestler_by_name(holder_name)
		if new_champion != null:
			new_champion.morale = clampi(new_champion.morale + 8, 0, 100)
	is_vacant = false
	defences = 0
	reign_start_total_days = GameState.get_total_days_elapsed()
	reign_start_display = GameState.get_month_year_string()
	reign_start_rating = won_rating
	Career.on_title_change(self)
