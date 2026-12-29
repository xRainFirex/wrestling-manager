# Architecture: Running and verifying the game (moved from CLAUDE.md on 2026-10-18)

- Godot 4.7.2 is installed in `C:\Program Files\Godot\` (since 2026-10-12; the old `Downloads` copy is gone): `Godot.exe` (windowed)
  and `Godot_console.exe` (the console wrapper - it runs the exe of its own name without `_console`, and prints output). Launchers:
  `./godot.bat --path .` and `./godotconsole.bat --path .`. Useful flags: `--headless` (no window/audio), `-d` (debug, stack traces),
  `--quit` (exit after the first frame).
  - From PowerShell: `& "C:\Program Files\Godot\Godot_console.exe" --path . --headless ... *> <file>`; for parallel runs
    `Start-Process -FilePath "C:\Program Files\Godot\Godot_console.exe" -ArgumentList "..." -RedirectStandardOutput <file>
    -RedirectStandardError <file> -NoNewWindow -PassThru` and `Wait-Process`.
- **The Godot MCP server** (`mcp__godot__*`) is connected: `get_godot_version`, `get_project_info`, `run_project` (optionally with a
  `scene`, run in debug mode with a window) and `get_debug_output` / `stop_project`. Use it to run the game or a test scene in a real
  window (e.g. a full pass over every screen). It can't click or take screenshots, so drive the game from the scene's own script. It
  drops a run's output once the process exits, so a test scene should also write its report to a file in the scratchpad as it goes.
  For long headless batches (stress tests, many runs in parallel) `Start-Process` as above is still the better tool.
- After adding or renaming a `class_name`, first run with `--headless --editor --quit` so the global class cache is rescanned; otherwise other scripts can't see the new class. (In the editor the user does Project → Reload Current Project.)
- **Parse-checking everything:** `--script` mode does not register autoloads, so every script that uses `GameState`/`UIManager` fails there. Instead, make a throwaway scene (e.g. `_check_all.tscn` + `.gd` in the project root) whose `_ready()` `load()`s each `.gd` and reports failures, and for smoke tests starts a new game and calls `GameState.advance_day()` in a loop. Run it with `--headless -d --quit-after N path/to/_check_all.tscn`, then **delete the temp files** (and any `.uid`) afterwards.
  Minimal scene file: `[gd_scene format=3]`, an `ext_resource` for the script, one `Node` with `script = ExtResource("1")`.
- **Don't pass `-d` to a scene that might error while unattended:** in debug mode a script error breaks into the debugger, which in
  headless mode prints the same stack frame forever (hundreds of KB of output, never exits). Use `--quit-after N` and/or leave `-d` off
  once the scene parses. Never kill every `Godot*` process to stop a stuck run - the user's editor may be one of them; stop the one PID.
- Pass your own arguments after `--` (read with `OS.get_cmdline_user_args()`), e.g. `... res://_stress.tscn -- --tier=global --days=1080`.
  Redirect output to a file in the scratchpad (`-RedirectStandardOutput`, see above) and filter it, since engine warnings are noisy.
  Independent runs can go in parallel via `Start-Process`, but **no more than about 4 at a time**: 18 at once (36 processes with the
  console wrappers) crashed Godot and other programs on the user's PC on 2026-10-12. Queue the rest, and ask before a batch over ~30 min.
- **Multi-year stress tests** (see the two "three-year stress test" entries in ROADMAP_ARCHIVE.md) use a throwaway scene that plays a preset
  (`PromotionPresets.get_presets()` since phase 94: 0 GWA Global, 1 MWE Global brand-split, 2 ACW National, 3 NPW National, 4 PRPW
  and 5 ICH Regional, 6 UWA Independent) by calling `GameState.advance_day()` and, on show
  days, booking the card (`MatchTypes.make` / `validate`, `CardFlow.place_at_end`, `Storylines.get_card_suggestions` +
  `apply_card_suggestion`, trimming to `Shows.get_timing`) and running it through a real `event_detail_screen` instance's `_run_show`.
  1,080 days takes about a minute per tier. A careless test booker (overlong cards, thin brands) skews the balance numbers badly, so
  check the timing stats before blaming the game.
- Warnings about older code (e.g. a local named `log`, integer division) are pre-existing; only new errors matter.
- There is **no `test/` folder** in this working copy (the `phNN` tests the docs mention don't exist here). Since phase 72, phases have been verified with throwaway scenes as above, and their ROADMAP entries describe what the scene checked. Report what you actually ran; if you couldn't run it, say so rather than claiming verification.
- The user runs the game from the Godot editor (main scene `main_layout`).
