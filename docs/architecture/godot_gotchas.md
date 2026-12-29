# Architecture: Recurring Godot gotchas

## Recurring Godot gotchas (all previously hit and fixed — don't reintroduce)

- **Scrollbars touching their content** (after phase 99, the user's screenshot): ScrollContainer has no theme constant for a gap between
  the bar and the content in 4.7, and gives the content all the width beside the bar. The gap is in the THEME instead: every scrollbar
  style (`UITheme._scrollbar_style`) has a transparent `SCROLLBAR_GAP` border on the content side and `SCROLLBAR_WIDTH` of visible bar,
  so every ScrollContainer and Tree keeps its content clear of a slim rounded bar. Don't add per-screen right margins for this, and
  don't replace the scrollbar styles with plain boxes. (Tree's `scrollbar_margin_*` constants inset its bar from the panel edges.)
- **A Control anchored into a box grows past it when its minimum size is bigger** (the Free Agency filter drawer spilled off the screen):
  size the box from the child's `get_combined_minimum_size()` - and measure it once it is IN the tree (`call_deferred`), since the
  theme's fonts only count there.

- **A long one-line `Label` sets its whole column's minimum width.** In a side-by-side page (the Match Builder's two columns) a
  non-wrapping hint grew to 1,473 px, the left column took it as its minimum and the right column was pushed off screen. Give long
  or growing text `autowrap_mode = AUTOWRAP_WORD` (with SIZE_EXPAND_FILL in a stretched column), and keep fixed-width buttons' text short.

- **`popup.reset_size()` + `popup.popup_centered()` does not reliably
  auto-fit content.** It was tried and produced enormous, mostly-empty
  popups. The fix that actually works: `await get_tree().process_frame`
  (let layout settle), then read `vbox.size.y` and set `popup.size`
  manually before calling `popup_centered(popup.size)`.
- **An `autowrap`-enabled `Label` inside an auto-sizing container/popup
  can compute a wildly oversized minimum height** (circular sizing: wrap
  height depends on width, which depends on the container's size, which
  depends on the label's height). Fix: always give such a `Label` an
  explicit `custom_minimum_size.x` so wrapping has a fixed width to work
  against.
- **Popups need `popup.exclusive = true`.** Without it, clicking outside
  the popup both closes it *and* lets the same click pass through to
  whatever Control is underneath (this caused an outside-click on a popup
  to also trigger the top bar's "Back" button).
- **Don't reuse names that a Godot base class already defines.** A
  `PopupPanel` is a `Window`, and `Window` has its own `Mode` enum — giving a
  popup script an `enum Mode` clashed with it ("Cannot assign a value of type
  SaveLoadPopup.Mode as Window.Mode"). `SaveLoadPopup` uses `Purpose` instead.
  Same idea as the `theme`/`show` local-variable warning below.
- **A new `class_name` isn't visible until Godot rescans the project.** After
  adding a script with `class_name`, focus the editor window (or
  **Project → Reload Current Project**) before running, or other scripts will
  fail with "Could not find type".
- **Only one `exclusive` popup can be open at a time.** Opening a second one
  while the first is showing logs an "already has another exclusive child"
  error. Close (or `queue_free()`) the first popup before opening another.
- **Connect loop-built buttons with `.bind(x)`** (house style):
  `button.pressed.connect(_handler.bind(x))`, or a named function. This was
  originally written up as "loop variables are captured by reference in
  closures", and several code comments still say so (e.g. `staff_screen.gd`'s
  "Find candidates" button), but **that is not how Godot 4.7 behaves**: a
  lambda captures the value a local variable has when the lambda is created,
  so `func(): use(x)` made inside `for x in collection:` does get each
  iteration's own `x` (checked on 4.7.2). `.bind` is still preferred because
  it's explicit, and because a lambda **can't reassign** a captured variable
  (assigning to it inside the lambda changes only the lambda's copy - see the
  Create New Title popup note under phase 14).
- **`LinkButton`'s underline property is `underline`, not
  `underline_mode`.** Setting the wrong property name silently creates an
  untyped override instead of erroring clearly.
- **Don't name a local variable `theme` or `show`** on a `Control`/
  `CanvasItem`-derived script — both shadow built-in methods/properties
  (`Control.theme`, `CanvasItem.show()`) and trigger
  `SHADOWED_VARIABLE_BASE_CLASS` warnings.
- **The Godot editor's embedded Game window has an "Input" toggle** in its
  toolbar — if clicks mysteriously don't register on anything (including a
  bare test button), check that first before assuming a code bug.
- **Scripts must be attached to the scene's root node**, not a child —
  `$NodePath`-style references in `@onready var`s are relative to wherever
  the script is attached, and attaching to the wrong node produces
  confusing "Node not found" errors that look like a missing-node scene
  problem rather than a wrong-attachment problem.
- **The editor doesn't always hot-reload script changes into an
  already-open scene.** If behavior doesn't match what the code says it
  should do, the fix is `Project → Reload Current Project`, not more
  debugging of the script itself.
- **Intentional integer division** (e.g. `height_inches / 12` for
  feet/inches conversion) still throws a warning — silence it deliberately
  with `@warning_ignore("integer_division")` rather than leaving an
  unexplained warning in the console.

