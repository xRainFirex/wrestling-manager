# Data Models: People: contracts, lifecycle, relationships, gimmicks, free agency

## People over time: contracts, lifecycle, families, promises, requests and the booker's career

Six static logic classes in `simulation/` (no UI) plus data fields on `Wrestler`, `StaffMember` and
`PlayerProfile`. Wrestlers never vanish until they retire; staff and wrestlers are signed on
negotiated terms; and how you treat people is remembered.

### Contracts (`Contracts`)
- **Units**: wrestlers are signed for **years** (1-5, stored as `contract_weeks_remaining`), staff for
  **months** (`STAFF_MONTH_OPTIONS`: 3, 6, 12, 18, 24, 36). `describe_weeks(weeks)` ("2 years 3 months")
  and `describe_weeks_short` ("2y 3m") for display.
- **What they're worth**: `get_market_wage(w)` = (100 + 8 × ability + 6 × popularity) × the promotion's
  `salary_multiplier`. `set_starting_deal(w)` gives a new-game wrestler 85-115% of that and 16-156 weeks left.
- **Negotiation** (rules; UI is `ContractPopup`): `get_ask(w, years)` is the price per show they open with;
  `get_floor(w, years)` (a little under, more flexible the better they think of you) is what they will take.
  The ask rises when their opinion of you or morale is low or the talent market's opinion of your
  promotion (`Boardroom` "roster" reputation) is poor, and depends on length: a veteran (32+) gives a
  discount for security, a rising star (under 28, room to grow) charges more for a long deal.
  `evaluate(w, salary, years, promise_kind)` returns `{"result": "accept" | "counter" | "reject" |
  "refuse", "message", "ask", "floor", "counter"}`: at/above the ask = accept; between floor and ask =
  accept grudgingly; up to 10% under the floor = a counter-offer; below = insulted. **Three failed
  offers** (`MAX_ROUNDS`) and `break_down_talks` locks them out for a while (`no_deal_until_day`, opinion -5) - since
  phase 40 the length depends on how close the last offer came and who they are, and the player only ever sees a mood,
  never the date (see **Tryout prestige, negotiation cooldowns and hair** below).
  A **promise** takes 4-10% off (`PROMISE_DISCOUNT`). `get_refusal(w)` explains why they won't talk
  (broken talks, opinion of you < 20, opinion of the company < 12 - `REFUSE_BELOW_COMPANY_OPINION` -, or on your roster with morale < 12). Staff have the same shape:
  `get_staff_ask/floor`, `evaluate_staff`, `get_staff_refusal`. `renew_wrestler(w, salary, years,
  promise)` applies a new deal (morale +6, opinion +4).
- **Opinion** (`opinion_of_you`, 0-100, 50 neutral, shown only as `get_opinion_word`: Hostile /
  Sour / Neutral / Warm / Devoted) is each person's memory of you. It falls when you release them
  (by `opinion_drop`), break a promise or ignore a request, and rises when you keep a promise,
  sign or renew them, or sign a relative. Each month it drifts 1-2 points towards 50 for people who
  don't work for you, and +1 / -1 on your roster for happy / miserable wrestlers.
- **Influence** (`get_influence(w)`, 0-100; words Nobody / Minor name / Established / Star / Icon):
  45% popularity, 15% star power, 10% leadership, 15% ability, + veteran presence, + a champion bonus
  from the belts' prestige.
- **Releasing hurts in proportion to influence**: `get_release_impact(w)` returns severance,
  `locker_room` (morale lost by everyone else: 1 + influence/12), `talent_rep` (points off the "roster"
  stakeholder's confidence: influence/10, via `Boardroom.record_hit`), `fans` (from popularity above 55),
  `relatives`, `opinion_drop` (25 + influence/4) and a `level` (Low / Moderate / High / Severe).
  All are cut to 30% if the deal has 4 weeks or less left. `apply_release_impact` applies them and
  `Families.on_relative_released` upsets relatives. The wrestler's confirm dialog shows the level.
  Staff: `get_staff_release_impact` (crew morale, "staff" confidence, opinion; scaled by ability).
- **Expiry**: `weekly_update` warns at 12, 8, 4 and 1 week left (Inbox "Talent", once per mark) and when a
  deal reaches 0 the wrestler **leaves** (`expire`: `remove_from_roster` + `add_to_pool`, no severance,
  opinion +5 if morale ≥ 60 else -5). Staff likewise leave at 0 months and return to the job market.

### Ageing and retirement (`Aging`, `Lifecycle`)
- **Birthdays**: every wrestler and staff member has `birth_month`. On the 1st of that month
  `Lifecycle.monthly_update` runs `Aging.birthday(w, protection)`: age +1 and a year of change. Up to 25:
  physical attributes and (below potential) styles grow. 26-30: the prime. 31-34: physical decline starts
  (speed, agility, balance, aerial, stamina, fitness, resilience; then high-flying / hardcore /
  powerhouse / brawling). 35-39 steady decline (technical and submission last); 40+ steep. Ring
  psychology keeps improving to 38. Potential shrinks after 28 and is at most ability + 2 from 33.
  A good Head Trainer / Strength Coach (`protection` 0-1) cuts the decline chance by up to 40% for
  wrestlers on your roster. (The old weekly decline in `Staff._train_roster` was removed.)
- **Retirement**: at each birthday from 35 (`retirement_chance`: 3% × (age - 33), halved at ability 70+,
  certain at 50). On your roster the wrestler announces it and retires **45 days later**
  (`retire_on_day`); elsewhere they retire at once. `MatchEngine._roll_for_injury`: 6% of injuries are
  **serious** (12-40 weeks, `serious_injuries` +1) and each may be career-ending
  (`Aging.career_ending_chance`: 10% + 2% per year over 28 + 5% per earlier serious injury, max 60%): that
  sets `retire_on_day` to tomorrow. Small names not working for you may give up earlier
  (`washout_chance`, 12% a birthday from 26 if popularity < 30, ability < 45).
- **`Lifecycle.retire(w, reason)`**: from the roster (`remove_from_roster(w, "retired")` vacates titles,
  cancels matches ...), the pool, elsewhere or the academy; sets `retired`, `retired_on`,
  `retirement_reason`; **notable ones** (`ever_yours`, popularity ≥ 55 or any title reign) go to
  `GameState.alumni` (max 400), everyone else vanishes; ~35% become staff candidates (see **Staff**);
  and you get an Inbox message with an `alumni:Name` link. The **Alumni** screen lists them and the
  wrestler profile shows "Retired".
- **Other promotions**: `Lifecycle.sign_elsewhere(w)` puts a wrestler in `GameState.other_wrestlers` with
  an `employer` from `RIVALS` for 20-90 weeks; each month `_elsewhere_contracts` counts them down
  and at 0 70% return to the free-agent pool (an Inbox note for stars) and 30% re-sign. This keeps
  the world's population steady (about 150 wrestlers elsewhere after a few years).

### Families (`Families`)
`Wrestler.family` holds `{"relation", "name"}`, kept symmetric by `link(a, relation, b)` (`INVERSE`
maps Father <-> Son/Daughter, Brother <-> Brother/Sister ...). Relatives share a surname
(`share_surname`) and can be anywhere (`where_is`). A new game starts with legends who retired
(alumni aged 50-68 with a record and title reigns; ~60% have a child on the roster who starts a
little more over), brothers on the roster and a free agent related to an employee. Fresh talent is
10% a child and 8% a brother of someone in the game. Family pairs on the roster become the first
starting tag teams (`get_roster_pairs`). Releasing someone hurts their relatives; signing one pleases them.

### Promises (`Promises`)
A promise is `{"kind", "text", "made_day", "deadline_day", "status" ("open" / "kept" / "broken"),
"baseline_matches", "baseline_reigns", "target"}` on `Wrestler.promises`. Kinds (`KINDS`, all
checkable): `title_shot` (booked in a title match within 12 weeks), `main_event` (the last match of a
show within 12 weeks), `title` (win a belt within 26 weeks), `work` (6 matches within 12 weeks), `sign`
(a named person on the roster within 8 weeks). `weekly_update` keeps (morale +12, opinion +10) or
breaks (morale -20, opinion -22, everyone else -1, an Inbox message) each one.

### Requests (`Requests`)
At most one new request a week, as an Inbox message whose `message["request"]` holds `{"kind",
"wrestler", "target", "status", "expires_day"}`. Kinds: `raise` (worth ≥ 1.3× their wage, morale ≤ 75),
`leave` (morale < 25, or a star at a Regional/Independent promotion), `sign` (a relative is a free
agent). Answers: `refuse` (morale/opinion hit), `grant_release` (no severance, they sign elsewhere),
`convince(message, kind)` (a 20% raise or a promise; the chance rises with morale and opinion),
or negotiate (`ContractPopup`). Unanswered requests expire after 45 days as a refusal; nobody asks
again for 60 days (`next_request_day`). The Inbox marks open ones "(!)" and shows a Respond button
(`RequestPopup`). Since phase 50 there are also **creative demands** (`demand_feud`, `demand_push`, at most one a month) - kept on
`message["demand"]` and answered on the Storylines screen, see **Wrestler Agendas & Storyline Card Scheduling**.

### The booker's career (`Career`)
- **Contract**: `PlayerProfile.contract_months_remaining` (36 at the start) counts down monthly and the
  pay (`TIER_PAY` × the board's offer) is paid by the owners, not by the promotion. At 6 months
  the board writes to you; at 0 `decision_pending()` is true and `MainLayout` opens the
  `BoardOfferPopup`. `get_offer()` depends on board confidence: Excellent 60 months at +35%, High 48
  at +20%, Average 24 at +5%, Below Average 12 at -10%, Low 6 months on **probation** at -30% (and if
  you are already on probation: **dismissed**). `ask_for_more` (one try, +10%), `accept_offer`, or
  resign; dismissal / resignation (`end_career`) sets `dismissed` and returns to the main menu.
- **Record and journal**: `on_show_run` (called from `Boardroom.record_show`), `on_signed`,
  `on_released`, `on_staff_hired`, `on_title_change` (from `Title.award_to`), `on_storyline_finished`,
  `on_retired`; `journal(text)` and once-only milestones (shows 1, 10, 25 ..., cash passing $100k ...
  $25M, board Excellent).
- **Performance** (`get_performance()`): six ratings drawn from live data (show quality, fan appeal,
  financial control, talent relations, star making, board trust) and `get_standing_word()` (Unknown /
  Rising Booker / Respected / Renowned / Legendary).
- **Awards** (`yearly_awards(year)`, every 1 January): Show and Match of the Year from
  the shows run, and Booker of the Year for you (6+ shows averaging 3.3+ with the board at 60+). Since phase 28
  **Wrestler of the Year** and **Rising Star of the Year** are your call - a shortlist and a ceremony on the Profile
  screen (see **The interactive awards ceremony** below). Kept in
  `GameState.awards_history`; yours also in `PlayerProfile.awards`.

## Relationships and gimmicks (`Relationships`, `Gimmicks`)

Two static logic classes in `simulation/` (no UI) with data on `Wrestler` and `GameState.gimmick_trends`.
Screens: the **Locker Room** (Personnel -> Locker Room), the wrestler profile's **Gimmick** and **Friends
and Enemies** cards, and `GimmickPopup`.

### Relationships (`Relationships`)
- **Bonds**: `Wrestler.relationships` = `{"Other Name": {"v": -100..100, "why": String, "day": int,
  "med": int}}`. For two wrestlers the bond is stored on **both** sides (`set_bond`); a wrestler can also hold
  a one-sided bond with a **staff member** they are fond of or clash with (`_store`). Any non-zero bond is
  kept, at most `MAX_PER_WRESTLER` (6) per wrestler - the weakest are forgotten first. Levels: +60 close
  friends, +25 friends, -25 dislike each other, -60 (`ENEMY`) bitter enemies (`get_word`, `get_tier_color`).
  Read with `get_bond`, `get_bonds`, `get_roster_pairs` (every notable pair on your roster).
- **Refusing**: bitter enemies **refuse to work together**. `get_refusal(names)` is checked by
  `MatchTypes.validate` (any two people in the match), `Factions.check_can_create` / `can_add_member` and
  `Storylines.check_can_start` (two-person kinds). The one exception: people already working a feud,
  Betrayal or title-chase storyline together (`Rivalries._find_storyline`) are professionals about it. If a
  bond falls to the refusal level while a match is booked, `_became_enemies` cancels their booked matches
  together, cuts a shared group's chemistry by 12 and posts an Inbox message (Roster).
- **In the ring**: `get_side_bonus` (teammates: friends up to +3 quality points, enemies teaming up down to -8;
  added in `MatchEngine._quality_for_sides`), `get_tension` (opponents who dislike each other: down to -6
  quality) and `get_injury_multiplier` (x1.0-1.25 for dislike, x0.9 for friends), all applied in
  `MatchEngine.book`. `describe_match(sides)` gives the match builder its hints.
- **How bonds change** (`on_match`, called at the end of `MatchEngine.book`; skipped for matches of more than 6
  people): a match rated 3.5+ stars builds respect (+1 for partners, +2/+3 for opponents), under 2 stars sours
  it (-1); an injured wrestler blames an opponent they don't like 30% of the time (-10); a star made to lose
  to someone much lower in standing resents it (-8). `on_betrayal` (a Betrayal turn) makes them enemies
  (-80). `weekly_update`: teammates and stablemates grow closer (+1 a week, up to close friends), bad feeling
  heals (35% of weeks, up to 75% with a great Talent Relations department), friends who don't work together
  drift apart, and a wrestler fond of a staff member is a little happier (a clash: a little less).
  `monthly_update`: up to two backstage arguments (more likely between tense, low-morale, aggressive or
  opposite-alignment wrestlers: -10 to -25), moments of bonding in groups, and bonds with people who
  no longer exist are forgotten.
- **Sitting them down** (`mediate(a, b)`, once per 30 days per pair, both on the roster and disliking each
  other): `get_mediate_chance` = 0.4 + up to 0.3 (Talent Relations) + 0.15 (same group) - how deep the feeling
  is; success +20 (morale +2 each), failure -4 (morale -2 each).
- **People coming and going**: releasing someone upsets their friends on the roster (morale, opinion of you)
  and pleases their enemies (`on_released`, from `Contracts.apply_release_impact`); signing them cheers their
  friends (`on_signed`); releasing a staff member upsets the wrestlers fond of them (`on_staff_released`); a
  **Manager** a wrestler is close to boosts their draw more (`get_manager_factor`, x0.7-x1.3, used by
  `Staff.get_manager_draw_bonus`).
- **A new game** (`create_starting`, after the roster, families and groups exist): family (75% close, 15%
  estranged), teammates (30-60), friends (about 0.6 pairs per wrestler, mostly same alignment and age),
  grudges (a fifth of the roster's size, at least 3, none within a group, and roughly one pair per 20
  wrestlers who refuse to work together), a few free agents the roster is fond of (fuel for **sign my
  friend** requests) and some staff who get on with, or clash with, a wrestler.

### Gimmicks (`Gimmicks`)
- **Catalogue** (`CATALOGUE`, 37 entries incl. `"None"` - 20 originally, 17 added in phase 26): each has a blurb, a preferred `side` ("Face", "Heel",
  "Either", or - three of the phase-26 ones - "Tweener"), weighted `needs` (attributes) and optional `age_min/age_max`, `weight_min/weight_max`,
  `nationality`. `get_fit(w, gimmick)` (0-100) = the weighted attributes stretched around 48, minus 22 for the
  wrong alignment (6 when either the wrestler or the gimmick is Tweener), minus for age and build, +/-8 for nationality. `"None"` is always 50.
  Words: Poor / Weak / Decent / Good / Perfect (`get_fit_word`).
- **Three separate ideas** per wrestler: **fit** (computed), **fans** (`gimmick_over`, 0-100) and **their view**
  (`gimmick_liking`, 0-100). `weekly_update` moves the fans' reaction up to 3 a week towards `get_fan_target`
  (55% fit + 35% the gimmick's current **trend** + 10, minus staleness of up to 20 after 18 months in
  the gimmick) and the wrestler's view towards `get_liking_target` (70% fit + 30% fans + 12 if it is their
  **dream** gimmick - `get_dream`: one of their three best fits, fixed for a given name). Liking < 25 costs
  2 morale a week, < 45 costs 1, 82+ adds 1; Inbox messages warn when a gimmick goes stale or the fans reject it.
- **Effects in the ring**: `get_draw_bonus` (-10..+10 points of draw in `MatchEngine._get_draw`) and
  `get_gain_multiplier` (popularity gains x0.8..x1.2 in `MatchEngine._apply_consequences`).
- **Trends**: `GameState.gimmick_trends` (gimmick -> 0-100 heat, saved) drifts every month
  (`monthly_update`: +/-6 and a pull to 50, limited to 10-95); words Cold / Cool / Warm / Hot / Red hot.
- **Changing**: `change(w, gimmick, wrestler_asked = false)` costs 3 shows' wages ("Production"), needs 90 days
  since the last change (`last_gimmick_change_day`), resets the fans to a cold start (10-45) and starts the
  wrestler's view from the new fit; morale +8 if it is their dream (or they asked), +4 if it fits much better,
  -6 if it fits much worse. `check_can_change` gives the reason it can't be done. New wrestlers get a
  suited gimmick (`initialize`, called by `WrestlerGenerator`; academy graduates on promotion).
- **Requests**: a wrestler with liking < 30 for 2+ months, whose gimmick isn't their dream, asks to change
  (`Requests.wants_new_gimmick`, kind `"gimmick"`, target = the dream): *Let them* (`grant_gimmick`, free),
  talk them out of it (raise or promise) or refuse (morale -6, opinion -4).
- **Requests: sign my friend** - the `sign` request also fires for a free agent who is a friend (bond 40+),
  not only a relative.

## Free Agency (`FreeAgency`, `GameState.free_agents`)

**Phase 99 (save v38 unchanged - defaulted exports):** `SaveGame.talent_market` / `GameState.talent_market` (Dictionary, {} on an older
save - built on first use): `{"records": [record], "next_id", "shortlist": [{"key", "employer"?, "was_free"?, "bid"?, "end_alerted"?}],
"camps": {territory: day}, "built": bool}`. A RECORD: `{"id", "seed", "territory", "nationality", "gender", "age_lo", "age_hi" (the
generation arguments), "name", "age", "height", "weight", "style" (best, a MatchEngine.STYLES key), "gimmick", "disposition", "ability"
(0-100, one decimal), "potential", "popularity", "wage", "base_wage", "arrived", "last_drop" (days), "err_ca", "err_pa" (scouting errors),
"camp" (a camp rookie)}`. Keys: "m:<id>" for a record, "w:<name>" for a Wrestler. `Wrestler.visa_until_day` (int, -1 = none) and
`Wrestler.market_id` (int, -1 = not from the market). Settings `fa_saved_views` ([{"name", "filters"}], user://settings.cfg).
`TalentMarket` constants: POOL_MIN 100 / POOL_MAX 300 (SIZE_LOW 0.5 / SIZE_HIGH 1.2), MONTHLY_DEPARTURES 0.06, RETIRE_AGE 46,
ASK_DROP_AFTER_DAYS 60 / ASK_DROP_CHANCE 0.35 / ASK_DROP 0.1 / ASK_FLOOR 0.6, TERRITORY_KNOWLEDGE 40, CAMP_KNOWLEDGE 80, REFUSE_BELOW 30,
OPPORTUNITY_BONUS 8, VISA_FEE / VISA_DAYS (14 / 28 / 35 by part of the world, +/-7), CAMP_COST by tier (+ travel), CAMP_COOLDOWN_DAYS
60, CAMP_ROOKIES 3-5, SHORTLIST_MAX 80, SOON_WEEKS 26. `Lifecycle.VERBAL_DEAL_SHARE` 0.14. View entries (`get_entries`): `{"key",
"record", "wrestler", "name", "territory", "nationality", "gender", "age", "height", "weight", "style" ("" while hidden), "gimmick",
"disposition", "ability", "potential" (Scouting.describe_rating shapes), "known", "interest", "wage", "visa", "employer", "status",
"poachable", "shortlisted", "new"}`. A market of 2,943 adds about 1.2 MB to a .tres save.

**Phase 116 (save v38 unchanged - a defaulted export and new optional deal keys):** `FinanceState.slot_offers` ([{"network", "weekday",
"from", "expires_day"}]); TV deals and offers may carry "content" ("Family" / "Standard" / "Edgy"), "live_only" (bool), "last_preempt_day"
and (an offer) "vacated_from". Finances constants: FAMILY_FINE 0.25 of the episode fee per breach, EDGY_BONUS 0.1 per hardcore match (max
EDGY_BONUS_MAX 0.3), LIVE_ONLY_CHANCE 0.25 (x2 in prime time), PREEMPT_COOLDOWN_DAYS 90, SLOT_OFFER_DAYS 60, SLOT_OFFER_FACTOR 1.1.

**Phase 115 (save v38 unchanged - defaulted exports):** `Wrestler.body_scars` ({part: ceiling}, missing = 100) and
`StaffMember.scout_focus` (a style key, "" = none). Medical.SCAR_PER_SERIOUS 8 off a zone's ceiling per serious injury, SCAR_FLOOR 60;
FreeAgency.FOCUS_BONUS 15 potential points.

**Phase 114 (save v38 unchanged - no new fields):** Requests constants JEALOUSY_GAP 10 popularity, UNDERPAID 0.6 of the market wage;
Lifecycle.CAREER_WARNING 0.3; Bidding.TRADE_PREMIUM 1.1 (the rival wants that much of its wrestler's value back), TRADED_MORALE 10.

**Phase 113 (save v38 unchanged - a defaulted export):** `StaffMember.rival_offer` ({} or {"rival", "salary", "expires_day"}). Staff
constants: reputation = ability x 0.5 + 6 a trophy (max 30) + a point a year in the business (max 20); price x(0.9 + reputation x 0.3);
BIG_NAME 75 (refuses Regional / Independent); POACH_MIN_REPUTATION 55, POACH_CHANCE 0.12 a month (deal 3 months or less, or morale under
40), POACH_DAYS 30, POACH_RAISE 1.2-1.45 x their salary.

**Phase 112 (save v38 unchanged - a defaulted export):** `Wrestler.catchphrase` (String, up to 60 characters). Gimmicks constants:
SATURATION_FREE_PER 10 (one free copy per 10 roster wrestlers, at least SATURATION_FREE_MIN 2), SATURATION_PER 3 fan target per copy past
that (max SATURATION_MAX 12); NOSTALGIA_DRIFT +1 trend a month when unused, -(count - 2) when OVEREXPOSED (3+) work it; REGION_LOVE +0.15 /
REGION_DISLIKE -0.1 crowd stars per worker, divided by sqrt(workers); CATCHPHRASE_MAX 6 x mic skills (20-100%); EVOLVE_MIN_MONTHS 6,
EVOLVE_KEEP 0.75, EVOLVE_COST 0.5 of a change. REGION_TASTES (13 territories) and CATCHPHRASES (by flavour) are data tables in the class.

**Phase 111 (save v38 unchanged - a defaulted export):** `Brand.banned_stipulations` (Array[String]). A new finish, "No Contest"
(clean false, title false, penalty 0.5, draw true, no_contest true). MatchEngine constants: NO_CONTEST_FEUD_CROWD 0.3 / NO_CONTEST_CHEAT_CROWD
0.5 crowd stars; LENGTH_SHORT 0.55 of the usual length (up to LENGTH_SHORT_MAX 0.75 quality off), LENGTH_LONG 1.7 (up to LENGTH_LONG_MAX 0.75
off, x (1 - stamina x 0.6)), LENGTH_EPIC 1.25 with LENGTH_EPIC_STAMINA 70 and LENGTH_EPIC_WORK_RATE 65 averages (+LENGTH_EPIC_BONUS 0.25).

**Phase 110 (save v38 unchanged - defaulted exports):** `Faction.standing` (0-100, default 30) and `Faction.finisher` ("" = named
lazily). Factions constants: STANDING_WIN 3 (+1 for 3.5 stars), STANDING_LOSS 2, STANDING_REST 30 (drift of 1 a week when apart), +1 a week
holding a title; draw bonus + standing x 0.03 (cap 0.12); FINISHER_CHEMISTRY 50, FINISHER_BONUS 2.0 quality points; TEAM_FINISHERS (15
names); LEADER_CHALLENGE_GAP 10 influence, LEADER_CHALLENGE_CHANCE 0.35 a month (Ambitious / Volatile members only; the leader's claim gets
chemistry / 5; a beaten challenger storms out half the time).

**Phase 109 (save v38 unchanged - a defaulted export):** `Wrestler.agenda` ({} or {"kind" "push" / "bury", "target", "since_day",
"until_day", "wins", "losses"}). Politics constants: POLITICS_MIN 60 influence, AGENDA_CHANCE 0.2 a month (x PERSONALITY_POLITICS:
Ambitious 1.5, Volatile 1.2, Loyal 1.0, Laid-back 0.6, Professional 0.5), AGENDA_DAYS 35, AGENDA_WINS 2; satisfied +6 morale / +4
opinion (a push's target +4; a burial's target -4 and -10 bond with the politician); ignored -6 / -4 (doubled for a clique leader, whose
clique loses 2). CLIQUE_LEADER_MIN 55, CLIQUE_MIN_SIZE 3, CLIQUE_PULL 0.2 of the gap to the clique's average morale a month,
CLIQUE_RELEASE_MORALE 4. SPLIT_CHANCE 0.3 a month per group with bitter enemies. Real heat +50% (enemies) / +25% (dislike); friendship
chemistry +1 (FRIEND average) / +2 (CLOSE) a match; argument chance - pair score / 400.

**Phase 108 (save v38 unchanged - defaulted exports):** `FinanceState.arena` ({} or {"name", "size", "seats", "cost", "region",
"built_day"}) and `FinanceState.streaming` ({} or {"name", "price", "subscribers", "launched_day", "history" - month-end subscribers, the
last 12}). `Finances.INCOME_CATEGORIES` gains "Venue Rental". Investments constants: ARENA_SIZES Arena (x1.2 the tier's TV Show crowd,
prestige 60) / Grand Arena (x2.5, prestige 72); cost = seats x the tier's venue_per_seat x ARENA_COST_SHOWS 100; ARENA_UPKEEP 0.5% and
ARENA_RENTAL 0.3% of the cost a month; ARENA_RESALE 0.7. STREAMING_LAUNCH Global $5M / National $800k / Regional $120k / Independent $20k;
STREAMING_SUBS 150k / 25k / 3k / 500; STREAMING_BASE_COST $250k / $40k / $6k / $1k a month + $0.60 a subscriber; STREAMING_GROWTH 0.18 of
the gap a month; PRICES $4.99 / $7.99 / $9.99 / $14.99 (PRICE_REF $7.99, PRICE_ELASTICITY 1.3).

**Phase 107 (save v38 unchanged - defaulted exports):** `FinanceState.merch_lines` ([{"id", "wrestler", "kind", "stock", "stock_cost"
(the average unit cost), "price", "launched_day", "sold_total", "revenue_total", "last_week"}]) and `next_merch_id`.
`Finances.EXPENSE_CATEGORIES` gains "Merch Stock". Merch constants: KINDS T-Shirt ($8 to make / $25 / demand 1.0), Action Figure ($11 /
$30 / 0.45, National and Global only), Replica Belt ($140 / $400 / 0.04, champions only - x0.4 after the title is lost); BASE_WEEKLY
T-shirts at APPEAL_PAR 70: Global 550, National 180, Regional 60, Independent 15 (Global 1,500 and National 300 until the 2026-10-11 stress
test); MAX_LINES 12 / 8 / 5 / 3; BATCH_WEEKS 4 / 8 / 16 with
0 / 8 / 15% off; MIN_BATCH 20; novelty 1.3 falling 0.012 a week to 0.6; CLEARANCE_VALUE 0.3; LAUNCH_MORALE +3.

**Phase 106 (save v38 unchanged - defaulted exports):** `FinanceState.budgets` ({lever id: level 0-4}, missing = Standard 2) and
`FinanceState.wage_budget` (a per-show wage bill; 0 = set lazily at the current bill x 1.15). `Finances.EXPENSE_CATEGORIES` gains
"Marketing". Budgets constants: LEVELS Minimal / Low / Standard / High / Max with COST_FACTOR 0.3 / 0.65 / 1.0 / 1.6 / 2.4; lever shares of
the base overheads marketing 0.12, medical 0.06, scouting 0.04, travel 0.08; per step from Standard: demand +/-6%, injury chance -/+8%, heal
chance +12% (positive steps only), scouting strength +/-0.15, travel morale +/-1 at 25% a week; WAGE_BUDGET_START 1.15 (since 2026-10-11 the starting budget's wage_room), WAGE_OVER_GRACE
0.05, WAGE_OVER_HIT 2 board confidence a month.

**Phase 105 (save v38 unchanged - defaulted exports):** `FinanceState.loans` ([{"id", "lender", "principal", "owed", "rate" (yearly),
"months_left", "payment" (monthly), "taken_day"}]), `next_loan_id`, `months_in_red` (month-ends in a row below zero) and
`in_administration`. Ledger lines for loan money use the category "Loans" (not an income or expense category); `Finances.EXPENSE_CATEGORIES`
gains "Interest". `Career.DIFFICULTY_PRESETS` gain "admin_months" (Casual 9, Standard 6, Hardcore 4; since 2026-10-11 `Debt.ADMIN_MONTHS` 6). Debt constants: LOAN_TERMS 12 / 24 /
36; CREDIT_BANDS Excellent 75+ (6%, x1.5), Good 55+ (9%, x1.0), Fair 40+ (13%, x0.6), Poor 25+ (19%, x0.3), Distressed 10+ (28%, x0.15 -
added 2026-10-11), None; CREDIT_PER_RED_MONTH 10 for each month-end in the red after RED_MONTHS_FORGIVEN 1 (from the first until 2026-10-11),
RED_NOW_PENALTY 5, LEVERAGE_PENALTY 25; borrowing base = the tier's start_cash; EARLY_REPAY_FEE 0.02; OVERDRAFT_RATE 0.02 a month;
LATE_WAGES_MONTHS 2 (morale -4, opinion -1 a month); ULTIMATUM_MONTHS 3 (board -8); ADMIN_DEPTH_FACTOR 1.5 (x the borrowing base).

**Phase 104 (save v38 unchanged - defaulted exports):** `Rival.tv_shows` ([{"name", "weekday" 0-6, "network" (or Rivals.STREAMING),
"kind" ("main" / "second" / "development"), "fee" (per episode), "ends_day", "rating", "avg"}] - built lazily by `Rivals.get_tv_shows`
for older saves; `tv_weekday` / `network` / `weekly_show_name` mirror the main show), `Rival.storylines` ([{"id", "kind" ("Feud" /
"Title Chase"), "people" (a chase's champion first), "title", "since_day", "heat" 0-100, "matches"}]) and `Rival.tag_teams` ([{"name",
"members": [2 names]}]). A rival title may have "tag": true and "members" (the team's two names; "holder" is the team's name). Rival
show cards gain "show_kind"; card matches may have "storyline", "story" (an id) and "payoff". Ratings battles gain "rival_show".
promotions.json: every "tv_shows" entry is used (up to three; an entry may say "development": true) and "Tag Team" titles become tag
belts (Importer.RIVAL_TAG_TITLE_MAX 2; "Trios" still skipped). Constants (Rivals): TARGET_SIZE Global 30 / National 20 / Regional 11 /
Independent 6; TV_LINEUP, SHOW_RATING_FACTOR (1 / 0.85 / 0.45), SHOW_FEE_FACTOR (1 / 0.8 / 0.35), STREAMING_FEE_FACTOR 0.15,
DEAL_MONTHS 12-36, RENEW_RATIO 0.95, SURVIVE_RATIO 0.75, SURVIVE_FEE 0.85, MOVE_CHANCE 0.5, MOVE_FEE 0.7, TV_CASH_SHARE 0.5;
INJURY_CHANCE 0.012, VACATE_INJURY_WEEKS 6; TRAINING_SESSIONS 4 / 3 / 2 / 2, TRAINING_LAND 0.55, BREAKOUT_ABILITY 65 (age <= 27);
STORYLINE_CAP 3 / 2 / 2 / 1, PAYOFF_HEAT 45, PAYOFF_MIN_DAYS 21, PAYOFF_DUE_DAYS 60, STORYLINE_MAX_DAYS 120, HEAT_PER_MATCH 12,
STORY_STAR_BONUS 0.5, PAYOFF_STAR_BONUS 0.25; TEAMS_PER_TAG_TITLE 3; FLAGSHIP_DEFENCE 0.6, WEEKLY_DEFENCE 0.18; WEEKLY_KEPT 8
(was 4). TV_DEFENCE_WEEKLY is gone. Roster growth fix (after phase 104): `Rivals.ROSTER_SLACK` 2 (pick_employer skips a rival at
target + 2), `TRIM_ABOVE` 4 / `TRIM_PER_MONTH` 2 (trim_roster), `Lifecycle.ELSEWHERE_EMPLOYER` "the independent circuit" (a
Wrestler.employer that is no rival).

**Phase 102 (save v38 unchanged - defaulted exports):** `Rival.description` (String) and `Rival.flagship_month` (int 1-12, 0 = the named
flagship every month - older saves); promotions.json entries take "flagship_month". `GameState.selected_rival` (not saved).

**Phase 101 (save v38 unchanged - defaulted exports):** `Promotion.start_shows` ([{"name", "weekday" 0-6, "network", "brand"?}]),
`Promotion.custom_networks` (Array[String], [] = Finances.TV_NETWORKS), `Promotion.mod_entry` (String, the promotions.json entry it came
from) and `Promotion.women_only` (bool). `Rival.weekly_show_name`, `flagship_name`, `network` (Strings, "" = generated), `women_only`
and `custom_titles` (bools); a rival title may carry "division". A TV deal may carry "brand". Mod files: promotions.json (array of
{name, abbreviation (<= 6), tier, style, accent_color, description, logo, home_region, roster_size, women_only, playable, reputation
{fans, tv, venues}, brands [{name, color}], titles [{name, type, division, prestige, brand}], tv_shows [{name, weekday (int or day
name), network, brand}], flagship}) and tv_networks.json (array of names or {name}). `Importer.PROMOTION_TIER_DEFAULTS`,
`RIVAL_TITLE_MAX` 6; `WrestlerGenerator.LOCAL_SHARE` 0.75.

**Phase 100 (save v38 unchanged - no new fields):** every attribute is read as rated WITHIN the wrestler's division (unchanged generation:
both sexes roll the same 0-100 ranges; women 60-72 in / 115-190 lbs, men 66-78 in / 180-300 lbs). `Wrestler.get_weight_class()` is
now `Physique.get_weight_class`: men `MEN_CLASSES` Cruiserweight <= 219 lbs, Heavyweight <= 260, Super Heavyweight above; women
`WOMEN_CLASSES` Lightweight <= 134, Middleweight <= 165, Heavyweight above. `Physique` constants: HEIGHT_LBS_PER_INCH 3.0 around
AVERAGE_HEIGHT 70, UNDERDOG_RATIO 1.3, UNDERDOG_CROWD 0.15 / UNDERDOG_CROWD_HEEL 0.05, IMPLAUSIBLE_SQUASH 0.3, SIZE_WEAR_MAX 0.25 at
SIZE_WEAR_FULL_RATIO 1.6, STRENGTH_SCALE_MIN / MAX 0.7 / 1.3, NOTABLE_GAP_LBS 60. No new match_data keys (the size note is a summary line).
Follow-up: the division build ranges live in `Physique.MEN_HEIGHT` / `MEN_WEIGHT` / `WOMEN_HEIGHT` / `WOMEN_WEIGHT`; `get_bulk` (-1..1,
weight 0.75 / height 0.25). `WrestlerGenerator.BUILD_EFFECTS` at bulk +1: strength +12, powerhouse +8, resilience +6, speed -12, agility
-12, aerial_ability -10, high_flying -15, balance -5, stamina -5 (stats clamped 1-99); FREAK_CHANCE 0.03, FREAK_BONUS 8-15. TalentMarket
records gain "gen" (2 = build-shaped; missing = legacy generator). Training / aging follow-up: `Physique.BUILD_EFFECT_FULL` 12,
`TRAIN_RESIST` 0.6 (an opposed gain lands 40-100% of the time), `AGE_LEAN` 0.4 (declines x0.6-1.4). No new fields.
`Training.BUILD_WARN_CHANCE` 0.8 (the Training screen's build-conflict warning threshold).

`simulation/free_agency.gd` (static) holds the rules; the pool is
`GameState.free_agents: Array[Wrestler]` (saved, `SaveGame.free_agents`). Free
agents are ordinary `Wrestler` resources generated with the same promotion
popularity/wage adjustments as the starting roster.

- **Pool** — `TIERS` gives a `roster_cap` (Global 52, National 40, Regional 30,
  Independent 22; or the promotion's `roster_size` + 4 if larger) and a base
  `pool` size (24/20/16/12). A **Scout** adds up to +10 to the pool
  (`get_pool_size`) and each arrival is the best-potential of up to 3 tries
  (`_refill`). `create_pool()` runs at new game;
  `monthly_update()` (from `GameState.advance_day` on the 1st) sends ~30% at
  random to **other promotions** (`Lifecycle.sign_elsewhere` - they stay in the world in
  `GameState.other_wrestlers`, and most return when their deal ends) and refills with **fresh
  talent** (`_new_face(fresh = true)`: 75% aged 18-26, the rest 27-38; some are relatives of
  people already in the game - `Families.maybe_make_relative`). Arrivals ask their market wage.
- **Scouting reports** — two hidden, fixed noises on an unsigned wrestler:
  `Wrestler.scouting_error` (−15…+15, on *potential*) and `Wrestler.ability_error` (−8…+8,
  on *current ability*). What a report says: `estimate_potential(w)` = true potential +
  `scouting_error` × (1 − 0.85 × the best Scout's **Judging Potential**), never below the
  estimated ability; `estimate_ability(w)` = true overall + `ability_error` × (1 − 0.85 ×
  the best Scout's **Judging Ability**). `get_report_margin()` / `get_ability_margin()` are the
  "give or take N points" shown (15 / 8 with no scout, about 2 / 1 with the best).
  `Staff.get_judging(attribute)` reads the best scout's attribute (falling back to their
  overall ability if they have no profile) reduced by their morale. A scout can be good at
  one and poor at the other. Both errors are cleared on signing and re-rolled on release.
  The Free Agency table and popup, and the Development prospects, show the *estimates*.
- **Signing** — `sign(w, salary = -1, years = 1, promise_kind = "")` returns "" or an error string:
  needs a free roster spot and cash for the **signing fee** (2 × the agreed wage, booked as
  "Wages"). The wage and length come from a negotiation (`ContractPopup`). Sets `ever_yours`,
  morale 70, `last_match_day` = today, clears the scouting errors, records any promise, pleases
  relatives (`Families.on_relative_signed`) and counts towards the booker's record.
- **Releasing** — `release(w)`: severance (`Contracts.get_severance`: wage × weeks left ÷ 2, at least 1
  show and at most 26) booked as "Wages"; `remove_from_roster(w, reason)` tidies up (any title they hold is
  vacated as `"unavailable"`, their unrun matches and segments are cancelled "... left the promotion.",
  storylines and groups lose them, promises and open requests end); then
  `Contracts.apply_release_impact` (see below) and they join the pool via `add_to_pool(w)`
  (asking their market wage, scouting errors re-rolled).
- **Contract expiry is enforced** (`Contracts.weekly_update`), and the same `remove_from_roster` /
  `add_to_pool` pair handles a wrestler who leaves.

