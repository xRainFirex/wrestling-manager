extends RefCounted
class_name Aging

## The rules for getting older - pure logic, no UI. Everyone in the business ages: on the
## month of their birthday their age goes up by one and their abilities shift a little.
## Called from Lifecycle (every 1st of the month).
##
## WRESTLERS follow a career arc:
## - up to 25: still filling out. Physical attributes and (below potential) the wrestling
##   styles improve, and ring psychology starts to come.
## - 26-30: the prime. Little changes; experience adds a little psychology.
## - 31-34: the body starts to go (speed, agility, balance, aerial ability, stamina,
##   fitness, resilience), the high-flying and hardcore styles first.
## - 35-39: a steady decline, though technical and submission work lasts (and ring
##   psychology keeps improving).
## - 40+: a steep decline.
## A good Head Trainer or Strength Coach slows the decline of wrestlers on your roster.
## Potential stops mattering as they age: past 32 it shrinks to what they are now.
## Then RETIREMENT: from 35 there is a rising chance each birthday (halved for stars),
## and a serious injury can end a career on the spot.
##
## STAFF change far less: while young-ish they pick up experience (a point or two in some
## attributes a year), and only in their late fifties do adaptability and determination
## begin to slip. They retire from their sixties.

const PHYSICAL_DECLINE: Array[String] = ["speed", "agility", "balance", "aerial_ability", "stamina", "fitness", "resilience"]
const STYLE_DECLINE: Array[String] = ["high_flying", "hardcore", "powerhouse", "brawling"]
const SKILL_STYLES: Array[String] = ["technical", "submission"]


## Happy birthday: one year older, and a year of change. `protection` (0-1) is how much
## your coaches slow the decline. Returns the net change in physical attributes (negative =
## lost ground).
static func birthday(w: Wrestler, protection: float = 0.0) -> int:
	w.age += 1
	return annual_change(w, protection)


static func annual_change(w: Wrestler, protection: float = 0.0) -> int:
	var age: int = w.age
	var physical_change: int = 0
	var decline_scale: float = 1.0 - 0.4 * clampf(protection, 0.0, 1.0)

	# (After phase 100) The build steers the body's arc (Physique): a young body grows less into what its build costs, and in decline
	# that goes first while what the build gives lasts.
	if age <= 25:
		for stat in Staff.PHYSICAL_ATTRIBUTES:
			if randf() < 0.4 * Physique.get_gain_chance(w, stat):
				physical_change += _bump(w, stat, randi_range(1, 2))
		if w.get_overall_rating() < w.potential_rating:
			for i in range(2):
				_bump(w, MatchEngine.STYLES[randi() % MatchEngine.STYLES.size()], randi_range(1, 2))
		for stat in Staff.RING_PSYCHOLOGY:
			if randf() < 0.3:
				_bump(w, stat, 1)
	elif age <= 30:
		for i in range(2):
			var grown: String = Staff.PHYSICAL_ATTRIBUTES[randi() % Staff.PHYSICAL_ATTRIBUTES.size()]
			if randf() < 0.4 * Physique.get_gain_chance(w, grown):
				physical_change += _bump(w, grown, 1)
		if w.get_overall_rating() < w.potential_rating and randf() < 0.5:
			_bump(w, MatchEngine.STYLES[randi() % MatchEngine.STYLES.size()], 1)
		for i in range(3):
			if randf() < 0.3:
				_bump(w, Staff.RING_PSYCHOLOGY[randi() % Staff.RING_PSYCHOLOGY.size()], 1)
	else:
		var chance: float = 0.30 if age <= 34 else (0.55 if age <= 39 else 0.80)
		var most: int = 1 if age <= 34 else (2 if age <= 39 else 3)
		chance *= decline_scale
		for stat in PHYSICAL_DECLINE:
			if randf() < chance * Physique.get_decline_scale(w, stat):
				physical_change += _bump(w, stat, -randi_range(1, most))
		if randf() < chance * 0.6 * Physique.get_decline_scale(w, "strength"):
			physical_change += _bump(w, "strength", -1)
		for stat in STYLE_DECLINE:
			if randf() < chance * 0.8 * Physique.get_decline_scale(w, stat):
				_bump(w, stat, -randi_range(1, most))
		for stat in SKILL_STYLES:
			if randf() < chance * 0.35:
				_bump(w, stat, -1)
		# Experience keeps helping until the very end of a career.
		if age <= 38:
			for i in range(2):
				if randf() < 0.3:
					_bump(w, Staff.RING_PSYCHOLOGY[randi() % Staff.RING_PSYCHOLOGY.size()], 1)
		if age >= 33:
			w.injury_proneness = mini(w.injury_proneness + 1, 100)

	# Potential fades with age: there is no more room to grow.
	if age >= 29:
		w.potential_rating = maxf(w.get_overall_rating(), w.potential_rating - randf_range(1.0, 3.0))
	if age >= 33:
		w.potential_rating = minf(w.potential_rating, w.get_overall_rating() + 2.0)
	return physical_change


## Adds `amount` (may be negative) to an attribute, keeping it between 1 and 100. Returns
## how much it actually changed.
static func _bump(w: Wrestler, stat: String, amount: int) -> int:
	var before: int = int(w.get(stat))
	var after: int = clampi(before + amount, 1, 100)
	w.set(stat, after)
	return after - before


## The chance (0-1) that a wrestler decides to retire at this birthday.
static func retirement_chance(w: Wrestler) -> float:
	if w.age < 35:
		return 0.0
	if w.age >= 50:
		return 1.0
	var chance: float = 0.03 * (w.age - 33)
	if w.get_overall_rating() >= 70.0:
		chance *= 0.5
	return clampf(chance, 0.0, 1.0)


## The chance that a nobody who is not working for you gives up on the business at this
## birthday (nobody has heard of them and they aren't getting better). Keeps the world from
## filling up with wrestlers who will never make it.
static func washout_chance(w: Wrestler) -> float:
	if w.age >= 26 and w.popularity < 30 and w.get_overall_rating() < 45.0 and not w.ever_yours:
		return 0.12
	return 0.0


## The chance that a SERIOUS injury ends a career: higher for the older and the
## already battered.
static func career_ending_chance(w: Wrestler) -> float:
	return clampf(0.10 + 0.02 * maxi(w.age - 28, 0) + 0.05 * w.serious_injuries, 0.0, 0.6)


# --- Staff -------------------------------------------------------------------------------------

## A member of staff's birthday: a year older, and (if they have a profile) a little more
## experienced - or, late in life, a little slower to adapt.
static func staff_birthday(member: StaffMember) -> void:
	member.age += 1
	if member.attributes.is_empty():
		return
	var attrs: Dictionary = member.attributes
	var keys: Array = attrs.keys()
	var role_keys: Array = StaffProfile.expand_keys(member.role).keys()
	if member.age < 50:
		# Experience: a point in two of the things their job is judged on, and one anywhere.
		for i in range(3):
			var pool: Array = role_keys if (i < 2 and not role_keys.is_empty()) else keys
			var key: String = pool[randi() % pool.size()]
			if randf() < 0.55:
				attrs[key] = mini(int(attrs.get(key, 0)) + 1, 95)
	elif member.age < 58:
		if randf() < 0.25:
			var key: String = keys[randi() % keys.size()]
			attrs[key] = mini(int(attrs.get(key, 0)) + 1, 95)
	else:
		if randf() < 0.35:
			attrs["adaptability"] = maxi(int(attrs.get("adaptability", 0)) - 1, 1)
		if randf() < 0.20:
			attrs["determination"] = maxi(int(attrs.get("determination", 0)) - 1, 1)
		if member.age >= 66 and randf() < 0.30:
			attrs["fitness"] = maxi(int(attrs.get("fitness", 0)) - 1, 1)
	member.ability = clampi(StaffProfile.compute_ability(member.role, attrs), 15, 98)
	if member.role == "Head Trainer" or member.role == "Development Coach":
		member.specialty = StaffProfile.get_best_style(member)


## The chance (0-1) that a member of staff retires at this birthday.
static func staff_retirement_chance(member: StaffMember) -> float:
	if member.age < 62:
		return 0.0
	if member.age >= 72:
		return 1.0
	return clampf(0.10 + 0.06 * (member.age - 62), 0.0, 1.0)
