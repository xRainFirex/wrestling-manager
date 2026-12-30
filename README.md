<div align="center">

# Wrestling Manager

**Book the show. Build the legend.**

A wrestling promotion management sim: the depth of *Extreme Warfare Revenge*, with the look and feel of a modern football manager.

![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?logo=godotengine&logoColor=white)
![GDScript](https://img.shields.io/badge/100%25-GDScript-d4a017)
![Windows](https://img.shields.io/badge/platform-Windows-1a2533)
![Alpha 0.7](https://img.shields.io/badge/status-alpha%200.7-e5534b)

![Home screen](docs/screenshots/home.png)

</div>

## What is it?

You are the booker. You sign the wrestlers, write the storylines, fill the card, and decide who wins. Then the crowd tells you whether you got it right.

**Wrestling here is a performance, not a contest.** You always choose the winner. The game never rolls a dice to decide a match; it judges *how good* the match was, from who was in it, how it was booked, what the story was and what that crowd likes.

Around that sits a whole business: a board to please, a locker room to keep happy, TV networks, rival promotions, and a bank balance.

## Contents

- [The core loop](#the-core-loop)
- [Starting a game](#starting-a-game)
- [Booking a show](#booking-a-show)
- [Storylines and titles](#storylines-and-titles)
- [Your roster](#your-roster)
- [Staff and delegation](#staff-and-delegation)
- [The world](#the-world)
- [The business](#the-business)
- [Fans and media](#fans-and-media)
- [Mods and databases](#mods-and-databases)
- [Running it](#running-it)
- [How the project is built](#how-the-project-is-built)
- [Status and roadmap](#status-and-roadmap)

## The core loop

1. **Build a roster** from your own talent, free agents and rivals' unhappy stars.
2. **Tell stories** that give people a reason to care about the matches.
3. **Book the card**, choosing every match, promo and finish.
4. **Run the show** and read the reaction, match by match.
5. **Deal with what follows:** injuries, egos, ratings, contracts, the board.
6. **Sim on** to the next day, and do it better next week.

## Starting a game

Create your booker, then take over one of seven ready-made promotions or build your own.

![Choosing a promotion](docs/screenshots/new_game.png)

| Promotion | Size | What you're taking on |
|---|---|---|
| Global Wrestling Alliance | Global | One huge roster and sky-high expectations |
| Monarch Wrestling Entertainment | Global | The deepest roster, split into two brands with a TV show each |
| American Championship Wrestling | National | The default: respected, balanced, room to grow |
| Northern Pro Wrestling | National | A leaner national company |
| Pacific Rim Pro Wrestling | Regional | A small promotion with a style of its own |
| Iron City Hardcore | Regional | Fans who expect it to get violent |
| Underground Wrestling Alliance | Independent | A handful of wrestlers and very little money |

You can rename and recolour a preset, and pick your starting budget, the size of the talent market (1,000 to 6,000 free agents) and whether scouting is hidden behind a fog of war.

## Booking a show

Every show has a venue, a territory, a running time to fill and a running order. Put matches and segments in it, drag them into shape, and watch the clock.

![A show's card](docs/screenshots/show_card.png)

**The Match Builder** handles 22 match formats, from a singles match to a Royal Rumble or War Games, crossed with a long list of stipulations: steel cages, ladders, tables, casket matches, mask vs. hair and more. Drag wrestlers in from the roster, pick the winner, and choose how the match is worked and how it ends.

![The Match Builder](docs/screenshots/match_builder.png)

**The Segment Builder** covers promos, interviews, confrontations and ambushes, with a forecast of how each will land.

When you press **Run Show**, each match gets stars for quality and for crowd reaction. Pacing matters: too many hot matches in a row and the crowd is worn out by the main event. Things can also go off script, with injuries, botches and stars who object to losing.

![Results of a show](docs/screenshots/show_result.png)

## Storylines and titles

Eighteen kinds of storyline, including feuds, title chases, betrayals, faction wars, invasions, mutinies, masked mysteries, love triangles and redemption arcs. Each one moves through stages and builds **heat**, which makes its matches matter more, and finishes with a payoff that gets graded.

![Storylines](docs/screenshots/storylines.png)

Championships have prestige, divisions and a full lineage, with every reign and the match that won it. Tournaments and leagues can crown a champion too.

![A championship's history](docs/screenshots/title.png)

## Your roster

![The roster](docs/screenshots/roster.png)

Every wrestler has in-ring styles, physical and mental attributes, a personality, a gimmick, a body that wears out and opinions about you.

![A wrestler's profile](docs/screenshots/wrestler.png)

- **Gimmicks and personas:** 37 characters that suit some people and not others. They go stale, can evolve, and one wrestler can work as more than one character.
- **Tag teams, trios and stables:** build chemistry, a finisher and a standing with the fans.
- **The locker room:** friends, bitter enemies, cliques, lobbying and backstage politics. Enemies refuse to work together.
- **Careers:** contracts, promises, mentors, training, ageing, injuries by body part, retirement, and a Hall of Fame.

![Tag teams and stables](docs/screenshots/groups.png)

![Relationships and grudges](docs/screenshots/locker_room.png)

## Staff and delegation

Hire a backstage crew: road agents, referees, writers, trainers, physios, scouts, accountants and more. Each is a person with ability, morale, a contract and a reputation.

![Staff](docs/screenshots/staff.png)

Don't want to do everything? **Hand any of 12 jobs to someone on your staff**, from booking and running shows to training, medical, signings and TV deals. Tell them how you want it done. How well they do it depends on how good they are.

![Delegation](docs/screenshots/delegation.png)

## The world

Fourteen territories, each with its own taste in wrestling, its own market and its own local scene. Run good shows somewhere and your name grows there; run too many and you wear the crowd out.

![The world map](docs/screenshots/world_map.png)

- **Rival promotions** run full rosters and weekly TV, crown their own champions and tell their own stories. Their wrestlers can be overworked, forgotten or fed up, and the unhappy ones leave. They fight you in the ratings, bid for the talent you want, and court your unhappy stars.
- **Free agency** covers thousands of wrestlers worldwide, with scouts, tryout camps, a shortlist and work visas.

![Rival promotions](docs/screenshots/rivals_promotions.png)

![Free agency](docs/screenshots/free_agency.png)

## The business

![Finances](docs/screenshots/finances.png)

Tickets, TV rights, pay-per-view, sponsors and merchandise come in. Wages, venues, production and travel go out. You can negotiate TV and sponsor deals, set budgets, launch merchandise lines, take out loans, build your own arena or start a streaming service. Go too far into the red and it ends in administration.

Over it all sits the **board**, with objectives, limits on your roster and a view on whether you should keep your job.

![The boardroom](docs/screenshots/boardroom.png)

## Fans and media

Your audience isn't one crowd. Hardcore fans, casual viewers, families and online fans want different things, and each buys tickets and merchandise according to how you treat them.

![The fanbase](docs/screenshots/fanbase.png)

Dirt sheets print news and rumours about you, fans argue online after every show, and a wrestler with a phone can cause you a problem by morning.

![Fan feed](docs/screenshots/fan_feed.png)

## Mods and databases

A database is a folder of JSON files that can replace the promotions, titles, wrestlers, staff, storylines, rivals, moves, TV networks and venues. Use as few or as many as you like.

One is included in [`mods/Real World 2026`](mods/Real%20World%202026): 20 real promotions with their titles, shows and networks, plus 41 real venues. It contains **no real wrestlers**; every roster is generated.

To install one, copy its folder to:

```
%APPDATA%\Godot\app_userdata\Wrestling Manager\databases\
```

It then appears at the start of a new game.

## Running it

There's no public download yet. To run it from source:

1. Install [Godot 4.7](https://godotengine.org/download) (the standard version, not .NET).
2. Clone or download this repository.
3. In Godot, choose **Import** and pick `project.godot`.
4. Press **F5**.

The interface is designed for 2560x1440 and scales to your window. There are dark, light and colour-blind safe themes in Settings.

| Key | What it does |
|---|---|
| `F5` / `F9` | Quick save / quick load |
| `Alt` + `Left` / `Right` | Back / forward |
| Arrow keys on a profile | Previous / next wrestler |

## How the project is built

About 86,000 lines of GDScript, with almost everything drawn from code.

| Folder | What's in it |
|---|---|
| `autoloads/` | `GameState` (the live game and the daily sim), `UIManager` (moving between screens), sound |
| `simulation/` | The rules: matches, storylines, contracts, finances, rivals and the rest |
| `data/` | What gets saved: wrestlers, titles, shows, staff, the save format |
| `ui/` | Screens, pop-ups and the shared theme |
| `mods/` | The included database |
| `tools/` | The small web service behind the in-game bug report form |
| `docs/` | Design notes and roadmap |

If you're reading the code, start with [`docs/onboarding.md`](docs/onboarding.md), then the [architecture index](docs/architecture/INDEX.md) and [data model index](docs/data_models/INDEX.md).

## Status and roadmap

**Alpha 0.7.** The game is playable and every screen is in place. Expect rough edges, and keep more than one save.

Still to come, among other things:

- Job offers from other promotions after you're sacked
- More contract clauses, and trades proposed by rivals
- Deeper rivals, with their own brands and wider storylines
- Music and proper wrestler portraits
- More balancing from real play

The full list is in [`docs/ROADMAP.md`](docs/ROADMAP.md).

## Credits

Designed, built and written by RainFire. Map outlines from [Natural Earth](https://www.naturalearthdata.com/) (public domain).

The game's own promotions, wrestlers and venues are fictional. The optional Real World 2026 database refers to real companies, which are not affiliated with this project and don't endorse it.
