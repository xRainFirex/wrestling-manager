extends RefCounted
class_name Brands

## SPLITTING THE ROSTER INTO BRANDS - pure logic, no UI. Numbers live in GameState.brands (a list of Brand;
## empty = no split) and GameState.brand_state ({"last_draft_day", "log"}); each wrestler's brand is
## Wrestler.brand, and shows, series and titles carry a brand name too (OPEN = "Unassigned" = open to everyone).
##
## THE RULES
## - A show with a brand (a house show, a weekly TV show) books only that brand's wrestlers. PPVs and Main
##   Events are OPEN whatever their brand, as is any show or title left on "Unassigned". A branded show may
##   also feature up to MAX_GUESTS wrestlers from other brands: a CROSSOVER (check_card).
## - A title with a brand can only be defended on that brand's shows, or on an open show.
## - A split lets a bigger promotion carry more shows before a region tires of them (see
##   get_market_multiplier, used by Market.get_ratio), since each brand is its own product.
## - New signings and graduates join the smallest brand (assign_new); the roster is checked every day.
##
## HOW A ROSTER IS SPLIT (split): by DRAFT LOTTERY (a random order, a snake draft of the best available), a BALANCED
## split (deal the roster out by star power, no luck), or ASSIGN MYSELF (everyone starts on the first brand). A
## tag team or stable is never broken up by a split or a draft: it goes to wherever most of its members were. A
## DRAFT (draft) can be held every DRAFT_COOLDOWN_DAYS: it reshuffles the roster the same way, except that
## a brand keeps the champions of its own titles. merge() undoes it all.
##
## PHASE 65
## - GENERAL MANAGERS (Brand.general_manager): each brand can have an on-screen GM - a wrestler on your roster, a member of staff (an
##   on-screen Manager or anyone backstage), an alumnus, or ANONYMOUS_GM. Nobody can run two brands (the Anonymous GM can). A GM who is
##   no longer anywhere is dropped on Monday. The ANONYMOUS GM emails a memo every Monday (weekly_update) with a DIRECTIVE for the
##   brand - feature someone, put two together, or bench a star - judged a week later against the brand's shows (honoured or ignored,
##   and the wrestlers named feel it).
## - DRAFT NIGHT: the draft is a live TV special run in SEGMENTS. start_draft_night builds the pool (everyone but a brand's own
##   champions), then the brands pick in a snake order - the GM of the brand on the clock picks (get_gm_choice: an Anonymous GM is
##   unpredictable, a wrestler GM favours friends, anyone else takes the best left), or you make the pick yourself (make_draft_pick).
##   Every pick gets a crowd reaction (a big pop, a steal, a reach...); every segment the fans post about it, and at the end the dirt
##   sheets write it up. draft() still runs a whole draft in one go.

const OPEN: String = "Unassigned"
const OPEN_TYPES: Array[String] = ["PPV", "Main Event"]
const MAX_GUESTS: int = 2
const MAX_BRANDS: int = 3
const DRAFT_COOLDOWN_DAYS: int = 90
const LOG_KEPT: int = 12
## Suggested names and colours for the brands of a new split.
const DEFAULT_NAMES: Array[String] = ["Red", "Blue", "Gold"]
const DEFAULT_COLORS: Array[Color] = [Color("#e5534b"), Color("#4aa3ff"), Color("#d4a017")]
const METHODS: Array[String] = ["Draft lottery", "Balanced split", "Assign myself"]
const METHOD_BLURBS: Dictionary = {
	"Draft lottery": "A random order, then the brands take turns picking the best wrestler left (a snake draft). The luck of the draw matters.",
	"Balanced split": "The roster is dealt out by star power so every brand gets a fair share of stars. No luck.",
	"Assign myself": "Everyone starts on the first brand and you move them across on the Roster tab.",
}


## Phase 65: "draft_night" is the live draft ({} = none - see start_draft_night) and "last_picks" the picks of the last split or draft.
## Older saves' brand_state lacks both; every read uses .get with a default.
static func create_state() -> Dictionary:
	return {"last_draft_day": -999, "log": [], "draft_night": {}, "last_picks": []}


# --- Reading -----------------------------------------------------------------------------------

static func is_split() -> bool:
	return GameState.brands.size() >= 2


static func get_names() -> Array[String]:
	var names: Array[String] = []
	for brand in GameState.brands:
		names.append(brand.brand_name)
	return names


static func get_brand(brand_name: String) -> Brand:
	for brand in GameState.brands:
		if brand.brand_name == brand_name:
			return brand
	return null


static func get_color(brand_name: String) -> Color:
	var brand: Brand = get_brand(brand_name)
	return brand.color if brand != null else UITheme.TEXT_DIM


## The wrestlers on a brand.
static func get_members(brand_name: String) -> Array[Wrestler]:
	var members: Array[Wrestler] = []
	for w in GameState.roster:
		if w.brand == brand_name:
			members.append(w)
	return members


## What to show for a brand name: "All brands" for an open show or title.
static func display(brand_name: String) -> String:
	return "All brands" if brand_name == OPEN or brand_name == "" else brand_name


## What a show, series or title can be assigned to: the open choice, then each brand.
static func get_choices() -> Array[String]:
	var choices: Array[String] = [OPEN]
	choices.append_array(get_names())
	return choices


## (Phase 87) How many weekly TV shows the promotion has: one per TV deal (each deal is a weekly series - Finances.sign_tv_deal).
static func get_weekly_tv_count() -> int:
	return GameState.finances.tv_deals.size() if GameState.finances != null else 0


## (Phase 87) A warning for splitting into `brand_count` brands with fewer weekly TV shows than brands ("" if every brand can have one):
## the brands left without TV get no regular cards, and the network sees thin shows (BrandSplitPopup shows it in amber).
static func get_tv_split_warning(brand_count: int) -> String:
	var tv_count: int = get_weekly_tv_count()
	if brand_count <= tv_count:
		return ""
	return "Warning: Splitting into %d brands with only %d weekly TV %s will leave some brands without regular television, risking empty cards and network penalties." % [brand_count, tv_count, "show" if tv_count == 1 else "shows"]


## More brands, more product: how much more show a region can take before it tires (Market.get_ratio).
static func get_market_multiplier() -> float:
	return 1.0 + 0.25 * maxi(GameState.brands.size() - 1, 0) if is_split() else 1.0


static func get_champions(brand_name: String) -> Array[String]:
	var names: Array[String] = []
	for title in GameState.titles:
		if title.is_active and not title.is_vacant and title.brand == brand_name:
			for holder in title.holder_names:
				names.append(holder)
	return names


# --- Booking rules -------------------------------------------------------------------------------

## Does this show book only one brand's wrestlers? (Only when the roster is split.)
static func is_branded(show: Show) -> bool:
	return is_split() and get_brand(show.brand) != null and not OPEN_TYPES.has(show.show_type)


## Can this wrestler work the show without being a guest?
static func belongs_on(w: Wrestler, show: Show) -> bool:
	return not is_branded(show) or w.brand == show.brand


## Wrestlers on a card who are guests from other brands (matches and segments, by name).
static func get_guests(show: Show, extra_names: Array = []) -> Array[String]:
	var guests: Array[String] = []
	if not is_branded(show):
		return guests
	var names: Array[String] = Market.get_card_names(show)
	for extra in extra_names:
		if not names.has(extra):
			names.append(extra)
	for wrestler_name in names:
		var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
		if w != null and w.brand != show.brand:
			guests.append(wrestler_name)
	return guests


## "" if these extra wrestlers can join the show's card, otherwise why not (too many outsiders, or - phase 63 - someone on a
## limited-dates deal and the show is away from their home region; see Contracts.can_work_show).
static func check_card(show: Show, extra_names: Array) -> String:
	for extra_name in extra_names:
		var worker: Wrestler = GameState.get_wrestler_by_name(String(extra_name))
		if worker != null and not Contracts.can_work_show(worker, show):
			return "%s's deal is limited to dates in their home region (%s), and %s is in the %s." % [
				worker.get_display_name(), worker.home_region, show.show_name, Market.get_region(show)]
	if not is_branded(show):
		return ""
	var guests: Array[String] = get_guests(show, extra_names)
	if guests.size() > MAX_GUESTS:
		return "%s is a %s show: only %s talent can work it, plus up to %d guests from other brands (already %d: %s)." % [
			show.show_name, show.brand, show.brand, MAX_GUESTS, guests.size(), ", ".join(guests)]
	return ""


## check_card for a SWAP: `new_name` takes `old_name`'s place on the card (an emergency substitute, a tournament substitution, a one-night
## tournament bout's winner filling a "Winner of..." side). The guest count leaves `old_name` out, since they are leaving; "" or why not.
static func check_swap(show: Show, old_name: String, new_name: String) -> String:
	var worker: Wrestler = GameState.get_wrestler_by_name(new_name)
	if worker != null and not Contracts.can_work_show(worker, show):
		return "%s's deal is limited to dates in their home region (%s), and %s is in the %s." % [
			worker.get_display_name(), worker.home_region, show.show_name, Market.get_region(show)]
	if not is_branded(show):
		return ""
	var guests: Array[String] = get_guests(show, [new_name])
	if old_name != "" and old_name != new_name:
		guests.erase(old_name)
	if guests.size() > MAX_GUESTS:
		return "%s is a %s show: only %s talent can work it, plus up to %d guests from other brands (with %s it would be %d: %s)." % [
			show.show_name, show.brand, show.brand, MAX_GUESTS, new_name, guests.size(), ", ".join(guests)]
	return ""


## Can this title be defended on this show?
static func title_fits_show(title: Title, show: Show) -> bool:
	if not is_split() or title.brand == OPEN or get_brand(title.brand) == null:
		return true
	return not is_branded(show) or show.brand == OPEN or show.brand == title.brand


## Wrestlers booked on a still-to-come branded show who are guests beyond the limit (or who changed brand since
## being booked) - for the warning on the event page.
static func get_conflicts(show: Show) -> Array[String]:
	var guests: Array[String] = get_guests(show)
	if guests.size() <= MAX_GUESTS:
		return []
	return guests


# --- Making and undoing the split ----------------------------------------------------------------

## A fair value for a draft or a balanced split: how good the wrestler is now, how over, and their promise.
static func get_draft_value(w: Wrestler) -> float:
	return w.get_overall_rating() * 0.5 + w.popularity * 0.3 + w.potential_rating * 0.2


## Splits the roster into brands named `names` (2 or 3, each different and not empty), by `method` (see METHODS).
## Returns {"ok": bool, "text": String}. (Phase 96) `quiet`: no Inbox memo - a promotion that starts split has its brands in the owner's
## welcome memo instead (Welcome.build_memo).
static func split(names: Array, method: String, quiet: bool = false) -> Dictionary:
	if is_split():
		return {"ok": false, "text": "The roster is already split."}
	if names.size() < 2 or names.size() > MAX_BRANDS:
		return {"ok": false, "text": "Choose two or three brands."}
	var seen: Dictionary = {}
	for brand_name in names:
		var clean: String = String(brand_name).strip_edges()
		if clean == "" or clean == OPEN or seen.has(clean.to_lower()):
			return {"ok": false, "text": "Every brand needs its own name."}
		seen[clean.to_lower()] = true
	if GameState.roster.size() < names.size() * 4:
		return {"ok": false, "text": "You need at least four wrestlers per brand to split (you have %d)." % GameState.roster.size()}

	GameState.brands = []
	for i in range(names.size()):
		var brand := Brand.new()
		brand.brand_name = String(names[i]).strip_edges()
		brand.color = DEFAULT_COLORS[i % DEFAULT_COLORS.size()]
		GameState.brands.append(brand)

	var picks: Array[Dictionary] = []
	match method:
		"Draft lottery":
			picks = _snake_draft(GameState.roster.duplicate(), get_names(), false)
		"Balanced split":
			picks = _deal_out()
		_:
			for w in GameState.roster:
				w.brand = get_names()[0]
	keep_groups_together()
	GameState.brand_state["last_draft_day"] = GameState.get_total_days_elapsed()
	GameState.brand_state["last_picks"] = picks
	var text: String = "The roster is split into %s (%s)." % [" and ".join(get_names()), method.to_lower()]
	_log(text)
	if not quiet:
		Inbox.post("Board", "The roster is split into brands", "%s %s" % [text, _summary()], "res://ui/screens/brands_screen.tscn")
	return {"ok": true, "text": text, "picks": picks}


## (Phase 94) A promotion that starts split (Promotion.start_brands - [{"name", "color"}]): a BALANCED split at the start of the game
## (every brand a fair share of stars; groups kept together), each brand in its preset colour. Returns split's result.
static func start_split(specs: Array[Dictionary]) -> Dictionary:
	var names: Array[String] = []
	for spec in specs:
		names.append(String(spec["name"]))
	var result: Dictionary = split(names, "Balanced split", true)
	if bool(result["ok"]):
		for i in range(mini(specs.size(), GameState.brands.size())):
			if specs[i].has("color"):
				GameState.brands[i].color = specs[i]["color"]
	return result


## Draws the roster again in one go: a whole Draft Night (phase 65) with every pick left to the GMs - every brand keeps the champions
## of its own titles. Returns {"ok", "text", "picks", "moved"}.
static func draft() -> Dictionary:
	var started: Dictionary = start_draft_night()
	if not bool(started["ok"]):
		return started
	return sim_rest_of_draft()


## Undoes the split: everyone is on one roster again, and shows, series and titles are open to all.
static func merge() -> void:
	GameState.brands = []
	GameState.brand_state["draft_night"] = {}
	for w in GameState.roster:
		w.brand = ""
	for show in GameState.events:
		show.brand = OPEN
	for series in GameState.show_series:
		series.brand = OPEN
	for title in GameState.titles:
		title.brand = OPEN
	_log("The brands were merged back into one roster.")


## Moves a wrestler to a brand.
static func assign(w: Wrestler, brand_name: String) -> void:
	if get_brand(brand_name) != null:
		w.brand = brand_name


## (Phase 61) "" if these two can be traded (swap brands), or why not: both on your roster, the roster split, different brands, and neither
## holding a title that belongs to their brand.
static func check_trade(a: Wrestler, b: Wrestler) -> String:
	if not is_split():
		return "Split the roster into brands first."
	if a == null or b == null or a == b or not GameState.roster.has(a) or not GameState.roster.has(b):
		return "Pick two wrestlers on your roster."
	if a.brand == b.brand:
		return "%s and %s are on the same brand." % [a.wrestler_name, b.wrestler_name]
	for w in [a, b]:
		for title in Contracts.get_titles_held(w):
			if title.brand == w.brand and title.brand != OPEN:
				return "%s holds the %s, which belongs to %s - vacate it or drop it first." % [w.wrestler_name, title.title_name, w.brand]
	return ""


## (Phase 61) A brand trade: the two swap brands. The one leaving the brand they liked grumbles a little (morale -2 each); Inbox note.
static func trade_workers(a: Wrestler, b: Wrestler) -> String:
	var problem: String = check_trade(a, b)
	if problem != "":
		return problem
	var brand_a: String = a.brand
	a.brand = b.brand
	b.brand = brand_a
	a.morale = clampi(a.morale - 2, 0, 100)
	b.morale = clampi(b.morale - 2, 0, 100)
	Inbox.post("Roster", "Brand trade: %s for %s" % [a.wrestler_name, b.wrestler_name],
		"%s moves to %s and %s to %s." % [a.wrestler_name, a.brand, b.wrestler_name, b.brand], "wrestler:%s" % a.wrestler_name)
	return ""


## A wrestler who has just joined (signed, or graduated from the academy) goes to the smallest brand.
static func assign_new(w: Wrestler) -> void:
	if not is_split():
		w.brand = ""
		return
	var best: String = ""
	var fewest: int = 9999
	for brand_name in get_names():
		var count: int = get_members(brand_name).size()
		if count < fewest:
			fewest = count
			best = brand_name
	w.brand = best


## Every day: anyone without a valid brand (a signing who slipped through) is given one.
static func daily_update() -> void:
	if GameState.roster.is_empty():
		return
	if not is_split():
		return
	for w in GameState.roster:
		if get_brand(w.brand) == null:
			assign_new(w)


## A tag team or stable is never split across brands: everyone goes where most of them are (a tie: the first
## member's brand).
static func keep_groups_together() -> void:
	var components: Array = _get_group_components()
	for component in components:
		var counts: Dictionary = {}
		var members: Array[Wrestler] = []
		for member_name in component:
			var w: Wrestler = GameState.get_wrestler_by_name(member_name)
			if w != null:
				members.append(w)
				counts[w.brand] = int(counts.get(w.brand, 0)) + 1
		if members.size() < 2:
			continue
		var winner: String = members[0].brand
		for brand_name in counts:
			if int(counts[brand_name]) > int(counts.get(winner, 0)):
				winner = brand_name
		for w in members:
			w.brand = winner


## Groups of wrestlers who must stay on one brand: every tag team and stable, where groups that share a member (a wrestler can
## be in a tag team AND a stable) are merged into one. Each is an Array of names.
static func _get_group_components() -> Array:
	var components: Array = []
	for faction in GameState.factions:
		if faction.members.size() < 2:
			continue
		var merged: Array = faction.members.duplicate()
		var separate: Array = []
		for component in components:
			var overlaps: bool = false
			for member_name in component:
				if merged.has(member_name):
					overlaps = true
					break
			if overlaps:
				for member_name in component:
					if not merged.has(member_name):
						merged.append(member_name)
			else:
				separate.append(component)
		separate.append(merged)
		components = separate
	return components


## Brand -> [wrestler names] for a summary line.
static func _summary() -> String:
	var parts: Array[String] = []
	for brand_name in get_names():
		parts.append("%s: %d" % [brand_name, get_members(brand_name).size()])
	return "(" + ", ".join(parts) + " wrestlers.)"


static func _log(text: String) -> void:
	var log: Array = GameState.brand_state.get("log", [])
	log.append({"date": GameState.get_date_from_total_days(GameState.get_total_days_elapsed()), "text": text})
	while log.size() > LOG_KEPT:
		log.pop_front()
	GameState.brand_state["log"] = log


# --- Draft and deal ---------------------------------------------------------------------------------

## A snake draft of `pool` between the brands in a random order: the first brand picks first in the
## first round, last in the second, and so on, each taking the best wrestler left. Wrestlers not in the
## pool (protected champions) stay where they are; every pool member is assigned. Returns the picks:
## [{"round", "pick", "brand", "wrestler"}].
static func _snake_draft(pool: Array, brand_names: Array[String], _keep: bool) -> Array[Dictionary]:
	var order: Array[String] = brand_names.duplicate()
	order.shuffle()
	# Scouting is never perfect: each wrestler's value gets a little noise (worked out once, so the sort is consistent).
	var scored: Array[Dictionary] = []
	for w in pool:
		scored.append({"w": w, "v": get_draft_value(w) + randf_range(-4.0, 4.0)})
	scored.sort_custom(func(a: Dictionary, b: Dictionary): return a["v"] > b["v"])
	var remaining: Array = []
	for entry in scored:
		remaining.append(entry["w"])
	var picks: Array[Dictionary] = []
	var round_number: int = 0
	var pick_number: int = 0
	while not remaining.is_empty():
		var turn_order: Array[String] = order.duplicate()
		if round_number % 2 == 1:
			turn_order.reverse()
		for brand_name in turn_order:
			if remaining.is_empty():
				break
			var w: Wrestler = remaining.pop_front()
			w.brand = brand_name
			pick_number += 1
			picks.append({"round": round_number + 1, "pick": pick_number, "brand": brand_name, "wrestler": w.wrestler_name})
			# Going early is flattering; being left to the end isn't.
			if round_number == 0:
				w.morale = clampi(w.morale + 3, 0, 100)
		round_number += 1
	return picks


## Deals the roster out, best first, to the brand with the fewest wrestlers (then the least star power) so far. A tag team or
## stable is dealt as one unit, so groups never skew the split.
static func _deal_out() -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	var grouped: Dictionary = {}
	for component in _get_group_components():
		var members: Array[Wrestler] = []
		var value: float = 0.0
		for member_name in component:
			var w: Wrestler = GameState.get_wrestler_by_name(member_name)
			if w != null:
				members.append(w)
				grouped[w.wrestler_name] = true
				value += get_draft_value(w)
		if not members.is_empty():
			units.append({"members": members, "value": value})
	for w in GameState.roster:
		if not grouped.has(w.wrestler_name):
			units.append({"members": [w] as Array[Wrestler], "value": get_draft_value(w)})
	# The best wrestlers go first; a big group counts by its best member.
	units.sort_custom(func(a: Dictionary, b: Dictionary): return a["value"] / a["members"].size() > b["value"] / b["members"].size())

	var totals: Dictionary = {}
	var counts: Dictionary = {}
	for brand_name in get_names():
		totals[brand_name] = 0.0
		counts[brand_name] = 0
	var picks: Array[Dictionary] = []
	var pick_number: int = 0
	for unit in units:
		var best: String = get_names()[0]
		for brand_name in get_names():
			if int(counts[brand_name]) < int(counts[best]) or (int(counts[brand_name]) == int(counts[best]) and float(totals[brand_name]) < float(totals[best])):
				best = brand_name
		for w in unit["members"]:
			w.brand = best
			pick_number += 1
			picks.append({"round": 0, "pick": pick_number, "brand": best, "wrestler": w.wrestler_name})
		totals[best] = float(totals[best]) + float(unit["value"])
		counts[best] = int(counts[best]) + unit["members"].size()
	return picks


# --- General managers (phase 65) ------------------------------------------------------------------------

const ANONYMOUS_GM: String = "Anonymous GM"
## Alumni offered as GMs (the most popular first).
const GM_ALUMNI_SHOWN: int = 10
## The Anonymous GM's directives: how often each kind comes up, and the memo's openings and sign-offs (mixed at random, so no two
## memos read the same).
const DIRECTIVE_WEIGHTS: Dictionary = {"feature": 45.0, "pairing": 35.0, "bench": 20.0}
const MEMO_OPENERS: Array[String] = [
	"*ding* May I have your attention please. I have just received an email from the Anonymous GM.",
	"The laptop on the ring post lights up. A new message from the Anonymous GM.",
	"Another email, sent at 3:14am from an address nobody can trace.",
	"The Anonymous GM has been watching. Closely.",
	"Subject line: READ THIS. Sender: unknown.",
	"Somebody left a printed memo on every seat in catering. It's signed \"The GM\".",
]
const MEMO_SIGNOFFS: Array[String] = [
	"And that's the bottom line.", "This is not a request.", "Don't make me send another email.", "I'll be watching.",
	"Consider yourselves informed.", "Ignore this at your peril.", "Cheers.",
]


## What kind of GM `gm_name` is: "Anonymous", "Wrestler" (on your roster), "Manager" (an on-screen Manager on staff), "Staff" (anyone else
## backstage), "Alumnus", or "" (nobody by that name any more).
static func get_gm_kind(gm_name: String) -> String:
	if gm_name == "":
		return ""
	if gm_name == ANONYMOUS_GM:
		return "Anonymous"
	for w in GameState.roster:
		if w.wrestler_name == gm_name:
			return "Wrestler"
	for member in Staff.get_staff():
		if member.staff_name == gm_name:
			return "Manager" if member.role == "Manager" else "Staff"
	for w in GameState.alumni:
		if w.wrestler_name == gm_name:
			return "Alumnus"
	return ""


## "Kai Storm (Wrestler)", "Anonymous GM", or "None".
static func describe_gm(brand: Brand) -> String:
	if brand.general_manager == "":
		return "None"
	if brand.general_manager == ANONYMOUS_GM:
		return ANONYMOUS_GM
	return "%s (%s)" % [brand.general_manager, get_gm_kind(brand.general_manager)]


## Who could be named GM, for the picker: {"name", "kind"} - the Anonymous GM, your staff (Managers first), your roster (most popular
## first), then the best-known alumni.
static func get_gm_candidates() -> Array[Dictionary]:
	var found: Array[Dictionary] = [{"name": ANONYMOUS_GM, "kind": "Anonymous"}]
	var staff: Array[StaffMember] = Staff.get_staff().duplicate()
	staff.sort_custom(func(a: StaffMember, b: StaffMember) -> bool: return int(a.role == "Manager") > int(b.role == "Manager"))
	for member in staff:
		found.append({"name": member.staff_name, "kind": "Manager" if member.role == "Manager" else "Staff"})
	var roster: Array[Wrestler] = GameState.roster.duplicate()
	roster.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
	for w in roster:
		found.append({"name": w.wrestler_name, "kind": "Wrestler"})
	var alumni: Array[Wrestler] = GameState.alumni.duplicate()
	alumni.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
	for w in alumni.slice(0, GM_ALUMNI_SHOWN):
		found.append({"name": w.wrestler_name, "kind": "Alumnus"})
	return found


## Names `gm_name` GM of `brand` ("" stands the GM down). Returns "" or why not.
static func set_gm(brand: Brand, gm_name: String) -> String:
	if brand == null:
		return "No such brand."
	if gm_name == "":
		brand.general_manager = ""
		brand.gm_directive = {}
		_log("%s no longer has a General Manager." % brand.brand_name)
		return ""
	var kind: String = get_gm_kind(gm_name)
	if kind == "":
		return "%s can't be found." % gm_name
	if gm_name != ANONYMOUS_GM:
		for other in GameState.brands:
			if other != brand and other.general_manager == gm_name:
				return "%s is already General Manager of %s." % [gm_name, other.brand_name]
	brand.general_manager = gm_name
	brand.gm_directive = {}
	if kind == "Wrestler":
		var w: Wrestler = GameState.get_wrestler_by_name(gm_name)
		if w != null:
			w.morale = clampi(w.morale + 3, 0, 100)
	var text: String = "%s is the new General Manager of %s." % [describe_gm(brand), brand.brand_name]
	_log(text)
	Inbox.post("Roster", "%s has a new General Manager" % brand.brand_name, text, "res://ui/screens/brands_screen.tscn")
	return ""


## Every Monday (from GameState._process_new_week): a GM who is no longer anywhere is dropped, and each Anonymous GM's last directive
## is judged and a new memo sent.
static func weekly_update() -> void:
	if not is_split():
		return
	for brand in GameState.brands:
		if brand.general_manager != "" and get_gm_kind(brand.general_manager) == "":
			Inbox.post("Roster", "%s has no General Manager" % brand.brand_name,
				"%s is no longer around to run %s. Name a new General Manager on the Brands screen." % [brand.general_manager, brand.brand_name],
				"res://ui/screens/brands_screen.tscn")
			brand.general_manager = ""
			brand.gm_directive = {}
			continue
		if brand.general_manager == ANONYMOUS_GM:
			_judge_directive(brand)
			_issue_directive(brand)


## The Anonymous GM's next directive for a brand, and the memo announcing it (a unique Inbox message).
static func _issue_directive(brand: Brand) -> void:
	var members: Array[Wrestler] = []
	for w in get_members(brand.brand_name):
		if not w.is_injured:
			members.append(w)
	if members.size() < 3:
		return
	members.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
	var kind: String = _weighted_pick(DIRECTIVE_WEIGHTS)
	var names: Array[String] = []
	var order: String = ""
	match kind:
		"feature":
			# Someone from the lower half, given a spotlight nobody saw coming.
			var w: Wrestler = members[randi_range(floori(members.size() / 2.0), members.size() - 1)]
			names.append(w.wrestler_name)
			order = "%s will be on the next %s show. I don't care where on the card. Make it happen." % [w.get_display_name(), brand.brand_name]
		"pairing":
			var a: Wrestler = members[randi() % members.size()]
			var b: Wrestler = members[randi() % members.size()]
			var tries: int = 0
			while (b == a or (b.disposition == a.disposition and tries < 6)) and tries < 12:
				b = members[randi() % members.size()]
				tries += 1
			if b == a:
				return
			names.append(a.wrestler_name)
			names.append(b.wrestler_name)
			order = "%s and %s. In the same match. This week. You can thank me later." % [a.get_display_name(), b.get_display_name()]
		_:
			var star: Wrestler = members[randi() % mini(5, members.size())]
			names.append(star.wrestler_name)
			order = "%s is getting too comfortable. They are OFF the next %s show." % [star.get_display_name(), brand.brand_name]
	var today: int = GameState.get_total_days_elapsed()
	brand.gm_directive = {"kind": kind, "names": names, "text": order, "day": today}
	var memo: String = "%s\n\n%s\n\n%s" % [MEMO_OPENERS[randi() % MEMO_OPENERS.size()], order, MEMO_SIGNOFFS[randi() % MEMO_SIGNOFFS.size()]]
	Inbox.post("Roster", "A memo from the %s GM" % brand.brand_name, memo, "res://ui/screens/brands_screen.tscn",
		"anon_gm:%s:%d" % [brand.brand_name, today], ANONYMOUS_GM)


## Was the last directive honoured on the brand's shows since it was sent? Honoured: the wrestlers featured are pleased (+2 morale).
## Ignored: they were promised a spot (-1 morale) - or the benched star worked anyway. No brand show in that time: it lapses quietly.
static func _judge_directive(brand: Brand) -> void:
	var directive: Dictionary = brand.gm_directive
	if directive.is_empty():
		return
	brand.gm_directive = {}
	var since: int = int(directive["day"])
	var names: Array = directive["names"]
	var shows: Array[Show] = []
	for event in GameState.events:
		if event.is_completed and event.brand == brand.brand_name and event.scheduled_total_days >= since:
			shows.append(event)
	if shows.is_empty():
		return
	var honoured: bool = false
	match String(directive["kind"]):
		"feature":
			for event in shows:
				honoured = honoured or Market.get_card_names(event).has(names[0])
		"pairing":
			for event in shows:
				for match_data in event.matches:
					var people: Array[String] = MatchTypes.get_participants(match_data)
					honoured = honoured or (people.has(names[0]) and people.has(names[1]))
		_:
			honoured = true
			for event in shows:
				if Market.get_card_names(event).has(names[0]):
					honoured = false
	var kind: String = String(directive["kind"])
	for wrestler_name in names:
		var w: Wrestler = GameState.get_wrestler_by_name(String(wrestler_name))
		if w == null or kind == "bench":
			continue
		w.morale = clampi(w.morale + (2 if honoured else -1), 0, 100)
	_log("%s: the Anonymous GM's order (%s) was %s." % [brand.brand_name, String(directive["text"]).get_slice(".", 0), "carried out" if honoured else "ignored"])


static func _weighted_pick(weights: Dictionary) -> String:
	var total: float = 0.0
	for key in weights:
		total += float(weights[key])
	var roll: float = randf() * total
	for key in weights:
		roll -= float(weights[key])
		if roll <= 0.0:
			return String(key)
	return String(weights.keys()[0])


# --- Draft Night (phase 65) --------------------------------------------------------------------------------

## What each segment of the broadcast is called (then "Segment N").
const DRAFT_SEGMENT_NAMES: Array[String] = ["Opening Round", "Second Hour", "Main Event Segment", "Late Picks", "Final Call"]
## Picks per segment: a snake round there and back (at least this many).
const DRAFT_MIN_SEGMENT_PICKS: int = 4


static func get_draft_night() -> Dictionary:
	return GameState.brand_state.get("draft_night", {})


static func is_draft_live() -> bool:
	return not get_draft_night().is_empty()


## "" if a Draft Night could start now, or why not.
static func check_can_start_draft() -> String:
	if not is_split():
		return "The roster isn't split."
	if is_draft_live():
		return "Draft Night is already under way."
	var wait: int = DRAFT_COOLDOWN_DAYS - (GameState.get_total_days_elapsed() - int(GameState.brand_state.get("last_draft_day", -999)))
	if wait > 0:
		return "The last draft was recently: the next one can be held in %s." % UITheme.plural(wait, "day")
	return ""


## Opens Draft Night: the pool is everyone but a brand's own champions, ranked (with a little scouting noise) by draft value; the brands
## pick in a random snake order. Nobody moves until they are picked. Returns {"ok", "text"}.
static func start_draft_night() -> Dictionary:
	var problem: String = check_can_start_draft()
	if problem != "":
		return {"ok": false, "text": problem}
	var scored: Array[Dictionary] = []
	var before: Dictionary = {}
	for w in GameState.roster:
		before[w.wrestler_name] = w.brand
		var protected: bool = false
		for brand_name in get_names():
			if get_champions(brand_name).has(w.wrestler_name) and w.brand == brand_name:
				protected = true
		if not protected:
			scored.append({"name": w.wrestler_name, "v": get_draft_value(w) + randf_range(-4.0, 4.0)})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["v"] > b["v"])
	var pool: Array = []
	var ranks: Dictionary = {}
	for i in range(scored.size()):
		pool.append(scored[i]["name"])
		ranks[scored[i]["name"]] = i + 1
	var order: Array = get_names().duplicate()
	order.shuffle()
	GameState.brand_state["draft_night"] = {
		"order": order, "pool": pool, "ranks": ranks, "picks": [], "segment": 1, "segment_start": 0,
		"per_segment": maxi(order.size() * 2, DRAFT_MIN_SEGMENT_PICKS), "before": before, "day": GameState.get_total_days_elapsed(),
	}
	var text: String = "Draft Night is live: %s wrestlers in the pool, %s picking first." % [pool.size(), order[0]]
	_log(text)
	return {"ok": true, "text": text}


## The brand on the clock (snake order), or "" when no draft is live.
static func get_on_the_clock() -> String:
	var night: Dictionary = get_draft_night()
	if night.is_empty():
		return ""
	var order: Array = night["order"]
	var turn: int = (night["picks"] as Array).size()
	var index: int = turn % order.size()
	if floori(turn / float(order.size())) % 2 == 1:
		index = order.size() - 1 - index
	return String(order[index])


## "Opening Round", "Second Hour"... for a segment number.
static func get_segment_name(segment: int) -> String:
	return DRAFT_SEGMENT_NAMES[segment - 1] if segment >= 1 and segment <= DRAFT_SEGMENT_NAMES.size() else "Segment %d" % segment


## Who the brand's GM would take: an Anonymous GM is unpredictable (any of the best six), a wrestler GM takes a friend if one of the best
## eight is, anyone else (or no GM) takes the best left.
static func get_gm_choice(brand_name: String) -> String:
	var pool: Array = get_draft_night().get("pool", [])
	if pool.is_empty():
		return ""
	var brand: Brand = get_brand(brand_name)
	var gm: String = brand.general_manager if brand != null else ""
	match get_gm_kind(gm):
		"Anonymous":
			return String(pool[randi() % mini(6, pool.size())])
		"Wrestler":
			var gm_w: Wrestler = GameState.get_wrestler_by_name(gm)
			var best: String = String(pool[0])
			var best_bond: int = Relationships.FRIEND - 1
			for i in range(mini(8, pool.size()) if gm_w != null else 0):
				var bond: int = Relationships.get_bond(gm_w, String(pool[i]))
				if bond > best_bond:
					best_bond = bond
					best = String(pool[i])
			return best
	return String(pool[0])


## Makes the pick for the brand on the clock: `wrestler_name` if you choose (it must be in the pool), otherwise the GM's choice. The
## wrestler moves to that brand; the crowd reacts (_pick_reaction); a segment that is full closes (the fans post), and an empty pool
## ends the night. Returns the pick {"round", "pick", "brand", "wrestler", "segment", "reaction", "tone", "by"}, or {} if nothing happened.
static func make_draft_pick(wrestler_name: String = "") -> Dictionary:
	var night: Dictionary = get_draft_night()
	if night.is_empty():
		return {}
	var pool: Array = night["pool"]
	# Anyone who has left the roster since the night began just drops out of the pool.
	for i in range(pool.size() - 1, -1, -1):
		var still_here: Wrestler = GameState.get_wrestler_by_name(String(pool[i]))
		if still_here == null or not GameState.roster.has(still_here):
			pool.remove_at(i)
	if pool.is_empty():
		_finish_draft_night()
		return {}
	var brand_name: String = get_on_the_clock()
	var by: String = "You"
	if wrestler_name == "":
		wrestler_name = get_gm_choice(brand_name)
		var brand: Brand = get_brand(brand_name)
		by = "GM" if brand != null and brand.general_manager != "" else "Scouts"
	if not pool.has(wrestler_name):
		return {}
	var w: Wrestler = GameState.get_wrestler_by_name(wrestler_name)
	pool.erase(wrestler_name)
	var picks: Array = night["picks"]
	var order_size: int = (night["order"] as Array).size()
	var pick_number: int = picks.size() + 1
	w.brand = brand_name
	var reaction: Dictionary = _pick_reaction(w, brand_name, pick_number, int(night["ranks"].get(wrestler_name, pick_number)), order_size)
	# Going early is flattering; being left to the very end isn't. A hot reaction is a little momentum.
	if pick_number <= order_size:
		w.morale = clampi(w.morale + 3, 0, 100)
	elif pool.size() < order_size:
		w.morale = clampi(w.morale - 2, 0, 100)
	w.momentum = clampi(w.momentum + (2 if int(reaction["tone"]) > 0 else (-1 if int(reaction["tone"]) < 0 else 0)), -50, 50)
	var pick: Dictionary = {
		"round": floori((pick_number - 1) / float(order_size)) + 1, "pick": pick_number, "brand": brand_name, "wrestler": wrestler_name,
		"segment": int(night["segment"]), "reaction": reaction["text"], "tone": int(reaction["tone"]), "by": by,
	}
	picks.append(pick)
	if pool.is_empty():
		_close_segment(night)
		_finish_draft_night()
	elif picks.size() - int(night["segment_start"]) >= int(night["per_segment"]):
		_close_segment(night)
	return pick


## The GMs make every pick left in the current segment. Returns the picks made.
static func run_draft_segment() -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	var night: Dictionary = get_draft_night()
	if night.is_empty():
		return made
	var segment: int = int(night["segment"])
	while is_draft_live() and int(get_draft_night()["segment"]) == segment:
		var pick: Dictionary = make_draft_pick()
		if pick.is_empty():
			break
		made.append(pick)
	return made


## The GMs make every pick left, to the end of the night. Returns {"ok", "text", "picks", "moved"} for the whole draft.
static func sim_rest_of_draft() -> Dictionary:
	var guard: int = 0
	while is_draft_live() and guard < 1000:
		guard += 1
		if make_draft_pick().is_empty() and is_draft_live():
			break
	return GameState.brand_state.get("last_result", {"ok": true, "text": "The draft is done.", "picks": GameState.brand_state.get("last_picks", []), "moved": 0})


## A crowd's reaction to a pick: a top-two talent going in the first round is an eruption, a star who slid is a steal, a big reach gets
## murmurs, a popular name a pop, anyone else polite applause. {"text", "tone" (-1, 0, 1)}.
static func _pick_reaction(w: Wrestler, brand_name: String, pick_number: int, rank: int, order_size: int) -> Dictionary:
	var gap: int = maxi(4, order_size * 2)
	var who: String = w.get_display_name()
	if rank <= 2 and pick_number <= order_size:
		return {"text": "The arena erupts: %s goes to %s!" % [who, brand_name], "tone": 1}
	if pick_number - rank >= gap:
		return {"text": "A steal! %s slid all the way to pick #%d." % [who, pick_number], "tone": 1}
	if rank - pick_number >= gap:
		return {"text": "Murmurs of confusion: %s reached for %s." % [brand_name, who], "tone": -1}
	if w.popularity >= 70:
		return {"text": "A big pop for %s." % who, "tone": 1}
	return {"text": "Polite applause for %s." % who, "tone": 0}


## A segment is over: the fans post about its best and worst moments, and the next segment begins.
static func _close_segment(night: Dictionary) -> void:
	var picks: Array = night["picks"]
	var start: int = int(night["segment_start"])
	var best: Dictionary = {}
	var worst: Dictionary = {}
	for i in range(start, picks.size()):
		var pick: Dictionary = picks[i]
		if best.is_empty() or int(pick["tone"]) > int(best["tone"]):
			best = pick
		if worst.is_empty() or int(pick["tone"]) < int(worst["tone"]):
			worst = pick
	var segment_name: String = get_segment_name(int(night["segment"]))
	if not best.is_empty() and GameState.promotion != null:
		var lines: Dictionary = {
			"Mark": {"text": "DRAFT NIGHT! %s going to %s in the %s - I lost my mind." % [best["wrestler"], best["brand"], segment_name], "tone": 1},
			"Insider": {"text": "Hearing the %s board had %s much higher than where they went. Draft Night is wild." % [worst["brand"], worst["wrestler"]], "tone": 0},
			"Purist": {"text": ("%s at pick #%d? Questionable." % [worst["wrestler"], int(worst["pick"])]) if int(worst["tone"]) < 0 else "Smart picks all round in the %s." % segment_name, "tone": int(worst["tone"])},
		}
		Internet.fan_reaction(lines, "Draft Night", int(best["tone"]), 2)
	night["segment"] = int(night["segment"]) + 1
	night["segment_start"] = picks.size()


## The night is over: tag teams and stables are pulled back together, the brands' news and the Inbox get the story, and the dirt sheets
## write it up (a good night if the crowd reactions were mostly warm).
static func _finish_draft_night() -> void:
	var night: Dictionary = get_draft_night()
	if night.is_empty():
		return
	keep_groups_together()
	var before: Dictionary = night["before"]
	var moved: int = 0
	for w in GameState.roster:
		if before.has(w.wrestler_name) and String(before[w.wrestler_name]) != w.brand:
			moved += 1
	var picks: Array = night["picks"]
	var warmth: int = 0
	for pick in picks:
		warmth += int(pick["tone"])
	GameState.brand_state["draft_night"] = {}
	GameState.brand_state["last_draft_day"] = GameState.get_total_days_elapsed()
	GameState.brand_state["last_picks"] = picks
	var text: String = "Draft Night is done: %s changed brand." % UITheme.plural(moved, "wrestler")
	GameState.brand_state["last_result"] = {"ok": true, "text": text, "picks": picks, "moved": moved}
	_log(text)
	var first: String = String(picks[0]["wrestler"]) if not picks.is_empty() else "nobody"
	Inbox.post("Roster", "Draft Night is done", "%s The first pick was %s. %s" % [text, first, _summary()], "res://ui/screens/brands_screen.tscn")
	if GameState.promotion != null:
		var tone: int = signi(warmth)
		var outlets: Array = Internet.OUTLETS.keys()
		var verdict: String = "a hit with the crowd" if tone > 0 else ("a flat night" if tone < 0 else "a mixed bag")
		Internet.add_post("dirt", String(outlets[randi() % outlets.size()]),
			"Draft Night review: %s went first overall, %s changed brand, and the live crowd made it %s." % [first, UITheme.plural(moved, "wrestler"), verdict],
			"Draft Night", tone)