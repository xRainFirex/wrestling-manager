# Data Models: MatchEngine, stipulations, entrances and eliminations

## `MatchEngine` (`match_engine.gd`, `RefCounted`, static functions only)

Not a data model, but central to how everything above connects:

- `book(match_data) -> Dictionary` — books ANY match from `MatchTypes` (sides, format,
  stipulation). The winning side is **given**, never determined by the engine (see
  onboarding.md's core design principle). `book_match(a, b, winner)` is the 1v1
  shortcut. Returns `{winner, loser, winners, participants, quality, crowd_reaction,
  overall, injured_count, injury_weeks, extra_cost, summary}`. The summary's lines:
  the headline ("A & B defeated C & D", "X won the Battle Royal"), the star ratings, an
  optional `Note: last eliminated - …` (elimination-style matches; since phase 54 also the entry
  interval, most eliminations, the mixed tag and lumberjack notes), injury notes; the
  event screen adds `Storyline: …` lines. See **Match types** below for how sides,
  formats and stipulations change the numbers.
- `quality` — technical execution, 0-100 internally then 0-5 stars.
  Each wrestler gets a `get_performance_rating(w)` (0-100): 45% **skill**
  (their three best in-ring styles, weighted 45/30/25 — so a specialist isn't
  dragged down by styles they don't work), 35% **psychology** (`work_rate`,
  `selling`, `vision`, `teamwork`, `anticipation`), 20% **physical**
  (`stamina`/`fitness` plus the attributes that back up their best two
  styles — see `STYLE_SUPPORT`, e.g. high_flying → aerial_ability/agility/
  balance/speed). That is then scaled by **condition** (×1.0 at 100 down to
  ×0.8 at 0). The match's base is 70% the pair's average performance + 30%
  the better worker's (a good worker helps carry the other).
- **Booking credibility** — penalty (up to 15 points) when the wrestler going
  over has lower "standing" (`_get_standing`: 50% CA + 30% popularity +
  20% star_power) than the loser. Represents an unbuilt upset being a harder
  sell.
- `crowd_reaction` — each wrestler's "draw" (`_get_draw`: 30% charisma, 30%
  star_power, 25% popularity, 15% flair), averaged, then: a **face-vs-heel**
  bonus (+5; two faces or two heels −3; tweeners neutral), plus a pull toward
  `quality` (a great match drags the crowd along, a poor one drags it down).
- **Randomness (winners are never random):** both ratings get a random
  "good night / bad night" swing, but its size is driven by the match:
  `quality`'s range is ±5 to ±15 depending on how consistent the pair are
  (`_get_consistency`: average of `concentration`, `composure`, `decisions`);
  `crowd_reaction`'s range grows with quality (±4 for a poor match up to ±14
  for a classic). All are simple constants in `match_engine.gd` if they need
  tuning.
- Attributes the match engine itself doesn't read: `leadership`, `determination`, `mic_skills`
  (they matter elsewhere - segments, mentorship, pitches, the Locker Room Leader ...). `bravery` and
  `aggression` are used through stipulation `stats` (e.g. Hell in a Cell, Mask vs. Hair) and, for
  aggression, unscripted DQs (phase 49).
- **Injury + condition (done):** after each match both wrestlers roll for
  injury using `MatchEngine.get_injury_chance(w)` = `3% × proneness
  multiplier (0.5–1.5) × resilience multiplier (1.5× at resilience 0 → 0.5×
  at 100) × condition multiplier (1× at 100 condition → 5× at 0)`. Average
  proneness and resilience (50) are both 1×. Then each loses `get_match_wear(w)` condition (`12 − (stamina +
  fitness)/20`, minimum 2 — about 5–8 for a typical wrestler). The old
  brawling-based injury tweak is gone. Injury lasts 1–6 weeks
  (`injury_weeks_remaining`).
- `overall` — 60% quality / 40% crowd_reaction blend. **This, not raw
  quality, drives popularity/momentum consequences** and injury rolls.
- All three ratings are 0-5 stars, quarter-star precision by default
  (`format_star_rating(value, use_quarters := true)`) — pass `false` for
  half-star-only precision (used on the roster table's CA/PA columns).
  Half-star glyph is `⯨`, quarter glyphs are `¼`/`½`/`¾`.
- Also updates `career_matches/wins/losses` (and `career_draws` / `career_dqs`) on every
  wrestler in the match as a side effect of every call.
- Since phase 49 `book()` may also rewrite the finish (an unscripted DQ) and returns `"outburst"` (a name, or "") and, for an Iron Man
  match, `"iron_man_score"` - see **Stipulation Prerequisites & Iron Man Scoring**.
- Since phase 54 `book()` also returns `"eliminations"`, `"entrances"`, `"entry_interval"`, `"lumberjacks"` (Wrestlers) and, when a side
  mixes men and women, `"mixed_tag"` - see **Timed entrances, the elimination order, lumberjacks and mixed tag rules**.

## Stipulation Prerequisites & Iron Man Scoring (Phase 49, save v36)
- **Spectacle Prerequisites**: `MatchTypes.check_stipulation_allowed_for_show` gates major gimmick matches (Hell in a Cell, War Games, Chamber) behind PPVs, flagships, or 60+ storyline heat. Disabled in `MatchBuilderPopup` if conditions are unmet.
- **Iron Man Falls Engine**: `MatchEngine.book` calculates dynamic fall progression for Iron Man bouts, generating realistic scores (`result["iron_man_score"]`) and handling sudden-death draws.
- **Spontaneous Disqualifications**: Volatile, high-aggression workers facing personal enemies have a small chance to snap and cause an unscripted DQ finish.

The details (`SaveGame.CURRENT_VERSION` stays **36** - nothing new is saved except an optional `"outburst"` key on a match Dictionary):

- **`STIPULATIONS[...]["requires"]`** (optional): `show_types` (any of these qualifies), `or_flagship` (`Show.is_flagship` qualifies), `or_style` (`Promotion.style` qualifies), `or_heat` (an active storyline the sides feed - `Storylines.find_related_sides` - with at least this `heat` qualifies), `and_factions` (ALSO needed: this many sides that are each wholly one stable / tag team, a different one per side - `MatchTypes._count_faction_sides`; members of a bigger faction count) and `refusal` (the text returned). Set on: **Hell in a Cell** (PPV / Main Event, or heat 60+), **Elimination Chamber** (PPV, or flagship), **War Games** (PPV and 2 factions), **Barbed Wire** and **Inferno** (PPV / Main Event, or a Hardcore promotion).
- **`MatchTypes.check_stipulation_allowed_for_show(stip, show, sides)`** -> "" or the refusal; "" with no show. `MatchBuilderPopup._refresh_stip_gates` (run from `_refresh_hints`, so on every change of wrestlers too) disables each refused item with the refusal as its tooltip and shows the selected one's refusal in the hints; `_do_add` refuses it. `validate` does NOT check it (it has no show), so only the builder enforces it.
- **Iron Man** (`MatchEngine._iron_man_score`, two-sided Iron Man matches): total falls `randi_range(2 + round(minutes / 30), that + 2, or + 3 from 45 minutes)` - 30 min 3-5, 60 min 4-7 - minus one if the workers' average stamina is under 45 (never fewer than 2). A draw splits them evenly (`total / 2` each). Otherwise the loser's share is `clamp(0.45 - gap / 60, 0, 0.45)` of the falls (gap = the sides' average `get_worker_rating` under Iron Man rules), capped so the winner is always ahead; the winner takes the last fall. Returned as `result["iron_man_score"] = {"winner_falls", "loser_falls", "falls_summary"}` (e.g. "B (9:44, 0–1), A (26:12, 1–1), ..." - side, time, running score). The headline becomes "A defeated B (Score: 3–2) in a 60-minute Iron Man Match" (", the deciding fall by ..." for a non-clean finish) or "A and B fought to a 2–2 draw in a 60-minute Iron Man Match", and a "Note: the falls - ..." line is added (the event card hides a decisive headline, so the note is what shows there).
- **Unscripted DQ** (`MatchEngine._roll_outburst`, rolled straight after the audible roll and only if there was no audible): a two-sided, non-crowd match booked as a **Clean Pinfall** whose format and stipulation allow a Disqualification, without `protect_finish`. Each wrestler with `aggression` >= `OUTBURST_AGGRESSION` (75) and `composure` <= `OUTBURST_COMPOSURE` (40) facing an opponent they hold at `Relationships.ENEMY` (-60) or worse snaps `OUTBURST_CHANCE` (4%) of the time. The first to snap loses: `match_data["winner_side"]` becomes the other side, `match_data["finish"] = "Disqualification"`, and **`match_data["outburst"] = {"name", "planned_winner_side", "planned_finish"}`** keeps the booker's plan; the usual DQ rules follow (`career_dqs` +1 for the losing side, the finish penalty, and a title never changes hands on a DQ). The note: "Note: [Name] lost control, attacking with a weapon and drawing a disqualification." (Enemies can only be booked together when a storyline links them - `Relationships.get_refusal` - so this is a feud flashpoint.)

## Timed entrances, the elimination order, lumberjacks and mixed tag rules (phase 54, save v36)

`SaveGame.CURRENT_VERSION` stays **36**. Nothing new is saved except optional keys on a match Dictionary (`Show.matches`), all read with
safe defaults (a match without them is an older one and behaves as before):

| Key | Type | Written by | Meaning |
|---|---|---|---|
| `"lumberjacks"` | Array of names | Match Builder | Lumberjack match only: who surrounds the ring (none = unnamed extras) |
| `"eliminations"` | Array of `{"name", "eliminated_by", "order", "minute", "seconds"}` | `MatchEngine.book` | first out first; `order` 1-based, `minute` = the match clock's minute (12:34 is 12), `seconds` = the clock |
| `"entrances"` | Array of `{"name", "number", "seconds"}` | `MatchEngine.book` | timed-entry and gauntlet matches: entry number (1-based) and when they came in |
| `"entry_interval"` | int (seconds) | `MatchEngine.book` | timed-entry matches only |

- **The elimination order** (`MatchEngine._plan_crowd_match`, run where the old last-eliminated note was - after any audible or unscripted DQ,
  so the order ends with the actual winner; skipped for a draw). Applies to formats with `elimination: true` (Battle Royal, Royal Rumble,
  Gauntlet, Elimination Chamber) and any match under Elimination Rules; timed formats get entrances even when nobody is eliminated (War
  Games). Everyone off the winning side goes out, one at a time; the winning side never does (an Elimination Rules team match is a clean sweep).
  * *Entry order* (`_draw_entry_order`): a crowd or timed format is shuffled when the match runs (the numbers are a draw); War Games starts one
    from each team, then the team with the advantage (random) and they alternate; anything else is in side order.
  * *Timed entries* (`TIMED_ENTRIES`, `get_entry_interval(format, minutes, count)`): `start` are in at the bell (2), the rest one every
    interval = the match × `share` ÷ the staggered entrants, rounded to 30 s (`ENTRY_ROUNDING`) and held to `min`-`max`; if that would run past
    90% of the match (`ENTRY_FIT`) it is squeezed below `min` (10 s steps). Royal Rumble: share 0.8, 60-120 s, `ring` 6 (60 min / 30 men = 90 s);
    Elimination Chamber: 0.6, 120-300 s, ring 4; War Games: 0.6, 60-300 s, ring 0 (25 min = 150 s).
  * *When* (`_simulate_eliminations`): with timed entries the k-th elimination comes soon after entrant k + `ring` arrives (keeping about
    `ring` in the ring), and whoever is left after the last entry goes out evenly over the rest of the match; with everyone in at the bell
    they are spread over the match, bunched early (`CROWD_ELIMINATION_CURVE` 1.4). Never before two are in the ring; the last one out goes
    on (or just before) the bell. Gauntlet (`_gauntlet`): two start, each fall puts the loser out and brings the next one in against the survivor,
    falls spread evenly with the last on the bell; the booked winner never loses a fall, other pairings favour the more established (the one who
    has been in longest at ×0.85).
  * *Who*: someone in the ring off the winning side, weighted by (110 − standing, min 5) + 2 per minute in the ring - so bigger names tend to
    last. *By whom*: someone else in the ring on another side, weighted by standing × 0.5 + the average of strength, brawling and powerhouse,
    ×1.5 for the winning side.
  * The result keeps `Note: last eliminated - X` (unchanged wording), and adds `Note: staggered entries, a new entrant every m:ss.` and, with
    5+ eliminations, `Note: most eliminations - X (N)` when someone has 2+. `MatchEngine.format_clock(seconds)` gives "m:ss".
  * **Event page**: a run match with an order shows "Show the elimination order (N out)" (or "entrance order (N in)" for War Games) under its
    names, folding out one line per elimination - "3. X (#7) - out by Y at 14:22, lasted 6:10" - then the winner (entry number, their
    eliminations) and most eliminations. The Show Report gains an "Entrances and eliminations" part with the same fold-out for every such match
    on the card (`_build_elimination_toggle` / `_build_elimination_view`).
- **Lumberjacks** (`MatchTypes.LUMBERJACK_STIP`): `get_lumberjacks(match)` (names, [] off a Lumberjack match), `get_ringside_problem(w)` ("" or
  injured / resting / walked out / suspended / being repackaged), `get_active_lumberjacks(match)` (the Wrestlers still fit and not in the match
  when it runs - the rest just don't turn up). `validate` refuses lumberjacks on another stipulation, more than `LUMBERJACKS_MAX` (10), duplicates,
  anyone in the match, unknown or unfit wrestlers. `check_lumberjacks_for_show(match, show, ignore)` (the builder's `_do_add`) refuses anyone
  from another brand (`Brands.belongs_on`) or wrestling in another match on the card (`get_show_wrestlers(show, ignore)`, the edited match excluded).
  * *In the match* (`MatchEngine._lumberjack_effect`): a lumberjack with brawling ≥ `LUMBERJACK_BRAWLER` (70) adds `LUMBERJACK_HEAT` (0.08 crowd
    stars); one whose `Relationships.get_bond` with someone in the ring is ≤ `LUMBERJACK_GRUDGE_BOND` (−30) adds `LUMBERJACK_GRUDGE_HEAT` (0.12)
    - at most `LUMBERJACK_MAX_HEAT` (0.5) together, added after the crowd is worked out. Each gets involved with chance 0.35 (+0.25 for a brawler,
    +0.25 for a grudge); every involvement pulls the quality 4% of the way towards 3 stars (`LUMBERJACK_PIVOT`, at most 25%) - a mismatch stays
    competitive and a runaway classic keeps getting interrupted (applied before a directive's cap). Brawlers and grudge-holders lose
    `LUMBERJACK_WEAR` (3) condition, and the wrestlers they had it in for `LUMBERJACK_TARGET_WEAR` (1). Note: "Note: the lumberjacks (A, B & C)
    got involved 3 times - X went after Y at ringside."
  * The event page pays the lumberjacks who turned up (they join the segment workers, or the dark workers on a pre-show) but doesn't count them as
    having worked tonight. The card shows "Lumberjacks: ..." under the match.
  * *Match Builder*: a Lumberjacks section appears under the sides for that stipulation: "Add Lumberjacks..." (a `WorkerPickerModal` that reopens
    after each pick), "Fill Ringside" (the best available brawlers up to `LUMBERJACKS_SUGGESTED`, 6), "Clear", and a chip per lumberjack (click to
    remove; red with the reason if they can no longer work). Anyone put into the match drops off ringside. Hints name grudges ("X has a score to
    settle with Y") and a rough crowd of brawlers. Saved in drafts and edits.
- **Mixed tag rules** (`Divisions`, format `MatchTypes.MIXED_TAG` = "Mixed Tag Team": sides [2, 2], crowd +2, wear ×0.9, `titles: false`,
  `mixed: true`, `length_as: "Tag Team"` - `MatchTypes.get_length_format` is what `make()` and the builder pass to `Shows.get_default_match_minutes`).
  * `uses_matched_legals(match)`: true for a Mixed Tag Team, and for any other non-crowd match with a side of two or more and men and women in it
    when the policy is **Rarely** - men only face men and women only women. `check_match` (from `validate`) then refuses: a Mixed Tag Team under
    **Never**; a Mixed Tag Team side that isn't exactly one man and one woman (`check_mixed_tag_sides`); under Rarely, a man or woman with nobody of
    the same gender on another side to face (`check_legal_pairings` - e.g. two men against two women, or a woman in a 2-on-1 against a man).
    Under **Freely** anybody faces anybody (only a Mixed Tag Team keeps the rule).
  * `get_mixed_tag_effect(match, minutes)` (read by `MatchEngine.book` after the protect/botch costs): each side mixing men and women is judged on
    `get_side_cohesion` (average teamwork + 2 × (`Factions.get_side_bonus` + `Relationships.get_side_bonus`)) - (cohesion − 60) × 0.12 quality
    points, averaged over the mixed sides, ×1.5 under matched-legal rules, clamped ±5 (±0.25 stars). Under matched-legal rules there is one tag
    every two minutes (2-20), and each tag by a mixed side brings in the other gender half the time, forcing the opponents to switch (counted in
    `"switches"`). Returns `{"quality", "switches", "matched", "note"}` or {} with no mixed side; the note reads "Note: mixed tag rules, men against
    men and women against women - 4 forced switches; the mixed teams gelled."
  * `get_crowd_modifier`: under Rarely with no storyline, a matched-legal match costs `MATCHED_RARE_SHARE` (half) of `RARE_PENALTY` (−0.25 stars).
  * *Match Builder*: in a Mixed Tag Team the first slot of each side is the man's and the second the woman's - "Change Man..." / "Change Woman...",
    the picker lists only that gender, defaults are filled by gender, a roster-browser pick of the other gender lands in its own slot on the same
    side, and "Fill from" a mixed team puts the man first. `Divisions.describe_match(sides, title, format_name)` adds the rules, the Never refusal,
    composition / pairing problems, the (halved) crowd figure and whether a mixed side works well together.

