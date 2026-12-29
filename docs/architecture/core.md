# Architecture: Core: app shell, navigation, theming, screen pattern, popups, calendar, file layout

## App shell

`main_layout.tscn` / `main_layout.gd` is the **Main Scene** and never reloads.
On launch it shows the **start screen** (below) as a full-window overlay on top
of the shell; nothing is shown in the shell itself until a game exists.
Structure:

```
MainLayout (Control, Full Rect)
├── Background (ColorRect, Full Rect)      <- must be FIRST child (renders behind everything)
└── RootVBox (VBoxContainer, Full Rect)
    ├── TopBarPanel (PanelContainer)
    │   └── TopBar (HBoxContainer; panel is 96px tall)
    │       ├── (identity block — added by script: promotion-colour bar, the booker's PortraitView avatar, promotion name over "BOOKER - NAME"; filled by _refresh_identity())
    │       ├── LeftSpacer / SearchLineEdit / RightSpacer  (two expand-spacers center the search box)
    │       ├── (gear Button — added by script, phase 59: "⚙", opens SettingsPopup in one click; sits just left of the hamburger)
    │       ├── HamburgerMenu (MenuButton) — New Game (confirm popup) / Save / Quick Save / Load Game (slot-picker popup) / Main Menu (the start screen, with Resume) / Settings (→ SettingsPopup) / Report a Bug (→ BugReportPopup) / About... (→ AboutPopup, phase 59)
    │       ├── DateLabel (Label, fixed width 170px, two-line "1 January\n2026")
    │       └── SimButton (Button, "PrimaryButton" gold pill, fixed width 230px)
    └── BodyHBox (HBoxContainer, Vertical: Expand)
        ├── SidebarPanel (PanelContainer, width 290 set by script)
        │   └── Sidebar (ScrollContainer)
        │       └── SidebarList (VBoxContainer)  <- populated entirely by script, see NAV_GROUPS
        └── ContentArea (MarginContainer, Horizontal: Expand)  <- screens get instanced here
```

Sidebar buttons are **generated from `NAV_GROUPS`** in `main_layout.gd`
(grouped with section labels + `HSeparator`s), not hand-placed — adding a
new section means adding one line to that array, nothing else. Each button
uses `toggle_mode = true` + a shared `ButtonGroup` so only the active
section stays visually highlighted (radio-button behavior, for free).

**Top-bar navigation (after phase 89, the default)**: Settings `nav_style` picks the top bar (`Settings.NAV_TOP_BAR`) or the sidebar
(`NAV_SIDEBAR`, kept as an option for now); `_apply_nav_style` swaps them at once on `UIManager.navigation_style_changed`. Both are drawn
from `NAV_GROUPS`. (Reworked from the user's feedback.) The top bar keeps its own row, the search header across almost all of it, and a
**navigation strip** (`_nav_strip`, `UITheme.NAV_STRIP_HEIGHT` 54, inserted into RootVBox under TopBarPanel; the top bar switches to
"TopBarPanelJoined" - no bottom line - and RootVBox's separation to 0 so the two read as one) holds eight **equal-width square
sections** (`_as_strip_section`: EXPAND_FILL + clip_text; UITheme "NavStripButton" / "NavStripActive" - a divider on the right, the
current page's section gold with a gold underline): the `TOP_PINNED` Home, Inbox (with its unread count) and Events, a section per
titled group (`_group_menus`), and last your name (`_name_menu`: My Profile, Save / Quick Save / Load / New Game, Settings / Report a
Bug / About, Quit to Main Menu / Desktop - the hamburger's items, so the ☰ is hidden). A menu section opens a **drawer**: its PopupMenu, styled by
`UITheme.style_drawer` (square, no top edge, `NAV_DRAWER_BG` - the same colour as the open section's "pressed" box - side and bottom
borders, a soft shadow, roomy rows with a gold bar on hover), hanging from the section's bottom-left (MenuButton's placement) and widened
to the section's width once it shows (`_widen_drawer`; the popup window is larger than the drawer by `UITheme.drawer_shadow_insets`).
`switch_on_hover` moves between open drawers like a menu bar. `_fill_group_menu` refills a drawer on `about_to_popup` with a gold dot
(`_make_dot`) beside the current page (clear dots keep the text aligned) and `_nav_item_note` counts - "Medical (2 injured)",
"Storylines (3 active)". `_highlight_top_nav` lights the page's section; a page that isn't a menu item keeps the last one lit. With the
sidebar hidden ContentArea runs the full width (screens start at x 40 instead of 330), 54px shorter for the strip.

**Sidebar density (phase 59)**: the spacing comes from `UITheme`'s `NAV_*` constants - `NAV_PAD_V` (7px above and below a button's
text, was 12), `NAV_PAD_H` (22), `NAV_SEPARATION` (2px between rows, was 4), `NAV_SECTION_TOP` (4px above a group caption, was 6) and
`SIDEBAR_PAD_V` (the sidebar panel's own top/bottom padding, 10, was 14). That puts all 24 items in six groups (Finances and Development
included) at roughly 1,180px - inside a 1440-high canvas under the 96px top bar at the default interface size, so the sidebar doesn't
scroll. The `Sidebar` ScrollContainer stays, for a larger interface size.

**Display modes (phase 59)**: `Settings.apply` sets the window (windowed or fullscreen) and the root's content scaling: always
`CONTENT_SCALE_MODE_CANVAS_ITEMS` at `Settings.BASE_SIZE` (2560x1440), aspect `EXPAND`, and `content_scale_factor` = the interface size.
The phase 59 "Fullscreen 2560x1440 (2K)" mode (aspect `KEEP`, letterboxed) was later removed at the user's request; a settings file that
still names it loads as Fullscreen (`Settings.FULLSCREEN_2K` is kept only for that).

**Quitting**: the hamburger menu ends with "Quit to Main Menu" (the start screen as an overlay - the game stays loaded, so Resume works)
and "Quit to Desktop" (`MainLayout._confirm_quit_to_desktop`: with a game running, Quick Save and Quit / Quit Without Saving / Cancel).

**About (phase 59)**: `ui/about_popup.gd` (`AboutPopup extends OverlayPanel`) - developed by RainFire, inspired by Football Manager and
Extreme Warfare Revenge, shoutouts to Adam Ryland, the Collyer brothers and Miles Jacobson, the save format and Godot version - and
**Send a Message**, which swaps it for `ui/feedback_popup.gd` (`FeedbackPopup extends OverlayPanel`): optional name, a topic, the message,
posted as one Discord embed through its own webhook (`FeedbackPopup.DISCORD_WEBHOOK_URL`) with an `HTTPRequest`, mentions switched off;
if sending fails the message goes to the clipboard - the same pattern as `BugReportPopup`.

## Start screen (`ui/screens/start_screen.tscn/.gd`)

A **full-window overlay**, not a separate Main Scene: `MainLayout.show_start_screen("menu" | "new_game")`
instances it as the last child of `MainLayout` (so it draws over the whole
shell) and `_close_start_screen()` frees it. This was chosen over making it the
Main Scene and calling `change_scene_to_file()` because it needs no Project
Settings change, and the hamburger menu can bring the start screen back
mid-game (with a **Resume Game** button) without losing the running game.

- **Main menu** — Resume Game (if `GameState.game_active`) or Continue (the
  newest save, via `SaveManager.get_latest_slot()`), New Game, Load Game (a
  `SaveLoadPopup`), Quit.
- **New Game wizard**, three steps built by `_build_wizard_view()` (title +
  step indicator, content in a card, Back/Next): (1) **Profile** — first/last
  name (+ Random), date of birth (day/month/year → live age), nationality,
  8 drawn avatars + "Upload Your Own Image…" (native `FileDialog`;
  `load_portrait_from_file()` does the work and is testable); (2) **Promotion**
  — a `SegButton` toggle between *Take Over an Existing Promotion* (cards for
  the five `PromotionPresets`) and *Create a New Promotion* (name, style, roster
  size, colour swatches, live monogram); (3) **Ready to Go?** summary, then
  `GameState.start_new_game(profile, promotion)`. Starting while a game is
  running asks for confirmation first.
- **How it ends** — the screen never closes itself on start/load. `GameState`
  emits `game_state_replaced`, and `MainLayout._on_game_state_replaced()` closes
  the overlay, refreshes the top-bar identity and date, and shows Home. The
  same path handles hamburger Load Game and Continue.
- **Clickable cards** — a `PanelContainer` card that acts as a button: connect
  its `gui_input`, `.bind(index)` the choice, and call
  `UITheme.ignore_mouse(child)` on its children so clicks reach the card (a
  badge inside is a `PanelContainer` and would otherwise swallow the click).
  Selected cards use the `CardSelected` panel variation.
- **`PortraitView`** (`ui/portrait_view.gd`, `class_name`) — a round avatar
  drawn in code (`_draw()`): one of eight coloured head-and-shoulders
  silhouettes, or the player's uploaded image clipped to a circle; gold ring
  when `selected`. Used on the profile step, the confirm step and the top bar.

`ContentArea` is a **`MarginContainer`** (margins set in `_apply_theme()`), so
every screen gets consistent padding for free and fills the space inside it —
screens don't need their own outer margins.

## Navigation: `UIManager` autoload

Screens are **not** swapped with `get_tree().change_scene_to_file()`.
Instead, `UIManager` (autoload, `ui_manager.gd`) holds a reference to
`ContentArea` and swaps its children. Navigation is **browser-style**: every move to a new
screen pushes the one you leave onto a back stack, and Back / Forward walk it.

- `UIManager.show_section(scene_path)` and `UIManager.show_screen(scene_path)` — both do the
  same thing now (a sidebar item and a drill-in are both pages in the history): clear
  `ContentArea`, instance the scene, push the outgoing page onto `history_back`, clear
  `history_forward`, emit `screen_changed(scene_path)`. Opening the page you are already on
  (same scene, same selection) just refreshes it without adding an entry.
- **History entries remember WHAT was open, not just the scene**: `{"path", "label", "state"}`
  where `state` holds the selected wrestler / title / show / staff member / group / storyline
  and the screen's current tab. `go_back()` / `go_forward()` restore the selection
  (`GameState.selected_*`) and tab before re-instancing the screen, so Back from one
  wrestler's profile to the previous wrestler's works. **Set `GameState.selected_*` BEFORE
  calling `show_screen()`** (the entry is captured when the screen opens). A screen that shows a
  different object must call `show_screen()` again (not rebuild itself in place) to be a
  history page.
- `jump(back, steps)` moves several pages at once (the pages in between are kept on the
  opposite stack); `get_history_menu(back, count)` gives the last pages' labels for the menu;
  `can_go_back()` / `can_go_forward()`; `clear_history()` (used when a new game starts or a
  save is loaded). At most `MAX_HISTORY` (50) entries are kept each way, and entries whose
  page no longer exists (a deleted title or show, a removed staff member) are skipped
  (`_purge_invalid`). Emits `history_changed`.
- **Tabs**: `get_tab(scene_path, default)` / `set_tab(scene_path, name)` keep the tab each tabbed
  screen last showed (in `screen_tabs`, not saved), and each history entry records the tab.
- `UIManager.show_coming_soon(section_name)` — placeholder for any sidebar item with an empty
  `scene` path in `NAV_GROUPS` (there are none left).
- `UIManager.show_toast(message, is_error := false)` — a brief non-blocking
  message ("Game saved to Slot 2") that floats at the bottom of the window and
  fades out; only one is shown at a time. Any script can call it.
- `UIManager.request_topbar_refresh()` — emits `topbar_refresh_requested`.
  Call this from any screen that mutates data the top bar cares about
  (e.g. `GameState.events`) **without navigating away** — navigation alone
  triggers `screen_changed`, but staying on the same screen doesn't.

`main_layout.gd` builds two buttons next to the booker identity block: **`<` Back** and **`>`
Forward**, enabled from `UIManager.can_go_back()` / `can_go_forward()` (it listens to
`history_changed`). **Right-click** either one for a `PopupMenu` of the last ten pages in that
direction (`_on_history_button_input` -> `UIManager.jump`). Alt+Left / Alt+Right and the mouse's
side buttons do the same. On `screen_changed` the sidebar item for the page is lit
(`_nav_buttons`), so going Back onto a section keeps the sidebar honest, and on a new game the
history is cleared.

The big top-right button is now always the **sim button**: `_find_show_scheduled_today()` checks
`GameState.events` for a non-completed, non-cancelled show scheduled for today. If found it reads
`"Go to Show"` and jumps to that show's detail page; otherwise it's `"Sim to Next Day"` and calls
`GameState.advance_day()`. (The old "< Back" mode and the `DETAIL_SCREENS` list are gone: the
back button replaced them, so a new detail screen needs no registration.) "My Profile" is no longer
in the sidebar; the booker identity block opens it.
## Theming

**The flat restyle (after phase 103, from the user: "the pills look cheap and childish... too many rounded containers").** Square-cut,
Football Manager style. Every corner comes from `UITheme.RADIUS_PANEL` (4 - cards, panels, popups), `RADIUS_CONTROL` (3 - buttons,
fields, tabs) or `RADIUS_SMALL` (2 - tags, list rows, bars); Tree / ItemList / PopupMenu highlight rows are square (0). No pills:
`badge()` is a faint square tint with the text as written (no capitals, no letter-spacing, no outline); `ChipButton`, `link_chip` and
`toggle_chip` are square (a lit toggle shows a 2px bar of its colour along the bottom). One container layer: `CardAlt` and `CardRow`
have no border, so a box inside a card is a lighter fill, not a second frame. Lists prefer a coloured EDGE BAR plus coloured text to a
tag (Home's Latest News and Needs Your Attention). Screens building their own styleboxes use the RADIUS_* tokens, never a literal radius.

**Swappable themes (after phase 103, step 2 of the look-and-feel plan).** UITheme's colours are `static var`s filled from `PALETTE_DARK`
plus the chosen theme's overrides in `THEMES` ("Dark", "Dark (colour-blind safe)" - good-to-bad runs blue -> yellow -> orange, the
women's division reddish purple) by `apply_palette(name)`. Settings "theme" picks it; MainLayout._apply_theme applies it before
`build_theme()`. Changing it in the Settings popup emits `UIManager.theme_changed`: MainLayout sets `UIManager.rebuild_pending` and
`reload_current_scene()`s, and the new MainLayout skips the start screen and calls `UIManager.reopen_current()` (GameState and the
history are autoloads, so nothing is lost). **Gotcha: a colour can no longer go in a `const`** ("isn't a constant expression"): the
per-screen colour tables (TYPE_COLORS, INBOX_COLORS, Finances.CHART_SERIES, StaffPickerModal.ROLE_COLORS, Inbox.REF_COLORS... 21 of
them) are `static var X: Dictionary:` with a `get: return {...}` getter, so they are rebuilt from the current palette on every read.
Text size is the existing "Interface size" (ui_scale), which scales text with everything else - a text-only size would clip fixed columns.

**Light themes (step 3).** `THEMES` values are now LISTS of layers over PALETTE_DARK: "Light" = [PALETTE_LIGHT], "Light (colour-blind
safe)" = [PALETTE_LIGHT, CB_ON_LIGHT] (CB_ON_DARK for the dark one). In the light palette gold splits by job: GOLD (buttons, accents),
GOLD_LIGHT (gold TEXT - darker still) and GOLD_DARK (selection fills, hover edges - pale). build_theme's old literals are palette colours
too (BG_HOVER, GOLD_PRESSED, GOLD_MUTED_TEXT, DANGER_EDGE / HOVER / PRESSED / TEXT_HOVER, LINK_HOVER, START_GLOW). Rules for new code:
coloured text that should stand out uses `UITheme.toward_text(color, amount)` (lighter on dark, darker on light) - never `.lightened()`,
which fades on a light page; a colour from DATA (a news outlet's, a rival's or brand's) shown as text goes through `UITheme.readable()`
(deepened on light). `UITheme.is_light()` for anything else that must know. The top bar's gear is drawn (MainLayout.GearGlyph): the "⚙"
character came from Windows' colour emoji font and ignored the theme.

**The wrestler profile rebuilt (step 4).** `wrestler_detail_screen.gd`: `_build_header` is a compact Card - a 150px portrait, the name
block (H1 name, real name, nickname, tags, gimmick and nationality), a hairline, then `_build_fact_grid` (5 columns of `_fact_cell` /
`_rating_cell`, every cell SIZE_EXPAND_FILL so they share the width) in three themed rows: standing (ability and potential - bands for
the fogged -, popularity, W-L-D record, personality with its description as the tooltip), body (age, division and weight class, height /
weight, hair via `_hair_text`, home region), business (yours: wage, contract end, contract type, time with you, brand drop-down on a
split; retired: when and why; a rival's: employer; a free agent: "Nobody - a free agent"). Previous / Next and the outsider actions sit
in the folder strip's "trailing" box. There is no Attributes & Styles tab any more: the Overview opens with `_build_attributes_section`
- fixed COMPACT_BAR_WIDTH bars, columns only as wide as their rows (`_add_group_heading`: caption + 2px rule, so a group's rule ends
with its numbers), Character stacked under Styles, Mental split over two columns, fog masking for the not-fully-scouted - and, for one of
yours, a hairline and `_build_status_block` (Popularity / Morale / Condition / Momentum and the body chart) filling the freed right side.
Beneath it, three columns: Moves + Title History | Recent Matches (`_build_recent_matches_card` - from completed shows' matches with a
"rating", newest first, RECENT_MATCHES_SHOWN) | Affiliations + Closest Bonds (`_build_bonds_summary`); for someone not yours, where they
are + Scouting | Deal + Moves | Recent Matches + Affiliations. The "All relationships" link goes through `_jump_to_tab`.

**Headings and the Contract tab (after step 4).** No more letter-spaced capitals: `UITheme.caption()` keeps its text as written in the
"Caption" variation (heading font, SIZE_SMALL, TEXT_DIM - a small label over a value); a card's title is `UITheme.section_title()`
("SectionTitle": heading font, SIZE_BODY + 1, TEXT), which `titled_card` uses; Tree column titles use the heading font and screens pass
them as written (the `.to_upper()` calls are gone from 18 screens). `caption_font()` (letter-spaced) is left only for the start screen's
"MANAGER" wordmark. The profile's Contract & Promises tab is three cards - The Deal (terms, worth, Negotiate / Loan / Trade),
How They Feel (`_build_feelings_card`) and Promises (`_build_promises_card`, status + text, or a note when there are none).

There is **no `.tres` Theme resource**. Everything about the look lives in
one script, **`ui/ui_theme.gd`** (`class_name UITheme`, all `static`):

- **Palette** — named `Color` constants: backgrounds (`BG_APP` darkest →
  `BG_PANEL` → `BG_CARD` → `BG_CARD_ALT`), table rows (`BG_ROW_STRIPE` for the
  odd rows of a striped table, `BG_ROW_OWN` for your own promotion's row),
  `BORDER`, the gold family (`GOLD`/`GOLD_LIGHT`/`GOLD_DARK`), text
  (`TEXT`/`TEXT_DIM`/`TEXT_MUTED`), and semantic colours (`TEAL`, `GREEN`,
  `LIME`, `YELLOW`, `ORANGE`, `RED`, `BLUE`, `PURPLE`, `PINK` - the women's
  division). **Never hard-code `Color("#...")` in a screen — add/use a
  constant here.** Gold is the brand accent; the other colours carry meaning
  (Face = blue, Heel = red, Tweener = purple; stat tiers go red → orange →
  yellow → lime → green → teal via `UITheme.stat_color(value)`).
- **Type scale** — `SIZE_DISPLAY 46` / `H1 34` / `H2 26` / `H3 21` / `BODY 19` /
  `SMALL 16` / `CAPTION 15` (the game's base resolution is 2560×1440).
- **Fonts** — `SystemFont`s (installed on the player's machine, nothing
  bundled): `body_font()` (Segoe UI), `heading_font()` (Bahnschrift,
  emboldened — names, titles, numbers) and `caption_font()` (heading font with
  letter-spacing, for small ALL-CAPS labels). Each tries a list of names and
  falls back to Godot's built-in font.
- **`build_theme()`** — builds the `Theme`; `main_layout.gd` calls it once and
  sets `self.theme` on the `MainLayout` root, so it cascades to every screen
  and popup. Styles `Label`, `Button`, `OptionButton`, `MenuButton`,
  `LinkButton`, `CheckBox`, `LineEdit` (and so `SpinBox`), `PanelContainer`,
  `PopupPanel`, `PopupMenu` (dropdown lists), `Tree`, scroll bars, `HSeparator`
  and `ProgressBar`.

**Theme type variations** are named styles registered on the theme (Godot's
mechanism for "a Button, but styled differently"). A node opts in with
`node.theme_type_variation = "Name"`:

| Node type | Variations |
|---|---|
| `Label` | `Wordmark` (start-screen title), `Display`, `H1`, `H2`, `H3`, `Caption`, `Badge`, `Dim`, `Small`, `Gold`, `Stars` |
| `Button` | `PrimaryButton` (gold pill — one main action per screen), `DangerButton` (red outline — destructive), `NavButton` (sidebar), `BigPrimary` / `BigButton` (start menu), `SegButton` (toggle_mode "pick one" tabs, chosen = gold), `ChipButton` (small pills - `link_chip` / `toggle_chip`) |
| `PanelContainer` | `Card`, `CardAlt`, `CardSelected` (a chosen card, gold border), `Hero` (profile header, gold underline), `TopBarPanel`, `SidebarPanel` |

**Helpers** in `UITheme` return ready-made nodes so screens stay short:
`label(text, variation)`, `caption(text)`, `card(variation)`,
`titled_card(title)` + `card_body(card)`, `badge(text, colour)`,
`stat_bar(value, ...)`, `stat_tile(caption, value, colour)`,
`kv(label, value)`, `meta_gauge(caption, value, colour)` (phase 66 - `page_header` is gone), `plural(n, word)`,
`monogram(text, colour, size)` (a promotion's initials logo),
`tier_color(index)` / `pip_meter(level, colour)` (a row of five pills lit up
to a tier 0–4 — shows a confidence tier without exposing a number),
`ignore_mouse(node)` (make a subtree click-through),
`make_primary(button)`, `make_danger(button)`, plus `box(...)` for a rounded
`StyleBoxFlat`. Later additions: `tab_bar`, `locked_page` / `rebuild_frame` / `scroll_frame`,
`fill` / `fill_tree` / `fill_chain`, `scroll_body` (see the phase 16-18 sections), `link_chip` /
`toggle_chip`, `money` / `money_short` / `number`, `disposition_color`, `storyline_color`,
`grade_color`. **Use these instead of building one-off styles.** (This
replaced the old gold-pill helper that was copy-pasted into five files.)

Screens are laid out as **cards**: a `Hero` card header, then `Card`s in
`HBoxContainer` rows with `size_flags_horizontal = SIZE_EXPAND_FILL` (use
`size_flags_stretch_ratio` for uneven widths).

## Tabbed screens (Staff, Roster, Finances)

Content-heavy screens no longer scroll as one long page. The pattern:

```
XScreen (Control, Full Rect)
└── Page (VBoxContainer, Full Rect)     <- static: a tab bar, then the tab body (the heading is the top bar's - phase 66)
    ├── tab bar (UITheme.tab_bar)
    └── body    (VBoxContainer, expand-fill)   <- rebuilt by _show_tab(); tables scroll inside themselves
```

- `UITheme.tab_bar(names, selected, on_change)` returns a row of `SegButton` toggle buttons in a
  `ButtonGroup` (each `pressed` is `.bind`-ed with its own tab name). `UITheme.fill(control)` sets
  both size flags to expand-fill.
- Screens keep `_tab`, read it with `UIManager.get_tab(scene_file_path, default)` in `_ready()` and
  save it with `UIManager.set_tab(...)` when a tab is chosen. **Switching a tab rebuilds only the
  tab body** (`_show_tab()`), never the scene. Tables are `Tree`s with `SIZE_EXPAND_FILL` and a small
  `custom_minimum_size` (never sized to their rows), so they fill the space and scroll inside
  themselves. A tab made of cards goes in a `ScrollContainer` (`_scroll_body()` in Finances).
- The Roster screen keeps its scene (`VBoxContainer/WrestlerTree`); its tabs (Overview, Contracts,
  Condition, Character, Career) just change which columns the one `Tree` shows: `COLUMN_SETS` lists the
  keys per tab, `COLUMN_INFO` gives each key's title and width, and `_set_cell(item, col, key, w)` fills a
  cell. Add a column by adding a key to both and a `match` branch.

## Screen pattern
Every list screen (`roster_screen`, `titles_screen`, `events_screen`) uses
the same shape: its title and subtitle go to the top bar (`UIManager.set_context` - since phase 66 there is no
in-page header; the primary action button sits at the right of the tab / action strip), then a `Tree` control (not `GridContainer` — `Tree` gives
user-resizable columns for free via `set_column_expand(i, false)` +
`column_titles_visible = true`), populated by clearing + rebuilding
`TreeItem`s in a `_populate_*()` function, with `item.set_metadata(0, obj)`
to stash the actual data object on each row for retrieval on selection.
Cells are coloured with `item.set_custom_color()` / `set_custom_font()` using
`UITheme` colours; the **last column has `set_column_expand(..., true)`** so
the table always fills the width.

(Since phases 16-18 most list screens build their header through a locked frame -
`UITheme.locked_page` / `rebuild_frame` / `scroll_frame`, which sets the top-bar context. `roster_screen` and
`events_screen` still keep their original `VBoxContainer` + `Tree` scenes, and set their context directly.)

Every detail/profile screen (`wrestler_detail_screen`, `title_detail_screen`,
`event_detail_screen`, the storyline / group / staff detail pages) and `home_screen` now has
this scene (phases 16-18 and, for the event page, 32):

```
XDetailScreen (Control, Full Rect)
└── Page (VBoxContainer, Full Rect)   <- entirely rebuilt by the build function
```

The build function (`_build_profile()` / `_build_screen()` ...) calls `UITheme.locked_page` /
`rebuild_frame` (tabbed, e.g. the wrestler profile) or `scroll_frame` (one scrolling column,
kept in a `content` variable) and then rebuilds every section from scratch by calling small
`_build_*()` helper functions that each return a `Control`. Nothing is hand-placed in the
editor beyond the `Page` node. (Before phase 16 these screens were a
`ScrollContainer/ContentVBox` pair; some comments and phase notes still call the column
"ContentVBox".)

## Popups

There are two kinds. The **booking and picker overlays** - `MatchBuilderPopup`,
`SegmentPopup`, `PostMatchPopup`, `StorylinePopup`, `WorkerPickerModal`, `BugReportPopup`,
`ModManagerPopup`, `SimProcessingModal` - extend **`OverlayPanel`** (a `Control` drawn over the
window, not an OS window; see phase 19). Everything else (edit forms, confirmations, the
contract / academy / free-agent / gimmick / incident popups ...) is a **`PopupPanel`**, built the
same way, in code:

```gdscript
var popup := PopupPanel.new()
add_child(popup)
popup.exclusive = true   # REQUIRED — see gotcha below
var vbox := VBoxContainer.new()
vbox.custom_minimum_size = Vector2(<width>, 0)
popup.add_child(vbox)
# ... add content to vbox ...
await get_tree().process_frame
var fit: Vector2 = vbox.get_combined_minimum_size()
popup.size = Vector2(fit.x + 48, fit.y + 44)   # + the popup style's margins (24px sides, 22px top/bottom)
popup.popup_centered(popup.size)
```

Popups containing an `autowrap` `Label` (the confirm dialogs) use the older
equivalent `popup.size = Vector2(<width>, int(vbox.size.y) + 40)`. Both work;
`get_combined_minimum_size()` is preferred for new popups. A popup whose
content height changes *after* opening (e.g. the Schedule Show popup
switching between calendar and weekly options) re-runs the sizing step when
that happens (see `fit_popup` in `events_screen.gd`), or — better — is built
so its height never changes (disable controls instead of hiding them, reserve
space for validation messages). No popup uses `reset_size()` any more.

A popup complex enough to have several views (a list, then an "are you
sure?" step) is its own class instead: `SaveLoadPopup` (`ui/save_load_popup.gd`,
`extends PopupPanel`) rebuilds its body for each view and re-fits after every
change. Create it with `SaveLoadPopup.new()`, `add_child()` it, then call
`open(SaveLoadPopup.Purpose.SAVE)` or `.LOAD`.

See the gotchas below for why it's built this exact way and not more
simply.

## Calendar system

`GameState` implements a simplified fictional calendar: **fixed 30-day
months**, 12 months/year, no leap years. `EPOCH_YEAR = 2026`. All date
arithmetic goes through an absolute day-count integer
(`get_total_days_elapsed()`, `get_total_days_from_date()`,
`get_date_from_total_days()`) rather than manipulating year/month/day
directly — this is what makes things like "schedule a show N weeks out" or
"how many days has this title been held" simple integer math instead of
calendar-edge-case handling.

Week-of-day support (`WEEKDAY_NAMES`, `get_weekday_name()`,
`get_next_weekday_total_days()`) treats `EPOCH_YEAR`/1/1 as a Monday, used
for weekly show series (`Shows.ensure_upcoming()`).

`advance_day()` also calls `Shows.daily_update()` right after the date changes: an episode of a weekly
show that was never run lapses (cancelled, with the usual penalties), the TV networks check their
deliveries (`Finances.check_tv_deliveries()`), and every active series is topped up to four upcoming
episodes.

`advance_day()` also restores condition for every wrestler each day
(`_recover_condition()`), and runs `_process_new_week()` every time a new week starts
(total days elapsed divisible by 7, i.e. every Monday): injured wrestlers
lose one `injury_weeks_remaining` (recovering at 0), and every wrestler's
`contract_weeks_remaining` drops by one (floor 0), after which `Contracts.weekly_update` warns
about deals running out and lets expired ones walk. On the 1st of each month `Lifecycle` runs birthdays
and retirements (see DATA_MODELS.md, "People over time").

## File layout

Screen scripts live next to their scenes in `ui/screens/` (including
`main_layout.gd`, `home_screen.gd`, `coming_soon_screen.gd`); popups, overlays,
charts and other code-built widgets (`OverlayPanel`, `WorkerPickerModal`,
`FinanceChart`, `PortraitView`, `ui_theme.gd` ...) are in `ui/` itself
(`ui/components/` exists but is empty). Data classes are
in `data/`, autoloads (`game_state.gd`, `ui_manager.gd`) in `autoloads/`, generators/engine
and all game rules in `simulation/`. Two data files are PascalCase (`TitleReign.gd`,
`WrestlingMove.gd`); the rest are snake_case (including `title.gd`). There is no
test folder in this working copy: the `phNN.gd` regression scripts mentioned in
the phase notes (`ph9.gd`, `ph18.gd`, `ph30.gd` ...) are not present. Class names are what code
references, so this doesn't matter in practice.
