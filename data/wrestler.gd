extends Resource
class_name Wrestler

const HAIR_STYLES: Array[String] = ["Long", "Medium", "Short", "Bald / Shaved"]

## Core identity
@export var wrestler_name: String = "New Wrestler"
@export var nickname: String = ""
@export_multiline var bio: String = ""
## A picture (cropped square, 256x256 PNG bytes - see Portraits), kept inside the save file
## itself. Empty = no picture; screens fall back to a generic look. Set by a mod's Importer
## (a "portrait" file next to its wrestlers.json), never by the generator.
@export var portrait_png: PackedByteArray = PackedByteArray()
var _portrait_texture_cache: Texture2D = null   # not @export - rebuilt from portrait_png on demand


## The portrait as a texture, or null if there isn't one.
func get_portrait_texture() -> Texture2D:
	if portrait_png.is_empty():
		return null
	if _portrait_texture_cache == null:
		_portrait_texture_cache = Portraits.texture_from_png(portrait_png)
	return _portrait_texture_cache

## In-Ring Styles (0-100 scale) - how good this wrestler is at each style
## of match. Overall rating (CA) is the average of all six.
@export_group("In-Ring Styles")
@export_range(0, 100) var brawling: int = 50
@export_range(0, 100) var technical: int = 50
@export_range(0, 100) var submission: int = 50
@export_range(0, 100) var high_flying: int = 50
@export_range(0, 100) var hardcore: int = 50
@export_range(0, 100) var powerhouse: int = 50

## Physical attributes - like FM's Physical category
@export_group("Physical Attributes")
@export_range(0, 100) var strength: int = 50
@export_range(0, 100) var stamina: int = 50
@export_range(0, 100) var fitness: int = 50
@export_range(0, 100) var balance: int = 50
@export_range(0, 100) var aerial_ability: int = 50
@export_range(0, 100) var speed: int = 50
@export_range(0, 100) var agility: int = 50
@export_range(0, 100) var resilience: int = 50

## Mental attributes - ring psychology/professionalism, like FM's Mental category
@export_group("Mental Attributes")
@export_range(0, 100) var teamwork: int = 50
@export_range(0, 100) var work_rate: int = 50
@export_range(0, 100) var vision: int = 50
@export_range(0, 100) var selling: int = 50
@export_range(0, 100) var flair: int = 50
@export_range(0, 100) var leadership: int = 50
@export_range(0, 100) var determination: int = 50
@export_range(0, 100) var decisions: int = 50
@export_range(0, 100) var concentration: int = 50
@export_range(0, 100) var composure: int = 50
@export_range(0, 100) var bravery: int = 50
@export_range(0, 100) var anticipation: int = 50
@export_range(0, 100) var aggression: int = 50

## Character / entertainment stats
@export_group("Character Stats")
@export_range(0, 100) var charisma: int = 50
@export_range(0, 100) var mic_skills: int = 50
@export_range(0, 100) var star_power: int = 50

## Status
@export_group("Status")
@export var popularity: int = 50       # how over they are with fans
@export var morale: int = 50           # happiness with booking/pay
@export var momentum: int = 0          # short-term push/slump tracker
@export var condition: int = 100       # 0-100, current physical freshness (100 = fully fit). Lower = higher injury risk.
@export var last_match_day: int = 0    # day number (GameState.get_total_days_elapsed) of their last match - long gaps hurt morale
@export var is_resting: bool = false   # on rest: recovers condition faster, can't be booked (see Medical)
@export var is_injured: bool = false
@export var injury_weeks_remaining: int = 0
@export var disposition: String = "Face"   # "Face", "Heel", or "Tweener"
@export var gimmick: String = "None"
## Which brand they work for ("" when the roster is not split). See simulation/brands.gd.
@export var brand: String = ""
## A turn (see simulation/alignment.gd): while `repackaged_until_day` is in the future they are off TV
## (can't be booked); `confusion_*` is how baffled the fans are by a sudden turn - a strength that fades to
## nothing at `confusion_until_day`; `last_turn_day` limits how often they can turn.
@export var repackaged_until_day: int = -1
@export var confusion_until_day: int = -1
@export var confusion_strength: int = 0
@export var last_turn_day: int = -999
## Bids from rival promotions for this wrestler (a free agent, or one of yours who is being courted): [{"rival": String,
## "salary": int (per show), "years": int, "expires_day": int}]. See simulation/bidding.gd.
@export var rival_offers: Array[Dictionary] = []
## Creative control (see simulation/resistance.gd): a clause in their contract that lets them refuse to be booked to lose. And a
## walkout: from `walkout_from_day` until `walkout_until_day` they won't work (-1 = none).
@export var creative_control: bool = false
@export var walkout_from_day: int = -1
@export var walkout_until_day: int = -1
## Official warnings for backstage discipline (an online outburst, see simulation/social.gd; or a no-show, stiff work or a brawl, see simulation/discipline.gd):
## each one makes another outburst less likely; they fade with time.
@export var warnings: int = 0
@export var last_warning_day: int = -999
## Suspended without pay until this day (-1 = not suspended) - see simulation/discipline.gd. Can't be booked while it is in effect.
@export var suspended_until_day: int = -1
## (Phase 99) A foreign signing waits for a WORK VISA until this day (-1 = none needed / come through) - see TalentMarket.needs_visa. Can't be
## booked while it is pending. A defaulted export: older saves have nobody waiting.
@export var visa_until_day: int = -1
## (Phase 99) The world talent market record this wrestler was built from (-1 = not from the market) - TalentMarket.materialize.
@export var market_id: int = -1
## (Phase 76) Written off TV by an Injury Angle's assault until this day (-1 = not). A storyline absence, not a real injury: they can talk
## (promos, interviews) but can't wrestle or take part in anything physical - see Storylines.is_written_off.
@export var written_off_until_day: int = -1
## (Phase 76) Weekly Academy TV matches worked (see Development.run_academy_show) - real match experience before the main roster.
@export var academy_tv_matches: int = 0

## Hidden stats - used by the simulation but never shown to the player.
@export_group("Hidden")
## How injury-prone this wrestler is, independent of how fit they are right
## now (that's `condition`). 50 = average; higher = gets hurt more easily.
@export_range(0, 100) var injury_proneness: int = 50

## Physical profile
@export_group("Physical Profile")
@export var age: int = 25
@export var height_inches: int = 70    # e.g. 70 = 5'10"
@export var weight_lbs: int = 220
@export var gender: String = "Male"     # "Male" or "Female" - see simulation/divisions.gd
@export var nationality: String = "American"
## Phase 64 - the languages they speak (see simulation/languages.gd): empty until Languages.ensure fills in their native one (and
## maybe more) the first time anything asks, so older saves need nothing. A LANGUAGE COURSE (Training.start_language_course) in
## progress: the language ("" = none) and the weeks left.
@export var languages: Array[String] = []
@export var language_course: String = ""
@export var language_course_weeks: int = 0
## Hair (see the "Hair vs. Hair" stipulation in MatchTypes): one of HAIR_STYLES. The loser of a hair match is shaved, and it grows
## back to "Short" on `shaved_until_day`, then to "Medium" 60 days later (see GameState._update_hair). -1 = not growing back.
@export var hair_style: String = "Medium"
@export var shaved_until_day: int = -1
@export var is_naturally_bald: bool = false
## (Phase 84) WORKER BOUNDARIES - what they will and won't do in the ring: BOUNDARY_KEYS -> true (will) / false (won't). Rolled by
## WrestlerGenerator.roll_boundaries; a key that isn't there reads as BOUNDARY_DEFAULTS (willing, except the opt-in bra_and_panties), so
## an older save's wrestlers book exactly as before. MatchTypes.check_boundaries enforces them.
@export var boundaries: Dictionary = {}
const BOUNDARY_KEYS: Array[String] = ["blade", "hair", "hardcore", "intergender", "mask", "high_risk", "squash", "job", "bra_and_panties"]
const BOUNDARY_DEFAULTS: Dictionary = {"bra_and_panties": false}
## The profile's labels, and the refusal's words ("... will not <action>").
const BOUNDARY_LABELS: Dictionary = {
	"blade": "Blading", "hair": "Hair wagers", "hardcore": "Extreme hardcore", "intergender": "Intergender bouts", "mask": "Mask wagers",
	"high_risk": "High-risk stunts", "squash": "Squash losses", "job": "Unprotected jobs", "bra_and_panties": "Bra & Panties matches",
}
const BOUNDARY_ACTIONS: Dictionary = {
	"blade": "bleed deliberately", "hair": "put their hair on the line", "hardcore": "work an extreme hardcore match",
	"intergender": "wrestle someone of the other gender", "mask": "put their mask on the line", "high_risk": "take high-risk cage or ladder bumps",
	"squash": "be squashed", "job": "lose clean with no storyline behind it", "bra_and_panties": "work a Bra & Panties match",
}
## Title-shot briefcase (phase 48 - won in a "Briefcase Ladder" match, see MatchTypes.apply_briefcase_stakes): the title it's good for
## (a title_name, or "Any" for any singles championship), the day it was won, and the last day it can be cashed in (-1 = none held).
## Cashing it in (event_detail_screen) sets briefcase_deadline_day back to -1.
@export var briefcase_title: String = ""
@export var briefcase_won_day: int = -1
@export var briefcase_deadline_day: int = -1

## Training (see simulation/training.gd) and the academy (simulation/development.gd).
@export_group("Training")
@export var training_focus: String = "Balanced"     # one of Training.FOCUSES
@export var training_intensity: String = "Normal"   # one of Training.INTENSITIES
@export var gains_this_month: int = 0               # attribute points gained this month...
@export var gains_last_month: int = 0               # ...and last month (for the Training screen)
@export var academy_months: int = 0                 # months spent in the developmental academy
@export var last_treatment_day: int = -100          # day of the last medical treatment (one a week)
## Phase 58 - a drill inside the focus (one of Training.DRILLS; "None" = the focus alone): its attributes get the lion's share of the rolls.
@export var training_drill: String = "None"
## Phase 58 - ring rust (see Medical): the layoff (days out of the ring) behind the rust they are carrying (0 = none), and how many matches
## it takes to shake off what's left.
@export var ring_rust_days: int = 0
@export var rust_matches_left: int = 0
## Phase 58 - the plan for the current injury ("" = none chosen, "rehab" = conservative rehab, "surgery" = elective surgery - see Medical),
## and until when a wrestler rushed back by intensive rehab is at extra risk of getting hurt again (-1 = not at risk).
@export var injury_plan: String = ""
@export var rushed_until_day: int = -1
## Phase 74 - BODY HEALTH: six zones (BODY_PARTS), 0-100 each (100 = sound). Matches wear down the zones their stipulation punishes
## (MatchEngine.get_match_wear), every day heals them a little (Medical.daily_update), and a zone below Medical.COMPROMISED_LEVEL makes a
## named injury there likelier (Medical.pick_injury). Read and write it through get_body_part_condition / damage_body_part, which fill in a
## missing zone at 100. The injury they are carrying, by name and zone ("" = none, or an unnamed one).
@export var body_health: Dictionary = {"head": 100, "neck": 100, "torso": 100, "arms": 100, "legs": 100, "back": 100}
## (Phase 115) CAREER-LONG DAMAGE: a zone a serious injury has scarred, and the most it can heal back to ({part: ceiling}; missing = 100) -
## see Medical.scar. A defaulted export.
@export var body_scars: Dictionary = {}
@export var injury_name: String = ""
@export var injury_part: String = ""
## The advanced clauses in their current deal (phase 53 - see Contracts.get_clauses): {"wage_floor", "win_bonus", "injury_protection",
## "since_day", "settled_day"}, {} for none. (They used to live in object metadata; Contracts moves an older save's across the first time
## they are read.)
@export var contract_clauses: Dictionary = {}
## Phase 58 - the academy (see Development): weeks left on a trainee's academy deal (-1 = not set yet - a trainee from an older save is given
## a fresh deal), their loyalty to the academy (0-100; -1 = not set yet), the rival sniffing around a ready trainee ("" = nobody), the day of
## their last academy showcase match and how many they have worked.
@export var academy_deal_weeks: int = -1
@export var academy_loyalty: int = -1
@export var academy_interest: String = ""
@export var last_showcase_day: int = -999
@export var showcase_matches: int = 0

## Scouting - only matters for free agents you haven't signed. A fixed piece
## of noise (-15 to +15) in what a report says about their potential; a good
## Scout shrinks it (see FreeAgency.estimate_potential). Ignored once signed.
@export_group("Scouting")
@export var scouting_error: int = 0
## The same, for how their CURRENT ability reads (-8 to +8): a good scout shrinks it.
@export var ability_error: int = 0

## Potential - the ceiling this wrestler could develop toward, distinct
## from their current overall rating. Like FM's PA (Potential Ability).
## Development toward this isn't simulated yet - it's just a static ceiling
## for now, until a training/development system exists.
@export_group("Potential")
@export_range(0, 100) var potential_rating: float = 50.0

## Contract
@export_group("Contract")
@export var salary_per_show: int = 500
@export var contract_weeks_remaining: int = 52
## "Written", "Verbal" or "Exclusive" (see Contracts.CONTRACT_TYPES for what each means).
@export var contract_type: String = "Written"
## Their share of merchandise sales as a percentage (0-15, see Contracts.MERCH_CUT_MAX): paid out of each show's merchandise income.
@export_range(0, 15) var merch_cut: int = 0
## The day (GameState.get_total_days_elapsed) they joined your promotion; the days from earlier stints with you are in `tenure_banked_days`.
## Together they are their "Time with Company" (Contracts.get_tenure_days).
@export var signed_total_days: int = 0
@export var tenure_banked_days: int = 0

## Affiliations - referenced by name for now. Full Tag Team/Stable/Manager
## management screens don't exist yet (those sidebar sections are still
## "Coming Soon") - this just stores the data so it's ready when they do.
@export_group("Affiliations")
@export var tag_team_name: String = ""
@export var stable_name: String = ""
@export var manager_name: String = ""

## Career History
@export_group("Career History")
@export var career_matches: int = 0
@export var career_wins: int = 0
@export var career_losses: int = 0
@export var career_draws: int = 0
@export var career_dqs: int = 0
@export var title_reigns: Array[TitleReign] = []
## Year-end awards won (see Career.yearly_awards / choose_award): [{"year", "award", "detail"}, ...].
@export var accolades: Array[Dictionary] = []

## Life story: birthdays, retirement, who they work for, who they are related to, and
## how they feel about the player's promotion. See simulation/lifecycle.gd,
## contracts.gd, promises.gd, requests.gd and families.gd.
@export_group("Life")
@export_range(1, 12) var birth_month: int = 1        # their age goes up when this month starts
@export var retired: bool = false
@export var retired_on: String = ""                  # e.g. "14 March 2027"
@export var retirement_reason: String = ""           # "Age" or "Injury"
## The day they will hang up their boots (-1 = not planning to). Set at a birthday for the
## old, or by a career-ending injury.
@export var retire_on_day: int = -1
## Phase 61: whether the one "One More Run" talk (Lifecycle.talk_out_of_retirement) has been had.
@export var one_more_run_used: bool = false
## Who employs them when they aren't on your roster and aren't a free agent (a rival).
@export var employer: String = ""
## Phase 61 - a LOAN (see Contracts' loans): "out" (yours, working for `loan_employer` - a rival - until the loan ends) or "in" (a rival's,
## `loan_employer`, working for you); "" = not on loan. Weeks left, and the fee that changed hands.
@export var loan_direction: String = ""
@export var loan_employer: String = ""
@export var loan_weeks_remaining: int = 0
@export var loan_fee: int = 0
@export var ever_yours: bool = false                 # has worked for the player's promotion
## Phase 63 - TRAVEL RELUCTANCE (see Contracts' travel section): the region they live in (a key of Market.REGIONS; "" = not settled
## yet - Contracts.get_home_region fills it in lazily, so older saves need nothing), whether they are a homebody who hates life on the
## road (older veterans and family people more often), and whether their current deal limits them to dates in their home region.
@export var home_region: String = ""
@export var dislikes_travel: bool = false
@export var limited_dates: bool = false
@export var serious_injuries: int = 0
## How they feel about your promotion, 0-100 (50 = neutral). Falls when you release
## them or break a promise; low enough and they won't work for you.
@export_range(0, 100) var opinion_of_you: int = 50
## How they feel about the PROMOTION itself (pay, security, how the company treats people), 0-100 (50 = neutral): institutional loyalty,
## as opposed to `opinion_of_you`, their relationship with the booker. See Contracts.get_loyalty.
@export_range(0, 100) var company_opinion: int = 50
## After talks break down they won't negotiate until this day.
@export var no_deal_until_day: int = -1
## Days between requests (they don't pester you every week).
@export var next_request_day: int = 0
## Relatives: [{"relation": "Father", "name": "Rick Steele"}, ...]
@export var family: Array[Dictionary] = []
## Things you have promised them (see Promises).
@export var promises: Array[Dictionary] = []

## Who they like and dislike, and how they feel about their gimmick. See
## simulation/relationships.gd and simulation/gimmicks.gd.
@export_group("Character")
## Bonds with other people (wrestlers, and staff they are fond of or hate), by name:
## {"Other Name": {"v": -100..100, "why": String, "day": int, "med": int}}. Kept the same
## on both sides for two wrestlers. +25 and up are friends, -25 and down dislike each other,
## -60 and down refuse to work together. Only the notable ones are stored.
@export var relationships: Dictionary = {}
## (Phase 109) Their backstage lobbying, if any ({} = none): {"kind" ("push" / "bury"), "target", "since_day", "until_day", "wins",
## "losses"} - see Politics. A defaulted export.
@export var agenda: Dictionary = {}
## How they feel about their own gimmick, 0-100 (low = unhappy, they may ask to change it).
@export_range(0, 100) var gimmick_liking: int = 60
## How the fans feel about the gimmick, 0-100 (moves slowly; a new gimmick starts cold).
@export_range(0, 100) var gimmick_over: int = 50
@export var gimmick_since_day: int = 0          # the day they started this gimmick
## (Phase 112) The line the crowd chants with them ("" = none) - see Gimmicks.get_catchphrase_bonus. A defaulted export.
@export var catchphrase: String = ""
@export var last_gimmick_change_day: int = -999

## Who they are backstage (see simulation/personalities.gd): Professional, Ambitious, Loyal, Volatile or Laid-back. It decides how well they get on with a mentor or a mentee.
@export var personality: String = "Professional"

## Mentorship (see simulation/mentorship.gd): a veteran (34+) with good ring psychology and leadership can mentor a wrestler under 25. It is stored on the mentee.
@export_group("Mentorship")
@export var mentor_name: String = ""
@export var mentor_since_day: int = 0
## The days (GameState.get_total_days_elapsed) of their most recent injuries, newest last (at most 6) - for the physio's "recurring injury" warnings.
@export var injury_dates: Array[int] = []

## Legends and the Hall of Fame (see simulation/hall_of_fame.gd and legends.gd): the day they retired (total days elapsed; long ago for a legend a new game
## starts with), the year they were inducted (0 = not in the Hall), how many times a deserving legend was passed over, and the last day they appeared on
## one of your shows as a special guest.
@export_group("Legend")
@export var retired_total_days: int = 0
@export var hall_of_fame_year: int = 0
@export var hall_snubs: int = 0
@export var last_legend_day: int = -9999

## Ring name and alter-egos (see simulation/personas.gd). `wrestler_name` is the person's real name and their internal identity: everything
## (matches, titles, bonds) refers to them by it, so it never changes. What the fans call them is `ring_name` ("" = they use their real name).
## A wrestler can have alternate PERSONAS - "the Mick Foley dynamic": the same person, a different character with its own ring name, gimmick,
## face/heel side and its own fans. The live fields (`ring_name`, `gimmick`, `disposition`, `gimmick_liking`, `gimmick_over`, `gimmick_since_day`)
## always belong to the ACTIVE persona, so everything that reads them just works. `personas` is empty for an ordinary wrestler; otherwise it
## holds every persona (the one being used too, as it was last saved - see Personas.switch) and `active_persona` says which is live.
## Each: {"name": String, "gimmick", "disposition", "liking", "over", "since": int, "used_day": int, "masked": bool}.
## `masked` is the live flag of the ACTIVE persona too: it works under a mask, so the fans don't know who is under it (see the masked storylines in Storylines).
@export_group("Personas")
@export var ring_name: String = ""
@export var masked: bool = false
@export var personas: Array[Dictionary] = []
@export var active_persona: int = 0
@export var last_name_change_day: int = -999

## Moves
@export_group("Moves")
@export var finisher: WrestlingMove = null
@export var signature_moves: Array[WrestlingMove] = []


## What the fans call them: the ring name of their active persona, or their real name.
func get_display_name() -> String:
	return ring_name if ring_name != "" else wrestler_name


## The gimmick of the persona they are working as right now.
func get_active_gimmick() -> String:
	return gimmick


## The face / heel / tweener side of the persona they are working as right now.
func get_active_disposition() -> String:
	return disposition


## Raises (positive) or lowers (negative) condition, keeping it within 0-100.
## Matches, recovery and (later) training all go through this.
func change_condition(amount: int) -> void:
	condition = clampi(condition + amount, 0, 100)


## Phase 74 - the six body zones, in the order the Medical screen shows them.
const BODY_PARTS: Array[String] = ["head", "neck", "torso", "arms", "legs", "back"]


## Fills in any zone missing from body_health at 100 (a hand-made or older wrestler), so every zone can be read and shown.
func ensure_body_health() -> void:
	for part in BODY_PARTS:
		if not body_health.has(part):
			body_health[part] = 100


## How sound one zone is, 0-100 (100 for a zone they have no record of).
func get_body_part_condition(part: String) -> int:
	return int(body_health.get(part, 100))


## Wears one zone down by `amount` (a negative amount heals it), keeping it within 0 and the zone's ceiling - 100, or lower for a zone a
## serious injury has scarred (phase 115 - get_body_part_cap). Unknown zones are ignored.
func damage_body_part(part: String, amount: int) -> void:
	if not BODY_PARTS.has(part):
		return
	body_health[part] = clampi(get_body_part_condition(part) - amount, 0, get_body_part_cap(part))


## (Phase 115) The most a zone can heal back to: 100, less what old serious injuries took for good (body_scars).
func get_body_part_cap(part: String) -> int:
	return int(body_scars.get(part, 100))


## Returns an overall rating (CA) as the average of all six in-ring styles.
func get_overall_rating() -> float:
	return (brawling + technical + submission + high_flying + hardcore + powerhouse) / 6.0


func is_female() -> bool:
	return gender == "Female"


## (Phase 84) Will they do this (a BOUNDARY_KEYS key)? A Bra & Panties match is for women only - a man never "will".
func will_do(boundary_key: String) -> bool:
	if boundary_key == "bra_and_panties" and not is_female():
		return false
	return bool(boundaries.get(boundary_key, BOUNDARY_DEFAULTS.get(boundary_key, true)))


## (Phase 84) Every boundary that applies to them -> will_do (bra_and_panties only for women), in BOUNDARY_KEYS order.
func get_boundary_summary() -> Dictionary:
	var summary: Dictionary = {}
	for key in BOUNDARY_KEYS:
		if key == "bra_and_panties" and not is_female():
			continue
		summary[key] = will_do(key)
	return summary


## Whether they have any hair to put on the line in a hair match.
func has_hair_to_lose() -> bool:
	return hair_style != "Bald / Shaved" and not is_naturally_bald


## Whether they hold a title-shot briefcase that can still be cashed in.
func has_briefcase() -> bool:
	return briefcase_deadline_day > GameState.get_total_days_elapsed()


## Formats height as feet/inches, e.g. 70 -> "5'10\"".
func get_height_display() -> String:
	@warning_ignore("integer_division")
	var feet: int = height_inches / 12
	var inches: int = height_inches % 12
	return "%d'%d\"" % [feet, inches]


## Categorizes weight into a division, like EWR/TEW-style weight classes.
## (Phase 100) By division: the men's bands and the women's own (Physique.MEN_CLASSES / WOMEN_CLASSES).
func get_weight_class() -> String:
	return Physique.get_weight_class(self)
