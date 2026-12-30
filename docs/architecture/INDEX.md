# Architecture: index

Split from the old `docs/ARCHITECTURE.md` on 2026-10-18. Grep this folder, or find the section here and read only that file.
New "Phase N" sections go at the top of the newest `phases_*` file (the one with the highest numbers).

## `running.md` - Running and verifying the game (Godot exe, MCP server, test scenes, stress tests)

## `core.md` - Core: app shell, navigation, theming, screen pattern, popups, calendar, file layout
- App shell
- Start screen (`ui/screens/start_screen.tscn/.gd`)
- Navigation: `UIManager` autoload
- Theming
- Tabbed screens (Staff, Roster, Finances)
- Screen pattern
- Popups
- Calendar system
- File layout

## `screens.md` - Screens: per-screen notes
- Boardroom screen (`ui/screens/boardroom_screen.tscn/.gd`)
- Staff screens (`ui/screens/staff_screen.tscn/.gd`, `staff_detail_screen.tscn/.gd`)
- Storylines screens (`storylines_screen`, `storyline_detail_screen`, `ui/storyline_popup.gd`, `ui/segment_popup.gd`)
- Match builder, Tag Teams and Stables screens (`ui/match_builder_popup.gd`, `ui/faction_popup.gd`, `ui/screens/factions_screen`, `faction_detail_screen`)
- Inbox, Medical, Training, Development, Feuds, Settings and Search (UI)
- Free Agency screen (`ui/screens/free_agency_screen.tscn/.gd`, `ui/free_agent_popup.gd`)
- Contracts, requests, the alumni and the booker's profile (UI)
- Locker Room, gimmick popup and the profile's character cards (UI)
- Folder tabs and the named wrestler profile (after Phase 75, UI only)
- Events screens (`events_screen.gd`, `event_detail_screen.gd`, `ui/runtime_bar.gd`)
- Finances screen (`ui/screens/finances_screen.tscn/.gd`)

## `godot_gotchas.md` - Recurring Godot gotchas
- Recurring Godot gotchas (all previously hit and fixed — don't reintroduce)

## `phases_101-118.md` - Phases 101-118 and dated changes since (newest first)
- Delegation: handing jobs to staff (Phase 117, save v38 unchanged)
- Male and female body figures (Phase 121, save v38 unchanged)
- Life inside rival promotions (Phase 120, save v38 unchanged)
- Layout fixes, a real world map and the GitHub page (Phase 119, save v38 unchanged)
- Delegation instructions and fuller delegated cards (Phase 118, save v38 unchanged)
- Empty-card warning and "Have ... Book It" (2026-10-11, save v38 unchanged)
- TV slot costs and clean content for delegated cards (2026-10-11, save v38 unchanged)
- Delegated Show Schedule (2026-10-12, save v38 unchanged)
- Debt morale floor and resting wrestlers (2026-10-12, save v38 unchanged)
- Staff screen rework, part 2: capacity (2026-10-11, save v38 unchanged)
- Staff screen rework, part 1 (2026-10-11, save v38 unchanged - UI only)
- Save size: binary saves, archived shows, a capped inbox and the talent market size (2026-10-11, save v38 unchanged)
- Network content standards, live deals, pre-empting and freed nights (Phase 116, save v38 unchanged)
- Career-long damage, scout briefs and a Development count (Phase 115, save v38 unchanged)
- Leave reasons, career warnings and trades (Phase 114, save v38 unchanged)
- Staff reputation and rivals poaching staff (Phase 113, save v38 unchanged)
- Gimmick fatigue, nostalgia, regional tastes, catchphrases and evolution (Phase 112, save v38 unchanged)
- No contests, match length and brand match rules (Phase 111, save v38 unchanged)
- Group standing, team finishers and leadership challenges (Phase 110, save v38 unchanged)
- Backstage politics (Phase 109, save v38 unchanged)
- Big investments: your own arena and streaming service (Phase 108, save v38 unchanged)
- The merchandise business (Phase 107, save v38 unchanged)
- Monthly budgets (Phase 106, save v38 unchanged)
- Loans and debt (Phase 105, save v38 unchanged)
- The wider world: rival TV, tag titles, injuries, improvement and storylines (Phase 104, save v38 unchanged)
- Search drop-down, searchable promotions and a lighter Rivals screen (Phase 103, save v38 unchanged)
- Promotion profiles (Phase 102, save v38 unchanged)
- A world of promotions in a database: promotions.json and tv_networks.json (Phase 101, save v38 unchanged)

## `phases_087-100.md` - Phases 87-100
- Size, division-relative attributes and women's weight classes (Phase 100, save v38 unchanged)
- The world talent market and the Free Agency overhaul (Phase 99, save v38 unchanged)
- New Game wizard overhaul, booker gender and preset customisation (Phase 98, save v38 unchanged)
- Soundscape, audio busses and difficulty presets (Phase 97, save v38 unchanged)
- One welcome memo, backstage group ideas and the streamlined Inbox (Phase 96, save v38 unchanged)
- World territory map, regional cultures and market share (Phase 95, save v38 unchanged)
- Real-world roster sizes and the brand-split preset (Phase 94, save v38 unchanged)
- One groups list and group managers (Phase 93, save v38 unchanged)
- Full-page Group Builder (Phase 92, save v38 unchanged)
- Full-page Segment Builder (Phase 91, save v38 unchanged)
- Weekly series settings and show lengths (Phase 90, save v38 unchanged)
- Roster column sorting and profile Previous / Next (Phase 89, save v38 unchanged)
- Full-page Match Builder and the universal Staff Picker (Phase 88, save v38 unchanged)

## `phases_074-086.md` - Phases 74-86
- Sponsor negotiations, activations and storyline engine polish (Phase 87, save v38 unchanged)
- Storyline expansion: Mentor's Shadow, Can They Co-Exist?, The Mole, Corporate Mandate (Phase 86, save v38 unchanged)
- Special guest referees, biased officiating and ref bumps (Phase 85, save v38 unchanged)
- Worker boundaries, booking refusals and the Bra & Panties match (Phase 84, save v38 unchanged)
- External data pools: names, nicknames, moves and gimmicks (Phase 83, save v38 unchanged)
- Pre-match incidents, entrance attacks and in-ring rituals (Phase 80, save v38 unchanged - the task called it Phase 79)
- Booker profile effects, post-show media scrums (Phase 79, save v38 unchanged)
- Broadcast booth, custom show names, guest commentators and dirty finishes (Phase 78, save v38 unchanged)
- TV depth, advanced storylines, Academy TV and the living world (Phase 76, save v38 unchanged - built after Phase 77)
- Operational Command Dashboard (Phase 77, save v38 unchanged)
- Board directives, roster quotas, facilities and owner requests (Phase 75, save v38 unchanged)
- Fan segments (after Phase 74, save v38 unchanged)
- Dynamic match wear, conditioning and body-part injuries (Phase 74, save v38)

## `phases_057-073.md` - Phases 57-73
- Booking UI overhaul: settings, event page, match builder, worker picker (Phase 73, save v37 - no version change, UI only)
- Emergency substitutions, byes and storyline pivots (Phase 72, save v37 - no version change)
- FM-style unified search / title header (Phase 71, save v37 - no version change, UI only)
- Boardroom depth: fan, venue and staff crises (Phase 70, save v37 - no version change)
- The Head Booker's eye: title, match and card advice (Phase 69, save v37 - no version change)
- Tournament navigation and one-night tournaments (Phase 68, save v37 - no version change)
- Stable angles: faction wars, invasions and mutinies (Phase 67, save v37 - no version change)
- Unified top-bar heading, context strip and search; no in-scene headers (Phase 66, save v37 - no version change, UI only)
- Brand GMs, Draft Night, brand locker room leaders and keybindings (Phase 65, save v37 - no version change)
- Nationalities, languages, translators and language courses (Phase 64, save v37 - no version change)
- Pre-game history and travel reluctance (Phase 63, save v37 - no version change)
- Boardroom crises, multi-wrestler storylines and staff histories (Phase 62, save v37 - no version change)
- Retirement tours, loans and brand trades, and more promises (Phase 61, save v37 - no version change)
- Drag-and-drop running order, named venues, ticket tiers and the rich search (Phase 60, save v37 - no version change)
- Medical depth, training drills and the academy showcase (Phase 58, save v37 - no version change)
- Worker picker polish, the Match Plan box and milestone badges (Phase 57, save v37 - no schema change)

## `phases_024-047.md` - Phases 24-47
- Hair Visibility & Match Result Ratings Chips (Phases 44-47, save v36)
- Scouting Fog of War (Phase 42, save v36 - no SaveGame version change)
- Worker picker in booking, and phase 44-46 details (save v36 - no SaveGame version change)
- Tryout prestige, negotiation moods and Hair vs. Hair (Phase 40, save v36 - no schema change)
- Bug Reporter & Mod Manager (Phase 39, save v36)
- Worker Picker Modal & Modals Overhaul (Phase 38, save v36)
- The sim-processing overlay (Phase 35, save v36 - no schema change)
- Match Builder rich worker selector, quick filters and hover inspector (Phase 34, save v36 - no schema change)
- The Inbox two-pane rebalance (Phase 33, save v36 - no schema change)
- The Event Detail Screen layout overhaul (Phase 32, save v36 - no schema change)
- Modding framework expansion: staff, storylines, rivals, moves (Phase 31, save v36)
- Two engine/booking bugfixes (Phase 30, save v35 - no schema change)
- The Locker Room Leader and the disciplinary tribunal (Phase 25)
- Demographic name banks, gimmick-aware aliases and 17 new gimmicks (Phase 26)
- Scouting territories and tryout matches (Phase 27, save v33)
- The interactive awards ceremony and the championship lineage timeline (Phase 28, save v34)
- The modding framework (Phase 29, save v35)
- Time-Limit Draws, Card Expectations and the Match Builder's QoL (Phase 24)
- Rematch fatigue, the head-to-head advisory and the Archive tab (Phase 23)
- Personality and mentorship compatibility (Phase 22)
- Promo intents, Interviewers and masked storylines (Phase 21)

## `phases_004-023.md` - Phases 4-23
- The running order and card flow (Phase 20)
- The booking overlays and the match builder (Phase 19)
- Locked frames for every full-page screen, batch B and the sweep (Phase 18)
- Locked tabbed screens, batch A (Phase 17)
- The top bar's search block and the locked-frame helper (Phase 16)
- Media, legends and the Hall of Fame in the UI (Phase 15)
- The women's division in the UI (Phase 14)
- Attitudes, pitches, mentors, staff meeting and production in the UI (Phase 13)
- Personas in the UI (Phase 12)
- Post-match angles, audibles and the show report in the UI (Phase 11)
- Directives and finishes in the UI (Phase 10)
- Email-style inbox and trend chart (Phase 9)
- Contract popup, tenure columns and royalties (Phase 8)
- Internet screen, incident popup and scouting notes (Phase 7)
- Creative resistance UI (Phase 6)
- Rivals screen and bidding UI (Phase 5)
- Brands, turns and segments UI (Phase 4)

