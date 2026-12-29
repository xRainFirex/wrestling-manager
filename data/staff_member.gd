extends Resource
class_name StaffMember

## One person on the backstage payroll (or looking for work). See
## simulation/staff.gd for what each role does and simulation/staff_profile.gd for
## the attributes. All fields are @export so they're written to save files.

## Months a new hire takes to settle in (see get_effective_ability).
const SETTLE_MONTHS: int = 3
## The roles that can take wrestlers on one-on-one (see assigned_wrestlers), and how many each.
const COACHING_ROLES: Array[String] = ["Head Trainer", "Strength Coach", "Promo Coach", "Development Coach"]
const MAX_TRAINEES: int = 2

@export var staff_name: String = ""
## One of Staff.ROLE_NAMES.
@export var role: String = "Road Agent"
@export var age: int = 40
@export var nationality: String = "American"
## Phase 64 - the languages they speak (see simulation/languages.gd; a Translator has two or three). Empty until Languages.ensure
## fills it in the first time anything asks, so older saves need nothing.
@export var languages: Array[String] = []
## Scouts only: which part of the world they cover, a NamePool bank key ("anglo"/"latino"/
## "japanese"/"german") - "" means they aren't assigned one, and just add to the general
## scouting strength. See Scouting.TERRITORY_LABELS and Staff.get_territory_strength.
@export var scout_region: String = ""
## (Phase 115) A Scout's brief: the wrestling style to look for ("" = whatever is best) - see FreeAgency._refill. A defaulted export.
@export var scout_focus: String = ""

## How good they are at their job, 0-100 (shown as stars): the weighted average of
## the attributes their role cares about (see StaffProfile.compute_ability). Most staff
## effects scale with this.
@export_range(0, 100) var ability: int = 50
## Their attribute profile: StaffProfile key -> 0-100 (coaching, scouting, mental and
## knowledge, like a Football Manager staff profile). Empty for hand-made test staff.
@export var attributes: Dictionary = {}
## One of StaffProfile.PERSONALITIES: a small twist on how they behave.
@export var personality: String = "Professional"
## Coaches only: the wrestling style they coach best (derived from their attributes).
@export var specialty: String = ""

@export var salary_per_month: int = 0
## Months left on the contract. Candidates on the job market carry the
## length they're offering (12).
@export var contract_months_remaining: int = 12

## Current happiness, 0-100. Unhappy staff work worse and leave when their
## contract ends.
@export_range(0, 100) var morale: int = 60
## Hidden: how content they are by nature (higher = happier baseline).
@export_range(0, 100) var loyalty: int = 50
## Months in this job. New hires are a little rusty until they've settled in.
@export var months_in_role: int = 12
## Their age goes up when this month starts (see Aging).
@export_range(1, 12) var birth_month: int = 1
## How they feel about your promotion, 0-100 (50 = neutral). Falls when you release them.
@export_range(0, 100) var opinion_of_you: int = 50
## How they feel about the promotion itself, as opposed to you (see Contracts.get_loyalty).
@export_range(0, 100) var company_opinion: int = 50
## The day they joined your promotion (GameState.get_total_days_elapsed): their "Time with Company".
@export var signed_total_days: int = 0
## After talks break down they won't negotiate until this day.
@export var no_deal_until_day: int = -1
## A retired wrestler who has moved into backstage work ("Former champion", ...).
@export var former_wrestler: bool = false
@export var career_note: String = ""
## Coaches only: the wrestlers (by name) they coach one-on-one, at most MAX_TRAINEES. Their
## training rolls in this coach's area count 1.5x (see Staff._train_roster).
@export var assigned_wrestlers: Array[String] = []
## Phase 62 - REPUTATION (see Staff' staff history): where they worked before you, [{"promotion", "role", "years"}] oldest first, and
## what they have won or been part of (text, e.g. "Storyline of the Year: X (2027)"). Given to new staff when they are made; a member from an
## older save gets theirs the first time it is read (Staff.ensure_history). Achievements with you are added as they happen.
@export var career_history: Array[Dictionary] = []
@export var trophies: Array[String] = []
## (Phase 113) A rival promotion courting them ({} = nobody): {"rival", "salary" (a month), "expires_day"}. Renewing them for at least that
## much before it expires keeps them (Staff.renew); otherwise they leave for the rival (Staff.monthly_update). A defaulted export.
@export var rival_offer: Dictionary = {}
@export var history_ready: bool = false


## Their ability after morale and settling in: 100% morale = full ability, 0% morale
## = 70% (Discipline softens that: a disciplined person's work suffers less from low
## morale), and a new hire works at 85-100% for their first three months (a more
## Adaptable person settles quicker).
func get_effective_ability() -> float:
	var morale_factor: float = 0.7 + 0.3 * morale / 100.0
	var discipline: float = float(attributes.get("discipline", 0))
	morale_factor = 1.0 - (1.0 - morale_factor) * (1.0 - 0.5 * discipline / 100.0)
	var settle_factor: float = 1.0
	if months_in_role < SETTLE_MONTHS:
		var adaptability: float = float(attributes.get("adaptability", 0))
		settle_factor = minf(1.0, 0.85 + 0.05 * months_in_role + 0.1 * adaptability / 100.0)
	return ability * morale_factor * settle_factor


## True while they are still getting used to the job.
func is_settling() -> bool:
	return months_in_role < SETTLE_MONTHS


## True if they coach and still have room for another one-on-one trainee.
func can_assign_wrestler() -> bool:
	return COACHING_ROLES.has(role) and assigned_wrestlers.size() < MAX_TRAINEES
