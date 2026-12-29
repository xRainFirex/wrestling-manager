extends Resource
class_name SaveGame

## Everything that gets written to a save file. Just a plain data holder:
## GameState.create_save() fills one in, GameState.load_from_save() applies
## one. Godot's ResourceSaver writes it out as a .tres text file, including
## every nested Wrestler/Title/Show/etc. (they're all Resources whose fields
## are @export, which is what makes them saveable).
##
## When adding new game data that must survive a save/load:
## 1. give it an @export field here,
## 2. copy it in GameState.create_save() and out in GameState.load_from_save(),
## 3. bump CURRENT_VERSION.
##
## Old saves are NOT migrated: SaveManager treats a save whose version differs
## from CURRENT_VERSION as unreadable, so there is no compatibility code to keep
## in step. (If that ever needs to change, add migration in load_from_save.)
const CURRENT_VERSION: int = 38

@export var save_version: int = CURRENT_VERSION
@export var saved_at: String = ""          # real-world time of saving, "2026-09-20T14:32:10"

@export var player_profile: PlayerProfile = null
@export var promotion: Promotion = null

@export var current_year: int = 2026
@export var current_month: int = 1
@export var current_day: int = 1

@export var boardroom: BoardroomState = null
@export var finances: FinanceState = null
@export var staff_state: StaffState = null
@export var free_agents: Array[Wrestler] = []
@export var other_wrestlers: Array[Wrestler] = []
## (Phase 99) The world talent market (TalentMarket): lightweight records of free agents in every territory, the shortlist and the camp
## log. A defaulted export: an older save starts with {} and the market is built on first use (TalentMarket.ensure).
@export var talent_market: Dictionary = {}
@export var alumni: Array[Wrestler] = []
@export var awards_history: Array[Dictionary] = []
## The interactive year-end awards ceremony, if one is open. See GameState.awards_state.
@export var awards_state: Dictionary = {}
@export var gimmick_trends: Dictionary = {}
@export var storylines: Array[Storyline] = []
@export var factions: Array[Faction] = []
@export var inbox: Array[Dictionary] = []
@export var inbox_state: Dictionary = {}
@export var trainees: Array[Wrestler] = []
@export var prospects: Array[Wrestler] = []
@export var roster: Array[Wrestler] = []
@export var titles: Array[Title] = []
@export var events: Array[Show] = []
@export var show_series: Array[ShowSeries] = []
## How well known the promotion is in each region, 0-100 (region name -> reputation). See simulation/market.gd.
@export var region_reputation: Dictionary = {}
## The brands of a split roster (empty = no split), and their bookkeeping ({"last_draft_day", "log"}).
@export var brands: Array[Brand] = []
@export var brand_state: Dictionary = {}
## The rival promotions, the weekly ratings history (newest last) and a little bookkeeping ({"launch_day"}).
@export var rivals: Array[Rival] = []
@export var ratings_history: Array[Dictionary] = []
@export var rival_state: Dictionary = {}
## The Internet: dirt sheet stories and fan posts (newest last), a little bookkeeping ({"next_id", "next_incident"}), and the
## wrestlers' online incidents you have to deal with. See simulation/internet.gd and social.gd.
@export var internet: Array[Dictionary] = []
@export var internet_state: Dictionary = {}
@export var incidents: Array[Dictionary] = []
## Backstage discipline (no-shows, stiff work, brawls) and its bookkeeping ({"next_id"}); who is the Locker Room Leader ("" = nobody). See simulation/discipline.gd and locker_room.gd.
@export var discipline_incidents: Array[Dictionary] = []
@export var discipline_state: Dictionary = {}
@export var locker_room_leader: String = ""
## The Hall of Fame (the inductees, newest last) and its bookkeeping ({"season_year", "pending", "nominated"}); media appearances and offers
## (newest last) and theirs ({"next_id"}). See simulation/hall_of_fame.gd and media.gd.
@export var hall_of_fame: Array[Dictionary] = []
@export var hall_state: Dictionary = {}
@export var media: Array[Dictionary] = []
@export var media_state: Dictionary = {}
## Tournaments and round-robin leagues, running and finished (phase 55, v37), and the one whose page was open. See simulation/tournaments.gd.
@export var tournaments: Array[Tournament] = []
@export var selected_tournament: Tournament = null


## The in-game date, e.g. "14 March 2026" - shown in the slot picker.
func get_game_date_text() -> String:
	return "%d %s %d" % [current_day, GameState.MONTH_NAMES[current_month - 1], current_year]


## When the save was made in real life, e.g. "2026-09-20 14:32".
func get_saved_at_text() -> String:
	return saved_at.replace("T", " ").substr(0, 16)


## "Global Wrestling Alliance  -  booked by Alex Booker" for the slot picker.
func get_headline() -> String:
	var promotion_name: String = promotion.promotion_name if promotion != null else "Wrestling Manager"
	var booker: String = player_profile.get_full_name() if player_profile != null else "Booker"
	return "%s  -  %s" % [promotion_name, booker]


## One-line summary for the slot picker.
func get_summary() -> String:
	var upcoming: int = 0
	for scheduled_show in events:
		if not scheduled_show.is_completed and not scheduled_show.is_cancelled:
			upcoming += 1
	return "%s  -  %s  -  %s upcoming" % [
		get_game_date_text(), UITheme.plural(roster.size(), "wrestler"), UITheme.plural(upcoming, "show")
	]
