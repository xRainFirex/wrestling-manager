# Data Models: World: day one, media, divisions, personas, contracts, internet/scouting, Market

## Day one (`Welcome`, phase 16, no saved data)

`Welcome.start(...)` (called at the end of `GameState.start_new_game`) posts the owner's welcome memo to the Inbox
(expectations, money, where the staff are strong - `STAFF_STRONG` 0.55 - and weak - `STAFF_WEAK` 0.35 -, the biggest
draws, the strongest regions, all from the real starting state) and seeds the Internet with day-one dirt-sheet stories
(some of them rumours, settled a month later like any other) and fan posts about the new booker. Nothing is stored
separately: they are ordinary Inbox messages and Internet posts.

## Media, legends and the Hall of Fame (`Media`, `Legends`, `HallOfFame`, phase 15, save v26)

Saved: `GameState.media` / `media_state`, `GameState.hall_of_fame` / `hall_state`, `Show.legend_guest`, and on `Wrestler`
the **Legend** group (`retired_total_days`, `hall_of_fame_year`, `hall_snubs`, `last_legend_day`).

- **`Media`** (`simulation/media.gd`; Internet -> Media tab): an offer is `{id, kind, outlet, status ("offer" / "booked" /
  "done" / "cancelled" / "declined" / "expired"), offered_day, expires_day, fee, wrestler, happens_day, result}` in
  `GameState.media` (last `MAX_KEPT` 40). `KINDS`: Morning Show, Podcast, Magazine Cover, Charity Event, Video Game. One or two
  offers arrive on the 1st (at most `MAX_OPEN` 4 open, only kinds the roster could fill), lapse after `OFFER_DAYS` (28), and a
  booked appearance happens `LEAD_DAYS` (7) later (`daily_update`). The sent wrestler needs the popularity the outlet wants and
  must be fit and free; the result (Great / Good / Flat / Disaster) comes from mic skills, charisma, composure and morale plus
  luck - a Disaster costs popularity and sponsor confidence and reaches the dirt sheets. One of each kind per wrestler every 90
  days (a video game once a year).
- **`Legends`** (`simulation/legends.gd`; the event page's Special Guest card): `Show.legend_guest = {name, role, target}` books a
  retired alumnus (age up to `MAX_AGE` 72, opinion of you at least `MIN_OPINION` 25, `GAP_DAYS` 45 between appearances) in one of
  `ROLES`: Special Guest (+0.2 crowd, +0.04 draw), Endorses a Rising Star (a `target` on the card gains momentum and popularity;
  +0.1 / +0.02) or Presents a Title (needs a title match; the belt gains prestige; +0.15 / +0.03). The effect scales with how big a
  name they still are (popularity, ×`HALL_FACTOR` 1.25 for a Hall of Famer); `get_crowd_bonus` is capped at `MAX_CROWD_BONUS`
  (0.35 stars) and `get_draw_bonus` feeds the forecast and the gate. `on_show_run` pays the fee (a share of a TV show's production
  cost at your tier) and applies the role.
- **`HallOfFame`** (`simulation/hall_of_fame.gd`; Alumni -> Hall of Fame tab): a candidate has been retired `WAIT_DAYS` (360) and
  scores at least `MIN_SCORE` (45) on `get_score` (matches, reigns and defences, popularity, time with you; about 0-110). The season is
  November-December (`WINDOW_MONTHS`): on 1 November `NOMINATIONS` (3) cases are put forward by the staff (`NOMINATORS`: Talent
  Relations, Head Trainer, Road Agent) and the fans talk; you pick up to `MAX_CLASS` (3). On 1 January the class is inducted (fans and
  sponsors pleased, the legend's opinion +`INDUCT_OPINION` 30). A **deserving** legend (score ≥ `DESERVE_SCORE` 70) left out is
  snubbed: fans −(`SNUB_FANS` 3 + times they've been snubbed before), with the fans' total capped at `MAX_SNUB_HIT` (9) a year,
  sponsors −`SNUB_SPONSORS` (1), and the legend's opinion −`SNUB_OPINION` (15). An induction gives fans +2.

## The women's division (`Divisions`, phase 14, save v25)

New saved fields, all `@export`: `Promotion.intergender_policy` (`"Never"` / `"Rarely"` / `"Freely"`), `Title.division` (`"Men's"` / `"Women's"` / `"Open"`). `Wrestler.gender` already existed (`"Male"` / `"Female"`). No other saved data changed.

- **Who is in the game**: the Settings switch `womens_division` (per computer, default on; headless test runs default OFF, so the older tests still get an all-male world) decides whether new games and new arrivals include women. `Divisions.roll_gender()` (about 30% by tier, `WOMEN_SHARE`) is used by `WrestlerGenerator.generate_wrestler(..., gender := "")`, so free agents, academy prospects and rival rosters get women too.
  `get_starting_women(count, tier)` sets the exact number for a new roster (3+ for a small one, 4+ from 20 wrestlers; `generate_roster(count, archetypes, women)` shuffles them in). Women have their own first-name pool (`NamePool.female_first_names`; the name functions take a `gender`) and a women's height / weight range (60-72 in, 115-190 lb).
  `Families` labels relatives correctly (`child_relation`, `sibling_relation`: Daughter / Sister), and name re-rolls keep the gender.
- **Match kinds**: `Divisions.get_kind(names)` is `"Men's"`, `"Women's"` or `"Intergender"` (anyone of a different gender in it, so mixed tags count). `MatchTypes.validate` calls `Divisions.check_match` (the policy and the title's division).
- **Intergender policy by promotion size**: filled in from the tier when a game starts (`DEFAULT_POLICY`: Independent and Regional `Freely`, National and Global `Rarely`) and editable any time (Titles -> Divisions). `Never` refuses mixed matches and mixed tag teams / trios (stables may be any mix); `Rarely` allows them but the crowd only buys one as a special attraction -
  `get_crowd_modifier(match)` is -0.5 stars with no storyline between the wrestlers and +0.25 with one (added to the match's `crowd_mod` in the event page's `_run_show`); `Freely` has no effect. `describe_match(sides, title)` gives the match builder's hints.
- **Title divisions**: a Men's title takes only men, a Women's title only women, an Open title anyone (`check_title_entrants`, `can_hold`, `get_eligible`, `get_titles(division)`). `TitleGenerator` gives men's titles to men (and men's tag teams), and adds a "Women's Championship" (singles, prestige by tier) whenever the roster has 3+ women (a spec can also carry `"division"`).
- **Groups**: `Factions.check_can_create` / `can_add_member` call `Divisions.check_group`; a new game's starting tag teams and trios are always single-gender; wrestler tag-team pitches (`Pitches`) are only mixed where the policy is `Freely`.
- **Tag rules** (phase 54): a Mixed Tag Team format, and under Rarely men only face men and women only women in any intergender tag match -
  see **Timed entrances, the elimination order, lumberjacks and mixed tag rules**.
- **Not built**: women's tag titles or a women's tag division, a separate women's brand / show, gender-specific styles or stats (women use the same stat model), intergender storylines with their own rules, fan or board reaction to the policy beyond the crowd, Hall of Fame / awards by division, and an existing save's wrestlers can't be turned into women.
## Selfless veterans, pitches, mentors, staff meeting and production values (phase 13, save v24)

New saved fields, all `@export`: on `Wrestler` - `mentor_name` (a mentee's mentor, `""` = none), `mentor_since_day`, `injury_dates: Array[int]` (the last six injuries, newest last, appended by `MatchEngine._roll_for_injury`); on `FinanceState` - `production: Dictionary` (`{"lighting", "pyro", "video", "music"}`, levels 0-3); TV deal dictionaries gain `required_production`.

- **Attitudes** (`Resistance`): `get_attitude(w)` is `SELFLESS` ("Selfless veteran": age 30+, teamwork 65+, work rate 60+, aggression 40 or less) or `SELFISH` ("Selfish star": enough influence to matter (`MIN_INFLUENCE`), teamwork 45 or less, and aggression 55+ or star power 70+) or `""`. A selfless veteran doesn't object to a job that `would_put_over(w, winners, match, gap)` - a storyline-related match, a winner who is rising or on a hot streak
  (momentum 10+), or their own mentee - so they show in `find_willing(show)` (the event page's "Team Players" card) instead of `find_objections`; a creative-control clause still objects if the gap is `SELFLESS_CLAUSE_GAP` (25) or more. `on_result(match)` thanks a selfless loser (morale +2, opinion +1, a bond with the winner, +1 popularity for the winner) and returns notes for the result text.
  A selfish star has 10 less patience, objects to a job at a gap 5 lower and walks out when forced with a 10-point lower margin (`preview_force`).
- **Pitches** (`Pitches`, delivered by `Requests`): four request kinds - `pitch_feud`, `pitch_push`, `pitch_team`, `pitch_stable` - category "Storylines", the request dictionary carries `members`. `can_pitch(w)` needs morale and opinion 40+, not walked out / repackaging / injured, and creativity ((vision + mic + charisma + leadership) / 4) 52+ or determination 65+ with popularity 45+. Each week an eligible wrestler pitches with `PITCH_CHANCE` (0.30):
  a feud with someone they clash with, a push for the ambitious, a tag team with a close friend, a stable led by a leader with two friends. `check_can_accept` re-validates (slots, people who have left); `accept` starts the `Storylines` feud / push or forms the `Factions` team / stable (morale +6, opinion +3, and closer bonds), `decline` stings (morale -3, opinion -1). An ignored pitch just expires - no "feels ignored" message.
- **Mentorship** (`Mentorship`): a veteran (34+, ring psychology 62+ via `MatchEngine._get_psychology`, leadership 60+) takes up to `MAX_MENTEES` (2) youngsters under 25; enemies can't be paired. While it lasts the mentee's training effort is multiplied by `get_training_bonus` (up to +30% x the mentor's quality) and each week they have a chance (`get_psychology_chance`) of a ring-psychology point (both in `Staff._train_roster`);
  every month the bond grows (`BOND_PER_MONTH` 3, cap 70) and both are a little happier (`monthly_update`); at 25 the mentee graduates and the mentor is told. `FreeAgency.remove_from_roster` calls `on_left`. `get_suggestions()` pairs the best mentors with the youngsters with the most to learn.
- **Staff meeting** (`StaffMeeting`): on the 1st, `monthly_update` posts "Staff meeting - <Month Year>" (category Staff, from "Staff Meeting", once per month) built by `build_sections()` - Head Trainer (who made no progress last month, who has hit their ceiling, mentor suggestions and mentorships in progress), Physio (run-down wrestlers, recurring injuries in 90 days from `injury_dates`, injury-prone ones), Talent Relations (locker-room mood against last month's `inbox_state["meeting_morale"]`, unhappy wrestlers and why, arguments brewing at bond -25 or worse)
  and, only if hired, a Production Manager. An unstaffed role says so; how much a report names depends on the staff member's strength (a poor Head Trainer says only that some aren't improving).
- **Production values** (`Production`): four upgrades (Lighting Rig, Pyrotechnics, Video Screens and Sets, Entrance Music Rights), levels 0-3, `get_score()` is the sum (0-12). Each level costs a setup fee (`get_setup_cost`, booked as Production) and a monthly upkeep (`get_upkeep`, taken on the 1st and included in `Finances.get_monthly_fixed_costs`); costs are multiples of what a TV show costs to produce at the tier (`get_unit`).
  `get_crowd_bonus(show)` (up to `MAX_CROWD_BONUS` 0.6 stars) is added to every match's `crowd_mod` in `_run_show` (pyro counts half except at a PPV / Main Event, a Web Show gets half of everything). **TV standards**: a deal's `required_production` (`make_standard(tier)`: Global 7, National 4, Regional 2, Independent 0, give or take one) - `Finances.record_show` docks `DOCK_PER_POINT` (6%, max 30%) of the fee per point of shortfall
  (`get_tv_factor`, `report["tv_docked"]`) and hits `Boardroom` "tv" confidence; `monthly_update` posts a complaint. A new game starts with the levels its starting deal needs (`create_starting_levels`), so nothing is penalised from day one. `upgrade` / `scale_back` (no refund).
- **Not built**: pyro accidents, one mentor per mentee (no group classes), a mentor's own gimmick or moves passing on, a Production Manager who lowers costs.

## Ring names and alter-egos (`Personas`, phase 12)

New saved fields, all `@export`: on `Wrestler` - `ring_name` (`""` = they use their real name), `personas: Array[Dictionary]`, `active_persona: int`, `last_name_change_day`; on `Show` - `personas: Dictionary` (`{real name: persona index}`).
The design rule: **`wrestler_name` is the real name and the internal identity. It never changes** - every match, title, storyline, bond, faction and inbox link refers to a wrestler by it (about 460 places). What the fans call them is a display layer.

- **Live fields = the active persona.** `ring_name`, `gimmick`, `disposition`, `gimmick_liking`, `gimmick_over`, `gimmick_since_day` always hold the persona being used, so the match engine, gimmick rules, turns (`Alignment`) and everything else read them exactly as before.
  `Wrestler.get_display_name()`, `get_active_gimmick()` and `get_active_disposition()` are the helpers. `personas` is empty for an ordinary wrestler; otherwise it holds EVERY persona as `{name, gimmick, disposition, liking, over, since, used_day}` (the active one's entry is only
  refreshed when it is switched out). `Personas.switch(w, index)` swaps the live fields with a stored persona; `get_all(w)` lists them as they are right now.
- **Adding and removing**: `add_persona(w, name, gimmick, side)` (max `MAX_PERSONAS` 3, unique name, costs `Gimmicks.get_change_cost` as Production, the first alter-ego turns their current character into persona 0; a new persona's fans start at 35 +/- how well it suits them, 10-45); `remove_persona` (retiring the one in use
  switches back first; with one left they are an ordinary wrestler again); `forget_choices` clears any show's choice for them.
- **Name changes** (`change_ring_name`): display-only; changes the ring name of the persona in use (or back to the real name); costs a show's wage (Production), `NAME_CHANGE_FAN_LOSS` (8) points of that persona's fans, and a `NAME_CHANGE_COOLDOWN_DAYS` (90) wait. `validate_name` keeps display names unique (against everyone's real names, other wrestlers' ring names and personas).
- **What the audience sees uses display names**: `Personas.display(real_name)` / `display_of(w)` / `display_list(names)`, used by `MatchTypes.join_names` (so `describe_side`, `describe_match`, results, the show report, angles, audibles), `Title.get_holder_display`, the event page's segment rows and the match engine's notes. The business side (roster table, contracts, inbox subjects, storylines) keeps real names;
  the roster's Character tab has a "Ring Name / Personas" column, search matches persona names and inbox links recognise them.
- **Working a show as a persona**: choose in `Show.personas`. `apply_for_show(show)` (called at the top of `_run_show`) switches in each chosen persona for wrestlers on the card and marks the persona used today; `restore(undo)` puts everyone back at the end. Because it switches the live fields, the face/heel
  bonus, gimmick draw and turn effects use the persona's side and fans for that show. While the event page is being built, `Personas.context_show` (a `static var`) makes `display` preview the persona chosen for that show.
- **Each persona has its own fans and staleness**: the default persona moves with the fans every week via `Gimmicks.update_week` (extracted from `weekly_update`); another that worked a show in the last `RECENT_DAYS` (30) does too (`Personas.weekly_update` switches it in for the update and back); a resting one is frozen (its `since` clock advances a week, so its staleness doesn't grow) and its fans drift towards 40.
## Post-match angles, pacing, audibles and the show report (phase 11)

New saved data: `Show.report` (a Dictionary, see below) and extra keys on segments and matches (all plain dictionary keys). Four new logic classes in `simulation/`.

- **Post-match angles** (`Angles`, `Show.segments` entries with `after_match`): a segment `{"storyline": "", "kind", "wrestlers", "minutes", "result", "after_match": int (index into show.matches), "helper": String}` - kinds `Post-Match Beatdown`
  (winners attack losers), `Run-In Save` (`helper`, not in the match, saves the losers) and `Staredown` (winner vs `helper`). The three kinds are also in `Storylines.SEGMENT_KINDS` (stats, blurb, `"postmatch": true`) so `Storylines.rate_segment` rates them, and in
  `Shows.SEGMENT_MINUTES` (3, 3, 2), so they count towards running time. They are not offered as storyline segments. `validate` / `check_can_attach` (one angle per match, `MAX_PER_MATCH`; a crowd match only a staredown), `get_helpers`, `make`, `on_match_removed(show, index)`
  (drops that match's angles and shifts later ones up). `run(segment, match_data)` runs straight after its match, works out aggressors and beaten from the match's REAL result (an audible may have changed the winner), cancels if the match was cancelled or the winner/saviour is hurt,
  rates it, moves popularity / morale / momentum (beaten -2 morale, saviour +3 morale and +3 momentum), gives any running storyline between the two groups a beat (`Storylines.register_angle`, which counts as one of its segments and adds heat) and records `segment["stars"]` and
  `segment["pairs"]` (used by `Rivalries.get_all`, so an angle counts as an encounter for the Feuds screen).
- **Pacing** (`Pacing`): the crowd's energy along the card (matches run in order; the last of three or more is the main event). A match with crowd >= `HOT` (3.5) adds fatigue (crowd - 2.5); one <= `EASY` (2.75) takes 1 off. Fatigue above `TIRED_FROM` (2) costs
  `PENALTY_PER_POINT` (0.2) crowd stars on the next match (max 0.6; x1.5 for the main event). A **Cool-Down** directive resets fatigue, and if the crowd was properly tired (>= 2) the next match gets `RESTED_BONUS` (+0.25). `get_modifier` / `record` / `record_angle` work on a state
  Dictionary (`new_state()`: fatigue, hot_run, rested, notes, curve). `MatchEngine.book(match, {"crowd_mod": x})` adds the modifier to the crowd reaction before the directive caps.
- **Audibles** (`Audibles`): matches can go off script. `MatchEngine.book` now rolls injuries FIRST, then `Audibles.roll(match, sides, winner_side, new_injuries)`. An injury suffered in the match forces one with probability 0.55 (x referee): a hurt winner means their opponents go over
  (an "overturn", cause `injury`), a hurt loser only rushes the finish (a "botch"). Otherwise the chance is `BASE_CHANCE` (2%) x poise (composure + concentration: 0.3-1.8) x referee (down to 0.5) x directive (Steal the Show 1.5, Squash / Cool-Down 0.5) x interference finish 1.5;
  40% of those overturn the winner (a miscommunication), the rest are botches (quality -1 star, crowd -0.5, everyone -2 morale). An overturn rewrites `match_data["winner_side"]`, so titles, storylines and angles follow the real result; the robbed winners lose 4 morale. **Title matches are not exempt.**
  Crowd matches never go off script. The result carries `"audible"` (`{kind, cause, winner_side, planned_winner_side, text, wrestlers}` or `{}`) and the match Dictionary keeps it as `match_data["audible"]`; the event page posts an inbox incident report (sender Road Agent).
  **Player control**: the Settings switch `audibles` (in `Settings`, per computer, default on; headless test runs default off) and a match booked with `protect_finish` (no overturn from a mix-up - an injury can still force a change - botches x0.4, at `PROTECT_QUALITY_COST` 0.25 stars).
  The result also carries `"performances"` (name -> score) for the show report.
- **Show report** (`ShowReport`, `Show.report`): `new_run()` / `add_match` / `add_angle` collect what happened while the event page runs the card; `build(run)` returns `{"pacing": notes, "curve": [{label, crowd, kind, main, directive}], "crowd": {opening, peak, peak_label, low, low_label,
  closing, average, word (Electric >= 4 / Hot >= 3.25 / Warm >= 2.5 / Flat)}, "mvp": {name, score, why}, "standouts": up to 3 more with score >= 20, "lowlight": {desc, overall} for a match rated under 2.25, "narrative": [sentences]}`. Scores are each match's overall x 10 plus how much better than the
  others they worked, spread thin in a crowd match, plus 5 a star for angles (1.5x for a saviour).
- **Running order** (`event_detail_screen._run_show`): storyline segments first, then each match in card order (its pacing modifier, the engine, the report, title handling, the audible report) and straight after it `_run_angles_after`. A squash / cool-down still only rates the show when nothing else does;
  angles count towards the show's rating like any segment.
## Match directives and finishes (`MatchTypes`, phase 10)

Two new keys on every booked match (see the match Dictionary above): `directive` and `finish`, plus `interferer`. A match without them (booked before) reads as `Standard` / `Clean Pinfall`
(`MatchTypes.get_match_directive` / `get_match_finish`); `make` with no finish uses `get_default_finish(format, stip)` - a clean pinfall, or a submission where a pinfall isn't allowed (Submission and I Quit matches). **Who wins is still always chosen by the booker**; these say how it is worked and how it ends.

- **`MatchTypes.DIRECTIVES`** (the road agent's instructions): fields `quality` / `crowd` (points), `injury` / `wear` (multipliers), `quality_cap` / `crowd_cap` (max stars), `loser_wear_factor`, `min_minutes` / `max_minutes` / `default_minutes`,
  `sides` (needed number of sides), `no_title`, `light`. *Work Safe*: injury x0.5, wear x0.7, quality capped at 3.5 stars. *Steal the Show*: quality +8 (scaled 0.4-1.0 by the wrestlers' average condition / 70, so tired workers can't deliver it), crowd +4,
  injury x1.6, wear x1.5. *Squash*: exactly two sides, no title, 2-4 minutes (3 by default; `make` clamps), quality capped at 2 stars and crowd at 3, injury x0.5, wear x0.5 (loser x0.25), the winner +12 momentum and only +2 popularity,
  the loser -6 momentum, -2 popularity and -3 morale. *Cool-Down*: no title, quality capped at 2.5 and crowd at 2, injury x0.4, wear x0.5. `get_allowed_directives(format)` (a squash needs a two-sided format; crowd matches can't be squashes or cool-downs).
  **`light`** matches (Squash, Cool-Down) count towards the show's rating only when nothing else on the card does (`_run_show` keeps `light_overalls`). *(The crowd-energy "reset" a cool-down is meant to give a main event arrives with pacing in phase 11.)*
- **`MatchTypes.FINISHES`**: `clean` (pinfall, submission), `title` (does a title change hands), `penalty` (stars off the match's *overall*), `verb` (the result text: "A defeated B by count-out"). `get_allowed_finishes(format, stip)` applies
  `STIP_FINISH_RULES` (`block` / `only` lists per stipulation: no DQ or count-out in a cage, no submission in a ladder match, a Submission match only ends in a submission ...) and removes DQ / count-out from matches of more than two sides; crowd matches allow only `Clean Pinfall`.
- **Loser protection** (`MatchEngine.book` / `_apply_consequences(..., options)`): a non-clean finish gives the loser popularity loss x0.4, **no momentum loss and no morale loss**; the credibility penalty for an upset is x0.3 (`_quality_for_sides`); the winner gets popularity x0.5 and +2 momentum
  instead of +5; a disqualification adds to the loser side's `career_dqs`. The match's **overall** loses `penalty` stars (DQ / count-out 0.5, interference 0.25) **unless it is tied to an active storyline** (`Storylines.find_related_sides`), where an interference finish instead gets +0.5 crowd stars.
- **Titles**: the event page treats a DQ or count-out win by the challenger as a defence (`record_defence`, plus a "does not change hands" note); interference can change the title. Storylines aren't told about a title win that didn't happen.
- **Creative resistance** (`Resistance._check`): a protected finish is not a "job" (no objection, even from a creative-control holder), and a finish that doesn't change the title draws no "title loss" objection - the tools for keeping a star happy. A shock finish that takes the belt still does.
- **Interference**: `interferer` must be a healthy roster wrestler not in the match (validated); at run time an interferer who has since been hurt is treated as anonymous. A named interferer gets +2 momentum and is named in the result.
## Contract types, tenure and loyalty (`Contracts`, phase 8)

New saved fields, all `@export`: on `Wrestler` - `contract_type` (`"Written"` / `"Verbal"` / `"Exclusive"`), `merch_cut` (0-15, a percentage),
`signed_total_days` (the day they joined your promotion), `tenure_banked_days` (time from earlier stints with you), `company_opinion` (0-100);
on `StaffMember` - `signed_total_days` and `company_opinion`. Everything else is computed in `simulation/contracts.gd`.

- **Contract types** (`CONTRACT_TYPES`, `TYPE_INFO`): *Written* is the standard deal; *Verbal* asks about 6% less, costs **no severance** to end, and
  lets a rival sign the wrestler to a written deal **at any time** (`Bidding`); *Exclusive* asks about 10% more, **no rival can bid** for them
  (`Bidding.is_protected`), and severance is 1.5x. `get_ask/get_floor(w, years, contract_type)` apply the type factor before a rival's bid floors the price.
  `get_severance` multiplies by the type's `severance` factor. `FreeAgency.remove_from_roster` resets the type to Written and the cut to 0.
- **Bidding and verbal deals**: `weekly_update` first lets wrestlers on a Verbal deal with a standing bid *walk out* (`leave_for_rival(w, true)`;
  chance `VERBAL_WALK_CHANCE` 0.30 scaled by how disloyal they are, at least a tenth of that), then makes new bids. A Verbal wrestler can be courted at any
  time (`VERBAL_POACH_CHANCE`); an Exclusive one never. Poach chance is also scaled by loyalty. Renewing on a Written deal (`Bidding.on_renewed`) clears the bid.
- **Time with Company**: `on_joined(person)` (called by `FreeAgency.sign`, `Development.promote`, `Staff.hire`) starts the clock and gives them the company's
  baseline opinion; `bank_tenure(w)` (in `remove_from_roster`) saves their stint. `get_tenure_days(person)` = banked days + the current stint (a wrestler off the roster,
  or staff not employed, count only what was banked). `describe_tenure` / `describe_tenure_short` format it. At a new game wrestlers' and staff's start dates are back-dated.
  Renewals never reset the clock.
- **Company opinion vs opinion of you**: `opinion_of_you` is the relationship with the booker; `company_opinion` is institutional loyalty.
  `get_loyalty(person)` is their average. Asking prices, negotiation floors and rival poaching use loyalty; **refusal** happens if either `opinion_of_you`
  < 20 or `company_opinion` < 12. Each Monday `update_company_opinions()` moves it up to 1 point towards a target: `get_company_baseline()` (0.4 roster reputation
  + 0.3 board and 0.3 fan confidence) plus pay against market worth (-12..+12), tenure (+2/year, max 10) and morale. Releasing someone shakes everyone else's faith.
  `renew_wrestler` adds +3.
- **Merch cuts** (`MERCH_CUT_MAX` 15): each point takes `MERCH_DISCOUNT_PER_POINT` (0.5%) off the wage they ask, times their merch appeal / 50 (popularity 50%, charisma 30%,
  star power 20%; clamped 0.4-2.0), and a cut adds morale on signing/renewal. `Finances.get_merch_royalties(participants, merch)` shares a show's merchandise between the
  wrestlers who worked it in proportion to appeal squared, and each pays out their cut - booked as the new expense category **Royalties** (`report["royalties"]`).
  `estimate_merch_payout(w, cut)` is the rough per-show figure shown in the contract popup.
- **Terms API**: `evaluate_terms(w, {"salary", "years", "promise", "clause", "type", "merch_cut"})` and `get_terms_prices(w, terms)` -> `{"ask", "floor"}`;
  `evaluate(...)` is a wrapper with the extra arguments last. `renew_wrestler` and `FreeAgency.sign` take `contract_type` and `merch_cut` as their last arguments.
  (Phase 53 adds the optional terms keys `"wage_floor"`, `"win_bonus"`, `"injury_protection"` and a `clauses` Dictionary as `renew_wrestler`'s last argument - see below.)

## Head Booker wiring, contract clauses and poaching (phase 53, save v36)

`SaveGame.CURRENT_VERSION` stays **36**. The only new stored data is a clause Dictionary kept as **object metadata** on a `Wrestler`
(`Contracts.CLAUSES_META` = `&"contract_clauses"`; ResourceSaver writes metadata with the save, and a wrestler without it simply has no
clauses). `wrestler.gd` was out of scope, so there is no `@export` field for it.

- **Head Booker**: see **Staff** (the `ROLE_KEYS` entry and the two getters) and **Creative resistance** (`Resistance.get_upset_multiplier`).
  `Storylines.get_pitches`: count = `Staff.get_extra_weekly_pitches()` + (with a Writer) 1 + round(3 × Writer strength); none if both are 0.
- **Clauses** (`Contracts`, all optional, 0 = off; in terms and in the stored Dictionary):
  * `"wage_floor"` (dollars a show, at most `WAGE_FLOOR_MAX_FRACTION` 0.5 of the wage - `normalize_clauses` caps it): paid for every show of
    yours they were eligible for (a branded show of another brand doesn't count - `Brands.is_branded` / `belongs_on`) but didn't work in a
    run match or segment. Price: (floor ÷ market wage, capped at 0.5) × `WAGE_FLOOR_VALUE` 0.16 × (100 − influence) ÷ 60 clamped 0.5-1.5 - up to ~12% off.
  * `"win_bonus"` (0-`WIN_BONUS_MAX` 25%, step 5): that share of the wage on top for every win (not a draw). Price: bonus × expected win
    rate (`get_expected_win_rate`: (career wins + 5) ÷ (career matches + 10), 0.2-0.8) × `WIN_BONUS_VALUE` 0.9 - up to ~18% off.
  * `"injury_protection"` (0-`INJURY_PROTECTION_MAX` 75%, step 25): that share of the wage for every missed show while injured, instead of the
    wage floor if it is more. Price: cover × `INJURY_PROTECTION_VALUE` 0.08 × (0.5 + `get_risk_aversion`) - up to ~9% off. `get_risk_aversion` (0.1-1):
    0.3, +0.25 at 32+, +0.15 more at 36+, ±0.2 from `injury_proneness`, +0.2 if injured now. Agreeing it adds morale (risk aversion × cover ÷ 25).
  * `get_clause_discount(w, terms)` is added to `get_terms_discount` (the whole discount is still floored at ×0.5).
  * Stored: `{"wage_floor", "win_bonus", "injury_protection", "since_day", "settled_day"}`. `set_clauses(w, terms)` (after the wage is set; all zero
    clears them), `clear_clauses`, `get_clauses(w)` ({} if none, or if `since_day` < `signed_total_days` - stale from an earlier stint),
    `has_clauses`, `describe_clauses(dict)`. Set by `ContractPopup` after `FreeAgency.sign`, by `renew_wrestler(..., clauses)` (a renewal without
    them clears them, like creative control), and by `Bidding.poach`. Cleared by `expire` and `Bidding.leave_for_rival`, and (since the
    post-phase-55 debt sweep) settled then cleared by `FreeAgency.remove_from_roster`, so a release or retirement leaves none behind.
  * **Paying**: `settle_clauses()` runs first in `Contracts.weekly_update` (Mondays), calling `settle_clauses_for(w)` per roster wrestler:
    `get_clause_payout(w, clauses, settled_day, today)` (pure: `{floor, bonus, injury, wins, missed}` over completed shows scheduled in that range)
    is booked as "Wages" expenses ("Wage floor - ...", "Injury cover - ...", "Win bonus - ...") and `settled_day` moves to today. A renewal, an
    expiry and a move to a rival settle first.
- **Poaching** (`Bidding`, player-initiated): `get_employer(w)` (the active rival they work for, or null - never a roster wrestler or free agent),
  `is_rival_talent`, `is_poachable(w)` (rival talent, not retiring, and `contract_weeks_remaining` ≤ `POACH_WINDOW_WEEKS` 16 or morale <
  `POACH_UNHAPPY_MORALE` 35), `get_poachable()` (all of them, most popular first), `describe_poach_window`, `check_can_poach(w)` ("" or why not,
  including `Contracts.get_refusal`). Price: `Contracts.get_ask` uses max(market wage, their wage) × `get_poach_premium` (`POACH_PREMIUM` 1.15,
  `POACH_PREMIUM_UNHAPPY` 1.05) for rival talent. `get_buyout_fee(w)` = worth × min(weeks left × `BUYOUT_PER_WEEK` 0.25, `MAX_BUYOUT_SHOWS` 26).
  `lodge_offer(w, terms)` checks, evaluates (`Contracts.evaluate_terms`) and on "accept" calls `poach(w, terms)`, putting its result in
  `result["error"]`. `poach`: needs the balance for buyout + signing fee; moves the wrestler from `GameState.other_wrestlers` into the free-agent
  pool and signs them with `FreeAgency.sign` (everything reverted if it fails); then `set_clauses`, opinion +3, the buyout booked as "Wages" and
  added to the rival's cash, rival momentum −1, rival log and an inbox message.
- **UI**: `ContractPopup.open_poach(w)` ("Approach X", the reason they'll listen and the buyout, fee line with the buyout; offers go through
  `lodge_offer`). For wrestlers the popup's grid gains an "Other clauses" check box revealing Wage floor / Win bonus / Injury protection rows;
  toggling it re-fits the popup (`_refit`, keeping it centred). The Rivals screen's Talent War tab has a "Rival Talent You Could Approach" card
  (top 12, rival badge, reason, "Approach Worker" - disabled with the reason as tooltip when `check_can_poach` fails).
## The Internet, incidents and scouting (`Internet`, `Social`, `Scouting`)

Three static classes (`simulation/internet.gd`, `social.gd`, `scouting.gd`), no new Resource classes. Saved: `GameState.internet`
(`Array[Dictionary]`, the posts, capped at `Internet.POSTS_KEPT` = 140), `GameState.internet_state` (`{"next_id", "next_incident"}`),
`GameState.incidents` (`Array[Dictionary]`), and on `Wrestler` `warnings` and `last_warning_day` (all saved; v18).

- **A post** is `{id, kind ("dirt" / "fan" / "social"), day, date, author, type, text, subject, tone (-1/0/1), up, down, voted, rumour, true, verdict}`.
  `Internet.add_post(kind, author, text, subject, tone, extra)`, `get_posts(kinds)` (newest first).
- **Dirt sheets** (`OUTLETS`: Ringside Report, The Mat Insider, Backstage Whispers, Pin Fall Weekly, Cageside Confidential - each with a
  reliability, slant, colour and headline prefix). `weekly_update()` (Mondays) collects real stories from the last week
  (`_collect_stories`: show reviews, signings/departures, injuries, title changes, unhappy stars) and several outlets print each one, in their
  own slant. Some outlets also print a **rumour** (`_false_rumour` for made-up ones; a true rumour is a real story flagged early); rumours are
  settled after `VERDICT_DAYS` (28) by `_settle_verdicts` (Confirmed / Debunked). `_apply_impact` turns the week's tone into a small
  sponsor/fan nudge (at most `MAX_WEEKLY_IMPACT` = 2).
- **Fan feed**: after each show `Internet.on_show_run(show, stars)` (called from the event page after `Ratings.record_show`) has the six `FAN_TYPES`
  react through `fan_reaction`, using `FAN_LINES[type]["1"/"0"/"-1"]` by how good the show was for that type. **Votes**: `_gen_votes` gives
  a post believable up/down counts from the audience and the post's reality; `vote(post, direction)` adds yours (toggle/switch). `get_pulse()` is
  each type's mood over the last `WINDOW_DAYS` (28), `get_mood_word()` the tier word (Furious .. Delighted), `get_buzz()` the net good/bad.
- **Incidents** (`Social`): a wrestler's chance each week is `get_chance(w)` (base 0.004; more if morale is low, opinion of you is poor, they are
  aggressive or popular; times `max(0.25, 1 - 0.2 x warnings)`). `_create(w)` picks a kind from `KINDS` (`callout`, `rant`, `slam`, `shoot`), posts the wrestler's own message to the fan feed, has fans react, adds an inbox message, stores the incident
  (`{id, wrestler, kind, text, target, day, date, status ("open" / "resolved"), response, outcome}`) and emits **`GameState.incident_raised`**. At most `MAX_OPEN` (2)
  are open at once. `get_options(incident)` gives four dicts `{id, label, hint, enabled, reason}`; `respond(incident, response)`:
  - `"storyline"`: a Feud with the call-out target (`suggest_partner`) via `Storylines.start`, heat +8, morale +6, opinion +3 (needs a storyline slot).
  - `"fine"`: `get_fine(w)` charged to Finances as income category **Fines** (`Finances.record_income`), morale -8 / opinion -6 (x1.5 for a Star); a slam or shoot
    is a small board boost, but the roster notices.
  - `"warn"`: `warnings` +1, morale -3, opinion -2; each warning makes the next incident less likely; warnings fade after `WARNING_FADE_DAYS` (90) (`monthly_update`).
  - `"ignore"`: free; a slam or shoot hurts board confidence and sponsors and a shoot leaks a dirt-sheet post.
  `daily_update()` auto-ignores an open incident after `LEAVE_OPEN_DAYS` (7) (outcome "Left for a week ...").
- **Scouting** (`Scouting`): `get_notes(w, is_prospect, limit)` writes notes (ceiling, how finished, standout and weak stats, injury-proneness and gimmick
  fit for good scouts, age, family). How many: `get_note_count()` = 2 + 3 x `Staff.get_scouting_strength()`. `monthly_update()` posts the best prospect's notes to
  the inbox when a Scout is on staff.
- **Hooks**: `advance_day` -> `Social.daily_update()`; new week -> `Internet.weekly_update()` + `Social.weekly_update()`; new month -> `Internet.monthly_update()`,
  `Social.monthly_update()`, `Scouting.monthly_update()`.
## Finance trend lines (`Finances.CHART_SERIES`, phase 9)

No new saved data: the chart reads `FinanceState.months` (the last `MONTHS_KEPT` = 12 completed months, each `{label, income, expenses, income_total, expense_total, net}`).
`Finances.CHART_SERIES` lists the lines - `{id, name, kind ("income" / "expense" / "net"), categories, color, on}`: Ticket Gate (Tickets), Merch (Merchandise), TV / Streaming (TV Rights + Streaming + PPV Buys),
Sponsor (Sponsorship), Wages (Wages + Royalties), Travel / Venue (Travel + Venue Hire), Production (Production), Staff (Staff) and Net Profit. `get_series_values(series)` adds a line's categories up for every month;
`get_month_labels()` names them; `get_chart_series(id)` looks one up. `on` is only the starting state - the Finances screen remembers the player's choice.
## Market: regions, venues, saturation, flagships (`Market`)

`Market` (`simulation/market.gd`, static) decides **where** shows are and **how many people come**. Saved
state: `Promotion.home_region`, `GameState.region_reputation` (region → float 0–100), and `Show` /
`ShowSeries` `venue` / `region` / `is_flagship`. Everything else is computed.

**Phase 95 (save v38 unchanged - Rival.territory_losses is a new export with a default; region names are the same String fields):**
the six regions below became FOURTEEN world territories. `Market.REGIONS[name]` = `{"group" (North America / Europe & Africa / Asia &
Oceania - REGION_GROUPS), "at" (Vector2 on a 1000x500 equirectangular map), "styles" (loved MatchEngine.STYLES), "flavour" (words),
"cold" (a style it dislikes), "size" (appetite multiplier), "indies" (local scene presence), "scout" (Scouting territory, "" = none)}`.
`STARTING_REGIONS` (the four US ones - `pick_home_region`), `LEGACY_REGIONS` (Northeast→US East Coast, Southeast/Southwest→US South,
Midwest→US Midwest, West Coast→US West Coast, Overseas→Japan; `normalize_region`), `NATIONALITY_REGIONS` (`get_region_for_nationality`).
Travel: `get_distance` (x wraps), `get_travel_factor` = 1 + distance / `TRAVEL_DISTANCE_SCALE` (≤ `TRAVEL_MAX`); `get_pull` × `get_distance_draw`
(`DISTANCE_DRAW_LOSS` by tier). Culture: `get_culture_crowd_bonus(region, match)` (+`CULTURE_BONUS_FULL` 0.2 / `_PART` 0.1, -`CULTURE_PENALTY`
0.1 unless `CULTURE_EXEMPT_TIERS`). `get_ratio` × `get_region_size`. Market share: `get_market_share(region)` → `{"entries": [{"kind"
("you"/"rival"/"indies"), "name", "presence", "share", "color", "rival"}] (biggest first), "you", "rivals", "indies", "dominant"}` from
`get_player_presence` / `get_rival_presence` (constants `SHARE_*`, `RIVAL_REACH`, `tv_reaches`). **`Rival.territory_losses`** (Dictionary
territory → 0-`MAX_EROSION`): ground your good shows took (`after_show`, `EROSION_PER_SHOW`), recovering `EROSION_RECOVERY` a month.
`upgrade_legacy_regions()` (from `GameState` load) renames old region strings everywhere and merges `region_reputation`. Twenty new
named venues; `REGION_LANGUAGES` covers the non-English territories. `Scouting.get_territory_for_market / get_unassigned_scouts /
deploy_to_market`. UI: `WorldMapView` (`ui/world_map_view.gd`, signal `region_selected(region_key)`), `UITheme.MAP_OCEAN / MAP_GRID /
MAP_NEUTRAL`.

- **Regions** (`REGIONS`: Northeast, Southeast, Midwest, Southwest, West Coast, Overseas, each with a `travel`
  factor). A preset has a fixed home (`PromotionPresets.PRESET_REGIONS`); a custom promotion gets a random one
  (never Overseas) in `start_new_game`. **Region reputation** starts at `HOME_REPUTATION` (Global 85, National 70,
  Regional 70, Independent 60 - 60 / 45 until 2026-10-11) at home and `AWAY_REPUTATION` (30 / 18 / 10 / 5) elsewhere, and is shown only as a tier
  (`get_reputation_tier`). `get_pull(region)` = 0.6 + 0.55 × reputation/100 is a crowd multiplier. An away show
  costs `get_travel_cost` (15% of a show's production × the region's travel factor; category **Travel**).
- **Venues** (`VENUES`): Community Hall (0.4× seats, 0.7× hire cost per seat), Arena (1×, the usual), Large Arena
  (1.5×, 1.2×), Stadium (2.5×, 1.5×). Seats = `Finances.get_capacity(show_type)` × the venue's factor.
- **Attendance** (`Finances.calc_attendance`, shared by `record_show` and the event page's forecast
  `estimate_attendance`): *demand* = the old fill formula × region pull × saturation multiplier × a hot-card bonus
  (draw above 0.55) × 1.35 for a flagship, as a fraction of the show type's **usual** crowd; attendance =
  min(venue seats, demand × usual crowd). So a bigger venue only sells more when demand exceeds the usual
  arena - practically a flagship or a red-hot card - and a smaller hall sells out cheaply.
- **Saturation** (`get_load(region, day, exclude)` — computed from `GameState.events`, nothing stored): each
  show in that region in the 28 days before `day` adds its `LOAD_WEIGHTS` weight (House 1, TV 0.6, Main Event 1.5,
  PPV 2, Web 0.3); completed shows and still-to-come ones count, cancelled and never-run ones don't. Divided by the
  tier's `APPETITE` (Global 12, National 9, Regional 7, Independent 5) that is the ratio: under 0.4 **Fresh**
  (+5% tickets), under 0.85 **Healthy**, under 1.15 **Busy**, above **Oversaturated**; over 0.85 each extra 1.0 of
  ratio costs 45% of the crowd, capped at 35%. A flagship suffers half; a Web Show (streamed) none.
- **`after_show(show, stars, card_names)`** (event page, after a show is run): the region learns your name a little
  (0.6 + 1.2 × (stars − 2.5), +1 for a sell-out, ×1.5 for a flagship, ×1.5 away, harder to grow when already
  known); returns notes for the inbox. **`monthly_update()`**: a region without a show for 60 days (home: 90)
  loses 1 reputation.
- **Flagship** (`check_flagship(show)`): only a PPV or Main Event that is not over, and no other flagship within
  `FLAGSHIP_SPACING` (60) days. It sells ×1.35 crowd, ×1.25 price, ×1.4 PPV buys, ×1.3 merchandise and costs ×1.25
  to stage. **Judged** in `after_show`: each of the `TOP_STAR_COUNT` (5) most over healthy wrestlers (popularity ≥ 55,
  `get_top_stars`) not booked on the card (`get_excluded_stars`) loses 8 morale and 4 opinion of you; 4.0+ stars
  lifts fans (+6), board (+4), sponsors (+4) via `Boardroom.record_boost`; under 3.0 hits fans (−8), board (−8),
  sponsors (−5).
- Report keys added to `Show.finance_report`: `travel`, `region`, `venue_name`, `saturation`, `flagship`.

