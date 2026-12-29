extends Resource
class_name Promotion

## The wrestling promotion the player runs: its identity (name, colour) and
## the "starting conditions" that shape a new game (roster size, titles,
## reputation, wages). Either one of the presets in PromotionPresets, or one
## the player created. Stored on GameState.promotion and saved with the game.

const TIERS: Array[String] = ["Global", "National", "Regional", "Independent"]

## How many wrestlers a promotion of each tier starts with: [fewest, most]. A bigger
## promotion has a bigger roster, and a new game rolls a size inside its range.
## (Phase 94, from real active rosters: WWE ~190-200 and AEW ~130-160 are Global; RoH ~114, AAA ~96, TNA ~55-60 and NJPW ~50-60
## National; NOAH ~40-45, Stardom ~30-40 and ICW ~30 Regional; a local indie Independent.)
const ROSTER_RANGES: Dictionary = {
	"Global": [130, 200],
	"National": [55, 115],
	"Regional": [30, 45],
	"Independent": [12, 25],
}
## A preset's `roster_size` is its typical size; a new game rolls within this share of it (at least ROSTER_VARIATION_MIN either way) and
## inside the tier's range.
const ROSTER_VARIATION_SHARE: float = 0.07
const ROSTER_VARIATION_MIN: int = 3

@export var promotion_name: String = "Wrestling Manager"
@export var abbreviation: String = "WM"        # shown in the monogram logo
@export_multiline var description: String = ""
@export var tier: String = "National"           # one of TIERS
## The house style your fans expect the cards to fit (a key of PromotionPresets.STYLES): how much of the card should be promos and segments, and how many
## of the matches should be under a specialty stipulation. See CardExpectations. Each preset has its own; a custom promotion is whatever its creator picked.
@export var style: String = "Balanced"
@export var accent_color: Color = Color("#d4a017")
@export var is_custom: bool = false             # created by the player, not a preset
## A logo (cropped square, 256x256 PNG bytes - see Portraits). Empty = no logo; the top bar
## falls back to the lettered monogram. Set by a mod's Importer, never by a preset.
@export var logo_png: PackedByteArray = PackedByteArray()
var _logo_texture_cache: Texture2D = null   # not @export - rebuilt from logo_png on demand


## The logo as a texture, or null if there isn't one.
func get_logo_texture() -> Texture2D:
	if logo_png.is_empty():
		return null
	if _logo_texture_cache == null:
		_logo_texture_cache = Portraits.texture_from_png(logo_png)
	return _logo_texture_cache
## Where the promotion is based (a key of Market.REGIONS); "" is filled in when a game starts.
@export var home_region: String = ""
## Named venues a mod's venues.json adds (phase 60 - see Importer.build_venues): the same shape as Market.NAMED_VENUES' entries. Kept on the
## promotion so they are saved with the game; Market.get_named_venues merges them in (a mod venue replaces a built-in one of the same name).
@export var custom_venues: Array[Dictionary] = []
## (Phase 83) The mod database this game was started with ("" = none): its pool files (names, nicknames, moves, gimmicks - see DataPools)
## stay in use for the whole game, so it is re-activated when the save is loaded. A defaulted export - older saves read "".
@export var data_mod: String = ""
## Whether men and women may work matches against each other (see Divisions): "Never", "Rarely" or "Freely".
## Set from the tier when a game starts (small promotions do it freely, big ones rarely) and editable in game.
@export var intergender_policy: String = "Freely"

## Phase 75 - FACILITIES and what the board has granted (see Boardroom's "Board requests"). The training facility (0-4) and the development
## academy (0-3): -1 = not set yet, read as the tier's starting level (Boardroom.STARTING_FACILITIES) - so a new game and an older save get
## the level the tier always had. The grants: extra roster places, extra main-eventer allowance and extra staff slots won from the board.
@export var training_facility_level: int = -1
@export var academy_facility_level: int = -1
@export var board_roster_bonus: int = 0
@export var board_star_bonus: int = 0
@export var board_staff_bonus: int = 0
## (Phase 76) The weekly developmental show (Development - "Academy TV"): {"active": bool, "name", "weekday" (index into
## GameState.WEEKDAY_NAMES), "started_day", "guests": [roster names working it as guest veterans], "history": [{"day", "date", "stars",
## "revenue", "matches": [{"sides", "winner", "stars", "guest"}]}] (newest last, the last Development.ACADEMY_SHOW_HISTORY_KEPT),
## "standings": {name: {"w": int, "l": int}}}. {} = never launched. A defaulted @export: no save change.
@export var academy_show: Dictionary = {}

# --- Starting conditions (used once, when a new game begins) ---
@export var roster_size: int = 30
## WrestlerGenerator.Archetype values this promotion's roster leans towards
## (empty = an even mix).
@export var favoured_archetypes: Array[int] = []
@export var popularity_offset: int = 0          # added to every wrestler's popularity
@export var salary_multiplier: float = 1.0      # applied to every wrestler's wage
@export var start_fan_reputation: int = 50
@export var start_tv_reputation: int = 50
@export var start_venue_reputation: int = 50

## One Dictionary per starter title:
## {"name": String, "type": String, "prestige": int, "holders": int} (phase 94: and "brand" - a starting brand's name - for a title that
## belongs to one brand, its champion drawn from that brand)
@export var starter_titles: Array[Dictionary] = []
## (Phase 94) Brands the roster starts split into ([{"name", "color"}]; empty = one roster) - a balanced split made when the game starts,
## with one weekly TV show per brand (start_tv_deals).
@export var start_brands: Array[Dictionary] = []
## (Phase 94) How many TV deals it starts with (0 = the tier's usual: one if the tier starts on TV). Each comes with its weekly show.
@export var start_tv_deals: int = 0
## (Phase 101) A database promotion's own weekly shows ([{"name", "weekday" (0 Monday - 6 Sunday), "network", "brand"}], in order): the
## starting TV deals take their name, night and network from these (Finances.create_state), and a show with a brand goes to that brand.
@export var start_shows: Array[Dictionary] = []
## (Phase 101) A database's own TV networks (its tv_networks.json): offers and deals use these instead of Finances.TV_NETWORKS. Saved, so
## the game keeps them. Empty = the built-in names.
@export var custom_networks: Array[String] = []
## (Phase 101) The promotions.json entry this promotion came from (its name there - kept even if the player renames it), so the database's
## other promotions become the rivals and this one isn't one of them. "" = not from a database.
@export var mod_entry: String = ""
## (Phase 101) A women's promotion (a joshi company like Stardom): the starting roster is all women.
@export var women_only: bool = false


## The starting roster for a new game. A player-created promotion has exactly the size
## its creator chose; a preset varies a little from game to game around its typical size,
## always inside its tier's range (a Global promotion is never tiny).
func roll_roster_size() -> int:
	if is_custom:
		return roster_size
	var range_for_tier: Array = ROSTER_RANGES.get(tier, ROSTER_RANGES["National"])
	var variation: int = get_roster_variation()
	return clampi(roster_size + randi_range(-variation, variation), int(range_for_tier[0]), int(range_for_tier[1]))


## How far a preset's roster can roll either way (ROSTER_VARIATION_SHARE of it, at least ROSTER_VARIATION_MIN).
func get_roster_variation() -> int:
	return maxi(int(round(roster_size * ROSTER_VARIATION_SHARE)), ROSTER_VARIATION_MIN)


## For the start screen: "36 wrestlers" for your own promotion, "About 34 to 44 wrestlers"
## for a preset (the exact number is rolled when the game starts).
func get_roster_text() -> String:
	if is_custom:
		return "%d wrestlers" % roster_size
	var range_for_tier: Array = ROSTER_RANGES.get(tier, ROSTER_RANGES["National"])
	var low: int = maxi(roster_size - get_roster_variation(), int(range_for_tier[0]))
	var high: int = mini(roster_size + get_roster_variation(), int(range_for_tier[1]))
	return "%d to %d wrestlers" % [low, high]


## Up to 4 capital letters - "Global Wrestling Alliance" -> "GWA".
static func make_abbreviation(full_name: String) -> String:
	var letters: String = ""
	for word in full_name.strip_edges().split(" ", false):
		letters += word.substr(0, 1).to_upper()
	return letters.substr(0, 4)


func get_tier_color() -> Color:
	match tier:
		"Global":
			return UITheme.GOLD
		"National":
			return UITheme.BLUE
		"Regional":
			return UITheme.TEAL
	return UITheme.PURPLE
