extends RefCounted
class_name Delegation

## (Phase 117) DELEGATION - pure logic, no UI. Jobs the player can hand to their staff instead of doing them by hand, like a football
## manager leaving training or contracts to an assistant. The Staff screen's Delegation tab (DelegationPanel) picks who does each; the choices live on
## GameState.staff_state.delegation (StaffState). Each job (AREAS) can be done by one or more staff ROLES ("roles", else "role"): the player
## picks WHO does it from everyone in those roles (get_candidates; set_delegate - the screen's drop-down), and it comes back to the player,
## with an Inbox note, if that person leaves or changes to a role that can't do it (get_delegate). How WELL the job is
## done follows the delegate's ability (get_judgement): a poor one misjudges people, overpays and books unconvincing winners.
##
## Every day (daily_update, from GameState.advance_day): BOOKING (an empty card BOOK_AHEAD_DAYS away is booked - you still run the show
## and can change anything first) and MEDICAL (worn wrestlers rested, rested ones back once fit). Every Monday: RENEWALS (contracts with
## RENEW_WEEKS or fewer left), SIGNINGS (a gap in the roster filled from the free agents) and SCOUTING (free scouts sent to the best-looking
## unknowns). Every 1st: TRAINING plans, STAFF CONTRACTS, DEALS (empty TV and sponsor slots), MERCHANDISE, the ACADEMY, and the month's
## digest to the Inbox. Every decision is noted (get_notes) for the screen.

const AREAS: Dictionary = {
	"booking": {"name": "Booking", "role": "Head Booker", "roles": ["Head Booker", "Writer"],
		"blurb": "Books every show's card a few days ahead - storyline beats, title defences, the matches around them, and the promos and stipulations your fans expect - and picks the winners. You can change anything first."},
	"running": {"name": "Running Shows", "role": "Head Booker", "roles": ["Head Booker", "Writer"],
		"blurb": "Runs each show on its day when you sim on - handling any star who objects to how they're booked - so you don't have to go to the show. A show with nothing on its card still waits for you."},
	# (2026-10-12) Putting shows on the calendar - a promotion with no TV deal had nothing to run unless the player scheduled it, and an
	# Independent on one PPV a month went under (the all-tier check).
	"scheduling": {"name": "Show Schedule", "role": "Head Booker", "roles": ["Head Booker", "Writer"],
		"blurb": "Keeps the calendar full: a weekly house show when you have no TV show to run, and a big show (a PPV) late each month or each quarter. It never moves or cancels a show you scheduled."},
	"training": {"name": "Training", "role": "Head Trainer", "roles": ["Head Trainer", "Development Coach"],
		"blurb": "Sets each wrestler's training focus and workload every month - their weakest or strongest coached area, as hard as you ask, easing off the worn."},
	"medical": {"name": "Medical", "role": "Physio",
		"blurb": "Rests anyone worn down or carrying a damaged body zone, and brings them back once they are fit."},
	"renewals": {"name": "Contract Renewals", "role": "Talent Relations",
		"blurb": "Re-signs the wrestlers worth keeping when their deals near the end, and lets the rest go - keeping an eye on the board's wage budget."},
	"signings": {"name": "Signings", "role": "Talent Relations",
		"blurb": "Fills gaps in the roster from the free agents, within the wage budget and what the bank balance can stand."},
	"scouting": {"name": "Scouting", "role": "Scout",
		"blurb": "Sends free scouts to the most promising unknowns, and adds the best finds of the world's talent market to your shortlist."},
	"staff_contracts": {"name": "Staff Contracts", "role": "Accountant",
		"blurb": "Renews the staff worth keeping when their contracts are about to end."},
	"deals": {"name": "TV & Sponsors", "role": "Marketing Manager",
		"blurb": "Fills an empty TV slot with the best-paid offer that fits your week, and empty sponsor slots with the best sponsor on offer."},
	"merch": {"name": "Merchandise", "role": "Marketing Manager",
		"blurb": "Restocks lines that are selling out, drops dead ones and launches lines for your biggest draws."},
	"academy": {"name": "Academy", "role": "Development Coach", "roles": ["Development Coach", "Head Trainer"],
		"blurb": "Promotes trainees to the main roster once they are ready and there is room."},
}
## (Phase 118) INSTRUCTIONS: how the delegate should do a job, set on the Delegation tab beside who does it - per area, a list of settings
## {"key", "label", "default", "options": [[value, label, tooltip]]} (the scouting territory's options are the Market territories - see
## get_instruction_options). Stored in StaffState.delegation["instructions"][area][key]; read with get_instruction.
const INSTRUCTIONS: Dictionary = {
	"booking": [
		{"key": "style", "label": "Booking style", "default": "balanced", "options": [
			["balanced", "Balanced", "Put over whoever it makes most sense to: the popular, the hot, a young prospect, a champion worth keeping."],
			["young", "Build young talent", "Lean towards young wrestlers with room to grow, even against established names."],
			["stars", "Protect the stars", "Keep the big names and the champions winning; the fans pay to see them."],
			["stories", "Storylines first", "A storyline's lead gets their moments - the payoffs go the way the story is heading."]]},
		{"key": "spectacle", "label": "Match types", "default": "house", "options": [
			["house", "Suit the fans", "As many stipulation matches and promos as the promotion's style calls for."],
			["standard", "Straight wrestling", "Standard matches only (storyline payoffs keep the stipulations they need)."],
			["plenty", "Plenty of spectacle", "Lots of stipulation matches - cages, ladders, street fights."]]},
	],
	"running": [
		{"key": "objections", "label": "Objecting stars", "default": "judgement", "options": [
			["peace", "Keep the peace", "Give in: change the finish so the star goes over. No hard feelings, but the plans change."],
			["judgement", "Booker's call", "Usually give in; keep a storyline or title finish with a promise when the booker is good enough."],
			["firm", "Hold firm", "Keep the finish: a promise where one can be made, else force it - never when it would cause a walkout."]]},
	],
	"scheduling": [
		{"key": "weekly", "label": "Weekly show", "default": "no_tv", "options": [
			["no_tv", "Only without TV", "A weekly house show while you have no weekly TV show (your TV shows already fill the week)."],
			["always", "Always", "Keep a weekly house show running alongside any TV - more dates, more wear on the roster."],
			["none", "None", "No weekly show: you schedule those yourself."]]},
		{"key": "big_show", "label": "Big show", "default": "monthly", "options": [
			["monthly", "Every month", "A PPV late in every month you haven't already given one."],
			["quarterly", "Every three months", "A PPV in January, April, July and October."],
			["none", "None", "No big shows: you schedule those yourself."]]},
	],
	"renewals": [
		{"key": "budget", "label": "Wage policy", "default": "stay", "options": [
			["stay", "Stay in budget", "Keep those worth keeping, within the board's wage budget."],
			["keep_best", "Keep the best", "The better half of the roster is re-signed whatever the wage budget says."],
			["cut", "Cut costs", "Only the clearly valuable are kept, at their ask and no more, and never over budget."]]},
	],
	"signings": [
		{"key": "target", "label": "Looking for", "default": "best", "options": [
			["best", "Best available", "Whoever is the best value: ability and popularity."],
			["young", "Young prospects", "25 or under, with room to grow."],
			["proven", "Proven names", "Popular, established wrestlers who draw now."]]},
		{"key": "pool", "label": "Where to look", "default": "free_agents", "options": [
			["free_agents", "The free agents", "The classic free-agent pool only."],
			["world", "The world market too", "Also the world talent market's territories (visas and interest apply)."]]},
	],
	"scouting": [
		{"key": "territory", "label": "Territory", "default": "", "options": []},
	],
	"training": [
		{"key": "approach", "label": "Approach", "default": "weakest", "options": [
			["weakest", "Shore up weaknesses", "Each wrestler works on their weakest coached area."],
			["strongest", "Build on strengths", "Each wrestler sharpens what they're already best at."]]},
		{"key": "intensity", "label": "Workload", "default": "normal", "options": [
			["careful", "Go easy", "Never Heavy; Light for anyone worn or over 32."],
			["normal", "Sensible", "Heavy for the fresh and young, Light for the worn and the old."],
			["push", "Push hard", "Heavy for anyone fit enough; Light only when they're really worn."]]},
	],
	"medical": [
		{"key": "caution", "label": "Approach", "default": "normal", "options": [
			["cautious", "Cautious", "Rest anyone below 50 condition or with a damaged zone; back only at 85."],
			["normal", "Normal", "Rest below 40 condition or with a damaged zone; back at 75."],
			["tough", "Play through it", "Rest only below 30 condition (a damaged zone only when they're also below 50); back at 65."]]},
	],
}

## Where the Inbox's notes about it link: the Staff screen's Delegation tab (Inbox.open_link "staff_tab:").
const LINK: String = "staff_tab:Delegation"
const AREA_ORDER: Array[String] =["booking", "running", "scheduling", "training", "medical", "renewals", "signings", "scouting", "staff_contracts", "deals", "merch", "academy"]
const NOTES_KEPT: int = 60

const BOOK_AHEAD_DAYS: int = 3
## A filler match is looked for among this many of the best free wrestlers of a gender (_add_singles_from).
const FILLER_CANDIDATES: int = 8
const RENEW_WEEKS: int = 4
## Renewals: a wrestler is kept if their value (Bidding.get_value, as the delegate judges it) is at least this share of the roster's median -
## or they are young with room to grow (YOUNG_AGE, YOUNG_GAP).
const KEEP_SHARE: float = 0.8
const YOUNG_AGE: int = 26
const YOUNG_GAP: float = 10.0
## A delegate pays up to OVERPAY more than the ask at ability 0, nothing extra at 100.
const OVERPAY: float = 0.08
## Signings: the bank must hold at least this many shows of a new signing's wage.
const SIGNING_CASH_SHOWS: int = 60
const SHORTLIST_PER_MONTH: int = 3
## Medical: rest below REST_CONDITION or with a compromised zone; back at RETURN_CONDITION with none.
const REST_CONDITION: int = 40
const RETURN_CONDITION: int = 75
## Merchandise.
const MERCH_LAUNCH_CASH: int = 15
const MERCH_BATCH_WEEKS: int = 8
## Stipulations a delegate never puts on an undercard match just for spectacle: their loser pays a lasting price (a shaved head, a lost
## mask), they settle a briefcase, or they are a novelty the sponsors frown on - the player (or a storyline) books those on purpose.
const SPECTACLE_SKIP: Array[String] = ["Standard", "Iron Man", "Hair vs. Hair", "Mask vs. Hair", "Bra & Panties", "Briefcase Ladder"]
## "Plenty of spectacle": at least this share of the matches stipulated, and never more than SPECTACLE_PLENTY_MAX.
const SPECTACLE_PLENTY: float = 0.5
const SPECTACLE_PLENTY_MAX: float = 0.6


# --- State --------------------------------------------------------------------------------------------------

static func _state() -> Dictionary:
	var staff_state: StaffState = GameState.staff_state
	if staff_state == null:
		return {}
	var state: Dictionary = staff_state.delegation
	if not state.has("areas"):
		state["areas"] = {}
		state["notes"] = []
		state["month"] = {}
	return state


static func is_delegated(area: String) -> bool:
	return get_delegate(area) != null


## The roles that can do an area's job (its "roles", else its "role").
static func get_roles(area: String) -> Array:
	if not AREAS.has(area):
		return []
	return AREAS[area].get("roles", [AREAS[area]["role"]])


## Everyone on the staff who can do the area's job, best first (what the Delegation tab's drop-down lists after you).
static func get_candidates(area: String) -> Array[StaffMember]:
	var found: Array[StaffMember] = []
	if GameState.staff_state == null:
		return found
	for role in get_roles(area):
		found.append_array(Staff.get_members(String(role)))
	found.sort_custom(func(a: StaffMember, b: StaffMember) -> bool: return a.ability > b.ability)
	return found


## The member of staff doing the area's job - the one the player chose, while they still work here in a role that can do it - or null
## (the player does it). StaffState.delegation["areas"][area] is their name ("" = the player); an older save's `true` means the best
## candidate, and is turned into their name here.
static func get_delegate(area: String) -> StaffMember:
	var state: Dictionary = _state()
	if state.is_empty() or not AREAS.has(area):
		return null
	var chosen: Variant = state["areas"].get(area, "")
	var candidates: Array[StaffMember] = get_candidates(area)
	if typeof(chosen) == TYPE_BOOL:
		chosen = candidates[0].staff_name if bool(chosen) and not candidates.is_empty() else ""
		state["areas"][area] = chosen
	if String(chosen) == "":
		return null
	for member in candidates:
		if member.staff_name == String(chosen):
			return member
	return null


## Why the area can't be handed to anyone ("" if it can).
static func check_delegate(area: String) -> String:
	if not AREAS.has(area):
		return "Unknown job."
	if get_candidates(area).is_empty():
		return "You need a %s on the staff to hand this over." % " or ".join(PackedStringArray(get_roles(area)))
	return ""


## Hands the job to `staff_name` (one of get_candidates; "" = the player takes it back). Returns "" or why not.
static func set_delegate(area: String, staff_name: String) -> String:
	var state: Dictionary = _state()
	if state.is_empty() or not AREAS.has(area):
		return "No game in progress."
	var who: StaffMember = null
	if staff_name != "":
		for member in get_candidates(area):
			if member.staff_name == staff_name:
				who = member
		if who == null:
			return "%s can't do this job." % staff_name
	var before: StaffMember = get_delegate(area)
	if before == who:
		return ""
	state["areas"][area] = staff_name
	_note(area, ("Handed to %s (%s)." % [who.staff_name, who.role]) if who != null else "Taken back - you're doing it yourself.")
	return ""


## On: the best candidate takes the job (Hand Everything Over); off: the player takes it back.
static func set_delegated(area: String, on: bool) -> String:
	if not on:
		return set_delegate(area, "")
	var problem: String = check_delegate(area)
	if problem != "":
		return problem
	return set_delegate(area, get_candidates(area)[0].staff_name)


static func count_delegated() -> int:
	var count: int = 0
	for area in AREA_ORDER:
		if is_delegated(area):
			count += 1
	return count


## (Phase 118) An area's instruction `key` (its default when never set).
static func get_instruction(area: String, key: String) -> String:
	var state: Dictionary = _state()
	var fallback: String = ""
	for setting in INSTRUCTIONS.get(area, []):
		if String(setting["key"]) == key:
			fallback = String(setting["default"])
	if state.is_empty():
		return fallback
	return String(state.get("instructions", {}).get(area, {}).get(key, fallback))


## The choices for an instruction: [[value, label, tooltip]] (the scouting territory: anywhere, then every Market territory).
static func get_instruction_options(area: String, key: String) -> Array:
	if area == "scouting" and key == "territory":
		var options: Array = [["", "Anywhere", "Wherever the best prospects are."]]
		for region in Market.REGIONS:
			options.append([String(region), String(region), "Concentrate on %s: scouts and the shortlist look there first." % region])
		return options
	for setting in INSTRUCTIONS.get(area, []):
		if String(setting["key"]) == key:
			return setting["options"]
	return []


static func set_instruction(area: String, key: String, value: String) -> void:
	var state: Dictionary = _state()
	if state.is_empty() or get_instruction(area, key) == value:
		return
	var area_settings: Dictionary = state.get_or_add("instructions", {}).get_or_add(area, {})
	area_settings[key] = value
	var label: String = value
	var setting_label: String = key
	for option in get_instruction_options(area, key):
		if String(option[0]) == value:
			label = String(option[1])
	for setting in INSTRUCTIONS.get(area, []):
		if String(setting["key"]) == key:
			setting_label = String(setting["label"])
	# The player's own change: logged (marked "by_player"), but not one of the staff's decisions - not counted for the monthly digest.
	_note(area, "You set the instructions: %s - %s." % [setting_label, label], true)


## The decisions taken, newest first (`area` "" = every area). `include_player` false leaves out the player's own instruction changes.
static func get_notes(area: String = "", limit: int = NOTES_KEPT, include_player: bool = true) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var state: Dictionary = _state()
	if state.is_empty():
		return found
	var notes: Array = state["notes"]
	for i in range(notes.size() - 1, -1, -1):
		if not include_player and bool(notes[i].get("by_player", false)):
			continue
		if area == "" or String(notes[i]["area"]) == area:
			found.append(notes[i])
			if found.size() >= limit:
				break
	return found


static func _note(area: String, text: String, by_player: bool = false) -> void:
	var state: Dictionary = _state()
	if state.is_empty():
		return
	var notes: Array = state["notes"]
	var note: Dictionary = {"day": GameState.get_total_days_elapsed(), "area": area, "text": text}
	if by_player:
		note["by_player"] = true
	notes.append(note)
	while notes.size() > NOTES_KEPT:
		notes.pop_front()
	if not by_player:
		state["month"][area] = int(state["month"].get(area, 0)) + 1


## Someone doing one job just this once, though it isn't handed to them (area -> StaffMember): book_show's `booker` while it books.
static var _acting: Dictionary = {}


## How good the delegate's judgement is, 0-1 (their ability / 100) - or the judgement of whoever is _acting for the area right now.
static func get_judgement(area: String) -> float:
	var who: StaffMember = _acting.get(area, get_delegate(area))
	return clampf(who.ability / 100.0, 0.0, 1.0) if who != null else 0.0


## A value as the delegate sees it: the truth, give or take up to `spread` points the weaker their judgement. A loop over many people
## passes `judgement` (get_judgement, read once) - looking the delegate up re-sorts the staff every call.
static func _judge(area: String, value: float, spread: float = 20.0, judgement: float = -1.0) -> float:
	if judgement < 0.0:
		judgement = get_judgement(area)
	return value + randf_range(-1.0, 1.0) * spread * (1.0 - judgement)


# --- The daily round ----------------------------------------------------------------------------------------

static func daily_update() -> void:
	var state: Dictionary = _state()
	if state.is_empty() or GameState.promotion == null:
		return
	# A job whose delegate has gone (or moved to a role that can't do it) comes back to the player.
	for area in AREA_ORDER:
		var chosen: Variant = state["areas"].get(area, "")
		if typeof(chosen) == TYPE_STRING and String(chosen) != "" and get_delegate(area) == null:
			state["areas"][area] = ""
			Inbox.post("Staff", "%s is back on your desk" % AREAS[area]["name"],
				"%s is no longer on the staff to handle %s, so it's yours again. Hand it to someone else on the Staff screen's Delegation tab if you like." % [chosen, String(AREAS[area]["name"]).to_lower()],
				LINK)
			_note(area, "Back to you - %s has gone." % chosen)
	if is_delegated("medical"):
		_medical_round()
	if GameState.get_total_days_elapsed() % 7 == 0:
		if is_delegated("renewals"):
			_renewals()
		if is_delegated("signings"):
			_signings()
		if is_delegated("scouting"):
			_scouting_week()
	if GameState.current_day == 1:
		if is_delegated("training"):
			_training_plans()
		if is_delegated("staff_contracts"):
			_staff_contracts()
		if is_delegated("deals"):
			_deals()
		if is_delegated("merch"):
			_merch()
		if is_delegated("academy"):
			_academy()
		if is_delegated("scouting"):
			_shortlist_finds()
		_monthly_digest()
	# (2026-10-12) The calendar before the booking, so a show scheduled within BOOK_AHEAD_DAYS is booked the same day.
	if is_delegated("scheduling"):
		_schedule_shows()
	# Booking last: a TV deal signed above can put a new episode within reach today.
	if is_delegated("booking"):
		_book_upcoming()


static func _monthly_digest() -> void:
	var state: Dictionary = _state()
	var month: Dictionary = state["month"]
	if month.is_empty():
		return
	var lines: Array[String] = []
	for area in AREA_ORDER:
		if int(month.get(area, 0)) > 0 and is_delegated(area):
			var latest: Array[Dictionary] = get_notes(area, 3, false)
			var who: StaffMember = get_delegate(area)
			lines.append("%s (%s): %s" % [AREAS[area]["name"], who.staff_name, "; ".join(PackedStringArray(latest.map(func(n): return String(n["text"]))))])
	state["month"] = {}
	if lines.is_empty():
		return
	Inbox.post("Staff", "What your staff handled last month", "\n".join(PackedStringArray(lines)) + "\n\nThe full list is on the Staff screen's Delegation tab.",
		LINK, "delegation:%d" % (GameState.current_year * 12 + GameState.current_month))


# --- Booking ---------------------------------------------------------------------------------------------------

static func _book_upcoming() -> void:
	var today: int = GameState.get_total_days_elapsed()
	var booked_shows: Dictionary = _state().get_or_add("booked_shows", {})
	for show in GameState.events:
		if show.is_completed or show.is_cancelled or show.broadcast_pending:
			continue
		var days: int = show.scheduled_total_days - today
		if days < 0 or days > BOOK_AHEAD_DAYS:
			continue
		# On the day, a card the staff booked is checked again: injuries since can leave it short, so it is topped up.
		if days == 0 and booked_shows.has(show.show_name):
			var timing: Dictionary = Shows.get_timing(show)
			if int(timing["booked"]) < int(timing["min"]):
				var used: Array[String] = []
				for card_name in Market.get_card_names(show):
					used.append(card_name)
				_fit_running_time(show, used)
				_note("booking", "Topped up %s on the day - it had come up short (%d minutes, now %d)." % [show.show_name, int(timing["booked"]), int(Shows.get_timing(show)["booked"])])
			booked_shows.erase(show.show_name)
			continue
		if not show.matches.is_empty() or not show.segments.is_empty():
			continue
		var booked: int = book_show(show)
		if booked > 0:
			if days > 0:
				booked_shows[show.show_name] = true
			_note("booking", "Booked %s (%s): %d matches, %d segments." % [show.show_name, GameState.get_date_from_total_days(show.scheduled_total_days), show.matches.size(), show.segments.size()])
	# Forget shows that are no longer coming up (cancelled ones never reach their day).
	var upcoming: Dictionary = {}
	for show in GameState.events:
		if not show.is_completed and not show.is_cancelled and show.scheduled_total_days >= today:
			upcoming[show.show_name] = true
	for show_name in booked_shows.keys():
		if not upcoming.has(show_name):
			booked_shows.erase(show_name)


## Books an empty card for `show` as the Head Booker (or its series' own booker) would. Returns how many items went on the card.
## `booker`: someone booking it just this once - the event page's "Have ... Book It" on an empty card - with their judgement, whether or
## not Booking is handed to anyone (else the Booking delegate's).
static func book_show(show: Show, booker: StaffMember = null) -> int:
	if booker != null:
		_acting["booking"] = booker
	var booked: int = _book_card(show)
	_acting.erase("booking")
	if booker != null and booked > 0:
		_note("booking", "%s booked %s at your request: %d matches, %d segments." % [booker.staff_name, show.show_name, show.matches.size(), show.segments.size()])
	return booked


static func _book_card(show: Show) -> int:
	var used: Array[String] = []
	# 1. The card assistant's beats: storyline payoffs and stages, title defences, grudge matches - the booker picks every winner.
	for suggestion in Storylines.get_card_suggestions(show):
		var winner_side: int = -1
		if String(suggestion["type"]) == "match":
			winner_side = pick_winner(suggestion["match"]["sides"], String(suggestion["match"].get("title_name", "")), String(suggestion.get("storyline", "")))
		if Storylines.apply_card_suggestion(show, suggestion, winner_side) == "":
			if String(suggestion["type"]) == "match":
				used.append_array(MatchTypes.get_participants(show.matches[-1]))
			else:
				for n in suggestion["segment"]["wrestlers"]:
					used.append(String(n))
	# 2. A vacant title gets a match to fill it.
	for title in GameState.titles:
		if not title.is_active or not title.holder_names.is_empty() or not Brands.title_fits_show(title, show) or title.is_team_title():
			continue
		var eligible: Array[Wrestler] = []
		for w in _free_pool(show, used):
			if Divisions.can_hold(w, title):
				eligible.append(w)
		if eligible.size() >= 2:
			_add_match(show, "Singles", [[eligible[0].wrestler_name], [eligible[1].wrestler_name]], title.title_name, used)
	# 3. Matches around them, the people the fans pay to see first, until the card is about full.
	var runtime: Dictionary = Shows.get_show_runtime(show)
	var target: int = clampi(int(runtime["max"]) / 14 - show.segments.size() / 2, 2, 8)
	var attempts: int = 0
	while show.matches.size() < target and attempts < 20:
		attempts += 1
		if not _add_filler(show, used):
			break
	# (Phase 118) 4. The promos and stipulations the promotion's style calls for (the "Match types" instruction).
	_add_promos(show, used)
	_apply_spectacle(show)
	# 5. Lengths: the main event long, the rest at their usual; then fit the running time.
	var main: Array = CardFlow.get_main_card_matches(show)
	if not main.is_empty() and String(main[-1]["stipulation"]) != "Iron Man":
		main[-1]["minutes"] = 25 if show.show_type == "PPV" else 18
	_fit_running_time(show, used)
	return show.matches.size() + show.segments.size()


## (Phase 118) The share of the card the fans want to be promos and of the matches to be stipulation matches (CardExpectations' range for
## the house style - the middle of it; a Balanced promotion, which has no expectation, gets a light touch), as the instruction bends it.
static func get_card_targets() -> Dictionary:
	var style: String = CardExpectations.get_style()
	var span: Dictionary = CardExpectations.get_range(style)
	var segment_share: float = 0.15 if style == "Balanced" else (float(span["segment"][0]) + float(span["segment"][1])) / 2.0
	var spectacle_share: float = 0.15 if style == "Balanced" else (float(span["spectacle"][0]) + float(span["spectacle"][1])) / 2.0
	match get_instruction("booking", "spectacle"):
		"standard":
			spectacle_share = 0.0
		"plenty":
			# The style's top end, at least SPECTACLE_PLENTY - but capped, so a Balanced promotion (whose range runs to 1.0) isn't all gimmicks.
			spectacle_share = clampf(float(span["spectacle"][1]), SPECTACLE_PLENTY, SPECTACLE_PLENTY_MAX)
	return {"segment": segment_share, "spectacle": spectacle_share}


## Promos for the best talkers not already on the card, until promos and segments are about the house style's share (at most 3 added).
## The shares are counted as CardExpectations.measure counts them - the main card only, not dark matches.
static func _add_promos(show: Show, used: Array[String]) -> void:
	var share: float = float(get_card_targets()["segment"])
	if share <= 0.0:
		return
	var measured: Dictionary = CardExpectations.measure(show)
	# segments / (segments + matches) = share  ->  segments = share x matches / (1 - share)
	var wanted: int = mini(int(round(share * int(measured["match_count"]) / maxf(1.0 - share, 0.2))) - int(measured["segment_count"]), 3)
	if wanted <= 0:
		return
	var talkers: Array[Wrestler] = _free_pool(show, used)
	var judgement: float = get_judgement("booking")
	var seen: Dictionary = {}
	for w in talkers:
		seen[w] = _judge("booking", w.mic_skills * 0.4 + w.charisma * 0.3 + w.popularity * 0.3, 15.0, judgement)
	talkers.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return float(seen[a]) > float(seen[b]))
	for w in talkers:
		if wanted <= 0:
			break
		var segment: Dictionary = {"storyline": "", "kind": "Promo", "wrestlers": [w.wrestler_name], "minutes": Shows.default_segment_minutes("Promo"), "result": ""}
		if Brands.check_card(show, [w.wrestler_name]) != "":
			continue
		CardFlow.place_at_end(show, segment)
		show.segments.append(segment)
		used.append(w.wrestler_name)
		wanted -= 1


## Gives plain main-card undercard matches (no title, no storyline, not dark) a stipulation until the card's spectacle - as
## CardExpectations.measure counts it - is about the target share: one the format allows, the show's brand doesn't ban, that needs nothing
## special (no "requires" / "only_format") and costs nobody anything lasting (not SPECTACLE_SKIP), and that still validates.
static func _apply_spectacle(show: Show) -> void:
	var target: float = float(get_card_targets()["spectacle"])
	if target <= 0.0 or show.matches.is_empty():
		return
	var plain: Array = show.matches.filter(func(m: Dictionary) -> bool: return String(m["stipulation"]) == "Standard" and String(m.get("title_name", "")) == "" and String(m.get("storyline", "")) == "" and not CardFlow.is_dark(m))
	plain.shuffle()
	# (2026-10-11) A Family network or a clean-content sponsor fines every hardcore-boundary stipulation: none of those, then.
	var clean: bool = Finances.requires_clean_content(show)
	for m in plain:
		if float(CardExpectations.measure(show)["spectacle_share"]) >= target:
			return
		var options: Array[String] = []
		for stip in MatchTypes.get_allowed_stips(String(m["type"])):
			var info: Dictionary = MatchTypes.STIPULATIONS.get(stip, {})
			if SPECTACLE_SKIP.has(stip) or info.has("requires") or info.has("only_format") or (clean and MatchTypes.HARDCORE_BOUNDARY_STIPS.has(stip)):
				continue
			if MatchTypes.check_stipulation_allowed_for_show(stip, show, m["sides"]) != "":
				continue
			options.append(stip)
		options.shuffle()
		var old_finish: String = String(m["finish"])
		for stip in options:
			m["stipulation"] = stip
			m["finish"] = MatchTypes.get_default_finish(String(m["type"]), stip)
			if MatchTypes.validate(m) == "":
				break
			m["stipulation"] = "Standard"
			m["finish"] = old_finish


## The side the booker sends over: whoever is better to put over - more popular, more momentum, a young one with room to grow, a champion
## worth keeping - judged with the booker's ability (a weak booker's picks are much more random). (Phase 118) The "Booking style"
## instruction moves the weights: Build young talent favours the young prospects, Protect the stars the popular and the champions, and
## Storylines first sends a storyline's lead (`story_name`'s first participant) over in its matches.
static func pick_winner(sides: Array, title_name: String = "", story_name: String = "") -> int:
	var best: int = 0
	var best_score: float = -INF
	var title: Title = null
	for candidate in GameState.titles:
		if title_name != "" and candidate.title_name == title_name:
			title = candidate
	var style: String = get_instruction("booking", "style")
	var young_bonus: float = {"young": 22.0, "stars": 2.0}.get(style, 8.0)
	var champion_bonus: float = {"young": 5.0, "stars": 22.0}.get(style, 10.0)
	var lead: String = ""
	if style == "stories" and story_name != "":
		var story: Storyline = Storylines.find_by_name(story_name)
		if story != null and not story.participants.is_empty():
			lead = String(story.participants[0])
	for i in range(sides.size()):
		var score: float = 0.0
		var count: int = 0
		for n in sides[i]:
			var w: Wrestler = GameState.get_wrestler_by_name(String(n))
			if w == null:
				continue
			count += 1
			score += w.popularity * (0.7 if style == "stars" else 0.5) + w.momentum * 0.4
			if w.age <= YOUNG_AGE and w.potential_rating - w.get_overall_rating() >= YOUNG_GAP:
				score += young_bonus
			if title != null and title.holder_names.has(w.wrestler_name):
				score += champion_bonus
			if lead != "" and w.wrestler_name == lead:
				score += 30.0
		score = score / maxf(count, 1.0)
		score = _judge("booking", score, 30.0)
		if score > best_score:
			best_score = score
			best = i
	return best


static func _free_pool(show: Show, used: Array[String]) -> Array[Wrestler]:
	var pool: Array[Wrestler] = []
	for w in GameState.roster:
		if used.has(w.wrestler_name) or w.condition < 45 or MatchTypes.get_ringside_problem(w) != "" or Brands.check_card(show, [w.wrestler_name]) != "":
			continue
		pool.append(w)
	var judgement: float = get_judgement("booking")
	var sort_key: Dictionary = {}
	for w in pool:
		sort_key[w] = _judge("booking", w.popularity + w.momentum * 0.3, 15.0, judgement)
	pool.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return float(sort_key[a]) > float(sort_key[b]))
	return pool


static func _format_for(shape: Array) -> String:
	for format_name in MatchTypes.FORMATS:
		var info: Dictionary = MatchTypes.FORMATS[format_name]
		if info.has("sides") and info["sides"] == shape:
			return format_name
	return ""


## A singles or (one time in four, with two teams free) a tag match between the best free wrestlers of a gender, closest in standing.
static func _add_filler(show: Show, used: Array[String]) -> bool:
	var pool: Array[Wrestler] = _free_pool(show, used)
	if randf() < 0.25:
		var teams: Array = GameState.factions.filter(func(f: Faction) -> bool: return f.members.size() == 2 and f.members.all(func(n): return pool.any(func(w: Wrestler) -> bool: return w.wrestler_name == String(n))))
		if teams.size() >= 2:
			teams.shuffle()
			var a: Array = Array(teams[0].members).duplicate()
			var b: Array = Array(teams[1].members).duplicate()
			if not a.any(func(n): return b.has(n)) and _add_match(show, _format_for([2, 2]), [a, b], "", used):
				return true
	var men: Array = pool.filter(func(w: Wrestler) -> bool: return not w.is_female())
	var women: Array = pool.filter(func(w: Wrestler) -> bool: return w.is_female())
	# Mostly a men's match, every third or so a women's; whichever can't be made, the other.
	var first_men: bool = randf() < 0.7 or show.matches.size() % 3 != 2
	for group in ([men, women] if first_men else [women, men]):
		if _add_singles_from(show, group, used):
			return true
	return false


## (2026-10-11) A singles match from the best FILLER_CANDIDATES of `group`, trying pairs down the list (1 v 2, 1 v 3, 2 v 3...) until one can
## be booked. It used to try only the top two, and when they couldn't face each other (enemies, a boundary, the brand's guest limit) the
## card stopped growing: delegated cards went out short and the networks docked them for dead air.
static func _add_singles_from(show: Show, group: Array, used: Array[String]) -> bool:
	var top: int = mini(group.size(), FILLER_CANDIDATES)
	for i in range(top):
		for j in range(i + 1, top):
			if _add_match(show, _format_for([1, 1]), [[group[i].wrestler_name], [group[j].wrestler_name]], "", used):
				return true
	return false


static func _add_match(show: Show, format_name: String, sides: Array, title_name: String, used: Array[String]) -> bool:
	if format_name == "":
		return false
	var m: Dictionary = MatchTypes.make(format_name, "Standard", sides, pick_winner(sides, title_name), title_name)
	if MatchTypes.validate(m) != "" or Brands.check_card(show, MatchTypes.get_participants(m)) != "" or Relationships.get_refusal(MatchTypes.get_participants(m)) != "":
		return false
	CardFlow.place_at_end(show, m)
	show.matches.append(m)
	used.append_array(MatchTypes.get_participants(m))
	return true


## Stretches a short card (longer matches, then another match) and trims a long one (shorter undercard, then the last plain matches).
static func _fit_running_time(show: Show, used: Array[String]) -> void:
	var guard: int = 0
	while guard < 40:
		guard += 1
		var timing: Dictionary = Shows.get_timing(show)
		var booked: int = int(timing["booked"])
		if booked < int(timing["min"]):
			var stretched: bool = false
			for m in show.matches:
				if String(m["stipulation"]) != "Iron Man" and Shows.get_match_minutes(m) < 20:
					m["minutes"] = Shows.get_match_minutes(m) + 2
					stretched = true
					break
			if not stretched and not _add_filler(show, used):
				return
		elif booked > int(timing["max"]):
			var main: Array = CardFlow.get_main_card_matches(show)
			var longest: Dictionary = {}
			for m in show.matches:
				if (main.is_empty() or m != main[-1]) and String(m["stipulation"]) != "Iron Man" and Shows.get_match_minutes(m) > 6:
					if longest.is_empty() or Shows.get_match_minutes(m) > Shows.get_match_minutes(longest):
						longest = m
			if not longest.is_empty():
				longest["minutes"] = Shows.get_match_minutes(longest) - 2
			elif show.matches.size() > 2 and String(show.matches[-1].get("title_name", "")) == "" and String(show.matches[-1].get("storyline", "")) == "":
				show.matches.pop_back()
			else:
				return
		else:
			return


# --- The show schedule (2026-10-12) -----------------------------------------------------------------------------------

## The big show goes on the latest free night between these days of the month.
const BIG_SHOW_FIRST_DAY: int = 20
const BIG_SHOW_LAST_DAY: int = 28
## Show types that count as the month's big show (one the player scheduled themselves counts too).
const BIG_SHOW_TYPES: Array[String] = ["PPV", "Main Event"]


## Every day (cheap - the series list is short and only this month's shows are looked at): the weekly house show and the month's big
## show, as the "Show Schedule" instructions say. It only ever adds shows.
static func _schedule_shows() -> void:
	var weekly: String = get_instruction("scheduling", "weekly")
	var has_tv: bool = false
	var has_house: bool = false
	for series in Shows.get_active_series():
		if series.show_type == "TV Show":
			has_tv = true
		elif Shows.WEEKLY_TYPES.has(series.show_type):
			has_house = true
	if not has_house and (weekly == "always" or (weekly == "no_tv" and not has_tv)):
		_start_house_show()
	var big: String = get_instruction("scheduling", "big_show")
	if big == "monthly" or (big == "quarterly" and (GameState.current_month - 1) % 3 == 0):
		_schedule_big_show()


## A weekly House Show on the first free night of the week (Shows.check_series), named after the promotion.
static func _start_house_show() -> void:
	for weekday in range(7):
		if Shows.check_series("House Show", weekday) != "":
			continue
		var series_name: String = "%s House Show" % GameState.promotion.abbreviation
		if Shows.find_series(series_name) != null:
			series_name = "%s %s Night Live" % [GameState.promotion.abbreviation, GameState.WEEKDAY_NAMES[weekday]]
		Shows.create_series(series_name, "House Show", weekday)
		_note("scheduling", "Started a weekly house show, %s, on %ss." % [series_name, GameState.WEEKDAY_NAMES[weekday]])
		return


## This month's big show: unless one is already on the calendar this month (the player's or ours), a PPV on the latest free night from
## BIG_SHOW_LAST_DAY back to BIG_SHOW_FIRST_DAY - and at least BOOK_AHEAD_DAYS away, so the booker has time to put a card together.
static func _schedule_big_show() -> void:
	var today: int = GameState.get_total_days_elapsed()
	var month_start: int = today - (GameState.current_day - 1)
	var month_end: int = month_start + GameState.DAYS_PER_MONTH - 1
	for show in GameState.events:
		if not show.is_cancelled and BIG_SHOW_TYPES.has(show.show_type) and show.scheduled_total_days >= month_start and show.scheduled_total_days <= month_end:
			return
	for day_of_month in range(BIG_SHOW_LAST_DAY, BIG_SHOW_FIRST_DAY - 1, -1):
		var day: int = month_start + day_of_month - 1
		if day < today + BOOK_AHEAD_DAYS or Shows.check_one_time("PPV", day) != "":
			continue
		var big_show := Show.new()
		big_show.show_name = "%s %s %d" % [GameState.promotion.abbreviation, GameState.MONTH_NAMES[GameState.current_month - 1], GameState.current_year]
		big_show.show_type = "PPV"
		big_show.scheduled_total_days = day
		GameState.events.append(big_show)
		_note("scheduling", "Scheduled %s (PPV) for %s." % [big_show.show_name, GameState.get_date_from_total_days(day)])
		return


# --- Running shows ----------------------------------------------------------------------------------------------------

## Will the staff run this show when the player sims on from its day? (Delegated, and something is on the card.)
static func will_run(show: Show) -> bool:
	return is_delegated("running") and show != null and not show.is_completed and not show.is_cancelled \
		and show.scheduled_total_days == GameState.get_total_days_elapsed() and (not show.matches.is_empty() or not show.segments.is_empty())


## Runs every show of today the staff will run (will_run), through an unseen event page added to `host` (the event page's _run_show does the
## running - there is one way to run a show). Called by the main layout's sim button before the day moves on. Returns one line per show.
static func run_todays_shows(host: Node) -> Array[String]:
	var lines: Array[String] = []
	var previous: Show = GameState.selected_event
	for show in GameState.events.duplicate():
		if not will_run(show):
			continue
		var handled: Array[String] = _handle_objections(show)
		if show.matches.is_empty() and show.segments.is_empty():
			continue
		GameState.selected_event = show
		var screen: Control = load("res://ui/screens/event_detail_screen.tscn").instantiate()
		screen.visible = false
		host.add_child(screen)
		screen._run_show(show)
		host.remove_child(screen)
		screen.queue_free()
		if not show.is_completed:
			continue
		var who: StaffMember = get_delegate("running")
		var line: String = "%s ran %s: %s." % [who.staff_name if who != null else "Your staff", show.show_name, MatchEngine.format_star_rating(show.stars, false) if show.stars > 0.0 else "no matches"]
		if not handled.is_empty():
			line += " " + " ".join(PackedStringArray(handled))
		lines.append(line)
		_note("running", line)
	GameState.selected_event = previous
	return lines


## How the booker answers the stars who object (Resistance.find_objections) before the bell: a boundary is never forced - the match goes;
## otherwise they usually change the finish ("alter"), a good booker sometimes keeps a storyline or title finish with a promise, and a
## poor one sometimes forces it through - never when it would make them walk out. Returns what was done, in words.
static func _handle_objections(show: Show) -> Array[String]:
	var done: Array[String] = []
	var judgement: float = get_judgement("running")
	# (Phase 118) The "Objecting stars" instruction: Keep the peace always gives in; Hold firm keeps every finish it safely can.
	var policy: String = get_instruction("running", "objections")
	for objection in Resistance.find_objections(show):
		if not show.matches.has(objection["match"]):
			continue
		var response: String = "alter"
		var promise_kind: String = ""
		var w: Wrestler = GameState.get_wrestler_by_name(String(objection["wrestler"]))
		var matters: bool = String(objection["match"].get("storyline", "")) != "" or String(objection["kind"]) == "title_loss"
		var safe_to_force: bool = w != null and not bool(Resistance.preview_force(w)["walkout"])
		# A promise only while they aren't already owed one: they would pile up, and each one broken costs.
		var can_promise: bool = w != null and Promises.get_open(w).is_empty()
		if String(objection["kind"]) == "boundary":
			response = "scrap"
		elif policy == "peace":
			response = "alter"
		elif policy == "firm":
			if can_promise and (matters or randf() < 0.5):
				response = "promise"
				promise_kind = "work"
			elif safe_to_force:
				response = "force"
		elif can_promise and matters and randf() < judgement:
			response = "promise"
			promise_kind = "work"
		elif safe_to_force and randf() > judgement + 0.3:
			response = "force"
		var result: Dictionary = Resistance.respond(show, objection, response, promise_kind)
		if bool(result.get("ok", false)):
			done.append(String(result["text"]))
	return done


# --- Medical -------------------------------------------------------------------------------------------------------

## (Phase 118) The "Approach" instruction: {rest below this condition, back at this condition, rest a damaged zone - always, or only
## below "zone_with" condition}.
const MEDICAL_POLICIES: Dictionary = {
	"cautious": {"rest": 50, "back": 85, "zone_with": 101},
	"normal": {"rest": REST_CONDITION, "back": RETURN_CONDITION, "zone_with": 101},
	"tough": {"rest": 30, "back": 65, "zone_with": 50},
}


static func _medical_round() -> void:
	var policy: Dictionary = MEDICAL_POLICIES.get(get_instruction("medical", "caution"), MEDICAL_POLICIES["normal"])
	for w in GameState.roster:
		if w.is_injured:
			continue
		var worn_down: bool = w.condition < int(policy["rest"])
		var zone: bool = Medical.has_compromised_part(w) and w.condition < int(policy["zone_with"])
		var worn: bool = worn_down or zone
		if not w.is_resting and worn:
			# A weaker physio misses some.
			if randf() < 0.5 + 0.5 * get_judgement("medical"):
				Medical.set_rest(w, true)
				_note("medical", "Rested %s (%s)." % [w.wrestler_name, "worn down" if worn_down else "%s needs time" % Medical.get_weakest_part(w)])
		elif w.is_resting and not worn and w.condition >= int(policy["back"]):
			Medical.set_rest(w, false)
			_note("medical", "%s is fit again and back in action." % w.wrestler_name)


# --- Training --------------------------------------------------------------------------------------------------------

## The tracks and the coach each needs (Training.FOCUS_INFO), with the attributes that measure them.
const TRACKS: Dictionary = {
	"Ring Skill": {"coach": "Head Trainer", "stats": ["brawling", "technical", "submission", "high_flying", "hardcore", "powerhouse"]},
	"Ring Psychology": {"coach": "Head Trainer", "stats": ["teamwork", "work_rate", "vision", "selling", "anticipation", "concentration", "composure", "decisions"]},
	"Physical": {"coach": "Strength Coach", "stats": ["strength", "stamina", "fitness", "balance", "aerial_ability", "speed", "agility", "resilience"]},
	"Character": {"coach": "Promo Coach", "stats": ["charisma", "mic_skills", "star_power", "flair", "leadership"]},
}


static func _training_plans() -> void:
	var changed: int = 0
	# (Phase 118) "Approach": work on the weakest coached area, or the strongest; "Workload": how hard.
	var strongest: bool = get_instruction("training", "approach") == "strongest"
	var workload: String = get_instruction("training", "intensity")
	var judgement: float = get_judgement("training")
	for w in GameState.roster:
		var focus: String = "Balanced"
		var best_score: float = -INF
		for track in TRACKS:
			if Staff.get_members(String(TRACKS[track]["coach"])).is_empty():
				continue
			var total: float = 0.0
			for stat in TRACKS[track]["stats"]:
				total += float(w.get(stat))
			var average: float = _judge("training", total / TRACKS[track]["stats"].size(), 15.0, judgement)
			var score: float = average if strongest else -average
			if score > best_score:
				best_score = score
				focus = track
		var intensity: String = "Normal"
		var worn: bool = Medical.has_compromised_part(w)
		match workload:
			"careful":
				if w.condition < 70 or w.age > 32 or worn:
					intensity = "Light"
			"push":
				if w.condition < 45 or worn:
					intensity = "Light"
				elif w.condition >= 70 and w.age <= 34 and Training.is_intensity_allowed("Heavy"):
					intensity = "Heavy"
			_:
				if w.condition < 55 or w.age >= 36 or worn:
					intensity = "Light"
				elif w.condition >= 85 and w.age <= 30 and Training.is_intensity_allowed("Heavy"):
					intensity = "Heavy"
		if w.training_focus != focus or w.training_intensity != intensity:
			Training.set_focus(w, focus)
			Training.set_intensity(w, intensity)
			changed += 1
	if changed > 0:
		_note("training", "Updated %s." % UITheme.plural(changed, "training plan"))


# --- Contracts ---------------------------------------------------------------------------------------------------------

static func _renewals() -> void:
	var values: Array[float] = []
	for w in GameState.roster:
		values.append(Bidding.get_value(w))
	values.sort()
	var median: float = values[values.size() / 2] if not values.is_empty() else 0.0
	var due: Array[Wrestler] = []
	for w in GameState.roster:
		if w.contract_weeks_remaining <= RENEW_WEEKS and w.retire_on_day < 0:
			due.append(w)
	# The most valuable first, so a tight wage budget goes to them.
	due.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return Bidding.get_value(a) > Bidding.get_value(b))
	# (Phase 118) "Wage policy": Stay in budget (as below), Keep the best (the better half is kept whatever the budget), Cut costs (only
	# the clearly valuable, at their ask, never over budget).
	var policy: String = get_instruction("renewals", "budget")
	var keep_share: float = 1.0 if policy == "cut" else KEEP_SHARE
	var grace: float = 0.0 if policy == "cut" else Budgets.WAGE_OVER_GRACE
	for w in due:
		var value: float = _judge("renewals", Bidding.get_value(w))
		var young: bool = w.age <= YOUNG_AGE and w.potential_rating - w.get_overall_rating() >= YOUNG_GAP
		if value < median * keep_share and not young:
			if w.contract_weeks_remaining == RENEW_WEEKS or w.contract_weeks_remaining <= 1:
				_note("renewals", "Letting %s's contract run out (%d %s left)." % [w.wrestler_name, w.contract_weeks_remaining, "week" if w.contract_weeks_remaining == 1 else "weeks"])
			continue
		if Contracts.get_refusal(w) != "":
			_note("renewals", "%s won't talk about a new deal yet." % w.wrestler_name)
			continue
		var years: int = 3 if w.age <= 28 else (2 if w.age <= 34 else 1)
		var ask: int = maxi(Contracts.get_ask(w, years), 50)
		var overpay: float = 0.0 if policy == "cut" else OVERPAY * (1.0 - get_judgement("renewals"))
		var salary: int = int(round(ask * (1.0 + overpay) / 10.0) * 10)
		# Over the wage budget, only someone well above the middle gets a new deal (Keep the best: anyone in the better half).
		var exempt: bool = (policy == "keep_best" and value >= median) or (policy == "stay" and value >= median * 1.2)
		if Budgets.get_wage_bill() - w.salary_per_show + salary > Budgets.get_wage_budget() * (1.0 + grace) and not exempt:
			_note("renewals", "Couldn't fit %s's new deal (%s a show) into the wage budget." % [w.wrestler_name, UITheme.money(salary)])
			continue
		Contracts.renew_wrestler(w, salary, years)
		_note("renewals", "Re-signed %s for %s at %s a show." % [w.wrestler_name, UITheme.plural(years, "year"), UITheme.money(salary)])


## (Phase 118) What a signing is worth to the delegate under the "Looking for" instruction (ability, potential, popularity, age), or -INF for
## someone who doesn't fit it (a young-prospects search skips anyone over 25, a proven-names one anyone under 26).
static func _signing_value(target: String, ability: float, potential: float, popularity: float, age: int) -> float:
	match target:
		"young":
			if age > 25:
				return -INF
			return potential * 0.6 + ability * 0.2 + popularity * 0.2
		"proven":
			if age < 26:
				return -INF
			return popularity * 0.7 + ability * 0.3
	return ability * 0.5 + popularity * 0.5


static func _signings() -> void:
	if GameState.roster.size() >= GameState.promotion.roster_size or not FreeAgency.has_free_spot():
		return
	var target: String = get_instruction("signings", "target")
	var judgement: float = get_judgement("signings")
	var best: Wrestler = null
	var best_value: float = -INF
	for w in GameState.free_agents:
		if Contracts.get_refusal(w) != "":
			continue
		var fits: float = _signing_value(target, FreeAgency.estimate_ability(w), FreeAgency.estimate_potential(w), w.popularity, w.age)
		if fits == -INF:
			continue
		var seen_value: float = _judge("signings", fits, 20.0, judgement)
		if seen_value > best_value:
			best_value = seen_value
			best = w
	# (Phase 118) "Where to look": the world market too - its best fit, if better, is brought in (materialised) and talked to like anyone.
	# Only someone interested and affordable is brought in: materialising moves the record out of the market for good.
	if get_instruction("signings", "pool") == "world":
		var best_record: Dictionary = {}
		var record_value: float = -INF
		var shrink: Vector2 = TalentMarket.get_estimate_shrink()
		for record in TalentMarket.get_records():
			var interest: int = TalentMarket.get_interest(String(record["territory"]), float(record["ability"]), String(record["nationality"]))
			if interest < TalentMarket.REFUSE_BELOW or not _can_afford(_record_ask(record, interest)):
				continue
			var estimate: Dictionary = TalentMarket.estimate_record(record, shrink)
			var fits: float = _signing_value(target, float(estimate["ability"]), float(estimate["potential"]), float(record["popularity"]), int(record["age"]))
			if fits == -INF:
				continue
			var seen_value: float = _judge("signings", fits, 20.0, judgement)
			if seen_value > record_value:
				record_value = seen_value
				best_record = record
		if not best_record.is_empty() and record_value > best_value:
			var found: Wrestler = TalentMarket.materialize(int(best_record["id"]))
			if found != null:
				if Contracts.get_refusal(found) != "":
					_note("signings", "Approached %s (%s), who isn't interested." % [found.wrestler_name, best_record["territory"]])
				else:
					best = found
	if best == null:
		return
	var ask: int = maxi(Contracts.get_ask(best, 1), 50)
	if not _can_afford(ask):
		_note("signings", "Wanted %s, but couldn't afford %s a show." % [best.wrestler_name, UITheme.money(ask)])
		return
	var salary: int = int(round(ask * (1.0 + OVERPAY * (1.0 - get_judgement("signings"))) / 10.0) * 10)
	var problem: String = FreeAgency.sign(best, salary, 1)
	if problem == "":
		_note("signings", "Signed %s (%s a show, one year)." % [best.wrestler_name, UITheme.money(salary)])
	else:
		_note("signings", "Couldn't sign %s: %s" % [best.wrestler_name, problem])


## Can the promotion take on a new signing at `ask` a show? (The bank holds SIGNING_CASH_SHOWS of it, and the wage budget, with its grace,
## has room.)
static func _can_afford(ask: int) -> bool:
	return GameState.finances.balance >= ask * SIGNING_CASH_SHOWS and Budgets.get_wage_bill() + ask <= Budgets.get_wage_budget() * (1.0 + Budgets.WAGE_OVER_GRACE)


## About what a world-market record would ask once materialised: their wage, bent by their `interest` as Contracts.get_ask bends a free
## agent's (TalentMarket.get_interest_multiplier).
static func _record_ask(record: Dictionary, interest: int) -> int:
	return maxi(int(round(int(record["wage"]) * TalentMarket.get_interest_multiplier(interest))), 50)


static func _staff_contracts() -> void:
	for member in Staff.get_staff().duplicate():
		if member.contract_months_remaining > 1:
			continue
		var only_one: bool = Staff.get_members(member.role).size() == 1
		if _judge("staff_contracts", member.ability) >= 45.0 or only_one:
			Staff.renew(member)
			_note("staff_contracts", "Renewed %s (%s) for another year." % [member.staff_name, member.role])
		else:
			_note("staff_contracts", "Letting %s (%s) go at the end of their contract." % [member.staff_name, member.role])


# --- Scouting ----------------------------------------------------------------------------------------------------------

static func _scouting_week() -> void:
	# (Phase 118) The "Territory" instruction, as a scouting territory (Market.REGIONS' "scout" bank; "" = anywhere).
	var region: String = get_instruction("scouting", "territory")
	var bank: String = Scouting.get_territory_for_market(region) if region != "" else ""
	# A scout with no territory of their own is sent to the one asked for (their territory reports then come from there). The ones the
	# delegate sent are remembered (StaffState.delegation["scouts_sent"]: name -> territory) and follow a changed instruction; one the
	# player has since moved elsewhere is theirs again and left alone.
	var sent: Dictionary = _state().get_or_add("scouts_sent", {})
	for scout in Staff.get_members("Scout"):
		var ours: bool = sent.has(scout.staff_name) and String(sent[scout.staff_name]) == scout.scout_region
		if sent.has(scout.staff_name) and not ours:
			sent.erase(scout.staff_name)
		if bank == "" or scout.scout_region == bank or (scout.scout_region != "" and not ours):
			continue
		var label: String = Scouting.deploy_to_market(scout, region)
		if label != "":
			sent[scout.staff_name] = bank
			_note("scouting", "Sent %s to cover %s." % [scout.staff_name, label])
	var candidates: Array[Wrestler] = []
	for w in GameState.free_agents:
		if Scouting.get_assign_problem(w) == "":
			candidates.append(w)
	var judgement: float = get_judgement("scouting")
	var seen: Dictionary = {}
	for w in candidates:
		# The asked-for territory's people first.
		var local: float = 40.0 if bank != "" and NamePool.get_pool_for_nationality(w.nationality) == bank else 0.0
		seen[w] = _judge("scouting", FreeAgency.estimate_potential(w) + FreeAgency.estimate_ability(w) * 0.5, 20.0, judgement) + local
	candidates.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return float(seen[a]) > float(seen[b]))
	for w in candidates:
		if Scouting.get_free_scout() == null:
			break
		var scout: String = Scouting.assign_scout(w)
		if scout != "":
			_note("scouting", "%s is scouting %s." % [scout, w.wrestler_name])


static func _shortlist_finds() -> void:
	if TalentMarket.get_shortlist_keys().size() >= TalentMarket.SHORTLIST_MAX - SHORTLIST_PER_MONTH:
		return
	var records: Array = TalentMarket.get_records().duplicate()
	# (Phase 118) Only the asked-for territory's market, when there is one.
	var region: String = get_instruction("scouting", "territory")
	if region != "":
		records = records.filter(func(r) -> bool: return String(r["territory"]) == region)
	var judgement: float = get_judgement("scouting")
	var seen: Dictionary = {}
	for record in records:
		seen[int(record["id"])] = _judge("scouting", float(record["ability"]) * 0.5 + float(record["potential"]) * 0.5, 25.0, judgement)
	records.sort_custom(func(a, b) -> bool: return float(seen[int(a["id"])]) > float(seen[int(b["id"])]))
	var added: int = 0
	for record in records:
		if added >= SHORTLIST_PER_MONTH:
			break
		var key: String = "m:%d" % int(record["id"])
		if TalentMarket.is_shortlisted(key):
			continue
		TalentMarket.toggle_shortlist(key)
		added += 1
		_note("scouting", "Shortlisted %s (%s, %s)." % [record["name"], record["territory"], record["style"]])


# --- Business ------------------------------------------------------------------------------------------------------------

static func _deals() -> void:
	if Finances.has_free_tv_slot():
		var offers: Array[Dictionary] = Finances.generate_tv_offers()
		# Judged once each (a sort needs a fixed value per offer).
		for offer in offers:
			offer["_judged"] = _judge("deals", float(offer["fee_per_episode"]), float(offer["fee_per_episode"]) * 0.3)
		offers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["_judged"]) > float(b["_judged"]))
		for offer in offers:
			offer.erase("_judged")
			if Finances.sign_tv_deal(offer):
				_note("deals", "Signed a TV deal with %s: %s a week, %s." % [offer["network"], UITheme.money(int(offer["fee_per_episode"])), Finances.get_deal_day_text(offer)])
				break
	if GameState.finances.sponsor_deals.size() < Finances.get_sponsor_slots():
		var sponsors: Array[Dictionary] = Finances.generate_sponsor_offers()
		if not sponsors.is_empty():
			var pick: Dictionary = sponsors[0]
			for offer in sponsors:
				if _judge("deals", float(offer.get("monthly_fee", 0)), 2000.0) > _judge("deals", float(pick.get("monthly_fee", 0)), 2000.0):
					pick = offer
			if Finances.sign_sponsor(pick):
				_note("deals", "Signed %s as a sponsor." % pick["name"])


static func _merch() -> void:
	for line in Merch.get_lines().duplicate():
		var last_week: int = int(line["last_week"])
		if Merch._weeks_old(line) > 30 and last_week < 3:
			Merch.discontinue(String(line["id"]), "it had stopped selling")
			_note("merch", "Dropped the %s %s line - it had stopped selling." % [line["wrestler"], Merch.word(String(line["kind"]))])
		elif int(line["stock"]) < maxi(last_week * 3, 10) and Merch.restock(String(line["id"]), MERCH_BATCH_WEEKS) == "":
			_note("merch", "Restocked the %s %s line." % [line["wrestler"], Merch.word(String(line["kind"]))])
	var draws: Array[Wrestler] = GameState.roster.duplicate()
	var judgement: float = get_judgement("merch")
	var seen: Dictionary = {}
	for w in draws:
		seen[w] = _judge("merch", Contracts.get_merch_appeal(w), 15.0, judgement)
	draws.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return float(seen[a]) > float(seen[b]))
	for w in draws.slice(0, 5):
		for kind in Merch.get_allowed_kinds(w):
			if Merch.get_lines().size() >= Merch.get_max_lines():
				return
			var cost: int = int(Merch.get_batch(w, kind, MERCH_BATCH_WEEKS)["cost"])
			if GameState.finances.balance > cost * MERCH_LAUNCH_CASH and Merch.launch(w, kind, MERCH_BATCH_WEEKS) == "":
				_note("merch", "Launched a %s line for %s." % [Merch.word(kind), w.wrestler_name])


static func _academy() -> void:
	for w in GameState.trainees.duplicate():
		if not Development.is_ready(w):
			continue
		var problem: String = Development.promote(w)
		if problem == "":
			_note("academy", "Promoted %s from the academy to the main roster." % w.wrestler_name)
		else:
			_note("academy", "%s is ready, but: %s" % [w.wrestler_name, problem])
			return
