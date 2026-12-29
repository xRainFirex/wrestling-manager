extends RefCounted
class_name Welcome

## DAY ONE - pure logic, no UI. A new game does not open on an empty world: `start(...)` (called at the end of GameState.start_new_game) gives you
##  - a formal welcome memo from the promotion's OWNER in the Inbox: what is expected of you, the money, where your staff are strong and where the gaps are,
##    the roster's biggest draws and the regions where the promotion is strongest, all worked out from the real starting state; and
##  - a wrestling world that has already noticed you: a handful of dirt-sheet stories (your appointment, speculation about the promotion's direction, a couple of
##    rumours that will be settled in a month like any other) and fan posts on the feed about the new booker.
## Nothing here is saved separately: it is an ordinary Inbox message and ordinary Internet posts.
## (Phase 96) The memo is the ONLY day-one memo: it also covers facilities, every TV deal, the brands of a promotion that starts split (whose
## own split memo is silenced - Brands.split's `quiet`) and the board's roster guidelines.

const STAFF_STRONG: float = 0.55
const STAFF_WEAK: float = 0.35


static func start() -> void:
	post_memo()
	seed_media()


# --- The memo -----------------------------------------------------------------------------------------------------

static func get_strength_word(strength: float) -> String:
	if strength >= 0.75:
		return "excellent"
	if strength >= STAFF_STRONG:
		return "solid"
	if strength >= STAFF_WEAK:
		return "modest"
	return "weak"


## The roles you have somebody good in: [{"role", "name", "word"}], best first.
static func get_staff_strengths() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for role in Staff.ROLE_NAMES:
		var holders: Array[StaffMember] = Staff.get_members(role)
		if holders.is_empty():
			continue
		var strength: float = Staff.get_strength(role)
		if strength >= STAFF_STRONG:
			found.append({"role": role, "name": holders[0].staff_name, "word": get_strength_word(strength), "strength": strength})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["strength"]) > float(b["strength"]))
	return found


## The roles with nobody in them, or somebody weak: [{"role", "empty": bool}].
static func get_staff_gaps() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for role in Staff.ROLE_NAMES:
		var holders: Array[StaffMember] = Staff.get_members(role)
		if holders.is_empty():
			found.append({"role": role, "empty": true})
		elif Staff.get_strength(role) < STAFF_WEAK:
			found.append({"role": role, "empty": false})
	return found


## The biggest names on the roster, most popular first.
static func get_top_draws(count: int = 3) -> Array[Wrestler]:
	var sorted: Array[Wrestler] = GameState.roster.duplicate()
	sorted.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
	return sorted.slice(0, count)


## The regions where the promotion is best known, strongest first: [{"region", "tier"}].
static func get_strongholds(count: int = 2) -> Array[Dictionary]:
	var regions: Array[String] = Market.get_region_names()
	regions.sort_custom(func(a: String, b: String) -> bool: return Market.get_reputation(a) > Market.get_reputation(b))
	var found: Array[Dictionary] = []
	for region in regions.slice(0, count):
		found.append({"region": region, "tier": Market.get_reputation_tier(region)})
	return found


static func build_memo(owner_name: String) -> String:
	var promo: String = GameState.promotion.promotion_name
	var lines: Array[String] = []
	lines.append("Dear %s," % GameState.player.first_name)
	lines.append("")
	lines.append("Welcome to %s. I am glad to have you as head booker. You now decide who wins, who loses and who gets the spotlight, and I will judge you on what the fans, the network and the bank account say about it." % promo)
	lines.append("")
	lines.append("WHAT I EXPECT")
	lines.append("- A show at least every 30 days, averaging three stars or better.")
	lines.append("- No cancelled shows, every championship held, and injuries kept under control.")
	lines.append("- The promotion stays in the black.")
	lines.append("")
	lines.append_array(_money_lines())
	lines.append_array(_tv_lines())
	lines.append_array(_brand_lines())
	lines.append_array(_guideline_lines())
	lines.append("YOUR TEAM")
	var strengths: Array[Dictionary] = get_staff_strengths()
	if strengths.is_empty():
		lines.append("- Nobody on the staff is a standout yet.")
	for entry in strengths.slice(0, 3):
		lines.append("- Your %s, %s, is %s." % [String(entry["role"]).to_lower(), entry["name"], entry["word"]])
	var gaps: Array[Dictionary] = get_staff_gaps()
	if gaps.is_empty():
		lines.append("- I can't see a gap in the staff.")
	else:
		var gap_texts: Array[String] = []
		for entry in gaps.slice(0, 4):
			gap_texts.append("no %s" % String(entry["role"]).to_lower() if entry["empty"] else "a weak %s" % String(entry["role"]).to_lower())
		lines.append("- We are short: %s. Fill the gaps on the Staff screen." % ", ".join(gap_texts))
	lines.append("")
	lines.append("YOUR DRAWS")
	var draws: Array[Wrestler] = get_top_draws(3)
	var draw_names: Array[String] = []
	for w in draws:
		draw_names.append(w.wrestler_name)
	lines.append("- %s %s the names the fans pay to see. Build around them, but don't burn them out." % [MatchTypes.join_names(draw_names), "are" if draw_names.size() > 1 else "is"])
	lines.append("")
	lines.append("WHERE WE ARE STRONG")
	var stronghold_notes: Array[String] = ["our strongest region", "next best"]
	var stronghold_index: int = 0
	for entry in get_strongholds(2):
		lines.append("- %s: %s - %s." % [entry["region"], String(entry["tier"]).to_lower(), stronghold_notes[stronghold_index]])
		stronghold_index += 1
	lines.append("- Elsewhere we have to earn it, one show at a time.")
	lines.append("")
	lines.append("Do well and you will have my full backing.")
	lines.append("")
	lines.append(owner_name)
	lines.append("Owner, %s" % promo)
	return "\n".join(lines)


## (Phase 96) The memo's MONEY AND FACILITIES section: the bank balance, the overheads and both facilities' levels.
static func _money_lines() -> Array[String]:
	var lines: Array[String] = ["MONEY AND FACILITIES"]
	lines.append("- We start with %s in the bank; our overheads run about %s a month." % [UITheme.money(GameState.finances.balance), UITheme.money(Finances.get_monthly_fixed_costs())])
	var training: int = Boardroom.get_training_facility_level()
	var academy: int = Boardroom.get_academy_facility_level()
	lines.append("- Training: a %s (level %d). Academy: a %s (level %d). Ask the board for upgrades once you have earned them." % [
		String(Boardroom.TRAINING_LEVEL_NAMES[training]).to_lower(), training, String(Boardroom.ACADEMY_LEVEL_NAMES[academy]).to_lower(), academy])
	lines.append("")
	return lines


## (Phase 96) TELEVISION: every deal - its network, night, slot, length and the production the network expects.
static func _tv_lines() -> Array[String]:
	var lines: Array[String] = ["TELEVISION"]
	if GameState.finances.tv_deals.is_empty():
		lines.append("- We have no TV deal yet. Until we do, house shows and web shows keep us in front of the fans.")
	for deal in GameState.finances.tv_deals:
		var runtime: int = Finances.get_deal_runtime(deal)
		lines.append("- %s airs %s on %s in the %s slot%s. It expects a show every week with production of %d or better - do not let the network down." % [
			deal["network"], deal["show_name"], Finances.get_deal_day_text(deal), Finances.get_slot(deal).to_lower(),
			(" for %d minutes" % runtime) if runtime > 0 else "", int(deal.get("required_production", 0))])
	lines.append("")
	return lines


## (Phase 96) THE BRANDS (only for a split roster - Brands.start_split no longer posts its own memo): each brand, its GM, its size and its
## weekly shows.
static func _brand_lines() -> Array[String]:
	var lines: Array[String] = []
	if not Brands.is_split():
		return lines
	lines.append("THE BRANDS")
	lines.append("- The roster is split into %s." % MatchTypes.join_names(Brands.get_names()))
	for brand in GameState.brands:
		var shows: Array[String] = []
		for series in GameState.show_series:
			if series.active and series.brand == brand.brand_name:
				shows.append("%s (%ss)" % [series.series_name, GameState.WEEKDAY_NAMES[series.weekday]])
		var gm: String = Brands.describe_gm(brand)
		lines.append("- %s: %d wrestlers, %s, %s." % [brand.brand_name, Brands.get_members(brand.brand_name).size(),
			"General Manager %s" % gm if gm != "None" else "no General Manager yet (name one on the Brands screen)",
			"weekly on " + ", ".join(PackedStringArray(shows)) if not shows.is_empty() else "no weekly show yet"])
	lines.append("")
	return lines


## (Phase 96) THE BOARD'S GUIDELINES: the roster quotas it checks every Monday (Boardroom.get_roster_quotas), with where we stand today.
static func _guideline_lines() -> Array[String]:
	var quotas: Dictionary = Boardroom.get_roster_quotas()
	var stars: int = 0
	for w in GameState.roster:
		if Boardroom.is_star(w):
			stars += 1
	var lines: Array[String] = ["THE BOARD'S GUIDELINES"]
	lines.append("- A roster of %d to %d (we have %d)." % [int(quotas["min"]), int(quotas["max"]), GameState.roster.size()])
	lines.append("- No more than %d main-eventers on main-event money (we have %d), and at least %d lower-carders to open the shows." % [int(quotas["max_stars"]), stars, int(quotas["min_openers"])])
	if int(quotas.get("min_women", 0)) > 0:
		lines.append("- At least %d women on the roster." % int(quotas["min_women"]))
	lines.append("")
	return lines


static func post_memo() -> void:
	var owner_name: String = NamePool.get_random_full_name()
	Inbox.post("Board", "Welcome to %s" % GameState.promotion.promotion_name, build_memo(owner_name), "res://ui/screens/boardroom_screen.tscn", "welcome", "The Owner")


# --- The world has noticed you -------------------------------------------------------------------------------------

## Dirt-sheet stories and fan posts about the new booker, on the first day.
static func seed_media() -> void:
	var promo: String = GameState.promotion.promotion_name
	var booker: String = GameState.player.get_full_name()
	var draws: Array[Wrestler] = get_top_draws(2)
	var first: String = draws[0].wrestler_name if not draws.is_empty() else "the champion"
	var second: String = draws[1].wrestler_name if draws.size() > 1 else first
	# The most promising young wrestler, and the least happy one.
	var rising: Wrestler = null
	var unhappy: Wrestler = null
	for w in GameState.roster:
		if w.age <= 27 and (rising == null or w.potential_rating - w.get_overall_rating() > rising.potential_rating - rising.get_overall_rating()):
			rising = w
		if unhappy == null or w.morale < unhappy.morale:
			unhappy = w
	var rising_name: String = rising.wrestler_name if rising != null else first
	var unhappy_name: String = unhappy.wrestler_name if unhappy != null else first
	# What each outlet has to say (their usual prefixes), and whether a rumour turns out true when it is settled.
	var stories: Array[Dictionary] = [
		{"outlet": "Ringside Report", "text": "NEW BOOKER: %s takes over creative at %s. The owner calls the promotion 'in safe hands'." % [booker, promo], "subject": promo, "tone": 0, "rumour": false, "true": true},
		{"outlet": "Pin Fall Weekly", "text": "%s inherits a locker room led by %s and %s. The mood backstage is said to be upbeat." % [booker, first, second], "subject": first, "tone": 1, "rumour": false, "true": true},
		{"outlet": "The Mat Insider", "text": "Is %s about to change direction? Sources suggest the new booker wants to build around %s." % [promo, rising_name], "subject": rising_name, "tone": 0, "rumour": true, "true": randf() < 0.5},
		{"outlet": "Backstage Whispers", "text": "%s is not thrilled about the change at the top, and not everybody is convinced." % unhappy_name, "subject": unhappy_name, "tone": -1, "rumour": true, "true": GameState.roster.is_empty() or unhappy.morale < 55},
		{"outlet": "Cageside Confidential", "text": "%s has real talent but an uneven roster. Can %s make it work?" % [promo, booker], "subject": promo, "tone": -1, "rumour": false, "true": true},
	]
	for story in stories:
		var info: Dictionary = Internet.OUTLETS[story["outlet"]]
		Internet.add_post("dirt", String(story["outlet"]), String(info["prefix"]) + String(story["text"]), String(story["subject"]), int(story["tone"]),
			{"rumour": story["rumour"], "true": story["true"]})
	Internet.fan_reaction({
		"Mark": {"text": "New booker at %s! Whatever happens, I'm here for it. Give me %s vs %s and I'm happy." % [promo, first, second], "tone": 1},
		"Purist": {"text": "Reserving judgement on %s. Show me good wrestling and a story that makes sense and I'll be won over." % booker, "tone": 0},
		"Casual": {"text": "Never heard of %s but if %s puts on a good show I'll be back." % [booker, promo], "tone": 1},
		"Hater": {"text": "Another new booker for %s. Let's see how long this one lasts." % promo, "tone": -1},
		"Old-timer": {"text": "The last few bookers ran %s into the ground. Don't bury the history, %s." % [promo, booker], "tone": -1},
		"Insider": {"text": "Hearing %s wants to push %s early. Not everybody backstage is happy about it." % [booker, rising_name], "tone": 0},
	}, promo, 0, 6)
