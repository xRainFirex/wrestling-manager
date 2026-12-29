# Architecture: Screens: per-screen notes

## Boardroom screen (`ui/screens/boardroom_screen.tscn/.gd`)

A dashboard rebuilt by `_build_boardroom()` into a locked frame (`UITheme.rebuild_frame`) with
three tabs since phase 18: **Board & Objectives** (a `Hero` card for **the board**: confidence
tier, trend, job-security badge, verdict, and the six objectives in a two-column grid),
**Stakeholders / Confidence** (a 3-column grid of cards for the other six stakeholders: tier word +
pip meter, long-term reputation tier, what they're saying, what they want, Rising/Steady/Falling
badge) and **Financial / Club Status** (the finance card, "State of the Promotion" and "Recent
Developments"). It reads everything through the `Boardroom` class
(`simulation/boardroom.gd`) and never shows a raw number. It is a sidebar
section (`NAV_GROUPS`), not a detail screen. Home has a "Board Confidence" tile.

## Staff screens (`ui/screens/staff_screen.tscn/.gd`, `staff_detail_screen.tscn/.gd`)

The Personnel → Staff sidebar section is a **tabbed screen** (see "Tabbed screens" below): a
header (with a one-line summary: places filled, payroll, morale, contracts ending), a tab bar
and a tab body. The tabs are the five groups from `Staff.ROLE_GROUPS` (In the Ring, Creative,
Talent Development, Support, Business) and **Job Market**. A group tab shows a row of compact
**department cards** (role, what it is doing for you via `Staff.describe_effect`, who works in it,
and a "Find candidates" button; the role's blurb is the card's tooltip), then two tables that
fill the rest of the page and scroll inside themselves: **Your Staff: <group>** and
**Available to Hire** (narrowed to one role after "Find candidates", with a "Show all" button; only
that table is rebuilt by `_refresh_candidates`). The Creative tab's **Head Booker** card shows
`VACANT_BOOKER` ("No Head Booker hired — ...") in place of "Vacant". Both the Available to Hire card and the
Job Market tab have an **"Offer a wrestler a backstage job"** row (`_build_roster_hire_row` ->
`_open_roster_hire`, a `PopupPanel` with a wrestler dropdown - retiring first, then oldest - and a role
dropdown defaulting to `Staff.get_best_role_for`; confirming calls `Staff.hire_from_roster` and opens the new
member's profile). The Job Market tab is the full candidate `Tree` (a
non-selectable **group heading row** per group, `_add_group_row`, and a "Best At" column from
`Staff.get_summary`, which wraps `StaffProfile.get_summary` for roles with their own keys) with a role filter `OptionButton` (`add_separator(group)` headings, item
*ids* are `ROLE_NAMES` index + 1, 0 = all; a change only rebuilds the table, `_refresh_market`),
beside a **Staff News** card whose feed scrolls inside it. Clicking a person sets
`GameState.selected_staff` and opens the **staff profile screen** (`UIManager.show_screen`).
**`staff_detail_screen`** is the FM-style profile: a hero (name, role and group badges,
"On your staff" / "Available to hire" / "Settling in", personality, age, nationality,
experience, ability stars), a Contract & Mood card, a "What They Bring" card (the role's
blurb, the department's current effect and plain-English notes from
`_profile_notes` - "knows technical best...", "better with youngsters...", "judges current
ability excellent..."), the four **attribute columns** (Coaching, Scouting, Mental,
Knowledge; each row a name, a `stat_bar` and a number, the ones the role is judged on
(`Staff.is_judged_on`) marked with a gold ★ and a tooltip from `StaffProfile.BLURBS`) and the actions: **Negotiate a contract**
with a candidate (hire) or an employee (renew) - both open a `ContractPopup` - or Release an
employee (a confirm popup that states the reputation damage). Ex-wrestlers on the market carry a gold
"Ex-wrestler: Former champion" badge and their career note replaces the nationality column. It works for both, checking
`Staff.get_staff().has(member)` / the market. (It replaces the old `StaffPopup`.) Managers are
assigned to a wrestler from the wrestler's profile (`_open_manager_editor`), not from here. A
Scout has a territory drop-down (phase 27), and an employed coach (`StaffMember.COACHING_ROLES`) has a
**One-on-One Coaching** card (phase 51, `_build_trainees`): the trainees with their bond word and an
Unassign button (`_on_unassign`), and **Assign Worker (1-on-1)**, disabled when full, opening
`_open_trainee_picker` (a `PopupPanel` of healthy roster wrestlers, most room to grow first; anyone
`Staff.check_assign_wrestler` refuses is greyed with the reason as tooltip; `_on_trainee_picked`).
`ROLE_COLORS` / `GROUP_COLORS` in `staff_screen.gd` hold the accent colours (the profile
screen `preload`s the script to reuse `ROLE_COLORS`) - add an entry when adding a role.
## Storylines screens (`storylines_screen`, `storyline_detail_screen`, `ui/storyline_popup.gd`, `ui/segment_popup.gd`)

The Creative → Storylines sidebar section is a locked tabbed page (`UITheme.locked_page`, since
phase 17; rebuilt by `_build_screen()`) with **New Storyline** in the actions: **Active Storylines**
(summary tiles - running / max, hottest, completed, writers' ideas - and a table that fills the body),
**Writers' Pitches** (each pitch a row with a Start button; `.bind(pitch)` gives each button its own
pitch), **Past Archives** (a table) and, since phase 50, **Schedule & Card Flow** (upcoming shows against
active feuds, and wrestler demands). A row opens the **detail screen** (`show_screen`, reads
`GameState.selected_storyline`): hero with the heat tier and pip meter, a
**Progress** card (stage-tracker badges: done green / current gold / future muted,
beats done, the stage's hint, counters), a **Who's Involved** card, **Wrap Up
Early** / **Drop Storyline** buttons (each opens a small confirm popup) and the
storyline's news feed. Heat is only ever shown as a tier (Cold … Red Hot).

`StorylinePopup` (New Storyline; an `OverlayPanel`) keeps every control present and only relabels /
disables them when the kind changes (Title Chase swaps the second participant for the
list of titles), so the popup never resizes after being sized; since phase 38 its participants are
slot cards that open `WorkerPickerModal`. **`SegmentPopup`** (also an `OverlayPanel`)
is opened from the event page's **Add Segment** button and appends to
`Show.segments`. On the **event page** (`event_detail_screen.gd`): segments sit in the *Running
Order* card with the matches (phase 20; originally a separate Storyline Segments card); unrun matches show a purple **Storyline**
badge when the pairing feeds one (and the Add Match popup hints "Feeds: …"); in
`_run_show` the segments run first (`Storylines.run_segment`), then each match
(`MatchEngine.book` → `Storylines.record_match_sides` and `Factions.record_match`); the returned note lines are
appended to the match result and drawn in purple (injury notes stay red). The
attendance bonus from hot storylines is calculated from the card *before* anything
runs and passed to `Finances.record_show(..., draw_bonus)`.

## Match builder, Tag Teams and Stables screens (`ui/match_builder_popup.gd`, `ui/faction_popup.gd`, `ui/screens/factions_screen`, `faction_detail_screen`)

**`MatchBuilderPopup`** (`class_name`, `extends OverlayPanel` since phase 19 - originally a `PopupPanel`) is opened by the event page's
**Add Match to Card** button and emits `built(match_data)`; the event page's
`_on_match_built` appends it (first checking whether a title match needs the title
vacating). It has a match-type dropdown (grouped with `OptionButton.add_separator`; the
item *ids* are indices into `MatchTypes.get_format_names()`, read with
`get_selected_id()`), a stipulation dropdown (refilled from `get_allowed_stips`), a
description with the effects, a **fixed-height `ScrollContainer`** whose contents are
rebuilt when the type changes (so the popup never resizes after being sized), a winner
dropdown, a title checkbox/dropdown (only titles the format can defend) and hints ("Feeds:
storyline...", "no storyline behind it", "used N times recently"). Team formats show
one card per side with a wrestler `OptionButton` per slot and a **Fill from** dropdown of
tag teams / stables that fit; crowd formats (Battle Royal ...) show an `ItemList` in
`SELECT_MULTI` mode. `_building` suppresses change signals while the form is refilled.
(The per-slot `OptionButton`s have since been replaced by `WorkerPickerModal` slots - see "Worker picker in booking, and phase 44-46 details".)

**`factions_screen.gd`** serves BOTH sidebar entries: `tag_teams_screen.tscn` and
`stables_screen.tscn` use the same script and set its `@export var mode` ("teams" /
"stables") in the scene file (`mode = "stables"` under the node) - one script, two
scenes, no duplicated code. It lists the groups in a `Tree`; a row opens
`faction_detail_screen` (members with Make leader / Remove, chemistry meter, record,
Rename / Add Member / Disband, news). `FactionPopup` (`ItemList` multi-select of the
wrestlers who can join, a name that is suggested from surnames until you type your
own) forms a group. The wrestler profile's Tag Team / Stable rows are `LinkButton`s to
the group's page.

## Inbox, Medical, Training, Development, Feuds, Settings and Search (UI)

Five more **sidebar screens**: `inbox_screen`, `medical_screen`, `training_screen`,
`development_screen`, `feuds_screen` (built on the old ContentVBox-rebuild pattern; since phase 18
they sit in locked frames - Medical, Training and Development tabbed, the others `scroll_frame`).
Notes on the parts that differ:
- **Inbox** keeps `_selected` and only restyles the clicked row and the reading pane
  (`_select_message` / `_restyle_row` since phase 33, when the list became cards) when you click a
  message, so the list doesn't jump; the category filter is a
  `ButtonGroup` of toggle buttons (each `.bind(category)`); the sidebar button's label is
  rewritten by `MainLayout._update_inbox_badge` whenever `GameState.inbox_changed` fires.
- **Medical** opens a small popup per wrestler (treatment buttons, each `.bind(...)`ing its
  option id, or a Rest toggle). **Training** has a table plus an editor card below it whose
  dropdowns (focus / intensity) are only rebuilt for the selected wrestler; `_preset_button`
  applies a focus/intensity to whoever a test lambda selects.
- **Development** rows open an **`AcademyPopup`** (`class_name`, `extends PopupPanel`): prospects
  get a Sign button and the scouts' potential guess, trainees get their training plan, Promote
  and Release. **Feuds** opens a rivalry popup with Start a Feud / View profile buttons.
- **Settings** is a `SettingsPopup` from the hamburger menu (each control calls
  `Settings.set_value`, which saves and applies immediately). `MainLayout` also handles the
  **F5 / F9** keys in `_unhandled_key_input` and the **top-bar search**: `_setup_search` wires the
  `LineEdit`'s `text_changed` / `text_submitted`; results are an `ItemList` inside a
  `PanelContainer` added to the layout last (so it draws over everything) and positioned under
  the box with `get_global_rect()`; it closes on selection, Escape, a screen change, or (after a
  0.25 s timer) losing focus - the timer stops a click on a result from closing it first.
- `UITheme` now styles `ItemList` (`_add_item_list_styles`), which the pick-lists use.
## Free Agency screen (`ui/screens/free_agency_screen.tscn/.gd`, `ui/free_agent_popup.gd`)

The Talent → Free Agency sidebar section, rebuilt by `_build_screen()` into a
`UITheme.scroll_frame` (a ContentVBox page before phase 18): header, five summary tiles (roster
x / cap, free agents, scouts, report accuracy, cash) and a **Talent Pool** card
with a sort dropdown (only the table is rebuilt by `_refresh_table()`). The table
is a `Tree`; a row opens a **`FreeAgentPopup`** (`class_name`, `extends PopupPanel`,
same sizing recipe as the other popups) showing the wrestler, the scouts' potential
estimate ("give or take N points" - since phase 42, what the Fog of War lets you see: "???", a band or exact), attribute bars, their relatives, how they feel about you and a
**Negotiate a contract** button (disabled with an explanation when the roster is full, you can't afford
the fee, or they refuse to talk). Only one popup can be open at a time, so the button hides the card
and emits `negotiate_requested(wrestler)`; the screen waits a frame and opens a `ContractPopup`
(`agreed` -> `_build_screen`). The popup deliberately
never shows a free agent's true potential (`FreeAgency.estimate_potential`) — and the
free agent's profile is *not* the wrestler detail screen, which shows true
potential. The reverse action lives on the wrestler detail screen: a red
**Release Wrestler** button at the bottom (`_build_release_row` /
`_confirm_release`) that confirms with the severance, an influence badge ("Star") and a
"Reputation damage: Low ... Severe" badge with the consequences listed (from
`Contracts.get_release_impact`), calls `FreeAgency.release`, then returns to the Roster. All rules are in
`simulation/free_agency.gd`.

## Contracts, requests, the alumni and the booker's profile (UI)

Rules are in `simulation/contracts.gd`, `promises.gd`, `requests.gd`, `lifecycle.gd`, `families.gd` and
`career.gd` (see DATA_MODELS.md, "People over time"). The UI for them:

- **`ContractPopup`** (`ui/contract_popup.gd`, `class_name`, `extends PopupPanel`): one negotiation, used for
  signing a free agent (`open_wrestler(w, true)`), a new deal for a wrestler on your roster
  (`open_wrestler(w, false)`, from the wrestler profile's Contract card), hiring a candidate
  (`open_staff(m, true)`) and renewing staff (`open_staff(m, false)`). A `SpinBox` for the wage, an
  `OptionButton` for the length (years for wrestlers, months for staff) and, for wrestlers, one for a
  promise; changing the length resets the wage to their opening ask. "Make offer" calls
  `Contracts.evaluate`; a counter-offer enables "Accept their counter-offer"; three failures break down the
  talks. Everything is always in the layout (buttons disabled rather than hidden) so the popup never
  resizes. `agreed` is emitted after `FreeAgency.sign` / `Contracts.renew_wrestler` / `Staff.hire` /
  `Staff.renew` succeeds.
- **`RequestPopup`** (`ui/request_popup.gd`): the answer card for a wrestler's request; its choices depend
  on the kind (negotiate, offer a raise/promise from a drop-down, let them go, refuse, decline). It shows
  the result in place and emits `answered`; choosing to negotiate hides it and emits
  `negotiate_requested(message, wrestler, is_signing)` (the Inbox opens a `ContractPopup` a frame later,
  because two exclusive popups can't be open together, and resolves the request when talks succeed).
  The Inbox screen marks open requests "(!)" and shows a **Respond** button in the reading pane.
- **`BoardOfferPopup`** (`ui/board_offer_popup.gd`): the board's offer when the booker's contract runs out
  (Accept, Ask for 10% more, or Turn it down and resign; dismissal leaves only "Clear your desk").
  `MainLayout._on_sim_pressed` opens it when `Career.decision_pending()`, and the Profile screen can open
  it once the contract is down to six months. If the career ends, the main menu is shown.
- **Alumni** (`ui/screens/alumni_screen.tscn/.gd`, Talent -> Alumni): four tiles and a `Tree` of the retired
  (most recent first), an "only those who worked for you" toggle (only the table is rebuilt), and a
  "Since" column saying whether they now work backstage. A row opens the **wrestler profile**, which handles
  anyone not on your roster: `_build_where_banner` ("Retired ...", what became of them, or "Free
  agent" / "Working for ..."), no Status/Contract cards and no Release button; the Family card links to
  relatives who are on your roster or retired (a free agent's or rival's true stats stay hidden).
- **Wrestler profile additions** (roster wrestlers): a **Contract** card (wage, time left in years/months,
  what they're worth, opinion of you as a word, influence, retirement plans, promises with their deadlines
  and status, and a *Negotiate a new contract* button), a **Family** card, "Retiring soon" badge.
- **Profile** (`ui/screens/profile_screen.tscn/.gd`; no longer in the sidebar - opened from the top-bar
  identity block, whose name and picture are made clickable with `UITheme.ignore_mouse` + `gui_input`): hero, Contract card,
  "How You're Doing" ratings, Career Record tiles, Journal and Awards.
- The Roster screen colours the contract column (orange at 12 weeks, red at 4) and shows how many
  contracts end soon; "Retiring soon" appears in the Status column. `UITheme.plural` now adds "es" after
  ch/sh/s/x ("2 matches").
## Locker Room, gimmick popup and the profile's character cards (UI)

- **Locker Room** (`ui/screens/locker_room_screen.tscn/.gd`, Personnel -> Locker Room): four tiles
  (friendships, bad feeling, won't work together, unhappy with gimmick) and, since phase 18, three tabs
  (Relationships & Grudges, Gimmick Satisfaction, and from phase 25 Leadership & Discipline). **Relationships** lists every notable pair on the roster from
  `Relationships.get_roster_pairs` (coloured by `get_tier_color`, with the reason and whether they share a
  group); an "Only problems" `CheckButton` rebuilds just the table (`_refresh_pairs`), and a row opens a
  small inline `OverlayPanel` (`_open_pair_popup`, a `PopupPanel` until phase 38: the reason, what it means in the ring, and **Sit them down**
  with a poor / fair / good chance). **Gimmicks** lists the roster sorted by unhappiest first; a row opens the
  `GimmickPopup`. The Inbox links relationship messages here.
- **`GimmickPopup`** (`ui/gimmick_popup.gd`, `class_name`, `extends PopupPanel`): a fixed-height `Tree` of all
  gimmicks sorted by fit (columns: suits them, fans right now = the gimmick's trend, their view = the
  predicted liking, with "(their dream)" and "(now)" markers), the selected gimmick's blurb, a note with the
  cost and any cooldown, and **Change gimmick**; it emits `changed`.
- **Wrestler profile** (your roster): a **Gimmick** card (blurb, suits them, fans, their view, how hot the
  character is, months in it, **Change gimmick**) and a **Friends and Enemies** card (strongest six bonds, each
  a link to the profile for roster/retired people, with the reason, a **Sit them down** button for
  disliked wrestlers on the roster, and a red "Refuses to work with" line). The card also appears, read-only,
  for anyone else with bonds.
- **Match builder**: `_refresh_hints` appends `Relationships.describe_match(sides)` (who refuses, who will
  make it stiff, who are friends); a booking that includes enemies is refused by `MatchTypes.validate` and the
  builder's warning label shows the message.
- **Requests**: `RequestPopup` has a `"gimmick"` branch (Let them become ..., talk them out of it, refuse).
## Folder tabs and the named wrestler profile (after Phase 75, UI only)

- `UITheme.folder_tabs(names, selected, on_change)` -> `{"root", "body", "strip"}`: tabs joined to one large panel (the strip's bottom
  border is the panel's top edge; the selected tab is the panel's colour, gold-topped, with `expand_margin_bottom` 1 so it covers the
  line). `wrestler_detail_screen` uses it in place of `locked_page`'s tab bar (it builds `locked_page` with no tabs, for the top-bar
  context), and its header shows the wrestler's name again (SIZE_DISPLAY) - the one page that repeats the top bar's heading.
- **Every tabbed screen uses them**: `locked_page` builds folder tabs whenever it has tabs (the page's `meta` badges and `actions` buttons
  go in the strip's `trailing` box at the right end); the screens that built their own tab row (Roster, Staff, Events, Finances,
  Internet, Rivals, Brands) call `folder_tabs`, or `folder_wrap` (moves a scene-laid-out page into the panel - Roster, Events); the
  Settings window too. `tab_bar` remains for small in-window choices (the Turn popup's method).
- **Tag Teams & Stables** is one sidebar item: `factions_screen.gd` has "Tag Teams" / "Stables" folder tabs (remembered under
  `TAB_KEY`, the tag_teams scene), with Form a Team / Form a Stable at the right end of the strip. `stables_screen.tscn` is kept (its
  `mode` opens the Stables tab) so an older Inbox link still works.
- (Phase 77) The strip's buttons sit at its top in a MarginContainer with `FOLDER_ACTION_GAP` (10px) below them, so they no longer touch the
  panel; the tabs are `SIZE_SHRINK_END` so they stay on the panel's edge. A **filter** for the panel's content goes in the folder's
  `"filters"` box as `UITheme.filter_tab(caption, control)` - a right-aligned tab, teal-topped, joined to the panel, the drop-down drawn
  flat inside it (Roster's division filter, "Showing").

## Events screens (`events_screen.gd`, `event_detail_screen.gd`, `ui/runtime_bar.gd`)

**Market additions (Phase 3).** The Events screen has a third tab, **Market**: a `Tree` of the six regions (home
first) with reputation tier, show load over four weeks, saturation level and its effect on tickets, the last show
there and travel cost, plus a "How It Works" card (built by `_build_market_tab`, in its own `ScrollContainer`
beside the Series one; the table is given a fixed height and `scroll_vertical_enabled = false`). The Schedule popup
gained a **venue + region** row, a **Flagship event** checkbox (only for a one-off PPV / Main Event) and a
reserved note that shows what the chosen place means today (`update_market_note`: reputation tier, market level,
ticket effect, travel cost; the venue items also show their seat counts for the chosen show type). The event page
has a **Venue and Market** card for a show still to be run (`_build_market_card`, in `_market_slot` like the timing
card): venue and region dropdowns (bound with `.bind(show, names)`), the forecast crowd (`Finances.estimate_attendance`),
reputation, market level, travel, and the flagship controls with a warning naming top stars not yet booked.
`_run_show()` calls `Market.after_show()` after the money and the board and adds its notes to the results message;
the Show Finances card now shows the venue name, travel cost, and the market level when it wasn't Healthy.

**`events_screen`** keeps its scene (`VBoxContainer/CreateButton` + `Tree`) but gained a tab bar built in
code (`UITheme.tab_bar`): **Calendar** (the `Tree` of every show, with a **Time** column showing the
booked minutes, green when in the show's running time) and **Series** (a `ScrollContainer` of one row per
weekly show with an **End Series** button that opens a confirmation popup; a series that carries a TV deal
warns that the network still expects it). Only the visible tab is shown - the tree is hidden, not rebuilt. The
**Schedule New Show** popup validates with `Shows.check_one_time()` / `Shows.check_series()` and shows the
reason in a reserved red line: choosing *TV Show* swaps the name/date fields for a dropdown of your TV
deals that have no weekly show yet (none: an explanatory note, and the popup opens on House Show);
*House Show* and *Web Show* offer **One-Time (pick a date)** or **Weekly, ongoing (pick a day)**; *PPV*
and *Main Event* are one-time only. The popup re-fits itself (`fit_popup`) whenever the type or the
recurrence changes what is visible.

**`event_detail_screen`** has a **Running Time** card (`_build_timing_card`, in a `_timing_slot` container so
changing a match length rebuilds only that card): booked minutes in the status colour, a **`RuntimeBar`**
(`class_name`, drawn in `_draw()` like `FinanceChart`: the target range as a green band, a marker for the
booked minutes) and a line of advice, or the recorded `runtime_report` note once the show has run. Each
unrun match and segment row has a **minutes** `SpinBox` (`_build_minutes_spin`, bound with `.bind(item, show)`);
a run one shows "N min". `MatchBuilderPopup` and `SegmentPopup` have a **Length** spinner that starts at the
format's / kind's usual length (in the match popup it follows the format and title checkbox until the player
types their own). `_run_show()` adds `Shows.get_overtime()` to the staging cost, then calls `Shows.apply_timing()`
after `Finances.record_show()`.

## Finances screen (`ui/screens/finances_screen.tscn/.gd`)

A **tabbed screen**: **Overview** (four summary tiles and a **`FinanceChart`**, `ui/finance_chart.gd`
`class_name`, drawing monthly profit/loss bars in `_draw()`, beside a "Cash Outlook" card), **Income
and Spending** (this month by category, as coloured bars), **Deals** (the **TV Deals** card - one
sub-card per deal, "n of m slots filled", or an explanation for a tier with no TV slots - and the **Sponsors**
card, each with a button that opens a popup of three offers — `_open_offers_popup()`; the Accept
buttons use `.bind(offer, ...)` so each signs its own offer — and the Deal News card), **Production**
(phase 13 - see "Attitudes, pitches, mentors ..." above), **Shows** (a
`Tree` of every stored show report, newest first) and **Ledger** (a `Tree` of every stored
transaction). Card tabs sit in a `ScrollContainer` made by `_scroll_body()` so only that area
scrolls, never the page; the two table tabs are `Tree`s that fill the page. It reads everything
through `Finances` (`simulation/finances.gd`). The event detail page also shows a "Show Finances"
card (attendance, income, costs, profit) once a show has run. Money formatting: `UITheme.money(n)`
("$1,234,567"), `money_short(n)` ("$1.2M"), `number(n)` ("1,234,567").
