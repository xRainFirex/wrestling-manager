extends Resource
class_name Show

## A scheduled show - covers TV Shows, House Shows, PPVs, Main Events, etc.
## via show_type (free text, same pattern as Title.title_type) rather than
## separate systems per show type.

@export var show_name: String = ""
@export var show_type: String = "TV Show"   # TV Show, House Show, PPV, Main Event, etc.
@export var brand: String = "Unassigned"
@export var scheduled_total_days: int = 0
@export var is_completed: bool = false
@export var is_cancelled: bool = false
@export var is_recurring: bool = false
@export var recurring_day_of_week: String = ""   # e.g. "Monday" - display only

## The weekly series this episode belongs to ("" for a one-off show), and the TV
## deal it fulfils ("" if it isn't a TV Show). See ShowSeries and FinanceState.tv_deals.
@export var series_name: String = ""
@export var tv_deal_id: String = ""

## Where and how big: a venue size (a key of Market.VENUES, "" = the usual Arena) and the region it is
## in (a key of Market.REGIONS, "" = the promotion's home region). A FLAGSHIP is your big event of the
## year (a PPV or Main Event): it sells more but is expected to deliver - see Market.
@export var venue: String = ""
@export var region: String = ""
@export var is_flagship: bool = false
## Phase 60: a NAMED venue in the show's region (a "name" of Market.get_named_venues - its own seats, hire cost, prestige and style
## affinity), "" = a generic venue of `venue` size; and the TICKET TIER (a key of Finances.TICKET_TIERS, "" = Standard).
@export var venue_name: String = ""
@export var ticket_tier: String = ""

## How the show turned out, filled in when it is run: the average star rating of what aired, and (for a TV Show) the
## TV rating it earned that night (0 = none). See simulation/ratings.gd.
@export var stars: float = 0.0
@export var rating: float = 0.0

## How the running time turned out, filled in when the show is run (see
## Shows.apply_timing): {"booked": int, "min": int, "max": int, "status": String,
## "note": String}. Empty until then.
@export var runtime_report: Dictionary = {}

## Each match is a Dictionary made by MatchTypes.make() - see MatchTypes for its
## keys: {"type", "stipulation", "sides", "winner_side", "is_title_match",
## "title_name", "minutes", "result"}. "result" stays "" until the show is run.
@export var matches: Array[Dictionary] = []

## Storyline segments (promos, interviews, confrontations, ambushes) booked on
## the show: {"storyline": String, "kind": String, "wrestlers": Array of names,
## "minutes": int, "result": String}. "result" stays "" until the show is run.
## A POST-MATCH ANGLE (see Angles) is a segment with two more keys: "after_match" (the index in `matches` of the bout it follows;
## it runs straight after that match) and "helper" (who runs in / steps up: "" for a beatdown).
@export var segments: Array[Dictionary] = []

## Which persona a wrestler works as on THIS show, when it isn't the one they are using by default: {real name: index into their `personas`}.
## The persona is switched in when the show is run and back afterwards (see Personas.apply_for_show).
@export var personas: Dictionary = {}

## The RUNNING ORDER: matches (Show.matches) and segments (Show.segments) each carry an "order" number (lower runs first; see CardFlow), and a match can carry "dark": true - a
## pre-show / dark match that runs before the broadcast and is left out of the running time and the show's rating. `slots` are the empty places a card template (or a copy of
## last week's layout) leaves for you to fill: {"kind": "match" or a segment kind, "label": "Opener Match", "order": int, "dark": bool}. `notes` is the booker's own note on the show,
## kept in the archive once it has been run.
@export var slots: Array[Dictionary] = []
@export var notes: String = ""

## An unfinished match, still open in the builder when it was last closed without being added (see MatchBuilderPopup): the same shape as an entry of
## `matches`, minus a "result". {} = no draft. Cleared once it is actually added to the card, or the show runs.
@export var match_draft: Dictionary = {}

## A retired legend booked as a special guest (see Legends): {"name": String, "role": String, "target": String}, or {} for none.
@export var legend_guest: Dictionary = {}

## The show report, filled in when the show is run (see ShowReport): pacing notes, the crowd's reaction across the night,
## standout performers, the MVP and a short narrative. Empty until then.
@export var report: Dictionary = {}

## What the show earned and cost, filled in when it is run (see
## Finances.record_show for the keys). Empty until then.
@export var finance_report: Dictionary = {}

## (Phase 76) PRE-TAPING: a TV episode recorded ahead of its broadcast date (Shows.tape_episode). It is run (is_completed) on `taped_day`,
## but earns its TV fee and TV rating only when `scheduled_total_days` - the broadcast date - comes round (Shows._air_taped_episodes clears
## `broadcast_pending` then). `spoilers_leaked`: the results got out online before it aired, costing SPOILER_RATING_HIT of the rating.
@export var is_taped: bool = false
@export var taped_day: int = -1
@export var broadcast_pending: bool = false
@export var spoilers_leaked: bool = false

## (Phase 78) Who calls this episode: {"lead" (an Announcer), "colour_1", "colour_2"} - names, "" = the series' default seat (see
## Broadcast.get_booth).
@export var broadcast_booth: Dictionary = {"lead": "", "colour_1": "", "colour_2": ""}


func get_scheduled_display() -> String:
	return GameState.get_date_from_total_days(scheduled_total_days)


func get_status() -> String:
	if is_cancelled:
		return "Cancelled"
	if broadcast_pending:
		return "Taped"
	return "Completed" if is_completed else "Upcoming"
