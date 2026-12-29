extends RefCounted
class_name Training

## The rules for how each wrestler is trained - pure logic, no UI. The settings
## live on the Wrestler (training_focus, training_intensity); the Training screen
## edits them. The actual development happens in Staff._train_roster, which asks
## this class how hard and in what direction each wrestler is being pushed.
##
## - FOCUS points a wrestler's training at one area: Ring Skill (in-ring styles),
##   Ring Psychology (selling, vision, teamwork...), Physical, or Character (charisma,
##   mic skills, star power). The chosen area develops 2 to 2.5 times as fast; the
##   others develop half as fast. Balanced leaves everything as it is.
## - INTENSITY is how hard they work. Heavy training develops faster (x1.6) but
##   drains 5 points of condition a day (recovery usually gives back 3 or 4), so a
##   wrestler on Heavy who is also being booked gets worn down and hurt more easily.
##   Light training is gentle (x0.6). Anyone whose condition falls below 35, who is
##   injured, or who is resting doesn't train at all - and Heavy is ignored below 35.
## - Coaches still matter most: a track with nobody coaching it barely moves at all,
##   whatever the focus (see Staff).
## - (Phase 58) A DRILL narrows it further (Wrestler.training_drill, one of DRILLS): a handful of attributes - Selling, Aerial, Mic Work... -
##   that the coach whose track they belong to works on DRILL_PICK_CHANCE of the time (pick_drill_stat), with that track's rolls a little
##   likelier (get_drill_multiplier). A drill works with the coaches you have: a Mic Work drill needs a Promo Coach, and the Head Trainer is
##   still worse at a style they don't know well.
## - (Phase 64) LANGUAGE COURSES: a wrestler can be sent to learn a language (see the language course section and Languages).

const FOCUSES: Array[String] = ["Balanced", "Ring Skill", "Ring Psychology", "Physical", "Character"]

const FOCUS_INFO: Dictionary = {
	"Balanced": "A bit of everything. Nothing is neglected.",
	"Ring Skill": "In-ring styles: brawling, technical, submission, high flying, hardcore, powerhouse. Needs a Head Trainer.",
	"Ring Psychology": "Selling, vision, teamwork, anticipation and other match-telling skills. Needs a Head Trainer.",
	"Physical": "Strength, stamina, fitness, speed, agility, balance and resilience. Needs a Strength Coach.",
	"Character": "Charisma, mic skills, star power, flair and leadership. Needs a Promo Coach.",
}

## chance: multiplies every development roll.  drain: condition lost each day.
const INTENSITIES: Dictionary = {
	"Light": {"chance": 0.6, "drain": 0, "blurb": "Easy work. Slower gains, no extra wear."},
	"Normal": {"chance": 1.0, "drain": 0, "blurb": "The usual routine."},
	"Heavy": {"chance": 1.6, "drain": 5, "blurb": "Grinding hard. Faster gains, but it wears them down every day."},
}

const MIN_CONDITION_TO_TRAIN: int = 35

## Drills (phase 58): name -> the attributes it works on. Each attribute belongs to one coaching track (see get_stat_track).
const DRILLS: Dictionary = {
	"None": [],
	"Selling": ["selling"],
	"Psychology": ["vision", "anticipation", "decisions", "work_rate"],
	"Composure": ["composure", "concentration"],
	"Teamwork": ["teamwork"],
	"Brawling": ["brawling"],
	"Technical": ["technical", "submission"],
	"Aerial": ["high_flying", "aerial_ability", "agility"],
	"Hardcore": ["hardcore"],
	"Power": ["powerhouse", "strength"],
	"Conditioning": ["stamina", "fitness"],
	"Mic Work": ["mic_skills", "charisma"],
	"Showmanship": ["flair", "star_power"],
}
const DRILL_NAMES: Array[String] = ["None", "Selling", "Psychology", "Composure", "Teamwork", "Brawling", "Technical", "Aerial", "Hardcore", "Power", "Conditioning", "Mic Work", "Showmanship"]
## How often a track's roll goes to the drill's attributes (when the drill has some on that track), and how much likelier that track's rolls are.
const DRILL_PICK_CHANCE: float = 0.65
const DRILL_TRACK_BOOST: float = 1.25


## Is this wrestler in a state to train this week?
static func can_train(w: Wrestler) -> bool:
	return not w.is_injured and not w.is_resting and w.condition >= MIN_CONDITION_TO_TRAIN


static func get_intensity_info(w: Wrestler) -> Dictionary:
	# (Phase 75) A promotion with no proper training facility can't train Heavy: it counts as Normal.
	if not is_intensity_allowed(w.training_intensity):
		return INTENSITIES["Normal"]
	return INTENSITIES.get(w.training_intensity, INTENSITIES["Normal"])


# --- The training facility (phase 75 - see Boardroom's facilities) ----------------------------------------------------

## Level 0: condition recovery is x FACILITY_ZERO_RECOVERY and there is no Heavy training. Level 2+: +FACILITY_RECOVERY_BONUS condition a
## day. Every level scales the roster's training rolls (FACILITY_ROLL_MULTIPLIERS).
const FACILITY_ZERO_RECOVERY: float = 0.9
const FACILITY_RECOVERY_BONUS: int = 1
const FACILITY_ROLL_MULTIPLIERS: Array[float] = [0.9, 1.0, 1.15, 1.3, 1.45]


## Can anyone train at this intensity with the facility the promotion has? (Heavy needs level 1+.)
static func is_intensity_allowed(intensity: String) -> bool:
	return intensity != "Heavy" or Boardroom.get_training_facility_level() >= 1


static func get_facility_roll_multiplier_for(level: int) -> float:
	return FACILITY_ROLL_MULTIPLIERS[clampi(level, 0, FACILITY_ROLL_MULTIPLIERS.size() - 1)]


## Multiplies the roster's training rolls (Staff._train_roster).
static func get_facility_roll_multiplier() -> float:
	return get_facility_roll_multiplier_for(Boardroom.get_training_facility_level())


## A day's condition recovery (before training drain) after the facility's effect: level 0 loses a tenth of it (rounded at random, so
## the tenth is lost on average rather than never), level 2+ adds FACILITY_RECOVERY_BONUS.
static func apply_facility_to_recovery(recovery: int) -> int:
	var level: int = Boardroom.get_training_facility_level()
	if level <= 0:
		var scaled: float = recovery * FACILITY_ZERO_RECOVERY
		return int(floor(scaled)) + (1 if randf() < scaled - floor(scaled) else 0)
	if level >= 2:
		return recovery + FACILITY_RECOVERY_BONUS
	return recovery


## Multiplier on every development roll from the wrestler's intensity.
static func get_chance_multiplier(w: Wrestler) -> float:
	return float(get_intensity_info(w)["chance"])


## Multiplier on one coaching track's roll from the wrestler's focus. `track` is
## "head" (the Head Trainer's ring skill / psychology), "physical" or "character".
static func get_track_multiplier(w: Wrestler, track: String) -> float:
	if w.training_focus == "Balanced":
		return 1.0
	var matches: bool = (
		(track == "head" and (w.training_focus == "Ring Skill" or w.training_focus == "Ring Psychology"))
		or (track == "physical" and w.training_focus == "Physical")
		or (track == "character" and w.training_focus == "Character")
	)
	if not matches:
		return 0.5
	return 2.0 if track == "head" else 2.5


## What the Head Trainer's roll should improve for this wrestler: "skill" (an
## in-ring style), "psychology", or "" for the usual 50/50 mix.
static func get_head_mode(w: Wrestler) -> String:
	match w.training_focus:
		"Ring Skill":
			return "skill"
		"Ring Psychology":
			return "psychology"
	return ""


## Condition lost each day to training.
static func get_daily_drain(w: Wrestler) -> int:
	if w.is_injured or w.is_resting or w.condition < MIN_CONDITION_TO_TRAIN:
		return 0
	return int(get_intensity_info(w)["drain"])


## How far below their potential this wrestler is (0-100 points of overall rating).
static func get_potential_gap(w: Wrestler) -> float:
	return maxf(w.potential_rating - w.get_overall_rating(), 0.0)


## A word for the gap: "At potential", "Close", "Room to grow", "Lots of room".
static func get_gap_label(w: Wrestler) -> String:
	var gap: float = get_potential_gap(w)
	if gap < 2.0:
		return "At potential"
	if gap < 7.0:
		return "Close"
	if gap < 15.0:
		return "Room to grow"
	return "Lots of room"


# --- Drills (phase 58) ---------------------------------------------------------------------

## The coaching track an attribute is developed on: "head" (a style or ring psychology - the Head Trainer), "physical" (the Strength
## Coach) or "character" (the Promo Coach).
static func get_stat_track(stat: String) -> String:
	if Staff.PHYSICAL_ATTRIBUTES.has(stat):
		return "physical"
	if Staff.CHARACTER_ATTRIBUTES.has(stat):
		return "character"
	return "head"


## The wrestler's drill attributes that `track` develops ([] with no drill, or none on that track). A style already at their potential is
## left out (a style can't be trained past it).
static func get_drill_stats(w: Wrestler, track: String) -> Array[String]:
	var stats: Array[String] = []
	for stat in DRILLS.get(w.training_drill, []):
		if get_stat_track(String(stat)) != track:
			continue
		if MatchEngine.STYLES.has(stat) and w.get_overall_rating() >= w.potential_rating:
			continue
		stats.append(String(stat))
	return stats


## The attribute a `track` roll improves: one of the drill's (DRILL_PICK_CHANCE of the time, if it has any there), else `fallback`.
static func pick_drill_stat(w: Wrestler, track: String, fallback: String) -> String:
	var stats: Array[String] = get_drill_stats(w, track)
	if stats.is_empty() or randf() >= DRILL_PICK_CHANCE:
		return fallback
	return stats[randi() % stats.size()]


## A track with drill attributes on it rolls DRILL_TRACK_BOOST times as often.
static func get_drill_multiplier(w: Wrestler, track: String) -> float:
	return DRILL_TRACK_BOOST if not get_drill_stats(w, track).is_empty() else 1.0


## Which coach a drill needs, in words, for the Training screen ("Head Trainer", "Strength Coach and Promo Coach"...).
static func describe_drill(drill: String) -> String:
	var coaches: Array[String] = []
	for stat in DRILLS.get(drill, []):
		var coach: String = {"head": "Head Trainer", "physical": "Strength Coach", "character": "Promo Coach"}[get_stat_track(String(stat))]
		if not coaches.has(coach):
			coaches.append(coach)
	var stats: Array[String] = []
	for stat in DRILLS.get(drill, []):
		stats.append(String(stat).replace("_", " "))
	if stats.is_empty():
		return "No drill: the focus alone decides what they work on."
	return "Works on %s. Needs a %s." % [", ".join(PackedStringArray(stats)), " and a ".join(PackedStringArray(coaches))]


## (After phase 100) A gain chance below this (Physique.get_gain_chance) is worth warning about on the Training screen.
const BUILD_WARN_CHANCE: float = 0.8


## A warning when `drill` works on attributes the wrestler's build fights ("" when it doesn't): which ones, and roughly how many of the
## gains will stick. A build-defying athlete never gets one (Physique.get_build_lean).
static func describe_build_conflict(w: Wrestler, drill: String) -> String:
	return _describe_conflict(w, DRILLS.get(drill, []), "drill")


## The same warning for a focus: only "Physical" works build-shaped attributes (Staff.PHYSICAL_ATTRIBUTES, picked at random), so it
## names the ones their build fights.
static func describe_focus_build_conflict(w: Wrestler, focus: String) -> String:
	if focus != "Physical":
		return ""
	return _describe_conflict(w, Staff.PHYSICAL_ATTRIBUTES, "focus")


static func _describe_conflict(w: Wrestler, stats: Array, what: String) -> String:
	var fought: Array[String] = []
	var total: float = 0.0
	for stat in stats:
		var chance: float = Physique.get_gain_chance(w, String(stat))
		if chance < BUILD_WARN_CHANCE:
			fought.append(String(stat).replace("_", " "))
			total += chance
	if fought.is_empty():
		return ""
	var share: int = int(round(total / fought.size() * 100.0 / 5.0)) * 5
	return "Their build fights %s %s: at %d lbs (%s), only about %d%% of the gains in %s will stick." % [
		"this" if what == "drill" else "part of this", what, w.weight_lbs, Physique.get_division_word(w) + " " + w.get_weight_class().to_lower(),
		share, MatchTypes.join_names(fought)]


static func set_drill(w: Wrestler, drill: String) -> void:
	if DRILLS.has(drill):
		w.training_drill = drill


static func set_focus(w: Wrestler, focus: String) -> void:
	if FOCUSES.has(focus):
		w.training_focus = focus


static func set_intensity(w: Wrestler, intensity: String) -> void:
	if INTENSITIES.has(intensity):
		w.training_intensity = intensity


## Sets focus, intensity and/or drill for a group ("" leaves that one alone).
static func apply_to(wrestlers: Array, focus: String, intensity: String, drill: String = "") -> void:
	for w in wrestlers:
		if focus != "":
			set_focus(w, focus)
		if intensity != "":
			set_intensity(w, intensity)
		if drill != "":
			set_drill(w, drill)


# --- Language courses (phase 64) ---------------------------------------------------------------------
## A wrestler on your roster can be sent on an intensive LANGUAGE COURSE: LANGUAGE_COURSE_COST up front (booked as Overheads),
## LANGUAGE_COURSE_WEEKS later they speak it (weekly_language_courses, every Monday). One course at a time, any of
## Languages.LEARNABLE they don't already speak. They keep working and training as usual while they study.

const LANGUAGE_COURSE_COST: int = 3000
const LANGUAGE_COURSE_WEEKS: int = 12


## The languages a course could teach them (the learnable ones they don't speak yet).
static func get_course_options(w: Wrestler) -> Array[String]:
	var options: Array[String] = []
	for language in Languages.LEARNABLE:
		if not Languages.speaks(w, language):
			options.append(language)
	return options


## "" if they can be sent on a course in `language` now, or the reason not.
static func check_can_start_course(w: Wrestler, language: String) -> String:
	if not GameState.roster.has(w):
		return "%s isn't on your roster." % w.wrestler_name
	if w.language_course != "":
		return "%s is already learning %s (%s to go)." % [w.wrestler_name, w.language_course, UITheme.plural(w.language_course_weeks, "week")]
	if not Languages.LEARNABLE.has(language):
		return "There's no course in %s." % language
	if Languages.speaks(w, language):
		return "%s already speaks %s." % [w.wrestler_name, language]
	if GameState.finances != null and GameState.finances.balance < LANGUAGE_COURSE_COST:
		return "A course costs %s and you have %s." % [UITheme.money(LANGUAGE_COURSE_COST), UITheme.money(GameState.finances.balance)]
	return ""


## Sends them on the course (pays for it). Returns "" on success, or the reason it couldn't.
static func start_language_course(w: Wrestler, language: String) -> String:
	var problem: String = check_can_start_course(w, language)
	if problem != "":
		return problem
	Finances.record_expense("Overheads", LANGUAGE_COURSE_COST, "Language course: %s learning %s" % [w.wrestler_name, language])
	w.language_course = language
	w.language_course_weeks = LANGUAGE_COURSE_WEEKS
	return ""


## "Learning Japanese - 5 weeks to go", or "" when they aren't on a course.
static func describe_course(w: Wrestler) -> String:
	if w.language_course == "":
		return ""
	return "Learning %s - %s to go" % [w.language_course, UITheme.plural(w.language_course_weeks, "week")]


## Every Monday (from GameState._process_new_week): courses run a week on for your roster; a finished one adds the language.
## (Someone who leaves mid-course is paused, and picks it up again if they come back.)
static func weekly_language_courses() -> void:
	for w in GameState.roster:
		if w.language_course == "":
			continue
		w.language_course_weeks -= 1
		if w.language_course_weeks > 0:
			continue
		var learned: String = w.language_course
		w.language_course = ""
		w.language_course_weeks = 0
		if not Languages.speaks(w, learned):
			w.languages.append(learned)
		Inbox.post("Roster", "%s speaks %s" % [w.wrestler_name, learned],
			"%s has finished their language course and now speaks %s." % [w.wrestler_name, learned],
			"wrestler:%s" % w.wrestler_name, "course:%s:%s" % [w.wrestler_name, learned])


## Each month the gains counters roll over (this month becomes last month).
static func monthly_update() -> void:
	for w in GameState.roster + GameState.trainees:
		w.gains_last_month = w.gains_this_month
		w.gains_this_month = 0
