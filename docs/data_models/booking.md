# Data Models: Booking: storylines, match types, factions, training/medical/inbox/settings

## Storylines (`Storyline`, `Storylines`, `Show.segments`)

**`Storyline`** (`data/storyline.gd`, `Resource`, saved as `SaveGame.storylines`):
`storyline_name`, `kind` (`Feud` / `Title Chase` / `Betrayal` / `Push`, and since phase 21 the two
masked kinds `Who's Behind the Mask?` (`Storylines.MYSTERY`) and `Mask vs. Hair` (`Storylines.UNMASKING`), and since phase 56
`Cross-Promotional Invasion / Rivalry` (`Storylines.CROSS_PROMO` - see "Living world" below)),
`participants` (wrestler names; `[0]` is the lead — betrayer, challenger or pushed
wrestler; a Title Chase's `[1]` is the champion), `title_name`, `rival_name` (Cross-Promotional only), `stage` and
`beats_in_stage`, `heat` (0–100), `status` (`Active` / `Completed` / `Cancelled`),
`grade` (`Classic` / `Success` / `Mixed` / `Flop`), `outcome`, day counters
(`start_total_days`, `last_beat_day`, `end_total_days`), `total_segments`,
`total_matches`, `turned` (Betrayal), `went_cold_noted` and a `log` of news.
`Storylines` (`simulation/storylines.gd`, static) holds all rules; the templates are
`KINDS` (people, blurb, role names, and stages `{name, beats, hint, payoff?, turn?, reveal?, stipulation?, segment?}`)
and `SEGMENT_KINDS` (people, weighted stats, blurb, whether the Interviewer helps).

- **Beats and stages** — a *beat* is a segment or a match between the participants.
  A stage advances after its `beats`. The last stage is the **payoff**: only a match
  between the participants ends it (a Title Chase needs the actual title match;
  segments and other matches only add heat). Betrayal's "The Turn" stage only counts a
  **Turn** segment, which flips the betrayer's disposition (Face↔Heel). A **Push**
  advances only on match *wins* by the pushed wrestler; a loss costs 8 heat and
  resets the stage's beats; segments add heat but no beat.
- **Heat** — each beat adds `round((stars − 2) × 5) + 2` (2★ = +2, 3★ = +7, 4★ = +12,
  5★ = +17; a bad beat costs heat). Starts at 25. The payoff beat counts ×1.5. Each Monday
  (`weekly_update`) a storyline with no beat for 7+ days loses 3 (5 after 28 days),
  × the Writer's decay multiplier, halved if a participant is injured; after 28 days a
  "fans are losing interest" note; heat ≤ 5 with 42+ days unfed and it fizzles out
  (Cancelled). Shown to the player only as a tier (`get_heat_label`).
- **Segments** (`Show.segments`: `{storyline, kind, wrestlers, result}`) — `Promo`,
  `Interview` (1 person, you choose who), `Confrontation`, `Ambush`, `Turn` (both
  participants). `rate_segment` = 0.8 × the participants' weighted skill + 0.2 ×
  popularity, + 0.8 × face/heel chemistry (2-person), + the Writer/Interviewer bonus,
  ± a swing that is narrower for composed wrestlers (14 − 8 × consistency), as quarter
  stars. Promos/interviews may be done by an injured wrestler; physical segments cancel.
  (Phase 91) Everything but the swing is `forecast_segment(kind, wrestlers, interviewer)` → `{"value", "swing", "skills" ({name: 0-100}),
  "chemistry", "staff"}` - the Segment Builder page's How It Will Land; `rate_segment` adds one `randf_range(-swing, swing)` to it (the
  same single roll as before). No save change: the page builds the same segment dictionary.
  Participants count as "used" (`last_match_day`) and gain/lose popularity by
  (stars − 2.5). `run_segment` returns `{ran, stars, wrestlers}`; the show's rating and
  wages include segments (`_run_show`).
- **What heat does** — `get_match_bonus` adds `heat × 0.15` (payoff stage ×1.4; a Push
  `heat × 0.06`) crowd-reaction points in `MatchEngine._calculate_crowd_reaction`;
  `get_draw_bonus` adds up to +0.2 to a show's draw (`Finances.record_show` `draw_bonus`)
  when everyone in the storyline is on the card.
- **Ending** — `conclude` (grade by final heat: ≥75 Classic, ≥50 Success, ≥25 Mixed,
  else Flop): participants' popularity +8/+5/+2/−2 and morale +3/+2/0/−2, the winner gains
  momentum, a successful Push adds +1 star power, and `Boardroom.record_storyline_result`
  moves fans/TV/board. `wrap_up` concludes at 60% of the heat with no winner; `abandon`
  cancels (a storyline with heat ≥ 50 costs fan confidence via
  `Boardroom.record_dropped_storyline`). A wrestler who leaves (`FreeAgency.release`, via
  `on_wrestler_left`) ends their storylines and their booked segments are cancelled.
- **Limits** — `MAX_ACTIVE` by tier (Global 8, National 6, Regional 4, Independent 3,
  + up to 2 with writers), at most 2 storylines per wrestler, no two storylines between
  the same pair, one Push per wrestler. Finished storylines are trimmed to the latest 30.
- **Pitches** — `get_pitches()`: none without a Writer, otherwise `1 + round(3 × writer
  strength)` startable ideas (Feud between a face and a heel of similar standing; Title
  Chase of the most popular non-champion; Betrayal by the unhappiest face against a more
  popular face; Push of a young, under-used talent). Seeded by the week number so they stay
  the same all week.
- **Not built** — see ROADMAP.md.

## Wrestler Agendas & Storyline Card Scheduling (Phase 50, save v36)
- **Feud & Push Demands**: `Requests` introduces `demand_feud` and `demand_push`. Unhappy or hot workers demand dedicated storylines, with morale consequences for refusal.
- **Stipulation Escalation**: `Storylines` rewards booking high-heat feuds in violent/specialty stipulations during payoff stages, docking crowd reaction if bitter feuds end with a plain Standard match.
- **Schedule & Card Flow View**: `storylines_screen.gd` provides a visual 4-show schedule mapping upcoming TV/PPV cards to active storylines and warning about neglected angles.

The details (`SaveGame.CURRENT_VERSION` stays **36** - a demand rides on its Inbox message, nothing else is stored):

- **Demands** (`Requests`, see also **Requests** under People over time): `Requests.KINDS` now lists every kind, `DEMAND_KINDS` the two new ones. Each week `weekly_update` calls `_maybe_create_demand`: with `DEMAND_CHANCE_PER_WEEK` (0.4), and only if no demand has been raised this month (`"month"` = year × 12 + month), it picks one at random from the roster wrestlers past their `next_request_day` with nothing open:
  - **`demand_feud`** (`get_feud_demand_target(w)`): personality Ambitious or Volatile, or morale under `DEMAND_UNHAPPY_MORALE` (40); no storyline of their own; someone on the roster they hold at `Relationships.DISLIKE` (-25) or worse whom a Feud could start with. Grant: a Feud (`Storylines.start`), +8 morale, +6 opinion. Refuse: -10 morale, -8 opinion and a "frustrated" Talent message.
  - **`demand_push`** (`wants_push(w)`): momentum `DEMAND_PUSH_MOMENTUM` (12)+, no storyline, a Push startable. Grant: a Push. Refuse: momentum 0, -8 morale.
  - Stored as **`message["demand"] = {"kind", "wrestler", "target", "status", "expires_day", "month"}`** - deliberately not `"request"` (the Inbox's `RequestPopup` has no branch for these kinds), with the message's link set to the Storylines screen. Answered there (`grant_demand` -> `{"ok", "text"}`, which leaves it open if `check_can_grant_demand` finds the storyline can't start; `refuse_demand` -> text). Unanswered after 45 days it expires as a refusal plus a "feels ignored" message; `find_open_for` and `close_for` include demands; a demand sets the usual 60-day `next_request_day`.
  - **`Storylines.check_can_start(kind, participants, title_name, allow_enemies = false)`**: `allow_enemies` skips the "refuses to work with" check - a demanded feud between people who can't stand each other is the point. The slot cap, two-per-wrestler and one-per-pair rules still apply.
- **Escalation** (`Storylines.record_match_sides`, for each two-person storyline the match feeds; an unknown stipulation "" never counts):
  - At the boiling point - the payoff stage, or heat `ESCALATION_HEAT` (65)+ - a match under one of `ESCALATION_STIPS` (No DQ, Street Fight, Hardcore, Steel Cage, Hell in a Cell, Ladder, Tables, TLC, Last Man Standing, I Quit, Falls Count Anywhere, Lumberjack, Casket, Barbed Wire, Inferno, Strap, Ambulance, First Blood, Mask vs. Hair, Hair vs. Hair) adds **`get_escalation_heat(stars)`** heat (6 for a 1-star match or worse, up to 12 at 5 stars) BEFORE the beat is registered (so a payoff concludes with it), a result line "Storyline: X - escalation inside the Steel Cage (heat +N)" and an Inbox "Storylines" message "The intense rivalry between A & B reached a boiling point inside the Steel Cage, thrilling the audience."
  - A **Feud or Betrayal** (`GRUDGE_KINDS`) whose payoff is booked under plain **Standard** rules: the beat is judged at `STANDARD_PAYOFF_PENALTY` (0.25) stars less - a cooler payoff and grade - with the line "Storyline: The crowd expected a more decisive, violent stipulation to settle this bitter blood feud." The match's own crowd rating (worked out earlier by `MatchEngine`) is unchanged.
- **Schedule helpers** (`Storylines`): `get_upcoming_shows(count = 4)` (not completed or cancelled, from today, soonest first), `get_featured_on(show)` (active storylines its matches feed via `find_related_sides`, plus segments booked for them), `get_days_unfed(story)` (7+ = its heat is fading - see `weekly_update`).
- **The tab** (`storylines_screen.gd`, "Schedule & Card Flow"): tiles (storyline slots "N / M Active", next PPV / Main Event, next TV show, open demands), a **Wrestler Demands** card (Grant / Refuse per demand, Grant disabled with the reason when the storyline can't start), **Upcoming Shows** (the next 4: show link and type/date, featured storylines as chips, matches / segments booked, and an amber **No Storylines Booked** chip or a green "N storylines fed") and **Storylines With Nothing Booked** (active ones none of those shows feed, longest-unfed first, an amber "Heat decaying - N days without a beat" from a week unfed).

## Match types (`MatchTypes`)

`simulation/match_types.gd` (static) is the catalogue of every kind of match plus the
helpers for booked matches (`make`, `make_singles`, `get_participants`,
`get_winning_side`, `describe_match`, `describe_side`, `join_names`, `validate`).
A match = a **format** (who fights and how they are split into sides) × a
**stipulation** (the rules). **Every combination the rules allow is bookable.**

- **Formats** (`FORMATS`, 22): *Standard* — Singles, Tag Team (2v2), Mixed Tag Team (2v2, a man and a woman a side - phase 54); *Team Matches* —
  Six-Man Tag (3v3), Eight-Man Tag (4v4), Ten-Man Tag (5v5); *Handicap* — 2-on-1, 3-on-1,
  3-on-2, 4-on-3; *Multi-Way* — Triple Threat, Fatal Four-Way, Five-Way, Six-Way;
  *Multi-Team* — Triple Threat Tag (3×2), Fatal Four-Way Tag (4×2), Triple Threat
  Six-Man (3×3); *Battle Royals* (free-for-alls of individuals; `royal: {min, max}`) —
  Battle Royal (8–20), Royal Rumble (20–30), Gauntlet (4–6); *Spectacles* — Elimination
  Chamber (6 individuals, fixed stipulation) and War Games (4v4, fixed stipulation). Each
  has `quality`, `crowd`, `injury`, `wear` and `cost` modifiers, `titles` (can a title be
  on the line), an optional `elimination` flag and a `blurb`. Big matches are messier
  (quality −1…−6) but more of a crowd event (Rumble +10); crowds in the ring make
  injuries per wrestler less likely (×0.6–0.7) and nobody is buried by losing.
- **Stipulations** (`STIPULATIONS`, 27 including Standard): Standard, Elimination Rules, No Disqualification,
  Street Fight, Hardcore, Steel Cage, Hell in a Cell, Ladder, Tables, TLC, Last Man
  Standing, I Quit, Submission, Iron Man, First Blood, Falls Count Anywhere, Lumberjack,
  Casket, Barbed Wire, Inferno, Strap, Ambulance, Mask vs. Hair (phase 21), Hair vs. Hair (phase 40),
  Briefcase Ladder (phase 48, offered only for its `formats`), plus Elimination Chamber and War Games
  (`only_format`, offered only through their format). Each has `crowd`/`quality` points,
  `injury`/`wear` multipliers (Hell in a Cell ×1.8 injury, TLC ×2.0, Iron Man ×2.0 wear),
  a staging `cost` (fraction of a show's production: Hell in a Cell 40%, Royal Rumble 40%,
  Chamber 50%), `stats` (what it tests — see below), `story` (a spectacle) and size limits
  (`sides_max`, `participants_max`, `min_participants`). `get_allowed_stips(format)`
  filters by shape (e.g. I Quit needs two sides; a six-way can't be a Hell in a Cell).
- **How the engine uses them** (`MatchEngine.book`): each *side's* rating is the average of
  its wrestlers' `get_worker_rating` (their normal performance, 30% blended with how they
  rate at the stipulation's `stats` — high flyers in ladder matches, powerhouses in caskets)
  plus the Tag Team / Stable chemistry bonus; the match base is 70% average side + 30% best
  side. The booking-credibility penalty compares the winning side with the strongest
  losing side. Crowd: average draw (with three or more wrestlers, 60% average + 40% biggest
  name), face-vs-heel over every pair of sides, the format's `crowd`, and the stipulation's
  `crowd` × **novelty** × **story factor**. *Novelty* (`get_novelty`): each use on a completed
  show in the last 60 days costs 25% (floor 30%) — Standard never goes stale. *Story
  factor* (`get_story_factor`): a spectacle (`story: true`, e.g. cage, Hell in a Cell,
  casket) is ×1.5 when it is the payoff of a related storyline, ×1.0 with any related
  storyline and ×0.5 with none; other stipulations ×1.1 / ×0.9. Injury chance is multiplied
  by format × stipulation; condition wear likewise.
- **Winners and losers**: everyone on the winning side gains popularity/momentum and a
  career win; losers lose a little — only in matches of four or fewer wrestlers. A Writer
  still boosts popularity *gains*.
- **Elimination-style** matches (Battle Royal, Rumble, Gauntlet, Elimination Chamber,
  Elimination Rules) are played out in order since phase 54: the match keeps its full
  `"eliminations"` (who went out, by whom, when) and adds a `Note: last eliminated - X` (the
  last one out) — flavour only; the booked winner always wins. See **Timed entrances, the
  elimination order, lumberjacks and mixed tag rules (phase 54)**.
- **Titles** — `title_fits(title, sides)` and `get_titles_for_format(format)`; formats with
  `titles: false` can't be for a title: Eight-Man and Ten-Man Tags, all four handicap matches,
  Triple Threat Six-Man, Battle Royal, Royal Rumble, Gauntlet and War Games (the Elimination Chamber
  can). A Briefcase Ladder stipulation (`no_title`) never can.
- **Validation** (`validate(match)`) returns "" or a reason: unknown format, stipulation not
  allowed, wrong side sizes / crowd size, a wrestler twice, unknown or injured wrestlers, bad
  winner index, title not allowed or not fitting.

(Phase 49 adds optional show prerequisites to five stipulations - `STIPULATIONS[...]["requires"]`, `check_stipulation_allowed_for_show` - see **Stipulation Prerequisites & Iron Man Scoring** under `MatchEngine`.)

## Briefcase Title Shot & Cash-In Mechanics (Phase 48, save v36)
- **Wrestler Briefcase Tracking**: `Wrestler` tracks `briefcase_title`, `briefcase_won_day`, and `briefcase_deadline_day`. `has_briefcase()` verifies eligibility within the 365-day deadline.
- **Briefcase Ladder Stipulation**: Multi-man ladder match producing a guaranteed title contract instead of defending a championship. Handled via `MatchTypes.apply_briefcase_stakes()`.
- **Event Card Cash-Ins**: `event_detail_screen.gd` detects eligible briefcase holders on the roster and allows one-click cash-ins against unrun title bouts or as immediate post-match title challenges.

The details (`SaveGame.CURRENT_VERSION` stays **36**: three `Wrestler` `@export`s with defaults, and optional keys on a match Dictionary):

- **`Wrestler`**: `briefcase_title: String` (a `title_name`, or `"Any"` = any singles title; "" = never held one), `briefcase_won_day: int` and `briefcase_deadline_day: int` (-1 = none). `has_briefcase()` = `briefcase_deadline_day > today`; cashing in sets the deadline to -1 (the title and won day are left as a record).
- **`MatchTypes.STIPULATIONS["Briefcase Ladder"]`**: quality +4, crowd +10, injury x1.8, wear x1.6, cost 0.35, `story: true`, the Ladder stats (high flying, balance, agility, aerial ability, bravery). Two new optional stipulation fields: **`formats`** (offered ONLY for these - Triple Threat, Fatal Four-Way, Five-Way, Six-Way, Battle Royal; `get_allowed_stips` checks it, and Battle Royal's own `"stips"` list now includes it) and **`no_title`** (`validate` refuses a title match: "A Briefcase Ladder match can't be for a title - it's for a shot at one."). `STIP_FINISH_RULES` allows only Clean Pinfall (the climb - there is no separate "Ladder Climb" finish).
- **`"briefcase_target"`** (match key, Briefcase Ladder only): a singles `title_name` or `"Any"` (`MatchTypes.get_briefcase_target(match)` defaults to Any); `validate` refuses a target that isn't an active singles title. Constants `BRIEFCASE_STIP`, `BRIEFCASE_ANY` ("Any"), `BRIEFCASE_DAYS` (365). `briefcase_covers(briefcase_title, title)`: any singles title for Any, else that title only; never a team title.
- **`apply_briefcase_stakes(match)`**: acts once (sets `"briefcase_settled"`) on a run, not-cancelled Briefcase Ladder match: the winning side's first wrestler (`GameState.find_wrestler_anywhere`) gets the target, today, today + 365, and an Inbox "Talent" message. Called by `event_detail_screen._run_show` after every match (main card and dark), straight after the result is written.
- **A cash-in match** is `MatchTypes.make("Singles", "Standard", [[champion], [holder]], 1, title, 2)` plus **`"cash_in"`** (the holder's name) and **`"cash_in_briefcase"`** (`{"title", "won_day", "deadline_day"}` - the spent briefcase, handed back if the match is removed from the card or called off). On an unrun card it is placed straight after the title match (`"order"`s after it move down one) and side 0 is reset to whoever holds the title when it runs (cancelled if nobody does, or the holder already does). The champion goes in at -25 condition (`CASH_IN_FATIGUE`, given back after the match) and counts as double-booked for wear but not for the crowd penalty. After a completed title match (the show's own day only) it is booked and decided at once.

## Tag Teams and Stables (`Faction`, `Factions`)

**Phase 93 (save v38 unchanged):** `Faction.manager` (String, "" = none; a staff Manager's name - effective - or a non-member wrestler's -
on screen only). `forecast_group(kind, names, faction, manager_name)` adds a manager note and `"manager_pairs"` ([{"a" (member), "b"
(manager), "v", "word", "why"}], always present). `Staff.GROUP_MANAGER_SHARE` {"Tag Team": 0.5, "Trio": 0.4, "Stable": 0.3}.

**Phase 92 (save v38 unchanged):** `Factions.get_starting_chemistry(names)` (split out of `create` - teamwork, then the languages
modifier; unchanged numbers), `check_members(kind, names, faction)` (size, anyone already in that kind of group other than `faction`,
enemies' refusal, divisions - "" if fine), `set_members(faction, names)` (the whole list at once: dropped members unlinked, newcomers
linked at -5 chemistry each, the leader kept a member - no pass through an illegal size), and `forecast_group(kind, names, faction)` →
`{"chemistry", "label", "match_bonus", "max_bonus", "teamwork", "language", "barrier", "alignment", "popularity", "draw", "pairs"
([{"a", "b", "v", "word", "why"}], strongest first), "notes" ([{"text", "tone"}]), "problem"}` for the Group Builder page.

**`Faction`** (`data/faction.gd`, `Resource`, saved as `SaveGame.factions`, held on
`GameState.factions`): `faction_name`, `kind` (`Tag Team` = exactly 2, `Trio` = exactly 3,
`Stable` = 3–8), `members: Array[String]`, `leader`, `chemistry` (0–100), `matches`, `wins`,
`losses`, `created_total_days`, `last_together_day` and a `log`. `Factions`
(`simulation/factions.gd`, static) holds all rules; the wrestlers point back through
`Wrestler.tag_team_name` (Tag Team **or** Trio) and `Wrestler.stable_name`.

- **Making and changing** — `check_can_create` / `create` (start chemistry
  ≈ 30 + 0.15 × average teamwork − 5, clamped 20–60), `rename`, `can_add_member` /
  `add_member` (newcomer −5 chemistry), `remove_member` (a group under its minimum size
  breaks up), `set_leader`, `disband`. A wrestler can be in one Tag Team/Trio and one
  Stable at once.
- **Chemistry** — shown only as Poor / Fair / Good / Great / Perfect. +2 per match with two
  or more members on the same side (+1 more for a 3.5★+ match), −2 a week after 28 days
  without working together (floor 10), −1 a week while the group has both faces and heels
  (`get_alignment` = "Mixed"; a "Tension" news line).
- **In the ring** — `get_side_bonus(side_names)`: chemistry × 12 / 11 / 8 % (Tag Team / Trio /
  Stable) as extra match-quality points on that side, scaled by the fraction of the group present.
  `describe_side` shows a side that is exactly a group by its name.
- **At the box office** — `get_draw_bonus(card_names)`: a group with EVERY member on the
  show adds `0.02 + 0.03 × chemistry` to the show's draw (max 0.1 in total).
- **People leave** — `weekly_update`: a member with morale < 25 in a group with chemistry < 35
  has a 15% weekly chance to walk out. `on_wrestler_left` (a release) removes them;
  `on_betrayal` (a Betrayal storyline's Turn) makes the betrayer leave a group shared with the
  victim. Team titles held by a group are listed by `get_titles_held`.
- **A new game starts with groups** (`create_starting_groups`, called by `start_new_game`
  before the titles): about one Tag Team per 7 wrestlers, one Trio per 25 and one Stable per
  18 (a 40-wrestler Global promotion gets ~6 teams, a trio and 2 stables; a 12-wrestler
  independent, 1-2 teams). Members share an alignment (a face team, a heel stable) and a
  similar standing; a stable's leader is its biggest name; each has 40-500 days of history,
  a record and chemistry 25-75, and a first news line. Names come from `TEAM_NAMES` /
  `STABLE_NAMES`. `TitleGenerator` then hands a Tag Team / Trios / Stable title to a real
  group of that kind (one of the three most popular).
- **Screens** — Personnel → Tag Teams (Tag Teams + Trios) and → Stables share
  `factions_screen.gd` (a `mode` export); a row opens `faction_detail_screen`.
## Training, Medical, Development, Inbox, Rivalries, Settings and Search

Six small logic classes (all static, in `simulation/`) sit behind the Training, Medical,
Development, Inbox, Feuds screens plus Settings and Search.

**Phase 96 (save v38 unchanged - no new fields):** Inbox link refs gain kind `"Brand"` (link `"brand:<name>"`); a name is claimed by one
candidate only (brands before groups). A request message's `request` may now have kind `"suggest_team"` or `"suggest_stable"` (from
`Pitches.weekly_update`), with `"wrestler"` = the first member, `"members"`, `"target"` = the stable's leader ("" for a team) and a new
optional `"staff"` key (who suggested it) - an optional key on an existing Dictionary, so older saves need nothing. `Pitches` constants:
`TEAM_BOND` 40, `TEAM_CHEMISTRY_BONUS` 5, `TEAM_MORALE` 4, `TEAMS_PER_WORKERS` 8, `SUGGEST_EVERY_WEEKS` 4, `SUGGEST_POOL` 40, `STYLE_PAIRS`,
`STABLE_MIN_POPULARITY` 55. `Brands.split` takes an optional `quiet` flag. The welcome memo is still one ordinary Inbox message (key
"welcome").

- **`Training`** — per-wrestler `training_focus` (Balanced / Ring Skill / Ring Psychology
  / Physical / Character) and `training_intensity` (Light x0.6 / Normal / Heavy x1.6), stored
  on the `Wrestler`. `Staff._train_roster` multiplies each coaching track's roll by
  `get_chance_multiplier` and `get_track_multiplier` (matching focus x2 / x2.5, others
  x0.5) and `_pick_trainer_stat` honours Ring Skill / Ring Psychology. Heavy training
  drains 5 condition a day (`get_daily_drain`, applied in `GameState._recover_condition`,
  ignored below 35); injured, resting or worn-out (<35) wrestlers don't train
  (`can_train`). `gains_this_month` / `gains_last_month` count attribute gains and roll
  over monthly (`monthly_update`). Coaches still decide how much any of it is worth.
- **`Medical`** — `get_injured`, `get_fatigued` (below 70 or resting), `get_risk_label`
  (Low / Moderate / High / Very High from `MatchEngine.get_injury_chance`). **Treatment**:
  standard = -1 week for half a week's medical bill, intensive rehab = half the remaining
  weeks for 1.2 x weekly x weeks (both x the Physio's medical multiplier), once a week per
  wrestler (`last_treatment_day`), booked as "Medical". **Rest**: `is_resting` gives +6
  condition a day, blocks booking (`MatchTypes.validate`) and training, and ends by itself at
  95 (`end_finished_rests`, called from `Inbox.daily_update`).
- **`Development`** — the academy. `GameState.prospects` (a pool: tier `pool` +
  up to 6 with scouts; 40% turnover monthly; potential reports use `FreeAgency.estimate_potential`)
  and `GameState.trainees`. `TIERS`: places 12/8/5/3, base stipend $2500/900/350/120
  a month (70-130% by ability). `make_prospect()`: age 18-23, attributes x0.5-0.72,
  potential 20-50 above current. `sign` (fee = one stipend, needs a place), `promote` (needs
  a roster spot; wage ≈ (200 + 12 x ability) x the promotion's multiplier, 52 weeks),
  `release`. `weekly_update`: each trainee gets two style rolls (0.35 + 0.5 x Head Trainer
  strength each), one each for psychology (0.2 + 0.4 x Head Trainer), physical (0.25 + 0.4 x
  Strength Coach) and character (0.2 + 0.4 x Promo Coach), all x drive x youth (<21 x1.2) x
  intensity x focus; style gains stop at potential. About +8 overall a year with no coaches
  and +17 with elite ones. `is_ready` = overall ≥ 85% of the roster average (min 35).
  `monthly_update`: stipends ("Wages"), `academy_months` +1, pool turnover.
- **`Inbox`** — messages are plain Dictionaries `{id, day, category, from, subject, body, read,
  link}` in `GameState.inbox` (max 150; oldest read ones are dropped first). `post(category,
  subject, body, link, key, sender)` posts once per `key` (keys live in `inbox_state["seen"]`, key -> the day it was posted since 2026-10-11 - `true` before - and are
forgotten after `KEY_MEMORY_DAYS` 365 by `forget_old_keys`). `from` is `sender`, or the category's default in `SENDERS` (Medical -> "Medical Department", Academy -> "Head Trainer" ...);
  a sender that is a staff role in `SENDER_ROLES` becomes "Head Trainer - <their name>" when you have one (`_resolve_sender`). `get_sender(message)` falls back to the category's for a message without one.
  **Links inside a message** (phase 9): `find_matches(text)` finds the whole-word names of your roster, staff (and job-market candidates), alumni, active titles, groups and storylines (longest name first, never overlapping);
  `find_refs(text)` is the distinct list `[{name, kind, link}]` in reading order (kinds/colours in `REF_COLORS`); `to_bbcode(text, refs)` returns BBCode with each name as `[url=N]` (N = index in `refs`) and `[` escaped as `[lb]`.
  `link` is a scene path or `wrestler:` / `storyline:` / `faction:` / `title:` / `event:` +
  a name, opened by `open_link`. Scans: `daily_update` (new injuries and recoveries, a show
  today, rest finished; since 2026-10-11 a show 1 to `EMPTY_CARD_WARN_DAYS` 3 days away with an empty card - "Shows", key
  "empty_card:<day>:<show name>", linking to `event:` - nothing stored on the Show), `weekly_update` (board mood change, staff contracts ending, writers'
  ideas, a worn-out roster, neglected wrestlers, academy graduates, cash low / in the red),
  `monthly_update` (last month's profit or loss, the board report, new talent). Other
  rules post directly (storyline finished / cold / fizzled, group walk-outs and break-ups, a
  show's results, new champions). The sidebar shows the unread count.
- **`Rivalries`** — nothing saved: computed from completed shows' matches (each match dict
  stores its `rating` when run). Every pair on opposite sides of a match with 8 or fewer
  participants (battle royals excluded) is a rivalry: matches, wins each, average rating,
  last met, and the running Feud/Betrayal/Title Chase storyline between them.
  `get_suggestions` = 2+ matches, average ≥ 3★, nothing running, `check_can_start("Feud")` ok.
- **`Settings`** — user preferences in `user://settings.cfg` (`ConfigFile`), NOT in a save:
  `fullscreen`, `ui_scale` (`Window.content_scale_factor`; `UI_SCALES` 0.85 / 1.0 / 1.15 / 1.3), `autosave`, `autosave_interval`
  (Weekly / Monthly, default Monthly), `audibles` (phase 11), `womens_division` (phase 14),
  `discipline_incidents` (phase 25) and `fog_of_war` (phase 42) - all in `Settings.DEFAULTS`; the Settings
  popup shows every one except `discipline_incidents` and `fog_of_war`. `apply()` runs at start-up and on every change. Autosave writes the
  `"autosave"` slot (`SaveManager.AUTOSAVE_SLOT`, listed in Load Game and counted by Continue)
  from `GameState.advance_day`; a headless run defaults to autosave off. `fog_of_war` (phase 42, default
  on, headless off) is only the New Game default - the game's own choice is `PlayerProfile.fog_of_war`.
  (After phase 89) `nav_style`: `NAV_TOP_BAR` ("Top bar", the default) or `NAV_SIDEBAR` ("Sidebar"), in `NAV_STYLES`; anything else
  loads as the top bar. Shown on the Settings popup's General tab (Navigation card), which emits `UIManager.navigation_style_changed`.
- **`Search`** — `query(text)` (2+ letters, max 12 results, names that start with the text
  first) over wrestlers (also by nickname), titles, running storylines, groups, shows, staff
  (also by role), free agents, trainees and prospects; `open(result)` navigates.

