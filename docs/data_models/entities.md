# Data Models: Entities: Wrestler, moves, titles, Show, series, resistance, rivals, brands

## `Wrestler` (`wrestler.gd`)

The big one. Grouped via `@export_group`:

(The groups below are the `@export_group`s in `wrestler.gd`, in file order; the phase sections further
down describe the newer fields in full.)

- **Identity**: `wrestler_name` (their real name - the lookup key), `nickname`, `bio`, `portrait_png` (phase 29, a mod's portrait)
- **In-Ring Styles** (0-100 each): `brawling`, `technical`, `submission`,
  `high_flying`, `hardcore`, `powerhouse`. `get_overall_rating()` (= CA,
  Current Ability) averages all six.
- **Physical Attributes** (0-100): `strength`, `stamina`, `fitness`,
  `balance`, `aerial_ability`, `speed`, `agility`, `resilience`
- **Mental Attributes** (0-100): `teamwork`, `work_rate`, `vision`,
  `selling`, `flair`, `leadership`, `determination`, `decisions`,
  `concentration`, `composure`, `bravery`, `anticipation`, `aggression`
- **Character Stats** (0-100): `charisma`, `mic_skills`, `star_power`
- **Hidden**: `injury_proneness` (0-100, 50 = average) — never displayed.
  Multiplies injury chance (0.5x–1.5x). Generated randomly 20–80, +10 for
  wrestlers 35+.
- **Status**: `popularity`, `morale`, `momentum`, `condition` (all
  numeric; condition 100 = fully fit, lower = higher injury risk — matches
  wear it down, daily rest restores it; change it only via
  `change_condition(amount)`, which clamps to 0-100), `last_match_day`, `is_resting` (see **Medical**), `is_injured`, `injury_weeks_remaining`, `disposition`
  (`"Face"`/`"Heel"`/`"Tweener"`), `gimmick` (a name from `Gimmicks.CATALOGUE`; see **Relationships and gimmicks**),
  `brand` (phase 4), turns (`repackaged_until_day`, `confusion_until_day`, `confusion_strength`, `last_turn_day` -
  see `Alignment`), `rival_offers` (phase 5 bids), `creative_control` / `walkout_from_day` / `walkout_until_day`
  (phase 6), `warnings` / `last_warning_day` (online incidents) and `suspended_until_day` (phase 25)
- **Training** / **Scouting**: `training_focus`, `training_intensity`, `gains_this_month`, `gains_last_month`,
  `academy_months`, `last_treatment_day`; `scouting_error`, `ability_error` (see **Free Agency**)
- **Physical Profile**: `age` (goes up every birthday - see **People over time**), `height_inches`, `weight_lbs`, `gender`
  (`"Male"` or `"Female"` since phase 14 - see **The women's division**; `is_female()`),
  `nationality`, and (phase 40) `hair_style` / `shaved_until_day` / `is_naturally_bald` - see **Tryout prestige,
  negotiation cooldowns and hair**; (phase 48) the title-shot briefcase `briefcase_title` / `briefcase_won_day` /
  `briefcase_deadline_day` and `has_briefcase()` - see **Briefcase Title Shot & Cash-In Mechanics**.
  Helpers: `get_height_display()` (→ `5'10"`), `has_hair_to_lose()`,
  `get_weight_class()` (Cruiserweight/Heavyweight/Super Heavyweight by
  weight thresholds)
- **Potential**: `potential_rating` (0-100 float) — the ceiling for in-ring style
  development (Training / the academy stop raising style stats at it). `WrestlerGenerator` gives younger wrestlers more
  headroom above their current CA than older ones.
- **Career History**: `career_matches/wins/losses/draws/dqs` (draws come from Time-Limit Draws,
  phase 24; `career_dqs` counts disqualification finishes - `MatchEngine`),
  `title_reigns: Array[TitleReign]`, `accolades` (phase 28 awards)
- **Moves** (last group in the file): `finisher: WrestlingMove`, `signature_moves: Array[WrestlingMove]`
- **Contract**: `salary_per_show`, `contract_weeks_remaining` (a deal is for 1-5 **years**, stored
  in weeks; **expiry is enforced** - see **People over time**), `contract_type` (`"Written"` / `"Verbal"` /
  `"Exclusive"`, phase 8), `merch_cut` (0-15%), `signed_total_days` and `tenure_banked_days` (Time with Company)
- **Life** (`@export_group("Life")`): `birth_month` (their age goes up when it starts), `retired`,
  `retired_on`, `retirement_reason` (`"Age"`, `"Injury"`, `"Left the business"`; a wrestler hired from the
  roster onto the staff - phase 51 - is filed as `"Age"`), `retire_on_day`
  (-1 = no plans), `employer` (a rival, for `other_wrestlers`), `ever_yours`, `serious_injuries`,
  `opinion_of_you` (0-100, 50 neutral - never shown raw, see `Contracts.get_opinion_word`), `company_opinion` (phase 8),
  `no_deal_until_day`, `next_request_day`, `family` (`[{"relation", "name"}]`) and `promises`
  (`Array[Dictionary]`, see `Promises`).
- **Character** (`@export_group("Character")`): `relationships` (bonds by name - see **Relationships and
  gimmicks**), `gimmick_liking` (their own view of the gimmick, 0-100), `gimmick_over` (the fans' view), `gimmick_since_day`,
  `last_gimmick_change_day` and `personality` (phase 22).
- **Mentorship** (phase 13 / 22): `mentor_name`, `mentor_since_day`, and `injury_dates` (the physio's recurring-injury watch).
- **Legend** (phase 15): `retired_total_days`, `hall_of_fame_year`, `hall_snubs`, `last_legend_day`.
- **Personas** (phases 12 / 21): `ring_name`, `masked`, `personas`, `active_persona`, `last_name_change_day`.
- **Affiliations**: `tag_team_name` (a Tag Team **or** Trio — a wrestler is in at most
  one of those), `stable_name` (at most one Stable) and `manager_name`. The first
  two point at a `Faction` by name and are set/cleared only by `Factions` (see
  **Tag Teams and Stables** below); `manager_name` is a hired Manager or another
  wrestler, chosen in a popup on the profile.
## `WrestlingMove` (`WrestlingMove.gd`)

`move_name: String`, `move_type: String` (one of the fixed
`MOVE_TYPES` const: Impact/Ground/Submission/Corner/Top Rope/Top Rope
Standing). `get_display()` → `"Stone Cold Stunner (Impact)"`, or `"None"`
if unnamed.

## `TitleReign` (`TitleReign.gd`)

A completed (archived) championship reign: `title_name`, `days_held`,
`defences`, `start_date`, `end_date` (both display strings, not day
counts) and `won_rating` (the star rating of the match that won it, phase 28). `get_display()` → `"WWE Heavyweight (33 days - 1 defence - Aug
2011 - Sept 2011)"`. Used both on `Wrestler.title_reigns` (a wrestler's
own history) and `Title.history` (a belt's own history). Both are filled by
`Title.archive_current_reign()`, which stores the *same* `TitleReign` object
in the title's history and in every holder's `title_reigns`.

## `Title` (`title.gd`)

- `title_name`, `title_type` (free text — Singles/Tag Team/Trios/Stable/
  Lightweight/Hardcore/24-7/etc., not an enum; `TEAM_TYPES` = Tag Team / Trios / Stable), `division` (`"Men's"` / `"Women's"` / `"Open"`, phase 14), `brand`
  (`"Unassigned"`, or a brand name once the roster is split - see **Turns, standalone segments and brands**)
- `is_active` (false = retired), `is_vacant`
- `holder_names: Array[String]` (1 entry for Singles, 2+ for Tag/Trios/
  Stable), `reign_start_total_days`, `reign_start_display`, `reign_start_rating` (phase 28), `defences`
- `prestige`, `fan_opinion` (both 0-100) — distinct from `GameState`'s
  fan/tv/venue reputation; this is specifically about *this belt*
- `history: Array[TitleReign]`
- Key methods:
  - `get_holder_display()`, `get_status()` (Active/Vacant/Retired),
    `get_days_held()`
  - `get_staff_opinion()` — a **heuristic string** (it does not use the
    Staff system). Based on `fan_opinion` and
    `defences` thresholds.
  - `record_defence()` — increments `defences`, called when a title
    match's winner is already the champion
  - `archive_current_reign()` — builds a `TitleReign` from the current
    reign and appends it to `history` and to each holder's `title_reigns`.
    No-op if vacant. Shared by `vacate()`, `award_to()` and `retire()`.
  - `retire()` — archives the current reign and sets `is_active = false`.
  - `is_team_title()` — true for `TEAM_TYPES` (`Tag Team`/`Trios`/`Stable`). Team
    titles are now bookable: `MatchTypes.title_fits(title, sides)` decides which
    matches can defend a title (singles titles need every side to be one wrestler,
    Tag Team sides of two, Trios sides of three, Stable sides of three or more).
  - `vacate(reason)` — ends the reign without crowning anyone.
    `reason` is `"unavailable"` (champion long-term injured 4+ weeks, or
    no longer found on the roster — small prestige hit, no penalty to
    the wrestler) or `"arbitrary"` (champion healthy and available but
    bypassed by booking — bigger prestige hit *and* a popularity/momentum
    penalty applied to the outgoing champion). `has_unavailable_holder()`
    determines which reason applies automatically. Both the Vacate button
    on the title detail page (behind a confirmation popup explaining the
    cost) and the vacate-and-schedule flow on the event card go through this.
- `TitleGenerator` (`title_generator.gd`) seeds the promotion's `starter_titles` (a preset has
  one to four; a custom promotion one) on a fresh `GameState`, falling back to `DEFAULT_SPECS` (World
  Heavyweight, Tag Team, Cruiserweight) when there are none, assigning holders biased toward
  higher-popularity roster members (a team title to a real group - see **Tag Teams and Stables**; a
  mod's `titles.json` replaces the lot - `Importer.build_titles`).

## `Show` (`show.gd`)

Deliberately **unified** — TV Shows, House Shows, PPVs, and Main Events
are all just a `Show` with a different `show_type` (free text, matching
the `Title.title_type` pattern), not separate systems. This was an
explicit design decision made mid-project after discussing whether to
split them — don't re-split without revisiting that discussion in the
chat history.

- `show_name`, `show_type`, `brand` (`"Unassigned"` = open to everyone, or a brand once the roster is
  split - see **Turns, standalone segments and brands**), `scheduled_total_days`
- Once run: `stars` and `rating` (the TV rating, TV Shows only), `report` (the Show Report) and
  `finance_report`. Booking extras: `personas` (who works as whom, phase 12), `slots` / `notes` (phase 20 template
  slots and Booker's Notes), `match_draft` (phase 24) and `legend_guest` (phase 15).
- `is_completed`, `is_cancelled` (mutually exclusive in practice — a show
  is either run or cancelled, not both), `is_recurring`,
  `recurring_day_of_week` (display-only string)
- `series_name` / `tv_deal_id` — the weekly `ShowSeries` this episode belongs to and the
  TV deal it airs under (both `""` for a one-off); `runtime_report` — how the running
  time turned out (`{booked, min, max, status, note}`), filled in when the show is run.
  Show types now: TV Show, House Show, **Web Show**, PPV, Main Event. See **Series and
  running time** below.
- `venue` (a key of `Market.VENUES`; `""` = Arena), `region` (a key of `Market.REGIONS`; `""` = the
  promotion's home region), `is_flagship` — see **Market** below. `ShowSeries` has `venue` / `region` too and its
  episodes copy them.
- `matches: Array[Dictionary]` — **not** a typed Resource, deliberately
  kept as plain dictionaries for simplicity. Made by `MatchTypes.make()`; each entry:
  ```
  {
    "type": String,            # a key of MatchTypes.FORMATS, e.g. "Tag Team"
    "stipulation": String,     # a key of MatchTypes.STIPULATIONS, e.g. "Steel Cage"
    "sides": Array,            # one Array of wrestler names per side, e.g. [["A","B"],["C","D"]]
    "winner_side": int,        # index into sides - chosen by the player
    "is_title_match": bool, "title_name": String,
    "minutes": int,            # running time on air (default from the format; see Shows)
    "directive": String,     # a key of MatchTypes.DIRECTIVES: Standard, Work Safe, Steal the Show, Squash, Cool-Down
    "finish": String,        # a key of MatchTypes.FINISHES: Clean Pinfall, Submission, Count-Out, Disqualification, Interference / Screwjob, Time-Limit Draw (phase 24)
    "interferer": String,    # for an interference finish: the roster wrestler who gets involved ("" = an unnamed outsider)
    "protect_finish": bool,  # a tightly scripted finish: no audible can overturn the winner (see Audibles)
    "result": String        # (once run, matches also gain "rating", "crowd", "quality" and, if it went off script, "audible";
                            #  since phase 44 also "injuries": [{"name", "weeks"}] when someone was hurt,
                            #  and "title_change": true when a title changed hands)
    # (phase 48, optional) "briefcase_target" on a Briefcase Ladder match, "briefcase_settled" once it has been paid out,
    # and "cash_in" / "cash_in_briefcase" on a briefcase cash-in - see Briefcase Title Shot & Cash-In Mechanics
    # (phase 49, optional) "outburst": {"name", "planned_winner_side", "planned_finish"} when an unscripted DQ rewrote the finish
    # (phase 54, optional) "lumberjacks": Array of names on a Lumberjack match; once run, "eliminations": [{"name", "eliminated_by",
    # "order", "minute", "seconds"}], "entrances": [{"name", "number", "seconds"}] and "entry_interval": int (seconds) - see phase 54
    # (phase 55, optional) "tournament_id": String and "tournament_match_index": int on a tournament bout - see Tournaments & Round-Robin Leagues
    # (phase 57, optional) "entry_spots": {name: number}, "target_eliminations": {name: count}, "iron_man": String on a crowd / timed-entry
    # match; once run, each elimination also carries "by" (= "eliminated_by") and the match "milestones" - see the phase 57 section
  }
  ```
  `"result"` stays `""` until the show is run; once run it holds the
  formatted match summary string. Matches are removable (via a "Remove"
  link) only while `"result" == ""`. See **Match types** below. Later phases add more optional keys
  (`"order"` / `"dark"` for the running order, `"hype"`, `"fall_by"`, `"hair_settled"` ...) - see the phase sections.
- `segments: Array[Dictionary]` — storyline segments booked on the show (see
  **Storylines**): `{"storyline": String, "kind": String, "wrestlers": Array of
  names, "minutes": int, "result": String}` (`"storyline": ""` = a **standalone** segment, see **Turns, standalone
  segments and brands**); `"result"` is `""` until the show is run and removable
  only until then. Run before the matches.
- `get_scheduled_display()`, `get_status()` (Cancelled > Completed >
  Upcoming, in that priority)

**Running a show** (`event_detail_screen.gd`'s `_run_show()`) first runs the
storyline segments, then every not-yet-run match: `_prepare_match()` checks
everyone is still available, `MatchEngine.book(match)` rates it,
`Storylines.record_match_sides()` and `Factions.record_match()` feed storylines and
groups, and — for a title match — the `Title` is looked up by name and either
`record_defence()` (every champion is on the winning side, **or the finish is a disqualification / count-out**, which never takes a title) or `award_to(winning
side's names)` is called. The whole card's staging costs (`extra_cost`) and the draw
bonus from hot storylines / full groups go into `Finances.record_show`.
**Adding** a match uses the `MatchBuilderPopup` (validated by `MatchTypes.validate`);
a title match where NO champion is in the match is intercepted and the UI offers a
vacate-and-schedule flow instead (see `Title.vacate()` above).

**Injuries and the card:** injured wrestlers can't be added to a card. If someone
becomes injured (or is released) after being booked, `_run_show()` calls the match
off — `"Match cancelled - <name> is injured."` — and applies no title or career
changes; the exception is a crowd match (Battle Royal, Royal Rumble, Gauntlet), which
carries on without the unavailable entrants (unless the booked winner is one of them,
or fewer than half the crowd remain). Injuries heal one week at a time (see
ARCHITECTURE.md's Calendar section).
**Cancelling** a show (`_confirm_cancel_show()`) calls
`GameState.apply_show_cancellation_penalty(show.show_type)` and sets
`is_cancelled = true` — it does not remove the show from `GameState.events`,
it just changes status.

## Series and running time (`ShowSeries` + `Shows`)

**Phase 90 (save v38 unchanged - new `@export`s with defaults and new optional deal keys):**
- `ShowSeries.runtime_minutes` (int, 0 = the type's usual `RUNTIME`) - the length every episode runs; `ShowSeries.booker` (String, a
  Head Booker's or Writer's `staff_name`, "" = none).
- TV deal / offer keys: `"runtime"` (minutes; absent on a pre-phase-90 deal = the old usual range, paid as the standard length),
  `"renegotiate_after"` (total day the network will talk again), `"renegotiation_rounds"` (answers in the current talks).
- `Shows.get_show_runtime(show)` replaces `get_runtime(show.show_type)` in `get_timing`: a series with a length fills
  `get_window(type, minutes)` = `RUNTIME_WINDOW` (TV 0.85-1.0, House 0.85-1.15, Web 0.7-1.3) x the length. `SERIES_LENGTH_RANGE`
  (House 30-240, Web 15-300, `LENGTH_STEP` 15). Editing: `rename_series`, `get_moved_dates` / `check_series_night` /
  `move_series_night`, `check_series_runtime` / `set_series_runtime(series, minutes, from_network)`, `set_series_brand`,
  `set_series_booker`, `set_series_seat`, `describe_series_length` - each returns "" or why not. `start_series_for_deals` copies the
  deal's runtime onto the new series.
- `Finances`: `TV_LENGTHS`, `TV_LENGTH_RANGE` (per tier: min / max / standard), `TV_LENGTH_FEE_EXP` 0.8, `RENEGOTIATE_COOLDOWN_DAYS` 30,
  `RENEGOTIATE_NIGHT_HIT` 3; `get_tv_length_range`, `get_tv_length_options`, `get_deal_runtime`, `get_length_fee_factor` (used by
  `get_fair_fee` and the monthly renewal), `check_tv_terms` refuses a length the tier doesn't get; `get_deal_terms`,
  `check_renegotiation`, `get_renegotiation_fair_fee`, `get_renegotiation_chance`, `renegotiate_tv_deal`.
- `Staff.SHOW_BOOKER_ROLES`, `can_book_show`, `get_show_booker(show)` (series booker, else the Head Booker), `get_show_booker_label`;
  `evaluate_match_setup` and `get_card_advice` use the show's booker.

**`ShowSeries`** (`data/show_series.gd`, `Resource`, saved in `GameState.show_series`) is a
weekly show: `series_name`, `show_type`, `weekday` (index into `GameState.WEEKDAY_NAMES`),
`brand`, `tv_deal_id`, `active`, `next_episode` (the number of the next "Ep N"). It is only a
template — the episodes are ordinary `Show`s in `GameState.events`, linked by `series_name`.
**`Shows`** (`simulation/shows.gd`, static) holds the rules:

- **`ensure_upcoming()`** keeps `EPISODES_AHEAD` (4) not-yet-run, not-cancelled episodes of every active
  series on the calendar, seven days apart; called every day (and when a series is made).
  Cancelled or lapsed nights are not re-used, so the calendar always runs on.
- **`daily_update()`** (from `GameState.advance_day()`): an episode of a weekly show whose day has passed
  without being run is **cancelled** through the normal cancellation penalties (and an inbox message);
  then `Finances.check_tv_deliveries()`; then `ensure_upcoming()`. One-off shows are not auto-cancelled.
- **`create_series(name, type, weekday, brand, tv_deal_id)`**, `end_series(series)` (coming episodes come off
  the calendar, no penalty of its own), `start_series_for_deals()` (every TV deal gets its weekly show —
  used at new game and when a deal is signed), `on_deal_ended(deal_id)`, `get_series_for_deal`,
  `get_upcoming`, `get_active_series`, `find_series`.
- **Scheduling rules** (`check_one_time(type, day)`, `check_series(type, weekday, deal_id)`, both return `""`
  or the reason): a TV Show only comes from a TV deal that has no weekly show yet (it airs on the deal's
  night); only `WEEKLY_TYPES` (House Show, Web Show) can repeat without a deal; a one-off can't be in the
  past, on a night a weekly show owns, or on a day another show is booked; two active series can't share a
  weekday. Only the Events screen enforces these — code that builds a `Show` directly is unrestricted.
- **Running time.** `RUNTIME` gives each show type the minutes it should fill (Web 30–60, House 60–90, TV
  120–180, PPV 180–240, Main Event 90–150). Each match/segment has `"minutes"`; without it
  `get_match_minutes` / `get_segment_minutes` fall back to `MATCH_MINUTES` (by format, +3 for a title match) /
  `SEGMENT_MINUTES` (by kind). `get_timing(show)` → `{booked, min, max, status}` (cancelled matches and
  segments don't count once run): `good` in range, `light` between 85% and 100% of the minimum, `short`
  under 85% (dead air), `over` past the maximum. **`apply_timing(show)`** (called when a show is run, after
  `Finances.record_show`) hits the Boardroom — dead air: fans, and the network on a TV Show (else the board),
  by 2–10 points; a big overrun (>10%): board, fans (and TV) by 1–6 — and files `Show.runtime_report`.
  **`get_overtime(show)`** is the overrun as a fraction (capped at 0.5) that goes into `extra_production`
  so a long show costs more to stage.

## Creative resistance (`Resistance`)

**`Resistance`** (`simulation/resistance.gd`, static). Fields on `Wrestler`: `creative_control` (bool: a clause in the contract),
`walkout_from_day`, `walkout_until_day` (−1 = none).
- **Objections** (`find_objections(show)`, pure): for every unrun, non-royal match on a show still to be run, each wrestler of yours on a
  losing side with influence ≥ `MIN_INFLUENCE` (60, "Star") may object: **`job`** when the winning side's best `get_standing`
  (0.4×ability + 0.4×popularity + 0.2×star power) is at least `STANDING_GAP` (15) below theirs, or **`title_loss`** when they are the
  champion and the match is for their title (unless the opponent is clearly better: gap ≤ −10). They object when their *patience*
  (`(opinion + morale) / 2`) is below what the situation demands (`45 + 0.8 × gap` for a job, `70 + 0.3 × gap` for a title loss), or
  always when they have `creative_control`. At most `MAX_OBJECTIONS` (3), biggest influence first. An objection is
  `{match, wrestler, kind, opponents, gap, title, clause, influence}`. **Head Booker** (phase 53): when no storyline links the
  sides (`Storylines.find_related_sides` is empty), the patience required is multiplied by `get_upset_multiplier(match_data)` =
  `Staff.get_upset_penalty_multiplier()` (1.0 with none, down to 0.7); a built-up loss, and a creative control clause, are unaffected.
- **Answers** (`respond(show, objection, response, promise_kind)`): `"alter"` makes the objector's side the winner (the displaced winners
  lose 3 morale); `"promise"` writes a promise (`Promises.get_offerable_kinds()`) and costs them 2 morale; `"force"` costs
  morale −12 / opinion −8 / momentum −5 (a breach of creative control: −20 / −15 and a roster-confidence hit), and if morale would fall below
  `WALKOUT_MORALE` (25) — or, with a clause, opinion below 40 — they **walk out**; `"scrap"` removes the match. `preview_force(w)` says what
  forcing would do. Winners are always the booker's choice: nothing here is random except the length of a walkout.
- **Walkouts**: `_walk_out` sets `walkout_from_day` = tomorrow and `walkout_until_day` 14–28 days later (so they still work the show they were
  forced on), hits roster and board confidence, and posts to the inbox. `is_walked_out(w)` is checked by `MatchTypes.validate`,
  `Storylines.run_segment`, the event page's `_prepare_match`, the match builder and segment popup (default lists and labels) and the roster's status
  column. `daily_update()` brings them back (+8 morale, inbox).
- **The clause** (creative control - for the phase 53 wage floor / win bonus / injury protection clauses see **Head Booker wiring, contract clauses and poaching**): `Contracts.evaluate(w, salary, years, promise, creative_control)` takes `CLAUSE_DISCOUNT` (7%) off the price; `Contracts.renew_wrestler`
  and `FreeAgency.sign` take a `creative_control` argument and store it (a renewal without it clears it); releasing or losing someone clears the clause and any
  walkout. `ContractPopup` has a check box for wrestlers only.

## Rivals, ratings and bidding (`Rival`, `Rivals`, `Ratings`, `Bidding`)

**`Rival`** (`data/rival.gd`, `Resource`, in `GameState.rivals`): `rival_name`, `abbreviation`, `color`, `tier`, `home_region`,
`tv_weekday`, `fan_base` (0–100 float), `quality` (0–100 float), `momentum` (−30..30), `cash`, `months_broke`, `tier_streak`,
`folded`, `founded_day`, `last_rating`, `wins_vs_you` / `losses_vs_you`, `log` (`{date, text}`, last 12), `recent_shows` (its latest
simulated show cards - phase 56, see "Living world" below). A rival's wrestlers are
the entries of `GameState.other_wrestlers` whose `employer` equals its name (`Rivals.get_roster`). Also saved:
`GameState.ratings_history` and `GameState.rival_state` (`{"launch_day"}`), and per wrestler `rival_offers`, per show `stars`
and `rating`.
- **`Rivals`** (`simulation/rivals.gd`): `create_rivals()` at a new game — five rivals: one a tier above you (if there is one), two
  your size, two smaller; each with a roster generated to its tier (`TARGET_SIZE`) and the first airing on the night of your first
  TV deal. `weekly_update()`: quality drifts towards the roster's strength (`get_strength`: the best eight wrestlers'
  ability/popularity blend), momentum ×0.9, fan base follows momentum and quality. `monthly_update()`: money changes with the fan
  base and momentum; `_check_tier` moves a rival up (fan base ≥78 for 3 months) or down (≤22); a non-Global rival broke for two
  months and older than 180 days **folds** (`_fold`: its wrestlers join the free-agent pool, inbox message, and a new promotion
  launches 90–180 days later — `_launch_new`); a rival short of talent recruits new faces. `pick_employer()` (used by
  `Lifecycle.sign_elsewhere`) picks a rival, favouring the bigger ones; `Lifecycle.sign_with(w, employer, weeks)`.
- **`Ratings`** (`simulation/ratings.gd`): `record_show(show, stars)` (called by the event page when a show is run) files
  `Show.stars` and, for a TV Show, `Show.rating` = `BASE[tier]` × (0.45 + 0.17×stars) × (0.7 + 0.6×how full) × (0.85 + 0.3×TV confidence).
  `weekly_update()` (Mondays) writes last week into `GameState.ratings_history` (26 weeks: `{day, date, ratings{name: rating},
  nights, shows, battles}`): your average, each rival's `rate_rival` (its quality, fan base and momentum, ±8% luck), and one
  **battle** per show of yours that aired on a night a rival's show did. A battle is judged **against size** (each rating divided by
  its tier's `BASE`): ≥1.12 you win (TV confidence +2, +3 for a 1.4 rout; the rival loses momentum), ≤0.89 you lose (TV confidence −2;
  the rival gains momentum), otherwise nothing. The inbox is told only when the result against that rival changes (or a rout).
  `get_series`, `get_rank`, `get_latest`. A promotion with no TV Show isn't in the ratings.
- **`Bidding`** (`simulation/bidding.gd`): a bid is `{rival, salary (per show), years, expires_day}` in `Wrestler.rival_offers`.
  `monthly_update()`: bids that have expired are settled (a free agent signs with the best bidder — `Lifecycle.sign_with`, the rival
  pays 10× the salary, log + inbox), then each rival with money and room (≤ `MAX_OPEN_BIDS_PER_RIVAL` = 2, roster under target+3)
  may bid on one of the best four free agents above its tier's `VALUE_FLOOR` (`OFFER_DAYS` = 28). `weekly_update()`: a wrestler of
  yours whose deal has ≤`POACH_WINDOW_WEEKS` (16) left, or who is unhappy (morale <35 and opinion <45), may be courted (30% / 20% a
  week, scaled by their value; the bid stands `POACH_DAYS` = 56; inbox message). `get_offers` ignores expired bids and bids from a
  folded rival. **The bid is the price to beat**: `Contracts.get_ask` never opens below the best bid. `Contracts.renew_wrestler` →
  `on_renewed` (bids cleared, morale +4, opinion +3). `Contracts.expire` → `leave_for_rival` (they go to the bidder instead of the pool).
  `FreeAgency.sign` and `add_to_pool` clear bids, and the pool's random monthly turnover skips wrestlers with a bid on them.
  **Poaching from a rival (phase 53)**: see **Head Booker wiring, contract clauses and poaching** below.

## Turns, standalone segments and brands (`Alignment`, `Brands`, `Brand`)

**Standalone segments.** A segment with `"storyline": ""` belongs to no storyline: `Storylines.run_segment` rates it
(promo, interview, confrontation, ambush — never Turn), gives its wrestlers the usual popularity/morale effect and counts
as work, but registers no beat and no heat. It counts towards the show's running time like any segment. A segment tied to a
storyline still needs that storyline to be running.

**`Alignment`** (`simulation/alignment.gd`, static) is the booker's *turn* button (a Betrayal storyline still turns
someone properly, in `Storylines._do_the_turn`). Fields on `Wrestler`: `repackaged_until_day`, `confusion_until_day`,
`confusion_strength`, `last_turn_day` (all saved).
- `get_options(w)`: Face → Heel/Tweener, Heel → Face/Tweener, Tweener → Face/Heel. `check_can_turn(w)`: on the roster,
  not repackaging, and not within `COOLDOWN_DAYS` (90) of the last turn.
- **`turn(w, new_alignment, repackage)`** — *on the spot*: alignment changes now; confusion strength `INSTANT_CONFUSION` (14)
  for `CONFUSION_DAYS` (42), fading linearly (`get_confusion`, subtracted from the wrestler's draw in
  `MatchEngine._get_draw`); popularity −4, momentum −8, gimmick fans −10; every running non-Betrayal storyline they are in
  loses 12 heat; tag teams/stables they are in lose 6 chemistry. *Repackage*: off TV 2–4 weeks (`REPACKAGE_WEEKS_*`,
  `repackaged_until_day`, they can't be booked: `MatchTypes.validate`, `Storylines.run_segment` and the event page's
  `_prepare_match` all refuse them); only a small confusion (4, plus 14 days of afterglow), popularity −1, momentum reset,
  gimmick fans −3, storyline heat −8, and **no cooldown on changing their gimmick** (`last_gimmick_change_day = -999`).
  `daily_update()` brings a repackaged wrestler back with an inbox message.
- `get_preview(w, new_alignment)` → gimmick fit before/after (a gimmick that only suits one side stops fitting), the
  storylines that would cool, the shows they are booked on, and their groups — shown in `TurnPopup` before committing.

**`Brand`** (`data/brand.gd`, `Resource`: `brand_name`, `color`) and **`Brands`** (`simulation/brands.gd`, static). Saved:
`GameState.brands: Array[Brand]` (empty = no split), `GameState.brand_state` (`{"last_draft_day", "log"}`),
`Wrestler.brand`. `Show.brand`, `ShowSeries.brand` and `Title.brand` already existed; `Brands.OPEN = "Unassigned"` means open
to everyone (shown as "All brands").
- **`split(names, method)`** (2–3 unique names, at least 4 wrestlers per brand): *Draft lottery* (random brand order, snake
  draft of the best left, with a little scouting noise), *Balanced split* (dealt out by `get_draft_value` to the brand with
  the fewest wrestlers then least star power) or *Assign myself* (all on the first brand). Then `keep_groups_together()`:
  groups that share a member are merged into one component and every member goes to the component's majority brand — a tag
  team or stable is never split by a split or a draft. Logged, and an inbox message.
- **`draft()`**: only when split and `DRAFT_COOLDOWN_DAYS` (90) since the last split/draft; a snake draft of everyone except the
  champions of each brand's own titles (`get_champions`), first-round picks +3 morale, groups kept together. Returns the
  picks for the Draft tab. **`merge()`**: no brands, every wrestler `""`, and all shows, series and titles back to `OPEN`.
- **Booking rules** (only while split): `is_branded(show)` = the show's brand is one of the brands and it isn't a PPV or
  Main Event (`OPEN_TYPES`); `belongs_on(w, show)`; a branded show may carry `MAX_GUESTS` (2) wrestlers from other brands —
  `get_guests(show, extra)` and `check_card(show, names)` (used by `MatchBuilderPopup`, `SegmentPopup`; the match builder's slot
  and entrant pickers list guests after the show's own brand, and `WorkerPickerModal.guest_show` badges them and says whether the
  card has room - the limit itself is only enforced by `check_card` when the match is added);
  `get_conflicts(show)` lists a card with too many guests (shown on the event page); `title_fits_show(title, show)`: a
  branded title is defended on its brand's shows or open shows only.
- `assign(w, brand)`, `assign_new(w)` (signings and academy graduates join the smallest brand; called from
  `FreeAgency.sign` and `Development.promote`), `daily_update()` fixes anyone with no valid brand.
- **Market tie-in**: `get_market_multiplier()` (1.25× per extra brand) scales `Market`'s appetite, so a split promotion can
  run more shows in a region before it is saturated.

