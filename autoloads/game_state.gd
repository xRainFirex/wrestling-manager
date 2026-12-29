extends Node

## GameState is an Autoload (singleton) - see project setup steps below.
## It holds the data that needs to be shared across every screen in the game.

## The human player (the booker) and the promotion they run. Both are set by
## start_new_game() / load_from_save() and are null before a game has begun.
var player: PlayerProfile = null
var promotion: Promotion = null
## False until a game has been started or loaded (the start screen is showing).
var game_active: bool = false

var roster: Array[Wrestler] = []
var selected_wrestler: Wrestler = null
var titles: Array[Title] = []
var selected_title: Title = null
var events: Array[Show] = []
var selected_event: Show = null
## The weekly shows (TV programmes, weekly house shows...). Each keeps the next few
## episodes on the calendar. Rules in simulation/shows.gd.
var show_series: Array[ShowSeries] = []
## How well known the promotion is in each region (name -> 0-100). Rules in simulation/market.gd.
var region_reputation: Dictionary = {}
## The brands of a split roster (empty = not split) and their bookkeeping. Rules in simulation/brands.gd.
var brands: Array[Brand] = []
var brand_state: Dictionary = {}
## The rival promotions, and the ratings history (one entry per week, newest last). Rules in simulation/rivals.gd,
## ratings.gd and bidding.gd.
var rivals: Array[Rival] = []
var ratings_history: Array[Dictionary] = []
var rival_state: Dictionary = {}
## The Internet (dirt sheets and fan posts, newest last) and the wrestlers' online incidents. Rules in simulation/internet.gd and social.gd.
var internet: Array[Dictionary] = []
var internet_state: Dictionary = {}
var incidents: Array[Dictionary] = []
## Backstage discipline (see simulation/discipline.gd): unexcused no-shows, working stiff and backstage brawls you have to answer for, and a little
## bookkeeping ({"next_id"}). Kept apart from `incidents` (online outbursts) since they read very differently, even though the shape is the same.
var discipline_incidents: Array[Dictionary] = []
var discipline_state: Dictionary = {}
## Who your roster looks to backstage (a real name, "" = nobody) - see simulation/locker_room.gd.
var locker_room_leader: String = ""
## The Hall of Fame (inductees, newest last) and its bookkeeping; media appearances / offers and theirs (see HallOfFame and Media).
var hall_of_fame: Array[Dictionary] = []
var hall_state: Dictionary = {}
var media: Array[Dictionary] = []
var media_state: Dictionary = {}
## Tournaments and round-robin leagues, running and finished, and the one whose page is open. Rules in simulation/tournaments.gd.
var tournaments: Array[Tournament] = []
var selected_tournament: Tournament = null

## How everyone around the promotion (board, fans, TV, venues, sponsors, roster,
## staff) feels about it. Null until a game starts or loads. The rules live in
## simulation/boardroom.gd; the Boardroom screen displays it. Raw numbers are
## intentionally never shown to the player - always go through
## get_reputation_tier() / get_confidence_tier() for a Low ... Excellent label.
var boardroom: BoardroomState = null

## The promotion's money: cash, deals, and what came in and went out. Null
## until a game starts or loads. Rules live in simulation/finances.gd; the
## Finances screen displays it.
var finances: FinanceState = null

## The backstage staff: who is employed and who is on the job market. Null
## until a game starts or loads. Rules live in simulation/staff.gd; the Staff
## screen displays it.
var staff_state: StaffState = null
## The staff member whose profile page is open (a StaffMember - employed or a candidate).
var selected_staff: StaffMember = null

## Wrestlers who aren't signed to anyone and could be hired. Refreshed every
## month by FreeAgency.monthly_update() - a Scout makes the pool bigger and
## better. Rules live in simulation/free_agency.gd.
var free_agents: Array[Wrestler] = []
## (Phase 99) The world talent market - see TalentMarket (records by territory, the shortlist, tryout camps). Saved as-is.
var talent_market: Dictionary = {}
## Wrestlers who signed with another promotion (rival companies aren't simulated yet): they
## keep ageing, their deals run out and they return to the pool, and they can retire.
## Rules in simulation/lifecycle.gd.
var other_wrestlers: Array[Wrestler] = []
## Retired wrestlers worth remembering (anyone who worked for you, or was a star).
var alumni: Array[Wrestler] = []
## Year-end award winners, newest last (see Career).
var awards_history: Array[Dictionary] = []
## The interactive awards ceremony (see Career.yearly_awards / choose_award): {"year": int,
## "categories": {award name -> {"nominees": Array[String], "detail": {name -> String},
## "resolved": bool}}}. {} = no ceremony open.
var awards_state: Dictionary = {}
## How hot each gimmick is with the fans right now, 0-100 (gimmick name -> heat). Drifts
## every month. See simulation/gimmicks.gd.
var gimmick_trends: Dictionary = {}

## Running and finished storylines (angles). Rules live in
## simulation/storylines.gd; the Storylines screens display them.
var storylines: Array[Storyline] = []
var selected_storyline: Storyline = null

## Tag teams, trios and stables. Rules live in simulation/factions.gd; the Tag
## Teams and Stables screens display them.
var factions: Array[Faction] = []
var selected_faction: Faction = null
## (Phase 102) The rival promotion whose profile page is open (promotion_detail_screen).
var selected_rival: Rival = null

## The message centre: messages (plain Dictionaries) plus a little bookkeeping so
## the same situation isn't reported twice. Rules in simulation/inbox.gd.
var inbox: Array[Dictionary] = []
var inbox_state: Dictionary = {}
## (Phase 77) A message to open straight away when the Inbox screen is shown (the Home screen's Latest News links). Not saved.
var selected_inbox_message: Dictionary = {}
## The developmental academy: signed trainees and the pool of prospects on offer.
## Rules in simulation/development.gd.
var trainees: Array[Wrestler] = []
var prospects: Array[Wrestler] = []
## How much cancelling a show hurts each stakeholder's CONFIDENCE, by
## show_type - reputation then takes half this amount, reflecting that a
## single cancelled show dents current mood a lot more than long-term
## standing. Falls back to DEFAULT_CANCELLATION_PENALTY for any type not
## listed here (e.g. a custom type someone typed in).
const CANCELLATION_PENALTIES: Dictionary = {
	"PPV": {"fan": 15, "tv": 20, "venue": 15},
	"TV Show": {"fan": 10, "tv": 20, "venue": 5},
	"Main Event": {"fan": 12, "tv": 10, "venue": 10},
	"House Show": {"fan": 5, "tv": 0, "venue": 15},
	"Web Show": {"fan": 4, "tv": 0, "venue": 4},
}
const DEFAULT_CANCELLATION_PENALTY: Dictionary = {"fan": 8, "tv": 5, "venue": 8}

# --- Calendar ---
# Simplified calendar: fixed 30-day months, no leap years - this is a
# fictional wrestling universe, not real-world accuracy.
var current_year: int = 2026
var current_month: int = 1  # 1-12
var current_day: int = 1    # 1-30

const EPOCH_YEAR: int = 2026  # year 0 for get_total_days_elapsed()

const MONTH_NAMES: Array[String] = [
	"January", "February", "March", "April", "May", "June",
	"July", "August", "September", "October", "November", "December"
]
const DAYS_PER_MONTH: int = 30

## Day-of-week cycle for the fictional calendar - EPOCH_YEAR/1/1 (day 0)
## is defined as a Monday. Used for recurring shows (e.g. "every Monday").
const WEEKDAY_NAMES: Array[String] = [
	"Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"
]


## Emitted after the whole game world has been replaced (a new game was
## started, or a save was loaded). MainLayout listens so it can refresh the
## date label and return to Home; any screen showing old data would be stale.
signal game_state_replaced
## Emitted whenever the inbox changes (a message arrives, is read or deleted) so
## the sidebar's unread count can update.
signal inbox_changed
## (Phase 77) Emitted at the end of advance_day(), once the day's simulation has settled. The Home screen listens so its Action Center
## and This Week strip follow the calendar while it stays open.
signal day_ended
## Emitted when a wrestler's online outburst needs a decision. MainLayout listens and opens the incident popup.
signal incident_raised(incident: Dictionary)
## Emitted when a backstage discipline matter (a no-show, stiff work, a brawl) needs a decision. MainLayout listens and opens the discipline popup.
signal discipline_incident_raised(incident: Dictionary)


## Throws away the current world and generates a brand new one for the given
## player and promotion (the New Game screen provides both; leaving them out
## uses a default booker and the default promotion): a roster and starter
## titles shaped by the promotion, an empty calendar, and the promotion's
## starting reputation - dated 1 January of EPOCH_YEAR.
## mod_name: "" (default) is a fully generated world, same as ever. Otherwise the named
## user://databases/<mod_name>/ mod blends into the roster and titles as they're built below -
## see Importer for how a partial database fills in the rest generated (nothing here needs to
## know or care whether a mod is involved beyond these two call sites).
func start_new_game(new_player: PlayerProfile = null, new_promotion: Promotion = null, mod_name: String = "") -> void:
	player = new_player if new_player != null else PlayerProfile.create_default()
	promotion = new_promotion if new_promotion != null else PromotionPresets.get_default()
	# (Phase 83) A mod's own name / nickname / move / gimmick pools (DataPools) are in force before anything is generated.
	promotion.data_mod = mod_name
	DataPools.set_mod(mod_name)
	# (Phase 101) A database's TV networks, before the starting TV deals are signed with them.
	if mod_name != "" and promotion.custom_networks.is_empty():
		promotion.custom_networks = Importer.build_networks(mod_name)

	selected_wrestler = null
	selected_title = null
	selected_event = null
	selected_rival = null

	current_year = EPOCH_YEAR
	current_month = 1
	current_day = 1

	boardroom = Boardroom.create_state(promotion)
	finances = Finances.create_state(promotion)
	staff_state = Staff.create_state(promotion)
	if mod_name != "":
		Importer.apply_staff_overrides(mod_name, staff_state.staff)
		# A mod's venues.json (phase 60) - kept on the promotion, so they are saved with the game.
		promotion.custom_venues = Importer.build_venues(mod_name)
	free_agents = []
	other_wrestlers = []
	alumni = []
	awards_history = []
	awards_state = {}
	gimmick_trends = Gimmicks.create_trends()
	storylines = []
	selected_storyline = null
	factions = []
	selected_faction = null
	inbox = []
	inbox_state = {}
	trainees = []

	events = []
	show_series = []
	if promotion.home_region == "":
		promotion.home_region = Market.pick_home_region()
	region_reputation = Market.create_reputation(promotion)
	brands = []
	brand_state = Brands.create_state()
	rivals = []
	ratings_history = []
	rival_state = {"launch_day": -1}
	internet = []
	internet_state = {"next_id": 1, "next_incident": 1}
	incidents = []
	discipline_incidents = []
	discipline_state = {"next_id": 1}
	locker_room_leader = ""
	hall_of_fame = []
	hall_state = {}
	media = []
	media_state = {"next_id": 1}
	tournaments = []
	selected_tournament = null
	# A bigger promotion has a bigger roster; presets vary a little from game to game.
	promotion.roster_size = promotion.roll_roster_size()
	# Small promotions book men against women freely, big ones rarely (editable later); some of the roster are women.
	promotion.intergender_policy = Divisions.get_default_policy(promotion.tier)
	# (Phase 101) A women's promotion starts all women; one based outside the USA mostly signs locals (Market.get_local_bank).
	var starting_women: int = promotion.roster_size if promotion.women_only else Divisions.get_starting_women(promotion.roster_size, promotion.tier)
	roster = WrestlerGenerator.generate_roster(promotion.roster_size, promotion.favoured_archetypes, starting_women, Market.get_local_bank(promotion.home_region))
	var mod_protected_names: Array[String] = Importer.apply_wrestler_overrides(mod_name, roster) if mod_name != "" else ([] as Array[String])
	# (Phase 94) A big roster is a pyramid: past the tier's core, lower-carders (less over - and so cheaper).
	WrestlerGenerator.shape_card(roster, promotion.tier)
	# A bigger promotion's wrestlers are more over and better paid (their deals are set to
	# what they are worth, and run for different lengths).
	for w in roster:
		w.popularity = clampi(w.popularity + promotion.popularity_offset, 0, 100)
		w.ever_yours = true
		Contracts.set_starting_deal(w)
	# The wider world: free agents, and families (legends who retired, second generations,
	# brothers) - made before the groups and titles so those use the final names. A mod's
	# wrestlers (mod_protected_names) are left out of it - their identity is the mod's call, not
	# the family generator's.
	free_agents = FreeAgency.create_pool()
	Families.create_starting_families(mod_protected_names)
	# The promotion starts with some tag teams, trios and stables already formed.
	Factions.create_starting_groups()
	# (Phase 94) A promotion that starts split into brands (Promotion.start_brands): a balanced split now - after the groups, so each
	# stays on one brand, and before the titles, so a brand's belts go to its own wrestlers.
	if promotion.start_brands.size() >= 2:
		Brands.start_split(promotion.start_brands)
	# Friends and enemies: family, teams, and the usual backstage likes and dislikes.
	Relationships.create_starting()
	# Starter titles read the date (for reign start), so this comes after the
	# date has been reset above. (Team titles go to the groups above.)
	titles = Importer.build_titles(mod_name, roster, promotion.starter_titles) if mod_name != "" else TitleGenerator.generate_starter_titles(roster, promotion.starter_titles)
	# A mod's storylines.json (if it has one) starts its storylines now - the earliest point the
	# roster (with its mod overrides) and titles both exist, so a Title Chase can name a real champion.
	if mod_name != "":
		Importer.apply_storylines(mod_name)
	prospects = Development.create_pool()
	# The wider wrestling world: rival promotions, each with a roster of its own.
	Rivals.create_rivals(mod_name)
	Career.start(player, promotion)
	# The starting TV deal (if any) comes with its weekly show already on the calendar.
	Shows.start_series_for_deals()
	# (Phase 94) A split promotion's weekly TV shows go one to each brand.
	if Brands.is_split():
		var brand_names: Array[String] = Brands.get_names()
		var tv_series: Array[ShowSeries] = []
		for series in show_series:
			if series.tv_deal_id != "":
				tv_series.append(series)
		# (Phase 101) A database show that names its brand goes to it; the rest are shared out in turn.
		var deal_brands: Dictionary = {}
		for deal in finances.tv_deals:
			if String(deal.get("brand", "")) != "" and brand_names.has(String(deal["brand"])):
				deal_brands[String(deal["id"])] = String(deal["brand"])
		for i in range(tv_series.size()):
			Shows.set_series_brand(tv_series[i], String(deal_brands.get(tv_series[i].tv_deal_id, brand_names[i % brand_names.size()])))
	# (Phase 99) The world talent market: free agents in every territory (after the rivals, so its names are unique in the world).
	talent_market = {}
	TalentMarket.ensure()
	# Day one: the owner's welcome memo, and a wrestling world that has already noticed the new booker (see Welcome).
	Welcome.start()

	game_active = true
	game_state_replaced.emit()


## Snapshots the current world into a SaveGame resource, ready to be written
## to disk by SaveManager. Which data is saved is defined by SaveGame's fields.
func create_save() -> SaveGame:
	var save := SaveGame.new()
	save.saved_at = Time.get_datetime_string_from_system(false, true)
	save.player_profile = player
	save.promotion = promotion

	save.current_year = current_year
	save.current_month = current_month
	save.current_day = current_day

	save.boardroom = boardroom
	save.finances = finances
	save.staff_state = staff_state
	save.free_agents = free_agents
	save.talent_market = talent_market
	save.other_wrestlers = other_wrestlers
	save.alumni = alumni
	save.awards_history = awards_history
	save.awards_state = awards_state
	save.gimmick_trends = gimmick_trends
	save.storylines = storylines
	save.factions = factions
	save.inbox = inbox
	save.inbox_state = inbox_state
	save.trainees = trainees
	save.prospects = prospects
	save.roster = roster
	save.titles = titles
	save.events = events
	save.show_series = show_series
	save.region_reputation = region_reputation
	save.brands = brands
	save.brand_state = brand_state
	save.rivals = rivals
	save.ratings_history = ratings_history
	save.rival_state = rival_state
	save.internet = internet
	save.internet_state = internet_state
	save.incidents = incidents
	save.discipline_incidents = discipline_incidents
	save.discipline_state = discipline_state
	save.locker_room_leader = locker_room_leader
	save.hall_of_fame = hall_of_fame
	save.hall_state = hall_state
	save.media = media
	save.media_state = media_state
	save.tournaments = tournaments
	save.selected_tournament = selected_tournament
	return save


## Replaces the current world with the contents of a loaded SaveGame.
## Selections are cleared (they point at objects from the old world).
func load_from_save(save: SaveGame) -> void:
	player = save.player_profile
	promotion = save.promotion
	# (Phase 83) The generator pools of the mod the game was started with (if it's still installed - DataPools falls back otherwise).
	DataPools.set_mod(promotion.data_mod if promotion != null else "")
	selected_rival = null
	selected_wrestler = null
	selected_title = null
	selected_event = null

	current_year = save.current_year
	current_month = save.current_month
	current_day = save.current_day

	boardroom = save.boardroom
	finances = save.finances
	staff_state = save.staff_state
	free_agents = save.free_agents
	talent_market = save.talent_market
	other_wrestlers = save.other_wrestlers
	alumni = save.alumni
	awards_history = save.awards_history
	awards_state = save.awards_state
	gimmick_trends = save.gimmick_trends
	storylines = save.storylines
	selected_storyline = null
	factions = save.factions
	selected_faction = null
	inbox = save.inbox
	inbox_state = save.inbox_state
	trainees = save.trainees
	prospects = save.prospects
	roster = save.roster
	titles = save.titles
	events = save.events
	show_series = save.show_series
	region_reputation = save.region_reputation
	brands = save.brands
	brand_state = save.brand_state
	rivals = save.rivals
	ratings_history = save.ratings_history
	rival_state = save.rival_state
	internet = save.internet
	internet_state = save.internet_state
	incidents = save.incidents
	discipline_incidents = save.discipline_incidents
	discipline_state = save.discipline_state
	locker_room_leader = save.locker_room_leader
	hall_of_fame = save.hall_of_fame
	hall_state = save.hall_state
	media = save.media
	media_state = save.media_state
	# (A save with none loads SaveGame's default empty list; the open tournament only if it is one of them - it is saved as the same shared resource.)
	tournaments = save.tournaments
	selected_tournament = save.selected_tournament if save.selected_tournament != null and tournaments.has(save.selected_tournament) else null
	# (Phase 95) A save from before the world territories still says "Northeast", "Overseas"...: renamed in place (same fields, no migration).
	Market.upgrade_legacy_regions()
	game_active = true
	game_state_replaced.emit()

## Convenience lookup, e.g. for a wrestler detail screen given just a name.
func get_wrestler_by_name(wrestler_name: String) -> Wrestler:
	for w in roster:
		if w.wrestler_name == wrestler_name:
			return w
	return null


## Finds a wrestler anywhere in the world by name: your roster, the academy, free agents,
## wrestlers working elsewhere, or the alumni. Returns null if there is nobody by that name.
func find_wrestler_anywhere(wrestler_name: String) -> Wrestler:
	for group in [roster, trainees, free_agents, other_wrestlers, alumni, prospects]:
		for w in group:
			if w.wrestler_name == wrestler_name:
				return w
	return null


## A show was cancelled: tell the boardroom (see Boardroom.record_cancellation
## and CANCELLATION_PENALTIES above). Kept here because the event screen calls it.
func apply_show_cancellation_penalty(show_type: String, show_name: String = "") -> void:
	Boardroom.record_cancellation(show_type, show_name)
	Finances.record_cancellation(show_type, show_name)

## Converts a raw 0-100 stakeholder stat into a display label - never
## show the raw number to the player, always go through this (or
## get_confidence_tier(), which is identical but kept separate in case
## the two scales ever need different thresholds later).
func get_reputation_tier(value: int) -> String:
	if value < 25:
		return "Low"
	elif value < 50:
		return "Below Average"
	elif value < 75:
		return "Average"
	elif value < 90:
		return "High"
	else:
		return "Excellent"


func get_confidence_tier(value: int) -> String:
	return get_reputation_tier(value)


## The same tiers as a number: 0 (Low) to 4 (Excellent) - for meters and colours.
func get_tier_index(value: int) -> int:
	if value < 25:
		return 0
	elif value < 50:
		return 1
	elif value < 75:
		return 2
	elif value < 90:
		return 3
	return 4


## Advances the calendar by one day, rolling over month/year as needed.
## Every day, wrestlers recover some condition. Every time a new week starts
## (a Monday - see WEEKDAY_NAMES), also runs the weekly upkeep in
## _process_new_week().
func advance_day() -> void:
	current_day += 1
	if current_day > DAYS_PER_MONTH:
		current_day = 1
		current_month += 1
		if current_month > 12:
			current_month = 1
			current_year += 1

	_recover_condition()
	Medical.daily_update()        # (phase 74) the body zones heal a little
	_update_hair()
	# Unrun episodes of yesterday lapse (and the network notices), then the calendar is topped up.
	Shows.daily_update()
	Development.daily_update()   # (phase 76) the weekly Academy TV show runs on its night
	Alignment.daily_update()
	Resistance.daily_update()
	Social.daily_update()
	Discipline.daily_update()
	Brands.daily_update()
	Media.daily_update()          # appearances happen on their day; offers lapse
	Boardroom.daily_update()      # (phase 70) open crises are averted or failed on the day, not just on Mondays

	if get_total_days_elapsed() % 7 == 0:
		_process_new_week()

	# The 1st of every month: sponsors pay, overheads fall due, deals renew.
	if current_day == 1:
		Staff.monthly_update()        # salaries first, so they are on this month's books
		Finances.monthly_update()
		Market.monthly_update()
		FanSegments.monthly_update()  # who your audience is shifts towards the segments you keep happy
		Lifecycle.monthly_update()    # birthdays, retirements, new faces (before the pool refreshes)
		Mentorship.monthly_update()   # after the birthdays: a mentee who turned 25 graduates
		Gimmicks.monthly_update()
		Relationships.monthly_update()
		LockerRoom.monthly_brand_reports()   # (phase 65) after the month's arguments and bonding
		Rivals.monthly_update()
		Internet.monthly_update()
		Social.monthly_update()
		Scouting.monthly_update()
		Bidding.monthly_update()      # bids on free agents are settled before the pool turns over
		FreeAgency.monthly_update()
		TalentMarket.monthly_update()   # (phase 99) the territories' free agents turn over, asks drop, the shortlist hears about it
		Scouting.territory_monthly_update()  # after the pool turns over, so it reports on this month's fresh arrivals too
		Training.monthly_update()
		Development.monthly_update()
		Inbox.monthly_update()
		Shows.archive_old_shows()     # (2026-10-11) old shows' full write-ups are condensed to keep saves small
		Career.monthly_update()
		HallOfFame.monthly_update()   # nominations in November, the ceremony on 1 January
		Media.monthly_update()        # new offers from the media
		StaffMeeting.monthly_update() # last: everything else has settled for the month

	Lifecycle.daily_update()
	Delegation.daily_update()     # (phase 117) the jobs handed to staff - after the day's (and week's / month's) changes
	Merch.clear_departed()        # (phase 107) last, so a line goes the day its wrestler does
	Inbox.daily_update()
	day_ended.emit()
	if game_active and Settings.should_autosave(get_total_days_elapsed() % 7 == 0, current_day == 1):
		if SaveManager.save_to_slot(SaveManager.AUTOSAVE_SLOT) == OK:
			UIManager.show_toast("Autosaved")


## Daily rest: every wrestler (injured ones too - they're resting) wins back
## a few points of condition, more for fitter wrestlers. Matches (and later,
## heavy training) take condition away; this is what gives it back.
func _recover_condition() -> void:
	var bonus: int = Staff.get_condition_recovery_bonus()
	for w in roster:
		# Recovery, plus the extra from resting, minus what heavy training takes out. (Base 1 a day, was 2 - after the year-long playtest,
		# a weekly worker was always back to 100% within three days; now a busy schedule wears people down unless they are rested.)
		# (Phase 75) ...shaped by the training facility (Training.apply_facility_to_recovery).
		var recovery: int = Training.apply_facility_to_recovery(1 + int(w.fitness / 50.0) + bonus + Medical.get_rest_bonus(w))
		w.change_condition(recovery - Training.get_daily_drain(w))


## Hair: a safety net for the loser of a Hair vs. Hair match on a recently run show (the event page shaves them on the night; this catches a
## match settled any other way - MatchTypes.apply_hair_stakes only acts once per match),
## and shaved heads grow back - to Short when `shaved_until_day` comes round, then to Medium 60 days after that.
func _update_hair() -> void:
	var today: int = get_total_days_elapsed()
	for show in events:
		if show.is_completed and today - show.scheduled_total_days <= 7:
			for match_data in show.matches:
				MatchTypes.apply_hair_stakes(match_data)
	for group in [roster, free_agents, other_wrestlers]:
		for w: Wrestler in group:
			if w.shaved_until_day == -1 or today < w.shaved_until_day:
				continue
			if w.hair_style == "Bald / Shaved":
				w.hair_style = "Short"
				w.shaved_until_day = today + 60
			elif w.hair_style == "Short":
				w.hair_style = "Medium"
				w.shaved_until_day = -1
			else:
				w.shaved_until_day = -1


## Weekly upkeep for the whole roster: injuries heal one week closer to
## recovery, and contracts run one week closer to expiry (Contracts.weekly_update
## then warns about deals that are nearly up and lets expired ones walk).
func _process_new_week() -> void:
	for w in roster:
		if w.is_injured:
			w.injury_weeks_remaining = max(w.injury_weeks_remaining - 1, 0)
			# A good physio sometimes speeds a recovery along by an extra week.
			if w.injury_weeks_remaining > 0 and randf() < Staff.get_extra_heal_chance():
				w.injury_weeks_remaining -= 1
			# (Phase 106) ...and so does a generous medical budget (Budgets).
			if w.injury_weeks_remaining > 0 and randf() < Budgets.get_extra_heal_chance():
				w.injury_weeks_remaining -= 1
			if w.injury_weeks_remaining == 0:
				w.is_injured = false
				w.injury_name = ""
				w.injury_part = ""
		w.contract_weeks_remaining = max(w.contract_weeks_remaining - 1, 0)
		_update_morale(w)

	Contracts.weekly_update()
	Gimmicks.weekly_update()
	Personas.weekly_update()
	Relationships.weekly_update()
	Promises.weekly_update()
	Requests.weekly_update()
	Staff.weekly_update()
	Training.weekly_language_courses()   # (phase 64)
	Brands.weekly_update()               # (phase 65) GMs: the Anonymous GM's memos
	Storylines.weekly_update()
	Factions.weekly_update()
	Development.weekly_update()
	Finances.weekly_update()
	Merch.weekly_update()         # (phase 107) the online store's week
	Boardroom.weekly_update()
	FanSegments.weekly_update()   # the fan segments drift, miss you when you're off air, and read the buzz online
	Ratings.weekly_update()       # last week's TV ratings, and the battles with rivals on the same night
	Rivals.weekly_update()
	Bidding.weekly_update()       # rivals court wrestlers whose deals are running out
	TalentMarket.weekly_update()  # (phase 99) shortlist alerts and work visas coming through
	Internet.weekly_update()      # what the dirt sheets and the fans make of the week
	Social.weekly_update()        # ...and whether a wrestler goes online and causes trouble
	Discipline.weekly_update()    # ...and whether backstage friction boils over into a brawl
	Inbox.weekly_update()


## Weekly mood of one wrestler: morale slowly settles back towards a neutral
## 60, and a healthy wrestler who hasn't been booked in 8 weeks starts to feel
## buried and loses 2 a week. (Wins and title wins raise morale elsewhere -
## see MatchEngine and Title.award_to().)
func _update_morale(w: Wrestler) -> void:
	if w.morale > 60:
		w.morale -= 1
	elif w.morale < 60:
		w.morale += 1
	# Talent Relations sometimes smooths things over.
	if w.morale < 60 and randf() < Staff.get_morale_boost_chance() * 0.5:
		w.morale += 2
	# (Phase 94) A lower-carder has a longer fuse (LockerRoom.get_idle_limit). (2026-10-12) Through LockerRoom.is_idle_too_long, which
	# also spares anyone resting - a wrestler the physio has rested isn't being buried.
	if LockerRoom.is_idle_too_long(w):
		w.morale = maxi(w.morale - int(round(2.0 * Staff.get_neglect_multiplier())), 0)
	# The locker room feels it when the promotion is losing money - a respected Locker Room Leader softens the blow (see LockerRoom).
	# (2026-10-12) Only down to LockerRoom.DEBT_MORALE_FLOOR: debt worries people, it doesn't on its own make them walk out.
	if finances != null and finances.balance < 0 and w.morale > LockerRoom.DEBT_MORALE_FLOOR:
		w.morale = maxi(w.morale - int(round(2.0 * LockerRoom.get_slump_relief_multiplier())), LockerRoom.DEBT_MORALE_FLOOR)
	# (Phase 106) The travel and comfort budget: a good hotel helps, a bad one grates (Budgets).
	if finances != null:
		w.morale = clampi(w.morale + Budgets.roll_travel_morale(), 0, 100)


## Returns the current date as a two-line UK-style display string,
## e.g. "14 March\n2026" (day month, then year on its own line).
func get_date_string() -> String:
	return "%d %s\n%d" % [current_day, MONTH_NAMES[current_month - 1], current_year]


## Returns a one-line UK-style date string N weeks from today, e.g.
## "14 March 2026" - used for things like contract expiry dates, without
## actually changing the real current date (works on local copies).
func get_date_after_weeks(weeks: int) -> String:
	var day: int = current_day + (weeks * 7)
	var month: int = current_month
	var year: int = current_year

	while day > DAYS_PER_MONTH:
		day -= DAYS_PER_MONTH
		month += 1
		if month > 12:
			month = 1
			year += 1

	return "%d %s %d" % [day, MONTH_NAMES[month - 1], year]


## Same calculation as get_date_after_weeks(), but returned as a compact
## DD/MM/YY string, e.g. "18/12/26" - used for table columns where space
## is tight, like contract expiry.
func get_date_after_weeks_short(weeks: int) -> String:
	var day: int = current_day + (weeks * 7)
	var month: int = current_month
	var year: int = current_year

	while day > DAYS_PER_MONTH:
		day -= DAYS_PER_MONTH
		month += 1
		if month > 12:
			month = 1
			year += 1

	return "%02d/%02d/%02d" % [day, month, year % 100]


## Returns the current date as an absolute day count since EPOCH_YEAR -
## a simple number useful for arithmetic (like "how many days has this
## title reign lasted"), rather than string manipulation.
func get_total_days_elapsed() -> int:
	return (current_year - EPOCH_YEAR) * 360 + (current_month - 1) * DAYS_PER_MONTH + (current_day - 1)


## Returns the current month and year, e.g. "August 2026" - used when
## recording when something (like a title reign) started.
func get_month_year_string() -> String:
	return "%s %d" % [MONTH_NAMES[current_month - 1], current_year]


## Reverse of get_total_days_elapsed() - converts an absolute day count
## back into a display date, e.g. "14 March 2026". Used for showing when
## a scheduled show will happen. Negative day counts (before 1 January of EPOCH_YEAR - the backdated
## history a new game starts with, phase 63) round down, so day -1 is 30 December of the year before.
func get_date_from_total_days(total_days: int) -> String:
	var year: int = EPOCH_YEAR + floori(total_days / 360.0)
	var remaining: int = posmod(total_days, 360)
	@warning_ignore("integer_division")
	var month: int = remaining / DAYS_PER_MONTH + 1
	var day: int = remaining % DAYS_PER_MONTH + 1
	return "%d %s %d" % [day, MONTH_NAMES[month - 1], year]


## The month and year a day count falls in, e.g. "August 2025" - the get_month_year_string() of any day, past or future (phase 63).
func get_month_year_from_total_days(total_days: int) -> String:
	var remaining: int = posmod(total_days, 360)
	@warning_ignore("integer_division")
	return "%s %d" % [MONTH_NAMES[remaining / DAYS_PER_MONTH], EPOCH_YEAR + floori(total_days / 360.0)]


## Returns which weekday a given absolute day count falls on, e.g.
## "Monday". Used for recurring shows tied to a specific day of the week.
func get_weekday_name(total_days: int) -> String:
	var index: int = total_days % 7
	if index < 0:
		index += 7
	return WEEKDAY_NAMES[index]


## Forward version of get_date_from_total_days() - converts a specific
## year/month/day into an absolute day count, for when the player picks
## an exact date (e.g. scheduling a one-off show).
func get_total_days_from_date(year: int, month: int, day: int) -> int:
	return (year - EPOCH_YEAR) * 360 + (month - 1) * DAYS_PER_MONTH + (day - 1)


## Returns the absolute day count of the next occurrence of the given
## weekday (by index into WEEKDAY_NAMES) on or after today - used to seed
## the first episode of a recurring weekly show.
func get_next_weekday_total_days(weekday_index: int) -> int:
	var today: int = get_total_days_elapsed()
	var today_weekday: int = today % 7
	var offset: int = (weekday_index - today_weekday + 7) % 7
	return today + offset
