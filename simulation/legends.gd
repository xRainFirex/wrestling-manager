extends RefCounted
class_name Legends

## LEGEND APPEARANCES - pure logic, no UI. A retired wrestler from the alumni can be booked onto a show as a SPECIAL GUEST (Show.legend_guest =
## {"name", "role", "target"}). Old names draw and the crowd loves a moment with history in it - a Hall of Famer more so. Each role is a little different:
##  - Special Guest:           introduced to the crowd; the biggest general lift to the night.
##  - Endorses a Rising Star:  picks one wrestler on the card (target) and puts their hand up: that wrestler gains momentum and popularity.
##  - Presents a Title:        needs a title match on the card: the belt gains prestige.
## They are paid a fee when the show is run (a share of what a TV show costs to produce at your tier, more for a bigger name), refuse to come if they think
## badly of you, and need 45 days between appearances. The forecast on the event page counts the extra draw (get_draw_bonus) and every match gets a little
## more crowd reaction (get_crowd_bonus). See HallOfFame for who is in the Hall.

const MIN_OPINION: int = 25
const GAP_DAYS: int = 45
const MAX_AGE: int = 72
const HALL_FACTOR: float = 1.25
const MAX_CROWD_BONUS: float = 0.35
const ROLES: Dictionary = {
	"Special Guest": {"crowd": 0.20, "draw": 0.04, "needs": "", "blurb": "Introduced to the crowd, takes a bow and cuts a promo. The whole night feels bigger."},
	"Endorses a Rising Star": {"crowd": 0.10, "draw": 0.02, "needs": "target", "blurb": "Raises the hand of one of your wrestlers in front of the crowd: they gain momentum and popularity."},
	"Presents a Title": {"crowd": 0.15, "draw": 0.03, "needs": "title", "blurb": "Hands over the belt. The title gains prestige (needs a title match on the card)."},
}
const ROLE_NAMES: Array[String] = ["Special Guest", "Endorses a Rising Star", "Presents a Title"]


# --- Reading -------------------------------------------------------------------------------------------------

static func get_guest(show: Show) -> Wrestler:
	if show.legend_guest.is_empty():
		return null
	return GameState.find_wrestler_anywhere(String(show.legend_guest.get("name", "")))


## How big a name a legend still is: their popularity, and a Hall of Famer more so (0.5-1.75).
static func get_star_factor(w: Wrestler) -> float:
	return clampf(w.popularity / 65.0, 0.5, 1.4) * (HALL_FACTOR if HallOfFame.is_member(w) else 1.0)


static func get_fee(w: Wrestler) -> int:
	var unit: float = Production.get_unit()
	var fee: float = unit * (0.08 + w.popularity / 100.0 * 0.3) * (1.2 if HallOfFame.is_member(w) else 1.0)
	return maxi(int(round(fee / 10.0)) * 10, 10)


## Everyone who could be asked (retired, not too old), biggest name first.
static func get_legends() -> Array[Wrestler]:
	var found: Array[Wrestler] = []
	for w in GameState.alumni:
		if w.retired and w.age <= MAX_AGE:
			found.append(w)
	found.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return get_star_factor(a) > get_star_factor(b))
	return found


## "" or why this legend can't be booked for this show in this role.
static func check_can_book(show: Show, w: Wrestler, role: String, target: String = "") -> String:
	if show.is_completed or show.is_cancelled:
		return "That show is over."
	if not show.legend_guest.is_empty():
		return "There is already a special guest on this show."
	if not ROLES.has(role):
		return "Pick what they will do."
	if not GameState.alumni.has(w) or not w.retired:
		return "%s isn't available." % w.wrestler_name
	if w.age > MAX_AGE:
		return "%s is too frail to travel." % w.wrestler_name
	if w.opinion_of_you < MIN_OPINION:
		return "%s has no interest in working with you." % w.wrestler_name
	var days_since: int = GameState.get_total_days_elapsed() - w.last_legend_day
	if days_since < GAP_DAYS:
		return "%s appeared for you %s ago and isn't ready to come back yet." % [w.wrestler_name, UITheme.plural(days_since, "day")]
	if GameState.finances.balance < get_fee(w):
		return "You can't afford their %s fee." % UITheme.money(get_fee(w))
	match String(ROLES[role]["needs"]):
		"target":
			if target == "" or not Market.get_card_names(show).has(target):
				return "Pick a wrestler on the card to endorse."
		"title":
			if _title_match_of(show) == null:
				return "There is no title match on the card to present."
	return ""


static func book(show: Show, w: Wrestler, role: String, target: String = "") -> String:
	var problem: String = check_can_book(show, w, role, target)
	if problem != "":
		return problem
	show.legend_guest = {"name": w.wrestler_name, "role": role, "target": target if String(ROLES[role]["needs"]) == "target" else ""}
	return ""


static func remove(show: Show) -> void:
	show.legend_guest = {}


static func _title_match_of(show: Show) -> Title:
	for match_data in show.matches:
		if bool(match_data["is_title_match"]) and String(match_data["result"]) == "":
			for title in GameState.titles:
				if title.title_name == match_data["title_name"]:
					return title
	return null


# --- On the night ---------------------------------------------------------------------------------------------

## Stars added to every match's crowd reaction by the guest (0 with none).
static func get_crowd_bonus(show: Show) -> float:
	var w: Wrestler = get_guest(show)
	if w == null:
		return 0.0
	return minf(float(ROLES[show.legend_guest["role"]]["crowd"]) * get_star_factor(w), MAX_CROWD_BONUS)


## Extra draw (0-1 scale, like a hot storyline) from the guest, for the forecast and the gate.
static func get_draw_bonus(show: Show) -> float:
	var w: Wrestler = get_guest(show)
	if w == null:
		return 0.0
	return float(ROLES[show.legend_guest["role"]]["draw"]) * get_star_factor(w)


## The show has been run: the fee is paid and the role's effect applied. Returns a sentence for the show's report ("" with no guest).
static func on_show_run(show: Show) -> String:
	var w: Wrestler = get_guest(show)
	if w == null:
		return ""
	var role: String = String(show.legend_guest["role"])
	var fee: int = get_fee(w)
	Finances.record_expense("Appearances", fee, "%s - special guest at %s" % [w.wrestler_name, show.show_name])
	w.last_legend_day = GameState.get_total_days_elapsed()
	var note: String = "%s appeared as a special guest (%s) and the crowd made some noise." % [w.wrestler_name, UITheme.money(fee)]
	match role:
		"Endorses a Rising Star":
			var target: Wrestler = GameState.get_wrestler_by_name(String(show.legend_guest["target"]))
			if target != null:
				target.momentum = clampi(target.momentum + 8, -50, 50)
				target.popularity = clampi(target.popularity + 3, 0, 100)
				target.morale = clampi(target.morale + 4, 0, 100)
				note = "%s raised the hand of %s at %s. %s picked up momentum and popularity." % [w.wrestler_name, target.wrestler_name, show.show_name, target.wrestler_name]
		"Presents a Title":
			for match_data in show.matches:
				if bool(match_data["is_title_match"]):
					for title in GameState.titles:
						if title.title_name == match_data["title_name"]:
							title.prestige = clampi(title.prestige + 2, 0, 100)
							note = "%s presented the %s at %s and the belt's prestige rose." % [w.wrestler_name, title.title_name, show.show_name]
							break
					break
	w.opinion_of_you = clampi(w.opinion_of_you + 3, 0, 100)
	Internet.fan_reaction({
		"Old-timer": {"text": "%s at %s! That's what I'm talking about. History in the building." % [w.wrestler_name, show.show_name], "tone": 1},
		"Mark": {"text": "I SAW %s LIVE! %s pulled out all the stops." % [w.wrestler_name.to_upper(), GameState.promotion.promotion_name], "tone": 1},
	}, show.show_name, 1, 2)
	return note
