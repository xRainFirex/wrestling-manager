# Data Models: Core: GameState, PlayerProfile, Promotion, Boardroom, Finances, Staff, Save / Load

All game data lives in `Resource`-derived classes (so they can be
saved/loaded and edited in the Inspector), held in arrays on the
`GameState` autoload. A new game generates a fresh world via
`GameState.start_new_game(player, promotion)` (`WrestlerGenerator` /
`TitleGenerator`), shaped by the chosen **`PlayerProfile`** and **`Promotion`**
(see those sections below); the world can be saved and loaded — see **Save /
Load** at the bottom of this file.

## `GameState` (autoload, `game_state.gd`)

Not a `Resource` — a plain autoload `Node` holding the live game state:

- `player: PlayerProfile`, `promotion: Promotion` — the human booker and the
  promotion they run. **Null until a game starts or loads.**
  `game_active: bool` is false while only the start screen has been shown.
- `roster: Array[Wrestler]`, `selected_wrestler: Wrestler`
- `titles: Array[Title]`, `selected_title: Title`
- `events: Array[Show]`, `selected_event: Show`
- Calendar: `current_year/month/day`, `EPOCH_YEAR`, `MONTH_NAMES`,
  `WEEKDAY_NAMES`, `DAYS_PER_MONTH` (30) — see ARCHITECTURE.md for the
  date-arithmetic helpers built around these.
- `staff_state: StaffState` — the backstage staff and the job market (see
  **Staff** below). Null until a game starts. (Phase 117, a defaulted export: `StaffState.delegation` - {"areas": {area id: bool},
  "notes": [{"day", "area", "text", "by_player"?}] (the last Delegation.NOTES_KEPT 60; "by_player": true marks the player's own
  instruction change, since the phase 118 review - not counted in "month", left out of the digest and the tab's Latest column), "month":
  {area id: staff decisions this month}, "booked_shows": {show name: true} (cards the staff booked, re-checked on the day), "instructions"
  (phase 118): {area: {key: value}} - see Delegation.INSTRUCTIONS for the keys, values and defaults, "scouts_sent" (phase 118 review):
  {scout's name: the territory bank the delegate sent them to} - they follow a changed Territory; one whose scout_region no longer matches
  was moved by the player and is dropped}. All lazily added, so older saves need nothing. The "areas" values are the chosen staff member's name ("" = the player). Delegation constants: BOOK_AHEAD_DAYS 3, RENEW_WEEKS 4, KEEP_SHARE
  0.8 of the roster's median value, YOUNG_AGE 26 / YOUNG_GAP 10, OVERPAY 0.08, SIGNING_CASH_SHOWS 60, SHORTLIST_PER_MONTH 3,
  REST_CONDITION 40 / RETURN_CONDITION 75, MERCH_LAUNCH_CASH 15, MERCH_BATCH_WEEKS 8; since the phase 118 review SPECTACLE_SKIP
  ["Standard", "Iron Man", "Hair vs. Hair", "Mask vs. Hair", "Bra & Panties", "Briefcase Ladder"] and SPECTACLE_PLENTY 0.5 /
  SPECTACLE_PLENTY_MAX 0.6; since 2026-10-11 FILLER_CANDIDATES 8 - how far down each gender a filler singles match is looked for;
  since 2026-10-12 the "scheduling" area (`"areas"` and `"instructions"` keys "weekly" no_tv / always / none, "big_show" monthly /
  quarterly / none - defaulted, so older saves need nothing), BIG_SHOW_FIRST_DAY 20, BIG_SHOW_LAST_DAY 28, BIG_SHOW_TYPES [PPV, Main Event].) (Since 2026-10-11 the market holds `Staff.MARKET_SIZE` 300 candidates, 30 turning over a
  month - it was 24 and 6 - of every standard: a normal spread of `MARKET_SPREAD` 15 around the tier's mean, and `MARKET_WILDCARD` 20%
  anywhere from 15 to 95; names and matching nationalities come from `NamePool.get_random_identity`. A new game's starting crew keeps
  the old narrow spread - `_make_member(..., wide = false)`.)
- `free_agents: Array[Wrestler]` — unsigned wrestlers you could hire (see
  **Free Agency** below). Empty until a game starts.
- `other_wrestlers: Array[Wrestler]` — wrestlers working for a rival (`employer`), still in the
  world: they age, their deals run out and most return to `free_agents`, and they can retire.
  `alumni: Array[Wrestler]` — retired wrestlers worth remembering (anyone who worked for you,
  or a star). `awards_history: Array[Dictionary]` — year-end award winners. All three are
  described in **People over time** below.
- `inbox: Array[Dictionary]` / `inbox_state: Dictionary` — the message centre (see **Inbox**
  below); `trainees` / `prospects: Array[Wrestler]` — the developmental academy (see
  **Development**). Signal `inbox_changed`.
- `storylines: Array[Storyline]` / `selected_storyline` — running and finished
  storylines (see **Storylines** below).
- `factions: Array[Faction]` / `selected_faction` — tag teams, trios and stables (see **Tag Teams and Stables** below).
- `finances: FinanceState` — the promotion's cash, deals and income/spending
  (see **Finances** below). Null until a game starts.
- `boardroom: BoardroomState` — how the board, fans, TV network, venues,
  sponsors, roster and staff feel about the promotion (see **Boardroom** below).
  Null until a game starts. It replaced the six loose
  `fan_/tv_/venue_reputation/confidence` fields.
  **Never expose the raw 0-100 ints to the player** — always go through
  `get_reputation_tier(value)` / `get_confidence_tier(value)`, which
  return `"Low"` / `"Below Average"` / `"Average"` / `"High"` /
  `"Excellent"` (bands: <25, <50, <75, <90, 90+); `get_tier_index(value)` gives
  the same as 0–4 for meters and colours (`UITheme.tier_color`, `pip_meter`).
  `apply_show_cancellation_penalty(show_type, show_name)` forwards to
  `Boardroom.record_cancellation()`; `CANCELLATION_PENALTIES` (per-type
  fan/tv/venue point costs, with `DEFAULT_CANCELLATION_PENALTY`) still lives on
  `GameState`.
- `start_new_game(new_player := null, new_promotion := null, mod_name := "")` — replaces the
  whole world using the promotion's settings: a roster whose size is rolled by
  `Promotion.roll_roster_size()` (see below; leaning towards its `favoured_archetypes`, with
  `popularity_offset` applied and a wage/contract set by `Contracts.set_starting_deal`), the free-agent
  pool and the **starting families** (`Families.create_starting_families()`: retired legends, some
  with children on the roster, brothers, a free agent related to an employee), **starting tag teams,
  trios and stables**
  (`Factions.create_starting_groups()`), its `starter_titles` (a Tag Team title starts on a real
  tag team),
  its starting reputation/confidence, no events, 1 January of `EPOCH_YEAR`.
  Omitting the arguments uses a default booker and `PromotionPresets.get_default()`.
  **Nothing calls it at launch any more** — the start screen does.
- `create_save() -> SaveGame` / `load_from_save(save)` — snapshot the world
  into a `SaveGame` / apply one. Both `load_from_save()` and
  `start_new_game()` clear the `selected_*` fields and emit
  **`game_state_replaced`**, which `MainLayout` listens to (refresh the date
  label, go back Home). Any new screen that caches world data outside a
  `_build_*()` rebuild should listen to it too.
- `advance_day()` — moves the calendar one day, restores each wrestler's
  condition (`_recover_condition`: `2 + fitness/50` points a day, plus the Strength Coach bonus
  `Staff.get_condition_recovery_bonus()`, plus `Medical.get_rest_bonus(w)` while resting, minus
  `Training.get_daily_drain(w)` for heavy training), updates hair (`_update_hair`) and, on each new week, runs
  `_process_new_week()` (injuries heal, contract weeks tick down, then `Contracts.weekly_update`,
  `Promises.weekly_update`, `Requests.weekly_update`, staff, storylines ...). On the 1st of a month:
  staff pay, finances, `Lifecycle.monthly_update` (birthdays, retirements), free agency,
  training, the academy, the inbox and `Career.monthly_update`. Every day `Lifecycle.daily_update`
  retires wrestlers who have reached their retirement day.
- `get_wrestler_by_name(name)` — linear search of **the roster** used everywhere
  match results / title holders need to resolve a name back to an object.
  `gimmick_trends: Dictionary` — how hot each gimmick is with the fans (saved).
  `find_wrestler_anywhere(name)` searches every list (roster, academy, free agents, elsewhere,
  alumni, prospects) — used for families.
- `tournaments: Array[Tournament]` / `selected_tournament: Tournament` (phase 55, saved since v37) — knockout
  brackets and round-robin leagues, running and finished, and the one whose page is open (see **Tournaments &
  Round-Robin Leagues** below). Emptied by `start_new_game()`.

## `PlayerProfile` (`player_profile.gd`)

The human player (the booker), created on the New Game screen. Identity, plus (since the
career system) a **contract, a record and a journal** — see **The booker's career** below.

**Phase 98 (save v38 unchanged - a defaulted export):** `PlayerProfile.gender` (String, default "Male"; one of `PlayerProfile.GENDERS`
- "Male", "Female", "Non-Binary") - it shapes the drawn avatar (PortraitView). `PromotionPresets.customize(promo, name, abbreviation,
color)` changes a preset's `promotion_name`, `abbreviation` (upper-cased, at most `MAX_ABBREVIATION` 6 - `check_customization`) and
`accent_color` and renames its `starter_titles` specs; no new Promotion fields.

**Starting budget (2026-10-11, save v38 unchanged - a defaulted export), replacing the phase-97 difficulty:** `PlayerProfile.starting_budget`
(String, default "Normal"; a key of `Career.STARTING_BUDGETS` - "Low", "Normal", "High", each `{"cash", "wage_room", "blurb"}`: cash x0.5 /
x1.0 / x2.0, the board's first wage budget the opening bill x1.05 / x1.15 / x1.3). `Career.get_starting_budget()` falls back to Normal;
`get_budget_value(key)`. `PlayerProfile.difficulty` stays as an export that is no longer read, so older saves load; the presets below are
gone and every rule plays as Standard did (administration after `Debt.ADMIN_MONTHS` 6). `Budgets.WAGE_BUDGET_START` was removed.

(Removed 2026-10-11.) **Phase 97 (save v38 unchanged - a defaulted export):** `PlayerProfile.difficulty` (String, default "Promoter / Standard"; a key of
`Career.DIFFICULTY_PRESETS` - "Casual / Sandbox", "Promoter / Standard", "Hardcore Booker"). Each preset is `{"overheads", "tax",
"start_cash", "walkouts" (bool), "injury", "rival_bids", "board_hits", "timing", "blurb"}`: Casual 0.7 / 0.8 / 1.3 / false / 0.85 /
0.85 / 0.6 / 0.6; Standard all 1.0 / true; Hardcore 1.1 / 1.1 / 1.0 / true / 1.25 / 1.25 / 1.3 / 1.5. `Career.get_difficulty()` falls back
to Standard. Settings (user://settings.cfg, not the save) gained `volume_master` 80, `volume_music` 60, `volume_sfx` 70, `volume_crowd` 60
(0-100), `mute_master / _music / _sfx / _crowd` (false), `confirm_injured_booking` (true), `confirm_card_warnings` (false) and
`confirm_release` (true) - all three confirmations off in headless runs. `SoundManager.BUSES` = Master, Music, SFX, Crowd.

- `first_name`, `last_name` (`get_full_name()`), `nationality` (from
  `NATIONALITIES`, a broader list than the generated wrestlers use).
- Date of birth in the game's calendar: `birth_year/month/day`.
  `get_age()` (today, in game time) / `get_age_on(y, m, d)`; allowed range is
  `MIN_AGE`–`MAX_AGE` (18–80) at game start.
- Portrait: `portrait_kind` (`"preset"` or `"custom"`), `portrait_preset`
  (0–7, one of `PortraitView`'s drawn avatars) and `portrait_png`
  (`PackedByteArray`). `set_custom_portrait(image)` crops to a centred square,
  resizes to 256×256 and stores PNG bytes **inside the profile**, so saves are
  self-contained. `get_custom_texture()` decodes it (cached, not saved).
- Career fields (all `@export`): `salary_per_month`, `contract_months_remaining` (36 at the start),
  `on_probation`, `dismissed`, `joined_day`, the counters `shows_run`, `matches_booked`,
  `wrestlers_signed`, `wrestlers_released`, `staff_hired`, `titles_won`, `storylines_finished`,
  `best_show_rating` / `best_show_name`, `achievements` (journal: `{"date", "text"}`), `awards`
  (`{"year", "award", "detail"}`) and `milestones` (one-off keys already celebrated).
- Scouting Fog of War (phase 42, all `@export`): `fog_of_war: bool` (default true - an older save loads with
  the fog on; `create_default()` copies `Settings` `"fog_of_war"`), `scouting_knowledge: Dictionary`
  (wrestler_name -> 0-100) and `scout_assignments: Dictionary` (wrestler_name -> `{"scout": staff_name,
  "from_day": int}`). See **Scouting Fog of War** below.

## `Promotion` (`promotion.gd`) and `PromotionPresets`

**Phase 94 (save v38 unchanged):** `Promotion.start_brands` (Array[Dictionary] `{"name", "color"}` - brands the roster starts split into;
empty = one roster) and `start_tv_deals` (int, 0 = the tier's usual) - new-game conditions, defaulted exports. A starter title spec may
carry `"brand"` (and `"division"`). `ROSTER_RANGES` now Global 130-200, National 55-115, Regional 30-45, Independent 12-25, rolling within
`ROSTER_VARIATION_SHARE`. Seven presets: 0 GWA (Global 150), 1 MWE (Global 190, Crown / Vanguard, two TV deals), 2 ACW (National 100),
3 NPW (National 60), 4 PRPW (Regional 38), 5 ICH (Regional 32), 6 UWA (Independent 16). `WrestlerGenerator.CORE_ROSTER` / `shape_card`
(the pyramid); `LockerRoom.IDLE_DAYS` / `IDLE_DAYS_LOWER_CARD`.

The promotion the player runs — its identity plus the **starting conditions**
that shape a new game. Stored on `GameState.promotion` and saved. (The other promotions in the
world are `Rival`s - see **Rivals, ratings and bidding**.)

- Identity: `promotion_name`, `abbreviation` (the monogram logo; auto-made by
  `Promotion.make_abbreviation()`), `description`, `tier` (`Global` /
  `National` / `Regional` / `Independent`), `style` (its house style - see **Card Expectations**),
  `accent_color`, `is_custom`, `logo_png` (a mod's logo, `get_logo_texture()`), `home_region`
  (see **Market**) and `intergender_policy` (see **The women's division**).
- Starting conditions (used once, by `start_new_game()`): `roster_size` (a preset's
  *typical* size — **the roster size varies with the size of the promotion**: `ROSTER_RANGES`
  gives each tier a range, Global 34–44, National 27–34, Regional 20–27, Independent 10–16;
  `roll_roster_size()` rolls within ±5 of a preset's typical size, clamped to its tier's range,
  and the result is written back to `roster_size`; a custom promotion keeps exactly the size
  its creator chose; `get_roster_text()` gives the start screen's "34 to 44 wrestlers"),
  `favoured_archetypes` (`WrestlerGenerator.Archetype` ints), `popularity_offset`,
  `salary_multiplier`, `start_fan/tv/venue_reputation` (confidence starts equal),
  and `starter_titles` — `Array[Dictionary]` of
  `{"name", "type", "prestige", "holders"}` fed to `TitleGenerator`.
- **`PromotionPresets`** (static): `get_presets()` — five ready-made
  promotions (Global Wrestling Alliance, American Championship Wrestling —
  the default, Pacific Rim Pro Wrestling, Iron City Hardcore, Underground
  Wrestling Alliance); `create_custom(name, style, roster_size, colour)` — a
  player-made promotion (tier Independent, low reputation - fans start at 30 -, wages ×0.5, one
  title named after the promotion); `STYLES` (Balanced / Sports Entertainment /
  Technical / High-Flying / Hardcore / Power → favoured archetypes),
  `CUSTOM_ROSTER_SIZES` (12/18/24), `CUSTOM_COLORS`.
- The starting conditions are used once, but the promotion is consulted throughout play: its
  `tier` sets staff slots and pay, finances, the roster cap, TV slots, storyline slots, the academy
  and more; `style` drives Card Expectations; `home_region` the Market; `intergender_policy` who may
  wrestle whom.

`WrestlerGenerator.generate_roster(count, favoured_archetypes)`
guarantees **unique wrestler names** (names are used as lookup keys, so random duplicates must be
avoided; names now come from `NamePool`'s four demographic banks - see phase 26).

## Boardroom (`BoardroomState` + `Boardroom`)

**`BoardroomState`** (`data/boardroom_state.gd`, `Resource`, saved) holds
the numbers; **`Boardroom`** (`simulation/boardroom.gd`, static) holds the
rules. Seven stakeholders, in `Boardroom.STAKEHOLDERS`: **board, fans, tv,
venues, sponsors, roster, staff**. Each has a 0–100 **confidence** (current
mood, moves fast) and **reputation** (long-term trust, moves slowly).
State also keeps weekly `history` snapshots (for Rising/Falling trends), a
`log` of what moved things (last 20), recent `show_ratings`, and
`completed_show_days` / `cancelled_show_days` / `last_show_day`.

What moves them (all constants in `boardroom.gd`, easy to tune):
- **`record_show(show, overalls, crowds, injuries)`** — called by the event
  screen after a show runs. Swing = ~3 points per star above/below a typical
  show (3.0 overall, 2.5 crowd). Fans follow the crowd rating; TV counts TV
  Shows ×1.5; venues count House Shows ×1.5; sponsors count PPVs ×1.3; each
  injury costs staff 3. A show where every match fell through counts as a
  1-star disaster. Good news counts for less above 60 confidence
  (diminishing returns), so "Excellent" takes sustained great booking.
- **`record_cancellation(show_type, show_name)`** — fans/TV/venues per
  `CANCELLATION_PENALTIES` (confidence in full, reputation half); sponsors
  ~80% of the fan/TV average; board ~70% of the worst; staff −3.
- **`weekly_update()`** (every Monday, from `GameState._process_new_week()`) —
  confidence drifts 10% back toward reputation; roster confidence chases
  average wrestler **morale**; **no show for 30+ days** hurts everyone (TV most)
  and logs it; sponsors like a popular top 5; staff dislike >25% injured; the
  board follows the weighted average of everyone else and gets ±1/±2 per
  objective met/failed; reputation slowly follows confidence; history snapshot.
- **Objectives** — `get_objectives()` judges six board goals from live state
  (a show every 30 days; recent shows averaging 3★; no vacant titles; no
  cancellations in 90 days; under 15% injured; **stay in the black** — cash
  below zero fails it, a loss-making last month puts it at risk), each `met` / `at_risk` /
  `failed` / `pending`. **Job security** — `get_job_security()` → Secure /
  Stable / Under Pressure / At Risk from board confidence (≥70 / ≥50 / ≥35 / below).
- Reading helpers for screens: `get_confidence_index(id)`,
  `get_reputation_index(id)`, `get_comment(id)` (a line per tier per
  stakeholder), `get_trend(id)` (+1/0/−1).
- **Morale** now moves: winner +2 / loser −1 per match, new champion +8,
  stripped champion −8, drifts toward 60 weekly (`GameState._update_morale`), a healthy wrestler
  unbooked for 8+ weeks (`Wrestler.last_match_day`) loses 2 a week (× Talent Relations'
  `get_neglect_multiplier`), and everyone loses 2 a week while the promotion is in the red (softened by
  a Locker Room Leader - `LockerRoom.get_slump_relief_multiplier`).
- **Staff** (backstage) confidence: shows and injuries as before, plus it
  chases the average morale of your actual staff (`Staff.get_average_morale()`);
  having no staff at all costs it 2 a week.

## Finances (`FinanceState` + `Finances`)

**`FinanceState`** (`data/finance_state.gd`, `Resource`, saved) holds the
books; **`Finances`** (`simulation/finances.gd`, static) holds the rules. Money
is whole dollars and — unlike Boardroom confidence — **is shown to the player as
real numbers** (`UITheme.money()` / `money_short()`).

State: `balance` (can go negative = "in the red"), `month_income` /
`month_expenses` (this month, `{category: amount}`), `months` (last 12 closed
months: label, income/expenses by category, totals, `net`), `ledger` (last 60
transactions), `show_reports` (last 10 shows), `tv_deals` (an array — one
per network deal, capped by tier; each `{id, network, show_name, weekday,
fee_per_episode, months_remaining, next_due_day, delivered_due, delivered,
missed}`), `next_deal_id`, `sponsor_deals` (`{name, monthly_fee,
months_remaining}` each) and `notices` (deal news).
`Show.finance_report` also holds a run show's full report.

The rules (constants at the top of `finances.gd`; **`TIERS`** scales everything
by promotion tier — Global / National / Regional / Independent — and
`SHOW_TYPES` adjusts by show type):
- **`record_show(show, participants, injury_weeks, draw_bonus = 0.0, extra_production = 0.0, dark_workers = [])`** — called by the event
  screen when a show is run (before `Boardroom.record_show`, since attendance
  is decided by advance sales). **Income:** tickets (attendance × price;
  attendance = capacity × a fill of 0.20 + 0.35×card popularity + 0.30×fan
  confidence + 0.10×venue confidence), merchandise, the fee of the TV deal a TV
  Show airs under (`Show.tv_deal_id`; a TV Show with no deal earns nothing from TV),
  streaming income for a **Web Show** (`WEB_FEE_FRACTION` of the tier's TV fee,
  scaled by the card and the fans), PPV buys. **Costs:** the wrestlers' per-show
  `salary_per_show`, venue hire (capacity × per-seat), production (plus overtime, see
  `Shows`), and medical bills for new injuries.
  Returns the report dict (attendance, gate, merch, tv, web, ppv, wages, venue,
  production, medical, income, expenses, profit).
- **`record_cancellation`** — half the venue fee + 30% of production, as
  "Penalties" (called from `GameState.apply_show_cancellation_penalty`).
- **`weekly_update()`** (Mondays) — a roster **retainer**: `RETAINER_FRACTION`
  (0.2) of every wrestler's `salary_per_show`, every week, on top of per-show pay.
- **`monthly_update()`** (the 1st) — sponsors pay their monthly fee; monthly
  **overheads** are charged; deals count down and **renew or lapse** by the network's /
  sponsors' confidence (renew at ≥45; sponsors below 25 may leave early, 25%/month;
  a TV deal that lapses takes its weekly show with it — `Shows.on_deal_ended`);
  the month is closed into `months`.
- **TV deliveries (daily)** — `check_tv_deliveries()`, called by `Shows.daily_update()`:
  every TV deal is one weekly episode on its `weekday`; `next_due_day` is the date of the
  next one the network expects. Once that date has passed without the episode being run
  (`delivered_due != next_due_day`) the network **docks half the fee**
  (`MISSED_EPISODE_DOCK`, category Penalties), counts a `missed` and moves `next_due_day` on a
  week. If nothing was even on the calendar for that night (e.g. you ended the series) the
  network's confidence takes an extra hit as well.
- **Deals** — `generate_tv_offers()` / `generate_sponsor_offers()` (three
  offers; terms scale 0.6×–1.4× with the stakeholder's confidence; TV offers are
  weekly slots on three different nights, none on a night you already have a deal
  for, and none at all when the slots are full), `sign_tv_deal(offer)` (needs a
  free slot — `get_tv_slots()`, `TIERS[..]["tv_slots"]`: Global 3, National 2,
  Regional 1, Independent 0 — and an unused night; it gives the deal an id and starts its
  weekly series) and `sign_sponsor(offer)` (limited by `get_sponsor_slots()`, per tier).
  New games start with one TV deal and sponsors suited to the tier (Independent: no TV
  deal, one sponsor — it runs Web Shows and weekly House Shows instead).
  `get_tv_deal(id)` finds a deal, `has_free_tv_slot()`, `get_deal_day_text(deal)`.
- Helpers for screens: `get_weekly_payroll()`, `get_monthly_fixed_costs()`,
  `get_monthly_guaranteed_income()`, `get_last_month_net()`,
  `get_income_this_month()`, `get_expenses_this_month()`, `get_capacity()`.
- **Balance (calibrated with a simulated year):** a full schedule (weekly TV,
  fortnightly house show, monthly PPV) earns roughly 15–23% margin at the top
  three tiers; TV-only is about break-even; no shows at all bleeds cash;
  Independents are hard mode until they land a TV deal and sponsors.
- **Board tie-in:** the "stay in the black" objective; being in the red also
  costs sponsor confidence each week. Sponsor and TV confidence decide deal
  renewals and the quality of new offers.

## Staff (`StaffMember`, `StaffState`, `Staff`)

**`StaffMember`** (`data/staff_member.gd`, `Resource`): `staff_name`, `role`
(one of `Staff.ROLE_NAMES`), `age`, `nationality`, `ability` (0–100, shown as
stars — derived from the profile, see below), `attributes` (Dictionary: attribute key →
0–100), `personality`, `specialty` (Head Trainers / Development Coaches: their best style),
`salary_per_month`, `contract_months_remaining`, `morale`, `months_in_role` and a
hidden `loyalty` (30–80). `get_effective_ability()` = ability × a morale factor
(0.7 + 0.3 × morale/100, softened by the person's **Discipline**: at Discipline 100 low
morale only costs half as much) × a **settling** factor (a new hire works at 85% rising
to 100% over their first 3 months — up to 10 points better if **Adaptable**). **`StaffState`**
(`data/staff_state.gd`, saved): `staff` (employed), `market` (candidates,
refreshed monthly) and a `log` of staff news (last 15). **`Staff`**
(`simulation/staff.gd`, static) holds the rules and **`StaffProfile`**
(`simulation/staff_profile.gd`, static) the attribute catalogue. Everything is tunable
constants at the top of those files.

- **The profile (`StaffProfile`)** — 27 attributes in four groups, like a Football Manager
  staff profile (all 0–100, shown as bars on the staff profile screen):
  **Coaching** — the six wrestling styles (Brawling, Technical, Submission, High Flying,
  Hardcore, Powerhouse), Ring Psychology, Fitness, Promos & Character, Working with
  Youngsters, Working with Veterans; **Scouting** — Judging Ability, Judging Potential;
  **Mental** — Adaptability, Determination, Discipline, Motivating, People Management;
  **Knowledge** — Wrestling Knowledge, Physiotherapy, Sports Science, Creativity,
  Presentation, Officiating, Negotiating, Financial Acumen, Marketing. `ROLE_KEYS` says
  which attributes each role is judged on (weights; `"styles"` = all six styles together):
  a person's **`ability` is the weighted average of their role's attributes**
  (`compute_ability`), so the stars in the tables always reflect what they're for.
  `generate(role, target)` builds a profile: the role's attributes around the target ±9,
  everything else low (10–42; Mental 28–68), coaches specialise (one or two best styles
  +8…20, the rest weaker) and lean towards youngsters or veterans. Staff made by hand
  (tests) have an empty `attributes` and everything falls back to `ability`.
  **Where the extra attributes matter** (beyond feeding `ability`): style skills decide
  which style a Head Trainer develops (`Staff.pick_style`, weight = (level + 10)², and a
  style they know badly is only developed 60–100% of the time); Working with
  Youngsters / Veterans scales a coach's rolls by wrestler age (`Staff.get_age_fit`, ×0.75
  to ×1.25; youngsters < 25, veterans ≥ 32); **Motivating** raises wrestlers' drive
  (`get_motivation_factor`, ×0.9–1.1); **Discipline** and **Adaptability** as above;
  **Determination** cuts the morale lost while the promotion is in the red (up to 40%);
  **Judging Ability / Judging Potential** decide how accurate scouting reports are
  (see **Free Agency**). **Personalities** (`PERSONALITIES`): *Professional* (half the
  morale loss in the red), *Ambitious* (asks +10% on renewal, not +5%), *Loyal* (renews
  even at morale 35+, not 50+), *Volatile* (morale swings ±3 weekly), *Laid-back*
  (baseline morale +8).
- **Groups** — `Staff.ROLE_GROUPS` (In the Ring, Creative, Talent Development, Support,
  Business); `get_group(role)`. The Staff screen groups departments and both tables
  under these headings.
- **Seventeen roles** (the Head Booker since phase 51 - see below) (`Staff.ROLE_NAMES` / `ROLE_INFO` / `describe_effect`). A
  department's *strength* (0–1.3) = its members' effective abilities, best ×1.0,
  second ×0.4, third ×0.2, ÷100 (effects use it capped at 1). Effects (all
  neutral with no staff; the getter is in brackets):
  - *In the ring* — **Road Agent**: +up to 8 points (~0.4★) of match quality
    (`get_match_quality_bonus`). **Referee**: the "good night / bad night" swing
    is up to 30% narrower (`get_swing_multiplier`) and injury chance ×0.9.
    **Announcer** (was "Commentator"): +up to 6 points (~0.3★) of crowd reaction
    (`get_crowd_bonus`).
  - *Creative* — **Head Booker** (phase 51, wired in phase 53): the patience a wrestler needs to swallow an upset
    no storyline has built is ×1.0 down to ×0.7 (`get_upset_penalty_multiplier`, via `Resistance.get_upset_multiplier`),
    and one extra storyline pitch a week (`get_extra_weekly_pitches`, in `Storylines.get_pitches`). **Writer**: popularity a wrestler *gains* from a match ×1.4
    (`get_popularity_gain_multiplier`, used in `MatchEngine._apply_match_consequences`;
    losses are not softened) and up to +1 fan confidence a week
    (`get_weekly_fan_engagement`, in `Boardroom.weekly_update`). **Production
    Manager**: up to +0.3★ added to how a show is rated by TV, venues, sponsors
    and the board (`get_presentation_bonus`, in `Boardroom.record_show`; the stored
    show rating is the raw one). **Manager**: assigned to ONE wrestler via
    `Wrestler.manager_name` (matched by `staff_name`), up to +15 draw points for
    that wrestler (`get_manager_draw_bonus`).
  - *Developing talent* — **Head Trainer**, **Strength Coach**, **Promo Coach** and **Development Coach** (see below; the Development Coach multiplies how fast academy trainees develop, up to ×1.6 - `get_development_multiplier`, used in `Development.weekly_update` - and boosts roster wrestlers under 25 who still have 5+ points of room to grow, up to ×1.3 - `get_youth_boost`). The Strength Coach also adds up to +2 condition recovered per
    day (`get_condition_recovery_bonus`, `GameState._recover_condition`).
  - *Support* — **Physio**: injury chance ×0.65 (× the referee's 0.9), 50% weekly
    chance of healing a week early, medical bills ×0.6. **Talent Relations**:
    each week a wrestler below neutral morale gets +2 with chance
    strength × 0.5 (`get_morale_boost_chance`), and the morale lost by being left
    off shows for 8+ weeks is up to halved (`get_neglect_multiplier`) — both in
    `GameState._update_morale`. **Scout**: see **Free Agency** below
    (`get_scouting_strength`).
  - *Interviewer* (Creative) — up to +10 points on **Promo** and **Interview**
    segments (`get_segment_bonus`). **Writer** additionally: up to +8 points on every
    segment, +2 storyline slots (`get_storyline_slot_bonus`), heat decays up to 40%
    slower (`get_heat_decay_multiplier`), and 1-4 weekly storyline pitches
    (`Storylines.get_pitches`; the Head Booker adds one more, and pitches alone with no Writer).
  - *Business* — **Marketing Manager**: merchandise ×1.5, sponsor offers ×1.2.
    **Accountant**: overheads ×0.85, production ×0.92.
  Other hooks: `MatchEngine` (quality, swing, crowd, draw, injury chance),
  `Finances` (merch, production, medical, overheads, sponsor offers),
  `GameState._process_new_week` (physio healing).
- **Development: three coaching tracks** (`Staff._train_roster`, each week, each
  healthy wrestler, each track rolled separately): chance
  `(0.004 + 0.045 × that department's strength) × age factor (<25: 1.4, <30: 1.0,
  <35: 0.5, else 0.15) × determination factor` to gain +1 in one attribute, further scaled by the
  coaches' Motivating (`get_motivation_factor`, ×0.9–1.1), the best coach's fit with the wrestler's age
  (`get_age_fit`, ×0.75–1.25), the Development Coach's youth boost, the wrestler's Training focus and
  intensity (`Training.get_chance_multiplier` / `get_track_multiplier`), a mentor
  (`Mentorship.get_training_bonus`) and, since phase 51, a one-on-one coach (×1.5 on that coach's roll).
  Training needs `Training.can_train(w)` (not injured, resting or worn out).
  **Head Trainer**: half the time (only while overall ability is below potential)
  a **style** stat — favouring the styles the Head Trainer knows best (see above) — else a
  ring-psychology attribute (teamwork, work rate, vision, selling, anticipation,
  concentration, composure, decisions). **Strength Coach**: a physical attribute
  (strength, stamina, fitness, balance, aerial ability, speed, agility,
  resilience). **Promo Coach**: charisma, mic skills, star power, flair or
  leadership. With no coach in an area, wrestlers there barely improve.
  Veterans (36+) may lose a point of speed/agility/balance/fitness/stamina
  (2%/week, up to halved by a good Head Trainer or Strength Coach). Head Trainer
  and Promo Coach gains are logged to Staff News. **Manager** and the other
  non-coaching roles don't train anyone.
- **Capacity** (2026-10-11, nothing saved - worked out from the workload): `Staff.ROLE_CAPACITY` per role ({"per", "every", "offset",
  "base" (int or per tier), "tiers", "tier"} - see ARCHITECTURE.md "Staff screen rework, part 2"), `UNDERSTAFFED_FLOOR` 0.6,
  `OVER_CAPACITY_WEIGHT` 0.1, `OVERSTAFF_GRUMBLE` 2, `OVERSTAFF_MAX_HIT` 3. A soft cap under the slots below, which stay the ceiling.
  Since 2026-10-12 show and TV roles' "every" is 1.5 (was 1.0), and `Staff.capacity_enabled` (static, true) switches it all off for
  balance tests. Morale: `LockerRoom.DEBT_MORALE_FLOOR` 40 - the weekly "losing money" hit stops there (nothing new is saved).
- **Tiers** (`Staff.TIERS`): base pay, typical ability, staff slots (Global 28,
  National 18, Regional 11, Independent 6) and the starting crew (Global 23 — including
  two of several roles and two Development Coaches —, National 12 incl. one Development
  Coach, Regional 5: Road Agent, Referee, Production Manager, Head Trainer, Physio;
  Independent 2: Road Agent, Referee). `quote_salary(ability, role, tier)` = tier pay ×
  role factor × (0.4 + 1.8 × (ability/100)²).
- **Hiring** — `hire(candidate, salary = -1, months = 12)` (needs a free slot; costs a month's salary
  as a signing fee; the terms come from a **negotiation** - see **People over time**),
  `release(member)` (2 months' severance, or fewer if the contract is shorter; clears any wrestler
  they managed; the rest of the crew lose morale and `Boardroom` staff confidence falls in proportion to
  their ability; they go back on the job market remembering it), `renew(member, salary = -1,
  months = 12)` (+5 morale, +4 opinion), `retire_member(member)`.
- **Ageing** — staff have `birth_month` and `age`; `Lifecycle.monthly_update` calls
  `Aging.staff_birthday` (a point or two of experience a year while under 50, only
  adaptability/determination/fitness slipping after 58; `ability` is recomputed) and from 62 they may
  retire (`Aging.staff_retirement_chance`, certain at 72). New fields: `opinion_of_you`,
  `no_deal_until_day`, `former_wrestler`, `career_note`.
- **Retired wrestlers as staff** — `Staff.offer_retired_wrestler(w)` (called from `Lifecycle.retire`,
  ~35% of retirees) puts `make_from_wrestler(w)` on the job market: the role suits what they were good
  at (a technical wizard -> Head Trainer, a great talker -> Manager/Promo Coach/Interviewer ...), a
  coach knows the styles they mastered, and `former_wrestler` / `career_note` ("Former champion")
  are set.
- **Weekly** (`weekly_update`): staff morale settles to each person's baseline
  (40 + loyalty × 0.4, +8 if Laid-back) and drops about 2/week if the promotion is in the red
  (less for Determined people and Professionals; Volatile people also swing ±3); then
  training/ageing runs. **Monthly** (`monthly_update`, before
  `Finances.monthly_update`): salaries are paid as the "Staff" expense; contracts
  tick down and at zero **the person leaves** (nobody is re-signed for you: renew them first; warnings
  in the Inbox at 3, 2 and 1 months). They go back on the job market, on good terms if their morale was
  fine (50+, 35+ for Loyal people) and sourly if not (opinion +5 / -8); every member's
  `months_in_role` goes up; six candidates leave the market and it refills to 24, always with
  every role represented (quality follows the tier and board confidence).
- **Finances** — overheads were lowered when staff salaries became a separate
  expense; `get_monthly_fixed_costs()` includes staff payroll. With the bigger
  starting crews a full schedule still earns roughly 23–25% (Global/National),
  14–19% (Regional) and about break-even (Independent).

## 1-on-1 Coaching & Head Booker (Phase 51, save v36)
- **1-on-1 Coaching**: Coaches can take up to two individual wrestlers under `assigned_wrestlers`, providing a 1.5x training multiplier to matching styles and mental attributes.
  `StaffMember.assigned_wrestlers` (`Array[String]`, wrestler names; an ordinary `@export`, so no version bump), `COACHING_ROLES`, `MAX_TRAINEES` (2) and `can_assign_wrestler()`. `Staff.assign_wrestler` / `check_assign_wrestler` / `unassign_wrestler` (healthy roster wrestlers only; at most one one-on-one coach per department per wrestler). In `_train_roster`, `get_one_on_one_multiplier(w, track)` multiplies the matching roll's chance by `ONE_ON_ONE_MULTIPLIER` (1.5) - `ONE_ON_ONE_TRACKS`: Head Trainer and Development Coach the ring-skill/psychology roll, Strength Coach the physical roll, Promo Coach the character roll. Each month (`monthly_update`) the wrestler's bond with the coach rises by `ONE_ON_ONE_BOND` (2) up to `Relationships.CLOSE`. Trainees who leave the roster are pruned weekly and monthly; a coach who leaves (`_remove`) drops their list. Managed on the staff profile ("One-on-One Coaching" card, "Assign Worker (1-on-1)" picker, "Unassign").
- **Head Booker Role**: Creative department role (`Staff.ROLE_NAMES`) that softens the locker room's resistance to unbuilt upsets and adds creative pitch volume (both wired in phase 53 - see below). Laying out cards and advising at the staff meeting aren't built.
  Judged on Creativity 0.35, Wrestling Knowledge 0.3, Ring Psychology 0.2, People Management 0.15 - since phase 53 an ordinary `StaffProfile.ROLE_KEYS` entry, so the phase 51 workaround is gone (no `ROLE_INFO["Head Booker"]["keys"]`, no ability recompute in `Staff.weekly_update`). `Staff.get_role_keys` / `is_judged_on` / `compute_ability` / `get_summary` remain as thin wrappers over `StaffProfile`. Salary factor 1.1. Getters: `get_upset_penalty_multiplier()` (1.0 down to 0.7, called by `Resistance.get_upset_multiplier`) and `get_extra_weekly_pitches()` (1 with one hired, added by `Storylines.get_pitches`). The Creative tab shows a Head Booker card, with "No Head Booker hired — creative suggestions and match pacing receive no staff bonus." when vacant.
- **Internal Hiring**: `Staff.hire_from_roster` allows retiring or veteran wrestlers to transition directly into backstage staff roles while preserving loyalty and tenure.
  `hire_from_roster(w, role) -> StaffMember` (null if `check_hire_from_roster` fails: not on the roster, no free slot, name clash): `make_from_wrestler(w, role)` (the role is now optional - `_role_scores` / `get_best_role_for` suggest one from `INTERNAL_HIRE_ROLES`), `FreeAgency.remove_from_roster` (titles vacated, matches cancelled), then the wrestler is marked retired and filed in `GameState.alumni`. Kept: tenure (`signed_total_days` = today - their tenure), `opinion_of_you`, `company_opinion`, and bonds (stored on the other wrestlers under the same name, which is now a staff name). No signing fee; 12-month deal at the going rate. Offered from the Staff screen ("Offer a wrestler a backstage job").

## Save / Load

Saves are Godot `Resource` files written by `ResourceSaver`, one per **slot**,
in the per-user folder `user://saves/` (on Windows:
`%APPDATA%\Godot\app_userdata\Wrestling Manager\saves\`). No UI code is
involved in the data layer:

- **`SaveGame`** (`data/save_game.gd`, `Resource`) — the save file's contents:
  `save_version` (**now 38** since phase 74 - `Wrestler.body_health`; 37 from phase 55; it must equal `SaveGame.CURRENT_VERSION` — saves from any
  other version are treated as unreadable, there is deliberately **no migration
  code**, so changing the layout just means bumping the number), `saved_at`,
  `player_profile`, `promotion`, `boardroom`, `finances`, `staff_state`,
  `free_agents`, `other_wrestlers`, `alumni`, `awards_history`, `awards_state` (phase 28), `gimmick_trends`, `storylines`, `factions`, `inbox`, `inbox_state`, `trainees`, `prospects`, the date,  and the `roster` / `titles` / `events` / `show_series` arrays, `region_reputation`, `brands` / `brand_state`, `rivals` / `ratings_history` / `rival_state`, `internet` / `internet_state` / `incidents`, `discipline_incidents` / `discipline_state` / `locker_room_leader` (phase 25), `hall_of_fame` / `hall_state` / `media` / `media_state` (phase 15) and `tournaments` / `selected_tournament` (phase 55, v37). Nested `Wrestler` / `Title` /
  `Show` / `TitleReign` / `WrestlingMove` resources are saved automatically
  because all their fields are `@export` (**a field that isn't `@export` is
  NOT saved** — remember that when adding fields to any data class). Shared
  objects stay shared: a `TitleReign` in both `Title.history` and a wrestler's
  `title_reigns` is saved once and is still one object after loading.
  `Show.matches` (`Array[Dictionary]`) round-trips fine, including the
  multi-line result text.
- **`SaveManager`** (`data/save_manager.gd`, static functions) — slots are
  `QUICK_SLOT` (`"quicksave"`), `AUTOSAVE_SLOT` (`"autosave"`) and `"slot_1"` to `"slot_5"`
  (`MANUAL_SLOT_COUNT`, `get_manual_slots()`, `get_slot_label()`). `save_to_slot()`
  (writes a temp file, then swaps it in, so a failed save can't destroy the
  old one), `peek_slot()` (read a slot without applying it — null if
  empty/unreadable/wrong version), `load_from_slot()`, `has_save()`, `has_any_save()`,
  `get_latest_slot()` (newest save by `saved_at` — the Continue button).
  Loads use `CACHE_MODE_IGNORE` so a re-read always hits the disk.
  Since 2026-10-11 a slot is `<slot>.res` (`SAVE_EXTENSION`), written with `ResourceSaver.FLAG_COMPRESS` - Godot's compressed binary
  format: a two-year Global game went from an 8.1 MB text `.tres` loading in 1.2 s to 2.0 MB loading in 0.25 s (with the archiving and
  inbox trim below). `get_slot_path` falls back to an older `<slot>.tres`; `save_to_slot` deletes it once the `.res` is in place.
- **Keeping saves small (2026-10-11):** `Shows.archive_old_shows` (monthly) condenses a completed show older than
  `Shows.REPORT_DETAIL_DAYS` (120): its report drops `ARCHIVED_REPORT_KEYS` (curve, pacing, narrative, fan_reactions, standouts) and gains
  `"archived": true`; its matches drop `"wear_summary"`. `Inbox.trim_old_messages` (monthly) keeps at most `Inbox.MESSAGES_KEPT` (1,500),
  the oldest read messages going first. The world talent market's size is the game's choice (`PlayerProfile.talent_market_size`, a key
  of `TalentMarket.WORLD_SIZES`: Small 1,000 / Regular 2,900 / Large 4,000 / Massive 6,000 records - a new game's save about 0.27 /
  0.52 / 0.66 / 0.92 MB, a month's turnover 39 / 109 / 157 / 259 ms); `get_target` scales each territory's 100-300 by `get_size_factor`.
- **Adding new saved data:** give it an `@export` field on `SaveGame`, copy it
  in `GameState.create_save()` and out in `GameState.load_from_save()`. Then bump `SaveGame.CURRENT_VERSION` — older saves are simply refused (there is no migration code by design).
- **Security note:** a `.tres` save can embed scripts, so only load save files
  you trust — fine for your own saves, worth remembering if saves are ever
  shared between players. (A JSON format would avoid this if that becomes a
  feature.)
