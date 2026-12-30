extends RefCounted
class_name Rivals

## THE RIVAL PROMOTIONS - pure logic, no UI. GameState.rivals holds a handful of promotions (Rival resources), each with
## a roster (the wrestlers in GameState.other_wrestlers whose `employer` is its name), a fan base, a show quality, a
## weekly TV show, and money. They are alive:
## - WEEKLY (from GameState._process_new_week, after Ratings): show quality drifts towards how strong the roster is,
##   momentum fades, and the fan base follows the momentum and the quality.
## - MONTHLY: money rises or falls with the fan base and momentum; a rival with a lot of fans for a while moves up a tier
##   (and one with few slips down); a small one that stays broke folds (its wrestlers become free agents - a chance for
##   you) and, some months later, a new promotion launches; a rival short of talent recruits new faces.
## - THEY TAKE PART IN: the ratings (Ratings), the fight for talent (Bidding), and Lifecycle.sign_elsewhere (free agents
##   who leave your pool go to the rival that wants them).
## The wrestlers a rival employs live and age like everyone elsewhere (Lifecycle). (Phase 120) How big a roster it wants, how its people are used
## and feel, who leaves and who it signs instead is RivalLife.
## - THEIR SHOWS (phase 56): every week's TV show (from Ratings.weekly_update, once its rating is known) and a monthly flagship
##   (monthly_update) are simulated as a compact card of 3-5 matches from its own roster (run_show) and kept on Rival.recent_shows
##   for the Rivals screen's inspection view. A card is flavour worked out from the promotion's show quality and its wrestlers:
##   it never changes their records; only a flagship's reception nudges the rival's momentum.
## - THEIR PAST (phase 63): a starting rival is backdated (backdate) - founded years ago, with a year of past flagships on its
##   record (Rival.flagship_history, which every new flagship also joins).
## - (Phase 76) THEIR TITLES AND PEOPLE: each rival has a World championship, and a National or Global one a Television championship too
##   (Rival.titles - ensure_titles crowns them). A flagship's main event is a World title defence against the top contender, and a
##   Television title is defended on the undercard (since phase 104 every title is - see _build_card); the challenger winning is a title
##   change, the old reign archived. Their shows now move their wrestlers: flagship winners gain FLAGSHIP_WIN_POP_MIN-MAX popularity, and
##   anyone who loses LOSS_STREAK_SLIP times in a row slips (Rival.loss_streaks). A 4-star match gets the dirt sheets talking; World
##   title changes and 4.75-star classics are "Around the World" bulletins in your Inbox. (Their cards were flavour before; now the
##   results stick - only popularity changes, nobody is added to or removed from GameState.other_wrestlers.)
## - (Phase 104, a chat request: "Rivals' wrestlers don't improve, get injured or have storylines. Rivals have one weekly show, no tag
##   belts, and TV deals that are only a network name") THE WIDER WORLD:
##   * TELEVISION: a rival has up to three weekly shows (Rival.tv_shows - TV_LINEUP by tier, or a database's own list): its main show, a
##     second one and a development show, each a real deal with a network (a fee per episode and an end date). Every show is rated and
##     carded each week (run_weekly) and fights your shows on its own night; when a deal runs out the network judges the show's running
##     rating (review_tv): a renewal (dearer when it did well), worse terms, a move to another network, its own streaming service, or -
##     a weak extra show - cancellation. The fees feed its money (against what its tier usually earns from TV). Growing a tier adds a
##     show, shrinking cancels one. The main shows split the roster between them (_show_pools); the development show gets the bottom.
##   * TAG TITLES AND TEAMS: a National or Global rival (or a database's tag belt) has a tag title, defended by its tag teams
##     (Rival.tag_teams, formed and broken up by ensure_tag_teams). Every title is now defended somewhere (_title_match), not just two.
##   * INJURIES: everyone on a rival card risks an injury (INJURY_CHANCE, Medical.pick_injury - the same injuries as yours); it heals a
##     week at a time (weekly_update). An injured champion out for VACATE_INJURY_WEEKS or more gives the belt up.
##   * IMPROVEMENT: every month a rival's wrestlers train (train_roster) - more for the young and for a bigger promotion - so a prospect
##     elsewhere grows into a star you may want to sign; a breakout makes the dirt sheets.
##   * STORYLINES: each rival runs a few (STORYLINE_CAP) - a Feud between two of its people or a Title Chase for its top title. They
##     build heat on its weekly shows and pay off at a flagship (the payoff is the title match for a chase), then end.
##   Undercard matches are now between people of the same gender.

const TIER_RANK: Dictionary = {"Independent": 0, "Regional": 1, "National": 2, "Global": 3}
const RANK_TIER: Array[String] = ["Independent", "Regional", "National", "Global"]
## (Phase 120) Matches on a card, by tier: a full roster needs fuller shows ([fewest, most] on a weekly show, then a flagship's).
const WEEKLY_MATCHES: Dictionary = {"Global": [6, 8], "National": [5, 7], "Regional": [5, 6], "Independent": [4, 5]}
const FLAGSHIP_MATCHES: Dictionary = {"Global": 10, "National": 9, "Regional": 7, "Independent": 6}
## The share of the roster whose average is its strength (get_strength): the best eight of the thirty a Global rival used to have.
const STRENGTH_SHARE: float = 0.27
## Roughly what a rival of each tier takes in a month (its money moves by a fraction of this).
const MONTHLY_BASE: Dictionary = {"Global": 1200000, "National": 150000, "Regional": 24000, "Independent": 3000}
const POP_OFFSET: Dictionary = {"Global": 12, "National": 4, "Regional": 0, "Independent": -10}
const START_FAN: Dictionary = {"Global": 80, "National": 62, "Regional": 42, "Independent": 26}
const RIVAL_COUNT: int = 5
const LOG_KEPT: int = 12
const RISE_FAN_BASE: float = 78.0
const FALL_FAN_BASE: float = 22.0
const STREAK_TO_CHANGE: int = 3
## A rival can only fold after being around this long, and after this many broke months in a row.
const FOLD_AFTER_DAYS: int = 180
const FOLD_AFTER_BROKE_MONTHS: int = 2
## Names for promotions that launch after another folds: "<first> <second>".
const NAME_FIRST: Array[String] = ["Iron", "Steel", "Rebel", "Thunder", "Crimson", "Northern", "Southern", "Golden", "Silver", "Midnight", "Frontier", "Harbor"]
const NAME_SECOND: Array[String] = ["City Wrestling", "Pro Wrestling", "Championship Wrestling", "Wrestling Alliance", "Wrestling Federation", "Combat League"]
## Rival show cards kept on Rival.recent_shows, by kind. (Phase 104: 8 weekly cards - up to three shows a week.)
const WEEKLY_KEPT: int = 8
const FLAGSHIPS_KEPT: int = 2
## Names for a rival's weekly show ("<abbreviation> <name>") and its monthly flagship; each rival keeps its own (picked from its name).
const WEEKLY_NAMES: Array[String] = ["Uproar", "Fallout", "Collision", "Showdown", "Riot", "Voltage", "Aftershock", "Rampage"]
const FLAGSHIP_NAMES: Array[String] = ["Final Stand", "Clash of Titans", "Night of Legends", "Anarchy Rules", "Breaking Point", "No Surrender", "Supremacy", "Hard Justice"]
## Pay-per-view buys a flagship of each tier's rating base draws per base point (see Ratings.BASE): a Global show sells ~100-250k.
const BUYS_PER_BASE: float = 45000.0
## Phase 63 - a starting rival's past: how many years ago it was founded, by tier (a big promotion has been around longer), and
## how many past flagships (one a month, the most recent last) it starts with on its record.
const FOUNDED_YEARS_AGO: Dictionary = {"Global": [20, 45], "National": [8, 25], "Regional": [3, 15], "Independent": [1, 8]}
const PAST_FLAGSHIPS: int = 12
const FLAGSHIP_HISTORY_KEPT: int = 24
## Phase 76 - titles and worker progression (see the notes at the top).
const TWO_TITLE_TIERS: Array[String] = ["National", "Global"]
const TITLE_HISTORY_KEPT: int = 10
const FLAGSHIP_WIN_POP_MIN: int = 1
const FLAGSHIP_WIN_POP_MAX: int = 3
const LOSS_STREAK_SLIP: int = 3
const STANDOUT_STARS: float = 4.0
const CLASSIC_STARS: float = 4.75

## Phase 104 - television (see the notes at the top). The weekly shows a rival of each tier runs, by kind: its rating and its fee are
## its tier's (Ratings.BASE, Finances "tv_fee") times SHOW_RATING_FACTOR / SHOW_FEE_FACTOR.
const TV_LINEUP: Dictionary = {"Global": ["main", "second", "development"], "National": ["main", "development"], "Regional": ["main"], "Independent": ["main"]}
const SHOW_RATING_FACTOR: Dictionary = {"main": 1.0, "second": 0.85, "development": 0.45}
const SHOW_FEE_FACTOR: Dictionary = {"main": 1.0, "second": 0.8, "development": 0.35}
const DEVELOPMENT_NAMES: Array[String] = ["Next", "Rising", "Proving Ground", "Breakthrough", "Future Shock", "Uprising"]
## A show no network carries is on the promotion's own app, for a sliver of a fee.
const STREAMING: String = "Own streaming service"
const STREAMING_FEE_FACTOR: float = 0.15
## A deal runs DEAL_MONTHS (a starting one has anything up to the maximum left). At its end the network compares the show's running
## rating with what its tier and kind should draw: RENEW_RATIO or better renews (the fee follows the ratio), SURVIVE_RATIO or better
## renews on worse terms (SURVIVE_FEE), anything less loses the deal.
const DEAL_MONTHS: Array[int] = [12, 36]
const RENEW_RATIO: float = 0.95
const SURVIVE_RATIO: float = 0.75
const SURVIVE_FEE: float = 0.85
## Losing a deal: half the time another network picks the show up (MOVE_FEE of the fee), otherwise it goes to streaming.
const MOVE_CHANCE: float = 0.5
const MOVE_FEE: float = 0.7
## How much of the difference between its TV fees and what its tier usually earns from TV reaches its cash each month (the tier's
## MONTHLY_BASE already counts an ordinary TV income).
const TV_CASH_SHARE: float = 0.5
const WEEKS_PER_MONTH: float = 52.0 / 12.0

## Phase 104 - injuries: the chance per wrestler per match (yours are around 1-2% before risk factors), and how long a champion can be
## out before the belt is vacated.
const INJURY_CHANCE: float = 0.012
const VACATE_INJURY_WEEKS: int = 6

## Phase 104 - improvement: training sessions a month by tier (a bigger promotion has better coaching), each landing at
## TRAINING_LAND x the youth factor. A young wrestler crossing BREAKOUT_ABILITY is news.
const TRAINING_SESSIONS: Dictionary = {"Global": 4, "National": 3, "Regional": 2, "Independent": 2}
const TRAINING_LAND: float = 0.55
const BREAKOUT_ABILITY: float = 65.0
const BREAKOUT_MAX_AGE: int = 27

## Phase 104 - storylines: how many a rival runs at once, the heat a payoff needs (or the days it may run before it must pay off),
## the shortest a feud can be, and when one that never paid off is dropped.
const STORYLINE_CAP: Dictionary = {"Global": 3, "National": 2, "Regional": 2, "Independent": 1}
const PAYOFF_HEAT: float = 45.0
const PAYOFF_MIN_DAYS: int = 21
const PAYOFF_DUE_DAYS: int = 60
const STORYLINE_MAX_DAYS: int = 120
const HEAT_PER_MATCH: float = 12.0
## A storyline match rates up to STORY_STAR_BONUS better at full heat (a payoff PAYOFF_STAR_BONUS more).
const STORY_STAR_BONUS: float = 0.5
const PAYOFF_STAR_BONUS: float = 0.25
const BUILD_CHANCE_WEEKLY: float = 0.7

## Phase 104 - tag teams: how many teams a rival keeps per tag title, and their names ("<first> <second>").
const TEAMS_PER_TAG_TITLE: int = 3
const TEAM_FIRST: Array[String] = ["The", "Team", "The Original", "The New", "The Dirty", "The Wild"]
const TEAM_SECOND: Array[String] = ["Outlaws", "Vipers", "Headhunters", "Strikers", "Renegades", "Wolves", "Hooligans", "Titans", "Sentinels",
	"Mavericks", "Brawlers", "Specialists", "Ghosts", "Ravens", "Rockets", "Bruisers", "Saints", "Sinners", "Highlanders", "Cobras"]


# --- Setting up ---------------------------------------------------------------------------------

## A new game's rivals: one a tier above you (if there is one), two your size and two smaller, each with a
## roster of its own. The first has its show on the same night as your first TV deal, so you meet it at once.
## `mod_name`'s rivals.json (if it has one) overrides name/tier/color for each slot, in file order - threaded
## INTO make_rival's construction rather than renamed afterwards: a wrestler's `employer` is set the moment
## they're recruited (see recruit_new), so a post-hoc rename would orphan that rival's whole roster.
static func create_rivals(mod_name: String = "") -> void:
	GameState.rivals = []
	var player_rank: int = int(TIER_RANK.get(GameState.promotion.tier, 1))
	var ranks: Array[int] = [mini(player_rank + 1, 3), player_rank, player_rank, maxi(player_rank - 1, 0), maxi(player_rank - 1, 0)]
	var names: Array[String] = Lifecycle.RIVALS.duplicate()
	names.erase(GameState.promotion.promotion_name)
	names.shuffle()
	var colors: Array[Color] = PromotionPresets.CUSTOM_COLORS.duplicate()
	colors.shuffle()
	var first_night: int = -1
	if GameState.finances != null and not GameState.finances.tv_deals.is_empty():
		first_night = int(GameState.finances.tv_deals[0]["weekday"])
	# (Phase 101) A database with promotions.json: EVERY one of its promotions but yours is a rival (no RIVAL_COUNT cap), each built as
	# that entry describes it (Importer.get_rival_setup) - its rivals.json, if any, is not used.
	var entries: Array[Dictionary] = Importer.get_rival_entries(mod_name, GameState.promotion) if mod_name != "" else ([] as Array[Dictionary])
	if not entries.is_empty():
		for entry in entries:
			var setup: Dictionary = Importer.get_rival_setup(entry, mod_name)
			var rival: Rival = make_rival(String(setup["name"]), String(setup["tier"]), setup["color"], -1, setup)
			backdate(rival)
			_settle_in(rival)
			GameState.rivals.append(rival)
		return
	var overrides: Array[Dictionary] = Importer.get_rival_overrides(mod_name) if mod_name != "" else ([] as Array[Dictionary])
	for i in range(mini(RIVAL_COUNT, names.size())):
		var rival_name: String = names[i]
		var tier: String = RANK_TIER[ranks[i]]
		var color: Color = colors[i % colors.size()]
		var override: Dictionary = overrides[i] if i < overrides.size() else {}
		if not override.is_empty():
			var override_name: String = String(override.get("name", "")).strip_edges()
			if override_name != "":
				rival_name = override_name
			if Promotion.TIERS.has(String(override.get("tier", ""))):
				tier = String(override["tier"])
			if Color.html_is_valid(String(override.get("color", ""))):
				color = Color(String(override["color"]))
		var rival: Rival = make_rival(rival_name, tier, color, first_night if i == 0 else -1)
		if not override.is_empty():
			Importer.apply_rival_extras(override, rival, mod_name)
			_sync_tv_to_primary(rival)
		backdate(rival)
		_settle_in(rival)
		GameState.rivals.append(rival)


## (Phase 104) A new rival's champions, tag teams and first storylines, so it isn't empty until its first flagship.
static func _settle_in(rival: Rival) -> void:
	ensure_titles(rival)
	update_storylines(rival)


## (Phase 104) A rivals.json override can move the main show's night after the line-up was built: the main show follows it.
static func _sync_tv_to_primary(rival: Rival) -> void:
	if rival.tv_shows.is_empty():
		return
	rival.tv_shows[0]["weekday"] = rival.tv_weekday


## One new rival with its roster (`night` -1: a random weeknight). (Phase 101) `setup` (a database promotion - Importer.get_rival_setup)
## sets its identity before anyone is recruited: "abbreviation", "home_region", "tv_weekday", "weekly_show", "flagship", "network",
## "women_only", "titles" ([{"name", "division"}]) and "logo" (PNG bytes); any it leaves out are made up as usual.
static func make_rival(rival_name: String, tier: String, color: Color, night: int = -1, setup: Dictionary = {}) -> Rival:
	var rival := Rival.new()
	rival.rival_name = rival_name
	rival.abbreviation = String(setup.get("abbreviation", "")) if String(setup.get("abbreviation", "")) != "" else Promotion.make_abbreviation(rival_name)
	rival.color = color
	rival.tier = tier
	# (Phase 95) Most rivals are based in your part of the world (so they fight you for it); some anywhere on the map.
	var regions: Array = Market.get_group_regions(Market.get_home_region()) if randf() < 0.7 else Market.REGIONS.keys()
	rival.home_region = String(regions[randi() % regions.size()])
	if Market.normalize_region(String(setup.get("home_region", ""))) != "":
		rival.home_region = Market.normalize_region(String(setup["home_region"]))
	rival.tv_weekday = night if night >= 0 else randi_range(0, 5)
	if int(setup.get("tv_weekday", -1)) >= 0:
		rival.tv_weekday = int(setup["tv_weekday"])
	rival.weekly_show_name = String(setup.get("weekly_show", ""))
	rival.flagship_name = String(setup.get("flagship", ""))
	rival.flagship_month = int(setup.get("flagship_month", 0))
	if rival.flagship_name != "" and (rival.flagship_month < 1 or rival.flagship_month > 12):
		rival.flagship_month = absi(rival.rival_name.hash()) % 12 + 1
	rival.network = String(setup.get("network", ""))
	rival.women_only = bool(setup.get("women_only", false))
	rival.description = String(setup.get("description", ""))
	if setup.get("logo", null) is PackedByteArray:
		rival.logo_png = setup["logo"]
	for title_spec in setup.get("titles", []):
		var title: Dictionary = _new_title(String(title_spec["name"]))
		title["division"] = String(title_spec.get("division", Divisions.MEN))
		# (Phase 104) A database's tag belt.
		if bool(title_spec.get("tag", false)):
			title["tag"] = true
			title["members"] = []
		rival.titles.append(title)
	rival.custom_titles = not rival.titles.is_empty()
	rival.fan_base = clampf(float(START_FAN[tier]) + randf_range(-8.0, 8.0), 8.0, 95.0)
	rival.quality = clampf(45.0 + randf_range(-8.0, 8.0) + (TIER_RANK[tier] - 1) * 5.0, 10.0, 90.0)
	rival.cash = int(float(MONTHLY_BASE[tier]) * randf_range(4.0, 8.0))
	rival.founded_day = GameState.get_total_days_elapsed()
	# (Phase 120) A full roster for its size, shaped into a pyramid like yours (a big roster isn't all main-eventers), with a women's division.
	RivalLife.ensure_plan(rival)
	var size: int = rival.roster_goal + randi_range(-3, 1)
	var women: int = 0 if rival.women_only else Divisions.get_starting_women(size, tier)
	recruit_new(rival, women, "Female")
	recruit_new(rival, size - women, "" if women == 0 else "Male")
	WrestlerGenerator.shape_card(get_roster(rival), tier)
	for w in get_roster(rival):
		w.salary_per_show = RivalLife.get_wage(rival, w)
	# (Phase 104) Its weekly shows, each with a TV deal (a database's own list - "tv_shows" - or its tier's usual line-up).
	_setup_tv(rival, setup.get("tv_shows", []))
	return rival


## Phase 63: gives a STARTING rival a past, so the world doesn't look born on 1 January 2026 - a founding date years back
## (FOUNDED_YEARS_AGO by tier; never before 1970) and a record of its last PAST_FLAGSHIPS monthly flagships, the latest two also
## kept as full cards on recent_shows for the Rivals screen. The cards are built from today's roster with no side effects (no
## momentum, no log). The FOLD_AFTER_DAYS grace therefore only protects promotions launched during the game.
static func backdate(rival: Rival) -> void:
	var today: int = GameState.get_total_days_elapsed()
	var span: Array = FOUNDED_YEARS_AGO.get(rival.tier, [2, 10])
	var years: int = mini(randi_range(int(span[0]), int(span[1])), GameState.EPOCH_YEAR - 1970)
	rival.founded_day = today - years * 360 - randi_range(0, 359)
	rival.flagship_history = []
	var months: int = mini(PAST_FLAGSHIPS, floori((today - rival.founded_day) / 30.0))
	for i in range(months, 0, -1):
		# The first of each past month (today is the 1st of January of the first year).
		var card: Dictionary = _build_card(rival, "flagship", today - i * GameState.DAYS_PER_MONTH)
		if card.is_empty():
			continue
		_record_flagship(rival, card)
		if i <= FLAGSHIPS_KEPT:
			rival.recent_shows.append(card)
	_trim_shows(rival)
	add_log(rival, "Founded in %d; %s on record." % [get_founded_year(rival), UITheme.plural(rival.flagship_history.size(), "flagship")])


## The year it was founded.
static func get_founded_year(rival: Rival) -> int:
	return GameState.EPOCH_YEAR + floori(rival.founded_day / 360.0)


## Adds a flagship card's summary to the rival's flagship record, keeping the newest FLAGSHIP_HISTORY_KEPT.
static func _record_flagship(rival: Rival, card: Dictionary) -> void:
	rival.flagship_history.append({
		"day": card["day"], "date": card["date"], "show_name": card["show_name"], "stars": card["stars"],
		"buys": int(card.get("buys", 0)), "headline": card["headline"],
	})
	while rival.flagship_history.size() > FLAGSHIP_HISTORY_KEPT:
		rival.flagship_history.pop_front()


## Signs `count` new faces (unknown wrestlers) to a rival: of one gender if asked, and (phase 120) in an age range.
static func recruit_new(rival: Rival, count: int, gender: String = "", ages: Array = [20, 40]) -> void:
	# (Phase 101) A women's promotion signs women; one based outside the USA mostly signs locals (Market.get_local_bank).
	var local_bank: String = Market.get_local_bank(rival.home_region)
	for i in range(count):
		var bank: String = local_bank if local_bank != "" and randf() < WrestlerGenerator.LOCAL_SHARE else ""
		var w: Wrestler = WrestlerGenerator.generate_wrestler([], int(ages[0]), int(ages[1]), "Female" if rival.women_only else gender, bank)
		w.popularity = clampi(w.popularity + int(POP_OFFSET[rival.tier]) + randi_range(-6, 6), 5, 95)
		FreeAgency._make_name_unique(w, [] as Array[Wrestler])
		w.employer = rival.rival_name
		w.contract_weeks_remaining = randi_range(20, 150)
		# (Phase 99) Some are only on a handshake deal - approachable at any time (Bidding.is_poachable), as on your own roster.
		w.contract_type = "Verbal" if randf() < Lifecycle.VERBAL_DEAL_SHARE else "Written"
		w.salary_per_show = RivalLife.get_wage(rival, w)
		w.opinion_of_you = randi_range(42, 58)
		w.last_match_day = GameState.get_total_days_elapsed() - randi_range(0, 13)
		GameState.other_wrestlers.append(w)


# --- Reading -------------------------------------------------------------------------------------

static func get_active() -> Array[Rival]:
	var active: Array[Rival] = []
	for rival in GameState.rivals:
		if not rival.folded:
			active.append(rival)
	return active


static func find(rival_name: String) -> Rival:
	for rival in GameState.rivals:
		if rival.rival_name == rival_name:
			return rival
	return null


## The wrestlers working for a rival.
static func get_roster(rival: Rival) -> Array[Wrestler]:
	var roster: Array[Wrestler] = []
	for w in GameState.other_wrestlers:
		if w.employer == rival.rival_name:
			roster.append(w)
	return roster


static func get_top_stars(rival: Rival, count: int = 3) -> Array[Wrestler]:
	var roster: Array[Wrestler] = get_roster(rival)
	roster.sort_custom(func(a: Wrestler, b: Wrestler): return a.popularity > b.popularity)
	var top: Array[Wrestler] = []
	top.assign(roster.slice(0, count))
	return top


## How strong the roster is, 0-100: its best people's ability and popularity (STRENGTH_SHARE of the roster, at least eight).
static func get_strength(rival: Rival) -> float:
	var values: Array[float] = []
	for w in get_roster(rival):
		values.append(w.get_overall_rating() * 0.5 + w.popularity * 0.5)
	if values.is_empty():
		return 30.0
	values.sort()
	values.reverse()
	var total: float = 0.0
	var count: int = mini(values.size(), maxi(int(round(values.size() * STRENGTH_SHARE)), 8))
	for i in range(count):
		total += values[i]
	return total / count


static func get_target_size(rival: Rival) -> int:
	RivalLife.ensure_plan(rival)
	return rival.roster_goal


static func get_monthly_base(rival: Rival) -> int:
	return int(MONTHLY_BASE[rival.tier])


## "Rising", "Steady" or "Falling", from the momentum.
static func get_trend_word(rival: Rival) -> String:
	if rival.momentum >= 4.0:
		return "Rising"
	if rival.momentum <= -4.0:
		return "Falling"
	return "Steady"


## The rival a free agent or a released wrestler signs with: any rival that has room, favouring the bigger, better-known ones. "" when
## none has room. (After phase 104 - a chat request to look into rival rosters growing: a full rival used to be only less likely, so the
## free-agent pool's monthly turnover - about ten people - kept landing on rivals whatever their size, and five generated rivals grew
## from 92 target places to 256 wrestlers in two years. Now a rival at get_target_size + ROSTER_SLACK signs nobody from here; see
## Lifecycle.sign_elsewhere for where they go instead, and trim_roster for a rival already over.)
const ROSTER_SLACK: int = 2


static func pick_employer() -> String:
	var options: Array[Rival] = []
	for rival in get_active():
		if get_roster(rival).size() < get_target_size(rival) + ROSTER_SLACK:
			options.append(rival)
	if options.is_empty():
		return ""
	var weights: Array[float] = []
	var total: float = 0.0
	for rival in options:
		var weight: float = 10.0 + rival.fan_base
		weights.append(weight)
		total += weight
	var roll: float = randf() * total
	for i in range(options.size()):
		roll -= weights[i]
		if roll <= 0.0:
			return options[i].rival_name
	return options[0].rival_name


static func add_log(rival: Rival, text: String) -> void:
	rival.log.append({"date": GameState.get_date_from_total_days(GameState.get_total_days_elapsed()), "text": text})
	while rival.log.size() > LOG_KEPT:
		rival.log.pop_front()


# --- Their shows (phase 56) ---------------------------------------------------------------------------

## A rival's weekly show or flagship name: fixed per promotion (picked from its name), so its show keeps the same name every week.
## (Phase 102) `day` (a flagship's): a database flagship is its big show of the year - its name only in Rival.flagship_month, a generated
## "<abbreviation> <name>" the other months. NO_DAY = the named flagship (the profile's headings). (A day before the game began is negative
## - backdated history - so "no day" can't be -1.)
const NO_DAY: int = -1000000


static func get_show_name(rival: Rival, kind: String, day: int = NO_DAY) -> String:
	var pick: int = absi(rival.rival_name.hash())
	# (Phase 101) A database promotion's real show names.
	if kind == "flagship" and rival.flagship_name != "":
		if day == NO_DAY or rival.flagship_month <= 0 or _month_of(day) == rival.flagship_month:
			return rival.flagship_name
		return "%s %s" % [rival.abbreviation, FLAGSHIP_NAMES[(pick + _month_of(day)) % FLAGSHIP_NAMES.size()]]
	if kind != "flagship" and rival.weekly_show_name != "":
		return rival.weekly_show_name
	if kind == "flagship":
		return FLAGSHIP_NAMES[pick % FLAGSHIP_NAMES.size()]
	return "%s %s" % [rival.abbreviation, WEEKLY_NAMES[pick % WEEKLY_NAMES.size()]]


## The month (1-12) of a total-days day.
static func _month_of(day: int) -> int:
	return posmod(floori(day / float(GameState.DAYS_PER_MONTH)), 12) + 1


## Its kept show cards, newest first.
static func get_recent_shows(rival: Rival) -> Array[Dictionary]:
	var cards: Array[Dictionary] = rival.recent_shows.duplicate()
	cards.reverse()
	return cards


## Simulates one of a rival's shows as a compact card and keeps it on Rival.recent_shows. `kind` is "weekly" (pass its TV `rating` and -
## phase 104 - which of its weekly shows, `show_index` into get_tv_shows; see run_weekly) or "flagship" (its pay-per-view buys are worked
## out here, and a hit or a flop nudges its momentum and is logged). Returns the card, or {} if the roster is too thin to run one.
static func run_show(rival: Rival, kind: String, rating: float = 0.0, show_index: int = 0) -> Dictionary:
	# (Phase 76) Crown whoever needs crowning, then build the card with its title matches, and let the results stick (_apply_card).
	ensure_titles(rival)
	var card: Dictionary = _build_card(rival, kind, GameState.get_total_days_elapsed(), true, show_index)
	if card.is_empty():
		return {}
	_apply_card(rival, card)
	if kind == "flagship":
		var stars: float = float(card["stars"])
		if stars >= 3.75:
			rival.momentum = clampf(rival.momentum + 2.0, -30.0, 30.0)
		elif stars < 2.5:
			rival.momentum = clampf(rival.momentum - 2.0, -30.0, 30.0)
		add_log(rival, "Ran %s (%s buys): %s." % [card["show_name"], UITheme.number(int(card["buys"])), card["headline"]])
		_record_flagship(rival, card)
	else:
		card["rating"] = rating
	rival.recent_shows.append(card)
	_trim_shows(rival)
	return card


## (Phase 104) How often a title is defended: at a flagship the top title always is (the main event) and each other FLAGSHIP_DEFENCE of
## the time; a weekly show defends at most one, each title WEEKLY_DEFENCE of the time. How much a main event rates above the undercard.
const FLAGSHIP_DEFENCE: float = 0.6
const WEEKLY_DEFENCE: float = 0.18
const MAIN_EVENT_LIFT: float = 0.3


## The card of one of a rival's shows on `day`, with no side effects (run_show applies those; backdate uses it for past flagships):
## a flagship's buys are worked out here. {} if the roster is too thin to run one. `live` (a real show, not backdated history) books its
## title matches and storylines. (Phase 104) A weekly show draws only on its share of the roster (_show_pools - `show_index` says which
## show); a flagship on everyone. The main event is the top title (a flagship), the hottest storyline (a weekly show) or the two most
## popular people left; the undercard pairs people of the same gender.
static func _build_card(rival: Rival, kind: String, day: int, live: bool = false, show_index: int = 0) -> Dictionary:
	var available: Array[Wrestler] = []
	for w in get_roster(rival):
		if not w.is_injured and (not live or RivalLife.is_available(rival, w)):
			available.append(w)
	if available.size() < 2:
		return {}
	available.sort_custom(func(a: Wrestler, b: Wrestler): return a.popularity > b.popularity)
	var flagship: bool = kind == "flagship"
	var show_name: String = get_show_name(rival, kind, day)
	var show_kind: String = "flagship" if flagship else "main"
	if not flagship:
		var shows: Array[Dictionary] = get_tv_shows(rival)
		var index: int = clampi(show_index, 0, shows.size() - 1)
		show_name = String(shows[index]["name"])
		show_kind = String(shows[index]["kind"])
		available = _show_pools(rival, available)[index]
		if available.size() < 2:
			return {}
	var span: Array = WEEKLY_MATCHES.get(rival.tier, [4, 5])
	var wanted: int = int(FLAGSHIP_MATCHES.get(rival.tier, 6)) if flagship else randi_range(int(span[0]), int(span[1]))
	var used: Array[Wrestler] = []
	var matches: Array[Dictionary] = []
	var main_event: Dictionary = {}
	if live:
		for i in range(rival.titles.size()):
			if not flagship and not matches.is_empty():
				break
			var chance: float = (1.0 if i == 0 else FLAGSHIP_DEFENCE) if flagship else WEEKLY_DEFENCE
			if randf() >= chance:
				continue
			var title_match: Dictionary = _title_match(rival, rival.titles[i], available, used, flagship)
			if title_match.is_empty():
				continue
			if flagship and i == 0:
				main_event = title_match
			else:
				matches.append(title_match)
		# Storylines: a feud's payoff at a flagship once it is ready, otherwise a match that builds it. (A Title Chase's payoff is its
		# title match above.)
		for story in rival.storylines:
			var story_match: Dictionary = _story_match(rival, story, available, used, flagship, day)
			if story_match.is_empty():
				continue
			if not flagship and main_event.is_empty() and String(story["kind"]) == "Feud":
				main_event = story_match
			else:
				matches.append(story_match)
	if main_event.is_empty():
		var top: Array[Wrestler] = _unused(available, used)
		if not top.is_empty():
			# (Phase 120) One of the top few leads, not always the same person - the rest are the most popular who could face them.
			var lead: Wrestler = top[0] if flagship else top[randi() % mini(top.size(), 5)]
			var same: Array[Wrestler] = top.filter(func(w: Wrestler) -> bool: return w != lead and w.is_female() == lead.is_female()).slice(0, 7)
			if not flagship:
				same.shuffle()
			same.push_front(lead)
			var size: int = 4 if same.size() >= 4 and available.size() >= 10 and randf() < 0.2 else 2
			if same.size() >= size:
				var people: Array[Wrestler] = []
				people.assign(same.slice(0, size))
				used.append_array(people)
				main_event = _card_match(rival, "Tag Team" if size == 4 else "Singles", people, true)
	if main_event.is_empty():
		if matches.is_empty():
			return {}
		main_event = matches.pop_back()
	if not bool(main_event.get("main_event", false)):
		main_event["main_event"] = true
		main_event["stars"] = snappedf(clampf(float(main_event["stars"]) + MAIN_EVENT_LIFT, 0.5, 5.0), 0.25)
	var pool: Array[Wrestler] = _unused(available, used)
	pool.shuffle()
	if live:
		# (Phase 120) Whoever has the best case for a match is booked first (the pool is popped from the back) - scored once, then sorted.
		var scored: Array = pool.map(func(w: Wrestler) -> Array: return [RivalLife.get_booking_case(rival, w), w])
		scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		pool.assign(scored.map(func(entry: Array) -> Wrestler: return entry[1]).slice(maxi(scored.size() - wanted * 4, 0)))
	while matches.size() < wanted - 1 and pool.size() >= 2:
		var first: Wrestler = pool.pop_back()
		var same: Array[Wrestler] = pool.filter(func(w: Wrestler) -> bool: return w.is_female() == first.is_female())
		if same.is_empty():
			continue
		var roll: float = randf()
		var format: String = "Singles"
		var size: int = 2
		if roll < 0.2 and same.size() >= 3:
			format = "Tag Team"
			size = 4
		elif roll < 0.35 and same.size() >= 2:
			format = "Triple Threat"
			size = 3
		var people: Array[Wrestler] = [first]
		for i in range(size - 1):
			people.append(same[i])
			pool.erase(same[i])
		matches.append(_card_match(rival, format, people, false))
	matches.append(main_event)

	var total: float = 0.0
	for card_match in matches:
		total += float(card_match["stars"])
	var stars: float = snappedf(total / matches.size(), 0.01)
	var card: Dictionary = {
		"day": day, "date": GameState.get_date_from_total_days(day), "kind": kind, "show_name": show_name, "show_kind": show_kind,
		"stars": stars, "headline": describe_result(matches[-1]) + " in the main event", "matches": matches,
	}
	if flagship:
		card["buys"] = int(Ratings.get_base(rival.tier) * BUYS_PER_BASE * (0.5 + rival.fan_base / 100.0) * (0.6 + stars / 5.0) * randf_range(0.9, 1.1))
	return card


## The people in `available` not yet booked on this card (`used`), in the same order.
static func _unused(available: Array[Wrestler], used: Array[Wrestler]) -> Array[Wrestler]:
	return available.filter(func(w: Wrestler) -> bool: return not used.has(w))


## (Phase 104) A title match for `title` from the people on this show, or {} if it can't be made (the champion isn't here, or nobody fit
## to challenge is free). A singles title's challenger holds no other belt and fits its division: at a flagship the chase's challenger
## (the payoff of a Title Chase) or the top contender, on a weekly show one of the top few. A tag title: the champions against another of
## the rival's teams (at a flagship the most popular).
static func _title_match(rival: Rival, title: Dictionary, available: Array[Wrestler], used: Array[Wrestler], flagship: bool) -> Dictionary:
	var holder: String = String(title["holder"])
	var match_data: Dictionary = {}
	var booked: Array[Wrestler] = []
	if bool(title.get("tag", false)):
		var champions: Array[Wrestler] = _team_people(title.get("members", []), available, used)
		if holder != "" and champions.size() < 2:
			return {}
		var teams: Array = []
		for team in rival.tag_teams:
			if String(team["name"]) == holder:
				continue
			var people: Array[Wrestler] = _team_people(team["members"], available, used)
			if people.size() == 2 and fits_title(title, people[0]) and fits_title(title, people[1]) \
					and not _holds_a_title(rival, people[0].wrestler_name) and not _holds_a_title(rival, people[1].wrestler_name):
				teams.append(people)
		teams.sort_custom(func(a: Array, b: Array) -> bool: return a[0].popularity + a[1].popularity > b[0].popularity + b[1].popularity)
		var sides: Array = []
		if holder != "":
			if teams.is_empty():
				return {}
			sides = [champions, teams[0] if flagship else teams[randi() % teams.size()]]
		elif teams.size() >= 2:
			sides = [teams[0], teams[1]]
		else:
			return {}
		for side in sides:
			booked.append_array(side)
		match_data = _sides_match(rival, "Tag Team", sides, false)
	else:
		var champion: Wrestler = _find_in(available, holder)
		if holder != "" and (champion == null or used.has(champion)):
			return {}
		var contenders: Array[Wrestler] = []
		for w in available:
			if w != champion and not used.has(w) and fits_title(title, w) and not _holds_a_title(rival, w.wrestler_name):
				contenders.append(w)
		if champion != null:
			booked.append(champion)
		var chase: Dictionary = _find_story(rival, "Title Chase", String(title["name"]))
		var chaser: Wrestler = null
		if flagship and champion != null and not chase.is_empty():
			chaser = _find_in(contenders, String(chase["people"][1]))
		if chaser != null:
			booked.append(chaser)
		elif flagship or champion == null:
			for w in contenders:
				if booked.size() >= 2:
					break
				booked.append(w)
		elif not contenders.is_empty():
			booked.append(contenders[randi() % mini(contenders.size(), 5)])
		if booked.size() < 2:
			return {}
		match_data = _card_match(rival, "Singles", booked, false)
		if chaser != null:
			_mark_story(match_data, chase, true)
	match_data["title"] = String(title["name"])
	used.append_array(booked)
	return match_data


## The two members of a team who are on this show and not yet booked (fewer than two if they aren't both free).
static func _team_people(members: Array, available: Array[Wrestler], used: Array[Wrestler]) -> Array[Wrestler]:
	var people: Array[Wrestler] = []
	for member_name in members:
		var w: Wrestler = _find_in(available, String(member_name))
		if w != null and not used.has(w):
			people.append(w)
	return people


## (Phase 104) A storyline's match on this card, or {} (its people aren't both here and free, or it sits this one out). A Feud's two
## people face each other - its payoff at a flagship once it has run PAYOFF_MIN_DAYS with PAYOFF_HEAT heat (or PAYOFF_DUE_DAYS whatever
## the heat); a Title Chase is built by the challenger beating someone else (the champion is saved for the payoff, the title match).
static func _story_match(rival: Rival, story: Dictionary, available: Array[Wrestler], used: Array[Wrestler], flagship: bool, day: int) -> Dictionary:
	var people: Array = story["people"]
	var age: int = day - int(story["since_day"])
	if String(story["kind"]) == "Title Chase":
		if flagship:
			return {}
		var challenger: Wrestler = _find_in(available, String(people[1]))
		if challenger == null or used.has(challenger) or randf() >= BUILD_CHANCE_WEEKLY:
			return {}
		var opponents: Array[Wrestler] = _unused(available, used).filter(func(w: Wrestler) -> bool:
			return w != challenger and w.wrestler_name != String(people[0]) and w.is_female() == challenger.is_female())
		if opponents.is_empty():
			return {}
		var opponent: Wrestler = opponents[randi() % mini(opponents.size(), 6)]
		used.append_array([challenger, opponent])
		var build: Dictionary = _sides_match(rival, "Singles", [[challenger], [opponent]], false, 0, 0.8)
		_mark_story(build, story, false)
		return build
	var a: Wrestler = _find_in(available, String(people[0]))
	var b: Wrestler = _find_in(available, String(people[1]))
	if a == null or b == null or used.has(a) or used.has(b):
		return {}
	var payoff: bool = flagship and age >= PAYOFF_MIN_DAYS and (float(story["heat"]) >= PAYOFF_HEAT or age >= PAYOFF_DUE_DAYS)
	if not payoff and randf() >= (0.35 if flagship else BUILD_CHANCE_WEEKLY):
		return {}
	used.append_array([a, b])
	var feud_match: Dictionary = _card_match(rival, "Singles", [a, b], false)
	_mark_story(feud_match, story, payoff)
	return feud_match


## Marks a card match as part of a storyline (and whether it is the payoff), with its heat's lift to the rating.
static func _mark_story(match_data: Dictionary, story: Dictionary, payoff: bool) -> void:
	match_data["storyline"] = String(story["kind"])
	match_data["story"] = String(story["id"])
	match_data["payoff"] = payoff
	var lift: float = float(story["heat"]) / 100.0 * STORY_STAR_BONUS + (PAYOFF_STAR_BONUS if payoff else 0.0)
	match_data["stars"] = snappedf(clampf(float(match_data["stars"]) + lift, 0.5, 5.0), 0.25)


static func _find_in(people: Array[Wrestler], wrestler_name: String) -> Wrestler:
	if wrestler_name == "":
		return null
	for w in people:
		if w.wrestler_name == wrestler_name:
			return w
	return null


# --- Titles and worker progression (phase 76) ------------------------------------------------------------------------

## Gives a rival its championships if it has none (World; plus Television for a National or Global promotion - one it grows into is added
## then), vacates any whose champion no longer works there, and crowns a vacant one's first champion from the roster (the most popular for
## the World title, the next available for the Television one). Safe to call any time.
## (Phase 104) A National or Global promotion also gets a tag title (a database's own tag belts come from its promotions.json), and its
## teams are kept up (ensure_tag_teams); a tag title is vacated when its team breaks up, and a vacant one goes to the most popular team.
static func ensure_titles(rival: Rival) -> void:
	if rival.titles.is_empty():
		rival.titles.append(_new_title("%s World Championship" % rival.rival_name))
	if rival.titles.size() < 2 and TWO_TITLE_TIERS.has(rival.tier) and not rival.custom_titles:
		rival.titles.append(_new_title("%s Television Championship" % rival.abbreviation))
	if TWO_TITLE_TIERS.has(rival.tier) and not rival.custom_titles and not rival.titles.any(func(t: Dictionary) -> bool: return bool(t.get("tag", false))):
		var tag_title: Dictionary = _new_title("%s Tag Team Championship" % rival.abbreviation)
		tag_title["tag"] = true
		tag_title["members"] = []
		rival.titles.append(tag_title)
	ensure_tag_teams(rival)
	var roster: Array[Wrestler] = get_roster(rival)
	roster.sort_custom(func(a: Wrestler, b: Wrestler): return a.popularity > b.popularity)
	for title in rival.titles:
		var holder: String = String(title["holder"])
		if bool(title.get("tag", false)):
			var members: Array = title.get("members", [])
			var doubled: bool = members.any(func(n) -> bool: return _holds_a_singles_title(rival, String(n)))
			if holder != "" and (_find_team(rival, holder).is_empty() or doubled):
				_end_reign(title)
				title["holder"] = ""
				title["members"] = []
				add_log(rival, "The %s was vacated: %s split up." % [title["name"], holder])
			continue
		if holder != "" and _find_in(roster, holder) == null:
			_end_reign(title)
			title["holder"] = ""
			add_log(rival, "The %s was vacated: %s left." % [title["name"], holder])
		# (Phase 102) A champion of the wrong division (before card title matches checked it) gives the belt up.
		elif holder != "" and not fits_title(title, _find_in(roster, holder)):
			_end_reign(title)
			title["holder"] = ""
	# (Phase 101) A database title says its division: a women's belt goes to a woman, a men's to a man (an older title has no division
	# and anyone may hold it).
	for title in rival.titles:
		if String(title["holder"]) != "":
			continue
		if bool(title.get("tag", false)):
			var best: Dictionary = {}
			var best_popularity: int = -1
			for team in rival.tag_teams:
				var a: Wrestler = _find_in(roster, String(team["members"][0]))
				var b: Wrestler = _find_in(roster, String(team["members"][1]))
				if a == null or b == null or not fits_title(title, a) or not fits_title(title, b) or a.is_injured or b.is_injured:
					continue
				# (Nobody holds two belts: a team with a champion in it - singles or the other tag title - waits.)
				if _holds_a_title(rival, a.wrestler_name) or _holds_a_title(rival, b.wrestler_name):
					continue
				if a.popularity + b.popularity > best_popularity:
					best = team
					best_popularity = a.popularity + b.popularity
			if not best.is_empty():
				title["holder"] = String(best["name"])
				title["members"] = (best["members"] as Array).duplicate()
				title["since_day"] = GameState.get_total_days_elapsed()
				title["defences"] = 0
			continue
		for w in roster:
			if not fits_title(title, w) or w.is_injured:
				continue
			if not _holds_a_title(rival, w.wrestler_name):
				title["holder"] = w.wrestler_name
				title["since_day"] = GameState.get_total_days_elapsed()
				title["defences"] = 0
				break


## (Phase 104) Keeps a rival's tag teams: a team with a member gone is broken up, and each tag title gets up to TEAMS_PER_TAG_TITLE teams
## that fit its division, paired from people outside the top three who hold no singles belt and aren't in a team (neighbours in
## popularity, of the same gender). A rival with no tag title keeps no teams.
static func ensure_tag_teams(rival: Rival) -> void:
	var roster: Array[Wrestler] = get_roster(rival)
	var kept: Array[Dictionary] = []
	var teamed: Array[String] = []
	for team in rival.tag_teams:
		var members: Array = team["members"]
		if members.size() == 2 and _find_in(roster, String(members[0])) != null and _find_in(roster, String(members[1])) != null:
			kept.append(team)
			teamed.append_array([String(members[0]), String(members[1])])
	var tag_titles: Array = rival.titles.filter(func(t: Dictionary) -> bool: return bool(t.get("tag", false)))
	if tag_titles.is_empty():
		rival.tag_teams = []
		return
	roster.sort_custom(func(a: Wrestler, b: Wrestler): return a.popularity > b.popularity)
	for title in tag_titles:
		var fitting: int = 0
		for team in kept:
			var a: Wrestler = _find_in(roster, String(team["members"][0]))
			var b: Wrestler = _find_in(roster, String(team["members"][1]))
			if fits_title(title, a) and fits_title(title, b):
				fitting += 1
		var candidates: Array[Wrestler] = []
		for w in roster.slice(3):
			if not teamed.has(w.wrestler_name) and fits_title(title, w) and not _holds_a_singles_title(rival, w.wrestler_name):
				candidates.append(w)
		while fitting < TEAMS_PER_TAG_TITLE and candidates.size() >= 2:
			var first: Wrestler = candidates.pop_front()
			var partner: Wrestler = null
			for w in candidates:
				if w.is_female() == first.is_female():
					partner = w
					break
			if partner == null:
				continue
			candidates.erase(partner)
			var team_name: String = _make_team_name(rival, kept)
			kept.append({"name": team_name, "members": [first.wrestler_name, partner.wrestler_name]})
			teamed.append_array([first.wrestler_name, partner.wrestler_name])
			fitting += 1
			add_log(rival, "%s and %s formed a tag team: %s." % [first.wrestler_name, partner.wrestler_name, team_name])
	rival.tag_teams = kept


## A team name no other team of this rival has ("<TEAM_FIRST> <TEAM_SECOND>").
static func _make_team_name(rival: Rival, teams: Array[Dictionary]) -> String:
	var taken: Array[String] = []
	for team in teams:
		taken.append(String(team["name"]))
	for attempt in range(40):
		var candidate: String = "%s %s" % [TEAM_FIRST[randi() % TEAM_FIRST.size()], TEAM_SECOND[randi() % TEAM_SECOND.size()]]
		if not taken.has(candidate):
			return candidate
	return "Team %d" % (teams.size() + 1)


## A rival's tag team by name, or {}.
static func _find_team(rival: Rival, team_name: String) -> Dictionary:
	for team in rival.tag_teams:
		if String(team["name"]) == team_name:
			return team
	return {}


## The team two people make up (in either order), or {}.
static func _find_team_of(rival: Rival, names: Array) -> Dictionary:
	if names.size() != 2:
		return {}
	for team in rival.tag_teams:
		var members: Array = team["members"]
		if members.has(String(names[0])) and members.has(String(names[1])):
			return team
	return {}


## (Phase 102) Whether `w` may hold `title`: a women's title takes a woman, a men's title a man; a title with no division (older saves,
## generated rivals) or an Open one takes anybody.
static func fits_title(title: Dictionary, w: Wrestler) -> bool:
	var division: String = String(title.get("division", ""))
	if division == Divisions.WOMEN:
		return w.is_female()
	if division == Divisions.MEN:
		return not w.is_female()
	return true


static func _new_title(title_name: String) -> Dictionary:
	return {"name": title_name, "holder": "", "since_day": -1, "defences": 0, "history": []}


## Whether they hold any of the rival's titles - (phase 104) a tag title's "members" included.
static func _holds_a_title(rival: Rival, wrestler_name: String) -> bool:
	for title in rival.titles:
		if String(title["holder"]) == wrestler_name or (title.get("members", []) as Array).has(wrestler_name):
			return true
	return false


static func _holds_a_singles_title(rival: Rival, wrestler_name: String) -> bool:
	for title in rival.titles:
		if not bool(title.get("tag", false)) and String(title["holder"]) == wrestler_name:
			return true
	return false


## (Phase 104) The titles they hold (singles and tag), by name - for the profile pages.
static func get_titles_held(rival: Rival, wrestler_name: String) -> Array[String]:
	var held: Array[String] = []
	for title in rival.titles:
		if String(title["holder"]) == wrestler_name or (title.get("members", []) as Array).has(wrestler_name):
			held.append(String(title["name"]))
	return held


static func find_title(rival: Rival, title_name: String) -> Dictionary:
	for title in rival.titles:
		if String(title["name"]) == title_name:
			return title
	return {}


## Files the current reign in the title's history (the newest TITLE_HISTORY_KEPT).
static func _end_reign(title: Dictionary) -> void:
	if String(title["holder"]) == "":
		return
	var history: Array = title["history"]
	history.append({"holder": title["holder"], "from_day": int(title["since_day"]), "to_day": GameState.get_total_days_elapsed(), "defences": int(title["defences"])})
	while history.size() > TITLE_HISTORY_KEPT:
		history.pop_front()


## A run card's results stick: title matches defend or change titles, flagship winners gain popularity, losing streaks cost it, and the big
## moments make the news (see the notes at the top). (Phase 104) Storyline matches add heat and a payoff ends its storyline, and anyone
## on the card may be injured (_injure).
static func _apply_card(rival: Rival, card: Dictionary) -> void:
	var by_name: Dictionary = {}
	for w in get_roster(rival):
		by_name[w.wrestler_name] = w
	var flagship: bool = card["kind"] == "flagship"
	var hurt: Array[Wrestler] = []
	var card_size: float = maxf(float((card["matches"] as Array).size() - 1), 1.0)
	for card_match in card["matches"]:
		# (Phase 120) How high on the card this is, for how its people feel about it (a title match is never a slight).
		var spot: float = float((card["matches"] as Array).find(card_match)) / card_size
		if card_match.has("title") or card_match.has("story"):
			spot = maxf(spot, 0.75)
		var sides: Array = card_match["sides"]
		var winner_side: int = int(card_match["winner_side"])
		for i in range(sides.size()):
			for wrestler_name in sides[i]:
				var w: Wrestler = by_name.get(wrestler_name)
				if w == null:
					continue
				RivalLife.note_match(rival, w, spot)
				if i == winner_side:
					rival.loss_streaks.erase(wrestler_name)
					if flagship:
						w.popularity = clampi(w.popularity + randi_range(FLAGSHIP_WIN_POP_MIN, FLAGSHIP_WIN_POP_MAX), 0, 100)
				else:
					var streak: int = int(rival.loss_streaks.get(wrestler_name, 0)) + 1
					rival.loss_streaks[wrestler_name] = streak
					if streak >= LOSS_STREAK_SLIP:
						w.popularity = clampi(w.popularity - randi_range(1, 2), 0, 100)
				if not w.is_injured and randf() < INJURY_CHANCE * Medical.get_body_injury_multiplier(w) * RivalLife.get_strain(rival, w):
					hurt.append(w)
		if card_match.has("title"):
			_settle_title(rival, card, card_match)
		if card_match.has("story"):
			_advance_story(rival, card, card_match, by_name)
		var stars: float = float(card_match["stars"])
		if stars >= STANDOUT_STARS:
			var who: String = " and ".join(PackedStringArray(sides.map(func(side): return " & ".join(PackedStringArray(side)))))
			Internet.add_post("dirt", "Ringside Report", "Around the World: %s tore the house down at %s's %s (%s)." % [who, rival.rival_name, card["show_name"], MatchEngine.format_star_rating(stars)], rival.rival_name, 0)
			if stars >= CLASSIC_STARS:
				Inbox.post("Around the World", "A classic at %s" % rival.rival_name,
					"%s had a match people will talk about for years at %s: %s (%s)." % [who, card["show_name"], describe_result(card_match), MatchEngine.format_star_rating(stars)],
					"res://ui/screens/rivals_screen.tscn", "classic:%s:%d" % [rival.rival_name, int(card["day"])])
	# (Injuries are settled after the results, so a title changes hands before its champion is hurt.)
	for w in hurt:
		_injure(rival, w, card)
	# (Keep the loss streaks to people still on the roster.)
	for streak_name in rival.loss_streaks.keys():
		if not by_name.has(streak_name):
			rival.loss_streaks.erase(streak_name)


## A title match on a rival's card: a successful defence, or - the challenger won - a new champion (the old reign archived). A World title
## changing hands is an Around the World bulletin. (Phase 104) A tag title's champions are a team: its name is the holder.
static func _settle_title(rival: Rival, card: Dictionary, card_match: Dictionary) -> void:
	var title: Dictionary = find_title(rival, String(card_match["title"]))
	if title.is_empty():
		return
	var winners: Array = card_match["sides"][int(card_match["winner_side"])]
	var holder: String = String(title["holder"])
	var members: Array = title.get("members", [])
	var tag: bool = bool(title.get("tag", false))
	if holder != "" and (winners.has(holder) or (tag and not members.is_empty() and winners.has(members[0]))):
		title["defences"] = int(title["defences"]) + 1
		card_match["result_note"] = "retained the %s" % title["name"]
		return
	var new_holder: String = String(winners[0])
	if tag:
		var team: Dictionary = _find_team_of(rival, winners)
		new_holder = String(team["name"]) if not team.is_empty() else " & ".join(PackedStringArray(winners))
		title["members"] = winners.duplicate()
	_end_reign(title)
	title["holder"] = new_holder
	title["since_day"] = int(card["day"])
	title["defences"] = 0
	card_match["result_note"] = "won the %s" % title["name"]
	add_log(rival, "%s won the %s%s." % [new_holder, title["name"], (" from %s" % holder) if holder != "" else ""])
	if rival.titles.find(title) == 0:
		Inbox.post("Around the World", "New %s champion" % rival.rival_name,
			"%s is the new %s%s at %s." % [new_holder, title["name"], (", beating %s" % holder) if holder != "" else "", card["show_name"]],
			"res://ui/screens/rivals_screen.tscn", "rival_title:%s:%d" % [rival.rival_name, int(card["day"])])
		Internet.add_post("dirt", "Pin Fall Weekly", "Around the World: %s has a new World champion - %s%s." % [rival.rival_name, new_holder, (", who dethroned %s" % holder) if holder != "" else ""], rival.rival_name, 0)


## One match on a rival's card: the sides (a tag team pairs the best with the least popular), a winner (the more popular side two times
## in three) and a star rating from the promotion's show quality and the wrestlers' ability, a little better in the main event.
static func _card_match(rival: Rival, format: String, people: Array[Wrestler], main_event: bool) -> Dictionary:
	var side_people: Array = []
	if format == "Tag Team":
		side_people = [[people[0], people[3]], [people[1], people[2]]]
	else:
		for w in people:
			side_people.append([w])
	return _sides_match(rival, format, side_people, main_event)


## (Phase 104) A card match from sides already made up (`side_people`: an Array of Arrays of Wrestlers - a tag team stays together).
## `favour` (a side index) wins `favour_chance` of the time instead of the more popular side winning 65%.
static func _sides_match(rival: Rival, format: String, side_people: Array, main_event: bool, favour: int = -1, favour_chance: float = 0.65) -> Dictionary:
	var people_count: int = 0
	for side in side_people:
		people_count += (side as Array).size()
	var sides: Array = []
	var favourite: int = 0
	var best_popularity: float = -1.0
	var ability: float = 0.0
	for i in range(side_people.size()):
		var names: Array[String] = []
		var popularity: float = 0.0
		for w: Wrestler in side_people[i]:
			names.append(w.wrestler_name)
			popularity += w.popularity
			ability += w.get_overall_rating()
		sides.append(names)
		popularity /= float(side_people[i].size())
		if popularity > best_popularity:
			best_popularity = popularity
			favourite = i
	ability /= float(people_count)
	if favour >= 0:
		favourite = favour
	var winner: int = favourite
	if randf() >= favour_chance:
		winner = (favourite + randi_range(1, sides.size() - 1)) % sides.size()
	var base: float = 1.4 + rival.quality / 100.0 * 3.2
	var stars: float = base + (ability - 60.0) / 40.0 + randf_range(-0.6, 0.6) + (0.3 if main_event else 0.0)
	return {"format": format, "sides": sides, "winner_side": winner, "stars": snappedf(clampf(stars, 0.5, 5.0), 0.25), "main_event": main_event}


# --- Television (phase 104) -------------------------------------------------------------------------------------

## Its weekly shows (Rival.tv_shows), the main show first. An older save's rival - with only tv_weekday / network / weekly_show_name -
## gets its tier's line-up the first time anyone asks, its old show kept as the main one.
static func get_tv_shows(rival: Rival) -> Array[Dictionary]:
	if rival.tv_shows.is_empty():
		_setup_tv(rival, [])
	return rival.tv_shows


## Builds its TV line-up: a database's shows (`specs`: [{"name", "weekday", "network", "development"}], at most three - the first is the
## main show, the second a second show, the third a development show unless it says otherwise), or its tier's TV_LINEUP with made-up
## names and networks (the main show keeps any name, night and network it already has). Each deal has anything up to DEAL_MONTHS left.
static func _setup_tv(rival: Rival, specs: Array) -> void:
	rival.tv_shows = []
	var kinds: Array[String] = ["main", "second", "development"]
	if not specs.is_empty():
		for i in range(mini(specs.size(), 3)):
			var spec: Dictionary = specs[i]
			var kind: String = "development" if bool(spec.get("development", false)) and i > 0 else kinds[i]
			var weekday: int = int(spec.get("weekday", -1))
			if weekday < 0 or weekday > 6 or not get_shows_on(rival, weekday).is_empty():
				weekday = rival.tv_weekday if i == 0 else _free_weekday(rival)
			var network: String = String(spec.get("network", ""))
			rival.tv_shows.append(_new_tv_show(rival, String(spec["name"]), weekday, network if network != "" else _pick_network(rival), kind))
	else:
		var lineup: Array = TV_LINEUP.get(rival.tier, ["main"])
		for i in range(lineup.size()):
			var kind: String = String(lineup[i])
			if i == 0:
				rival.tv_shows.append(_new_tv_show(rival, get_show_name(rival, "weekly"), rival.tv_weekday, rival.network if rival.network != "" else _pick_network(rival), kind))
			else:
				rival.tv_shows.append(_new_tv_show(rival, _extra_show_name(rival, kind, i), _free_weekday(rival), _pick_network(rival), kind))
	_sync_primary(rival)


static func _new_tv_show(rival: Rival, show_name: String, weekday: int, network: String, kind: String) -> Dictionary:
	return {
		"name": show_name, "weekday": weekday, "network": network, "kind": kind, "fee": _fair_fee(rival, kind, network),
		"ends_day": GameState.get_total_days_elapsed() + randi_range(1, DEAL_MONTHS[1]) * GameState.DAYS_PER_MONTH, "rating": 0.0, "avg": 0.0,
	}


## What a network pays it an episode for a show of this kind: its tier's TV fee (Finances) x SHOW_FEE_FACTOR, more for a bigger fan base
## (x0.7 at none, x1.3 at 100), rounded to $100 - and a sliver of that on its own streaming service.
static func _fair_fee(rival: Rival, kind: String, network: String) -> int:
	var fee: float = float(Finances.get_tier(rival.tier)["tv_fee"]) * float(SHOW_FEE_FACTOR.get(kind, 1.0)) * (0.7 + rival.fan_base / 100.0 * 0.6) * randf_range(0.9, 1.1)
	if network == STREAMING:
		fee *= STREAMING_FEE_FACTOR
	return maxi(int(round(fee / 100.0)) * 100, 100)


## A name for an extra show: "<abbreviation> <a weekly name>" for a second show, "<abbreviation> <a development name>" for a development one.
static func _extra_show_name(rival: Rival, kind: String, index: int) -> String:
	var pick: int = absi(rival.rival_name.hash())
	if kind == "development":
		return "%s %s" % [rival.abbreviation, DEVELOPMENT_NAMES[pick % DEVELOPMENT_NAMES.size()]]
	return "%s %s" % [rival.abbreviation, WEEKLY_NAMES[(pick + index * 3) % WEEKLY_NAMES.size()]]


## A night none of its shows airs on (Sunday last), or Monday if it somehow has all seven.
static func _free_weekday(rival: Rival) -> int:
	var free: Array[int] = []
	for day in range(6):
		if get_shows_on(rival, day).is_empty():
			free.append(day)
	return free[randi() % free.size()] if not free.is_empty() else 0


## A network for one of its shows (not `exclude`): any of this world's (Finances.get_networks); an Independent promotion streams its own.
static func _pick_network(rival: Rival, exclude: String = "") -> String:
	if rival.tier == "Independent":
		return STREAMING
	var options: Array[String] = []
	for network in Finances.get_networks():
		if network != exclude:
			options.append(network)
	return options[randi() % options.size()] if not options.is_empty() else STREAMING


## Keeps the older single-show fields (tv_weekday, network, weekly_show_name) in step with the main show, for the code that reads them.
static func _sync_primary(rival: Rival) -> void:
	if rival.tv_shows.is_empty():
		return
	rival.tv_weekday = int(rival.tv_shows[0]["weekday"])
	rival.network = String(rival.tv_shows[0]["network"])
	rival.weekly_show_name = String(rival.tv_shows[0]["name"])


## Its shows that air on `weekday` (0 = Monday).
static func get_shows_on(rival: Rival, weekday: int) -> Array[Dictionary]:
	var shows: Array[Dictionary] = []
	for show in rival.tv_shows:
		if int(show["weekday"]) == weekday:
			shows.append(show)
	return shows


## "Uproar, Mondays on Netflix".
static func describe_tv_show(show: Dictionary) -> String:
	return "%s, %ss on %s" % [show["name"], GameState.WEEKDAY_NAMES[int(show["weekday"])], show["network"]]


## Who works which weekly show (an Array of rosters, one per show, in get_tv_shows order), from `available` sorted by popularity: with a
## development show (and ten or more people) the bottom third goes there; the rest are dealt in turn across the main shows, so two main
## shows split the stars between them. Both people in a storyline work the show the first of them is on. A development show with fewer
## than four people borrows the bottom of the roster.
static func _show_pools(rival: Rival, available: Array[Wrestler]) -> Array:
	var shows: Array[Dictionary] = get_tv_shows(rival)
	var pools: Array = []
	var mains: Array[int] = []
	var developments: Array[int] = []
	for i in range(shows.size()):
		pools.append([] as Array[Wrestler])
		if String(shows[i]["kind"]) == "development":
			developments.append(i)
		else:
			mains.append(i)
	if mains.is_empty():
		mains.append(0)
		developments.erase(0)
	var cut: int = available.size() if developments.is_empty() or available.size() < 10 else int(ceil(available.size() * 0.67))
	for i in range(available.size()):
		var target: int = mains[i % mains.size()] if i < cut else developments[i % developments.size()]
		(pools[target] as Array[Wrestler]).append(available[i])
	for story in rival.storylines:
		var home: int = -1
		for i in range(pools.size()):
			if _find_in(pools[i], String(story["people"][0])) != null:
				home = i
				break
		if home < 0:
			continue
		for wrestler_name in story["people"]:
			for i in range(pools.size()):
				var w: Wrestler = _find_in(pools[i], String(wrestler_name))
				if w != null and i != home:
					(pools[i] as Array[Wrestler]).erase(w)
					(pools[home] as Array[Wrestler]).append(w)
	for i in developments:
		if (pools[i] as Array).size() < 4:
			(pools[i] as Array[Wrestler]).assign(available.slice(maxi(available.size() - 6, 0)))
	return pools


## A week of its television (from Ratings.weekly_update): every weekly show is rated - its rating (Ratings.rate_rival) x SHOW_RATING_FACTOR
## for its kind, with a little luck - into the show's running average, and carded (run_show). The main show's rating is the rival's
## (Rival.last_rating, the ratings chart's line). Returns what aired: [{"name", "weekday", "kind", "rating"}].
static func run_weekly(rival: Rival) -> Array[Dictionary]:
	var shows: Array[Dictionary] = get_tv_shows(rival)
	var base_rating: float = Ratings.rate_rival(rival)
	var aired: Array[Dictionary] = []
	for i in range(shows.size()):
		var show: Dictionary = shows[i]
		var rating: float = base_rating if i == 0 else snappedf(base_rating * float(SHOW_RATING_FACTOR.get(String(show["kind"]), 1.0)) * randf_range(0.92, 1.08), 0.01)
		show["rating"] = rating
		show["avg"] = rating if float(show.get("avg", 0.0)) <= 0.0 else snappedf(float(show["avg"]) * 0.75 + rating * 0.25, 0.01)
		run_show(rival, "weekly", rating, i)
		aired.append({"name": String(show["name"]), "weekday": int(show["weekday"]), "kind": String(show["kind"]), "rating": rating})
	rival.last_rating = float(shows[0]["rating"])
	return aired


## The 1st of the month: every deal that has run out is judged on the show's running rating against what its tier and kind should draw
## (see RENEW_RATIO and the notes at the top). Renewals, moves and drops are logged, and a National or Global promotion's lost deal or
## cancelled show is an Around the World bulletin. A show on its own streaming service gets a network's offer back half the time once
## it rates well.
static func review_tv(rival: Rival) -> void:
	var today: int = GameState.get_total_days_elapsed()
	var big: bool = int(TIER_RANK.get(rival.tier, 0)) >= 2
	for show in get_tv_shows(rival).duplicate():
		if int(show["ends_day"]) > today:
			continue
		var kind: String = String(show["kind"])
		var expected: float = Ratings.get_base(rival.tier) * float(SHOW_RATING_FACTOR.get(kind, 1.0))
		var running: float = float(show.get("avg", 0.0))
		var ratio: float = running / expected if running > 0.0 and expected > 0.0 else 1.0
		var network: String = String(show["network"])
		var months: int = randi_range(DEAL_MONTHS[0], DEAL_MONTHS[1])
		if network == STREAMING:
			var offer: String = _pick_network(rival)
			if ratio >= RENEW_RATIO and offer != STREAMING and randf() < 0.5:
				show["network"] = offer
				show["fee"] = _fair_fee(rival, kind, offer)
				add_log(rival, "%s picked up %s." % [offer, show["name"]])
				if big:
					Internet.add_post("dirt", "Pin Fall Weekly", "Around the World: %s has signed %s's %s." % [offer, rival.rival_name, show["name"]], rival.rival_name, 0)
			else:
				months = 12
		elif ratio >= RENEW_RATIO:
			show["fee"] = maxi(int(round(float(show["fee"]) * clampf(ratio, 1.0, 1.3) / 100.0)) * 100, 100)
			add_log(rival, "%s renewed %s for %s (%s an episode)." % [network, show["name"], UITheme.plural(months / 12, "year"), UITheme.money(int(show["fee"]))])
			if big:
				Internet.add_post("dirt", "Pin Fall Weekly", "Around the World: %s has renewed %s's %s for %s." % [network, rival.rival_name, show["name"], UITheme.plural(months / 12, "year")], rival.rival_name, 0)
		elif ratio >= SURVIVE_RATIO:
			months = 12
			show["fee"] = maxi(int(round(float(show["fee"]) * SURVIVE_FEE / 100.0)) * 100, 100)
			add_log(rival, "%s kept %s for a year, for less (%s an episode)." % [network, show["name"], UITheme.money(int(show["fee"]))])
		else:
			# (Phase 116) The night the network has just freed is offered to you.
			Finances.offer_dropped_slot(network, int(show["weekday"]), rival.rival_name)
			if kind != "main" and (ratio < 0.5 or not big):
				_cancel_show(rival, show, "%s dropped it" % network)
				continue
			var other: String = _pick_network(rival, network)
			var text: String
			if other != STREAMING and randf() < MOVE_CHANCE:
				show["network"] = other
				show["fee"] = maxi(int(round(float(show["fee"]) * MOVE_FEE / 100.0)) * 100, 100)
				text = "%s dropped %s; it has moved to %s for less." % [network, show["name"], other]
			else:
				show["network"] = STREAMING
				show["fee"] = _fair_fee(rival, kind, STREAMING)
				text = "%s dropped %s; it is on %s's own streaming service now." % [network, show["name"], rival.rival_name]
			add_log(rival, text)
			if big:
				Inbox.post("Around the World", "%s loses its TV deal" % show["name"], text + " A weaker rival is good news for your ratings.",
					"res://ui/screens/rivals_screen.tscn", "rival_tv:%s:%s:%d" % [rival.rival_name, show["name"], today])
		show["ends_day"] = today + months * GameState.DAYS_PER_MONTH
	_sync_primary(rival)


## Takes a weekly show off the air (its main show can't be: that goes to streaming instead). A National or Global promotion's is news.
static func _cancel_show(rival: Rival, show: Dictionary, reason: String) -> void:
	if rival.tv_shows.find(show) <= 0:
		show["network"] = STREAMING
		show["fee"] = _fair_fee(rival, String(show["kind"]), STREAMING)
		return
	rival.tv_shows.erase(show)
	add_log(rival, "Cancelled %s: %s." % [show["name"], reason])
	if int(TIER_RANK.get(rival.tier, 0)) >= 2:
		Inbox.post("Around the World", "%s is cancelled" % show["name"], "%s has cancelled %s (%s)." % [rival.rival_name, show["name"], reason],
			"res://ui/screens/rivals_screen.tscn", "rival_cancel:%s:%s" % [rival.rival_name, show["name"]])
	_sync_primary(rival)


## Its TV fees in a month.
static func get_monthly_tv_income(rival: Rival) -> int:
	var total: float = 0.0
	for show in get_tv_shows(rival):
		total += float(show["fee"])
	return int(total * WEEKS_PER_MONTH)


## What a promotion of its tier usually earns from TV in a month (its tier's line-up at the usual fees) - MONTHLY_BASE already counts
## that much, so only the difference moves its money.
static func get_expected_tv_income(rival: Rival) -> int:
	var total: float = 0.0
	for kind in TV_LINEUP.get(rival.tier, ["main"]):
		total += float(Finances.get_tier(rival.tier)["tv_fee"]) * float(SHOW_FEE_FACTOR.get(String(kind), 1.0))
	if rival.tier == "Independent":
		total *= STREAMING_FEE_FACTOR
	return int(total * WEEKS_PER_MONTH)


# --- Injuries (phase 104) ---------------------------------------------------------------------------------------

## Someone hurt on a rival's card: the same kind of injury yours suffer (Medical.pick_injury), logged; news if they are a star or a
## champion. A champion out VACATE_INJURY_WEEKS or more gives up the belt (a World title's is an Around the World bulletin), and a
## storyline they were in falls apart if they are out a month or more.
static func _injure(rival: Rival, w: Wrestler, card: Dictionary) -> void:
	var injury: Dictionary = Medical.pick_injury(w)
	Medical.apply_injury(w, injury)
	w.is_injured = true
	var weeks: int = w.injury_weeks_remaining
	add_log(rival, "%s was injured at %s: %s, out %s." % [w.wrestler_name, card["show_name"], String(injury["name"]).to_lower(), UITheme.plural(weeks, "week")])
	var held: Array[String] = get_titles_held(rival, w.wrestler_name)
	var star: bool = get_top_stars(rival, 5).has(w)
	if star or not held.is_empty():
		Internet.add_post("dirt", "Ringside Report", "Around the World: %s's %s is out for %s with a %s suffered at %s." % [rival.rival_name, w.wrestler_name, UITheme.plural(weeks, "week"), String(injury["name"]).to_lower(), card["show_name"]], rival.rival_name, 0)
	if weeks >= VACATE_INJURY_WEEKS:
		for title in rival.titles:
			if not held.has(String(title["name"])):
				continue
			var holder: String = String(title["holder"])
			_end_reign(title)
			title["holder"] = ""
			title["members"] = []
			add_log(rival, "The %s was vacated: %s is injured." % [title["name"], holder])
			if rival.titles.find(title) == 0:
				Inbox.post("Around the World", "%s's champion is hurt" % rival.rival_name,
					"%s has had to give up the %s: %s, out for %s." % [w.wrestler_name, title["name"], String(injury["name"]).to_lower(), UITheme.plural(weeks, "week")],
					"res://ui/screens/rivals_screen.tscn", "rival_vacate:%s:%d" % [rival.rival_name, GameState.get_total_days_elapsed()])
	if weeks >= 4:
		for story in rival.storylines.duplicate():
			if (story["people"] as Array).has(w.wrestler_name):
				rival.storylines.erase(story)
				add_log(rival, "%s's injury cut short %s." % [w.wrestler_name, _story_phrase(story)])


# --- Storylines (phase 104) -------------------------------------------------------------------------------------

## A storyline match has been run: it adds heat (more for a good match), and a payoff ends the storyline - the winners of a feud's
## payoff gain popularity and the losers lose a little; a hot one ending is news.
static func _advance_story(rival: Rival, card: Dictionary, card_match: Dictionary, by_name: Dictionary) -> void:
	var story: Dictionary = _find_story_by_id(rival, String(card_match["story"]))
	if story.is_empty():
		return
	story["heat"] = clampf(float(story["heat"]) + HEAT_PER_MATCH + (float(card_match["stars"]) - 2.5) * 6.0, 0.0, 100.0)
	story["matches"] = int(story["matches"]) + 1
	if not bool(card_match.get("payoff", false)):
		return
	var winners: Array = card_match["sides"][int(card_match["winner_side"])]
	var people: Array = story["people"]
	if String(story["kind"]) == "Feud":
		for wrestler_name in people:
			var w: Wrestler = by_name.get(String(wrestler_name))
			if w != null:
				w.popularity = clampi(w.popularity + (3 if winners.has(wrestler_name) else -1), 0, 100)
		var loser: String = String(people[1]) if winners.has(people[0]) else String(people[0])
		add_log(rival, "%s won the feud with %s at %s." % [String(winners[0]), loser, card["show_name"]])
	else:
		var won: bool = winners.has(people[1])
		add_log(rival, "%s's chase for the %s ended at %s: %s." % [people[1], story["title"], card["show_name"], "they won it" if won else "%s retained" % people[0]])
	if float(story["heat"]) >= 70.0:
		Internet.add_post("dirt", "Pin Fall Weekly", "Around the World: %s at %s came to a head at %s - %s." % [_story_phrase(story), rival.rival_name, card["show_name"], describe_result(card_match)], rival.rival_name, 0)
	rival.storylines.erase(story)


## "Feud: A vs B" / "Title Chase: B after A's World Championship".
static func describe_story(story: Dictionary) -> String:
	var people: Array = story["people"]
	if String(story["kind"]) == "Title Chase":
		return "Title Chase: %s after %s's %s" % [people[1], people[0], story["title"]]
	return "Feud: %s vs %s" % [people[0], people[1]]


## The same in a sentence (names keep their capitals): "the feud between A and B" / "B's chase for A's World Championship".
static func _story_phrase(story: Dictionary) -> String:
	var people: Array = story["people"]
	if String(story["kind"]) == "Title Chase":
		return "%s's chase for %s's %s" % [people[1], people[0], story["title"]]
	return "the feud between %s and %s" % [people[0], people[1]]


static func _find_story(rival: Rival, kind: String, title_name: String = "") -> Dictionary:
	for story in rival.storylines:
		if String(story["kind"]) == kind and (title_name == "" or String(story.get("title", "")) == title_name):
			return story
	return {}


static func _find_story_by_id(rival: Rival, id: String) -> Dictionary:
	for story in rival.storylines:
		if String(story["id"]) == id:
			return story
	return {}


## The 1st of the month: storylines whose people left, are badly hurt, lost the belt the chase was for, or that ran STORYLINE_MAX_DAYS
## without paying off are dropped; then new ones start up to STORYLINE_CAP - a Title Chase for its top singles title (its most popular
## free contender after the champion) and Feuds between two of its top dozen, close in popularity and of the same gender.
static func update_storylines(rival: Rival) -> void:
	var today: int = GameState.get_total_days_elapsed()
	var roster: Array[Wrestler] = get_roster(rival)
	for story in rival.storylines.duplicate():
		var people: Array = story["people"]
		var gone: bool = false
		for wrestler_name in people:
			var w: Wrestler = _find_in(roster, String(wrestler_name))
			if w == null or (w.is_injured and w.injury_weeks_remaining >= 4):
				gone = true
		if String(story["kind"]) == "Title Chase" and String(find_title(rival, String(story["title"])).get("holder", "")) != String(people[0]):
			gone = true
		if gone or today - int(story["since_day"]) > STORYLINE_MAX_DAYS:
			rival.storylines.erase(story)
			var phrase: String = _story_phrase(story)
			add_log(rival, "%s%s fizzled out." % [phrase.left(1).to_upper(), phrase.substr(1)])
	var cap: int = int(STORYLINE_CAP.get(rival.tier, 1))
	var busy: Array[String] = []
	for story in rival.storylines:
		for wrestler_name in story["people"]:
			busy.append(String(wrestler_name))
	roster.sort_custom(func(a: Wrestler, b: Wrestler): return a.popularity > b.popularity)
	var healthy: Array[Wrestler] = roster.filter(func(w: Wrestler) -> bool: return not w.is_injured)
	# A Title Chase for its top singles title.
	var top_title: Dictionary = {}
	for title in rival.titles:
		if not bool(title.get("tag", false)):
			top_title = title
			break
	if rival.storylines.size() < cap and not top_title.is_empty() and String(top_title["holder"]) != "" and _find_story(rival, "Title Chase", String(top_title["name"])).is_empty() and not busy.has(String(top_title["holder"])):
		for w in healthy:
			if w.wrestler_name != String(top_title["holder"]) and not busy.has(w.wrestler_name) and fits_title(top_title, w) and not _holds_a_title(rival, w.wrestler_name):
				_start_story(rival, "Title Chase", [String(top_title["holder"]), w.wrestler_name], String(top_title["name"]))
				busy.append_array([String(top_title["holder"]), w.wrestler_name])
				break
	# Feuds.
	for attempt in range(6):
		if rival.storylines.size() >= cap:
			break
		var pool: Array[Wrestler] = []
		for w in healthy.slice(0, 12):
			if not busy.has(w.wrestler_name) and not _holds_a_title(rival, w.wrestler_name):
				pool.append(w)
		if pool.size() < 2:
			break
		var first: Wrestler = pool[randi() % mini(pool.size(), 6)]
		var partner: Wrestler = null
		for w in pool:
			if w != first and w.is_female() == first.is_female() and (partner == null or absi(w.popularity - first.popularity) < absi(partner.popularity - first.popularity)):
				partner = w
		if partner == null:
			continue
		_start_story(rival, "Feud", [first.wrestler_name, partner.wrestler_name], "")
		busy.append_array([first.wrestler_name, partner.wrestler_name])


static func _start_story(rival: Rival, kind: String, people: Array, title_name: String) -> void:
	var today: int = GameState.get_total_days_elapsed()
	var story: Dictionary = {"id": "%d-%d" % [today, randi() % 1000000], "kind": kind, "people": people, "title": title_name, "since_day": today, "heat": 10.0, "matches": 0}
	rival.storylines.append(story)
	add_log(rival, "A new storyline: %s." % _story_phrase(story))


# --- Improvement (phase 104) ------------------------------------------------------------------------------------

## The 1st of the month: a rival's wrestlers train - TRAINING_SESSIONS by its tier, each landing TRAINING_LAND x a youth factor of the time
## and (like yours) harder against their build (Physique.get_gain_chance). Styles and the body only grow while they are below their
## potential; ring psychology always can. A young wrestler crossing BREAKOUT_ABILITY is a dirt-sheet story. (Aging still applies on their
## birthday, as for everyone.) One of yours there on loan isn't theirs to train.
static func train_roster(rival: Rival) -> void:
	var sessions: int = int(TRAINING_SESSIONS.get(rival.tier, 2))
	for w in get_roster(rival):
		if w.is_injured or w.loan_direction == "out":
			continue
		var youth: float = 1.0 if w.age <= 23 else (0.75 if w.age <= 27 else (0.4 if w.age <= 31 else 0.15))
		var before: float = w.get_overall_rating()
		for i in range(sessions):
			if randf() >= TRAINING_LAND * youth:
				continue
			var stat: String = _pick_training_stat(w)
			if not Staff.RING_PSYCHOLOGY.has(stat) and w.get_overall_rating() >= w.potential_rating:
				continue
			if randf() >= Physique.get_gain_chance(w, stat):
				continue
			w.set(stat, mini(int(w.get(stat)) + 1, 100))
		if w.age <= BREAKOUT_MAX_AGE and before < BREAKOUT_ABILITY and w.get_overall_rating() >= BREAKOUT_ABILITY:
			add_log(rival, "%s is coming into their own." % w.wrestler_name)
			Internet.add_post("dirt", "Ringside Report", "Around the World: keep an eye on %s's %s (%d) - one of the best young talents in the business." % [rival.rival_name, w.wrestler_name, w.age], rival.rival_name, 0)


## What a session works on: mostly their best style, else another style, the body, or ring psychology.
static func _pick_training_stat(w: Wrestler) -> String:
	var roll: float = randf()
	if roll < 0.45:
		return Market.get_best_style(w)
	if roll < 0.7:
		return MatchEngine.STYLES[randi() % MatchEngine.STYLES.size()]
	if roll < 0.9:
		return Staff.PHYSICAL_ATTRIBUTES[randi() % Staff.PHYSICAL_ATTRIBUTES.size()]
	return Staff.RING_PSYCHOLOGY[randi() % Staff.RING_PSYCHOLOGY.size()]


## "Kai Storm def. Rex Vale" / "Kai Storm & Jo Lane def. Rex Vale & Ty Moss" / "Kai Storm def. Rex Vale and Ty Moss" (a card match).
static func describe_result(card_match: Dictionary) -> String:
	var sides: Array = card_match["sides"]
	var winner: int = int(card_match["winner_side"])
	var losers: Array[String] = []
	for i in range(sides.size()):
		if i != winner:
			losers.append(" & ".join(PackedStringArray(sides[i])))
	return "%s def. %s" % [" & ".join(PackedStringArray(sides[winner])), " and ".join(PackedStringArray(losers))]


## Keeps the newest WEEKLY_KEPT weekly cards and FLAGSHIPS_KEPT flagships.
static func _trim_shows(rival: Rival) -> void:
	for limit in [["weekly", WEEKLY_KEPT], ["flagship", FLAGSHIPS_KEPT]]:
		var count: int = 0
		for card in rival.recent_shows:
			if card["kind"] == limit[0]:
				count += 1
		while count > int(limit[1]):
			for i in range(rival.recent_shows.size()):
				if rival.recent_shows[i]["kind"] == limit[0]:
					rival.recent_shows.remove_at(i)
					break
			count -= 1


# --- Time passing ------------------------------------------------------------------------------------

## Every Monday: show quality follows the roster, momentum fades, and the fan base follows both. (Phase 104) Their injured heal a week.
static func weekly_update() -> void:
	for rival in get_active():
		var target: float = get_strength(rival)
		rival.quality = clampf(rival.quality + (target - rival.quality) * 0.12 + randf_range(-1.5, 1.5), 5.0, 95.0)
		rival.momentum *= 0.9
		rival.fan_base = clampf(rival.fan_base + rival.momentum * 0.03 + (rival.quality - 50.0) * 0.004, 5.0, 98.0)
		for w in get_roster(rival):
			if not w.is_injured:
				continue
			w.injury_weeks_remaining = maxi(w.injury_weeks_remaining - 1, 0)
			if w.injury_weeks_remaining == 0:
				w.is_injured = false
				w.injury_name = ""
				w.injury_part = ""
				w.last_match_day = GameState.get_total_days_elapsed()   # (phase 120) back from injury, not forgotten
		RivalLife.weekly_update(rival)


## Every 1st of the month: money, moving up or down a tier, folding, recruiting - and a new promotion may launch. (Phase 104) Also its TV
## deals (review_tv - and their fees in its money), training (train_roster) and storylines (update_storylines, after the flagship).
static func monthly_update() -> void:
	var today: int = GameState.get_total_days_elapsed()
	var folded_now: bool = false
	for rival in get_active():
		var base: int = get_monthly_base(rival)
		var health: float = (rival.fan_base - 45.0) / 45.0 + rival.momentum / 40.0 + randf_range(-0.25, 0.25)
		rival.cash += int(base * health * 0.5)
		rival.cash += int((get_monthly_tv_income(rival) - get_expected_tv_income(rival)) * TV_CASH_SHARE)
		if rival.cash < -3 * base:
			rival.months_broke += 1
		else:
			rival.months_broke = 0
		if rival.months_broke >= FOLD_AFTER_BROKE_MONTHS and today - rival.founded_day > FOLD_AFTER_DAYS and TIER_RANK[rival.tier] < 3:
			_fold(rival)
			folded_now = true
			continue
		_check_tier(rival)
		# (Phase 120) Wages, then signings for whatever it is short of (RivalLife).
		RivalLife.pay_wages(rival)
		RivalLife.recruit(rival)
		trim_roster(rival)
		review_tv(rival)
		train_roster(rival)
		# The month's flagship show (it pays off ready storylines), then the storylines are refreshed.
		run_show(rival, "flagship")
		update_storylines(rival)
	if folded_now:
		GameState.rival_state["launch_day"] = today + randi_range(90, 180)
	var launch_day: int = int(GameState.rival_state.get("launch_day", -1))
	if launch_day >= 0 and today >= launch_day:
		_launch_new()
		GameState.rival_state["launch_day"] = -1


## (After phase 104) A rival more than TRIM_ABOVE over its target size (its bids for stars and the wrestlers it signs from you can take it
## past ROSTER_SLACK; an older save's may be far over) lets go of up to TRIM_PER_MONTH a month - its least valuable people
## (Bidding.get_value), never a champion, someone in a storyline or a tag team, or one of yours there on loan. A notable one is
## news.
const TRIM_ABOVE: int = 4
const TRIM_PER_MONTH: Dictionary = {"Global": 8, "National": 5, "Regional": 3, "Independent": 2}


static func trim_roster(rival: Rival) -> void:
	var roster: Array[Wrestler] = get_roster(rival)
	var excess: int = mini(roster.size() - (get_target_size(rival) + TRIM_ABOVE), int(TRIM_PER_MONTH.get(rival.tier, 2)))
	if excess <= 0:
		return
	var busy: Array[String] = []
	for story in rival.storylines:
		for wrestler_name in story["people"]:
			busy.append(String(wrestler_name))
	for team in rival.tag_teams:
		for wrestler_name in team["members"]:
			busy.append(String(wrestler_name))
	var spare: Array[Wrestler] = roster.filter(func(w: Wrestler) -> bool:
		return w.loan_direction != "out" and not busy.has(w.wrestler_name) and not _holds_a_title(rival, w.wrestler_name))
	spare.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return Bidding.get_value(a) < Bidding.get_value(b))
	# (Phase 120) They go where anyone leaving goes (RivalLife.leave): not all to your free-agent pool, now rosters are full size.
	for w in spare.slice(0, excess):
		RivalLife.leave(rival, w, "was released")


## A rival with a big fan base for a few months moves up a tier; one with hardly any slips down.
static func _check_tier(rival: Rival) -> void:
	var rank: int = int(TIER_RANK[rival.tier])
	if rival.fan_base >= RISE_FAN_BASE and rank < 3:
		rival.tier_streak = maxi(rival.tier_streak, 0) + 1
	elif rival.fan_base <= FALL_FAN_BASE and rank > 0:
		rival.tier_streak = mini(rival.tier_streak, 0) - 1
	else:
		rival.tier_streak -= signi(rival.tier_streak)
	if rival.tier_streak >= STREAK_TO_CHANGE:
		rival.tier = RANK_TIER[rank + 1]
		rival.fan_base = 50.0
		rival.tier_streak = 0
		add_log(rival, "Grew into a %s promotion." % rival.tier)
		Inbox.post("Shows", "%s is on the rise" % rival.rival_name, "%s has grown into a %s promotion. Expect a tougher fight for talent and for the ratings." % [rival.rival_name, rival.tier], "res://ui/screens/rivals_screen.tscn", "rise:%s:%s" % [rival.rival_name, rival.tier])
		# (Phase 104) A bigger promotion gets the bigger tier's extra weekly show.
		var shows: Array[Dictionary] = get_tv_shows(rival)
		var lineup: Array = TV_LINEUP[rival.tier]
		if shows.size() < lineup.size():
			var added: Dictionary = _new_tv_show(rival, _extra_show_name(rival, String(lineup[shows.size()]), shows.size()), _free_weekday(rival), _pick_network(rival), String(lineup[shows.size()]))
			shows.append(added)
			add_log(rival, "Launched a new weekly show: %s." % describe_tv_show(added))
	elif rival.tier_streak <= -STREAK_TO_CHANGE:
		rival.tier = RANK_TIER[rank - 1]
		rival.fan_base = 50.0
		rival.tier_streak = 0
		add_log(rival, "Shrank to a %s promotion." % rival.tier)
		# (Phase 104) ...and a smaller one can't keep its extra shows.
		var shows: Array[Dictionary] = get_tv_shows(rival)
		while shows.size() > (TV_LINEUP[rival.tier] as Array).size():
			_cancel_show(rival, shows[-1], "it can't afford it at its new size")


## A rival goes out of business: its wrestlers become free agents.
static func _fold(rival: Rival) -> void:
	rival.folded = true
	var released: int = 0
	for w in get_roster(rival):
		# One of yours out on loan there (phase 61) simply comes home.
		if w.loan_direction == "out":
			Contracts.end_loan(w)
			continue
		released += 1
		# (Phase 120) A full roster is too many for your free-agent pool: the names go there, everyone else works the independents.
		if w.popularity < 45 and not w.ever_yours:
			Lifecycle.sign_with(w, Lifecycle.ELSEWHERE_EMPLOYER, randi_range(12, 40))
			continue
		GameState.other_wrestlers.erase(w)
		FreeAgency.add_to_pool(w)
	add_log(rival, "Folded, and released %d wrestlers." % released)
	Inbox.post("Talent", "%s has folded" % rival.rival_name,
		"%s has gone out of business, putting %s out of work. The best of them are free agents: have a look at the Free Agency screen before another promotion snaps them up." % [rival.rival_name, UITheme.plural(released, "wrestler")],
		"res://ui/screens/free_agency_screen.tscn", "fold:%s" % rival.rival_name)


## A new promotion launches, a little smaller than you.
static func _launch_new() -> void:
	var used: Array[String] = [GameState.promotion.promotion_name]
	for rival in GameState.rivals:
		used.append(rival.rival_name)
	var new_name: String = ""
	for attempt in range(40):
		var candidate: String = "%s %s" % [NAME_FIRST[randi() % NAME_FIRST.size()], NAME_SECOND[randi() % NAME_SECOND.size()]]
		if not used.has(candidate):
			new_name = candidate
			break
	if new_name == "":
		return
	var rank: int = maxi(int(TIER_RANK.get(GameState.promotion.tier, 1)) - 1, 0)
	var colors: Array[Color] = PromotionPresets.CUSTOM_COLORS.duplicate()
	var rival: Rival = make_rival(new_name, RANK_TIER[rank], colors[randi() % colors.size()])
	_settle_in(rival)
	GameState.rivals.append(rival)
	add_log(rival, "Launched as a %s promotion." % rival.tier)
	Inbox.post("Shows", "A new promotion: %s" % new_name, "%s has launched, a %s promotion with a show on %ss. It will be after the same talent and the same fans." % [new_name, rival.tier, GameState.WEEKDAY_NAMES[rival.tv_weekday]], "res://ui/screens/rivals_screen.tscn", "launch:%s" % new_name)
