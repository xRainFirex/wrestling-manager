# Roadmap archive

Completed phase history moved out of ROADMAP.md (phases 1-86, the numbered rounds, the post-phase-55 debt sweep, the balance passes, the
fan segments, the two three-year stress tests and their "Not built from phase N" notes), newest first. Phases 53-71 were moved here on
2026-09-26 (phase 58 was built after phase 59), and phases 72-86 with the passes and stress tests between them on 2026-09-27: phase 76
was built after phase 77; the balance pass and the fan segments came between phases 74 and 75; there are no phases 81 or 82 (the phase 82
prompt repeated phase 80's); phase 86's prompt called it phase 85.
Each note describes the state when that phase was finished; later phases may have built some items since - check ROADMAP.md and the code
for what is still open.

- Phase 86 (save v38 unchanged) is built: **four more storylines** - The Mentor's Shadow (protégé and mentor team, resentment, a split,
  then the payoff), Can They Co-Exist? (rivals forced to team, optionally around a tag title, then a Street Fight / No DQ blow-off), The
  Mole / Infiltration (a face works with a heel stable, sabotages it, reveals themselves - chemistry -15 - and fights it) and Corporate
  Mandate (a heel authority group against face rebels, ending in War Games, an Elimination Chamber or Elimination Rules). Popup slots,
  writers' pitches and badge colours included. Also fixed alongside: the Brands Roster tab's multi-selection now shows (a gold row tint,
  `UITheme.BG_ROW_SELECTED`, repainted on `multi_selected` - the stripe colours had hidden the Tree's own selected style), and no-page-scroll
  containment: Free Agency is a plain locked frame (tiles pinned, the Talent Pool table fills and scrolls itself), Rivals -> Promotions is
  two columns (the table with `fill_tree`, no longer `scroll_vertical_enabled = false`, over a scrolling news card; the rival inspector
  scrolls inside its own card), and Alumni pins its tiles / induction card with the tables and candidate list scrolling inside themselves.
  Feuds and the Storylines schedule already scrolled inside their frame (unchanged). Checked headless: each page needs at most 655 of the
  1344 px available, and no Tree has scrolling off.
- Not built from phase 86: **nobody is actually booked into a tag team** for a Mentor or Co-Exist (they team by being booked together;
  no Faction is made), and a Co-Exist's tag title isn't checked against who holds it (it is flavour and a card-suggestion label); the Mole
  joins the stable only when `Factions.add_member` allows it; the infiltrator's alignment isn't changed at the Reveal (already a face);
  "Handicap" mandates aren't enforced (any match between the sides counts); card suggestions for a "together" stage suggest a segment,
  not a tag match; writers only pitch a Co-Exist for two wrestlers who already dislike each other (a negative bond). Verified headless
  with a throwaway scene: each kind created, fed through every stage and concluded (a Mentor match against each other doesn't move Under
  the Wing, the Turn is offered at the Parting of Ways, the bond fell 0 -> -10, the protégé won +6 popularity and +10 momentum; a
  Co-Exist tag match only counts together, a Standard or a teamed payoff is refused, a Street Fight pays it off; the Mole joined the
  stable, cost it 1 chemistry a match, the Reveal took 15 and removed them, the reckoning concluded; a face "authority" refused, a plain
  tag didn't settle the Final Stand, War Games did), pitches built for three of the four, and each kind's popup form filled - 0 failures.

- Phase 85 (save v38 unchanged) is built: **special guest referees, biased officiating and ref bumps** (since built: phase 78's "no
  special referee"). A match can have a guest referee - a wrestler not in it (paid, no wear, no injury roll) or a Referee / Manager / Road
  Agent on staff - impartial, booked to favour a side, or left to their own leanings (a wrestler leans to friends and away from enemies).
  A fast count for the winner protects the loser like a screwy finish; a slow count for the loser gives the winners momentum; a heated or
  violent match can see the ref bumped; a referee feuding with the loser adds +8-12 heat. Match Builder row with conflict-of-interest
  hints; a teal "Ref:" badge on the card.
- Not built from phase 85: **the referee never changes the booked winner** (the core rule - a bump or a crooked count is colour, not a
  result change), and a bump doesn't cause a DQ or a second referee; **staff referees have no bonds**, so their leanings are always
  impartial; the Love Triangle payoff doesn't yet use the guest-referee slot (it still reads the three participants); no ref in the Head
  Booker's advice or the fan-segment tastes; drafts don't keep the referee. Verified headless with a throwaway scene: a referee in the
  match refused, a staff referee and a bias without a referee checked; a fast count for the winner (loser protected, morale unchanged,
  the referee at 100% condition and not a participant, their feud +9 heat); a slow count by a staff referee (clean, winners' momentum);
  13 ref bumps in 40 hardcore matches; the Match Builder restoring and writing back the referee and bias; a 14-day sim; 0 failures.

- Phase 84 (save v38 unchanged) is built: **worker boundaries, booking refusals and novelty matches**. Every generated wrestler has
  boundaries (blade, hair, hardcore, intergender, mask, high-risk, squash, unprotected job, and for women the opt-in Bra & Panties),
  rolled from their style, age, standing and mask. A booking that crosses one is refused with "X refuses to take part: will not ...";
  the Match Builder warns live, the pickers badge who would refuse, and "Override boundaries" books it anyway - they then object before
  the show (force: morale -25, opinion -20, the locker room unsettled, maybe a walkout; or scrap). The Bra & Panties match (women only,
  willing workers only - never forceable, ends only by Stripped / Disrobed) delights casuals (+2-4), upsets families (-4-8) and costs
  2 sponsor confidence outside Hardcore / Sports Entertainment promotions. The wrestler page lists each boundary.
- Not built from phase 84: **boundaries never change** (no persuasion, contract clause or age softening), and they aren't in the
  contract talks or the importer's wrestlers.json; **rival and AI-built cards ignore them**; the "job" boundary overlaps Resistance's
  own "job" objection (both can fire); a Head Booker gives no boundary advice; no evening-gown or other novelty stipulations beyond Bra &
  Panties; an older save's wrestlers keep the defaults (willing, not Bra & Panties) rather than being rolled. Verified headless with a
  throwaway scene: 300 generated wrestlers' refusal counts (no man with a Bra & Panties key); a man and an unwilling woman refused from
  Bra & Panties (the latter even with the override); willing women booked with only the Stripped finish offered; a First Blood blade
  refusal enforced, then overridden, raised as an acute objection, "alter" refused, forced (morale 52 -> 27, a bystander -1, walkout)
  and not raised again; a squash refusal checked on the loser only; a run Bra & Panties match moving families -4 and casuals +3, sponsors
  down; the forecast lines; the picker and Match Builder opening; a 14-day sim; 0 failures.

- Phase 83 (save v38 unchanged) is built: **external JSON data pools**. Name banks (about 200-250 anglo and 70-100 per other bank, per
  list), 557 nicknames in seven gimmick flavors plus the ring-name words, 174 finishers and 160 signatures across the six move types, and
  the 37-gimmick catalogue (with flavor tags) now live in `res://data/pools/` and load through `DataPools`; the old in-code lists are the
  fallback. A mod database can ship its own copy of any of them (gimmicks merge, the rest replace), validated with the rest of the mod,
  kept for the whole game (`Promotion.data_mod`) and shown in the exported template. Generated wrestlers now get moves with their real
  type and a nickname in their gimmick's flavor.
- Not built from phase 83: **the Mod Manager doesn't list a mod's pool files** (the validate report has "pool_files", nothing shows it);
  **no in-game editor** for the pools; the **name-bank weights and nationalities** (`NAME_POOL_WEIGHTS`, `POOL_NATIONALITIES`) and the
  **ring-name flavor table** `GIMMICK_FLAVORS` stay in code (gimmicks.json's "flavor" wins over it), so a mod can't add a fifth bank;
  staff names still come from the same banks; `NamePool.gimmicks` (an old flat list) is unused and left alone. A family member keeping
  their own first name with a shared surname can still mix banks (`Families.share_surname`, phase 26 - pre-existing). Some move names
  were renamed away from real wrestlers' trademarks; the pool is generic. Verified headless with a throwaway scene: pool sizes from JSON,
  no load problems; 200 identities whose nationality and surname match their bank; ring-name suggestions; gimmick fits identical from
  JSON and the built-in table (1,480 wrestler x gimmick pairs); a test mod with its own Japanese names, a broken nicknames.json (reported
  by validate, fell back to the defaults), a gimmicks.json adding one gimmick and skipping a bad one, and the old flat moves.json (used,
  typed); the active mod restored after validate; a mod game, a default game (mod pools gone) and a game from the exported template
  (validates with no errors or warnings) each started and simulated; 0 failures.

- Phase 80 (save v38 unchanged; the task called it Phase 79, a number the media scrums already had) is built: **pre-match incidents,
  entrance attacks and in-ring rituals**. A match can have one thing before the bell (`PreMatch`, "+ Pre-match" on its row): an entrance
  ambush (victim -10-20 condition and a zone of body wear before the match is rated, +0.10-0.25 crowd, +2-4 heat), a promo (mic skills
  and charisma: +0.15-0.30 crowd, +3-5 heat), a spectacle entrance (2-3 minutes, 3% of production, +2 momentum, +0.10-0.20 crowd) or a
  code of honour (clean +0.2 quality, or a fake-out cheap shot: -5-8 condition, +0.10-0.20 crowd, bond -5). The minutes count towards
  running time; the result carries a purple "Before the bell:" note and the card a "Before: Kind" badge.
- Not built from phase 80: **the victim isn't asked** - no Resistance check, and the instigator's disposition isn't checked (a face can
  ambush); **the Match Builder doesn't show it** (it's on the card row only) and **the crowd forecast / FanSegments tastes ignore it**;
  **an ambush can't stop the match** (no "victim can't compete" or substitute); the heat only reaches a storyline already related to the
  match; one incident per match, and none on segments. Verified headless with a throwaway scene: all five variants booked on singles
  matches and run through `MatchEngine.book` - the note on line 2 with the ratings still on line 1, an ambush victim 100 -> 80 with the
  ambush counted in the wear badge, the spectacle's momentum and cost, the clean honour quality, the cheap shot's bond; 15 pre-match
  minutes added to the timing; a stale incident ignored; the popup adding a fake-out and reopening for an edit; a 14-day sim; 0 failures.

- Phase 79 (save v38 unchanged) is built: **booker profile effects and post-show media scrums**. A show in the booker's home region
  (from their nationality) draws 3% more and earns every fan segment a little local respect. Veterans give an older or Renowned booker
  more patience before objecting to a loss (x0.88); selfish stars push back on a booker under 35 below Respected (x1.15). Standing softens
  a network's over-asking penalty (to x0.7) and lowers the board's request threshold (up to 10 points). A booking style (New Game) makes
  its fan segments trust scrum answers (x1.5). After a PPV, flagship or title-change TV night the Show Report offers a media scrum:
  three questions from Ringside Report, The Mat Insider and Backstage Whispers (dirty finish, title change / upset, injury, star left
  off / disgruntled worker, else the night), three answers each moving fan segments, morale and opinion, sometimes baiting a rival into
  replying. Soundbites run in Monday's dirt sheets and the Fan Feed; the memorable one goes in the journal.
- Not built from phase 79: **there is no home-region picker** (`PlayerProfile.home_region` exists but only the nationality sets it), and
  a non-American booker's home is simply "Overseas" (since built: phase 95 - it is their own country's territory); **the booker's age /
  standing isn't shown in the Resistance popup** (only on the Profile screen); **the booking style has no effect outside scrums**; the
  question pool is fixed templates (no follow-ups, no wrestler-requested pressers, no pre-show press conferences); **a rival's reply
  doesn't change its behaviour** (log, dirt post and Online +1 only); `simulation/shows.gd` needed no change - the rules live in `Media`.
  Verified headless with a throwaway scene: home demand x1.03 at home and x1.0 away; an established booker's veteran multiplier 0.88; a
  PPV with a dirty finish, a title change and an injury produced three filled questions, three answers moved segments and morale, a
  second scrum refused, the journal and two SOUNDBITE dirt stories written; the modal opened, answered and closed; a 30-day sim; 0
  failures (no selfish worker on the test roster, so the young-booker pushback wasn't exercised).

- Phase 78 (save v38 unchanged - the task said keep 37; it was already 38) is built: **broadcast booth, custom show names, guest
  commentators and dirty finishes**. A new TV deal's weekly show is named in the negotiation window (checked for clashes). Every broadcast
  show (TV, PPV, Web) has a booth - an Announcer on play-by-play and two colour analysts (Announcer, Manager, legend or wrestler), a series
  default with per-episode overrides - worth up to +0.2 crowd stars a match. A match can have a guest commentator (no wear, paid, an
  appearance; feuding with someone in the ring: +0.1-0.2 crowd stars and +3-6 heat). Three finishes: Distraction / Roll-up, Backfired
  Interference (the ally and the loser fall out, the winner gets a big win) and Commentary Distraction (needs a guest) - all protect the
  loser, and add +5-10 heat to a storyline behind them.
- Not built from phase 78: **booth members get no pay or appearance credit** (only a match's guest commentator does), and the booth has
  no chemistry or hot-mic events; **the booth is set per show / per series, not per match** - a match's "override" is its guest
  commentator; **a colour analyst who is also wrestling on the card isn't flagged**; **an inferred distractor** (none named) is only a
  storyline rival of the loser (distraction) or a stablemate (backfire) - otherwise it's an unnamed commotion; **a backfire's ally isn't
  asked whether they'd help** (no Resistance check); **there is no special referee (since built: phase 85's guest referees) or a
  commentator taking a bump**; the Commentary Distraction is simply dropped from the finish list without a guest. Verified windowed with
  a throwaway scene: a TV deal signed under a custom name (series and episodes), duplicate and blank names refused; each new finish
  validated, booked and narrated, loser protected, feud heat +5-10 with the bitter note, the backfire's bond falling and the winner's
  momentum rising; a feuding guest commentator's crowd and heat bonus with no wear and appearance credit; a full card run with a guest who
  wrestled later (no double-booking wear) and the booth in the report; the Match Builder keeping Caused By / Guest and offering Commentary
  Distraction only with a guest; a 30-day sim; 0 failures.

- Phase 76 (save v38 unchanged - the task said keep 37; it was already 38) is built: **TV broadcast depth, advanced storylines, Academy TV
  and a living world**. TV deals have a time slot (Prime Time x1.3 rating, +25% ad money, stricter network; Midday; Late Night x0.6,
  cheaper, lenient) and are negotiated (fee, length, production standard, slot; three rounds, then the network walks). A TV episode can be
  taped up to 6 days early: it earns its fee and rating on the broadcast date, and may leak (25%+, more with low morale: -15% rating, a dirt
  sheet story). Love Triangle and Injury Angle storylines (the assault writes the victim off TV for 21 days). Hot / Red Hot storylines lift
  merchandise 20-50% (and those wrestlers' royalty share). "Suggest Storyline Card" on the event page. Regional+ promotions can run a weekly
  Academy TV show (Development screen). Rivals have World (and Television) titles defended on their cards, their workers' popularity moves,
  and big moments reach the Inbox under the new "Around the World" category.
- Not built from phase 76: **the Academy show isn't a real Show** (it runs itself on its night, booked by the coaches - you can't book its
  card, and it isn't in the Series scheduler or on the Events calendar); **there is no special-referee match type** (a Love Triangle's
  "special ref" payoff is the challenger against the rival, the object of affection there in the story only); **a taping's board / fan /
  network confidence is judged the night it is taped**, only the fee and the rating wait for the broadcast; **suggestions don't cover tag
  titles, group-storyline payoffs or tournaments**, and a suggested match's stipulation / length are the defaults; **negotiated terms can't
  be renegotiated mid-deal** (since built: phase 90's renegotiation), and a renewal keeps the slot; **rival titles have no tag titles or
  lineage screen**, and their champions don't affect talent bidding. Verified windowed with a throwaway scene: slot ratings and ad money,
  a counter-offer accepted and a network walking away, a taped episode unpaid and unrated until its date then aired, the 15% spoiler hit,
  both new storylines run through every stage to their payoff (and the write-off blocking bookings), merch surge levels, suggestions added
  to an empty card and valid, Academy TV running (trainees over guests, 1.5-3.5 stars, standings) without touching the events list, six
  months of rival shows (titles held by their own workers, reigns archived, other_wrestlers unchanged in size, 79 popularities moved),
  then a 60-day sim; 0 failures.

- Phase 77 (save v38 unchanged - the task said keep 37; it was already 38) is built: **the Operational Command Dashboard**. Home is now a
  Needs Your Attention list (unbooked / mistimed shows and unavailable wrestlers in the next week, contracts running out, crises,
  discipline, neglected storylines, roster guidelines, facility requests the board would grant), a This Week strip, and Last Show, Fan
  Pulse, Hot Storylines, Finances & Board (12-week cash graph) and Latest News cards. Folder tabs: buttons lifted clear of the panel, and
  filters become their own right-aligned tab (Roster's division filter).
- Not built from phase 77: **no dismiss / snooze** for an action item (it goes when the problem does); **social-media incidents,
  unanswered requests, open promises and media offers** aren't in the Action Center yet; **discipline incidents have no deadline** to
  show; the week strip marks contract expiries only as a Sunday count (they lapse as the week turns) and doesn't show **media
  appearances or tournaments**; the cash graph starts empty on an older save; the **Board "directive"** is the existing objectives plus
  roster guidelines (there is no separate directive system); only Roster's filter moved into a filter tab (the Staff, Training, Feuds
  and Free Agency filters sit inside their panels). Verified windowed with a throwaway scene: every script loads, all 9 staged items
  (one of each kind) route to the right screen, tab and selection, the Today cell tracked 10 day advances, a news link opened its message
  read in the Inbox; 0 failures.

- Phase 75 (save v38 unchanged - the task said keep 37; it was already 38) is built: **board directives, roster quotas, facilities and owner
  requests**. The board sets roster guidelines per tier (roster size, most main eventers, fewest lower-carders and women) - never tighter
  than the roster it handed you - checked every Monday after a new booker's 4-week grace: a breach gets a warning memo, then costs 1-4
  board confidence a week until fixed. A training facility (0-4: no Heavy training and slower recovery at 0; +1 recovery a day at 2+;
  training up to +45%) and a development academy (0-3: 2/5/8/12 places, better prospects), each built for cash plus monthly upkeep.
  Board Requests (a Boardroom button, and a shortcut on Development's Academy Facilities tab): +3 roster places, +1 star allowance, +1
  staff slot, facility upgrades - judged on board confidence, cash and last month's profit, with cooldowns.
- Not built from phase 75: **no negotiation or partial approval** (a request is approved in full or turned down); **facility levels
  can't be sold or downgraded** to save upkeep; **the board never offers facilities or grants on its own** (only on request); **the
  "main eventer" line is a standing threshold** - it doesn't look at who actually main-events your shows or at wages directly; **rivals
  don't have facilities**; the grants have no upkeep of their own (more places / slots cost only the wages of whoever fills them); **the
  one-year / three-year balance runs haven't been repeated** with facility upkeep (National adds about $18k a month, Global $150k).
  Verified headless with a throwaway scene (all 163 scripts load; 10 new games per tier all start inside the guidelines; warning then
  penalty then clearing; every request accepted, refused for confidence and cash, and on both cooldowns; facility effects on training,
  recovery, academy places and prospects; the build and upkeep charged; a save round trip; the Boardroom, popup, Development and Training
  screens) plus a 200-day soak with no memos, no penalties and no errors.

- **Second three-year stress test: storylines and brands** (2026-09-26, after phase 86, save v38 unchanged). The same four presets for 1,080
  days each, with the scripted booker now starting every storyline kind (the least-tried first), booking their beats (the card assistant's
  suggestions, plus teaming for "together" stages and multi-man clashes / War Games payoffs for the group kinds) and trimming overlong
  cards; brands: Global split three ways by draft lottery on day one plus a Draft Night at day 540, National split (balanced) at 180 and
  merged at 720, Regional split by hand at 360 and merged at 900. **No script errors and no data problems** in any tier (a yearly
  save / reload kept the roster, cash, storylines and brands; saves 0.9-2.6 MB). Fixed from it: **a Mentor's Shadow / Co-Exist could never
  be paid off** - its Turn made the pair enemies (bond -80), and `Relationships.get_refusal` then refused the payoff match (Betrayal is
  exempt through `Rivalries.FEUD_KINDS`; now `_in_teamed_story` exempts these two too) - and **a mixed-gender pair could be started** when
  the policy or a worker's intergender boundary rules their matches out (`Storylines.check_intergender_pair`, also in the popup and
  replacements). After the fix, 8 Mentor's Shadows and 7 Co-Exists completed across the tiers (none before). Still open: **The Mole never
  starts on a generated roster** (no starting stable is mostly heels with 3+ members) and **Corporate Mandate rarely** (it needs a
  mostly-heel and a mostly-face group); **no Invasion completed** (0 of 9) - Locker Room defenders are picked by fame with no regard to
  gender, so their clashes are often refused, and The Arrival's Ambush needs every participant free at once; **splitting a roster across
  more brands than weekly shows** leaves the TV brand short (Global's first year: 41 of 63 shows ran short, TV confidence 9) with no
  warning at the split. (Since built: phase 87 - all four: a heel starting stable, a face and a heel group, gender-matched Invasion
  defenders plus majority-quorum brawls, and the amber split warning.) Balance with this booker (it isn't the first run's booker, and it
  never renews TV deals, so TV numbers after a deal ends mean little): Global $6M -> $0.24M in year one (the thin TV brand), then back to
  $5.2M; National $1.5M -> $4.7M with board and fans in the 70s-80s; Regional $350k -> -$295k with fans 5-13 and many short cards;
  Independent $45k -> $54k with fans 7-16.

- **Three-year stress test, all four tiers** (2026-09-26, save v38 unchanged). A scripted sensible player ran GWA (Global), ACW (National),
  Iron City Hardcore (Regional) and UWA (Independent) for 1,080 days each - every show booked and run, rest / renewals at market rate /
  signings / vacant titles filled / crisis settlements / board contract / awards / Hall of Fame, a save-and-reload every year. No script or
  engine errors and no data problems in any tier; saves ~1.5-2.8 MB after two years, loading in under half a second. Balance fixes it led
  to: **a 25% tax on profitable months** (`Finances.PROFIT_TAX_RATE`, new "Tax" expense category); **Global overheads 620k -> 1.2M, National
  150k -> 220k**; **the ratings-war snowball** (a rival's momentum swung +/-3 per weekly battle and settled at the +/-30 cap - a Regional
  promotion lost its TV deal in year one, the big ones beat everyone forever): `Ratings.RATINGS_MOMENTUM_SWING` 1, `RATINGS_LOSS_HIT` 1;
  **smaller promotions' shows are shorter** (`Shows.TIER_RUNTIME_SCALE` - Independent x0.75); **smaller promotions' fans and partners expect
  less** (`Boardroom.TIER_PAR_OFFSET` - Independent -0.6 stars, Regional -0.3). Three years, before -> after: Global $6M -> $50.7M became
  $6M -> $25.4M; National $1.5M -> $10.3M became $1.5M -> $6.3M; Regional collapsed (TV lost, -$39k) and now reaches $1.1M with its TV deal
  and fans in the 70s; Independent limped at ~$5k with fan confidence 3-12 and now reaches $563k with fans 15-36. Still open: **Global and
  National confidence run high (TV 90s)** once established, and a Global promotion still wins nearly every ratings battle; **cash has
  little to be spent on late in a game** (no expansion or investments; phase 75's facilities came after this run) so a well-run big
  promotion's bank balance just grows; **an Independent's ten-man roster** still comes up short on 10-17 cards a year unless the player
  signs more.

- **Fan segments** (save v38 unchanged - a defaulted export). Four audiences with their own mood and share (`FanSegments`): Hardcore
  fans, Casual viewers, Families and Online / smart fans. Each judges every show by its own tastes (quality, atmosphere, star power,
  title changes, spectacle and violent stipulations, clean face wins, cheap finishes, squashes, hot storylines, running time, injuries)
  and by the ticket price; storyline payoffs, drops, cancellations, weeks off air and the online buzz move them too. Their moods feed
  attendance (by show type), merch, PPV buys and TV ratings; each month happy segments grow and unhappy ones shrink, so booking
  shapes who the audience is. Boardroom "Fanbase" tab (the mix, moods, wants, reactions); per-segment lines in the show report; an
  inbox warning for a segment below 30. Since then the Match Builder's **Crowd & Medical** block forecasts each segment's reaction to the
  stipulation, finish, instructions and winner (`FanSegments.forecast_match`). Not built: the Head Booker's card advice doesn't mention
  the segments; **segments don't differ by region** (Market); **gimmicks / characters don't appeal to particular segments**; the overall
  Fans confidence stays separate from the segments (not derived from them); tuned only with two six-month scripted bookers.

- **Balance pass after a year-long playtest** (save v38 unchanged). A scripted year of a National promotion (weekly TV + monthly PPV,
  cards in range, 3.2-star matches) had gone from $1.5M to $5.9M with every stakeholder at 100 and nobody ever worn down. Now: an empty
  badge row leaked per match on the event page (fixed); the inbox has **no cap** (the Inbox screen pages 150 at a time); **no TV nag
  without a TV deal** (Boardroom.has_tv_deal); **running time** is punished hard (Shows.get_timing_penalty - up to -20 fans / -20
  network and part of the episode fee for dead air, more overtime and hits for overrunning) and **explained first** (the Running Time
  bar states the cost, Run Show asks "Go Back and Fix the Card / Run It Anyway", an inbox heads-up 3 days out and on the day, and a
  message afterwards); **matches wear harder** (MatchEngine.WEAR_BASE 16, BODY_WEAR_SCALE 3.5), **healing is slower** (condition 1/day
  base, body zones 1/day, 4 on rest) and **rest lasts until the body heals** (Medical.REST_BODY_TARGET); **stakeholders expect more as
  they get happier** (Boardroom.expected_stars, SHOW_NOD, DIMINISHING_AT_100) and ratings wins are worth less (Ratings.RATINGS_WIN_BOOST);
  **money** - smaller guaranteed crowd (Finances.ATTENDANCE_BASE_FILL 0.10), less merch (MERCH_PER_HEAD 0.22), higher overheads
  (National 150k, Regional 18k, Independent 1.5k). The same year now dips to ~$1.08M by April and ends ~$2.67M; confidence settles
  70-86. Not done: (since done: the three-year stress test above ran all four tiers and retuned Global and National) the test booker
  never spends money (signings, staff, production), so real players will keep less; **wrestler wages** were not touched.

- Phase 74 (**save v38**) is built: **match wear, conditioning and body-part injuries**. Wear scales with a match's length (minutes / 15)
  and a low-stamina worker gasses out in a long one; six body zones (head, neck, torso, arms, legs, back) take the wear the stipulation
  and directive route to them (ladders the legs, weapons the head and back, holds the arms and neck), heal daily (faster resting or on light
  training), and a zone below 40 makes injuries likelier and likelier to be that zone's serious one (Torn ACL, Herniated Disc, Concussion...).
  Run matches show a "Wear: -N%" badge; the Medical screen shows each wrestler's body chart, weakest zone and injury name. An interactive
  anatomical figure (`BodyConditionView`) - head, neck, torso, both arms, both legs and the back, tinted teal to dark red, with hover
  tooltips - sits in the Medical popup and on the profile's Status card.
- Not built from the anatomical chart: **left and right limbs aren't tracked separately** (both arms share "arms", both legs "legs"; an
  injury is drawn on a side picked from the name) - splitting them would change the saved `body_health` shape; **no back view** (the back
  is a strip beside the figure); **clicking a zone does nothing** (hover only).
- Not built from phase 74: **segments, angles and training cause no zone wear**; **a wrestler's own style doesn't route wear** (only the
  stipulation and directive); **an injury's zone doesn't affect in-ring work after the return** (no lingering weakness beyond the zone's
  health); the Head Booker's advice doesn't mention worn zones. (Since built: the Match Builder's Crowd & Medical block warns about a
  compromised zone the match lands on and anyone below 50% condition - `Medical.describe_match_risks`; the profile has a body chart; the
  year-long balance pass retuned wear and healing.)

- Phase 73 (save v37 unchanged - UI only) is built: **booking UI overhaul**. **Settings** is an 820px window with three tabs (General &
  Display, Gameplay & Booking, Keybindings) of compact label / control cards at a fixed height. The **event page** puts the Running Time
  HUD at the head of the left column (no full-width band), so the right column starts level with it, and **Card Warnings** moved into the
  right column; running-order rows are dense (`CardRow`): a slim handle column (≡, the place, ▲ ▼) instead of the Up / Down stack, empty
  slots on one line, and matches / segments with status + length on one line and their actions as a row of links. The **Match Builder**
  is 1100px: row 1 type / stipulation / worked as / finish, row 2 length, title, protect, dark, hide-booked; bold wrestler cards with a slim
  Change link; the description, notes, matchup and Head Booker advice in one divided info box. The **Worker Picker** is 1280x800 with
  Alignment / Gender / Availability / Sort-by drop-downs, rows with gender and brand pills, ability stars and condition, and an inspector
  with meters, the top styles and key ratings, commitments, and history / chemistry against the target.
- Not built from phase 73: (the picker now remembers Alignment / Availability / Sort by for the session - `WorkerPickerModal._remembered`;
  Gender deliberately isn't) **"Booked tonight" needs a show** (greyed out when the picker is opened without one); **the running order's
  rows aren't virtualised** (a very long card still builds every row); the Match Builder's crowd-match plan and lumberjack boxes kept their
  old layout (since built: phase 88 made the Match Builder a full page); the Settings keys can't be reset one at a time. Verified with a
  throwaway scene run in a window (all 159 scripts load; ▲ and drag-drop reorders; the builder and the segment popup's pickers filtered,
  sorted and confirmed into their slots; a match added; every Settings tab and a rebind; the show run) with screenshots of each screen.

- Phase 72 (save v37 unchanged - new optional keys on tournament bouts only) is built: **emergency substitutions, byes and storyline
  pivots**. A tournament entrant who can't wrestle can be **substituted** (`Tournaments.substitute_participant`: their seed, their pending
  bouts, a league's record so far and every unrun booking - a one-night tournament's filled-in final included) or their opponent given a
  **bye** (`award_bye`: a bracket's fit wrestler goes through, a league's takes the forfeit's 2 points; the booking comes off the card) -
  both from the Tournaments screen's Bouts card. A storyline participant who is injured, walked out, suspended, repackaging or gone can be
  **replaced** from an amber card on the storyline page (`Storylines.replace_participant`: the kind's own rules re-checked; the stage and
  beats kept; -5 heat for a replacement within 5 standing, -15 and a confused-fans note for a bigger step down). On the event page an
  unrun match with an unavailable wrestler gets a **Substitute** button beside them (`MatchTypes.substitute_in_match`: same slot, everything
  else kept, re-validated; a tournament bout goes through the tournament).
- Not built from phase 72: (since built: segments get a Substitute button too - `Storylines.substitute_in_segment`: anyone fit for a
  standalone segment, only the storyline's own people for a storyline one, else a "Replace in Storyline..." pointer; post-match angles
  follow their match; and substitutes use `Brands.check_swap`, which doesn't count the wrestler being replaced towards the guest limit -
  including a tournament substitute's other bookings) **a champion can't be swapped out of a title match** (vacate first) and **a
  briefcase holder can't be swapped out of their own cash-in**; **a substitute's brand isn't re-checked on the tournament's other
  bookings** (only the match swapped from the event page runs Brands.check_card); a substituted tournament keeps the original name in
  decided bouts and history (by design) but the Inbox is the only record of who replaced whom (`sub_for` on the bout isn't shown yet);
  **storylines already cancelled because someone left** (any non-group kind is cancelled on the spot) can't be revived with a
  replacement - only running ones. Verified headless with a throwaway scene (all 159 scripts load; a substitution into a bracket whose
  TBD final was already booked and filled; a bye and a league forfeit; two feud replacements at -5 and -15; an in-match swap keeping the stipulation,
  winner and running order, and one through a tournament; the three screens built).

- Phase 71 (save v37 unchanged - UI only) is built: an **FM24-style unified search / title header**. The top bar is `[<] [>] [promotion
  badge] [search / title header] ... [⚙] [☰] [date] [Sim]`: one framed dark box that shows the page's heading (bold) over `CATEGORY •
  detail` (dim) while idle, and becomes the search field when clicked (or Ctrl+F) - 2+ characters or Enter open the rich search; Escape, or
  clicking away with nothing typed, restores the heading. Section pages read "Roster" / "Inbox" over their summary. The header alone
  flexes, its lines ellipsise, and the Sim button never leaves the screen. The promotion badge (logo or monogram) replaces the old
  name / booker / avatar block and opens your profile.
- Not built from phase 71: **no FM-style "recent searches" dropdown** straight under the header (typing opens the full-screen
  RichSearchModal as before); **the booker's avatar and name are no longer on the bar** (they are in the badge's tooltip and one click away
  on the profile); **no per-entity badge** - the badge is always the promotion's, never the wrestler's or title's being viewed; the
  `status / quick action icons` are still just Settings and the menu. Verified headless with a throwaway scene (all 159 scripts load; the
  real main layout driven across Roster, a wrestler, a show, Tournaments and the Inbox; click / 1 char / 2 chars / Escape / click-away /
  Ctrl+F; a very long heading keeps the Sim button on screen) plus one windowed run that saved screenshots of the idle, searching and
  long-heading states.

- Phase 70 (save v37 unchanged - new optional keys on `BoardroomState.crises` entries only) is built: **boardroom depth**. Three more
  stakeholder crises below `CRISIS_LEVEL`: **Fan Backlash / Boycott Threat** (advance ticket demand x0.85 while open; a 3.5-star show or a
  flagship that doesn't flop within 21 days averts it; failing costs fan confidence and reputation and merchandise x0.75 for 60 days),
  **Venue Blacklist Warning** (venue hire +40% while open; no cancellation and a 75%-full house within 28 days; failing bans Large Arena,
  Stadium and big named venues for 60 days and moves upcoming shows and weekly series off them) and **Backstage Revolt / Work-to-Rule**
  (the coaches' training rolls x0.7 while open; renew every staff contract about to run out and get roster morale to 55 within 21 days;
  failing makes one - two below 15 staff confidence - of the unhappiest staff resign via `Staff.release`). Open crises now settle daily
  (`Boardroom.daily_update`), not just on Mondays. The Boardroom's crisis cards show what's in force and how the demand stands, plus
  orange cards for a failed crisis's lingering penalty; the event page's Venue and Market card badges the boycott, the surcharge, the
  penalties and a blacklisted venue, and greys out the banned buildings (the new-show dialog refuses them too).
- Not built from phase 70: (since built: a crisis resignation goes through `Staff.resign` - no severance, no blame from the crew; and
  every open crisis can be **negotiated** from its Boardroom card - `Boardroom.negotiate`: settle it for money (half the relief, the
  board unimpressed) or buy 14 more days once at a small confidence cost) **the work-to-rule slows the roster's weekly training only** - the academy (`Development`), language courses and
  one-on-one coaching bonds are untouched; **the venue surcharge doesn't touch a cancellation's venue fee** (`Finances.record_cancellation`);
  **daily settling also applies to the older TV / sponsor / roster crises** (they can now be averted mid-week); **no way to negotiate** a
  crisis (pay the venues off, a public apology to fans). Verified headless with a throwaway scene (all 159 scripts load; each new crisis
  started, its effect measured, averted and failed with its penalty; 70 simulated days with every stakeholder Low started and failed all
  six kinds; the Boardroom and event screens built with crises and penalties running). No `phNN` test was written.

- Phase 69 (save v37 unchanged - no new fields, advice only) is built: **the Head Booker's eye**. With a Head Booker on staff, the
  title page's Staff Opinion becomes **the Head Booker's View**: their signed advice (`Staff.get_head_booker_title_advice`) and a ranked
  contender list (`Staff.evaluate_title_contenders` - ability, popularity, momentum and storyline ties, weighted by the booker's Wrestling
  Knowledge, People Management, Ring Psychology and Creativity; a storyline over the belt or with its champion counts extra). The **Match
  Builder** gains a live **Head Booker Advice** block (`Staff.evaluate_match_setup`: stamina against the booked length and Iron Man, one
  side carrying the other, style chemistry, hot storylines the card doesn't feed). The event page's **Card Warnings** add their signed
  notes (`Staff.get_card_advice`: long spectacles back to back, how to fix a death spot, a match that out-draws the main event, top stars
  left off, a hot storyline nobody on the card is in). An attribute under 40 is a blind spot. With nobody hired: "No Head Booker hired -
  advice unavailable" and the old heuristics.
- Not built from phase 69: **the engine doesn't score style matchups** - the style-chemistry notes are the booker's read, not a hidden
  modifier (adding one would be a balance change); **the advice never acts for you** (no "apply" button, no auto-booking); **Writers
  don't contribute** and only the best Head Booker is consulted; **tag and multi-man matches** are judged on the first worker of the first
  two sides; the card notes don't know about a flagship's own top-star rule (Market.after_show) beyond repeating the idea; **no Inbox
  memo** from the Head Booker. Verified headless with a throwaway scene (all 159 scripts load; title / event pages and the match builder
  open with the role vacant and filled; advice produced; a poor booker's blind spots). No `phNN` test was written.

- Phase 68 (save v37 unchanged - one new optional match key, `tournament_resolved`) is built: **one-night tournaments** and tournament
  navigation. **Tournaments** is in the sidebar's Creative group; its screen uses the standard `UITheme.tab_bar` (remembered with
  `UIManager.set_tab`) and the top-bar context, with no in-scene title. A later bracket bout can be **booked before its line-up is known**
  ("Winner of Semi Final 1 vs Winner of Semi Final 2") once its feeder bouts (`Tournaments.get_feeder_bouts`) are booked on the same card
  or an earlier show; the booking keeps empty sides, `MatchTypes.validate` defers to `Tournaments.check_match` for it, and the card refuses
  (CardFlow move / drag / dark toggle) or warns about a bout placed before its feeder. As each feeder is decided the winner is written
  straight into the next bout's booking later that night, the whole match is re-validated before it runs, and titles, wear, storylines and
  the rest settle on the resolved wrestlers; a survivor coming back in a later round still carries the double-booking wear, but not the
  crowd penalty. A bout still undecided when its turn comes is called off (book it again); abandoning takes such bookings off the card.
- Not built from phase 68: **no "book the whole bracket" button** - each bout is still added one at a time; **the wrestler who fills a TBD
  side is exempt from brand rules** (they earned their place - but since 2026-09-25 the show report says so when it takes a branded show
  past its guest limit, rather than it happening silently);
  **a held title can only be on the line in a TBD bout if its champion is already in it**, and a vacant one isn't forced to match the
  tournament's own prize; **ticket sales ignore the TBD sides** (only known names draw); **league finals can't be booked ahead** (they
  only exist once the fixtures are done), nor can a knockout bout whose feeder is booked on the same day's other show; the match builder
  shows no matchup scouting until the line-up is known.
  Verified headless with a throwaway scene (all 159 scripts load; a 4-man one-night bracket booked, reordering refused, run through
  `_run_show`, winner crowned; abandon removes a TBD booking; days advance). No `phNN` test was written.

- Phase 67 (save v37 unchanged - no new fields) is built: **stable angles**. Group storylines of 3-8 wrestlers on two sides: the **Faction
  War** grows an Escalation stage (violent stipulations add heat) and a multi-man War payoff (War Games / Elimination Chamber / Elimination
  Rules are worth extra heat); a new **Hostile Takeover / Invasion** (a rogue group against another group or the locker room's top stars:
  beatdowns, a title hijacking, the roster uniting, a showdown - with real fallout either way); a new **Internal Mutiny / Coup** (a stable
  member against its leader; the others pick sides by who they like; the winner runs the stable, a failed challenger is thrown out). Every
  clash swings momentum (and faction chemistry) across both whole sides, the crowd bonus grows with more of a war in the ring, a **Group
  Promo** puts a whole side on the mic, the match builder can fill a side from a storyline's camp, and the war lines go on the show report.
- Not built from phase 67: **the Writers don't pitch the stable angles**; **an outsider invasion** (a rival promotion's wrestlers, or
  debuting free agents) isn't possible - invaders must be one of your groups (the Cross-Promotional Invasion covers rivals); **members who
  join or leave a group mid-storyline aren't added / dropped** (only leaving the promotion counts); **the Title Hijacking doesn't need the
  invaders to win** and **there's no "weekly skirmish" requirement** (beats are counted, not weeks); **Survivor-style elimination is only
  the Elimination Rules stipulation** on any multi-man match; **no War Games-style advantage** for the side that won the build; the Mutiny's
  side-picking ignores morale and disposition (bonds only) and the challenger can't take loyalists with them when thrown out.
  Not verified in the engine: no Godot binary was available, so nothing was run or parse-checked; no `phNN` test was written.

- Phase 66 (save v37 unchanged - UI only) is built: an **FM24-style top bar** - the page heading `[CATEGORY]  Name  •  Subtitle / Tab`
  as a high-contrast strip on the bar itself, beside a wider, bordered search box - and **no in-scene headers anywhere**: `page_header` is
  gone, frames have no title banner (their strip is tabs + badges + actions, hidden when empty), and the detail pages' name-restating hero
  cards are replaced by badge and gauge strips. Contexts are standardised (`UIManager.get_context` / `Breadcrumb` with a category).
- Not built from phase 66: **the wrestler and booker profile strips are still full cards** (portrait, ratings, facts - too much to fit in
  the strip), so those two pages start lower than the rest; **very long headings can still ellipsise** on a narrow or scaled-up window (the
  full line is the strip's tooltip); **the context doesn't refresh live** on pages that don't rebuild (a count in the subtitle updates on
  the next visit); **Tournaments' own tab buttons** aren't `UITheme.tab_bar` tabs, so their tab is written into the subtitle by hand; the
  start screen (outside the game) keeps its own titles. Not verified in the engine: no Godot binary was available, so nothing was run or
  parse-checked; the new layout hasn't been looked at on screen.

- Phase 65 (save v37 unchanged - defaulted `Brand.general_manager` / `gm_directive` / `locker_room_leader`, new `brand_state` keys read with
  defaults) is built: **brand General Managers** (a wrestler, a Manager or other staff member, an alumnus, or the **Anonymous GM**, picked
  on each Brands card); the Anonymous GM emails a unique memo every Monday with a **directive** (feature someone, pair two, bench a star)
  judged a week later against the brand's shows; **Draft Night** - the draft is a live special in named segments where the GMs alternate
  snake picks (Anonymous: unpredictable, wrestler GM: favours friends) or you pick for the brand on the clock, with a crowd reaction per
  pick, fan posts per segment and a dirt-sheet review at the end (the old one-click draft is "Quick Draft"); **brand Locker Room Leaders**
  (one per brand, on the Leadership tab) who cover their brand's young talent, average into the room-wide effects, and post a **monthly
  brand report** (bubbling feuds, morale slumps, a mediation suggestion); **rebindable global shortcuts** (F1 Inbox, F2 Roster, F3 Events,
  F4 Storylines, Space Sim / Go to Show) with a Keybindings section in Settings.
- Not built from phase 65: **Draft Night isn't a Show on the calendar** (no card, rating, attendance or revenue - it happens on the Brands
  screen whenever you run it) and **the GMs don't book anything** (a GM's only jobs are the draft and, for the Anonymous GM, the memos);
  **directives are judged loosely** (a feature is any appearance, a pairing any match with both in it) and **only the Anonymous GM gives
  them**; a **non-anonymous GM has no personality or rivalry with other GMs**, and a wrestler GM still wrestles as normal; **the war-room
  hint for an Anonymous GM is re-rolled on every refresh** (it may not be who they then take); **brand leaders only report** - they can't
  mediate on their own; **shortcuts are single bare keys** (no modifiers), only these five actions can be bound, and Space does nothing
  while a button has focus (the button takes it). Not verified in the engine: no Godot binary was available, so nothing was run or
  parse-checked; no `phNN` test was written.

- Phase 64 (save v37 unchanged - defaulted `Wrestler.languages` / `language_course` / `language_course_weeks`, `StaffMember.languages`)
  is built: a **"Nat" country-code column** on the roster (Overview and Character tabs); **languages** for wrestlers and staff (a new
  `Languages` class - native language from the nationality, a lazily rolled second one for smart or well-travelled workers, most foreign
  workers speak English); a **language barrier** in matches (-0.25 quality when two workers share no language and nobody in the match or a
  new **Translator** staff role bridges them) and in groups (lower starting chemistry, slower gelling), while countrymen and shared
  languages lift starting chemistry and friendship odds; an **overseas crowd bonus** for native English speakers who speak the local
  language; and **language courses** ($3,000, 12 weeks) from the Training screen, which also lists what everyone speaks.
- Not built from phase 64: **"Overseas" is one market with one language** (Japanese - `Market.REGION_LANGUAGES`); there's no Mexico/Europe
  tour split, and a native speaker of the local language gets no hometown pop; **the barrier is all-or-nothing** (no fluency levels, a
  course isn't partial learning, and a Translator's ability doesn't matter - only what they speak); **courses have no side cost** (no
  training slowdown or condition drain) and **can't be cancelled or refunded**; **promos and segments ignore language**; **languages aren't
  shown on the wrestler or staff profile** (only the roster tooltip, the Training screen); **free agents, rival rosters and the Scout's
  territories don't use languages**; **mods can't set languages** in `wrestlers.json` / `staff.json`. The new `class_name Languages` needs
  an editor rescan. Not verified in the engine: no Godot binary was available, so nothing was run or parse-checked; no `phNN` test was written.

- Phase 63 (save v37 unchanged - defaulted `Wrestler.home_region` / `dislikes_travel` / `limited_dates`, `Rival.flagship_history`) is
  built: **pre-game title lineage** - every starter title's current reign is backdated 1-8 months and 1-3 past reigns reach back into
  2024-2025 with defences and star ratings, held by roster veterans, alumni still active then, or generated (now retired) past champions,
  so the Championship Lineage isn't blank on day one; **rival histories** - starting rivals are founded years ago (by tier) and carry a
  year of past flagships (`Rival.flagship_history`, shown on the Rivals screen and extended by every new flagship); **travel reluctance** -
  a lazily rolled home region and `dislikes_travel` trait (likelier for veterans and family people): a homebody asked to work for a
  promotion that tours outside their region wants a 25-50% premium and rejects anything short of it without countering, unless the deal
  has **limited dates** (home-region shows only - enforced by `Brands.check_card`).
- Not built from phase 63: **rivals ignore travel reluctance** (their bids and signings don't pay a premium), and **homebodies don't mind
  a tour after signing** (no morale cost for away shows on a full deal); **the trait isn't shown on the profile** (only through the contract
  popup) and **home regions are rolled, not tied to nationality beyond "Overseas"**; **limited dates is all-or-nothing** (home region only -
  no "N dates a month" deal); **backdated history is flavour only** - no past events, matches, storylines or awards are generated, past reigns
  don't raise the wrestlers' popularity, rivals' past titles don't exist, and a mod's `titles.json` can't supply its own lineage; **past
  flagship cards use today's roster**. The rivals' 180-day fold grace now only covers promotions launched mid-game. Not verified in the
  engine: no Godot binary was available, so nothing was run or parse-checked; no `phNN` test was written.

- Phase 62 (save v37 unchanged - defaulted `BoardroomState.crises`, `Storyline.groups` / `split`, `StaffMember.career_history` /
  `trophies` / `history_ready`) is built: **boardroom crises** - a Low TV network forces a cheaper deal and threatens to cancel the show
  unless a 3.5★ episode airs within two weeks; Low sponsors break a contract on the spot (no exit fee) and another walks unless a 3★ show
  runs with no cancellations within three weeks; a Low roster sees its unhappiest wrestler walk out, and two more unless the average mood
  gets back to Content within four weeks - shown as red crisis cards on the Boardroom screen. **Three new storyline kinds**: a **Tag /
  Faction War** between two groups (2-6 wrestlers), a **Triangle Feud** for three (optionally over a title, settled in a Triple Threat) and
  a **Redemption / Return arc** for someone back from a long injury or in a slump; `record_match_sides` handles multi-man sides. **Staff
  histories and trophies** (past promotions, achievements; a Classic storyline credits the Head Booker and Writers), and the **Head Booker
  in the staff meeting** (card-layout advice for the next show and booking suggestions).
- Not built from phase 62: **no crisis for Low fans, venues, staff or the board** (the board already has the booker's contract), **the
  network's "harsher quotas"** (only the fee dock and the cancellation threat), **a crisis can't be negotiated or bought off**, **a
  cancelled TV deal isn't replaced by an offer at once** (the usual offers come later); **the Writers don't pitch the new kinds**, **a Faction
  War's groups are fixed when it starts** (a member who joins the stable later isn't in it; one who leaves is dropped), **a Triangle's
  payoff needs a Triple Threat** (a Fatal Four-Way with an outsider counts, a tag match doesn't), and **Redemption can't tell how long an
  injury was** (it judges from when the latest one began, with a serious injury on record); **staff reputation is shown, not used** (no
  effect on salary, hiring or poaching). Not verified in the engine: no Godot binary was available, so nothing was run or parse-checked; no
  `phNN` test was written.
- Phase 61 (save v37 unchanged - defaulted `Wrestler` fields and optional match / promise keys) is built: **retirement tours** (a veteran's
  last 45 days before retiring - a badge, one try at talking them into **one more run** of 6-12 months, and a **Retirement Match** stake in
  the match builder: a big crowd lift, and they retire that night), **loans** (send one of yours to a rival for 4-12 weeks for a fee - they
  come back more popular and experienced - or borrow a rival's wrestler; from the profile, the Rivals screen and `LoanPopup`), **brand
  trades** (swap two wrestlers between brands), and three more **promises**: a new championship within 26 weeks, a PPV / flagship main
  event within 12, and a clean win over a named rival within 16.
- Not built from phase 61: **a rival never asks to borrow your talent, or lends unprompted** (loans are always your idea), **a loan can't be
  cut short or extended**, **a wrestler away on loan misses your promises' deadlines** (the clock keeps running while they're gone) and
  **their contract is paused** rather than counted, **loaned-in wrestlers can't be signed permanently mid-loan** (Negotiate is disabled -
  approach them after they go back), **trades are only between brands** (no wrestler-for-wrestler trades with rivals), **the retirement
  match only lifts the crowd** (no farewell ceremony segment, no tour of house shows), **one more run can only be asked once**, and
  **"beat_rival" names its rival when the promise is made** (if that rival leaves, it can't be kept). `storylines.gd` needed no change.
  Not verified in the engine: no Godot binary was available, so nothing was run or parse-checked; no `phNN` test was written.
- Phase 60 (save v37 unchanged - defaulted `Show.venue_name` / `Show.ticket_tier` / `Promotion.custom_venues`) is built: **drag-and-drop
  running order** (drag a place's "≡" handle onto another place on the event page - `CardFlow.move_to`; Up / Down still work), **named
  venues** (17 invented ones across the regions, with their own seats, hire cost, prestige that sells tickets and a crowd that loves certain
  styles - picked on the event page's Venue and Market card or when scheduling a one-off show), **venues.json** in a mod (real venues if
  a modder wants them; stored on the promotion), **ticket tiers** per show (Budget / Standard / Premium / VIP - dear tickets pay off where
  the fans love you and empty the seats where they don't; a forecast gate on the card), and an **FM-style search overlay** (`RichSearchModal`:
  type-ahead, category chips, result cards with portraits, belts and brands) opened from the top bar's search box.
- Not built from phase 60: **weekly series can't be given a named venue** (one-off shows only; each episode can still be changed on its
  own page), **a named venue's seats don't scale with your size** (by design - but there is no warning beyond the forecast and the hire cost
  when a small promotion books a stadium), **prestige doesn't feed region reputation or the board**, **ticket pricing isn't remembered per
  series or as a default**, and **the TV / PPV side ignores ticket tiers** (only the gate and the crowd). **Drag and drop has no drop-position
  marker** (it drops onto the place you release over), **can't move a match between the pre-show and the main card** (the Dark match box
  does that), and a button inside a card won't take a drop. **The rich search** doesn't search the rivals' wrestlers or venues, has no
  recent searches, and a trainee / prospect / free agent result opens their screen, not their card. Not verified in the engine: no Godot
  binary was available, so nothing was run or parse-checked; no `phNN` test was written.

- Phase 58 (save v37 unchanged - defaulted `Wrestler` fields only; the task asked for v36, but phase 55 had already moved it to 37) is
  built: **ring rust** (45+ days out of the ring: up to half a star off their next match, worn off over 2-3 matches; shown on the Medical
  screen), **surgery or rehab** for an injury of 4+ weeks (conservative rehab: full recovery, free, no rushing; elective surgery: half the
  time for a fee and a little resilience for good), a **re-injury risk** for anyone rushed back by intensive rehab, scaled by their recent
  injuries (`injury_dates`), **training drills** (Selling, Aerial, Mic Work... - a drop-down on the Training screen, weighting each coach's
  rolls towards the drill's attributes), and **academy depth**: a monthly **Academy Showcase** ("Run Trainee Card" on the Development
  screen), and trainees' **academy deals, loyalty and rival poaching** once they are Ready.
- Not built from phase 58: **trainees can't be given a drill from the UI** (the academy popup - `AcademyPopup` - wasn't changed; their drill
  stays "None", though the academy honours one if set), **the showcase isn't a show on the calendar** (no card to book, no crowd, no
  running order - it's run on the spot, trainees paired at random), **showcase matches don't count as career matches** and can't injure or
  tire anyone, **rust counts a promo or segment as work** (`last_match_day`), **a rusty wrestler's penalty isn't shown in the match builder
  before the match** (the Medical screen and the result say so), **the rehab / surgery choice is only in the Medical popup** (no Inbox
  prompt when a serious injury happens), and **a trainee poached by a rival can't be approached back** until they show up in the Talent War
  like any rival wrestler. `lifecycle.gd` wasn't changed. Not verified in the engine: no Godot binary was available, so nothing was run or
  parse-checked; no `phNN` test was written.

- Phase 59 (save v37 unchanged - no schema change; settings.cfg gains `display_mode`) is built: a **denser sidebar** (`UITheme.NAV_*`
  spacing) that fits all 24 items without scrolling on a 1440-high canvas; an **Inbox with two independently scrolling panes** (the message
  list scrolls on its own with a visible scrollbar, the reading pane stays put); a **"Fullscreen 2560x1440 (2K)" display mode** beside
  Windowed / Fullscreen (`Settings.display_mode`: the canvas held at 2560x1440 and scaled, letterboxed on a non-16:9 screen); a Settings
  **gear** on the top bar next to the hamburger menu; and **About...** in the hamburger menu (`AboutPopup`: developed by RainFire, the
  inspirations and shoutouts) with **Send a Message** (`FeedbackPopup`, posted to the developer's Discord through a webhook).
- Not built from phase 59: (the 2K display mode has since been removed) **the sidebar still scrolls at a larger interface size** (115% and 130% need more than 1440px); **the start screen has no gear** (only
  in-game); **the About box has no links** (store page, Discord invite) and **the feedback form has no reply channel** beyond an optional name;
  **the feedback webhook is in the game files** (since fixed: feedback goes through the `FeedbackRelay` Cloudflare Worker - see ROADMAP.md's
  Known inconsistencies for older exports); and the gear glyph relies on the system font having "⚙" (Godot
  falls back to a system font that does on Windows). Not verified in the engine: no Godot binary was available, so nothing was run or
  parse-checked, and the "fits without scrolling" figure is worked out from the spacing, not measured.

- Phase 57 (save v37 unchanged - optional match keys only; the task asked for v36, but phase 55 had already moved it to 37) is built: the **worker picker** loses its "×" (Back / Escape close it) and gains **Men / Women** filter chips; the Match Builder's inline **"Find a wrestler" roster browser is removed** (slots are filled only through the picker); crowd and timed-entry matches get a **Match Plan** - booked **entry numbers** (the rest drawn when the match runs), **elimination goals** (the wrestler is protected until they get there and favoured as the eliminator) and an **Iron Man** (comes out early and, if they don't win, is the last one out) - stored as `"entry_spots"`, `"target_eliminations"` and `"iron_man"` and checked by `MatchTypes.validate`; each elimination also carries `"by"`; and the **Iron Man** (longest in the match, staggered-entry formats only) and **Most Eliminations** (2+) are now milestones that earn momentum and popularity, shown as badges on the event card and in the elimination fold-out.
- Not built from phase 57: **an elimination goal is a strong weighting, not a guarantee** (a wrestler who isn't in the ring in time, or runs out of opponents, can miss it - the result says so); **a Battle Royal has no Iron Man award** (everyone starts at the bell, so booking one there only makes them the last one out); **entry numbers can't be booked for a Battle Royal** (nobody enters in turn) and **War Games' booked numbers override its team alternation**; **the plan is edited one entrant at a time** (no drag-to-order list of all 30 numbers, no "surprise entrant" flag); **eliminations and milestones still aren't career stats or accolades**; the match builder's hints don't warn about a goal total that's too high until **Add** (validation catches it). Not verified in the engine: no Godot binary was available, so nothing was run or parse-checked; no `phNN` test was written.

- Phase 56 (save v37 unchanged - defaulted `Rival.recent_shows` / `Storyline.rival_name` and optional Dictionary keys) is built: **a living world**. Rivals run a simulated **weekly card** (with their TV rating) and a monthly **flagship** (with pay-per-view buys) - 3-5 matches from their own roster with results, ratings and a headline (`Rivals.run_show`, kept on `Rival.recent_shows`: 4 weekly, 2 flagships) - inspectable on the Rivals screen's Promotions tab (click a rival: **Inside <rival>**). **Social incidents chain** while open: the wrestler called out (or someone with strong feelings about the poster) replies, the fans take sides a day later (a little popularity to the side more of them back), and an exchange left unanswered for four days spills over backstage (a Discipline brawl) or into the dirt sheets; the Internet screen nests the replies as a **thread** under the original post. A new storyline kind, **Cross-Promotional Invasion / Rivalry** (`Storylines.CROSS_PROMO`): a Press Conference segment, Raid segments and a Showcase payoff match, with extra heat for a bigger rival, a bigger draw, a TV-rating lift for shows its lead is on, and a result that moves the rival's momentum; the Writers can pitch it and the New Storyline form picks the rival.
- Not built from phase 56: **rival cards are flavour** (no records, titles, popularity or injuries come from them, rivals still have no titles, and a rival's card doesn't show your wrestlers even during an invasion), **the weekly card is invented after the rating** (the rating comes from the promotion's quality, not from the card), **only open incidents chain** (answering one ends it; incidents from before phase 56 never chain) and **one beat a day** - replies never get replies of their own, and there's no reply from management; **a Raid is a segment on your own show** (nothing happens on the rival's show, and their wrestlers never appear on yours - a Showcase is any match your lead is in, not a match against the rival's talent); **the storyline detail page shows no rival badge** (only the name says who the war is with) and **the Storylines screen's pitch text doesn't say which rival** beyond the name; **Press Conference and Raid have no custom running time** (the default segment length) and a Press Conference doesn't cool the crowd like a promo (`Pacing.COOL_SEGMENTS` was left alone). Not verified in the engine: no Godot binary was available, so nothing was run or parse-checked; no `phNN` test was written.

- Debt sweep after phase 55 (save v37 unchanged, no schema change) is built: a **Hair vs. Hair loser is shaved on the night** (`event_detail_screen._settle_hair` calls `MatchTypes.apply_hair_stakes` as each match - main card or pre-show - is settled, and notes it on the result; `GameState._update_hair`'s sweep stays as a safety net and finds it already settled); **losing a Mask vs. Hair match without a mask now sets the hair state** (`Personas.shave_head` sets `hair_style = "Bald / Shaved"` and the 90-day regrowth unless they are naturally bald or already shaved); **guests from another brand can be picked into a match slot or a crowd match's field again** (`MatchBuilderPopup._can_work` / `_guests_last` - own brand first, then guests - with `Brands.check_card` still enforcing the limit when the match is added) and the `WorkerPickerModal` badges them ("Guest: Raw", in the brand's colour) and says whether the card has room (`guest_show`, also set by the segment popup); **a release pays and clears a wrestler's contract clauses** (`FreeAgency.remove_from_roster` calls `Contracts.settle_clauses_for` + `clear_clauses`); the unused **`ui/sim_processing_overlay.gd` is deleted**; the out-of-date loop-closure comments are corrected; and the hard-coded pink / table-stripe / own-row colours are `UITheme.PINK`, `BG_ROW_STRIPE` and `BG_ROW_OWN` everywhere in `ui/` (the Women's match badge and the Rivals table included). The phase 51 Head Booker follow-ups were checked and were already done by phase 53. Not built: **lumberjacks and interferers are still own-brand only** (they aren't counted by `Brands.check_card`), **the roster browser's rows don't badge guests** (they keep `_describe`'s `[Brand]` suffix - moot since phase 57 removed the browser), and **a guest who would take the card over its limit is still listed in the picker** (its advisory warns in orange; adding the match is refused). Not verified in the engine: no Godot binary was available, so nothing was run or parse-checked.
- Phase 55 (**save v37** - `SaveGame.tournaments` / `selected_tournament`) is built: **tournaments and round-robin leagues**. A `Tournament` resource (`data/tournament.gd`) is a Single Elimination bracket (4, 8 or 16, seeded 1 v 8, 4 v 5 ...) or a Round Robin league of one or two blocks of 4-10 (2 points a win, 1 a draw; two blocks' winners meet in a final, a single block's level leaders in a tiebreak final), with an optional prize - a title-shot briefcase, a vacant title (awarded to the winner) or a shot at a held one. `simulation/tournaments.gd` (`Tournaments`) creates them, lists the bouts a show can host (`get_allowed_tournament_matches_for_show`), and records results (`record_match_result`): the bracket moves on, the table updates, finals are set up and the winner is crowned (popularity, morale, prize, Inbox). A booked bout is an ordinary Singles match carrying `"tournament_id"` / `"tournament_match_index"`; `MatchTypes.validate` keeps it to the bout's two wrestlers and refuses a draw in a knockout bout. The **Match Builder** gains a Tournament Bout picker that sets the match up (Singles, the two wrestlers, the match type locked, no draw in a knockout); the **event page** records bouts in `_run_show` as each match is settled ("Tournament: X goes through to the Final" in gold on the result) and badges tournament matches ("King of the Ring - Semi Final", "G1 Climax - Block A"); a new **Tournaments screen** (`ui/screens/tournaments_screen.gd` + `.tscn`) has Active Tournaments (bracket tree, sortable P/W/L/D/PTS tables, fixtures, bouts to book, walkovers, abandoning), New Tournament and Tournament History tabs.
- Not built from phase 55 (several since built: phase 68 put Tournaments in the sidebar on the standard tab bar and added TBD bouts for
  one-night brackets; phase 72 added substitutions and byes): **the Tournaments screen isn't reachable yet** - the sidebar / navigation (`main_layout.gd`, `UIManager`) was out of scope, so it needs a menu entry pointing at `res://ui/screens/tournaments_screen.tscn`; **its tabs are its own button row**, not the `UITheme.locked_page` tab bar the other tabbed screens use (UITheme's tab API was out of scope to read - only `rebuild_frame` with no tabs was copied from the event page), so it may look slightly different from them; **bouts are always Singles under Standard rules by default** (no tag-team tournaments, no per-tournament stipulation - the builder lets you change the stipulation, finish and directive but not the match type or wrestlers); **a later bracket round can't be booked before the round before it has been run** (no "TBD" slots - so a one-night King of the Ring with semis and final on the same card isn't possible; each round needs a later show, or the next day's show); **seeding is by popularity only** (no manual seeding, no random draw); **a draw in a knockout bout just has to be rebooked** (no tiebreak rule); **the league tiebreak is points, wins, head-to-head, fewer losses, name** (no mini-league for a three-way tie; a two-block league breaks a tied block the same way instead of a playoff); **winning a tournament is not a career stat or accolade** (`Wrestler.accolades` and the awards were out of scope) and **the AI / rival promotions don't run tournaments**; **no inbox reminders** for unbooked bouts, and a tournament never stalls out on its own (use a walkover or Abandon); **the Writers' pitches and storylines ignore tournaments** (a final doesn't feed a feud unless a storyline already links the pair). Not verified in the engine: no Godot binary was available, so nothing was run or parse-checked; no `phNN` test was written.
- Phase 54 (save v36, no schema change - new optional keys on a match Dictionary) is built: a real **elimination chronology** for Battle Royals, Royal Rumbles, Gauntlets, Elimination Chambers and Elimination Rules matches (`MatchEngine._plan_crowd_match`: `"eliminations"` - who, by whom, in what order, at what minute - kept on the match and in `book()`'s result), **timed entrances** for the Rumble, the Chamber and War Games (`get_entry_interval`: a 60-minute, 30-man Rumble gets 90 seconds, a 25-minute War Games two and a half minutes) shown as a fold-out on the event card and in a new "Entrances and eliminations" part of the Show Report; **named lumberjacks** for a Lumberjack match (`"lumberjacks"`, validated by `MatchTypes.validate` and `check_lumberjacks_for_show`, picked in the Match Builder with "Add Lumberjacks..." / "Fill Ringside") who add heat and ringside wear when they brawl or hold a grudge and pull the quality towards 3 stars; and a **Mixed Tag Team** format with matched-legal rules (men only face men, women only women, forced switches) that also apply to every intergender tag match under the Rarely policy, and a mixed-team cohesion factor on quality.
- Not built from phase 54: **the elimination order is flavour** (it never changes the ratings, popularity or records - eliminations aren't a career stat, and "most eliminations" earns nothing - since phase 57 it does, as does the Iron Man), **entry numbers are a random draw when the match runs** (the booker can't choose who enters #30, or give a wrestler a surprise entry - since phase 57 they can be booked), **an Elimination Rules team match is a clean sweep** (the winning side never loses a member, so there's no sole survivor), **War Games eliminates nobody** (only its entrances are timed), **lumberjacks can still be booked into another match after being named** (only the other way round is refused - `check_lumberjacks_for_show` - and they aren't counted as having worked tonight for double-booking), **a lumberjack's grudge is only a Relationships bond** (a storyline between a lumberjack and a wrestler isn't read, because `Storylines.find_related_sides`' exact rule wasn't in scope to check), **lumberjacks named on a match booked before phase 54 don't exist** (it runs with unnamed extras), **there are no mixed tag titles** (the format has `titles: false`), **the matched-legal rule under Rarely now refuses tag matches it allowed before** (e.g. two men against two women), and **the Mixed Tag Team's running time is borrowed from Tag Team** via `MatchTypes.get_length_format` in `make()` and the builder - `Shows`, `Pacing`, `ShowReport` and any other code keyed by format name were out of scope and weren't checked for how they treat the new name. The event card's existing Women's match badge still uses a hard-coded `Color("#ff7eb6")` (untouched; since `UITheme.PINK` - post-phase-55 debt sweep). Not verified in the engine: no Godot binary was available, so nothing was run; no `phNN` test was written.
- Phase 53 (save v36, no schema change) is built: the Head Booker is fully wired (a `StaffProfile.ROLE_KEYS` entry - Creativity 0.35, Wrestling Knowledge 0.3, Ring Psychology 0.2, People Management 0.15 - retires the phase 51 ability workaround; `Resistance.get_upset_multiplier` softens the patience an unbuilt upset demands by up to 30%; `Storylines.get_pitches` adds its weekly pitch, even with no Writer), advanced contract clauses (a wage floor, a win bonus and injury protection - priced in `Contracts.get_clause_discount`, paid each Monday by `Contracts.settle_clauses`, behind an "Other clauses" check box in `ContractPopup`), and active poaching (`Bidding.lodge_offer` / `poach`: approach a rival's wrestler whose deal there is within 16 weeks or who is unhappy, from the Talent War tab's "Approach Worker", paying a buyout on top of the signing fee).
- Not built from phase 53: **rivals don't fight back** when you approach their talent (no counter-bid, no retention raise; a refused approach has no consequence beyond the usual talks cooldown), **a buyout is paid in full on signing** (no "sign now, join when their deal ends" pre-contract), **injury cover is judged by whether they are hurt on settlement day**, not on each show's date, **a win bonus can be gamed by booking them to lose** (the price only reflects their career win rate; nothing tracks resentment of it), **clauses don't show on the wrestler profile** (only in the contract popup's "Current deal" line - the profile was out of scope), **the rivals' own wrestlers' `contract_weeks_remaining` is trusted as-is** (if a rival roster was generated without deal lengths, those wrestlers count as within the window), and **poaching goes through `FreeAgency.sign`** by putting the wrestler in the free-agent pool for a moment, so anything that function does to free agents (inbox, scouting) happens too. Not verified in the engine: no Godot binary was available, so nothing was run; no `phNN` test was written.

- **FM24-style overhaul: what is done and what is planned.** Phase 1 (browser-style history, the top-bar
  back/forward buttons, and tabs on Staff, Roster and Finances) and Phase 2 (multiple TV deals with weekly
  slots per tier, perpetual weekly show series that keep four episodes on the calendar, the Web Show, and
  running-time targets with dead-air / overtime consequences; save v13) and Phase 3 (saturation computed
  from the calendar, flagship events, venues and regions with region reputation, travel costs and a Market
  tab; save v14) and Phase 4 (standalone segments, manual face/heel turns with repackaging, brand splits with a draft, guests
  and open PPVs; save v15) and Phase 5 (living rival promotions, weekly TV ratings and battles, and bidding wars / poaching; save v16)
  are built. (Every other full-page screen has since moved to locked frames - tabbed or one internal scroll -
  in phases 16-18 and 32.)
  **Reading the phase notes below:** each "Not built from phase N" list describes the state when that phase
  was finished. Later phases have built some of those items (e.g. phase 7's scouting assignments -> phases 27
  and 42; phase 11's "no heat-generating screwjob" is still open, but phase 12's "no unmasking" -> phase 21;
  phase 21's "no separate hair state" -> phase 40; phase 22's "personality does nothing outside mentorship"
  -> personality now also shapes the Locker Room Leader (phase 25), negotiation cooldowns (phase 40) and feud
  demands (phase 50)). The current gaps are in ROADMAP.md.
  Not built from Phase 4: **a player-run draft** (you watch the picks, you don't make them, and nobody can be protected
  except brand-title champions), **trades or loans between brands** as offers, a **brand rivalry** or a brand-vs-brand
  show (the brand has no identity beyond its roster: no brand-level fan base, TV deal or ratings, though a TV deal's series
  can carry a brand), **renaming a brand** (merge and split again), a **wildcard/free-agent** brand or "unattached" wrestlers,
  **titles unifying** across brands, and **turning a group**: turning one member of a tag team or stable only costs chemistry
  (there is no "the whole stable turns" button). Moving one member of a group between brands on your own does split it.
  Turns: no **turn segment** to build it up (the Betrayal storyline is still the proper way), no **fan reaction that depends on
  how the turn was set up**, no **repackage with a new name or mask**, and **face-heel-face flip-flopping** is only limited by a
  fixed 90-day cooldown. Standalone segments have no **special kinds** (skits, in-ring introductions, run-ins).
  Not built from Phase 3: **ticket-price tiers** (price only follows tier, show type and flagship), named real
  venues (a venue is just a size), regions with their own tastes or rival promotions, a per-region roster
  "favourite" effect, and a saturation effect on merchandise, TV ratings or PPV buys (it only changes crowds).
  Not built from Phase 5: **poaching FROM a rival** (you can't bid for a wrestler under contract elsewhere or approach one whose deal is
  ending), **rival wrestlers who improve, get hurt or win titles** (they age and retire, nothing more), **rival shows you can see**
  (a rival is a name, a night and a rating: no match results, no PPVs, no cards), **rival TV deals and network relationships**,
  **rival storylines or feuds with you** beyond the ratings battles, **ratings that depend on the card's stars** (a TV rating uses the
  show's average stars and how full the building was, not who was on it), **viewership per region**, and **rivals raiding a stable or
  tag team together**. A wrestler's move to a rival is one-way until their deal there ends.
  Phase 6 (creative resistance, creative control clauses and walkouts; save v17) is built. Not built from it: **who objects is only the
  losing side of a singles/tag/multi-way match** (nobody objects to being left off a card, to a bad gimmick match, to a match type, to a
  storyline, or to a promo they must lose), **objections from wrestlers with less than a Star's influence**, **objections raised in advance
  as requests** (they never ask for the clause or a push in the inbox), **a walkout hurting a storyline or title** (the title just waits), **groups
  walking out together**, and **negotiating what the clause covers** (it is all or nothing, for the length of the contract).
  Phase 7 (the Internet section, wrestler social-media incidents and academy scouting notes; save v18) is built - **all seven agreed phases are done.**
  Not built from it: **posts about anything but shows, titles, contracts, injuries and unhappy wrestlers** (no storyline or angle reactions), **fans reacting to a specific match**,
  **incident chains** (an ignored post never escalates into a feud on its own), **wrestlers replying to each other online**, **verified accounts, followers or a social
  following that affects merchandise/draw**, **choosing which outlet to feed a story to**, **scouting assignments (regions/styles)**, and **scouting notes for free agents
  or your own roster** (only academy prospects and trainees). Ideas beyond the plan: a wellness policy, talent loans/trades, ticket price tiers.
  **Second round of phases (8-15), agreed 2026-09-21**: 8 contract types / tenure / company opinion / merch cuts, 9 email-style inbox and multi-line finance chart, 10 match directives and finishes,
  11 post-match angles, pacing, audibles and show reports, 12 alter-egos, 13 selfless veterans / pitches / mentors / staff meeting / production values, 14 women's division (intergender depends on promotion size), 15 media, legends and the Hall of Fame (chosen by the player).
  **Third round of phases (16-22), agreed 2026-09-21** (each started by "start phase N"): 16 top bar search block with page context + day-one welcome memo and media, 17 locked tabbed screens batch A (wrestler profile, titles, storylines), 18 batch B (development, boardroom, locker room, medical, training) and the sweep of every other full-page screen, 19 match builder overhaul (modal overlay, horizontal sides, click-to-win, fall taker, champion stars, editing booked matches; save v27), 20 running order and card flow (a merged order via an "order" key, pre-show / dark matches, cool-down and death spots, double-booking warnings, templates, show notes; save v28), 21 promo intents, interviewers and masked storylines (save v29), 22 mentorship compatibility (a wrestler personality trait; save v30).
  **Sixth round of phases (36-40), and after:** (no notes survive for phases 36, 37, 41, 43 and 52.)
  Phase 51 (save v36, no schema change) is built: Dedicated Head Booker staff role (boosting creative pitches, reducing upset penalties), 1-on-1 coach assignments (`StaffMember.assigned_wrestlers` accelerating targeted worker stat progression), and internal hiring allowing veteran wrestlers to transition directly into backstage coaching roles.
  Not built from phase 51 (the Head Booker getters, the `ROLE_KEYS` entry and the ability workaround were all resolved in phase 53): **the Head Booker's effects are getters nobody calls yet** - `Staff.get_upset_penalty_multiplier()` (1.0 down to 0.7) needs `Resistance` to multiply its unbuilt-upset penalty by it, and `Staff.get_extra_weekly_pitches()` (+1) needs `Storylines.get_pitches` to add it to its Writer-driven count; both files were out of scope. **"Card layout templates" and staff-meeting booking advice aren't built** (no hook in `CardFlow` / `StaffMeeting`). **`StaffProfile.ROLE_KEYS` has no Head Booker entry** (out of scope), so its key attributes live in `Staff.ROLE_INFO["Head Booker"]["keys"]` and role-keyed lookups go through `Staff.get_role_keys` / `is_judged_on` / `compute_ability` / `get_summary`; `Aging.staff_birthday` still recomputes ability through `StaffProfile` (which would give a flat 50), so `Staff.weekly_update` puts a Head Booker's ability right again every Monday - adding the entry to `ROLE_KEYS` would retire that workaround. **Internal hiring lives on the Staff screen** ("Offer a wrestler a backstage job" in Available to Hire and the Job Market), not on the wrestler's profile (out of scope). **A Development Coach's one-on-one boost rides the Head Trainer's ring-skill roll**, so it does little without a Head Trainer. Verified with a headless script (39 checks, 0 failures, plus both Staff screens built); no `phNN` test was written.
  Phase 50 (save v36, no schema change) is built: Wrestlers with their own agendas (feud and push demands delivered via inbox requests), storyline schedule view (`storylines_screen.gd` Schedule & Card Flow tab mapping upcoming shows to active feuds), and mid-feud specialty stipulation escalation bonuses.
  Not built from phase 50: **a demand is answered on the Storylines screen's Schedule & Card Flow tab, not from the Inbox** (the Inbox's request card, `ui/request_popup.gd`, was out of scope and would have offered only "Decline" for an unknown kind - so a demand rides on `message["demand"]`, not `"request"`, and its message links to the Storylines screen; adding a `"demand_feud", "demand_push"` branch there calling `Requests.grant_demand` / `refuse_demand` would let it be answered from the Inbox too), **"rising popularity" isn't tracked**, so a push demand only needs momentum 12+, **the -0.25 stars for a grudge feud settled under Standard rules is applied to how the storyline judges its payoff (its heat and grade), not to the match's own crowd rating** (that is worked out in `MatchEngine`, out of scope - `Storylines.get_match_bonus_sides` doesn't know the stipulation), and **the schedule is a read-out** (no drag-to-book; each show links to its card). Verified with a headless script (35 checks, 0 failures); no `phNN` test was written.
  Phase 49 (save v36, no schema change) is built: Stipulation prerequisites and PPV gating (preventing spectacles like Hell in a Cell and War Games on TV without adequate heat), Iron Man fall-by-fall scoreline generation (`MatchEngine.book` tracking multi-fall summaries), and aggression-driven spontaneous disqualifications.
  Not built from phase 49: **the prerequisites are only enforced in the Match Builder** (a match booked before phase 49, restored from a draft, or added any other way still runs; `MatchTypes.validate` doesn't take a show), **Main Event shows don't qualify for the Elimination Chamber or War Games** (PPV or flagship / PPV only, as specified), **an Iron Man score is flavour only** (the falls don't feed quality, crowd or the records), **an unscripted DQ needs the pair to be real enemies, which the builder only allows when a storyline links them** (so in practice it's a feud flashpoint), **it only happens in two-sided matches booked to end in a clean pinfall** and never alongside an audible, and **there's no Inbox report or discipline incident for it** (just the note on the result). Verified with a headless script (36 checks, 0 failures); no `phNN` test was written.
  Phase 48 (save v36, no schema change) is built: Title-shot briefcase mechanics ("Briefcase Ladder" stipulation, 365-day cash-in window tracked on `Wrestler.briefcase_deadline_day`, Match Builder briefcase target configuration, and one-click cash-in injection into unrun or completed title matches on `event_detail_screen.gd`). Not built from it: **a cash-in is always a follow-up singles match** (the unrun title match is never turned into a Triple Threat), **a cash-in after a completed title match is only offered on the show's own day** and is decided on the spot outside the show's already-settled rating, money and pacing (it only adds a report line), **only singles titles can be cashed in on** (a briefcase can't target a tag title), **no expiry warning** (an unused briefcase just lapses after a year), **the AI / rival promotions never cash in**, and **the Writers' pitches don't suggest a Briefcase Ladder**. Verified with a headless script (43 checks, 0 failures); no `phNN` test was written.
  Phase 47 (save v36, no schema change) is built: Surfaced worker hair styles, natural baldness flags, and active wager shaved-head timers directly on `WrestlerHoverCard` within the Match Builder roster browser.
  Phase 46 (save v36, no schema change) is built: Added "Hair" column to the Roster screen Character tab (`roster_screen.gd`) and integrated "Shaved - Nd" countdown status badges for workers temporarily bald from match wagers.
  Phase 45 (save v36, no schema change) is built: Added physical hair style readouts, natural baldness labels, and regrowth duration countdowns to the Wrestler Profile screen overview tab (`wrestler_detail_screen.gd`).
  Phase 44 (save v36, no schema change) is built: Upgraded match result summaries on Event Detail cards (`event_detail_screen.gd`) from a single gold string to individual, colour-coded `UITheme` rating chips (Overall, Quality, Crowd) with inline injury and audible badges.
  Phase 42 (save v36, no SaveGame version change) is built: **Scouting Fog of War**. A "Scouting Fog of War" checkbox on the New Game wizard's Promotion step (default from Settings, remembered for the next game; stored per save on `PlayerProfile.fog_of_war`) hides unsigned talent's ratings until your scouts know them: Free Agency shows "???", then a star band that narrows (e.g. "2.0★ – 3.5★"), then the exact figure; styles and character attributes on the free agent card go "???" -> a range -> the number. Knowledge comes from a territory Scout covering their part of the world (starts at 25), a tryout (+40 when booked from Free Agency) and a new **Assign Scout** button on the free agent card (15-25 a week until fully known; one job per Scout). Sorting follows what you can see. With the fog off, Free Agency now shows exact ratings instead of the old "give or take" estimates. Not built from it: **knowledge lives on `PlayerProfile`, not `GameState`** (that file was out of scope), **a Scout's weekly progress is counted when next looked at** rather than by the weekly sim (same result), **no in-game switch** (New Game only - `SettingsPopup` was out of scope), **a tryout booked outside the Free Agency screen gives no knowledge**, **academy prospects and rival rosters aren't fogged**, and **the phase's test-fix scope (stale `ph10` / `ph21`) wasn't done** - see Known inconsistencies. No phase test was written; it was verified with a headless script (all checks passing).
  Post-phase-40 polish, unnumbered (save v36, no schema change) is built: the Match Builder's slots, Add Entrants and Interferer and the Segment popup's speaker / opponent / target all open the **`WorkerPickerModal`** (the Interviewer slot opens a small list of your Interviewers; "Build Upcoming Match" keeps a drop-down of matches). Not built from it: **a guest from another brand can't be picked into a match slot any more** (the picker only offers on-brand wrestlers; since fixed in the post-phase-55 debt sweep). Notes on phases 44-47 above: phase 44 also adds a gold **NEW CHAMPION** badge and stores two optional keys on a run match (`"injuries"`, `"title_change"`), so **NEW CHAMPION and injury weeks only appear for matches run since** (older results fall back to their text); phase 45's hair row sits in the profile header's **Profile** facts card, so it shows on every tab, not just Overview; phase 47's hair row is on the hover card of a match **slot** (card or Change Wrestler button) - the roster browser's rows have no hover card.
  Phase 40 (save v36, no schema change) is built: Tryout prestige rejections (`Tryouts.check_can_book` prevents Established, Stars, and Icons from working dark-match tryouts), dynamic negotiation cooldowns (`Contracts.break_down_talks` uses variable 10–90 day cooldowns based on offer proximity and personality, with hidden timers replaced by qualitative mood descriptions), and physical hair state tracking (`Wrestler.hair_style`, `shaved_until_day`, Hair vs. Hair stipulation support, and automatic regrowth via `GameState.advance_day`). Not built from it: **a Hair vs. Hair loser is shaved the day after the show** (by the daily sweep in `GameState._update_hair`, not in the show's own results - the match pipeline isn't wired to `MatchTypes.apply_hair_stakes` yet; since fixed in the post-phase-55 debt sweep), **losing a Mask vs. Hair match doesn't set `hair_style`** (it still only calls `Personas.shave_head`; since fixed in the same sweep), **the generator doesn't roll hair styles or natural baldness** (everyone starts Medium), **hair isn't shown on the profile or in the match builder** (since shown on the profile, the roster and the match builder's hover card - phases 45-47), and **"showman/menace" is a word in the gimmick's name**, not the gimmick's `NamePool` flavor. Tests: `ph40` (38 checks, 0 failures).
  Phase 39 (save v36, no schema change) is built: Native in-game bug reporting via Discord Webhook (`BugReportPopup`, `main_layout.gd`; since replaced by the `FeedbackRelay` Cloudflare Worker), Main Menu Custom Databases/Mod Manager (`ModManagerPopup`, `start_screen.gd` with folder shortcut and template exporter), and anti-min/max booker's intuition sanitization (removing raw numbers/caps from match directives, finishes, and staff department descriptions).
  Phase 38 (save v36, no schema change) is built: Universal master-detail `WorkerPickerModal` (two-pane search/filter and live inspection with Up/Down keyboard navigation), eligibility filtering for storylines (`storyline_popup.gd` filtering masked workers and title-eligible contenders), and converting the Locker Room relationship inspector to `OverlayPanel` to prevent accidental click-away dismissal.
  Phase 35 (save v36, no schema change) is built - the LAST of the fifth round: "Sim to Next Day" now shows a small **sim-processing overlay** instead of the date silently ticking over. It presents itself, runs the existing, unchanged `GameState.advance_day()` a frame later, and shows a "What Happened" ticker of anything that actually changed (new Inbox messages, new Internet posts, a rival's rating moving) built from before/after snapshots. A quiet day auto-closes on its own; a day where an online incident or a discipline incident was raised switches to an urgent state ("Something needs your attention") with **View Inbox** and **Dismiss** buttons and can't be skipped with Escape or auto-closed out from under you. The existing incident/discipline popup queues are untouched and still appear on top of it exactly as before. Not built from it: there's no dedicated "new Medical inbox entry" signal to key urgency off (injuries happen while running a show, a separate path this overlay never sees), so urgency is keyed purely on a caught incident/discipline signal. Tests: `ph35`. **All six agreed phases of the fifth round are done.**
  Phase 34 (save v36, no schema change) is built: the Match Builder gained a searchable roster browser (a search box plus Available/Champion/Face/Heel/Brand quick-filter chips over a live list) that fills whichever slot you last hovered or clicked, and a hover inspector that shows a condensed read on a wrestler - disposition, champion and injury badges, then condition/morale/momentum bars - when you hover their card or dropdown. Both are purely additive: every existing dropdown, card and index-based selection still works exactly as before, and picking someone through the browser goes through the very same refresh path a manual dropdown pick does. `_is_champion()` now reads a cache built once when the popup opens instead of rescanning every title on every call. Not built from it: the hover card doesn't show the six in-ring style ratings or head-to-head/chemistry history against the wrestlers already in the match (both were in the original ask but scoped out of this phase's plan); the roster browser doesn't wire into Royal Rumble-style crowd-match entrant lists the same way it does side-based slots. Tests: `ph34`. NEXT: 35 (a sim-processing modal for "Sim to Next Day", save v36 too).
  Phase 33 (save v36, no schema change) is built: the Inbox's message list is no longer a cramped 3-column `Tree` table - it's stacked cards (subject bold while unread, "From: sender" in the category's colour with the date right-aligned after it, a gold border on whichever one is open), and the reading pane beside it is much wider (roughly a 1:2.8 split instead of the old 1.15:1, and its text now actually grows to fill that width instead of stopping at a fixed 470px). Selecting a message restyles just that one card and the previously-selected one in place - the list never jumps or rebuilds under you. Two other tests turned out to depend on the old Tree structure (`ph9`, `ph18`) and were updated alongside it. Tests: `ph33`. NEXT: 34 (Match Builder rich worker selector, save v36 too).
  Phase 32 (save v36, no schema change) is built: the Event Detail Screen no longer scrolls as one long page. A **Running Time HUD** (the RuntimeBar, amber/green/red) is now pinned directly under the show's header, always visible, and everything else splits into two independently-scrolling columns - the card builder on the left (~65%, with Auto-Fill/Copy Last Week's Layout and the Add Match/Add Segment buttons all together in one toolbar, plus warnings, card expectations, personas, the show report, backstage concerns, team players and finances), the show's context on the right (~35%: venue and market, special guest, a new **Broadcast & Production** card carrying the TV deal and rating info that used to sit inline on the header, and booker's notes). Run Show and Cancel Show stay pinned at the very bottom, outside both columns. Not built from it: the Broadcast & Production card is exactly the relocated TV-deal/rating info, nothing new was added to it despite the name. Tests: `ph32`. NEXT: 33 (Inbox two-pane rebalance, save v36 too).
  Phase 31 (save v36) is built: the modding framework grows four more optional files. **staff.json** is position-mapped onto the tier's already-hired crew exactly like wrestlers.json (a staff member's ROLE can never be set by a mod - only who they are; setting `ability` regenerates their whole attribute profile together, never patched alone). **storylines.json** starts storylines the moment the roster and titles both exist, each one checked through the very same `Storylines.check_can_start()` the UI itself uses and silently skipped if it fails. **rivals.json** overrides up to 5 rival promotions' name/tier/colour - threaded INTO `Rivals.create_rivals`'s construction rather than renamed afterwards, since a rival's recruited wrestlers have their `employer` baked in the moment they're made; renaming after the fact would have orphaned a renamed rival's entire roster (confirmed fixed by a dedicated regression test). **moves.json** is an optional named-move pool a wrestler's new `finisher`/`signature_moves` fields can reference by name, falling back to a random type when a name isn't in the pool. Not built from it: `rivals_screen.gd` doesn't display a rival's logo yet (the field and import path exist, the screen doesn't use it), and there's still no in-game editor for any mod file - it's still hand-edited JSON. Tests: `ph31`. NEXT: 32 (Event Detail Screen layout overhaul, save v36 too - both phases share the version since a fresh number is only needed when the schema itself changes again).
  Phase 30 (save v35, no schema change) is built - the first of the fifth round: two booking bugfixes. Audited (not changed - it was already correct): a wrestler in a match who also appears in its post-match angle was never flagged as a double booking and never took the physical double-booking condition penalty for it, since `CardFlow.get_running_order`/`get_double_bookings` already exclude angle segments. Fixed for real: the Writers' Title Chase pitches, and a hand-started Title Chase via `check_can_start`, now check `Divisions.can_hold` - previously the pitch compiler could propose (and a player could hand-start) a challenger who could never actually hold the title because of its division/gender. **Fifth round of phases (30-35), agreed 2026-09-23** (each started by "start phase N"): 30 the two bugfixes above (v35), 31 modding framework expansion - staff/storylines/rivals/moves.json (v36), 32 event detail screen layout overhaul - pinned running-time HUD, dual-column card builder (v36), 33 inbox screen two-pane rebalance - stacked message cards (v36), 34 match builder rich worker selector, quick filters and hover inspector (v36), 35 a sim-processing modal for "Sim to Next Day" (v36).
  Phase 29 (save v35) is built - the LAST of the fourth round: a **modding framework**. A mod is a folder of JSON under `user://databases/<name>/` (a promotion, some titles, some wrestlers) - and a PARTIAL one is completely fine, since anything a mod leaves out (a whole file, or one field of one entry) is generated the normal way. The New Game wizard gets an extra **Database** step the moment you have at least one mod installed (never otherwise), showing what each one contains and a **validation log** (errors in red - a file is unusable as written; warnings in amber - one entry was skipped) with a best-effort line number for each. An **Export a Template** button writes a clean example database with a README explaining every field, so you have something to copy and edit. Wrestlers and the promotion can carry a **picture** (cropped and shrunk automatically), shown on the wrestler's profile and - for the first time - in the top bar's long-empty logo slot. Not built from it: **only wrestlers, titles and the promotion are moddable** (no staff, storylines, rivals or move names), **portraits only show on the wrestler profile and the top bar** (not roster rows or match cards), **line numbers for a semantic problem are best-effort** (the first place the text appears, not a true parse position), and **a mod only applies when a new game starts** - there's no reloading one into a game already in progress.
  Phase 28 (save v34) is built: **Show of the Year, Match of the Year and Booker of the Year** are still worked out and announced the moment 1 January comes round, but **Wrestler of the Year** and a new **Rising Star of the Year** (26 or under) are now your call - the board shortlists up to 5 nominees and opens a **ceremony** on the Profile screen's Awards card (a "Choose" button per nominee); leave it open more than a month and the strongest case wins by default. Whoever wins gets a line in their own career record (`Wrestler.accolades`) and a real momentum boost. Every title's page also gained a **Championship Lineage** - a visual timeline of every reign it's had, sized by how long each one lasted, the current one picked out in gold, and (when it was won in a real match rather than just handed over) the star rating that match got. Not built from it: **only Wrestler of the Year and Rising Star of the Year are interactive** - Show/Match/Booker of the Year were already objective enough not to need a vote, **a wrestler who tops both categories' fields wins both** (there's no "can't win twice" rule), and **the lineage timeline's segments aren't clickable** - it's a picture of the title's history, not a navigation aid to each former champion's profile.
  Phase 27 (save v33) is built: a Scout can be assigned a **scouting territory** (`StaffMember.scout_region`, set from their profile) - one of the four demographic banks phase 26 built (North America/UK/Australia, Latin America, Japan, Europe). Covering one gives new free-agent arrivals a real chance of coming from that part of the world instead of the usual mix, and every other month the scout writes up the 2-3 best free agents they've spotted there. A free agent can also be given a **tryout**: a one-off dark match on a TV Show or PPV's pre-show against a roster wrestler of your choosing (you still pick who wins), paid at their usual rate - no signing fee, no contract, and they're back in the pool the moment the show ends, a little better scouted for having been seen work. Not built from it: **only one territory scout's worth of bias at a time really shows** (several scouts on different territories split the odds between them, rather than each guaranteeing their own patch is represented), **a tryout can't be for a title or count towards a storyline**, **no "sign them on the spot" prompt straight after a good tryout** (you still go through the usual free-agent card), and **the territory report doesn't warn you if the same names repeat month to month**.
  Phase 26 (no save change) is built: names come from four **demographic banks** - anglo, latino, japanese, german - weighted 50/20/20/10, so a wrestler's `nationality` and their name always come from the same one (a Japanese wrestler is actually called something Japanese) instead of every nationality sharing one English name list; a relative given a family surname matches its bank too. The persona/ring-name popup gained a **"Suggest a name"** button: every gimmick is tagged with a flavor (menace, showman, technical, outlaw, mystery, hero, plain) and it offers a mix of a standalone stage name, their own surname dressed up, or a tagged nickname on their real name. **17 new gimmicks** join the catalogue (37 total), three of them the first written for a **Tweener** side rather than Face/Heel/Either. Not built from it: **staff names are unaffected** (Staff keeps its own separate name lists; only a staff member's nationality is bank-weighted now), **the alias suggestions don't check for real-world trademarks or offense** (it's just word-bank recombination), and **a persona's gimmick flavor is fixed per gimmick**, not per wrestler (two Monster Heels get suggestions from the same word bank).
  Phase 25 (save v32) is built: a **Locker Room Leader** (a veteran with the age, the leadership and the standing) softens the roster's mood while the promotion is losing money, cools backstage brawls and keeps younger talent off the front page - how much depends on their leadership, standing and personality (a Volatile leader barely helps). The disciplinary net widens beyond online outbursts to **no-shows** (booked but doesn't turn up), **working stiff** (an aggressive worker leaves an opponent genuinely hurt) and **backstage brawls** (a pair who already can't stand each other), each raised the moment it happens and popped up like the existing incidents. Every one can be answered with an **official warning**, a **fine**, a **30-day suspension without pay** (`Wrestler.suspended_until_day` - they can't be booked until it lifts), **terminating their contract for cause** (half the usual severance) or **letting it go**. Not built from it: **only the core booking points check a suspension** (match validation, the event page, the match/segment builders, post-match angles) - a few peripheral spots (media appearances, storyline pitches, an interference pick) don't; **no-show and stiff-work chances aren't softened by the Locker Room Leader**, only brawls are; **a wrestler released for cause doesn't remember it** (no separate "fired for cause" record beyond the usual release history); and **the tribunal has no appeal or context beyond the one-line report** - you're deciding on the word of the incident alone.
  Phase 24 (save v31) is built: **Time-Limit Draw** is a bookable finish (two sides, 15+ minutes, not on a stipulation with its own physical finish) that preserves both sides' popularity and momentum, docks the crowd if the field lacks the stamina for it, never takes a title, and never settles a storyline's payoff stage (it feeds heat and waits for the rematch); the wins/losses records across Rivalries, Matchups, Factions and career stats all track draws explicitly. Every promotion has a **house style** (`Promotion.style`) and a **Card Expectations** card on the event page measures the booked promos/segments and specialty-stipulation share against it, docking a little fan confidence on a real miss when the show runs. The Match Builder can **hide wrestlers already booked** on tonight's card, and an unfinished new match is saved as a **draft** on the show if you close the builder without adding it. Not built from it: **Balanced promotions have no expectation at all** (by design - there's nothing to measure them against), **the "Hide booked" toggle doesn't cover the segment popup**, **only one draft per show** (a second unfinished match overwrites the first), and **a draw doesn't seed a rematch automatically** - you book it yourself.
  **Fourth round of phases (23-29), agreed 2026-09-22** (each started by "start phase N"): 23 rematch fatigue, head-to-head advisory and the Events Archive tab (no save change), 24 Time-Limit Draw finish, Card Expectations, builder "hide booked" toggle and saved builder drafts (v31), 25 Locker Room Leader and the disciplinary tribunal (v32), 26 demographic name banks, gimmick-aware aliases and 15+ gimmicks, 27 scouting territories and tryout matches (v33), 28 the awards ceremony and title lineage timeline (v34), 29 the modding framework: importer, validator, graphics binding, template exporter and New Game database choice (v35).
  Phase 23 (no save change) is built: the same singles or tag pairing within 28 days with no storyline behind it is a **stale rematch** (-0.5 to -1.0 crowd stars), a pairing that has never met gets a **first-time bonus** (+0.25), a long rivalry (3+ meetings, level within one win, 60+ days since) gets a **rubber match bonus** (+0.5); the match builder shows a **head-to-head advisory** (record, last meeting and its rating, and the crowd's reading) and the show report notes each one; the Events screen has an **Archive** tab (sortable, filterable table of every completed show that opens its full record). Not built from it: **a draw isn't a result yet** (Time-Limit Draws are phase 24, so a tied series can't be recorded), **a rematch of a wrestler against a different team member isn't tracked** (only the exact same sides), **no chart of a rivalry's ratings over time**, **the Archive has no export** and **the Archive shows shows you ran, not your rivals' events**.
  Phase 22 (save v30) is built: every wrestler has a **personality** (Professional, Ambitious, Loyal, Volatile, Laid-back) rolled from their mental attributes, and mentorship checks **compatibility** between mentor and mentee on personality, side and preferred style (Clashing / Poor / Workable / Good / Excellent). A good pair train better; a poor one is stunted (the training bonus shrinks and can go below normal, the psychology lessons stop), and each month may bring bad habits or a locker-room row (the bond falls, both are unhappy, the one at fault's friends lose respect) reported by the Head Trainer; a clashing pair drift apart until the mentorship falls apart. **The third round of phases (16-22) is now complete.** Not built from it: **personality does nothing outside mentorship yet** (it doesn't touch contracts, morale swings, requests or match chemistry), **it can't be changed or seen on the roster table** (the profile only), **no "mentor personality" preference when signing wrestlers**, **the mentor's own personality can't be affected by a bad pairing beyond morale**, and **the Writers' pitches don't use it**.
  Phase 21 (save v29) is built: promos and interviews can have an **intent** (Hype Self, Put Opponent Over, Build Upcoming Match, Call Out Talent) whose effects come from the segment's rating (momentum / popularity trades, a hyped upcoming match, or a seeded Feud or Title Chase), an Interview needs a named, employed **Interviewer** whose own ability sets its quality, wrestlers can work **under a mask** (a `masked` key on each persona; free to put on and take off), and two new storylines exist: **Who's Behind the Mask?** (a Reveal segment at the end unmasks them) and **Mask vs. Hair** (a new Mask vs. Hair stipulation match ends it; the loser unmasks or has their head shaved; it draws a bigger crowd). Not built from it: **an intent is a one-off effect when the segment runs** (the wrestler called out never answers, and a segment that builds a match is not tied to the later show), **an intent isn't offered on post-match angles**, **the mask hides nothing** (the roster and profile still show real names - there is no "secret identity" to discover), **no separate hair state** (a shaved head is an Inbox note and a morale / fans hit, not a saved look), and **the Writers' pitches don't suggest the masked storylines**.
  Phase 20 (save v28) is built: the event page has one merged **Running Order** (matches and segments interleaved, Up / Down, opener / main event tags), **dark matches** on TV Shows and PPVs (pre-show, out of the running time, dead air and ratings, small popularity and chemistry effect only), an opener bonus for a high work rate, a **main event premium** (popularity for all, momentum for the winners), **death spot** detection and **cool-down** rewards (a short match, a promo or a backstage interview), amber **double-booking warnings** with real fatigue / injury / crowd costs, **Auto-Fill Structure** and **Copy Last Week's Layout** creating empty slots to fill, and **Booker's Notes** kept in the archive. Not built from it: **drag-and-drop reordering** (Up / Down buttons only), **house shows and web shows have no pre-show**, **no per-slot minimum talent rules** (a slot is only a label), **no separate ratings for the dark match crowd**, and **notes are plain text** (not searchable from the archive list).
  Phase 19 (save v27) is built: the match builder, segment popup and post-match popup are modal overlays (`OverlayPanel`) that survive the game window losing focus; the builder is wide with the sides in columns, click-a-card-to-win, a "Takes the fall" choice in multi-way matches (`fall_by`; unpinned losers lose less and may ask for a rematch), gold stars on champions, and booked matches, segments and angles can be edited in place. Not built from it: **other popups are still PopupPanels** (contracts, gimmick and persona popups, the treatment popups...), **the match row on the event page does not show the fall taker before the show**, and **an unpinned loser's rematch is only an Inbox message** (no request to accept, no automatic storyline).
  Phase 18 is built (no saved data changed): Development, Boardroom, Locker Room, Medical and Training are tabbed locked frames (Development gets a read-only Academy Facilities tab, Boardroom a Financial / Club Status tab with a small finance card, Medical and Training a "read-only overview" tab apart from the editors), and every other full-page screen (home, profile, inbox, feuds, free agency, tag teams, stables, alumni and the title / storyline / group / staff detail pages) is a locked frame whose body is one internal scroll (`UITheme.scroll_frame`). Not built from it: **the event page still scrolls as a whole** (phases 19-20 rework it), **the untabbed screens keep their own big page headers** inside the scrolling column, and **there are no real academy facility upgrades** (the tab is status only).
  Phase 17 is built (no saved data changed): the wrestler profile, Titles and Storylines are locked-frame tabbed screens (`UITheme.locked_page`). Not built from it: **the profile's Overview tab is light** (status and affiliations only - the other cards moved to their own tabs), **no changes to the detail screens for titles / storylines** (still full-page; phase 18 sweeps them), and **Title History finds a past reign's champions from the wrestlers' own reign lists**, so a champion who has left the game shows "Unknown".
  Phase 16 is built (no saved data changed): the top bar's search box became a block that shows what you are looking at (a wrestler's name, belt and age; a title; a storyline; a group; a staff member; a show) with a subtitle row, the promotion is named by its abbreviation with a reserved logo slot, `UITheme.locked_page` / `scroll_body` exist for the locked-frame screens to come, and a new game opens with the owner's welcome memo and day-one dirt sheets and fan posts. Not built from it: **the logo slot is an empty placeholder**, and the old full-page screens still show their own big title (they lose it as they are converted in phases 17-18).
  Phase 15 (save v26) is built: media appearances (Internet -> Media tab), legend appearances as special guests on shows (event page card), and the Hall of Fame (Alumni -> Hall of Fame tab): chosen by you each November-December, staff nominations in the Inbox, a snub of a deserving legend hurts the fans and sponsors, fans comment online. **The second round of phases (8-15) is now complete.** Not built from it: **no Hall of Fame ceremony show**, **legends can't wrestle or appear for rivals**, **wrestlers never ask for media appearances**, **no per-outlet reputation** (an outlet just offers and pays), and the Hall is only for the retired alumni.
  Phase 14 (save v25) is built: a women's division. Women in the generator and name pools, Men's / Women's / Open title divisions, an intergender policy (Never / Rarely / Freely) that starts from the size of the promotion and is editable, roster filter and column, a Divisions popup on the Titles screen. Not built from it: **no women's tag division**, **no separate women's brand or show**, **no gender-specific stats or styles**, **no intergender-specific storylines**, and **the audience doesn't react to the policy beyond the crowd modifier** (no board or fan-opinion effect).
  Phase 13 (save v24) is built: selfless veterans and selfish stars (`Resistance`), wrestler pitches for feuds / pushes / tag teams / stables through the request system (`Pitches`), mentors (`Mentorship`), a monthly staff-meeting inbox report (`StaffMeeting`) and production values (`Production`, Finances -> Production tab; TV networks dock the fee below their standard). Not built from it: **no pyro accidents or production crew**, **one mentor per mentee**, **mentors don't pass on moves or gimmicks**, and **the staff meeting can't be replied to or acted on from the message** (you go to the Staff / Training screens).
  Phase 12 (save v23) is built: ring names and alter-egos as a display layer (real name stays the internal ID), per-show persona choice, name changes. Not built from it: **the business side still shows real names** (the inbox, contracts, dirt sheets, social posts and the fan feed talk about the real person), **personas have no gimmick-match rules** (no Gimmicks.check_can_change cooldown between switching the default),
  **a persona's wrestler stats are shared** (only name, gimmick, side and fans differ: a persona can't be better at something), **no unmasking or secret-identity storylines** (a persona is always known to be the same person), **rival wrestlers and free agents can't have personas** and **an alter-ego can't be sold as a separate merchandise line**.
  Phase 11 (save v22) is built: post-match angles, card pacing with the Cool-Down effect, audibles (title matches included, with a Settings switch and per-match Protect the finish) and the Show Report. Not built from it: **more than one angle after a match**, **angles that aren't after a match** (a mid-show run-in),
  **audible outcomes beyond an overturn or a botch** (no heat-generating screwjob, no injury angle), **the pacing model counts only the crowd stars** (it doesn't know about entrances, the venue or how long the card has been running), **the report has no per-wrestler history** (MVPs aren't tracked across shows) and **the road agent's skill isn't used** by audibles (only the referee's).
  Phase 10 (save v21) is built: match directives (Work Safe, Steal the Show, Squash, Cool-Down), specific finishes (Clean, Submission, Count-Out, DQ, Interference / Screwjob) and loser protection. Not built from it: **a cool-down had no crowd-energy effect until phase 11's pacing**,
  **no road-agent skill in the directives** (they work the same whoever your agent is), **no botched or audible finishes** (phase 11), **interference doesn't build heat or start a storyline** (the interferer only gets a little momentum), **no rematch clause after a DQ** and **a screwjob can't be tied to a specific rival's manager**.
  Phase 9 (save v20) is built: an email-style inbox (senders, header block, links and chips) and the multi-line finance trend chart. Not built from it: **names are matched by exact text** (a nickname or surname alone is not a link, and free agents, trainees and prospects are not linked),
  **messages can't be replied to or archived into folders**, **the trend chart has no zoom or custom date range** (always the last 12 completed months) and **no line for this month so far**, and **a message's sender is fixed when it is posted**.
  Phase 8 (save v19) is built. Not built from it: **staff have no contract types or merch cuts** (only wrestlers do), **a verbal deal can only be ended by a rival's bid** (the wrestler never asks to be put on a written deal), **company opinion only
  moves through the weekly drift and releases** (a title change, a sponsor loss or a walkout doesn't move it), **merch cuts are paid only for shows a wrestler works** (there is no share of merchandise sold online or between shows), and **an exclusive deal only stops rival bids** (it does not yet gate media appearances, which arrive in Phase 15).
