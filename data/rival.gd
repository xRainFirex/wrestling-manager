extends Resource
class_name Rival

## A rival promotion in the wrestling world: it has a fan base, a roster (the wrestlers in
## GameState.other_wrestlers whose `employer` is its name), a weekly TV show that competes with yours in the
## ratings, and money that rises and falls. It signs free agents, courts your wrestlers, can rise or slip a tier, and
## can fold. The list is GameState.rivals; the rules are in simulation/rivals.gd (the promotion itself),
## ratings.gd (the weekly ratings) and bidding.gd (the fight for talent). The Rivals screen displays them.

@export var rival_name: String = ""
@export var abbreviation: String = ""
@export var color: Color = Color("#d4a017")
@export var tier: String = "Regional"           # one of Promotion.TIERS
@export var home_region: String = ""
## The night its TV show airs (an index into GameState.WEEKDAY_NAMES) - it fights your show on the same night.
@export var tv_weekday: int = 0

## How well known it is, 0-100 (the promotion's own fan base). Moves slowly with momentum.
@export var fan_base: float = 50.0
## How good its shows are, 0-100: drifts towards how strong its roster is.
@export var quality: float = 50.0
## Short-term surge or slump (-30..30): winning a ratings battle raises it, losing lowers it, and it fades.
@export var momentum: float = 0.0
## Money in the bank. Below zero for too long and a smaller promotion folds.
@export var cash: int = 0
@export var months_broke: int = 0
## Months in a row its fan base has been high (or low) enough to move it up (down) a tier.
@export var tier_streak: int = 0
@export var folded: bool = false
## The day it was founded (GameState.get_total_days_elapsed; negative = before the game began - phase 63 backdates the starting
## rivals by years, see Rivals.backdate). A promotion launched during the game uses its launch day.
@export var founded_day: int = 0

## The last weekly rating it earned, and its record in the ratings battles with your shows.
@export var last_rating: float = 0.0
@export var wins_vs_you: int = 0
@export var losses_vs_you: int = 0

## What has happened lately, oldest first (last 12): {"date": String, "text": String}.
@export var log: Array[Dictionary] = []

## Its latest show cards, oldest first (phase 56 - see Rivals.run_show): the last Rivals.WEEKLY_KEPT weekly TV shows and the last
## Rivals.FLAGSHIPS_KEPT monthly flagships. Each is {"day", "date", "kind" ("weekly" / "flagship"), "show_name", "stars", "rating" (TV rating,
## weekly shows) or "buys" (flagships), "headline", "matches": [{"format", "sides": [[names], [names]], "winner_side", "stars", "main_event"}]}.
## A defaulted @export, so older saves simply start with none.
@export var recent_shows: Array[Dictionary] = []

## Phase 63 - its flagship record, oldest first (the last Rivals.FLAGSHIP_HISTORY_KEPT): {"day", "date", "show_name", "stars", "buys",
## "headline"}. A starting rival begins with a year of backdated ones (see Rivals.backdate); every flagship it runs is added. A
## defaulted @export, so older saves start with none. (Its founding is `founded_day`, backdated years for a starting rival.)
@export var flagship_history: Array[Dictionary] = []

## (Phase 76) Its championships (Rivals.ensure_titles gives it one or two): {"name", "holder" (a name, "" = vacant), "since_day",
## "defences", "history": [{"holder", "from_day", "to_day", "defences"}] (finished reigns, newest last - the last
## Rivals.TITLE_HISTORY_KEPT)}. Defended on its shows (Rivals.run_show). A defaulted @export: older saves are crowned on their next show.
## (Phase 104) A tag title also has "tag": true, and its "holder" is the team's name with the two champions in "members".
@export var titles: Array[Dictionary] = []
## (Phase 76) Losses in a row on its cards, by wrestler name - a sustained losing run costs popularity (see Rivals._apply_card).
@export var loss_streaks: Dictionary = {}
## (Phase 95) Ground your shows have taken from it, by Market territory: the fraction (0 - Market.MAX_EROSION) of its presence there it has
## lost (Market.after_show raises it, Market.monthly_update lets it grow back). A defaulted @export: older saves start with none.
@export var territory_losses: Dictionary = {}

## (Phase 101) From a database's promotions.json: its weekly show's and flagship's real names (Rivals.get_show_name; "" = the generated
## ones), the network its show airs on, whether it is a women's promotion (it recruits women only), and whether its titles are the
## database's own (Rivals.ensure_titles then never adds a made-up Television title). Defaulted exports: older saves read the defaults.
@export var weekly_show_name: String = ""
@export var flagship_name: String = ""
## (Phase 102) The month (1-12) its named flagship runs - its big show of the year; the other months' monthly shows get generated names.
## 0 = every month (an older save).
@export var flagship_month: int = 0
@export var network: String = ""
@export var women_only: bool = false
@export var custom_titles: bool = false
## (Phase 102) A line about it for its profile page (a database promotion's description; "" = none).
@export var description: String = ""

## (Phase 104) THE WIDER WORLD - all defaulted exports, so an older save fills them in lazily (Rivals.get_tv_shows builds the TV list
## from the fields above; the others start empty).
## Its weekly TV shows, the first being its main show (tv_weekday / network / weekly_show_name above mirror it for older code):
## {"name", "weekday", "network", "kind" ("main" / "second" / "development"), "fee" (per episode), "ends_day" (when the deal is up),
## "rating" (last week's), "avg" (a running average the network judges at renewal)}. See Rivals' "Television" section.
@export var tv_shows: Array[Dictionary] = []
## Its running storylines: {"id", "kind" ("Feud" / "Title Chase"), "people": [two names - a chase's champion first], "title" (a chase's),
## "since_day", "heat" (0-100), "matches"}. Built up on its weekly shows and paid off at a flagship (Rivals' "Storylines" section).
@export var storylines: Array[Dictionary] = []
## Its tag teams, for its tag titles: {"name", "members": [two names]}. Formed and broken up by Rivals.ensure_tag_teams.
@export var tag_teams: Array[Dictionary] = []

## (Phase 120) LIFE INSIDE THE PROMOTION (RivalLife) - defaulted exports, so an older save's rivals are filled in as they are read
## (RivalLife.ensure_plan). Its style (RivalLife.STYLES), how fairly its booker treats people (0-1; below 0 = not decided yet), and the roster
## size it aims for (`goal_tier`: the tier that goal was set for - it is set again when the promotion changes size).
@export var style: String = ""
@export var fairness: float = -1.0
@export var roster_goal: int = 0
@export var goal_tier: String = ""
## How it has used its people, by name: {"work" (matches a week, a running average), "spot" (0 opener - 1 main event, likewise), "week" (matches
## so far this week), "sour" (weeks unhappy), "why" (the reason, in words), "wants_out", "push_until", "away_until" (days)}.
@export var people: Dictionary = {}
## Comings and goings since it began keeping count: {"joined", "left"}. And the wage bill it is built to carry (RivalLife.pay_wages).
@export var moves: Dictionary = {}
@export var wage_norm: int = 0
@export var norm_tier: String = ""
## A logo (cropped square, 256x256 PNG bytes - see Portraits). Empty = no logo. Set by a mod's
## Importer, never by generation.
@export var logo_png: PackedByteArray = PackedByteArray()
var _logo_texture_cache: Texture2D = null   # not @export - rebuilt from logo_png on demand


## The logo as a texture, or null if there isn't one.
func get_logo_texture() -> Texture2D:
	if logo_png.is_empty():
		return null
	if _logo_texture_cache == null:
		_logo_texture_cache = Portraits.texture_from_png(logo_png)
	return _logo_texture_cache
