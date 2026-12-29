extends Resource
class_name ShowSeries

## A weekly show that goes on until you end it ("Monday Night Warfare", a weekly
## House Show...). The series itself is only a template: the episodes are ordinary
## Show resources in GameState.events, and Shows.ensure_upcoming() keeps the next
## few of them on the calendar so the schedule never runs dry. Rules live in
## simulation/shows.gd; the Events screen's Series tab lists these.

@export var series_name: String = ""
@export var show_type: String = "House Show"
## Which day of the week it airs, as an index into GameState.WEEKDAY_NAMES.
@export var weekday: int = 0
@export var brand: String = "Unassigned"
## The TV deal this series fulfils ("" for a series that isn't on TV). See
## FinanceState.tv_deals.
@export var tv_deal_id: String = ""
## An ended series stops making episodes (it stays in the list as history).
@export var active: bool = true
## Where its episodes are held (see Show.venue / Show.region; "" = the usual Arena at home).
@export var venue: String = ""
@export var region: String = ""
## The number of the next episode to be created ("Ep 7").
@export var next_episode: int = 1
## (Phase 78) The default broadcast booth for every episode (an episode's own seats override it - see Broadcast.get_booth).
@export var broadcast_booth: Dictionary = {"lead": "", "colour_1": "", "colour_2": ""}
## (Phase 90) How long every episode runs, in minutes (0 = the show type's usual range - Shows.RUNTIME). A TV series' length is its deal's
## (negotiated with the network); a House or Web Show's is yours to set (a web series on a streaming platform can run as long as you like).
## See Shows.get_show_runtime for the window an episode must fill.
@export var runtime_minutes: int = 0
## (Phase 90) The show's own booker: a Head Booker or Writer on your staff ("" = none - the promotion's Head Booker advises as usual).
## Their eye shapes the Head Booker's advice for this show's episodes (Staff.get_show_booker).
@export var booker: String = ""


func get_weekday_name() -> String:
	return GameState.WEEKDAY_NAMES[weekday]
