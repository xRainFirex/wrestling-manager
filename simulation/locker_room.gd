extends RefCounted
class_name LockerRoom

## THE LOCKER ROOM LEADER - pure logic, no UI. One respected veteran (GameState.locker_room_leader, a real name) can be pointed to as the locker room's
## own leader: someone with the age, the standing and the leadership to keep the room settled. It costs nothing to name one, but who you pick matters -
## EFFECTIVENESS (get_effectiveness, 0-1) comes from their leadership, their standing (Resistance.get_standing) and their personality (see Personalities;
## a Volatile leader barely helps at all, whatever their numbers). An effective leader:
##  - softens the morale hit the whole roster takes while the promotion is losing money (GameState._update_morale, get_slump_relief_multiplier);
##  - makes a backstage brawl less likely (Discipline.weekly_update, get_argument_multiplier);
##  - makes a younger wrestler less likely to blow up online (Social.get_chance, get_social_multiplier - only for someone under YOUNG_MAX_AGE, and never
##    for the leader themselves).
## They keep the job until you replace them, or they leave the promotion (on_wrestler_left).
##
## BRAND LEADERS (phase 65): with the roster split, each brand can have its own leader too (Brand.locker_room_leader - someone on that
## brand who passes the same bar; nobody leads two rooms). Their brand's wrestlers look to them rather than the promotion-wide leader
## (get_leader_for); the roster-wide effects use the room's average (get_room_effectiveness: each brand's own leader, or the promotion's
## leader where a brand has none). On the 1st of every month each brand leader sends a locker-room report (monthly_brand_reports):
## bubbling feuds, who is down, and whose differences they would sit down to settle.

const MIN_AGE: int = 32
const MIN_LEADERSHIP: int = 65
const MIN_STANDING: float = 50.0
const YOUNG_MAX_AGE: int = 25
## How much each effect shrinks at full effectiveness (1.0 minus this multiplies the base rate).
const MAX_SLUMP_RELIEF: float = 0.6
const MAX_ARGUMENT_REDUCTION: float = 0.5
const MAX_SOCIAL_REDUCTION: float = 0.5
## A Volatile leader is nearly useless; a Laid-back one is a little short of ideal; the rest lead as well as their numbers say.
const PERSONALITY_FACTOR: Dictionary = {"Professional": 1.0, "Loyal": 1.0, "Ambitious": 0.6, "Laid-back": 0.75, "Volatile": 0.15}
const START_MORALE_BONUS: int = 5


## "" if this wrestler could be named Locker Room Leader, or why not.
static func check_can_lead(w: Wrestler) -> String:
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	if w.age < MIN_AGE:
		return "%s is too young to be seen as a locker room leader (%d or older)." % [w.wrestler_name, MIN_AGE]
	if w.leadership < MIN_LEADERSHIP:
		return "%s isn't enough of a leader for the room to look to." % w.wrestler_name
	if Resistance.get_standing(w) < MIN_STANDING:
		return "%s isn't a big enough name yet." % w.wrestler_name
	if GameState.locker_room_leader == w.wrestler_name:
		return "%s already is the Locker Room Leader." % w.wrestler_name
	return ""


## The wrestlers who could be named leader right now, best fit (leadership + standing) first.
static func get_eligible() -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for w in GameState.roster:
		if check_can_lead(w) == "":
			found.append(w)
	found.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return get_effectiveness(a) > get_effectiveness(b))
	return found


## The current leader (a Wrestler), or null if there isn't one (self-heals if they are no longer on the roster).
static func get_leader() -> Wrestler:
	if GameState.locker_room_leader == "":
		return null
	var w: Wrestler = GameState.get_wrestler_by_name(GameState.locker_room_leader)
	if w == null or not GameState.roster.has(w):
		GameState.locker_room_leader = ""
		return null
	return w


static func is_leader(w: Wrestler) -> bool:
	return w != null and GameState.locker_room_leader == w.wrestler_name


## Names a new leader (replacing anyone already in the job). Returns "" or why not.
static func set_leader(w: Wrestler) -> String:
	var problem: String = check_can_lead(w)
	if problem != "":
		return problem
	GameState.locker_room_leader = w.wrestler_name
	w.morale = clampi(w.morale + START_MORALE_BONUS, 0, 100)
	Inbox.post("Roster", "%s is your Locker Room Leader" % w.wrestler_name,
		"The room looks to %s now. A respected leader keeps things settled when money is tight, cools backstage arguments before they boil over, and keeps the younger talent in line." % w.wrestler_name,
		"wrestler:%s" % w.wrestler_name, "", "Talent Relations")
	return ""


## Stands the leader down (no cost, no message - the player chose to).
static func clear_leader() -> void:
	GameState.locker_room_leader = ""


## They have left the promotion: if they were the leader, the room is without one, and it's worth knowing.
static func on_wrestler_left(w: Wrestler) -> void:
	if GameState.locker_room_leader == w.wrestler_name:
		GameState.locker_room_leader = ""
		Inbox.post("Roster", "The locker room has lost its leader",
			"%s is no longer with the promotion, and with them goes your Locker Room Leader. Name someone new from the Locker Room screen." % w.wrestler_name,
			"res://ui/screens/locker_room_screen.tscn", "", "Talent Relations")


## How good a leader they are, 0 (in name only) to 1 (as good as it gets).
static func get_effectiveness(w: Wrestler) -> float:
	if w == null:
		return 0.0
	var leadership_part: float = clampf(float(w.leadership) / 100.0, 0.0, 1.0)
	var standing_part: float = clampf(Resistance.get_standing(w) / 100.0, 0.0, 1.0)
	var personality_factor: float = float(PERSONALITY_FACTOR.get(w.personality, 0.8))
	return clampf((leadership_part * 0.55 + standing_part * 0.45) * personality_factor, 0.0, 1.0)


static func get_effectiveness_word(w: Wrestler) -> String:
	var value: float = get_effectiveness(w)
	if value >= 0.75:
		return "Outstanding"
	if value >= 0.5:
		return "Good"
	if value >= 0.25:
		return "Fair"
	return "In name only"


## (Phase 94) SITTING AT HOME. How many days without a match before a wrestler feels buried (their morale slips every week after - see
## GameState's weekly morale - and the inbox and staff meeting mention it): IDLE_DAYS, or IDLE_DAYS_LOWER_CARD for a lower-carder
## (Boardroom.is_opener) - with a 150-wrestler roster some of the lower card always sits out for a while, and they expect to.
const IDLE_DAYS: int = 56
const IDLE_DAYS_LOWER_CARD: int = 84


static func get_idle_limit(w: Wrestler) -> int:
	return IDLE_DAYS_LOWER_CARD if Boardroom.is_opener(w) else IDLE_DAYS


## Has this wrestler gone past their idle limit (and isn't hurt or resting)?
static func is_idle_too_long(w: Wrestler) -> bool:
	return not w.is_injured and not w.is_resting and GameState.get_total_days_elapsed() - w.last_match_day > get_idle_limit(w)


## (2026-10-12) Being in the red only drags a wrestler's morale down to here (GameState._update_morale): worried and grumbling, not refusing
## contracts. Without it the weekly hit had no floor, and every promotion that went into debt lost half its roster's morale within months,
## then its board's roster confidence, then the wrestlers themselves (three-year traces of MWE: average morale 64 -> about 20, roster
## about 190 -> 70). Anything else that hurts morale still can take it lower.
const DEBT_MORALE_FLOOR: int = 40


## Multiplies the morale hit the roster takes each week the promotion is in the red: 1.0 with no leader, down to 1 - MAX_SLUMP_RELIEF at the best.
static func get_slump_relief_multiplier() -> float:
	return 1.0 - MAX_SLUMP_RELIEF * get_room_effectiveness()


## Multiplies the weekly chance of a backstage brawl (see Discipline.weekly_update).
static func get_argument_multiplier() -> float:
	return 1.0 - MAX_ARGUMENT_REDUCTION * get_room_effectiveness()


## Multiplies a young wrestler's chance of an online outburst (see Social.get_chance). No effect on anyone YOUNG_MAX_AGE or older, or on the leader themselves.
## (Phase 65) The leader who counts is the one of their own brand, if it has one.
static func get_social_multiplier(candidate: Wrestler) -> float:
	var w: Wrestler = get_leader_for(candidate) if candidate != null else null
	if w == null or candidate == null or candidate == w or candidate.age > YOUNG_MAX_AGE:
		return 1.0
	return 1.0 - MAX_SOCIAL_REDUCTION * get_effectiveness(w)


# --- Brand leaders (phase 65) ----------------------------------------------------------------------------

## How settled the whole room is kept, 0-1: the promotion-wide leader's effectiveness - or, with a split roster where any brand has its
## own leader, the average over the brands (each brand's own leader, or the promotion's where it has none).
static func get_room_effectiveness() -> float:
	var main_leader: Wrestler = get_leader()
	var main_value: float = get_effectiveness(main_leader) if main_leader != null else 0.0
	if not Brands.is_split():
		return main_value
	var any_brand_leader: bool = false
	var total: float = 0.0
	for brand in GameState.brands:
		var own: Wrestler = get_brand_leader(brand)
		any_brand_leader = any_brand_leader or own != null
		total += get_effectiveness(own) if own != null else main_value
	return total / GameState.brands.size() if any_brand_leader else main_value


## The leader a wrestler looks to: their brand's own leader if it has one, else the promotion-wide leader (or null).
static func get_leader_for(w: Wrestler) -> Wrestler:
	if Brands.is_split():
		var brand: Brand = Brands.get_brand(w.brand)
		if brand != null:
			var own: Wrestler = get_brand_leader(brand)
			if own != null:
				return own
	return get_leader()


## A brand's own leader, or null (self-heals if they have left the roster or moved to another brand).
static func get_brand_leader(brand: Brand) -> Wrestler:
	if brand == null or brand.locker_room_leader == "":
		return null
	var w: Wrestler = GameState.get_wrestler_by_name(brand.locker_room_leader)
	if w == null or not GameState.roster.has(w) or w.brand != brand.brand_name:
		brand.locker_room_leader = ""
		return null
	return w


## "" if this wrestler could lead this brand's locker room, or why not: the same bar as the promotion's leader, on that brand, and not
## already leading another brand.
static func check_can_lead_brand(w: Wrestler, brand: Brand) -> String:
	if brand == null or not Brands.is_split():
		return "Split the roster into brands first."
	if w.brand != brand.brand_name:
		return "%s isn't on %s." % [w.wrestler_name, brand.brand_name]
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	if w.age < MIN_AGE:
		return "%s is too young to be seen as a locker room leader (%d or older)." % [w.wrestler_name, MIN_AGE]
	if w.leadership < MIN_LEADERSHIP:
		return "%s isn't enough of a leader for the room to look to." % w.wrestler_name
	if Resistance.get_standing(w) < MIN_STANDING:
		return "%s isn't a big enough name yet." % w.wrestler_name
	for other in GameState.brands:
		if other.locker_room_leader == w.wrestler_name:
			return "%s already leads the %s locker room." % [w.wrestler_name, other.brand_name]
	return ""


## The wrestlers who could lead this brand's room, best first.
static func get_brand_eligible(brand: Brand) -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for w in Brands.get_members(brand.brand_name):
		if check_can_lead_brand(w, brand) == "":
			found.append(w)
	found.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return get_effectiveness(a) > get_effectiveness(b))
	return found


static func set_brand_leader(brand: Brand, w: Wrestler) -> String:
	var problem: String = check_can_lead_brand(w, brand)
	if problem != "":
		return problem
	brand.locker_room_leader = w.wrestler_name
	w.morale = clampi(w.morale + START_MORALE_BONUS, 0, 100)
	Inbox.post("Roster", "%s leads the %s locker room" % [w.wrestler_name, brand.brand_name],
		"The %s locker room looks to %s now. Expect a report from them on the 1st of every month." % [brand.brand_name, w.wrestler_name],
		"wrestler:%s" % w.wrestler_name, "", "Talent Relations")
	return ""


static func clear_brand_leader(brand: Brand) -> void:
	if brand != null:
		brand.locker_room_leader = ""


## Every 1st of the month (from GameState): each brand leader's report on their room - the worst bad blood on the brand, who is down
## (morale under SLUMP_MORALE), and the pair they would sit down first (the worst pair that can be mediated).
const SLUMP_MORALE: int = 40
const REPORT_ITEMS: int = 3


static func monthly_brand_reports() -> void:
	if not Brands.is_split():
		return
	for brand in GameState.brands:
		var leader: Wrestler = get_brand_leader(brand)
		if leader == null:
			continue
		var feuds: Array[Dictionary] = []
		for pair in Relationships.get_roster_pairs(Relationships.FRIEND):
			if int(pair["v"]) <= Relationships.DISLIKE and pair["a"].brand == brand.brand_name and pair["b"].brand == brand.brand_name:
				feuds.append(pair)
		feuds.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["v"]) < int(y["v"]))
		var slumping: Array[Wrestler] = []
		for w in Brands.get_members(brand.brand_name):
			if w.morale < SLUMP_MORALE and w != leader:
				slumping.append(w)
		slumping.sort_custom(func(x: Wrestler, y: Wrestler) -> bool: return x.morale < y.morale)
		var lines: Array[String] = ["%s here, with the %s locker room report." % [leader.get_display_name(), brand.brand_name]]
		if feuds.is_empty():
			lines.append("No bad blood worth mentioning. The room is getting on.")
		else:
			var described: Array[String] = []
			for pair in feuds.slice(0, REPORT_ITEMS):
				described.append("%s and %s (%s)" % [pair["a"].wrestler_name, pair["b"].wrestler_name, Relationships.get_word(int(pair["v"])).to_lower()])
			lines.append("Bubbling feuds: %s." % "; ".join(described))
		if slumping.is_empty():
			lines.append("Nobody is badly down right now.")
		else:
			var names: Array[String] = []
			for w in slumping.slice(0, REPORT_ITEMS):
				names.append("%s (morale %d)" % [w.wrestler_name, w.morale])
			lines.append("Struggling: %s. They could use a win, a spot on the card or a word from you." % ", ".join(names))
		for pair in feuds:
			if Relationships.check_can_mediate(pair["a"], pair["b"]) == "":
				lines.append("My suggestion: sit %s and %s down before it boils over (the Locker Room screen)." % [pair["a"].wrestler_name, pair["b"].wrestler_name])
				break
		Inbox.post("Roster", "%s locker room report" % brand.brand_name, "\n\n".join(lines), "res://ui/screens/locker_room_screen.tscn",
			"brand_report:%s:%d" % [brand.brand_name, GameState.get_total_days_elapsed()], "%s (%s leader)" % [leader.wrestler_name, brand.brand_name])
