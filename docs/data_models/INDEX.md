# Data Models: index

Split from the old `docs/DATA_MODELS.md` on 2026-10-18. Grep this folder, or find the section here and read only that file.
New "Phase N" sections go at the top of the newest `phases_*` file (the one with the highest numbers).

## `core.md` - Core: GameState, PlayerProfile, Promotion, Boardroom, Finances, Staff, Save / Load
- `GameState` (autoload, `game_state.gd`)
- `PlayerProfile` (`player_profile.gd`)
- `Promotion` (`promotion.gd`) and `PromotionPresets`
- Boardroom (`BoardroomState` + `Boardroom`)
- Finances (`FinanceState` + `Finances`)
- Staff (`StaffMember`, `StaffState`, `Staff`)
- 1-on-1 Coaching & Head Booker (Phase 51, save v36)
- Save / Load

## `booking.md` - Booking: storylines, match types, factions, training/medical/inbox/settings
- Storylines (`Storyline`, `Storylines`, `Show.segments`)
- Wrestler Agendas & Storyline Card Scheduling (Phase 50, save v36)
- Match types (`MatchTypes`)
- Briefcase Title Shot & Cash-In Mechanics (Phase 48, save v36)
- Tag Teams and Stables (`Faction`, `Factions`)
- Training, Medical, Development, Inbox, Rivalries, Settings and Search

## `people.md` - People: contracts, lifecycle, relationships, gimmicks, free agency
- People over time: contracts, lifecycle, families, promises, requests and the booker's career
- Relationships and gimmicks (`Relationships`, `Gimmicks`)
- Free Agency (`FreeAgency`, `GameState.free_agents`)

## `entities.md` - Entities: Wrestler, moves, titles, Show, series, resistance, rivals, brands
- `Wrestler` (`wrestler.gd`)
- `WrestlingMove` (`WrestlingMove.gd`)
- `TitleReign` (`TitleReign.gd`)
- `Title` (`title.gd`)
- `Show` (`show.gd`)
- Series and running time (`ShowSeries` + `Shows`)
- Creative resistance (`Resistance`)
- Rivals, ratings and bidding (`Rival`, `Rivals`, `Ratings`, `Bidding`)
- Turns, standalone segments and brands (`Alignment`, `Brands`, `Brand`)

## `world.md` - World: day one, media, divisions, personas, contracts, internet/scouting, Market
- Day one (`Welcome`, phase 16, no saved data)
- Media, legends and the Hall of Fame (`Media`, `Legends`, `HallOfFame`, phase 15, save v26)
- The women's division (`Divisions`, phase 14, save v25)
- Selfless veterans, pitches, mentors, staff meeting and production values (phase 13, save v24)
- Ring names and alter-egos (`Personas`, phase 12)
- Post-match angles, pacing, audibles and the show report (phase 11)
- Match directives and finishes (`MatchTypes`, phase 10)
- Contract types, tenure and loyalty (`Contracts`, phase 8)
- Head Booker wiring, contract clauses and poaching (phase 53, save v36)
- The Internet, incidents and scouting (`Internet`, `Social`, `Scouting`)
- Finance trend lines (`Finances.CHART_SERIES`, phase 9)
- Market: regions, venues, saturation, flagships (`Market`)

## `match_engine.md` - MatchEngine, stipulations, entrances and eliminations
- `MatchEngine` (`match_engine.gd`, `RefCounted`, static functions only)
- Stipulation Prerequisites & Iron Man Scoring (Phase 49, save v36)
- Timed entrances, the elimination order, lumberjacks and mixed tag rules (phase 54, save v36)

## `phases_064-089.md` - Phase notes 64-89
- Roster sorting and profile navigation (phase 89, save v38 unchanged)
- Full-page Match Builder and Staff Picker (phase 88, save v38 unchanged)
- Sponsor clauses and storyline engine polish (phase 87, save v38 unchanged)
- Mentor's Shadow, Can They Co-Exist?, The Mole and Corporate Mandate (phase 86, save v38 unchanged)
- Special guest referees (phase 85, save v38 unchanged)
- Worker boundaries and the Bra & Panties match (phase 84, save v38 unchanged)
- External data pools (phase 83, save v38 unchanged)
- Pre-match incidents (phase 80, save v38 unchanged - the task called it phase 79)
- Booker profile effects and media scrums (phase 79, save v38 unchanged)
- Broadcast booth, guest commentators and dirty finishes (phase 78, save v38 unchanged)
- TV depth, advanced storylines, Academy TV and the living world (phase 76, save v38 unchanged)
- Operational Command Dashboard (phase 77, save v38 unchanged)
- Board directives, roster quotas, facilities and owner requests (phase 75, save v38 unchanged)
- Fan segments (after phase 74, save v38 unchanged)
- Match wear, conditioning and body-part injuries (phase 74, save v38)
- Booking UI overhaul (phase 73, save v37)
- Emergency substitutions and byes (phase 72, save v37)
- Unified search / title header (phase 71, save v37)
- Fan, venue and staff crises (phase 70, save v37)
- Head Booker advice (phase 69, save v37)
- One-night tournaments (phase 68, save v37)
- Stable angles: multi-wrestler storylines, faction wars, invasions and mutinies (phase 67, save v37)
- Brand GMs, Draft Night, brand locker room leaders and keybindings (phase 65, save v37)
- Nationalities, languages, translators and language courses (phase 64, save v37)

## `phases_055-063.md` - Phase notes 55-63
- Pre-game history and travel reluctance (phase 63, save v37)
- Boardroom crises, multi-wrestler storylines and staff histories (phase 62, save v37)
- Retirement tours, loans and trades, expanded promises (phase 61, save v37)
- Named venues, ticket tiers and venues.json (phase 60, save v37)
- Medical depth, training drills and academy depth (phase 58, save v37)
- Crowd-match plans and milestones (phase 57, save v37)
- Tournaments & Round-Robin Leagues (`Tournament`, `Tournaments`, phase 55, save v37)
- Living world: rival show cards, incident chains and cross-promotional wars (phase 56, save v37)

## `phases_020-047.md` - Phase notes 20-47
- Running order, dark matches, templates and notes (phase 20, save v28)
- Promo intents, Interviewers and masked storylines (phase 21, save v29)
- Wrestler personality and mentorship compatibility (phase 22, save v30)
- Matchup history, rematch fatigue and the event archive (phase 23, no saved data)
- Time-Limit Draws, Card Expectations, hide-booked and match drafts (phase 24, save v31)
- The Locker Room Leader and backstage discipline (phase 25, save v32)
- Demographic name banks, gimmick-aware aliases and new gimmicks (phase 26, no save change)
- Scouting territories and tryout matches (phase 27, save v33)
- The interactive awards ceremony and the championship lineage timeline (phase 28, save v34)
- The modding framework (phase 29, save v35; extended in phase 31, save v36 - see below)
- The modding framework, extended: staff, storylines, rivals and moves (phase 31, save v36)
- Phases 38-39 (save v36, no data changes)
- Tryout prestige, negotiation cooldowns and hair (phase 40, save v36)
- Match result details and hair display (phases 44-47, save v36)
- Scouting Fog of War (phase 42, save v36)

