# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

A wrestling promotion management sim (EWR/TEW-style simulation, Football Manager-style UI) in **Godot 4.7, GDScript only**. A git repo since 2026-12-29 (private,
`xrainfirex/wrestling-manager`): suggest a commit before and after each phase. `README.md` is its front page. The user is a Godot beginner: name the Godot concept (signal, autoload, `PopupPanel`...) when it first comes up.

**Core rule (don't relitigate):** match winners are chosen by the booker, never rolled. The sim judges *how good* a match was given the booked result (`MatchEngine.book(match_data, opts)`).

## Design docs (`docs/`)

`docs/architecture/` and `docs/data_models/` are split into per-area files of 5-50 KB, each folder with an `INDEX.md` listing every section and its file: **find the section in the index (or grep the folder) and read only that file.** `ROADMAP.md`, `ROADMAP_ARCHIVE.md` and `onboarding.md` are also in `docs/`; grep the roadmaps rather than reading them whole. ROADMAP.md holds only open work: active gaps, the recent phases' "Not built" notes, "Known inconsistencies" and open design questions. Finished phase history (phases 1-86) is in ROADMAP_ARCHIVE.md; move a phase's notes there once nothing in them is still open. Check `docs/architecture/godot_gotchas.md` before UI work.

Roadmap upkeep: when a later phase builds an item from an older "Not built from phase N" list, mark it with a "(since built: ...)" note rather than deleting it. Wrap entries at about 140 characters, one phase per entry, in both ROADMAP.md and ROADMAP_ARCHIVE.md.

**Before implementing a requested fix, grep for it first.** Task prompts are sometimes reused, so the work may already be done. If it is, say so and don't change anything.

## Running / verifying

**Read `docs/architecture/running.md` before running Godot** (exe paths, the Godot MCP server, parse-check and stress-test scenes,
flags). The rules that matter most:
- `C:\Program Files\Godot\Godot_console.exe --path . --headless ...`; redirect output to a scratchpad file and filter it.
- No `-d` on an unattended scene that might error (it loops forever). Never kill every `Godot*` process; stop the one PID.
- At most about 4 parallel Godot runs (more crashed the user's PC); ask before a batch over ~30 min.
- There is no `test/` folder; verify with throwaway scenes and delete them after. Report what you actually ran.

## Architecture (big picture)

- **Autoloads:** `GameState` (`autoloads/game_state.gd`) owns all live game data (roster, titles, events/shows, staff, brands, calendar) and `advance_day()`, the daily/weekly/monthly sim loop that calls into the simulation classes. `UIManager` swaps screens inside `MainLayout`'s `ContentArea` with browser-style back/forward history. Set `GameState.selected_*` **before** `UIManager.show_screen(path)`.
- **`simulation/`**: stateless `class_name` helpers with `static func`s (`MatchEngine`, `MatchTypes`, `Storylines`, `Contracts`, `Staff`, `Brands`, `Resistance`, `Tournaments`...). They read and mutate `GameState` directly and post to the `Inbox`. New game rules go here, not in the UI.
- **`data/`**: `Resource` classes (`Wrestler`, `Title`, `Show`, `StaffMember`...) plus `SaveGame` / `SaveManager`. A match is a plain `Dictionary` in `Show.matches` (keys like `sides`, `winner_side`, `stipulation`, `result`); new optional keys need no save change.
- **Saving:** `SaveGame.CURRENT_VERSION` (`data/save_game.gd`) is currently **38** (phase 74 bumped it). Saves are compressed binary `.res` files (`ResourceSaver.FLAG_COMPRESS` in `SaveManager`); an old `.tres` still loads and is deleted after the next save. Only bump the version when the saved schema really changes; a new `@export` with a default does not need a bump. Don't bump it unless the task asks. Task prompts sometimes name an older version (e.g. "keep SaveGame at 36/37"); leave the real value and mention the mismatch in the summary. Old saves can load with new fields empty, so derived data (e.g. staff career histories) is filled in lazily rather than migrated.
- **`ui/`**: screens in `ui/screens/*.tscn/.gd`; popups/modals in `ui/`. Booking UI: `match_builder_popup.gd`, `segment_popup.gd`, and the reusable `WorkerPickerModal` (the caller decides who is eligible). Modals extend `OverlayPanel`. Shows are run in `event_detail_screen.gd::_run_show`, which settles each match (titles, briefcases, hair, tournaments, storylines) in running order.
- **Full-page builders** (Book a Match, Segment Builder since phase 91, Group Builder since phase 92) are screens, not modals: the caller
  hands off with `UIManager.open_booking_page`, the page returns via `finish_booking_page`, and the caller collects it with
  `take_booking_result`. They share `RosterSelectorPanel` (filters, drag-and-drop, cached rows) and `WrestlerPreviewPanel` (hover profile).
- **Navigation:** `main_layout.gd` builds either the top bar (full-width search plus equal-width drop-down drawers, the default) or the
  legacy sidebar, chosen by `Settings.nav_style`; both are drawn from `NAV_GROUPS`, so add new screens there rather than to one nav.
- **Canvas:** the game renders on a fixed 2560x1440 canvas (`canvas_items` stretch, `expand` aspect in `project.godot`) scaled to the window, so popup and panel sizes (e.g. the 1100px Match Builder, the 1280x800 Worker Picker) are in canvas pixels.
- **Outside the game:** `tools/feedback_relay/` is the Cloudflare Worker the in-game bug and message forms post to. Change feedback delivery only through it; never put a webhook URL in the game. `builds/` holds exported `.exe`s (exports from before 2026-09-25 still contain the old Discord webhooks), and `saves/` is local save data. `mods/` (Godot-ignored via `.gdignore`) holds shipped databases such as `Real World 2026/`; the game reads them from `user://databases/` (`%APPDATA%\Godot\app_userdata\Wrestling Manager\databases\`), so copy a changed one there.
- **Brands:** on a branded show only that brand's wrestlers plus up to `Brands.MAX_GUESTS` guests may work; `Brands.check_card` enforces it when a match or segment is added.
- **Storylines** (`simulation/storylines.gd`, very large): each kind is data in `Storylines.KINDS` (people, roles, stages with flags such as
  `payoff`, `all_in`, `turn`, `segments`, `together`...). Matches feed them through `record_match_sides` (via `find_related_sides`),
  segments through `run_segment`; both end in `_register_beat`, which reads the stage flags. `GROUP_KINDS` keep two sides in
  `participants` split at `Storyline.split`. Who may be booked together is gated by `Relationships.get_refusal` (enemies refuse unless a
  storyline kind exempts them) and by intergender policy / worker boundaries in `MatchTypes.validate`, so a new kind whose payoff pits
  its people against each other must check both, or it can start and never finish.
- **Delegation** (`simulation/delegation.gd`, phases 117-118): any job (booking, running shows, training, medical, renewals, signings,
  scouting, deals...) can be handed to a named staff member, whose ability sets how well it's done; state and per-job instructions live in
  `StaffState.delegation`. Its `daily_update` runs after the rest of the day (booking last, so same-day TV deals get a card). Delegated
  shows run through a hidden `event_detail_screen` (`Delegation.run_todays_shows`, called from `main_layout`), so `_run_show` must
  never need a popup. The UI is the Staff screen's Delegation tab (`DelegationPanel`).
- **Rivals:** `Rivals` (`simulation/rivals.gd`) runs their shows, titles, TV and money; `RivalLife` (`simulation/rival_life.gd`, phase 120) their
  roster size, signings, bookers' fairness, morale and departures. Their wrestlers are in `GameState.other_wrestlers`, by `employer`.
- **New-game choices:** there is no difficulty setting any more; the player picks a starting budget (`Career.get_budget_value`) and a
  talent market size (`TalentMarket.WORLD_SIZES`, 1,000-6,000 workers, which drives sim speed and save size).
- **Screen layout:** screens are "locked frames" (`UITheme.rebuild_frame` / `locked_page`) that never scroll as a page; a `Tree` fills
  its space with `UITheme.fill_tree` / `fill_chain` and scrolls itself, and a long column of cards goes in `UITheme.scroll_body`.
  A row's `set_custom_bg_color` (table striping) paints over the Tree's own "selected" style, so a striped multi-select table has to
  repaint selected rows itself (see the Brands roster).

## Conventions

- **Colours and widgets go through `UITheme`** (`ui/ui_theme.gd`: palette constants, `label()`, `card()`, `badge()`, `locked_page`...). Never add `Color("#...")` in a screen; add a token to `UITheme` instead.
- Connect loop-built buttons with `.bind(x)` (house style). GDScript lambdas can't reassign captured locals, so mutate a captured `Array`/`Dictionary` in place instead.
- Modals extend `OverlayPanel` (`present(content)`, `close()`; Escape closes). Inbox posts must use one of `Inbox.CATEGORIES` (`simulation/inbox.gd`).
- `UITheme.plural` just appends "s", so write irregular plurals out by hand.
- Don't name locals `theme` or `show` in Control scripts (they shadow base members).
- GDScript traps that have bitten this codebase: a `sort_custom` comparator must not roll randomness (score first, then sort, or Godot
  errors "bad comparison function"); a typed array can't take `filter()`'s result directly (use `.assign(...)`); a match dict's format
  is under `"type"`, not `"format"`.
- Code comments are full-sentence `##` docs explaining the *why*, often citing the phase that added something; match that density.
- Edit source and doc files only with the Edit/Write tools. PowerShell `Get-Content`/`Set-Content` round trips have corrupted non-ASCII characters such as ★ and × before.
- When a task touches only certain files, don't scan the whole codebase; follow the call sites.

## Phase tasks

Work arrives as numbered "Phase N" prompts listing files to change. Numbers sometimes collide with an already-built phase (e.g. two
"phase 85"s): grep the ROADMAP, and if the number is taken by different work, build it as the next free number and say so. Spillover edits to other files are fine when strictly needed (name them in the summary). Every phase also updates the three docs: a "Phase N" section at the top of the newest `phases_*` file in `docs/architecture/` and in `docs/data_models/` (add it to that folder's `INDEX.md` too; start a new `phases_*` file once one passes ~50 KB), and a Phase N entry with its "Not built" notes in `ROADMAP.md` (bump the "Recent phases (87-N)" heading). The prompt usually ends "Just make the changes. Output a one-line summary.", so reply with exactly that.
