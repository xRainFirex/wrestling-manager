extends Resource
class_name PlayerProfile

## The human player - the booker running the promotion. Created on the
## New Game screen, stored on GameState.player and saved with the game.
## All fields are @export so they're written to save files.

const MIN_AGE: int = 18
const MAX_AGE: int = 80
const PORTRAIT_SIZE: int = 256

## Broader than NamePool.nationalities (which is just for generated wrestlers).
const NATIONALITIES: Array[String] = [
	"American", "Argentine", "Australian", "Brazilian", "British", "Canadian",
	"Chinese", "Dutch", "Filipino", "French", "German", "Indian", "Irish",
	"Italian", "Jamaican", "Japanese", "Korean", "Mexican", "New Zealander",
	"Nigerian", "Polish", "Puerto Rican", "Russian", "Scottish",
	"South African", "Spanish", "Swedish", "Welsh",
]

@export var first_name: String = "Alex"
@export var last_name: String = "Booker"

## Date of birth, in the game's calendar (12 months of 30 days - see GameState).
@export var birth_year: int = 1991
@export var birth_month: int = 6
@export var birth_day: int = 12

@export var nationality: String = "American"
## (Phase 98) The booker's gender - one of GENDERS. It shapes the drawn avatar silhouettes (PortraitView). A defaulted export: older
## saves read "Male".
@export var gender: String = "Male"
const GENDERS: Array[String] = ["Male", "Female", "Non-Binary"]
## (Phase 79) The booker's own booking style - one of PromotionPresets.STYLES, or "" to take the promotion's house style. It decides
## which fans take the booker's word at a media scrum (Career.get_style_segments). A defaulted export: older saves read "".
@export var booking_style: String = ""
## (Phase 79) Where the booker is from, as a Market region ("" = worked out from the nationality - see Career.get_home_region).
@export var home_region: String = ""
## (Phase 97) The game's old difficulty preset. NO LONGER READ: the presets were removed on 2026-10-11 (every game plays by the same rules).
## Kept only so older saves, which carry it, load without complaint.
@export var difficulty: String = "Promoter / Standard"
## The game's starting budget - a key of Career.STARTING_BUDGETS ("Low", "Normal", "High"), picked on the New Game wizard. A defaulted
## export: an older save counts as Normal.
@export var starting_budget: String = "Normal"
## How big the world's talent market is - a key of TalentMarket.WORLD_SIZES ("Small" ... "Massive"), picked on the New Game wizard. A
## defaulted export: an older save is Regular (the size every game had).
@export var talent_market_size: String = "Regular"

## The booker's own contract with the promotion's owners (see Career). Months, like staff.
## The pay comes from the owners, not from the promotion's cash.
@export var salary_per_month: int = 0
@export var contract_months_remaining: int = 36
@export var on_probation: bool = false
@export var dismissed: bool = false
## Career totals and a journal of the highlights (see Career).
@export var joined_day: int = 0
@export var shows_run: int = 0
@export var matches_booked: int = 0
@export var wrestlers_signed: int = 0
@export var wrestlers_released: int = 0
@export var staff_hired: int = 0
@export var titles_won: int = 0        # title changes and coronations booked
@export var storylines_finished: int = 0
@export var best_show_rating: float = 0.0
@export var best_show_name: String = ""
@export var achievements: Array[Dictionary] = []   # {"date": String, "text": String}
@export var awards: Array[Dictionary] = []         # {"year": int, "award": String, "detail": String}
## One-off milestones already celebrated, so each is only recorded once.
@export var milestones: Dictionary = {}

## SCOUTING FOG OF WAR, chosen on the New Game screen (default from Settings "fog_of_war"): unsigned talent's ratings and
## attributes are hidden or banded until scouted (see Scouting.is_fog_active). An older save without it loads with the fog on.
@export var fog_of_war: bool = true
## What your scouts know about unsigned talent, 0-100 by wrestler_name (see Scouting.get_knowledge), and the scouting
## jobs under way: wrestler_name -> {"scout": staff_name, "from_day": the day the next week of progress is counted from}.
## Kept on the profile (which is saved with the game) so no save-format change is needed.
@export var scouting_knowledge: Dictionary = {}
@export var scout_assignments: Dictionary = {}

## Portrait: either one of PortraitView's drawn avatars ("preset" + an index),
## or an uploaded image ("custom") kept as PNG bytes inside the profile itself,
## so a save file is self-contained.
@export var portrait_kind: String = "preset"   # "preset" or "custom"
@export var portrait_preset: int = 0
@export var portrait_png: PackedByteArray = PackedByteArray()

# Not @export: rebuilt from portrait_png on demand, never saved.
var _texture_cache: Texture2D = null


static func create_default() -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.fog_of_war = bool(Settings.get_value("fog_of_war"))
	return profile


func get_full_name() -> String:
	return ("%s %s" % [first_name.strip_edges(), last_name.strip_edges()]).strip_edges()


## Age on a given date, counting a birthday only once its day has been reached.
func get_age_on(year: int, month: int, day: int) -> int:
	var age: int = year - birth_year
	if month < birth_month or (month == birth_month and day < birth_day):
		age -= 1
	return age


## Age today, in game time.
func get_age() -> int:
	return get_age_on(GameState.current_year, GameState.current_month, GameState.current_day)


## e.g. "12 June 1991".
func get_birthday_display() -> String:
	return "%d %s %d" % [birth_day, GameState.MONTH_NAMES[birth_month - 1], birth_year]


## Sets an uploaded image as the portrait: crops it to a centred square,
## shrinks it to PORTRAIT_SIZE, and keeps it as PNG bytes.
func set_custom_portrait(source: Image) -> void:
	var image: Image = source.duplicate()
	if image.is_compressed():
		image.decompress()
	var side: int = mini(image.get_width(), image.get_height())
	@warning_ignore("integer_division")
	var crop := Rect2i((image.get_width() - side) / 2, (image.get_height() - side) / 2, side, side)
	image = image.get_region(crop)
	image.resize(PORTRAIT_SIZE, PORTRAIT_SIZE, Image.INTERPOLATE_LANCZOS)
	portrait_png = image.save_png_to_buffer()
	portrait_kind = "custom"
	_texture_cache = null


## Switches back to one of the drawn avatars.
func set_preset_portrait(index: int) -> void:
	portrait_kind = "preset"
	portrait_preset = index


## The uploaded portrait as a texture, or null if there isn't a (valid) one.
func get_custom_texture() -> Texture2D:
	if portrait_kind != "custom" or portrait_png.is_empty():
		return null
	if _texture_cache == null:
		var image := Image.new()
		if image.load_png_from_buffer(portrait_png) != OK:
			return null
		_texture_cache = ImageTexture.create_from_image(image)
	return _texture_cache
