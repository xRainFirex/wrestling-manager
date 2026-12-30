# Roadmap / Known Gaps

Everything here was either explicitly flagged as a follow-up during
development, or is an inconsistency worth knowing about before building on
top of it.

## Highest-value next step

(Revised 2026-09-25 against the code: the Tournaments sidebar entry and one-night brackets (phase 68), the Head Booker's advice on
the title page, match builder and event page (phase 69), crises for Low fans, venues and staff (phase 70), condition changes on match
results (phase 74's wear badge) and key rebinding (phase 65) have all been built and were removed from this list.) Candidates for what
to build next, roughly by value:

- **Use the player profile during play** — since phase 79 the booker's home region, age, standing and booking style matter (home
  draw, locker-room patience, network and board thresholds, media scrums; phase 95 gives a foreign booker their own territory). Still
  ideas: a home-region picker, the booking style mattering outside scrums, the booker's age / nationality in Inbox messages and press,
  and the promotion accent colour used more widely (the world map uses it).
- **Settings depth** — Settings has a display mode (windowed or fullscreen), interface size, autosave (weekly / monthly), audibles, women
  wrestlers, backstage incidents, the fog of war (the new-game default and the running game's) and key rebinding (F5 / F9 quick save /
  load fixed), and the start screen has a Settings button. (Since built: phase 97's audio tab, difficulty presets and three "confirm
  before ..." checks; the difficulty presets were replaced by a starting budget on 2026-10-11.) Not built: music, more confirmations,
  per-screen preferences.
- **Top-bar navigation** (after phase 89, the user's call) — the default is now a top bar (your name's menu; Home, Inbox (n) and Events
  pinned; Personnel / Creative / Talent / Business drop-downs with counts), the sidebar a Settings option "for now" (it may be removed or
  changed). Checked headless: both styles and the switch between them, pinned and menu navigation with the right item lit (a profile
  keeps its group lit), the Inbox and Medical counts, My Profile, the bar fitting at 100 / 115 / 130% interface size (name then Events
  dropped at 130%), and all 24 menu screens within the full-width content area - 0 failures. Not built: an icon strip as a third style,
  hover-to-open for the first menu (Godot's switch_on_hover only moves between open menus), keyboard navigation of the bar, more counts
  (free agents, upcoming shows), and a pass over screens laid out for the narrower sidebar width (they fit, but some may now look sparse).
  (Reworked from the user's feedback: the menus moved out of the top bar - the search header spans it again - into a strip below it of
  eight equal-width square sections whose menus open as square drawers joined to their section. Checked headless: strip flush under the
  top bar at full width, sections 320 px each (246-247 at 130%), each drawer's panel exactly under its section at its width at 100% and
  130%, gold dot on the current page, navigation and lighting, all 24 screens fitting under the strip, sidebar switch - 0 failures.
  Not built: a slide-down animation for the drawers.)
  (Then: your name moved to the strip's end, so it starts with Home; and Home was reworked for the full width - the week strip on top
  with full-height arrows scrolling it a day (Shift a week, the wheel too, "Today" back), then three columns with Needs Your Attention
  the whole height of the first and Latest News filling the last, both scrolling inside. Checked headless: no page scroll bar on a new
  game, a month on, and with a show recap plus three storylines (1,006 of 1,230 px); arrows the strip's height; ›, ‹, wheel and Today;
  nothing past the right edge at 130% (where the page may scroll) - 0 failures.)
- **Inbox rework** (after phase 89, the user's screenshot) — one container with the categories as folder tabs and Mark All Read / Delete
  Read as right-aligned action tabs; a search box over the list; the message in a sub-card; no Mentioned chips, Open or Delete buttons (a
  "Regarding" link in the header instead). Checked headless after 35 days (51 messages): tabs and action tabs placed and working, search
  narrowing to matching rows without rebuilding the box, the Staff tab, Regarding opening its screen, and the strip inside the page at
  100%, 130% and beside the sidebar - 0 failures. (The search covers every message, not just the loaded pages.) (Since built: phase 96
  replaced the tab strip with a category drop-down showing per-category counts, and pinned Mark All Read / Delete Read under the list.)
  Not built: highlighting the search words in the text.
- **Engine and economy tuning** — the balance passes and both three-year, four-tier stress tests (in ROADMAP_ARCHIVE.md; the second
  ran after phase 75's facilities and phase 76's slots and taping existed, though not aimed at them) left Global and National confidence running high once
  established and a big promotion's cash with nothing late-game to spend it on. Revisit `match_engine.gd` (the average roster match was
  last measured around 3.2 stars) after real play.

## Systems that exist but are still shallow

- **Storylines depth** — Storylines exist (see docs/data_models/) with fourteen kinds (Feud, Title Chase,
  Betrayal, Push, the two masked kinds, since phase 56 a Cross-Promotional Invasion against a rival, since phase 62 a Tag /
  Faction War, a Triangle Feud and a Redemption / Return arc, since phase 67 an Invasion and a Mutiny, and since phase 76 a Love
  Triangle and an Injury Angle), promo intents, wrestler demands, a schedule view, a Suggest Storyline Card assistant and merchandise
  from hot storylines (phase 76). Segments have no attendance cost, and a segment can't be run on its own show day without at least one
  match or segment booked. (The Feuds screen exists - sidebar Creative -> Feuds.)
- **Staff depth** — the Staff system covers seventeen roles in five groups, each person with
  a 27-attribute profile, a personality, a settling-in period, a contract they negotiate, and
  a life of their own (they age, gain a little experience, retire from their sixties, and some
  ex-wrestlers join the market - see docs/data_models/). Since phase 51 coaches can take two wrestlers
  one-on-one and a roster wrestler can be hired straight onto the staff; since phase 62 staff have a career history and trophies.
  Not built: **reputation that changes anything** (history and trophies are shown, not used by hiring or salaries - since built: phase
  113), **poaching of staff** (by rivals or by you - phase 53's poaching is wrestlers only; since built: rivals poaching yours, phase 113), a per-role limit (the only cap is total
  slots by tier), **assistant / head roles** (two coaches of the same role just share the strength),
  **promises to staff** (only wrestlers can be promised things), hiring a **trainee** onto the staff, contract
  types or merch cuts for staff, and the attributes **Working with Youngsters / Veterans** only apply to Head,
  Strength, Promo and Development coaches. Referees have no visible presence in match results (Announcers call shows from the
  broadcast booth since phase 78).
- **Backstage staff confidence** on the Boardroom screen follows real staff
  morale (plus injuries), but **sponsors** and the **TV network** are still
  just deals with a fee and a length.
- **Tag Teams and Stables depth** — (since built: phase 110 - group standing, team finishers, leadership challenges, Managers keeping
  groups together; phase 109 - feuding members splitting groups) the groups exist (chemistry, records, titles, side
  bonus, draw bonus, walkouts; since phase 62 a Tag / Faction War storyline). Not built: a stable's members appearing in *standalone*
  segments together (segments are 1–2 people, plus the helper of a post-match angle - only a Faction War's segments bring everyone), stable "power"/heat separate from the members, managers managing a whole
  group, tag-team-specific finishers/gimmicks, splitting a team as a storyline outcome beyond Betrayal, and
  factions' own pushes (Push storylines are single wrestlers). (Interference finishes and run-in saves exist -
  phases 10-11.)
- **Manager** — a wrestler's manager can be a hired **Manager** staff
  member (who boosts that wrestler's draw) or another wrestler (no effect),
  chosen in the popup on the wrestler profile. Not built: managers travelling
  with tag teams / stables, and manager-specific gimmicks or storylines.
- **Match types depth** — 22 formats × 26 stipulations (plus Standard) are bookable, with directives,
  finishes including DQ / count-out / interference and Time-Limit Draws, a title-shot Briefcase Ladder,
  intergender rules, a Mixed Tag Team, named lumberjacks, a real elimination order with timed entries and
  stipulation prerequisites (see the data_models docs' Match types and the phase 10, 24, 48, 49 and 54 sections).
  Not built: a **no-contest** finish, a **brand-specific** match menu, and any effect of a match's **length** on its
  quality (length drives wear since phase 74; tournaments and leagues exist since phase 55). (Since built: all three - phase 111.)
- **Training, Medical, Development and Inbox depth** — all four exist (see
  docs/data_models/). (Since phase 58: training drills, ring rust, surgery or rehab, re-injury risk from `injury_dates`, a monthly academy
  showcase, and trainees' academy deals, loyalty and poaching; since phase 74 body-zone health and named injuries by zone.) Not built:
  **career-long damage** (beyond surgery's small resilience cost and a zone's current health - since built: phase 115's scarred zones;
  also scout style briefs and a Development nav count), **a bookable developmental show** (phase
  76's Academy TV runs itself and isn't a Show on the calendar), scouts being sent
  after a specific type of prospect, and an "attention" badge on the sidebar for Medical / Development like
  Inbox has. (Inbox messages can now ask for a decision: requests, pitches and incidents; demands are answered
  on the Storylines screen.)
- **Roster size and starting groups** — a promotion's roster size varies with its tier and from
  game to game, and a new game starts with tag teams, trios, stables and families (see docs/data_models/).
  (Since phase 75 the board sets roster guidelines.) Not built: the starting groups having **backstories** (why
  they formed) or being named after their members' gimmicks. (Rival promotions with rosters, bids and
  poaching exist since phase 5; see the phase 5 notes in ROADMAP_ARCHIVE.md for what rivals still couldn't do then.)
- **People over time (contracts, lifecycle, families, promises, requests, the booker's career)** — built
  (docs/data_models/, "People over time"), with rival bids and poaching (phase 5), creative-control clauses
  (phase 6), contract types and merch cuts (phase 8), a Hall of Fame (phase 15), interactive awards (phase 28), and
  wage floors, win bonuses, injury protection and poaching from rivals (phase 53).
  Not built:
  * **Contract clauses** beyond wage, length, type, merch cut, creative control and the phase 53 three (no-cuts,
    guaranteed matches or title shots, appearance minimums, release clauses). Staff contracts have no clauses. (Loans with
    rivals and brand trades exist since phase 61; there are still no wrestler-for-wrestler trades with a rival.)
  * A **wrestler's own reasons** for wanting out are two: unhappiness and outgrowing a small promotion.
    Not modelled: jealousy of a rival's push, homesickness, money troubles, family. (Since built: jealousy, homesickness and money -
    phase 114; also trades with rivals and a career-ending injury warning.)
  * **Retirement** (since phase 61: a retirement tour, one "one more run" talk, and a Retirement Match) still has no injury
    retirement warning; a career-ending injury just happens. Retired wrestlers can't be un-retired, and old alumni's stats are frozen.
  * **Wrestlers becoming staff**: a retiree may join the job market (~35%), and since phase 51 you can hire
    a roster wrestler straight onto the staff; there's still no "player-coach" who does both.
  * **Family depth**: no cousins/uncles generated (the relations exist in `INVERSE`), no "legacy" storyline
    or gimmick from a famous parent, no in-ring effect from relatives in a tag team beyond the
    starting chemistry and morale effects.
  * **Promises are a fixed menu** of checkable kinds (eight since phase 61, including a new title, a PPV main event and a
    clean win over a rival) - you can't word your own - and they are only made to wrestlers, not staff.
  * **The booker's contract** has no negotiation beyond one "ask for more"; **a dismissed booker just
    sees the main menu** (there is no game-over screen or new-job offers from other promotions); the
    pay is informational (paid by the owners); Show / Match / Booker of the Year come from show ratings
    only, and only Wrestler and Rising Star of the Year are your call.
  * **The world's wrestlers elsewhere are simple**: since phase 76 their card results move their popularity, rivals have World /
    Television titles and big moments reach the news, but they don't improve in ability, get injured on those cards or have
    storylines; ~150 of them are kept after a few years. (Since built: phase 104 - they train, get injured and have storylines, and
    rivals run up to three weekly shows with real TV deals and tag titles.)

- **Relationships and gimmicks depth** — the first version exists (docs/data_models/, "Relationships and gimmicks").
  Not built:
  * (Since built: phase 109's backstage politics covers most of this list - lobbying, cliques, groups splitting, real heat, friendship
    chemistry and personality clashes.) **Favouring people in booking**: a wrestler with a close friend or a favoured manager doesn't ask for them
    to be pushed, or resent a rival's push, beyond the mood/draw effects; there is **no "politics"**
    (someone with influence who gets a rival buried), and wrestler personalities (phase 22) don't make some
    people more likely to fall out than others (arguments depend only on morale, aggression and alignment).
  * **Pair-specific effects beyond quality and injury**: a feud between real enemies doesn't sell more
    tickets, real heat doesn't turn into storyline heat, and tag partners' chemistry doesn't depend on being friends.
  * **Group dynamics**: a stable's leader can't be challenged for the role, a group with feuding members just loses
    chemistry (they don't leave, split or throw each other out), and there are no cliques. (A Locker Room
    Leader exists since phase 25.)
  * **Staff relationships** are one-sided bonds with a handful of roles (Manager, Road Agent, trainers, Referee,
    Announcer, Talent Relations) and only affect mood and a manager's draw; wrestlers can't like or dislike
    the Booker (the player) beyond `opinion_of_you`.
  * (Since built: phase 112 - gimmick evolution, catchphrases, regional tastes, roster fatigue and nostalgia.)
    **Gimmicks are one per persona**: no gimmick *evolution* (a heel-turn that changes the character), no
    **gimmick matches or props**, no **stables' themes**, no **catchphrases**, and no character tied to a
    **nationality** beyond the two flags. (Since built: alter-egos - phase 12 -, masks and unmasking
    storylines - phase 21 -, and a Turn / repackage button - phase 4 -, whose preview shows when a gimmick
    stops fitting the new side.)
  * **Fan tastes** are one national trend per gimmick (audience segments exist since the fan-segments work, but gimmicks don't appeal
    to particular segments): no regional taste, no fatigue from
    *the promotion* running too many of the same gimmick, no "the fans have forgotten this one" comeback.
  * **Merchandise**: a hot gimmick raises draw and popularity but doesn't directly sell more merchandise (hot storylines do, since
    phase 76).
- **Free Agency depth** — Free Agency has a pool, scouts, negotiated signing and releasing, contract expiry and refusing wrestlers
  (see docs/data_models/), with rival bids (phase 5), territory scouts (phase 27) and per-wrestler scout assignments with the Fog of War
  (phase 42). Not built: a bigger pool of legends, scouting by style, scouting reports beyond ability and potential, and fogging
  academy prospects / rival rosters. (Since built: phase 99's world talent market - territory pools, full filters, a shortlist, interest,
  work visas, open tryout camps and a list of rivals' signable wrestlers.)
- **TV deals, weekly shows and running time** — built (docs/data_models/, "Series and running time"); since phase 76 deals are
  negotiated (fee, length, production standard, time slot) with time slots that matter, episodes can be pre-taped, and since phase 78
  the new show is named on signing. Not built: negotiating the deal's **night**, a network with its own **content rating** or a deal
  that demands a live show vs a taped one, and **rescheduling** one episode (you can only remove and re-book). (Since built: content
  ratings, live-only deals, pre-empting an episode and freed rival nights - phase 116.) (Since built: weekly TV
  ratings - phase 5 -, and a series' brand, venue and region are chosen when it is scheduled.) The match and
  segment length spinners are a flat number: card pacing exists (phase 11, from crowd stars) but a 40-minute
  opener is still allowed, and a match's length has no effect on its quality (it drives wear since phase 74).
- **Finances depth** — the money is real but shallow. Not built: loans and
  bankruptcy consequences (being in the red only hurts sponsors and the board - since built: phase 105, loans and debt),
  a budget you set (ticket tiers and named venues per show exist since phase 60 - since built: phase 106's monthly budgets), merchandise as its (since built: phase 107's merchandise business)
  own operation, negotiating **sponsor** deal terms (you can only accept or decline three offers - TV deals are negotiated since
  phase 76; since built: phase 87, sponsors are negotiated too). (Wrestler and staff contracts are negotiated now, and the booker's salary exists but is paid by
  the owners, not by the promotion.)
  The economy is calibrated for typical play; tune `TIERS` after real use. (Phases 105-108 added loans and debt, budgets, a merchandise
  business and big investments - an arena and a streaming service - as late-game uses for cash; since run through the third three-year
  stress test, below, which found a Global promotion piling up cash - $6M -> $109M in three years; since retuned, see it.)

## Recent phases (87-121): what they left open

(Older phase history - phases 1-86, the numbered rounds, the post-phase-55 debt sweep, the balance passes, the fan segments and the two
three-year stress tests - is in ROADMAP_ARCHIVE.md, with their "Not built" notes; phases 72-86 moved there on 2026-09-27. Phase 95's
prompt called it phase 90, which was taken. Phase 98's prompt called it phase 97, which was taken.)

- Phase 121 (2026-12-30, save v38 unchanged) is built: **a realistic body diagram** (the user: "look a bit more realistic and have different
  ones for male and female anatomy"). Shaded, muscled figures from the front and from behind, a man's and a woman's, still drawn in code, on
  the wrestler profile and in the Medical popup. Checked with a throwaway scene (Godot 4.7.2, Linux): both genders on both screens, every zone
  found under the mouse with the right tooltip, hover and injury marks. This number was pencilled in for "life after being sacked", now next.
  - Not built: one build per gender (a super heavyweight looks like a cruiserweight), hair and skin aren't the wrestler's own, and left and
    right limbs still share one health value.

- Phase 120 (2026-12-30, save v38 unchanged) is built: **life inside rival promotions** (the user: rivals "should be filling out their rosters
  too... their wrestlers should have happiness levels... being over/under booked will force them to leave"). Rosters of your size (Global about
  115-175, was 30), signing monthly for what they lack; fuller cards and house shows; morale from use, overwork, card position, losing, pay and
  money trouble; the unhappy ask out, walk, sit at home, don't renew, or are taken by another rival; a style and a more or less fair booker each;
  wages; shown on rival profiles through your scouts. Checked with throwaway scenes, old code against new on the same seeds with everything
  delegated: ACW 1,080 days ($3.7M against $3.9M), GWA 720 ($31.0M against $28.4M), UWA 1,080, and ACW's slot in the Real World database 720 (about
  1,000 rival wrestlers) - no script errors, nobody on two rosters, no champion or storyline left behind by someone leaving. Rosters held;
  about 20-30% of people leave a year; fair bookers' morale 57-61, the worst (0.32) fell to 40 with 8 of 35 wanting out. Days take as long
  as before. A save made on the old code loaded and filled up in about nine months.
  - Not built: brands, factions or more storyline kinds for rivals (planned: phase 124); rivals firing a bad booker; their house shows aren't
    listed; no trades between rivals; a wrestler's mood there doesn't colour their opinion of you.
  - Seen, not new: Independent rivals nearly all fold within three years (old code too).

- Phase 119 (2026-12-29, save v38 unchanged) is built: **layout fixes, a real world map and a GitHub page**. From the user's screenshots:
  the Investments tab no longer pushes Finances off screen (nor long TV lists on rival profiles and the event page, nor a long group name in
  the Match Builder); the Market map has real coastlines and country borders; Roster table headers don't start tall and shrink; every page's
  tabs sit at one height (Events' Archive was higher); Tag Teams & Stables has tabs. Checked with a throwaway scene in a real window
  (Godot 4.7.2, Linux, stand-in fonts) on MWE, ACW and UWA: every nav screen and tab, plus wrestler, title, rival, event, Match Builder and
  Segment Builder pages - right edge inside the page, header height the same before and after a repaint, one strip height, all 14
  territories found under the mouse; about 190 delegated days of ACW - 0 failures. The original code failed the same check on Investments
  and on Roster's Contracts and Career.
  - Not built: the map can't be zoomed, and has no Great Lakes; popups weren't checked for width; not looked at on Windows with its own fonts.

- **Delegated Show Schedule** (2026-10-12, save v38 unchanged - more keys in a defaulted export). A twelfth job on the Delegation tab
  (Head Booker or Writer): "Weekly show" - Only without TV (default: a weekly House Show while there's no weekly TV show) / Always /
  None - and "Big show" - Every month (default) / Every three months / None: a PPV on the latest free night from the 28th back to the
  20th, at least BOOK_AHEAD_DAYS away, unless a PPV or Main Event is already on that month's calendar (the player's counts). It only
  adds shows; it runs daily just before Booking. Checked: a fresh UWA got "UWA House Show" on Mondays and a PPV on the 28th, no
  duplicates the next day; GWA (TV) got the PPV but no house show, Always added one; a player's PPV blocked a second; quarterly skipped
  February and scheduled April; None / None did nothing; on the 27th nothing was squeezed in. Three years fully delegated (the test
  player scheduling nothing): UWA $45k -> +$0.58M / +$0.28M with no administration (it went under at months 15-19 when nobody scheduled
  its shows), MWE $6M -> +$34.0M, ACW $1.5M -> +$4.4M, each with 36 PPVs.
  - Not built: a Main Event or a flagship as the big show (always a plain PPV); venue, region and name choices (the defaults, named
    "<ABBR> <Month> <Year>"); a web show; anything for a branded promotion's brands (shows are Unassigned); never cancels a losing show.

- **All-tier check after the 2026-10-12 balance changes** (Midday production 0.85, the debt morale floor, show-role capacity per 1.5
  shows, the filler fix). Every preset twice for 1,080 days (4 runs at a time): everything delegated, a monthly PPV, staff contracts
  renewed, an emptied job role refilled the same day, no other hiring. No script errors. Global 4/4 profitable ($6M -> +$6.2M to
  +$28.5M), National 4/4 ($1.5M -> +$1.5M to +$7.0M; ACW, which lost in most earlier runs, now +$1.5M / +$2.6M), Regional 4/4 ($350k ->
  +$1.3M to +$1.8M); rosters held, morale stayed 63-64, nothing went into administration, no month without a show; every slot pays
  (Global TV episodes +$102k to +$229k, PPVs about +$870k). Independent (UWA) on a monthly PPV alone went into administration (months
  17 and 19, roster 16 -> 7); with a weekly House Show too it grew to +$0.5M / +$0.7M with the roster and morale (66) intact - viable
  with regular shows, which delegation can't schedule (since built: the delegated Show Schedule, above). Still open: dead air from matches lost
  on the night ($1.7-3.1M over three years at Global); a small Independent roster (14-16) leaves many cards short.

- **The Global debt trap: Midday production** (2026-10-12, save v38 unchanged). Money traces of MWE (quarterly books, TV deals, shows):
  (1) most earlier debts started with a month of no shows at all - a rival poached the Head Booker on the 1st and the test player only
  rehired at the month's end, so nobody ran the shows (a real player gets "back on your desk" and the sim button stops at "Go to Show");
  with same-day rehiring 3 of 4 runs ended +$4.8M to +$23.7M. (2) The one that still sank had three Midday deals and no Prime Time: its
  episodes made $0.03-0.08M against about $2.4M a month of fixed costs, the overdraft (2% a month) grew, and it went into administration
  (you dismissed) around month 12 - with no lever on production, $8M a month. Fixed: a Midday episode's production costs x0.85
  (`Finances.TV_SLOTS` "cost": Prime 1.0, Midday 0.85, Graveyard 0.6). Re-traced (four MWE runs): all profitable (+$20.9M to +$38.4M),
  none in administration; three Midday deals now make $0.4-0.6M a month (+$24.0M over three years).
  - Not built: no delegated Finances job (an Accountant could swap an overdraft for a cheaper loan and trim the budget levers when
    money is tight); production still has no budget lever; rivals' money is a simpler model with no costs (`Rivals.monthly_update`), so
    the player's economy and theirs aren't comparable, and a Global rival can never fold.

- **The debt morale spiral, resting wrestlers and lighter show-role capacity** (2026-10-12, save v38 unchanged). Traced four MWE runs
  month by month: morale held at 64 for as long as cash was positive (with 100-135 wrestlers idle at any time), and fell to about 20
  within months of going into the red - the weekly "losing money" hit (`GameState._update_morale`, -2 for everyone) had no floor, so
  up to 77 wrestlers sank under 12 (refusing to talk contracts), roster confidence followed and the roster drained (about 190 -> 70).
  Fixed: the debt hit stops at `LockerRoom.DEBT_MORALE_FLOOR` (40); anything else can still take morale lower. Also fixed: the idle
  ("buried") hit now goes through `LockerRoom.is_idle_too_long`, which spares a resting wrestler as well as an injured one. And show and
  TV roles' capacity is one per 1.5 shows / TV shows (was one per show; hiring to the old capacity cost Global ~$13M more in wages over
  three years for +0.1 stars a show). Re-traced (four MWE runs, same setup): in debt, morale held at 42-48, nobody under 12, no
  refusals; 2 of 4 runs profitable (+$22.2M, +$2.5M - was 1 of 4); stars unchanged (3.64-3.70).
  - Not built / open: the two runs that went into debt still shrank their rosters (185 -> 90, 192 -> 120) with nobody refusing -
    probably delegated renewals and signings cutting back while broke (wage budget, no cash to sign); the cash kept falling regardless.
    (Since looked into: the debt itself - see "The Global debt trap: Midday production" above.)

- **Full feature pass through the Godot MCP, and a popup race fixed** (2026-10-12, save v38 unchanged). A throwaway scene, run with
  the MCP's run_project, opened every nav screen and every tab, the detail pages (wrestler, title, a run and an upcoming event, staff,
  storyline, group, rival, profile, stables), the three booking pages and the Settings / Save / Load / About / Divisions popups on all
  seven presets, then played 90 delegated days (with a monthly PPV) on MWE and PRPW, revisited everything and saved / reloaded; a
  Godot Logger pinned errors to the step. 286 pages and 675 tab views, no script errors; saves matched. It found one bug: an online
  incident and a discipline case raised the same day both opened (each popup waits a frame inside open() before it shows, so the
  other's "another popup is up?" check saw nothing), stacking two exclusive windows. `main_layout._popup_busy()` now also counts the
  incident / discipline "open" flags; checked by raising both in one frame: one popup, the other queued, no error.
  - Not checked: buttons inside pages (the MCP can't click; pages were built, not used); the sim button's own day advance (twice the
    test's wait ended with the day unchanged - a show was due, or its modal took longer than the test waited).

- **Staff screen rework, part 2: capacity per role** (2026-10-11, after phase 118, save v38 unchanged). Each role has a capacity - how
  many the workload calls for (`Staff.ROLE_CAPACITY`, `get_capacity`): road agents, referees and announcers about one per show a week
  (at least 2 at Global), writers one per show beyond the first, interviewers (National up) and production managers one per TV show,
  coaches / managers / physios / talent relations by roster size, development coaches by trainees, translators by the roster's
  languages (Regional up), scouts / marketing / the accountant by tier, one Head Booker. A SOFT cap under the overall ceiling
  (`get_slots`, unchanged): within capacity a department counts as before (best 100%, then 40%, 20%); each person over it adds 10% of
  their ability; a department short of it works at 60% with one of N, rising to full at capacity; two or more over capacity across the
  crew cost board confidence each month (the surplus less one, at most 3) with a quarterly Inbox note. The Overview gained a Capacity
  column and Short N / Over capacity by N / Vacant - need N / Not needed yet; each department card shows "N of M needed", and both say
  why on hover. Checked headless on all seven presets: every starting crew is within capacity and no department is weaker on day one,
  except MWE's interviewer and production manager (two TV shows, one each - the intended pressure); capacity totals fit the slots
  (Independent 6/6, Regional 10/11, National 14-18/18, Global 25-27/28); three extra referees cost 2 board confidence and posted one
  note; GWA cut to one referee (capacity 2) fell to 0.39 strength (0.49 under the old rule). Three-year stress test (all seven presets,
  two runs each, everything delegated, a monthly PPV, the test player hiring to capacity while slots last): no script errors, saves
  fine; Regional (+$1.1M to +$1.6M), Independent (+$32k / +$54k) and NPW (+$3.2M / +$3.3M) as before; but GWA (-$60.6M / -$62.8M, was
  -$31.7M / +$6.0M), MWE (-$37.4M / +$15.8M, was +$24.0M / +$11.3M) and ACW (-$5.7M / -$5.8M, was +$2.6M / -$6.0M) did worse, the
  losing runs again with roster confidence and the roster draining (GWA 139 -> 37). Once the staff sign a second and third TV deal,
  Global needs 3 of each show role, so all 28 slots fill and 3-4 roles stay short; the board's staff complaint came 0-5 times in three
  years. Not yet separated: the extra salaries of hiring to capacity, the understaffing penalty, or run-to-run noise.
  Separated on 2026-10-12 (GWA, MWE, ACW; capacity off / on / on with hiring to capacity; four runs each, `Staff.capacity_enabled` as
  the switch): runs of the same setup spread by $30-60M, and the capacity rules themselves made no measurable difference - average cash
  off vs on GWA +$0.5M vs -$1.7M, MWE -$17.5M vs -$22.2M, ACW -$1.7M vs -$0.7M, profitable runs 2/2, 2/1, 1/2 of 4. Hiring to capacity
  is what hurts: Global staff pay over three years +$40-41M against +$25-28M, for about +0.1 stars a show (GWA 3.76 vs 3.68), so GWA
  averaged -$13.5M and MWE -$39.9M (0 of 4 profitable). Departments did fill (Global road agents and referees ~1.0 strength against
  0.66-0.78) but that buys too little. Open: either Global's show-role capacity is too high, or a full department should be worth its
  wages. The losing runs in every mode share the year-two roster confidence collapse (lows of 7-15) - the bigger cause, not capacity.
  - Not built: hiring doesn't warn that a role is already at capacity (the Job Market and picker show it only through the Overview);
    brands don't add capacity by themselves (only through their shows); the delegated Staff Contracts job doesn't weigh capacity when
    renewing; per-person performance (part 3).

- **TV slot costs and clean content for delegated cards** (2026-10-11, after phase 118, save v38 unchanged). Two runs of MWE (Global)
  with the same setup ended $67M apart. Six 120-day reruns traced it to the starting TV deals' slots, which are rolled at random: TV
  profit over the 120 days ran from $0.86M (Midday + Graveyard) to $4.72M (Prime + Midday), because a Graveyard episode cost as much to
  produce (about $500k at Global) as a Prime Time one for half the fee, and lost money every week. Fixed: an episode's production now
  follows its slot (`Finances.TV_SLOTS` "cost": Graveyard 0.6, Midday and Prime Time 1.0). Prime Time at 1.15 was tried first and
  dropped: in a three-year rerun of all seven presets (two runs each) every Global run ended -$52M to -$157M, with prime episodes
  averaging -$73k to +$21k (most of a Global promotion's TV is prime time); back at 1.0 they made $48k-$121k each, Graveyard episodes made
  money too, and three of four National runs ended in profit (ACW +$0.8M / +$1.2M, which lost in both runs before). Also fixed:
  delegated booking added hardcore stipulations to shows that are fined for them - on a Family network, or with any clean-content
  sponsor - and now leaves them off there (`Finances.requires_clean_content`; none on 900+ such shows across the reruns).
  Also fixed, found by the rerun's penalty breakdown: **delegated cards went out short** with plenty of wrestlers free (an MWE episode
  at 92 of 153 minutes with 173 fit to work; an NPW one with a single match), and networks docked them for dead air - up to $10.5M over
  three years in one run. `Delegation._add_filler` only ever tried the top two of each gender, and when that pair couldn't face each
  other (enemies, a boundary, the brand's guest limit) the card stopped growing; `_add_singles_from` now tries pairs down the best
  `FILLER_CANDIDATES` (8). Rerun (Global and National, two runs each, before staff capacity existed): short cards on the day went
  from 10-134 a run to 0 in all eight; six of eight runs ended in profit (GWA -$31.7M / +$6.0M, MWE +$24.0M / +$11.3M, ACW +$2.6M /
  -$6.0M, NPW +$1.8M / +$3.7M - before it: GWA -$12.6M / -$35.5M, MWE -$17.3M / -$46.1M); prime episodes $88k-$145k, PPVs $810k-$960k
  at Global. The two losing runs both saw roster confidence collapse in year two (GWA 63 -> 17, ACW 61 -> 32) and the roster drain
  after it - not yet looked into. Some dead-air fines remain ($0.8-3.1M over three years at Global) from cards that were full when
  booked but lost matches on the night (an injury, a scrapped objection).
  - Not built: the delegated TV & Sponsors job still never renegotiates or drops a losing deal, and only fills empty slots; Edgy
    networks' hardcore bonus isn't sought out; storyline payoffs that need a hardcore stipulation can still be fined. The Global
    presets were still losing money before the filler fix (GWA -$12.6M / -$35.5M, MWE -$17.3M / -$46.1M); "cancelled show" and
    "missed TV episode" penalties in those runs came from the test player only rehiring at the month's end (nobody ran the shows
    between a Head Booker leaving and the replacement), which a real player would cover.

- **Staff screen rework, part 1: Overview, department tabs and Job Market filters** (2026-10-11, after phase 118, save v38 unchanged,
  UI only). A new first tab, Overview: every role grouped like the tabs - how many, the best, a status (Vacant / Contract ending /
  ending soon / Staffed) and who - beside the Staff News feed (moved from the Job Market); clicking a role opens its department. The
  department tabs lost their Available to Hire tables: each department card's "Find a <role>" opens the Job Market filtered to it. The
  Job Market's right-hand card is now a filter panel: name search, role (grouped), minimum ability, maximum salary (the market's own
  quarter points), nationality, former wrestlers only, Clear Filters, with "Showing N of M". Checked headless: all eight tabs build
  (tallest 671 of 1,344 px), no Available to Hire anywhere, Overview -> In the Ring, Find a Referee -> 12 of 300, and each filter's count
  matched the market (3 stars+ 5, a name 1, a nationality 58).
  - Not built (agreed next, in order): **per-role capacity** (since built - part 2, above); **per-person performance** on the
    department tabs (needs the sim to log each staff member's contribution - nothing records it today).

- **Empty-card warning and "Have ... Book It"** (2026-10-11, after phase 118, save v38 unchanged). A show 1-3 days away with nothing on
  its card gets one Inbox warning (`Inbox.EMPTY_CARD_WARN_DAYS`, after the Booking delegate's turn that day, so a card the staff are
  booking is never flagged), and an empty card's event page has "Have <booker> Book It": the show's booker fills the whole card with
  their own judgement (`Delegation.book_show(show, booker)`), whether or not Booking is handed over; disabled with no booker on staff.
  (Show day already stopped the sim button at "Go to Show", so this catches it earlier and avoids cancelling.) Checked with a throwaway
  scene: one warning at 3 days naming the booker; the button filled a TV card (8 matches, 2 segments, 109 minutes in 102-120), logged
  "booked at your request" and went away; with no booker it was disabled with its tooltip.
  - Not built: no warning on the top bar (since built: an amber "Nothing booked: in N days" note left of the date, opening the soonest
    such show - checked headless) or the Calendar; no warning for a card that is booked but short; the button books only an empty card
    (it doesn't top up a part-booked one).

- Phase 118 (save v38 unchanged - more keys in a defaulted export) is built: **instructions for delegated jobs, and fuller delegated
  cards**. Under each job on the Delegation tab, how the person should do it: Booking style (Balanced / Build young talent / Protect the
  stars / Storylines first) and Match types (Suit the fans / Straight wrestling / Plenty of spectacle); Objecting stars (Keep the peace /
  Booker's call / Hold firm); Wage policy (Stay in budget / Keep the best / Cut costs); Looking for (Best available / Young prospects /
  Proven names) and Where to look (the free agents, or the world talent market too); a scouting Territory; training Approach (Shore up
  weaknesses / Build on strengths) and Workload (Go easy / Sensible / Push hard); and a medical Approach (Cautious / Normal / Play
  through it). Delegated cards now carry the promos and stipulation matches the promotion's style calls for. Checked with a throwaway
  scene: defaults and a noted change; a 21-year-old prospect beat a more popular champion 200 of 200 times under Build young talent and
  0 under Balanced or Protect the stars; Iron City's cards at 50% stipulations under Suit the fans (its fans want 25-60%), 0% under
  Straight wrestling, every stipulated match valid and the card fitting the house style; an objecting creative-control star going over
  under Keep the peace and doing the job on a promise under Hold firm; a whole roster due - 65 re-signed under Cut costs, 82 under Keep
  the best; four signings aged 19-24 from the world market under Young prospects; a Japan-only shortlist and a scout sent there; nobody
  on Heavy under Go easy; 35 condition not rested under Play through it but rested under Cautious; 60 days of GWA with the staff booking
  and running 13 shows, 39 promos and 26 of 104 matches stipulated; 21 drop-downs on the tab; a windowed screenshot (0 failures).
  - Not built: tournament bouts on a delegated card; instructions for staff contracts, deals, merch and the academy; a per-show
    instruction (the same style for every show); a stipulation chosen to suit the wrestlers (it is any the format allows); delegated
    promos are plain Promos (no interviews or confrontations outside storylines).
  - Fixed after a code review: spectacle never puts Hair vs. Hair, Mask vs. Hair, Bra & Panties or a Briefcase Ladder on filler
    (Delegation.SPECTACLE_SKIP), and Plenty of spectacle is 50-60% whatever the style (Balanced was 100%); promo and stipulation shares are
    counted as CardExpectations.measure counts them (main card only, not dark matches); the scouts the delegate sends are remembered
    (delegation["scouts_sent"]) and follow a changed Territory, while one the player moved is left alone; a world-market signing is
    materialised only if interested and affordable, judged by TalentMarket.estimate_record (staff-judged, shared with
    describe_record_ratings); Hold firm and Booker's call promise only someone not already owed a promise (else force when safe); the
    player's instruction changes are logged "by_player" and left out of the monthly digest and the tab's Latest column; the delegate's
    judgement is read once per routine rather than per person. Checked with a throwaway scene (70 days, everything delegated: 64 of 128
    matches stipulated under Plenty, none from the skip list; two delegate-sent scouts moved anglo -> latino, a player-placed one stayed in
    Japan; at most one open promise each; the market's 2,899 records untouched). A second scene drove `_signings` on the world market
    (free agents cleared, a Talent Relations delegate): one market signing a call under Best / Young (19-23) / Proven (28-33); nothing
    materialised when broke or over the wage budget plus grace; as an Independent (925 of 2,895 records not interested) three signings,
    none of them from the uninterested; with Where to look back on the free agents the market untouched.

- Phase 117 (save v38 unchanged - a defaulted export) is built: **delegation**. A Delegation screen (Personnel, after Staff - since a tab of the Staff screen) lists ten (now eleven)
  jobs the player can hand to staff - Booking (Head Booker), Training (Head Trainer), Medical (Physio), Contract Renewals and Signings
  (Talent Relations), Scouting (Scout), Staff Contracts (Accountant), TV & Sponsors and Merchandise (Marketing Manager) and the Academy
  (Development Coach) - each with a You / Your staff switch, who would do it, and their latest decision; Hand Everything Over / Do It
  All Myself; and the staff's recent decisions. A job needs someone in its role and comes back (with an Inbox note) if they leave; how well
  it is done follows the delegate's ability (their judgement of people and offers, overpaying, how convincing their winners are). The
  Head Booker books every card a few days ahead (storyline beats, defences, a vacant title, matches around them, fitted to the running
  time, winners picked), re-checks it on the day, and the player still runs the show. A monthly Inbox digest sums it up. Checked with a
  throwaway scene (ACW, typical hires for missing roles, everything delegated, 150 days with every show run through the real event page):
  a job refused with nobody in its role; 39 shows booked by the staff and run, all "good" on time, matches averaging 3.12; training plans
  set, worn wrestlers rested and returned, contracts renewed or let lapse, scouts sent out and finds shortlisted, staff renewed, merch
  restocked; the monthly digest; releasing the Head Trainer handed Training back with an Inbox note; a windowed screenshot of the screen.
  Fixed along the way: a sort by re-rolled judgements (Godot's "bad comparison function"), and a card for a TV deal signed that morning
  reaching its day empty (booking now runs last).
  - Since built (same day): **Running Shows** - an eleventh job, also the Head Booker's: on a show's day the main button sims on instead of
    "Go to Show", and the show is run on the way (through an unseen event page), the booker answering any star's objection (the match
    scrapped for a boundary; otherwise the finish changed, a promise kept for a storyline or title finish, or - a poor booker - forced
    when it won't cause a walkout), with a toast and a note. Checked with a throwaway scene through the real main layout: the button read
    "Sim to Next Day" on a staff-run show day; pressing it ran the show and moved the day on; a creative-control star booked to lose to
    the least popular wrestler objected and the booker changed the finish (noted); 8 more shows in 60 days all run by the staff; with the
    job taken back the button said "Go to Show" again (0 failures).
  - Since built (same day): **a drop-down of WHO does each job** instead of the You / Your staff switch - you first ("Alex Booker
    (you)"), then everyone whose role can do it, best first (Booking and Running Shows also take a Writer, Training a Development Coach,
    the Academy a Head Trainer); the job stays with the person you chose and comes back to you if they leave (the Inbox names them); and
    it moved from its own screen to a **Delegation tab on the Staff screen** (the Inbox's notes open it). Checked with a throwaway scene
    through the real layout: Booking listing the Head Booker and two Writers and nobody else; handed to the weaker Writer, who did it with
    their own ability; someone who can't do it refused; an older save's switched-on job going to the best candidate by name; the Writer
    released and Booking coming back to the player, named in the Inbox; no Delegation item in the top menu; the Inbox link opening the
    Staff screen's Delegation tab; eleven drop-downs, you first; choosing yourself taking Booking back and the panel rebuilding; a windowed
    screenshot (0 failures).
  - Not built: a taped TV episode is never taped by the staff (they run it live); booked cards use Standard
    stipulations only, no segments of their own beyond the storyline beats, and no tournament bouts (since built: stipulations and
    promos - phase 118); no per-job instructions (since built: phase 118); signings only from the classic free-agent pool (since built:
    the world market as an instruction - phase 118); no delegation of discipline, requests, media or brand drafts; delegates don't grow or
    tire from the work.

- **Third three-year stress test: the wider world, finance depth and the shallow content** (2026-10-11, after phase 116, save v38
  unchanged). GWA (Global), ACW (National), Iron City Hardcore (Regional) and UWA (Independent), 1,080 days each, with the second test's
  booker (every storyline kind, brand splits / Draft Night / merges, a yearly save-and-reload) plus a sensible owner: empty TV and sponsor
  slots filled monthly, merch lines for the six biggest draws (restocked, dead ones dropped), a two-year loan when cash ran low, an arena and
  a streaming service once cash was 3x their cost, medical (and, for the big two, marketing) budgets on High, low-card contracts left to
  lapse while over the wage budget, now and then a No Contest, an evolved gimmick a month, and established teams in most tag matches. The
  booker now also trims a card back under its maximum (the first run's Regional TV show ran 87-105 minutes in a 60-minute slot every week
  - docked, TV and fan confidence to 1-2 - and it and the Independent went into administration by day 240). **No script errors and no data
  problems** in any tier in the final run (new checks: loans, merch stock and lines, subscribers, group standing, scars, nobody both on
  your roster and elsewhere or on two rosters, rival title holders on that rival's roster, at most three TV shows a rival). Fixed from it:
  **the phase-114 career warning came every month** (14 a month at Global) - its yearly Inbox key was forgotten, since Inbox keeps only
  MAX_SEEN_KEYS (400) keys and a Global promotion uses that many in under a month; now it comes in the wrestler's birthday month (82 in
  three years at Global); **a rout in the ratings was always news** - since phase 104 a Global promotion routs rivals' second and
  development shows most weeks (348 messages in two years) - now only a change of result is (54 in three years); **the online store
  over-earned** - twelve Global lines made $25-34M a year, nearly as much as every show's merchandise stands - Merch.BASE_WEEKLY Global
  1,500 -> 550, National 300 -> 180 ($10-17M and $1.5-3.6M a year now); a departed wrestler's merch line is cleared the same day
  (Merch.clear_departed, daily) instead of on Monday.
  - Balance with this booker: Global $6M -> $44M -> $69M -> $109M (board 86, fans 79; its streaming service reached 145k subscribers);
    National $1.5M -> $2.5M -> $3.6M -> $7.6M; Regional $350k -> $155k (a loan carried it through a first year with fans at 42) -> $657k
    -> $1.24M; Independent $45k -> $36k -> $254k -> $506k. Rivals held steady (Global 32-33 a roster with 3 TV shows, National 22 with 2,
    Regional 13-15 with 1; the independent circuit 120-200 wrestlers); groups the booker teamed reached standing 63-99.
  - **Global made far too much money** (+$25-40M a year, against about +$2.5M in the second test, whose TV brand ran thin) - the shows'
    merchandise stands ($38M), TV ($30M) and PPV ($14M) dwarfed wages ($12-14M), overheads ($10M) and staff ($9M). Fixed straight after:
    Finances.TIERS Global ticket $40 -> $36 (which also trims merchandise per head), production $400k -> $500k, overhead $1.2M -> $1.8M a
    month, tv_fee $150k -> $120k (rivals' Global TV fees follow it). Re-run with the same booker on both Global presets: GWA $6M -> $12.7M
    (a $9M loan) -> $10.7M (an arena and a streaming service bought) -> $17.6M, MWE $6M -> $18.0M -> $12.7M -> $29.1M - about +$2-10M
    a year, board 86 and fans 79-87 throughout, no issues.
  - **The bank stopped lending after a single month-end in the red** for a promotion with middling confidence (each month in the red cost
    10 credit points, being in it 5, and Poor at 25 was the last band), so a loan had to be taken before it was needed. Fixed straight
    after: the first month-end in the red is forgiven (Debt.RED_MONTHS_FORGIVEN) and a "Distressed" band (10-24) lends 15% of the tier's
    opening cash at 28%. Checked with a throwaway scene: the Independent (board 48 / sponsors 32) can borrow $13k for two month-ends in the
    red and $6k at the third; the Regional (board 14 / sponsors 43) $52k for two, nothing at the ultimatum; a loan is taken and nothing more
    is lent on top; a long run in the red with no confidence gets nothing; a healthy promotion is still Excellent (0 failures).
  - **Small promotions lost money from the first month** (Regional -$40k to -$75k a month and Independent -$10-14k for four to nine months
    even with fitted cards): their shows sold 40-45% of the seats until fans, reputation and star power doubled the crowds over the year,
    and the overheads and staff turned small show losses into big months. Fixed straight after (with the starting budget, below): a small
    promotion's loyal locals (Finances.SMALL_TIER_BASE_FILL - Regional 0.15, Independent 0.2, against ATTENDANCE_BASE_FILL 0.10 for the big
    two) and a better-known home (Market.HOME_REPUTATION Regional 60 -> 70, Independent 45 -> 60). No loans, three years: Pacific Rim
    within about +/-$15k a month from the start ($350k -> $276k -> $353k -> $724k; it lost $240k in its first nine months before);
    Independent -$3k to -$5k in its worst early months, then +$15-20k ($45k -> $125k -> $400k -> $629k); Iron City still lost early
    ($350k -> $188k -> $405k -> $747k) because the test booker never booked the hardcore matches its fans expect (every show "didn't feel
    like a Hardcore card") - a booker problem, not the economy's. A first try (0.2 / 0.24) made Pacific Rim +$60-80k a month.
  - **Difficulty replaced by a starting budget** (2026-10-11, save v38 unchanged). The phase-97 presets are gone: every rule plays as
    "Promoter / Standard" did (administration after Debt.ADMIN_MONTHS 6; no walkout, injury, rival-bid, board-hit, timing, overhead or tax
    scaling). Instead the New Game wizard (where the Difficulty drop-down was) offers a Starting budget - Career.STARTING_BUDGETS Low / Normal
    / High: opening cash x0.5 / x1 / x2 and the board's first wage budget the opening bill x1.05 / x1.15 / x1.3 (Budgets.get_wage_budget).
    PlayerProfile.starting_budget (default Normal, so older saves are Normal); PlayerProfile.difficulty stays, unread, so they load.
    Settings' Gameplay card shows it. Checked with a throwaway scene: all 190 scripts load; Independent / Regional / Global start with half
    and twice the cash on Low / High and wage budgets of 1.04-1.05 / 1.15 / 1.3 times the bill; an unknown budget counts as Normal; 60 days
    run (0 failures). The three small presets on Low with the test owner (borrowing when cash runs low) all came through two years (Iron City's lowest month-end $102k, the
    Independent's $23.5k from a $22.5k start).
    - Not built: a starting budget for the custom-promotion path beyond the same three choices; changing it mid-game; the budget doesn't
      touch the board's expectations (a Low-budget promotion is judged like any other).
  - **National made too much money**: Northern Pro Wrestling (a lean 58-man roster) made $4.7M, $4.9M and $7.3M a year on its $1.5M start.
    Fixed straight after: Finances.TIERS National ticket $22 -> $20, production $60k -> $72k, overhead $220k -> $300k a month. The test
    booker now has a --stars mode that books the most popular free workers first (with a little shuffle) - picking at random filled ACW's
    96-man cards with nobodies, sold a third fewer tickets than NPW from the same seats and sank it with fans near 30 (into administration
    within ten months once retuned, split or not). Three years, no loans, booking stars: NPW +$1.5M, +$3.8M, +$1.8M (fans 58-74); ACW
    +$0.3M, -$0.25M, -$0.45M (fans 34-50) - a well-run National profits, a middling one about breaks even.
  - **Saves kept growing** - fixed straight after (2026-10-11, save v38 unchanged - defaulted exports and a new file format that still
    reads the old one): saves are Godot's compressed binary `.res` (an old `.tres` slot still loads and is replaced on its next save);
    shows over 120 days old are condensed (their crowd curve, pacing notes, narrative, fan reactions and standouts go, and the matches'
    wear; results, ratings, crowd summary and MVP stay - the event page says so); the inbox keeps at most 1,500 messages, oldest read ones
    first. A two-year Global save: 8.1 MB loading in 1.2 s -> 2.0 MB loading in 0.25 s. And a **talent market size** chosen on the New
    Game wizard beside the starting budget, like a football manager's database size: Small 1,000 / Regular 2,900 / Large 4,000 / Massive
    6,000 unsigned wrestlers (shown in Settings and the wizard summary; older saves are Regular) - a new game's save 0.27 / 0.52 / 0.66 /
    0.92 MB, a month's turnover 39 / 109 / 157 / 259 ms, starting a game 0.5 / 1.3 / 1.8 / 2.6 s. Checked with a throwaway scene: all 190
    scripts load; on the two-year save 272 of 327 shows archived and 55 recent ones whole, an archived show keeping its crowd summary, MVP
    and results; the inbox trimmed to 1,500 keeping the newest; the binary save loading back whole with the same cash; a .tres slot found,
    re-saved as .res and the .tres gone (a throwaway slot name, not the player's); each world size within 20 of its total before and
    after a month (0 failures); and a 400-day run with no issues.
    - Not built: the size can't be changed mid-game; the save picker still reads each whole save to show its slot (fast now, but it
      grows with the save); the other wrestlers outside your promotion (rivals' rosters and the independent circuit, about 320 full
      Wrestlers at Global, 1.7 MB of text) aren't slimmed down; nothing is archived on a fixed schedule beyond shows and the inbox.
  - **The Inbox's 400-key memory** let any "once per key" message repeat after a few weeks at Global. Fixed straight after: each key
    now stores the day it was posted (`inbox_state["seen"]`: key -> day; an older save's `true` is dated on the first pass) and
    `Inbox.forget_old_keys` (monthly) drops keys older than KEY_MEMORY_DAYS (365), with MAX_SEEN_KEYS raised to 10,000 as a safety cap
    only. Keys with a date in them are unaffected; the few keyed only by a name (a rival courting your wrestler, a stale gimmick, a trainee
    ready for the roster, rival news, a staff member poached) can now come again after a year, not after weeks. Checked with a throwaway
    scene: a yearly key still blocked its repeat after 3,000 more keyed posts; keys hold their day; an older save's `true` key was dated
    and kept; after 370 days of a Global game the old keys were gone (844 left) and the message could post again (0 failures).
  - Still open: nothing from this test.

- **A bigger staff job market** (2026-10-11, save v38 unchanged). The market held 24 people (6 turning over a month), all within about 22
  points of the tier's usual ability, named from 30 x 30 names with a nationality drawn separately. Now 300 (30 a month) of every
  standard - mostly around the tier's level, one in five anyone from a no-hoper to the best in the business (a big name still won't join a
  small promotion) - with names and matching nationalities from the wrestlers' name banks. The starting crew keeps the old spread. Checked
  with a throwaway scene for all four tiers: 300 unique candidates covering every role, ability 15-98 at Global, National and Regional
  and 15-92 at Independent, each centred on its tier (Global mostly 60-89, Independent mostly 30-59); 30 new faces a month in about 5 ms;
  the starting crew near the tier's level; a windowed screenshot of the hiring picker ("300 shown - sorted by ability"), the Staff screen
  and picker built in under a second (0 failures).
  - Not built: the market isn't split by region or the candidates' willingness to move; no staff equivalent of the talent market's
    size option.

- Phase 116 (save v38 unchanged - a defaulted export; the last of the eight "shallow content" phases) is built: **your TV deals, deeper**.
  Every network has a content standard: a Family network fines you a quarter of the episode fee for each Bra & Panties or hardcore match
  on its show (and loses confidence), an Edgy one pays 10% more per hardcore match (up to 30%), a Standard one doesn't mind. Some deals are
  live-only (no tapings - more often in prime time). Once every 90 days a deal's next episode can be pre-empted with the network's
  blessing (no dock, a little confidence). And when a network drops a rival's show, its night is offered to you for 60 days, at the top of
  your TV offers and a little better paid. Checked with a throwaway scene: all 190 scripts load; a Family network fining two hardcore
  matches, an Edgy one paying 20% more, a Standard one ignoring them, a live-only deal refusing a taping, a pre-empt cancelling the next
  episode with no dock and refusing a second, and a freed night topping the TV offers and clearing when signed (0 failures); a windowed
  screenshot of the Deals tab.
  - Not built: negotiating a new deal's night (renegotiating an existing one can since phase 90); a network's content standard can't be
    negotiated; rescheduling an episode to another night (only pre-empting it); rivals don't bid for the freed nights.

- Phase 115 (save v38 unchanged - defaulted exports; the seventh "shallow content" phase) is built: **career-long damage, scout briefs and
  a Development count**. A serious injury now lowers the most its body zone can ever heal back to (8 points each, never below 60), so a
  battered veteran's knees stay worn - shown as "Old injuries" under the profile's body chart. A Scout can be briefed to look for a style
  (their page), and the free-agent pool leans towards it. The Development drawer shows how many trainees are ready, like Medical's injured
  count. Checked with a throwaway scene: all 190 scripts load; a Torn ACL scarring the legs to 92 and four months' healing stopping there,
  the scars bottoming out at 60, and a high-flying brief bringing 30 high-flyers over four refills against 22 without (0 failures); a
  windowed screenshot of the profile.
  - Not built: a bookable developmental show (Academy TV still runs itself); scars don't show on the Medical screen's table; no surgery
    that removes a scar; scouts can't be briefed on age, size or nationality.

- Phase 114 (save v38 unchanged; the sixth "shallow content" phase) is built: **leave reasons, career warnings and trades**. A wrestler
  can now ask to leave because they're jealous of a peer's push, homesick (far from home with nobody from their country around), or
  badly underpaid - each with its own message. The doctors warn you once a year about anyone whose next serious injury could end their
  career. And you can trade one of yours for a rival's wrestler, straight up: the rival wants about 10% more value back, the arrival must
  be willing and keeps their deal, champions and loans can't be traded. Checked with a throwaway scene: all 190 scripts load; the
  underpaid and homesick reasons, a contented wrestler with none, a 42-year-old with two serious injuries warned about (48% risk), a rival
  refusing a lesser wrestler, and a trade swapping two wrestlers with the roster size unchanged (0 failures); a windowed screenshot of the
  trade picker on a rival's profile.
  - Not built: player-coaches, legacy storylines for famous families, job offers after being fired, more contract clauses (still the
    phase 53 set), multi-wrestler or cash-plus trades, and rivals proposing trades to you.

- Phase 113 (save v38 unchanged - a defaulted export; the fifth "shallow content" phase) is built: **staff reputation and poaching**.
  Every member of staff has a reputation (ability, trophies, years in the business) that raises what they ask, and a big name refuses to
  work for a Regional or Independent promotion. Rivals court your well-regarded staff when their deals are nearly up or they're unhappy:
  renew them for at least the rival's money within 30 days, or they leave for it. The staff page shows reputation and any offer.
  Checked with a throwaway scene: all 190 scripts load; a better name asking more (x1.10 vs x0.97), a legendary name refusing a Regional
  promotion but not a National one, a member with a deal nearly up courted, renewing at the rival's money ending it, and an unmatched
  offer losing them (0 failures); a windowed screenshot of the staff page.
  - Not built: you can't poach rivals' staff (rivals have none modelled); no promises to staff; no explicit head / assistant roles
    (the existing department strength already counts the best person fully, the second 40%, the third 20%); reputation doesn't change what
    a member of staff does on the job.

- Phase 112 (save v38 unchanged - a defaulted export; the fourth "shallow content" phase) is built: **deeper gimmicks**. Too many wrestlers
  on one character tires the fans of it (a big roster gets some copies free); gimmicks nobody works come back into fashion and overused ones
  cool; each territory's crowd loves or dislikes kinds of character (Japan technical and menace, Mexico mystery and showmen...); a
  catchphrase lifts the fans' reaction (more with good mic skills - suggested lines by character, or your own); and after six months a
  character can evolve into a related one (same flavour) keeping 75% of its fans for half the price of a change. Checked with a
  throwaway scene: all 190 scripts load; extra copies costing fan target, a catchphrase lifting it, the US Midwest loving technical
  characters, a fresh character refused evolution and a six-month one evolving (80 -> 60 fans), an unused gimmick's trend over a year
  (0 failures); a windowed screenshot of the gimmick popup over the profile. Tuning found the new-game generator bunches gimmicks (17
  Rising Powerhouses, 11 Wrecking Machines on a 107 roster): the first fatigue rule penalised 56 wrestlers before a show, so copies are free
  up to 10% of the roster and cost 3 each (max 12) - only the most overdone starts tired.
  - Not built: the new-game generator still bunches gimmicks (Gimmicks.pick_for favours the best few fits); catchphrases don't go stale or
    feature in promos; a gimmick doesn't evolve by itself on a turn (the turn popup still only warns); regional taste doesn't touch
    attendance, only the crowd in a match.

- Phase 111 (save v38 unchanged - a defaulted export; the third "shallow content" phase) is built: **no contests, match length and brand
  match rules**. A No Contest finish (nobody wins, no minimum length; it heats up a storyline behind it and costs crowd reaction without
  one). How long a match is given now matters: well under its format's usual length it can't build, far over it unfit workers run out of
  gas, and fit, hard-working pairs given extra time get a bonus - each with a note in the result. Each brand has a match menu on the
  Brands screen: stipulations it switches off are refused (and greyed out) on its shows. Checked with a throwaway scene: all 190 scripts
  load; a 6-minute No Contest bookable while a 6-minute time-limit draw isn't, a No Contest leaving popularity alone and saying it was
  thrown out, a 2-minute singles match losing 0.48 stars, the usual length unchanged, unfit workers dragging a 30-minute match (-0.75),
  fit hard workers gaining +0.25 at 15 minutes, and a branded show refusing a switched-off Ladder match but not a Steel Cage (0 failures).
  - Not built: the Match Builder doesn't forecast the length effect before you book; the main event gets no longer "usual" length; brands
    can't restrict match formats (only stipulations); the length effect hasn't been through a multi-year stress test (a card trimmed to
    fit its runtime may now cost a little quality).

- Phase 110 (save v38 unchanged - defaulted exports; the second "shallow content" phase) is built: **group standing, team finishers and
  leadership challenges**. Every tag team, trio and stable has a standing of its own with the fans (wins together and titles raise it,
  losses lower it, it drifts back when they're kept apart) that adds to the draw when they all appear; a named double-team finisher that
  lifts the whole group's matches once their chemistry is Good; ambitious stable members who challenge a weaker leader (a new leader, or a
  challenger who storms out or sulks); and staff Managers who keep a group's chemistry from fading while it's kept apart. Shown on the
  group page. Checked with a throwaway scene: all 190 scripts load; standing up 4 for a 3.5-star win and down 2 for a loss, the finisher
  adding 2.0 quality at 50 chemistry, a higher standing drawing more, and an ambitious member taking over The Syndicate (0 failures; the
  Manager check was skipped - the test roster had no staff Manager); a windowed screenshot of a group page.
  - Not built: a starting group's standing doesn't reflect its record (everyone starts at 30); stable members still can't appear
    together in a standalone segment; no group pushes or group storylines beyond the existing Faction War; a Manager's own gimmick or
    storyline; the finisher can't be renamed.

- Phase 109 (save v38 unchanged - a defaulted export; the first of eight "bulk up the shallow content" phases the user chose in chat:
  relationships & politics, tag teams / stables / managers, matches, gimmicks, staff, contracts & careers, training & medical, your TV
  deals) is built: **backstage politics** (simulation/politics.gd). Influential wrestlers lobby you - push a friend who is going nowhere,
  or bury a rival they can't stand - and your booking answers it over five weeks (two wins, or two losses and no wins); satisfied they're
  grateful, ignored they (and their clique) resent you, and a burial's victim learns who was behind it. Cliques (an influential leader and
  mutually friendly friends) share their morale and take a release hard. Groups with bitter enemies in them throw one out or split. Real
  dislike between a storyline's leads builds heat faster; friends in a group gel faster; clashing personalities argue more. A Politics
  tab on the Locker Room screen. Checked with a throwaway scene: all 190 scripts load; a push agenda counting wins and pleasing the
  politician (morale up - the check's "agenda cleared" condition failed only because the same monthly update gave them a new one), an
  ignored burial costing morale, real heat x1.5 for enemies, +2 chemistry for close friends, a clique forming, a group splitting over
  bitter enemies, and three agendas raised in six months of play; a windowed screenshot of the tab.
  - Not built: agendas don't ask for titles or main events specifically (only wins and losses); no Inbox reply to an agenda (booking is
    the only answer); cliques have no name and don't recruit; a staff member can't be part of a clique; no wrestler-booker relationship
    beyond opinion_of_you.

- Phase 108 (save v38 unchanged - defaulted exports; the last of the four finance-depth phases) is built: **big investments**
  (simulation/investments.gd), on a new Investments tab. YOUR OWN ARENA: built in your home territory in two sizes (a National Arena:
  4,800 seats for $2.4M), it is a named venue you book like any other but with no hire fee, costs 0.5% of its price a month in upkeep,
  earns 0.3% in rent, and sells back for 70%. YOUR OWN STREAMING SERVICE: a launch cost ($800k for a National promotion), a monthly price
  you set, and subscribers who move each month towards a target set by the fans' confidence, your show quality and the price (a National
  service at par: ~18,000 at $7.99), paying monthly against running costs. Checked with a throwaway scene: all 189 scripts load; build
  (paid, one only, listed as a named venue at home, no hire for a show booked there, its seats), a year of streaming growing towards its
  target with streaming, rent and upkeep booked, a lower price aiming higher, selling for 70% (shows booked there move to a generic venue)
  and closing (0 failures); a windowed screenshot of the tab.
  - Not built: only one arena, and only at home; the arena's prestige never grows; your shows don't stream on your service (PPVs and Web
    Shows earn as before - no cannibalisation or exclusive content); no subscriber churn events or a subscriber chart; investments
    don't appear on the Overview's outlook.

- Phase 107 (save v38 unchanged - defaulted exports; the third finance-depth phase) is built: **the merchandise business**
  (simulation/merch.gd). A new Merchandise tab launches lines for your wrestlers - T-shirts, action figures (National and Global) and
  replica belts (champions) - buying a batch of stock up front (bigger batches cheaper a unit). An online store sells every week: the
  wrestler's merch appeal squared, hot storylines, the marketing budget and the line's novelty (best when new, tired after about a year),
  capped by stock; merch cuts are paid as royalties; a sell-out is news and needs a restock; a line whose wrestler leaves is cleared at
  30% of its cost. Checked with a throwaway scene: all 188 scripts load; a National top star sells ~275 T-shirts a week (~$30k a month);
  launch (stock paid, wrestler pleased, no duplicate line), a week's sales booked as income with royalties, a 4-week batch selling out
  and the Inbox saying so, restock, and a departed wrestler's line cleared (0 failures); a windowed screenshot of the tab.
  - Not built: no merch for tag teams, stables or the promotion itself; no stock you can run short of at shows (the per-head show
    merchandise is separate and unlimited); prices are fixed; no warehouse costs; the profile doesn't show a wrestler's lines.

- Phase 106 (save v38 unchanged - defaulted exports; the second finance-depth phase) is built: **monthly budgets** (simulation/budgets.gd).
  Four spending levers on a new Budgets tab - Marketing (ticket and PPV demand), Medical (injury chance, faster healing), Scouting (the
  scouting strength behind the free-agent pool) and Travel & Comfort (weekly morale) - each from Minimal to Max. Standard costs exactly
  what the overheads always did (the levers are carved out of them), so the economy is unchanged until a lever moves. The board sets a
  wage budget (the roster's per-show wage bill), reviews it each January, and loses confidence for every month the bill is over it.
  Checked with a throwaway scene: all 187 scripts load; Standard levers + overheads equal the old overheads to the dollar; Max marketing
  lifts demand ~12%; Minimal / Max medical raise / lower the injury chance and Max speeds healing; Max scouting raises the scouting
  strength; Minimal travel costs morale about half the weeks; the marketing line is charged; the wage budget starts above the bill and a
  month over it costs board confidence with an Inbox warning (0 failures); a windowed screenshot of the Budgets tab.
  - Not built: the wage budget doesn't block or warn on signings and renewals (only the monthly check); no budget for production or
    facilities (they have their own screens); budgets don't vary by brand; marketing doesn't target a region or a show.

- Phase 105 (save v38 unchanged - defaulted exports; the first of four finance-depth phases the user chose in chat: loans and debt, then
  monthly budgets, a merchandise business and big investments) is built: **loans and debt** (simulation/debt.gd). A credit rating from
  the board's and sponsors' confidence, months in the red and what you owe sets the interest rate (6-19% a year) and how much you can
  borrow (up to 1.5x your tier's opening cash); loans of 12 / 24 / 36 months repay monthly (interest is a taxable-profit-lowering expense,
  the loan itself is never income), and can be paid off early for 2%. A negative balance costs 2% a month in overdraft interest. Month-ends
  in a row in the red escalate: late wages (morale and opinion fall monthly) from 2, the board's ultimatum at 3, and administration - the
  career ends through the board's dismissal popup - at the difficulty's limit (9 / 6 / 4; since 2026-10-11 always 6) or at once below -1.5x
  the borrowing base.
  New Loans tab on Finances. Checked with a throwaway scene: all 186 scripts load; borrowing (limit, cash arrives, not income), a month's
  repayment and booked interest, early repayment, a promotion held in the red reaching administration at exactly 6 month-ends with late
  wages, the ultimatum, falling morale and a dismissal offer, no loans in administration, and the instant depth limit (0 failures);
  windowed screenshots of the Loans tab in the red and in the black.
  - Not built: no negotiation with lenders and no refinancing; a missed repayment can't happen (it is taken even into the red); the
    late-wages step doesn't touch staff; no selling assets (facility levels, production) to raise cash; Career's "Financial Control"
    rating doesn't count debt.

- Phase 104 (save v38 unchanged - defaulted exports; a chat request: "Rivals' wrestlers don't improve, get injured or have storylines.
  Rivals have one weekly show, no tag belts, and TV deals that are only a network name") is built: **the wider world**. Rivals run up to
  three weekly shows (main, second, development - a database's own list, else by tier), each a TV deal with a fee and an end date that
  the network reviews on the show's running rating (renew, cut, move network, own streaming, or cancel); fees feed the rival's money;
  every show is rated, carded and fights your shows on its night. Main shows split the roster; development shows get the bottom third.
  Tag titles (generated for National / Global, or a database's tag belts) with tag teams; every title is now defended. Injuries on
  rival cards (vacating a long-injured champion), monthly training (young wrestlers ~+2 ability a year), and Feud / Title Chase
  storylines that build heat weekly and pay off at flagships. The promotion profile shows all of it. Checked with a throwaway scene: all
  185 scripts load; a year in the Real World database (20 rivals) and in a generated world - no title held twice, no champion who left
  or doesn't fit the division, no two shows of one rival on a night (0 failures); 106-126 injuries a year; a forced TV review moved a
  flopping show to streaming and cancelled a development show; a ratings battle against a second show; windowed screenshots of the
  profile's Overview, Shows and Business tabs.
  - Not built: brands for rivals (main shows split the roster by rank, not by a draft; a database's per-brand titles roam); trios belts;
    a deal a network drops isn't offered to you; rival storylines are only Feuds and Title Chases (no factions, segments or turns);
    rival tag teams are made up rather than real pairings.
  Then (a chat request, "look into the rival roster growth"): measured over two years, nearly every rival signing came from your
  free-agent pool's monthly turnover (~10 a month, Lifecycle.sign_elsewhere -> Rivals.pick_employer, which only made a full rival less
  likely), against ~6-8 leaving - five generated rivals went from 92 target places to 256 wrestlers and were still growing (Real World's
  20 levelled off near 390 of 284). It predates phase 104. Now pick_employer skips a rival at target + ROSTER_SLACK (2); with every rival
  full, the leaver works "the independent circuit" (Lifecycle.ELSEWHERE_EMPLOYER - in other_wrestlers, back in the pool when the deal
  ends, as before); and Rivals.trim_roster releases up to 2 a month of a rival more than 4 over target (its least valuable - never a
  champion, storyline or tag team member, or one of yours on loan) into your pool. Re-measured: rosters steady at ~330 of 284 (Real
  World) and ~105 of 92 (generated); no script errors.
  - Not built: the independent circuit is just a name (no shows, no titles) and holds ~100 (Real World) to ~200 (5 generated rivals)
    wrestlers at its level; nobody there can be approached until their deal ends and they return to the pool.

- Phase 103 (save v38 unchanged; chat feedback: the search "brings up a modal... the results can just form in a dropdown", "you can't
  search for other promotions", the Promotions tab didn't highlight and was "too much information cramped into this scene") is built:
  search results drop down from the top bar's box as you type (the RichSearchModal overlay is deleted); promotions, their titles and their
  wrestlers are searchable; Rivals has an "Around the Business" tab of its own and the Promotions tab is one full-width table whose
  selected row is highlighted, "Inside X" moving to the profile page. Also: the profile page is reached by path from other scripts (an
  editor that hadn't registered PromotionDetailScreen failed to parse wrestler_detail_screen). Checked with a throwaway scene in the real
  MainLayout (windowed): "world" dropped 35 results under the box, Down x2 + Enter opened Stardom's profile and closed the list; "wwe"
  and "iwgp" find the promotion and its belts; a clicked Promotions row painted BG_ROW_SELECTED; screenshots of all three.
  - Not built: no recent-searches list; the drop-down can't be resized; Around the Business has no filter by promotion.
  Then the FLAT RESTYLE (step 1 of a look-and-feel plan agreed in chat): square corners from three UITheme.RADIUS_* tokens (39 literal
  radii in 14 screens converted), pills replaced by square tint tags, borderless nested cards, Home's news as edge-bar rows, the roster's
  nationality tint dropped. Checked with windowed screenshots of Home, Inbox, a wrestler profile, Rivals, Roster and Free Agency.
  - Not built (the plan's later steps): a swappable palette with a Theme setting (dark, light, colour-blind safe) and a text-size option
    (since built: step 2 below - no separate text size, Interface size covers it); light mode checked screen by screen; the wrestler
    profile rebuilt to fill the screen (three columns under a compact header). The small letter-spaced section captions ("STATUS",
    "LATEST NEWS") are unchanged - the user hasn't decided on them.
  Then STEP 2: swappable themes - UITheme colours became static vars set by apply_palette, a Settings > Display > Theme option ("Dark",
  "Dark (colour-blind safe)") rebuilds the interface in place and reopens the current page; 21 colour consts in 13 scripts became getters;
  promotion-profile history now remembers its rival. Checked with throwaway scenes: all 185 scripts load; switching Dark -> colour-blind
  -> Dark changed GREEN 4cc98a -> 56b4e9 -> 4cc98a, reopened the same page (no start screen), getter tables followed; windowed
  screenshots of a profile's attributes in both themes, Home, Roster and the Boardroom in colour-blind.
  - Not built: light themes (step 3 - since built, below); a few colours are still literals inside UITheme.build_theme (button hovers,
    the danger button) and in portraits / charts (since built: build_theme's are palette colours now); stat bars still lean on colour
    alone (the number beside each bar is the backup).
  Then STEP 3: "Light" and "Light (colour-blind safe)" themes (themes are layer lists; build_theme's literals became palette colours;
  UITheme.toward_text / readable for coloured text and data colours; the gear drawn instead of an emoji glyph). Checked with a throwaway
  scene: windowed screenshots of all 21 navigation screens, a wrestler's Overview and Attributes, an event, the Match Builder, a promotion
  profile and the start screen in Light, and a second pass in Light colour-blind; fixed what they showed (the Internet screen's outlet
  colours and lightened headlines, rival / brand colours as text, faint gold text, the gear); all 185 scripts load; all four themes build.
  - Not built: modals and popups (contract, incident, press conference...) weren't screenshotted one by one - they use the same theme
    and helpers, but a stray colour may remain; rival chart LINES keep the rivals' own colours (some are pale on white); portraits'
    background colours are unchanged.
  Then STEP 4 (the last of the plan): the wrestler profile rebuilt to fill the screen - a compact header with a full-width facts grid,
  the page's buttons on the tab strip, and a three-column Overview (status and title history; best attributes and moves; recent matches,
  affiliations and closest bonds - scouting and deal cards for someone not yours). Checked with a throwaway scene (a finished show with
  three of their matches added): windowed screenshots of a roster wrestler's Overview in Dark and Light, a free agent's Overview, and the
  "All attributes" link landing on that tab with its folder tab lit; no script errors.
  - Not built: the other tabs keep their layouts (Contract & Promises is still one card beside an empty half - since built, below;
    Career History two cards); Recent Matches counts only matches on your own shows (not ones they had at a rival); the old
    _build_rating_block / _build_scouted_block / _build_hair_row helpers are now unused; the small letter-spaced section captions are
    unchanged (since built, below).
  Then (a chat request) the Contract & Promises tab became three cards (The Deal, How They Feel, Promises) and every letter-spaced
  ALL-CAPS heading went: captions as written, card titles a plain heading (UITheme.section_title), table headers no longer upper-cased.
  Checked: all 185 scripts load; windowed screenshots of the Contract tab, the profile Overview, Home and the Roster table.
  Then (a chat request: attributes are what you want to see first) the full attribute block moved onto the Overview, compact - half-length
  fixed bars, Character under Styles, Mental split over two columns - above the three columns (the "Best Attributes" card went).
  Checked with windowed screenshots of a roster wrestler's and a fogged free agent's Overview; no script errors.
  - Not built: the Overview now scrolls a little on a 1440 canvas (the Status column, with its body chart, is the tallest) - since
    built, below.
  Then: the attribute columns shrank to their rows, Status (bars, momentum, body chart) moved into the freed right side of the
  Attributes card, the Attributes & Styles tab went, and the header's facts became three themed rows of five (standing / body /
  business) with new Record, Personality, Lives in, Contract type and With you cells. Checked with windowed screenshots of a roster
  wrestler and a fogged free agent; no script errors.
  - Not built: a free agent's or rival's business row has a single cell (could carry their asking price); the header shows Popularity
    both as a tier word and, for yours, as the Status bar; the brand drop-down cell wasn't screenshotted on a brand split.
- Phase 102 (save v38 unchanged - defaulted exports; a chat request: "profiles for other promotions... roster, belts, champions, tv
  shows, deals") is built: **promotion profiles**. A new full page for any rival (promotion_detail_screen, GameState.selected_rival):
  Overview (identity, description, facts, top stars, champions, news), Roster (sortable table - ability through your scouts' eyes, deals,
  belts, who is approachable; double-click opens a wrestler), Championships (champion, reign, past reigns), Shows (monthly big shows and
  the latest cards) and Business (rating / rank / money / approachable tiles, a 12-week ratings chart against yours, outlook, talent
  war). Opened from Rivals -> Promotions ("Open Full Profile" or a double-click) and from a rival wrestler's profile ("View <promotion>").
  Fixed on the way: rival title matches ignored division and let a champion hold two belts (women held men's world titles), and a
  secondary title could change hands between two undercard workers while its champion was elsewhere; a database flagship (WrestleMania)
  now runs only in its month (flagship_month), the other monthly shows getting generated names. Checked with a throwaway scene: as AEW
  after 120 days, 70 rival champions, 0 in the wrong division, 0 holding two; all five tabs built and screenshotted for WWE; the
  Rivals screen still builds; backdated history names WrestleMania only for April 2025.
  - Not built: no profile for your own promotion in the same layout; rivals' TV deals are just a network name (no fee, length or
    renewal); rival main events repeat the same top two (a pre-existing simplification in Rivals._build_card); ~6 rival title changes
    per promotion in 4 months may be too many.
- Phase 101 (save v38 unchanged - defaulted exports; a chat request: "a custom database with real world promotions, titles, shows,
  tv companies, venues... the top 20 promotions") is built: **a world of promotions in a database**. A mod's new promotions.json lists
  any number of promotions (tier, home territory, brands, titles with divisions and brands, TV shows with night and network, flagship,
  women_only, playable); the New Game wizard offers them in place of the presets, you take one over and EVERY other one becomes a rival
  (no five-rival cap) with its real show names, network, night, flagship and up to six singles titles crowned by division. A new
  tv_networks.json replaces the made-up networks. A promotion based outside the USA signs mostly locals; a women's promotion only women.
  The old promotion.json, which nothing ever applied, now shows up in the wizard too. Shipped mods/Real World 2026/ (20 promotions, 28
  networks, 41 venues, no real wrestlers) and copied it to user://databases/. Checked with a throwaway scene: it validates clean (20 /
  28 / 41, no warnings); taking over WWE gave 192 wrestlers, 16 titles, Raw / SmackDown / NXT with Monday Night Raw (Netflix, Mon),
  SmackDown (USA Network, Fri) and NXT (The CW, Tue) each on its own brand, and 19 rivals (AEW Dynamite on TBS Wednesdays, flagship All
  In...); NJPW 44 of 61 Japanese on World Pro Wrestling (TV Asahi); Stardom 37 women, and as a rival 0 men; 30 days of sim clean for
  each; a windowed screenshot of the wizard's Promotion step with the database's 20.
  - Not built: rivals have one weekly show (WWE as a rival airs only Raw) and no tag or trios belts; networks aren't tied to regions
    (TV Asahi can offer an American promotion a deal, and a promotion's own streaming service is offered to others); a database can't
    name the player's PPVs or set rivals' rosters / cash / fan base directly; no logos ship (licensing); facts are as of 2026 and will
    drift - the README says to edit the JSON.
- Phase 100 (save v38 unchanged; a chat question - "are men and women compared on the same scale of physicality?") is built: **size and
  division-relative attributes**. Attributes are rated within the division (labelled on the Attributes tab and in both reports); the
  women's division has its own weight classes (Lightweight / Middleweight / Heavyweight); a new `Physique` gives size a part in matches -
  a much smaller side beating a bigger one pops the crowd, a squash booked the other way round is docked, the smaller worker takes up
  to 25% more wear, strength counts for more on a bigger body when crediting battle-royal eliminations - and the Match Builder names a
  60+ lb size gap. Checked with a throwaway scene (headless): every touched script loads; 29 women split 7 / 12 / 10 across the classes;
  a 181 vs 310 singles gave the giant-killer note and crowd 2.65 (2.0 the other way), a squash for the smaller man was docked with its
  note, wear x1.25 for the smaller man only, a 10-man Battle Royal ran 9 eliminations, the size hint and report lines read correctly.
  - Not built: size doesn't yet shape quality (a big-man / flyer style clash) or which moves are believable (a cruiserweight's
    powerbomb on a giant); multi-way matches and tags only use side averages; no weight-class titles or weight limits on titles; the
    generator still rolls attributes without regard to build (since built: the follow-up below).
  Then (a chat request) the generator rolls the build first, leaning by archetype (powerhouses heavy, high flyers light), and the build
  shapes the physical attributes (the big stronger and tougher, the small faster and more agile); 3% are genetic freaks who keep their
  build's strengths without its costs, and the reports name a build-defying athlete. Old saves' market records rebuild with the legacy
  generator (records now carry "gen" 2). Checked with a throwaway scene (headless): 3,000 men and 3,000 women each - bulk vs speed
  -0.55 / -0.56, vs strength +0.58 / +0.56, about 1% get the athlete line, 3 of ~630 big workers have 65+ speed; legacy and new records
  rebuild identically; a new game still builds 102 + 2,943.
  - Not built: training and aging don't yet respect build (since built: the next follow-up); a wrestler's weight never changes (no cutting
    or bulking up to change class).
  Then (a chat request) training and aging respect build too (`Physique.get_build_lean` / `get_gain_chance` / `get_decline_scale`): a
  gain in an attribute the build works against lands only 40-100% of the time (training in Development and Staff, and a young body's
  natural growth); in decline what the build costs goes up to 1.4x faster and what it gives 0.6x slower. Build-defying athletes are never
  held back. Checked with a throwaway scene (headless): identical 50-rated men at 300 / 240 / 180 lbs - 372 / 1,000 / 1,000 of 1,000 speed
  drills landed; four birthdays from 36 cost 5.43 / 4.17 / 2.37 speed and 0.84 / 1.48 / 2.06 strength; a fast 300-pounder trained and
  aged like anyone; 60 days of a new game ran clean.
  - Not built: the Training screen doesn't warn that a drill fights the wrestler's build (since built: below); no build-favoured
    training bonus (the big don't train strength any faster than average - they just start higher and keep it longer).
  Then the Training screen's plan editor warns, in orange under the drill, when a drill works attributes the build fights (any with a
  gain chance under 80%), naming them and about how many gains will stick; it follows the drill drop-down live. Checked with a throwaway
  scene: a 295 lb man warned on Aerial (55%) and Conditioning (75%), a 192 lb man on Power (55%), neither on Technical, a fast big man
  never; a windowed screenshot of the editor (the warning wraps under the drill, nothing overflows).
  - Not built: the roster table has no build-conflict marker (since built: below); the generic Physical focus (random physical
    attributes) isn't warned (since built: the Physical-focus follow-up at the end of this entry).
  Then the Training table marks such a drill "<Drill> (build)" in orange with the warning as its tooltip (Drill column 160 -> 220 px).
  Checked: a 299 lb man on Aerial, a 298 lb man on Conditioning and a 182 lb man on Power were marked, a Technical drill wasn't; a
  windowed screenshot of the table. The same scene checked styles by build (10,000 men): average high flying 62 / 51 / 44 / 42 and
  power 41 / 50 / 56 / 62 across 180-219 / 220-259 / 260-279 / 280-300 lbs; 70+ high flying 34% / 12% / 1.7% / 0.4% (the heaviest
  band's few are genetic freaks or all-rounders).
  Then (a chat request: "only freaks fly") BUILD_EFFECTS high_flying went -8 -> -15: without the freak roll nobody from 260 lbs up can
  reach 70 (an all-rounder's best is ~68 at 260, ~62 at 280+). Checked (20,000 men): average high flying 66 / 51 / 40 / 37 across the
  four bands; 70+ 37% / 13% / 0.5% / 0.5% - every one at 260+ a genetic freak.
  Then the Physical focus warns too (`Training.describe_focus_build_conflict`): an orange note under the focus hint (which now also
  follows the focus drop-down - before, it didn't change until saved) and "Physical (build)" in the table's Focus column. Checked: a
  298 lb man warned on stamina, balance, aerial ability, speed & agility (~60%), a 184 lb man on strength & resilience (~55%), a 236 lb
  man and the Balanced focus not at all; a windowed screenshot with both focus and drill warnings showing.

- Phase 99 (save v38 unchanged - defaulted exports; a chat request: "a really big overhaul" of Free Agency) is built: **the world talent
  market**. Every territory has 100-300 free agents (2,943 at a new game), stored as lightweight records rebuilt into full wrestlers from
  their seed when you act on one, with nationalities and names to match (seven new name banks, four new nationalities). Free Agency is
  now four tabs: Free Agents (filters on territory, nationality, sex, age, height, weight, style, gimmick, alignment, ability, potential,
  interest, pay, visa, scouted-only, camp finds, plus search and saved views; a sortable table; tick to compare 2-3; an action bar),
  Shortlist (with Inbox alerts), Signable Elsewhere (rivals' wrestlers on handshake deals - now 14% of rival signings, no buyout - or with
  deals ending or unhappy) and Territories & Camps (scouting cover and open tryout camps). Free agents have an interest in you that moves
  their ask and can refuse; foreign signings need a work visa (a fee and a 1-6 week wait before they can be booked). Checked with a
  throwaway scene (headless, then windowed with screenshots of all four tabs and the compare window): every script loads; 2,943 records
  at their targets, names fitting each nationality, no duplicates, a new game ~1.1 s; a record rebuilt identically (ability 46.2,
  potential 58.2, gimmick, territory); filters (Japanese men 27 and under: 87, none wrong); interest spread for ACW 243 Keen / 1,732 Open
  / 968 Lukewarm; a foreign signing charged its visa, was blocked from booking (ringside and picker) and cleared after 36 days; a Japan
  camp scouted all 275 and added 4 rookies, then refused a second within 60 days; 11 rival wrestlers listed (10 on handshake deals, no
  buyout); shortlist alerts (ask drop, gone) in the Inbox; save / reload kept it all; the report / talk-terms buttons materialised a
  record and opened the popups; 100 days of sim ~2.0 s. A save grows by ~1.2 MB (726 KB -> 1.96 MB).
  Then, from the user's screenshots: the filters became a slide-out drawer on the right (handle + header button with the active count;
  table 2,033 px wide open, 2,450 shut), and every scrollbar in the game got a slim rounded look with a built-in gap from its content
  (theme-wide - see architecture/godot_gotchas.md). Checked with windowed screenshots (open, shut, reopened with filters; the Inbox list).
  Then the Inbox opens the oldest unread message by default, and (the user's idea) the scouting report became the wrestler profile's
  Report tab - a written scout's report for anyone not yours, a trainer's report for yours (Reports) - with the profile showing outsiders
  through the fog (banded ratings and attributes, Scouting / Deal cards, Talk Terms / Tryout / Approach / Shortlist). Checked with
  windowed screenshots: a free agent's Overview, Attributes and Report, a roster wrestler's trainer's report, a rival's actions.
  - Not built: the report's wording is template-built (no variety between writers yet, and a Scout's skill changes how much they see,
    not how they write); the trainer's report doesn't yet quote the coaches' training history; the Report tab has no print / Inbox copy.
  - Not built from phase 99: rivals don't sign from the territory markets (departures just leave) and don't bid on records (only on the
    classic pool and materialised free agents); global Search doesn't find market records; a record's ability doesn't grow while it
    waits; records are Dictionaries with long keys (a compact array form would halve the save cost); a materialised record is rebuilt by
    the current generator, so a game updated between seeding and materialising could differ slightly (the summary fields are restored);
    the extra name banks are built in, not in the JSON pools a mod can replace; the Signable Elsewhere ratings are mostly "???" (rival
    talent isn't scouted - camps and territory scouts only cover free agents); no "wrestler-for-wrestler" trades; saved views can't be
    renamed.

- Phase 98 (save v38 unchanged - PlayerProfile.gender is a new export with a default) is built: **the New Game wizard overhaul**. The
  booker has a gender (Male / Female / Non-Binary) that redraws the avatar silhouettes; avatars now have hair. The Promotion step pins
  the mode switch and a caption at the top and the fog of war and difficulty (moved from the Profile step) at the bottom; the seven
  presets scroll inside a fixed-height list with restyled cards (framed monogram, tier badge, a chip per brand, a two-line description,
  stat tiles); the selected preset can be renamed, re-abbreviated (up to 6 letters or digits) and recoloured, and its starter titles
  follow the new name / abbreviation. Checked headless with a throwaway scene: every script loads; `customize` renamed GWA's four titles
  and kept its home region, and the validation messages fired; the Gender row set all 8 avatars and the preview to Female; 7 cards in a
  560 px list (content 676, scrolling), the options row present, selecting a card restyled it in place; ACW renamed "Atlantic Combat
  Wrestling" / "xcw" / orange started a game with that name, "XCW" and colour and XCW titles, gender Female surviving a save round trip;
  20 days of sim. The headless viewport is square, so the fit at 16:9 is by arithmetic: the page needs ~1,190 of 1,440 px at 100% and
  ~1,020 of ~1,108 at 130% (the list shrinks to ~390). Non-Binary avatars weren't drawn in the test; nothing was looked at in the editor.
  Then reworked from the user's screenshot (cramped, big numbers): the step fills the screen as two panes - compact preset rows with
  small stat columns on the left, an inspector on the right (details, reputation bars, live-renamed championships, "Make it yours"
  pinned at its foot) - and wizard titles are H1. Checked with windowed screenshots at 100% and 130% (fits; fixed an overflow at 130%).
  - Not built from phase 98: the customiser can't change a preset's tier, house style, home region or brand names; a customised
    preset's description isn't reworded; the customiser doesn't check the new name against rival names; gender changes
    nothing but the avatar (no pronouns in Inbox text); uploaded portraits ignore gender; the colour picker offers any colour, with no
    contrast check against the dark theme.

- Phase 97 (save v38 unchanged - PlayerProfile.difficulty is a new export with a default) is built: **sound, audio busses and difficulty**.
  A SoundManager autoload adds Music / SFX / Crowd busses, sets them from Settings (0-100 volume via linear_to_db, mute) and plays sounds
  it synthesises itself: a click on every button (a tick on tabs), a chime or thud with a toast, a ring bell per match and a crowd swell
  after a show sized by its crowd rating (flat / warm / hot / electric). Headless or without a device it stays silent without errors.
  Three difficulty presets (New Game profile step; shown read-only in Settings): Casual / Sandbox (overheads x0.7, tax x0.8, +30% cash,
  no walkouts, board hits x0.6, timing x0.6, injuries x0.85), Promoter / Standard (as calibrated) and Hardcore Booker (overheads and tax
  x1.1, injuries x1.25, rival bids x1.25, board hits x1.3, timing x1.5). Settings has an Audio tab (four sliders with mutes, a test
  sound) and three confirmations (booking an injured / compromised worker, running a show with card warnings, releasing talent).
  Checked headless with a throwaway scene (settings changed in memory only): every script loads; the four busses exist; volume 25 ->
  -12.04 dB, 0 and mute both mute; crowd tiers and levels; the synthesised sounds build (~180 ms, the crowd a forward loop); ACW at each
  difficulty - cash 1.95M / 1.5M / 1.5M, overheads 142k / 202k / 222k, injury chance 2.3% / 2.8% / 3.4%, a forced morale-20 worker
  walking out only off Casual, a 10-point board hit 6 / 10 / 13, a dead-air fan hit 12 / 20 / 30; 30 days of sim; the Audio tab (4
  sliders, 4 mutes) and the Gameplay card (3 checks) built. Not heard: no windowed run with a real audio device.
  - Not built from phase 97: no music (the Music bus is ready); no sound files or mod-supplied sounds; bells and the crowd play after the
    show is run (the run is instant), not in time with each match; (since 2026-10-11 the difficulty presets are gone - replaced by a
    starting budget - so the difficulty notes here are moot:) the difficulty can't be changed mid-game; "zero creative walkouts"
    stops walkouts but not the objections themselves; no difficulty effect on AI booking or free-agent asks; the confirmations don't
    cover the Worker Picker (only a built match reaching the card); the slider writes settings.cfg on every step it moves.

- Phase 96 (save v38 unchanged - no new fields) is built: **one welcome memo, backstage group ideas and a streamlined Inbox**. The owner's
  memo now covers money and facility levels, every TV deal (night, slot, length, production), the brands (size, GM, weekly shows) and the
  board's roster guidelines, and a brand-split start no longer posts its own split memo (Brands.split quiet). Brands are Inbox links now,
  and a brand and a stable with the same name give one link. Worker tag team pitches need a 40+ bond or a working mentorship and give
  +5 chemistry and +4 morale; the Head Booker (or a Road Agent) suggests 1-2 pairings when there is under one team per 8 workers, and a
  Writer pitches a 3-4 star stable monthly - both as Approve / Turn it down requests. The Inbox's tab strip became a category drop-down
  beside the search (live counts), with Mark All Read / Delete Read pinned under the list. Checked headless with a throwaway scene: every
  script loads; an MWE (brand-split) start has exactly one message, the memo, with no split memo; "Crown" as brand and stable gave one
  brand link per mention; a Road Agent suggestion and a Writer stable concept were posted, approving the team formed it (chemistry
  34, morale 66 -> 70) and declining the stable cost nothing; the drop-down listed "All Messages (4 new / 4)" and every category, filtering
  Storylines showed 3 of 4 rows and Board 1; Mark All Read and Delete Read worked from the toolbar and updated the counts; 60 days of sim
  ran clean. Not looked at in the editor (the 2560x1440 layout was only checked for minimum size, which is 0 - nothing forces a scroll).
  - Not built from phase 96: the writers' stable concept is an Inbox request, not a row in the Storylines screen's Writers' Pitches card;
    a staff suggestion names its first member as the request's wrestler, so that worker can't raise a request of their own while it is
    open; brand links open the Brands screen, not a particular brand; the pairing score ignores gimmicks and in-ring chemistry history.

- Phase 95 (save v38 unchanged - Rival.territory_losses is a new export with a default) is built: **the world territory map**. Six regions
  became 14 territories (US East Coast / Midwest / South / West Coast, Canada, Mexico & Central America, UK & Ireland, Continental
  Europe, Middle East & North Africa, Sub-Saharan Africa, Japan, Rest of Asia, Australia & New Zealand, South America), each with loved
  and cold styles (+0.2 / +0.1 / -0.1 crowd stars; the penalty waived for Global and National), a market size, an indie scene and a map
  position that sets travel cost and a small distance draw loss. Market share is derived (reputation, shows in 90 days, TV reach, HQ vs
  rivals' fan base, reach and TV, and local indies); good shows erode rivals' presence (Rival.territory_losses). The Events screen's
  Market tab is a WorldMapView (owner-tinted polygons, gold hover outline, hover card, click to select) beside a territory inspector
  with Schedule Show Here and Deploy Scout. Old saves/mods are renamed on load (Market.upgrade_legacy_regions). Checked headless with a
  throwaway scene: every script loads; ACW starts with 14 reputations; hover + click on all 14 territories outlined, showed the card,
  emitted region_selected and rebuilt the inspector; a technical worker got +0.2 in Japan, 0 in Mexico, -0.1 in South America as a
  Regional and 0 as a National; five 4.5-star PPVs raised the home share 0.31 -> 0.39 and put losses on all five rivals; an old
  reputation dictionary merged (Southeast 30 / Southwest 40 -> US South 40); 40 days of sim ran clean. Not looked at in the editor.
  - Not built from phase 95: rivals don't run shows in territories (their presence is fan base and reach), so only you move the map;
    the map is stylised polygons, not a real projection; three territories (MENA, Sub-Saharan Africa and Rest of Asia's share of the
    old banks) have thin scouting (MENA / Sub-Saharan Africa have none - NamePool has four banks); no balance run for the distance
    draw loss or the culture bonus; the old Market region table (load numbers per region) is gone - the inspector shows one at a time.

- Phase 94 (save v38 unchanged - Promotion.start_brands / start_tv_deals are new exports with defaults; a chat request) is built:
  **real-world roster sizes**. Promotion.ROSTER_RANGES from real active rosters: Global 130-200 (WWE, AEW), National 55-115 (RoH,
  AAA, TNA, NJPW), Regional 30-45 (NOAH, Stardom, ICW), Independent 12-25; a preset rolls within 7% of its size. SEVEN presets now:
  GWA (Global, 150, one roster), MWE (Global, 190, NEW - split into Crown and Vanguard from day one: Brands.start_split, a TV deal and
  weekly show per brand, eight brand belts), ACW (National, 100), NPW (National, 60, NEW), PRPW (38), ICH (32) and UWA (16); the
  start screen marks the default (found by name) and a split promotion's brands. A big roster is a PYRAMID (WrestlerGenerator.
  shape_card: past CORE_ROSTER, depth loses popularity - cheaper, and not main-eventers). Resized with it: FreeAgency's caps and pools,
  the board's ROSTER_QUOTAS (main-eventer allowances measured from real starts), and the starting groups (Factions.STARTING_MAX). A
  lower-carder waits IDLE_DAYS_LOWER_CARD (84) before feeling buried, the main roster IDLE_DAYS (56) - LockerRoom.get_idle_limit,
  used by the weekly morale, the inbox, the staff meeting and the Roster screen. The RosterSelectorPanel keeps its rows (_rows) and
  only restyles / re-orders them (a refresh at 190 rows: ~240 ms -> ~4 ms), building at most ROW_BUILD_BUDGET (40) new ones a frame
  (first paint ~80 ms). Checked headless: every preset starts inside the guidelines (GWA 161: 23 stars, 14 teams / 3 trios / 6
  stables; MWE 186: Crown 93 / Vanguard 93, every belt and champion on its brand, a TV show per brand); new games take 0.05-0.22 s and
  a day ~15 ms at 190; and one-year stress runs (a star-first automatic booker: weekly house shows, monthly PPVs for the big tiers)
  against the old sizes under the same code - GWA ended +8.0M (old size +5.4M), MWE +11.2M, ACW +0.3M (+0.5M), NPW +0.5M, PRPW -0.43M
  (-0.45M), UWA -0.08M (-0.08M); board confidence held up better than at the old sizes; GWA had ~25% of its roster past their idle
  limit on one TV show a week, with morale steady. The booking pages, segment page, group builder and Roster screen work at 190.
  - Not built from phase 94: rival promotions' rosters weren't resized; staff slots and the number of weekly shows a big promotion
    can run weren't changed (a 150-wrestler single-brand roster on one TV show leaves a quarter idle - book house shows, a second deal
    or split the brands); a custom promotion is still 12 / 18 / 24; the Regional and Independent money losses in the stress test are
    the same at the old sizes (the crude booker - see "Engine and economy tuning").
- Phase 93 (save v38 unchanged - Faction.manager is a new export with a default; a chat request) is built: **Tag Teams & Stables is one
  list** - the Tag Teams / Stables folder tabs are gone; a Show filter (All, Tag Teams, Trios, Stables - remembered; the old stables
  link opens on Stables), a Manager column and a Managed tile, and one "Form a Team" button that opens the Group Builder with all
  three kinds (starting on the filter's). **Group managers**: the Group Builder's top bar has a Manager (a StaffPickerModal of your
  free staff Managers, plus wrestlers outside the group as on-screen mouthpieces); a staff Manager speaks for every member
  (Staff.get_manager_for falls back to the group's; each member's draw bonus is a personal manager's x GROUP_MANAGER_SHARE - Tag Team
  0.5, Trio 0.4, Stable 0.3 - still scaled by how they feel about the manager) and takes no other client (one client each:
  Staff.get_manager_client; the wrestler profile's picker skips them); releasing the Manager or disbanding frees them. The Chemistry
  card says what the manager adds and How They Get On lists each member with the manager. The group page shows the manager and its
  button is "Edit Group...". Checked headless: no tabs, one button, the filter (all 6 groups; Stables only, remembered), the builder
  starting on Stable and switching, a team formed with a staff Manager (both members managed, a draw bonus exactly half a personal
  manager's, the Staff screen counting them busy), the Manager refused a second group, a member refused as manager, a wrestler
  mouthpiece giving no draw and freeing the Manager, a released Manager unmanaging the group, and the stables link - 0 failures.
  - Not built from phase 93: a group manager at ringside (interfering, distracting) - that's still the match's own interferer; a
    manager doesn't affect chemistry; a wrestler's own manager and their group's don't stack (their own wins).
- Phase 92 (save v38 unchanged; a chat request) is built: **the Group Builder** - forming a tag team, trio or stable (Tag Teams &
  Stables' Form button) and editing one (the group page's "Edit Members...", replacing its Add Member list pop-up; FactionPopup is
  deleted) is a full page (UIManager.open_group_builder, on the booking hand-off): kind, name (suggested until typed) and a stable's
  leader; member cards (drop names on them; "Tick a name" placeholders up to the minimum); Chemistry and How They Get On from
  Factions.forecast_group - the real starting chemistry (get_starting_chemistry, split out of create) or the group's own, the match
  bonus it buys, teamwork, languages (barrier / countrymen / shared tongue), faces and heels, unhappy members who might walk out,
  brands, popularity and the draw, and every pair's feeling with why (enemies: "refuse to work together"); a live warning
  (Factions.check_members + the name) with Form disabled; the roster as a tick list with the profile over it. Save applies the whole
  member list at once (Factions.set_members - a partner swap never breaks the team up). Also the Segment Builder's aim got rows of its
  own (the aim beside its explanation; target and Interviewer halves - names no longer cut off), shorter slot prompts ("Click to change" /
  "Filling from the roster"), "Who's in it" / "The aim" headings, and the two cards stretching down the page. Checked headless: the
  aim's widths and rows, uncut names, the cards reaching the foot; forming a tag team by click and drop, the forecast equal to the
  chemistry it formed with (38), a full team refusing a third, enemies refused and Form disabled, the partner swap (38 -> 33 chemistry,
  team names moved), and a stable with a chosen leader - 0 failures.
  - Not built from phase 92: the forecast doesn't weigh styles or personalities against each other (the game doesn't either, for
    groups); a group's past record and chemistry log aren't on the page (they're on its own page); disbanding stays on the group page.
- Phase 91 (save v38 unchanged; a chat request) is built: **the Segment Builder is a full page** like the Match Builder. Add a Segment,
  a segment slot and Edit on a segment open SegmentBuilderScreen (UIManager.open_segment_builder), which hosts SegmentPopup in page mode:
  storyline / segment / length along the top; the people slots, the aim and its target, the Interviewer; a storyline card (stage, heat,
  people, the stage's hint, what the kind does) beside How It Will Land (Storylines.forecast_segment - the predictable part of
  rate_segment, split out: expected stars and the night's range, each person's skill, face-vs-heel, staff help); a live warning
  (Add disabled while it stands); the Match Builder's profile panel and roster on the right - click a slot then a name (it moves on to
  the next slot), or drag a name onto a slot (outlined while dragging; the lead dropped on the second slot swaps them). No worker picker
  pop-ups. The full-page hand-off is generic now (UIManager.open_booking_page / finish_booking_page / take_booking_result, BOOKING_PAGES;
  the match builder's calls are shorthands). Checked headless: the page opens and fits, roster target and auto-advance, drop and swap,
  the forecast against 400 real rolls (2.77 vs 2.77 stars), the aim's target from the roster, Add / Edit-in-place / Cancel back on the
  show, the spent page off Forward, a storyline's card and its "everyone takes part" kind, and the Match Builder's result still coming
  back - 0 failures.
  - Not built from phase 91: the Interviewer is still a small pop-up list (staff, not the roster); the storyline creation popup
    (StorylinePopup) and the post-match angle popup (PostMatchPopup) are still overlays with worker pickers; How It Will Land doesn't
    forecast an aim's effect (the momentum or popularity it would move) or a group storyline brawl's side-by-side quality; an unfinished
    new segment isn't kept as a draft when the page is left (a match is).
- Phase 90 (save v38 unchanged; a chat request, not a numbered prompt) is built: **weekly series settings and show lengths**. The Series
  tab's "Settings..." (SeriesSettingsPopup) renames a series (its deal and coming episodes too), moves a House / Web series to another
  night (coming episodes and their booked cards move, each under a week, still a week apart; blocked by another series, a one-off on a
  landing date or a taped episode), sets a House (30-240) or Web (15-300 minutes - a streaming show runs as long as you like) length,
  changes its brand, gives it its own booker (a Head Booker or Writer whose eye drives the advice on its episodes) and sets its default
  broadcast booth. A TV series' night, slot, length and fee are renegotiated with the network (TvNegotiationPopup.open_renegotiation ->
  Finances.renegotiate_tv_deal: fair fee re-rated for slot and length, the usual 3 rounds, a 30-day cool-off after a deal or a walk-out,
  moving the night costs 3 network confidence). New deals are for a length: networks give Regional 30-90 minutes (60 first), National
  60-180 (120), Global 90-240 (180); the fee scales by (length / standard)^0.8, and the new-deal form has a Show length choice. An
  episode must fill its series' window (TV 85-100% of the slot, House 85-115%, Web 70-130%). Checked headless (National start): rename,
  night move with a booked card, blocking cases, lengths and windows (120 -> 102-138; web 300 -> 390 max), booker advice and signature,
  booth seats, offer lengths and fees (18,235 / 31,749 / 43,914 for 60 / 120 / 180), a too-long length refused, an accepted
  renegotiation moving the deal, series, episodes and due night, the cool-off, the counter-then-walk path, save / load, every settings
  window and form, and 14 days of calendar top-up on the new night - 0 failures.
  - Not built from phase 90: **balance** - a new game's TV show now fills its slot's window (a National start's 120-minute deal:
    102-120, where the old TV Show range was 120-180; a Regional start's 51-60) and the multi-year stress test hasn't been re-run against
    it; deals from before phase 90 keep the old range and are paid as the standard length. A House or Web series' length has no money
    side (a longer house show doesn't sell more tickets or cost more to run). Not editable yet: a series' venue / region, its show type,
    and one-off shows' lengths. A renamed series' old inbox links to its not-yet-run episodes stop working. The booker only drives
    advice - they don't book cards themselves or change how a show rates. Renegotiation can't change the deal's months or the
    production standard.

- Phase 89 (save v38 unchanged) is built: **the Roster table sorts by any column** (click a title; again to reverse; " ▲" / " ▼"), text
  A-Z and numbers highest first on the number behind each cell, on all five tabs, kept across tabs, the division filter and leaving the
  page. **A wrestler's profile steps through that order**: "‹ Previous  N of M  Next ›" in the top strip (tooltips name who is next) and
  the arrow keys (Up / Left back, Down / Right on - not while typing or with a modal open), wrapping at both ends, keeping the profile's
  tab, and without piling every step onto Back (`UIManager.retarget_current`).
- Not built from phase 89: the sort isn't saved (a new session starts in roster order) and there is no multi-column sort; other tables
  (Staff, Training, Free Agency...) don't sort by column yet; the profile sequence is only the Roster table's (a profile opened from
  another list still steps through the roster); stepping doesn't reach alumni or other promotions' wrestlers. Verified headless with a
  throwaway scene on the real main layout (Global preset): all 112 column clicks (56 columns over the five tabs, twice each) left the
  table in order by that column with the right arrow, the second click reversed; an age sort was kept on Career and Contracts and under
  the women's filter, and matched `profile_sequence`; on the profile, Next / Previous and 35 Down / Right presses walked the exact order
  and wrapped both ways, Up / Left went back, a focused LineEdit blocked the keys, every tab was kept, and Back went to the roster in one
  step - 0 failures, every script loads.

- Phase 88 (save v38 unchanged) is built: **the Match Builder is a full page** (`match_builder_screen`, opened through
  `UIManager.open_match_builder` for Add Match, Edit and card slots, and handing the match back to the show when saved) - a configuration
  bar across the top, the sides and "Around the match" (guest commentator, special referee, interferer) on the left, a built-in roster
  selector on the right (search, alignment / gender / availability / brand chips, sort; click a row to fill the active slot, then the
  next), and the rules, notes, matchup and Head Booker advice with Save / Cancel along the bottom. **`StaffPickerModal`**, the staff
  counterpart of the worker picker (filters, attribute sorts, an inspector with every attribute bar), replaces the Job Market's role
  drop-down (Browse & Hire), adds one-on-one coach assignment to the Training screen, and replaces the broadcast booth's seat drop-downs.
  (Reworked after phase 89 from the user's screenshot: the roster selector runs the full height of the right column, the configuration
  and the match info moved into the left column - the info straight under the sides, filling the empty space - the "Change Wrestler"
  links are gone (click a card to select its slot, "Make winner" on a side sends it over), and a crowd match's field is ticked in the
  roster list. Checked headless at 2560x1440: selector 868x1280 from the page's top to its foot, no overflow for Singles, Six-Man,
  Fatal Four-Way, Battle Royal and Royal Rumble, card click / roster click / Make winner / tick in and out all worked.)
  (Second rework: a crowd match's winner is a drop-down of the entrants rather than a pill each; the Guest Commentator and Special
  Referee are picked from the side roster, not a pop-up; the roster's sort sits right-aligned by its heading and its row pills are
  fixed-width columns. Checked headless: 32 rows' four right-hand columns at identical x (an injured wrestler's pill included), guest and
  referee set from the roster with no modal opened and the selector back on its slot, and the winner drop-down listing and following
  the entrants in a Battle Royal (8), Royal Rumble (20) and Gauntlet (4) - 0 failures. Still a pop-up: the interferer and lumberjacks.)
  (Third rework: a tabbed read-only profile - WrestlerPreviewPanel - above the roster shows whoever the pointer rests on, after a 0.18 s
  delay, and can be hidden. Checked headless: preview 470 high with the list at 524 (937 collapsed), no swap before the delay or on a
  quick sweep, all five tabs within the width and height, the tab kept for the next wrestler, a filled slot previewing its holder -
  0 failures. Not built: hovering the left-hand cards, the interferer / lumberjack pickers and other screens' lists don't preview.)
  (Fourth rework: lumberjacks are ticked in the side roster - "Tick Lumberjacks in the Roster" / "Done" - and the roster's filters are
  one row of titled drop-downs. Checked headless: tick / untick / chip × / Fill Ringside all kept the ticks in step, no pop-up, Done, a
  card click or a stipulation change left the tick list; filters on one row with the gender filter working - 0 failures. Still a
  pop-up: the interferer. Considered: drag-and-drop from the roster onto a card, as an extra to click-to-fill.)
  (Fifth rework: drag-and-drop from the roster onto any card - swapping if they're already in the match - the guest commentator,
  referee, interferer, lumberjacks and a crowd match's field, with the valid targets outlined in teal while dragging; the interferer is
  picked from the side roster too, so the page opens no worker pickers. Checked headless with a real mouse drag pushed through the
  viewport (row -> side 2's card: filled, 4 targets outlined, cleared on drop, the row's click not fired), then swap, guest, referee,
  interferer (roster and drop; refused on a clean finish), lumberjack and Battle Royal drops - 0 failures. Not built: dragging a card
  back out to empty a slot or between sides by the card itself, and dragging on the overlay builder.)
  (Layout fix from the user's screenshot: the lengthened winner hint didn't wrap and pushed the right column off screen - it wraps now;
  the profile's "Hide profile" is "Hide", and the guest / referee buttons size to their text. Checked headless: page within its frame
  and nothing spilling out of the right column for Singles, a lumberjack title match with a staff referee, interference, Fatal
  Four-Way, Battle Royal, Royal Rumble and all five profile tabs, and every slot button's text shown whole - 0 failures.)
- Not built from phase 88: the guest commentator, referee, interferer and lumberjack slots still open WorkerPickerModals rather than
  targeting the page's roster selector (since built: the reworks after phase 89 - all four use the selector and take drops); the special referee's staff drop-down (Referees / Managers / Road Agents) wasn't moved to the
  StaffPickerModal; a staff member's own "Assign Worker (1-on-1)" still lists wrestlers in a plain popup; the modal's content needs about
  1590 canvas pixels wide (the inspector's attribute captions), more than its 1280 minimum; the Match Builder's overlay mode is kept
  (nothing opens it now). Verified headless with a throwaway scene at 2560x1440 on the real main layout: the page opened in a
  2266x1340 content area needing 725 px of height with nothing outside a scroll container overflowing (Singles, Battle Royal, Six-Man
  Tag, Fatal Four-Way); picking side 2's slot and clicking a roster row filled it and moved on to the next slot; Save put the match on
  the card and returned to the show with no Forward entry; Edit opened as "Save Changes" and Cancel left the card alone; the hiring
  picker listed all 24 candidates with a 13-part inspector and kept them through three sorts; a booth seat picker listed Nobody plus 34
  people and filled the seat; the Training editor's Assign a Coach put a coach on the wrestler; every script loads and 30 days run - 0
  failures.

- Phase 87 (save v38 unchanged) is built: **sponsor negotiations and clauses, and the second stress test's storyline and brand fixes**.
  Sponsor offers open `SponsorNegotiationPopup` (like the TV one): monthly fee, 3 / 6 / 12 / 24 months, a clean content clause (+15% a
  month; a fine of half a month's fee per Bra & Panties or hardcore-boundary match on any show) and a card activation (the sponsor
  presents every Main Event or PPV: a signing bonus now, a fee per show, half the bonus docked after 120 days without one). Three answers,
  counters at its fair fee, and an ask over 50% above fair insults it into walking. Invasion defenders are gender-compatible with the
  invaders (the invaders' majority gender unless mixed bouts are allowed), and a group storyline's Ambush / Confrontation goes ahead with
  a majority of both sides (card suggestions, the segment popup and `run_segment`). New games with 20+ workers start with a heel stable
  (The Mole) and every roster that can gets a face and a heel group (Corporate Mandate). The brand-split popup warns in amber when there
  are more brands than weekly TV shows.
- Not built from phase 87: an activation doesn't rename the show ("presented by" is only in the ledger); the clean content clause
  doesn't look at segments or angles, only match stipulations, and the booking UI doesn't warn before you break it; sponsor renewals
  keep their clauses but aren't renegotiated; the TV-split warning counts TV deals only (not Web Shows or brand assignments) and doesn't
  block the split; a group brawl's absentees aren't named in the result; the face / heel group top-up can fail on tiny rosters with no
  same-gender pair of an alignment. Verified headless with a throwaway scene: every script loads; 48 new games across the four presets -
  every 20+ roster had a Mole target and a face and a heel group (Independent rosters of 10-16 missed one in 2 of 12 runs, both with no
  possible same-gender pair); fair sponsor terms accepted with the PPV bonus paid, a 30%-over ask countered twice then walked (or was
  accepted), a 100%-over ask walked at once, a PPV with a Bra & Panties and a Hardcore match paid the activation fee and a clean content
  fine; under a Never policy every Locker Room defender matched the invaders' gender, an Ambush ran with one of six injured, and 32 of 32
  Invasions (every eligible faction over four Global games) concluded; the split warning appears only with more brands than TV shows;
  90 days of `advance_day` - 0 failures.

## Explicitly deferred / not started

Nothing in the sidebar is left as "Coming Soon" any more, except Search results that
have no page of their own. There is no save deletion, no rename/notes for slots, and no
per-slot thumbnails.

## Known inconsistencies worth fixing opportunistically

- **No test folder in the working copy** (found in the 2026-09-24 docs audit) - none of the `phNN.gd` scripts the phase notes mention
  exist here, so phases are verified with throwaway scenes instead. If the old tests are ever restored they will be stale: `ph10`
  expects numbers in `MatchTypes.describe_effects` / the builder's directive text (removed by phase 39's booker's-intuition pass),
  `ph21` reads `StorylinePopup._second_dropdown` (replaced by phase 38's slot cards), and any test that reads
  `MatchBuilderPopup._slot_dropdowns` / `_interferer_dropdown` or `SegmentPopup._lead_dropdown` / `_second_dropdown` /
  `_target_dropdown` / `_interviewer_dropdown` must switch to `_slot_picks` / `_interferer` / `_lead` / `_second` /
  `_target_worker` / `_interviewer`.
- `Wrestler.shaved_until_day` means two things (the Bald -> Short date, then the Short -> Medium
  date), so every "is shaved" check must also test `hair_style`. A separate field would be clearer.
- Some popups still use hard-coded widths (e.g. `Vector2(300, 0)`) tuned by
  eye rather than derived from content. They work, but if fonts change size
  they may need re-tuning.
- Portraits are the Godot icon placeholder (`icon.svg`) with a role-coloured
  frame, unless a mod supplied a picture (phase 29).
- Found in the 2026-09-24 docs audit:
  * **Builds exported before 2026-09-25 still contain the old (since deleted) Discord webhooks** - share only newer exports (feedback
    now goes through the `FeedbackRelay` Cloudflare Worker).
  * A few data palettes (`PortraitView`, `PromotionPresets`, `Brands.DEFAULT_COLORS`, the finance chart's line colours) and
    `start_screen.gd`'s gradient still spell out hex values - they are data defaults, not theme colours.
- `Show.matches` is `Array[Dictionary]` rather than a typed `Resource` —
  a deliberate simplicity tradeoff at the time, but if match-card data
  grows more complex (e.g. per-match stipulations), consider promoting it
  to a proper `BookedMatch` resource class matching the pattern everything
  else uses.

## Open design questions raised but not resolved

- Whether `TV Shows` and `Events` should have stayed separate sidebar
  items even though they share one underlying system (currently merged
  into a single "Events" item — see the data_models docs' `Show` section for
  the reasoning that led to merging them).
- Additional sidebar items discussed as good future additions but not
  added: Rankings, Scouting, Merchandise, TV Deals, History/Records.
  (Relationships became the Locker Room screen; TV deals live on
  Finances -> Deals and past shows on Events -> Archive.) A Settings item
  (gear icon, likely pinned outside the scrollable nav group) was also
  discussed - since phase 59 it is a gear on the top bar, next to the hamburger menu, rather than a sidebar item.
- Additional in-ring styles beyond the six currently modeled (Brawling/
  Technical/Submission/High Flying/Hardcore/Powerhouse) weren't pursued
  further, but Striker/Showman were mentioned as genre-typical categories
  worth considering if the style list ever needs to grow.
