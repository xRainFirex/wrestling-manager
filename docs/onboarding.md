# Wrestling Manager — Onboarding

## What this is

A wrestling promotion management sim being built in **Godot 4.7**, GDScript only.
Genre/inspiration: **Extreme Warfare Revenge / TEW** for the simulation depth
(worked outcomes, booker-controlled results, stat-driven match quality), **Football
Manager 24 (WTCS Gold skin)** for the visual style — dark navy UI, gold accent,
sidebar + top bar shell, FM-style data tables and player-profile layout.

**The user is a total beginner with Godot.** They learned the engine over the
course of building this project from scratch. Keep explanations concrete,
name the Godot concept being used (signals, autoloads, `Tree` control,
`PopupPanel`, theme cascading, etc.) the first time it comes up, and don't
assume prior engine knowledge. They're comfortable with the *scripts* we've
already written together — the friction has historically been in the
**editor** (scene structure, attaching scripts to the wrong node, forgetting
to save before running). See `ROADMAP.md` and `architecture/godot_gotchas.md`
for recurring failure patterns worth pre-empting.

All `.gd` and `.tscn` files have been uploaded alongside this doc — this file
and its companions (`architecture/`, `data_models/`, `ROADMAP.md`)
describe *how they fit together and why*, which isn't always obvious from
the code alone.

## Read next, in this order

1. **architecture/** (start at `INDEX.md`) — the app shell, navigation pattern, theming, and the
   recurring Godot gotchas we hit (and fixed) repeatedly. Read `core.md` and `godot_gotchas.md`
   before touching any UI screen.
2. **data_models/** (start at `INDEX.md`) — every `Resource` class (`Wrestler`, `Title`, `Show`,
   etc.), what each field means, and which systems are stubs vs. fully wired.
3. **ROADMAP.md** — what's explicitly unfinished, what was flagged as a
   "next step" but never started, and known inconsistencies to fix.

## Core design principle (don't relitigate this)

**Wrestling is a worked performance, not a competitive sport.** Match winners
are chosen by the player (the booker), never randomly determined. The
simulation's job is to judge *how good* a match was given that predetermined
outcome — not to decide who wins. This was a deliberate correction made
early in development after an initial (wrong) build had winners determined
by a stat-weighted coin flip. `MatchEngine.book(match)` (any match; `book_match(a, b, winner)` is the 1v1
shortcut) is the current, correct API - the winning side is always given.

## Current feature status (high level)

**Solid and working:**
- Roster generation (size set by the promotion's tier - Independent 10-16 up to Global 34-44,
  `Promotion.ROSTER_RANGES`; a custom promotion uses the size you pick - with a full FM/EWR-style
  stat block — see `docs/data_models/`)
- Match booking + simulation (star ratings for Quality/Crowd/Overall,
  booking-credibility penalty for unbuilt upsets)
- Wrestler profile page (full stat display, editable moves, manager
  assignment, career history)
- Titles system (create/vacate/retire/delete, reign tracking on both the
  title and each holder's profile, smart vacate flow when neither combatant
  holds the belt). Singles, Tag Team, Trios and Stable titles (`Title.TEAM_TYPES`), with Men's /
  Women's / Open divisions.
- Condition/injury loop: matches lower condition, daily rest restores it,
  and injury chance rises as condition falls (scaled by a hidden
  `injury_proneness`). Injuries heal and contracts count down each Monday;
  injured wrestlers can't be booked. A few injuries are serious (months out, and sometimes
  career-ending).
- Events system (unified TV Show/House Show/Web Show/PPV/Main Event scheduling,
  card building, running a show simulates every match and updates title reigns). The Events screen has
  **Calendar**, **Series**, **Market** and **Archive** tabs: one-off shows are picked on a calendar; a **weekly series** (a TV deal's
  show, a weekly House Show or Web Show) keeps its next four episodes on the calendar until you end it. A
  **TV deal** is one weekly episode on a fixed night and every TV Show airs under one (slots by tier:
  Global 3, National 2, Regional 1, Independent 0 - independents run Web Shows and weekly House
  Shows); a night you don't run costs pay and TV confidence. Each match and segment has a **length in
  minutes** and each show type has a **running time** to fill (Web 30-60, House 60-90, Main Event 90-150, TV 120-180, PPV 180-240 - `Shows.RUNTIME`): too thin
  is dead air, too long is overtime (see the Running Time card on the event page). Each show has a **venue**
  (Community Hall to Stadium) and a **region**: how well known you are in a region (a tier) sets the crowd, an
  away show costs travel, and **too many shows in one region in four weeks saturates it** (fewer tickets; a quiet
  region is a few % hungrier). The **Market** tab of Events shows every region. A PPV or Main Event can be marked
  a **flagship** (bigger crowd, higher prices; your top stars must be booked on it and it must be 4 stars or
  better to please the board, or it backfires).
- Creative resistance: a **Star** booked to lose to someone well below them (or a champion booked to drop the belt) may object, depending on how they feel
  about you. The event page shows a **Backstage Concerns** forecast, and pressing Run Show asks how to handle each objection: **change the finish** so they win,
  **promise** them something, **force it** (they are furious and may walk out for 2-4 weeks), or **scrap the match**. A wrestler with a **creative control clause**
  (an option in their contract, a little cheaper) always objects, and overriding them is a breach of contract. A walked-out wrestler can't be booked until they return.
- Rivals, ratings and bidding wars (Business → **Rivals**): five rival promotions share the world, each with a roster, a fan base, a
  show quality, money and a weeknight TV show; they sign free agents, rise or slip a tier, and small ones fold (freeing their wrestlers)
  while new ones launch. Every TV Show you run earns a **rating**; each Monday the week is written up, and when a rival airs on the same
  night as your show you have a **ratings battle** (judged against what each promotion's size should earn): win it and the network is
  pleased, lose it and it isn't. Rivals also **bid** for the free agents you want (a bid is the price to beat and stands 28 days: sign
  them first or they go), and **court your wrestlers** whose deals are running out or who are unhappy: renew them (the bid is the
  price to beat) or they leave for the rival when the deal ends.
- The modding framework (phase 29, save v35; extended in phase 31, save v36, with staff.json/storylines.json/rivals.json/moves.json - see docs/data_models/): a mod is a folder of JSON under user://databases/<name>/ (promotion.json/titles.json/wrestlers.json, all optional, partial worlds fine) - see simulation/importer.gd Importer (list_mods/validate/apply_wrestler_overrides/build_titles/build_promotion/export_template). GameState.start_new_game gained a mod_name param, applied right where the roster/titles are generated so families/relationships build against the final roster (Families.create_starting_families gained a protected_names param so a mod wrestler can't be renamed by it). New Game wizard: start_screen.gd's Database step (only shown when mods exist) + ui/import_log_popup.gd ImportLogPopup. Wrestler/Promotion portraits: simulation/portraits.gd Portraits, Wrestler.portrait_png/Promotion.logo_png, shown on the wrestler profile and the top bar logo slot.
- The interactive awards ceremony and the championship lineage (phase 28, save v34): Wrestler of the Year and Rising Star of the Year are now your call - Career.yearly_awards shortlists nominees and opens a ceremony (GameState.awards_state) on the Profile screen's Awards card instead of picking for you (Career.choose_award); leave it a month and Career.resolve_stale_award_nominations picks the strongest nominee for you. Winners get Wrestler.accolades and a momentum boost. Every title page shows a Championship Lineage timeline (ui/lineage_timeline.gd LineageTimeline, built from simulation/lineage.gd Lineage.get_timeline) - each reign sized by how long it lasted, with the star rating it was won with (TitleReign.won_rating).
- Scouting territories and tryout matches (phase 27, save v33): assign a Scout a territory (StaffMember.scout_region, one of NamePool's four demographic banks) from their profile to bias new free-agent arrivals towards it (FreeAgency._pick_territory_bias) and get a bimonthly report on the best ones (Scouting.territory_monthly_update). Book a free agent a one-off dark-match tryout (Tryouts.book) from their card - paid at their usual rate, no contract; event_detail_screen._run_show lends them a roster spot for just that show (Tryouts.apply_for_show/restore).
- Demographic name banks and gimmick-aware aliases (phase 26, no save change): NamePool now has four weighted (50/20/20/10) name banks - anglo, latino, japanese, german - so a wrestler's name and nationality always come from the same one (get_random_identity). The persona popup's "Suggest a name" button offers gimmick-flavored ring names (NamePool.suggest_ring_names / Personas.suggest_ring_names). 17 new gimmicks join the catalogue (37 total, Gimmicks.CATALOGUE), three of them the first with "side": "Tweener".
- The Locker Room Leader and backstage discipline (phase 25, save v32): name a respected veteran as your Locker Room Leader (LockerRoom, Locker Room screen's Leadership & Discipline tab) to soften money troubles, cool arguments and calm the young down. No-shows, stiff work and brawls (Discipline) join online outbursts as incidents you answer - now with a suspension (Wrestler.suspended_until_day) and termination for cause alongside warn/fine/ignore.
- Time-Limit Draws and Card Expectations (phase 24, save v31): book a draw as a match finish (MatchTypes.is_draw) - both sides keep their popularity and momentum, see MatchEngine.book. Every promotion has a house style (Promotion.style) the event page's Card Expectations card measures the card against (CardExpectations). The Match Builder can hide wrestlers already booked tonight, and keeps an unfinished match as a draft on the show (Show.match_draft).
- Rematch fatigue and the Archive (phase 23, no save change): Matchups (get_history, classify, head_to_head_text) reads how often the same pairing has been seen: a stale rematch costs crowd stars, a first meeting or a rubber match gains them, and MatchEngine.book applies it (ctx["no_matchup"] turns it off in tests). The match builder shows the same reading as an advisory. EventArchive feeds the Events screen's Archive tab.
- Personality and mentorship compatibility (phase 22, save v30): Wrestler.personality (Personalities) and Mentorship.get_compatibility (personality + side + style). Good pairs train better; clashing ones are stunted and suffer monthly fallout (bad habits, rows, a collapsing mentorship) - see Mentorship.run_fallout.
- Promo intents and masked storylines (phase 21, save v29): a Promo or Interview can be booked with an intent (Hype Self / Put Opponent Over / Build Upcoming Match / Call Out Talent; Storylines.INTENTS, Storylines.apply_intent), and an Interview must name an employed Interviewer. A wrestler can work under a mask (Wrestler.masked, a masked key on every persona, Personas.set_masked / unmask). The two masked storylines are Storylines.MYSTERY (ends with a Reveal segment) and Storylines.UNMASKING (ends with a Mask vs. Hair stipulation match).
- Running order and card flow (phase 20, save v28): the event page's Running Order card mixes matches and segments and you move them with Up / Down (the last match of three or more is the main event). CardFlow holds the rules: dark matches (TV Shows and PPVs; pre-show, outside the running time and ratings), the opener bonus, main event premium, death spots and cool-downs (Pacing), double-booking warnings, and template slots (Auto-Fill Structure / Copy Last Week's Layout). Booker's Notes are saved on the show.
- Match builder overhaul (phase 19, save v27): booking popups (match, segment, post-match angle) are `OverlayPanel`s - drawn over the whole window, not separate OS windows, so they survive alt-tabbing. The match builder is wide: sides in columns, click a wrestler's card to make their side the winner, a "Takes the fall" button on losers in three-way-plus matches, gold stars on champions, and an Edit link on unrun matches, segments and angles.
- Locked frames everywhere (phase 18): Development (Trainees, Scouted Prospects, Academy Facilities), Boardroom (Board & Objectives, Stakeholders / Confidence, Financial / Club Status - three tabs), Locker Room (Relationships & Grudges, Gimmick Satisfaction, and since phase 25 Leadership & Discipline), Medical (Overview, Treatment) and Training (Overview, Regimens) are tabbed; every other full-page screen except the event page uses `UITheme.scroll_frame`. A new screen: a scene with one full-rect `Page` VBox, built with `UITheme.rebuild_frame` or `scroll_frame`; a Tree that should scroll on its own gets `UITheme.fill_tree` + `fill_chain`.
- Locked tabbed screens (phase 17): the wrestler profile (Overview, Attributes & Styles, Gimmick & Personas, Contract & Promises, Relationships, Career History; for someone not on your roster only Overview, Attributes & Styles, Relationships and Career History), Titles (Active Championships, Vacant / Inactive, Title History - three tabs) and Storylines (Active Storylines, Writers' Pitches, Past Archives, and since phase 50 Schedule & Card Flow) are built with `UITheme.locked_page`: nothing scrolls except a `Tree` or the body's `scroll_body`.
- Top bar context and day one (phase 16): the search box shows the page you are on (`UIManager.set_context`, `Breadcrumb`) with a subtitle row; new screens should be built with `UITheme.locked_page` (tab bar left, actions right, a body that only scrolls internally). A new game opens with the owner's welcome memo (`Welcome`) and day-one dirt sheets and fan posts.
- Media, legends and the Hall of Fame (phase 15, save v26): `Media` (Internet -> Media tab) - outlets offer appearances for your wrestlers and the result depends on their poise; `Legends` - book a retired legend as a special guest on a show (event page card: crowd, draw, momentum or title prestige, for a fee); `HallOfFame` (Alumni -> Hall of Fame tab) - YOU choose up to three legends each November-December after staff nominations in the Inbox, the ceremony is on 1 January, and passing over a deserving legend hurts your reputation with the fans and sponsors.
- The women's division (phase 14, save v25): wrestlers are Male or Female; `Divisions` decides whether men and women may work matches together (Never / Rarely / Freely, defaulting from the promotion's size; edit it on Titles -> Divisions), titles have a Men's / Women's / Open division, the roster has a division filter, and the Settings switch "Include women wrestlers" turns the whole thing off for new games.
- Attitudes, pitches, mentors, staff meetings and production (phase 13, save v24): `Resistance` labels wrestlers "Selfless veteran" (will lose to a rising star without a fuss, shown on the event page's Team Players card) or "Selfish star" (less patient); `Pitches` lets wrestlers bring you feud / push / tag team / stable ideas as requests; `Mentorship` pairs 34+ veterans with under-25s (wrestler profile, Mentorship card); `StaffMeeting` posts a monthly report from your staff to the Inbox; `Production` (Finances -> Production) is four upgrades that cost money and upkeep, lift every crowd and satisfy TV networks.
- Ring names and alter-egos: every wrestler has a real name (which never changes) and a **ring name** - what the fans call them. On a wrestler's profile, **Ring Name and Personas** lets you give them an **alter-ego**: the same person as a second (or third) character with its own ring name, gimmick, face/heel side and its own fans - the Mick Foley way, instead of a second worker. Each persona keeps its own fan reaction and staleness: the one you use by default moves with the fans, one that isn't working is frozen and slowly forgotten. On a show's page, a **Personas** card lets you choose who works that show as whom (the card previews the name); results, angles, the show report and title holders then use the persona's name, and it is switched back afterwards. **Change ring name** is display-only: it costs a show's wage, the fans lose a little of their reaction while they learn it, and it can only be done every 90 days.
- Post-match angles, pacing, audibles and the show report: on an unrun match, **Add post-match angle** books a *beatdown* (the winners attack the losers), a *run-in save* (someone from the back saves them) or a *staredown*. It runs straight after the match, counts towards running time, builds heat in any storyline between the people involved and moves their morale and momentum. The card's **pacing** matters now: several hot matches in a row leave the crowd worn out and the next match (worst of all the main event) gets less from them; a **Cool-Down** match lets a tired crowd recover and fires it up again for the next match. Matches can also go **off script**: an injury in the ring, a botch or a miscommunication can change the finish on the night - title matches included - and you get an incident report in your inbox. Tired or shaky workers and a poor referee make it likelier, a good referee less. You stay in control: **Protect the finish** on a match stops the winner being overturned (an injury still can force a change) at a small cost to its quality, and the audibles switch in Settings turns them off completely. Every show now ends with a **Show Report**: the crowd's reaction match by match, how the night went in words, the MVP and standout performers.
- Match directives and finishes: when you book a match you can choose how it is **worked** - *Work Safe* (half the injury risk, but it can't rate above 3.5 stars), *Steal the Show* (a better match and hotter crowd, but far more wear and injuries, and tired workers can't manage it), *Squash* (2-4 minutes, a huge momentum boost for the winner, the loser buried a little, hardly any wear) or *Cool-Down* (a gentle filler) - and how it **ends**: *Clean Pinfall*, *Submission*, *Count-Out*, *Disqualification* or *Interference / Screwjob* (pick who gets involved). You still choose the winner. A finish that isn't clean **protects the loser** (they lose less popularity, no momentum, no morale, and an upset is more believable) at the cost of about a quarter to half a star of the match's rating - unless it is part of a storyline. A DQ or count-out never changes a title hands, and a star won't object to losing that way. Squashes and cool-downs barely count towards the show's rating.
- The Inbox now reads like an email client: every message has a **From** (Medical Department, The Board, your Head Trainer by name, a wrestler asking for something ...), a To and a Date, and the people, titles and groups named in it are **clickable links** (with a Mentioned row of chips underneath) that jump straight to their profile. On **Finances -> Income and Spending** a multi-line **trend graph** shows the last 12 months of ticket gate, merch, TV/streaming, sponsors, wages, travel/venue, production (and staff and net profit): click the chips to switch lines on and off, and hover the chart for exact figures.
- Contract types, loyalty and merch cuts: a wrestler's deal can be **Written** (standard), **Verbal** (about 6% cheaper and free to end, but a rival can sign them at any time with no notice) or **Exclusive** (about 10% dearer, no rival can bid for them, dearer to end early), chosen in the negotiation popup. You can also give a wrestler a **merch cut** (0-15% of the merchandise sold at shows they work, paid as Royalties): big sellers value it, and it lowers the wage they ask. Every wrestler and member of staff now has a **Time with Company** (roster Contracts/Career tabs, tag teams, profiles) and an **opinion of the company** beside their opinion of you: pay, fair treatment of others, how long they have been here and how the promotion is doing move it, and a wrestler who has lost faith in the company won't negotiate.
- The Internet (Business/Personnel sidebar -> **Internet**): three tabs. **Dirt Sheets**: five news outlets write about you every Monday - show reviews, signings, injuries, unhappy wrestlers - and some print *rumours* that may or may not be true (settled four weeks later; a run of good or bad press nudges sponsors and fans a little). **Fan Feed**: six kinds of fan (Marks, Purists, Casuals, Haters, Old-timers, Insiders) post after your shows, with Agree/Disagree counts (your click counts too) and a pulse card showing how each group feels. **Incidents**: an unhappy or outspoken wrestler may post something online; a popup asks how to handle it - **channel it into a storyline** (a warm feud), **fine them** (money for the promotion, but they resent it), an **official warning**, or **ignore it** (free, but a slam or shoot embarrasses the board and sponsors). Decide later leaves it waiting in the Incidents tab for a week, after which it is ignored. Academy prospects and trainees now have **Scouting Notes** (more and better ones with Scouts on staff), and a Scout writes up the best prospect in your inbox each month.
- Turns, standalone segments and brands: a segment can be **standalone** (no storyline: fills airtime, builds no heat). A
  wrestler's profile has a **Turn** button: turn on the spot (the fans are confused for about six weeks) or **repackage**
  them off TV for 2-4 weeks and bring them back cleanly (see the preview before you commit). **Personnel > Brands**
  splits the roster into two or three brands by a draft lottery, a balanced split or by hand: a branded show books its own
  brand's wrestlers plus up to two guests from another brand, PPVs and Main Events are open to all, a title with a brand is
  defended on that brand's shows, and a **draft** (every 90 days) reshuffles the roster (tag teams and stables stay together,
  brand champions stay put). Brand selectors are greyed out until you split. A split promotion can run more shows in a region
  before it is saturated.
- Start screen and New Game wizard: launching opens a main menu (Continue /
  Resume, New Game, Load Game, Quit). New Game is three steps — create your
  booker profile (name, date of birth, nationality, avatar or uploaded image),
  choose a promotion (take over one of five presets, or create your own with
  a name, wrestling style, roster size and colour), then confirm. The
  promotion's name/colour and your avatar show in the top bar.
- Navigation and tabbed screens: the top bar has browser-style **< Back / > Forward** buttons (right-click
  for the last ten pages; Alt+Left / Alt+Right work too) that remember which wrestler/title/show was
  open and which tab you were on. The Staff, Roster and Finances screens are **tabbed** (a fixed header
  and tab bar; only the tables inside scroll): Staff has one tab per group plus Job Market, Roster has
  Overview / Contracts / Condition / Character / Career, Finances has Overview / Income and Spending /
  Deals / Production / Shows / Ledger, Events has Calendar / Series / Market / Archive. The big top-right button is always Sim / Go to Show.
- Staff screen (sidebar → Staff): a backstage crew of seventeen roles, grouped (In the Ring, Creative, Talent Development, Support, Business), that you hire
  from a monthly job market (or from your own roster - a veteran can hang up their boots and join the staff) - renew or release — Road Agents improve matches,
  Referees make them more consistent and slightly safer, Announcers heat up
  crowds, a Head Booker (phase 51; its effects are not yet wired into the game - see ROADMAP.md) runs creative, Writers make stars faster, sharpen storyline segments and pitch storylines,
  Interviewers make promos and interviews land, Production Managers
  make shows look better to TV, venues and sponsors, Head Trainers / Development Coaches / Strength
  Coaches / Promo Coaches develop ring skill, physical and character stats (and each can take two wrestlers one-on-one),
  Physios cut injuries and speed recovery, Talent Relations keep the locker room
  happy, Scouts improve the free-agent pool and how accurately you see a free agent's ability and potential, Marketing Managers boost
  merchandise and sponsor offers, Accountants trim overheads, and Managers
  boost the wrestler they're assigned to (on the wrestler's profile). Staff
  have ability (stars), salary, contract, morale (unhappy staff work worse and
  leave) and a hidden loyalty; a tier-based limit caps headcount. Salaries are
  a monthly expense on the Finances screen, and Boardroom "backstage staff"
  confidence follows real staff morale. Click any staff member for a Football-Manager-style profile: 27 attributes (coaching styles,
  working with youngsters / veterans, judging ability and potential, adaptability, determination,
  discipline, motivating, knowledge...), a personality and a settling-in period. See the data_models docs' Staff section.
- New games start with a few tag teams, trios and stables already formed, and the roster size varies
  with the promotion's tier (Independent 10-16 up to Global 34-44; custom promotions use the size you enter).
- Finances screen: cash, monthly profit and loss (with a chart), income and
  spending by category, TV deals (one weekly show each) and sponsors you can sign from offers, and
  show-by-show profit. Shows earn tickets, merchandise, TV fees and PPV buys
  (attendance depends on the card, fan and venue confidence) and cost wages,
  venue, production and medical bills; the roster costs a weekly retainer and
  the promotion monthly overheads. The event page shows each show's finances;
  Home has a Cash tile; the board has a "stay in the black" objective.
  Real dollar amounts are shown (unlike confidence, which is tiers only).
- Boardroom screen: how the board, fans, TV network, venues, sponsors, roster
  and backstage staff feel (confidence + long-term reputation as tiers, pip
  meters and Rising/Steady/Falling trends), the board's six objectives and a
  job-security verdict, a state-of-the-promotion summary and a feed of recent
  developments. The numbers really move: show quality, cancellations, gaps
  between shows, injuries, wrestler morale and top-star popularity all feed in
  (see the data_models docs' Boardroom section). Home shows a Board Confidence tile.
- Storylines (sidebar → Creative → Storylines): running angles — Feuds, Title
  Chases, Betrayals (the betrayer changes side) and Pushes — that move through
  stages and build **heat**. You book segments (promos, interviews,
  confrontations, ambushes) with **Add Segment** on a show's page; matches between
  the participants feed the storyline automatically; the last stage is a payoff
  match. Heat makes those matches' crowds hotter and sells tickets, fades if you
  neglect the storyline, and decides the grade (Classic / Success / Mixed / Flop)
  when it ends, which affects the wrestlers, fans and network. Winners are still
  always chosen by you. Writers pitch ideas each week and add storyline slots.
  See the data_models docs' Storylines section.
- Match types: a card can hold any match the **Add Match to Card** popup offers - 21
  formats (Singles, Tag Team, 6/8/10-man tags, 2v1 / 3v1 / 3v2 / 4v3 handicaps, Triple
  Threat, Fatal 4-Way, 5- and 6-Way, multi-team matches, Battle Royal, Royal Rumble,
  Gauntlet, Elimination Chamber, War Games) crossed with 26 stipulations besides Standard (Steel Cage,
  Hell in a Cell, Ladder, Tables, TLC, Street Fight, Hardcore, Last Man Standing, I Quit,
  Submission, Iron Man, First Blood, Casket, Barbed Wire, Inferno, Mask vs. Hair, Briefcase Ladder ...). Each has its own
  crowd, injury, staging cost and skill emphasis; spectacles pay off best when they end a
  storyline, and a gimmick loses its shine if overused. Team titles can now be defended.
  See the data_models docs' Match types section.
- Tag Teams / Stables (sidebar → Personnel): form Tag Teams (2), Trios (3) and Stables
  (3-8), build **chemistry** by working matches together (it makes their side better in
  the ring and sells tickets when all of them are on the show), keep faces and heels
  apart, and watch for unhappy members walking out. Fill a match's side from a team in
  one click. See the data_models docs' Tag Teams and Stables section.
- Inbox (sidebar): messages about what is happening - injuries, shows today, results, the board's
  mood, cash, contracts, storylines, academy graduates. Unread ones show in the sidebar
  ("Inbox (3)"); "Open" jumps to the relevant page.
- Medical: the injury ward (pay for treatment to shorten a recovery) and a fatigue watchlist (put
  worn-out wrestlers on rest - they recover fast but can't be booked). Physios help.
- Training: set each wrestler's focus (ring skill, psychology, physical, character) and intensity
  (Light / Normal / Heavy - heavy develops faster but drains condition every day). Coaches decide how
  much it is worth. Development shows how far each is from their potential.
- Development (the academy): sign young prospects (scouts find better ones), your coaches develop
  them fast, promote them to the roster when they're ready. They cost a small monthly stipend.
- Feuds: your running feuds and the head-to-head history between wrestlers from past shows, with
  suggestions for rivalries worth a feud.
- Settings (hamburger menu): fullscreen, interface size, autosave (its own slot, weekly or monthly),
  whether matches can go off script (audibles) and whether new games include women wrestlers. F5 quick saves,
  F9 quick loads. The top-bar search finds wrestlers, titles, storylines, groups, shows, staff, free agents
  and academy prospects.
- Free Agency screen (sidebar → Talent → Free Agency): a pool of unsigned
  wrestlers (sortable table with ability, scout-estimated potential, age, wage);
  click one to read the report and **negotiate a contract** (wage, length in years, and
  optionally a promise; signing fee, roster cap by tier). Scouts make the pool bigger and
  better and the estimates more accurate. A wrestler's profile has a **Release Wrestler**
  button (severance is paid, titles are vacated, upcoming matches cancelled, and the
  locker room, the talent market and the fans react in proportion to how influential
  they were). Free agents who sign with rivals stay in the world and come back; new
  young talent arrives every month. See the data_models docs' Free Agency section.
- Relationships and gimmicks (see docs/data_models/, "Relationships and gimmicks"; sidebar -> Personnel ->
  Locker Room): wrestlers have friends and enemies (family, teammates, old feuds, backstage arguments) that grow
  and fade; bitter enemies **refuse to work together** (you can't book them in one match, team or
  storyline), people who merely dislike each other make stiffer, riskier matches, and you can **sit them
  down** to make peace. Every wrestler has a **gimmick** (37 characters in `Gimmicks.CATALOGUE`) that suits them well or badly; the
  fans' reaction (which follows a slowly changing trend for each gimmick and goes stale after 18 months) and the
  wrestler's own feelings about it both matter - a gimmick the fans love makes them a bigger draw, an unhappy
  wrestler loses morale and asks to change it. Friends of wrestlers may ask you to sign them.
- Contracts, careers and families (see docs/data_models/, "People over time"): everyone
  ages on their birthday month and their stats rise and fall with age; wrestlers may
  retire (old age, or a career-ending injury) and go to the **Alumni** screen (still
  viewable, marked Retired), and some become staff. Wrestler contracts run for years and
  staff for months; they are **negotiated** (offers, counter-offers, three strikes),
  **expire** (people leave if you don't renew - you get warnings) and letting people go hurts
  how everyone feels about you (each person's **opinion of you** can make them refuse to sign
  again). Wrestlers make **requests** (a raise, to leave, to sign a relative - answer them from
  the Inbox) and you can make **promises** (a title shot ...) that are kept or broken.
  Wrestling **families** exist (legends, fathers and sons, brothers). Your own page
  (click your name at the top) shows your contract
  with the board (which runs out!), performance ratings, career totals, a journal and awards.
- Save / Load: hamburger menu → Save / Load Game (5 slots + Quick Save, each
  showing the promotion, booker, in-game date and roster size), Quick Save
  (toast confirmation), New Game and Main Menu. See the data_models docs' Save /
  Load section.
- Persistent UI shell (sidebar, top bar, calendar) and a card-based visual
  design system (`ui/ui_theme.gd`): dark navy + gold, a proper type scale and
  fonts, colour-coded stats/roles/status, badges and stat bars, and a Home
  dashboard. **All styling goes through `UITheme` — see architecture/core.md's
  Theming section before touching any UI.**

**Stubbed or placeholder (data model exists, no real UI/logic yet):**
- Staff opinions / next-champion suggestions on the Titles page are simple
  heuristics (fan popularity sort + fan-opinion thresholds); they don't use
  the Staff system.
- Sponsor and TV "deals" are simple contracts (fee, length, renew/lapse) with
  no negotiation - you take an offer or leave it (`Finances.sign_sponsor`). (Always read confidence through `get_reputation_tier()` /
  `get_confidence_tier()` — raw numbers must never reach the player.)
- Manager is a name-string field on `Wrestler` (`manager_name`, matched to a Manager's
  `staff_name`) with a basic assign popup.
- The Head Booker staff role (phase 51) can be hired, but its effect getters aren't called by
  the systems they're meant to change yet - see ROADMAP.md.
(The brand split, once listed here, is built - see "Turns, standalone segments and brands" above.)
**Not started:** nothing in the sidebar is a placeholder any more. What is still shallow, and the
"Not built from phase N" notes for each phase, are in ROADMAP.md.
**Match engine:** `MatchEngine` rates quality from all six styles plus
physical and mental attributes (and condition), crowd reaction from draw and
face/heel dynamics, with random "good night / bad night" swings scaled by
consistency and match quality. See docs/data_models/ for the full breakdown and
ROADMAP.md for what to build next.
