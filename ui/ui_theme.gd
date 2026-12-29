extends RefCounted
class_name UITheme

## The game's whole look, in one place: colours, type scale, fonts, the
## code-built Theme, and small helper functions that create common UI pieces
## (cards, badges, stat bars, page headers). No .tres files - everything is
## built here in code.
##
## How screens use it:
## - Theme: main_layout.gd calls UITheme.build_theme() once and assigns it to
##   the root, so it cascades to every screen and popup automatically.
## - Theme type variations: named styles registered on that theme. A node
##   opts in by setting `theme_type_variation`, e.g. a Label with "H1" gets
##   the big heading font, a Button with "PrimaryButton" becomes a gold pill,
##   a PanelContainer with "Card" becomes a rounded card.
## - Helpers: UITheme.label(), UITheme.card(), UITheme.badge(), etc. return
##   ready-made nodes for the screen to add_child().

# --- Palette ---------------------------------------------------------------
# (After phase 103) SWAPPABLE PALETTES. The colours below are static vars, not constants, so the Settings "Theme" can change them:
# apply_palette(name) starts from PALETTE_DARK and lays the chosen theme's overrides (THEMES) on top. MainLayout applies the saved theme
# before it builds the interface, and rebuilds the whole interface when it changes (screens bake colours in as they build). Because they
# are vars, nothing may copy one into a `const` - use a static var or a function instead.
const PALETTE_DARK: Dictionary = {
	# Backgrounds, darkest to lightest
	"BG_APP": Color("#0d131b"),        # page background, input fields
	"BG_PANEL": Color("#141d29"),      # top bar, sidebar
	"BG_CARD": Color("#1a2534"),       # cards, tables
	"BG_CARD_ALT": Color("#222f42"),   # hover, raised, alternating rows
	"BG_ROW_STRIPE": Color("#1e2b3c"), # the odd rows of a striped table (the even ones are BG_CARD)
	"BG_ROW_OWN": Color("#2a3546"),    # your own promotion's row in a table of promotions
	"BG_ROW_SELECTED": Color("#4a3c14"), # a selected row in a striped table (a row's custom bg colour hides the Tree's own "selected" style)
	"BG_PILL": Color("#1d3a40"),       # (unused since the flat restyle) the tint behind the roster's nationality codes
	"BORDER": Color("#2a3a50"),
	# Brand accent
	"GOLD": Color("#d4a017"), "GOLD_LIGHT": Color("#f2c94c"), "GOLD_DARK": Color("#6f5410"),
	# Text
	"TEXT": Color("#eef1f5"), "TEXT_DIM": Color("#9aa5b1"), "TEXT_MUTED": Color("#657286"), "TEXT_ON_GOLD": Color("#10161e"),
	# Semantic colours (stat tiers - RED, ORANGE, YELLOW, LIME, GREEN, TEAL from poor to elite - status and disposition)
	"TEAL": Color("#35c2b5"), "GREEN": Color("#4cc98a"), "LIME": Color("#9ccc4a"), "YELLOW": Color("#e8c547"),
	"ORANGE": Color("#f0873a"), "RED": Color("#e5534b"),
	"RED_DARK": Color("#9b2a24"),      # a critical / fractured body zone (phase 74 - BodyConditionView)
	"BLUE": Color("#4aa3ff"), "PURPLE": Color("#a882ff"),
	"PINK": Color("#ff7eb6"),          # the women's division
	# (Phase 95) The world map (WorldMapView): the sea, its grid lines, and a territory nobody big owns (the local independents).
	"MAP_OCEAN": Color("#0a1119"), "MAP_GRID": Color("#152131"), "MAP_NEUTRAL": Color("#1f2e4a"),
	# Scrollbars (see SCROLLBAR_WIDTH)
	"SCROLL_TRACK": Color(0.08, 0.11, 0.16, 0.55), "SCROLL_GRABBER": Color("#3a4d66"),
	# (Step 3 of the look-and-feel plan) The shades build_theme used to write as literals: a raised control under the mouse, the gold
	# button pressed and its disabled text, the danger button's edge / hover / pressed fills and hover text, a link under the mouse, and
	# the start screen's background glow.
	"BG_HOVER": Color("#2b3a52"), "GOLD_PRESSED": Color("#b48812"), "GOLD_MUTED_TEXT": Color("#a89150"),
	"DANGER_EDGE": Color("#8f3a36"), "DANGER_HOVER": Color("#5a2724"), "DANGER_PRESSED": Color("#7a2f2b"), "DANGER_TEXT_HOVER": Color("#ffb3ad"),
	"LINK_HOVER": Color("#ffe08a"), "START_GLOW": Color("#23344f"),
}
## LIGHT: white cards on a pale grey-blue page, near-black text, and every coloured word darkened enough to read on white. The gold
## splits by job - GOLD (buttons, accents) a deeper gold that still carries dark button text, GOLD_LIGHT (gold TEXT: links, picked
## names) darker still, GOLD_DARK (selection fills, hover edges) a pale gold.
const PALETTE_LIGHT: Dictionary = {
	"BG_APP": Color("#e7ebf0"), "BG_PANEL": Color("#f6f8fa"), "BG_CARD": Color("#ffffff"), "BG_CARD_ALT": Color("#eef2f6"),
	"BG_ROW_STRIPE": Color("#f5f7fa"), "BG_ROW_OWN": Color("#e2e8f0"), "BG_ROW_SELECTED": Color("#f5e3ad"), "BG_PILL": Color("#dfeeee"),
	"BORDER": Color("#cdd5de"),
	"GOLD": Color("#b58200"), "GOLD_LIGHT": Color("#875f00"), "GOLD_DARK": Color("#ecd48a"),
	"TEXT": Color("#141d27"), "TEXT_DIM": Color("#4b5866"), "TEXT_MUTED": Color("#7a8693"), "TEXT_ON_GOLD": Color("#10161e"),
	"TEAL": Color("#0f7f75"), "GREEN": Color("#1d8a50"), "LIME": Color("#5b8a10"), "YELLOW": Color("#9a7400"),
	"ORANGE": Color("#c0561a"), "RED": Color("#c4332b"), "RED_DARK": Color("#8a1f1a"), "BLUE": Color("#1d6cc9"),
	"PURPLE": Color("#6a45d0"), "PINK": Color("#bf3477"),
	"MAP_OCEAN": Color("#dbe4ee"), "MAP_GRID": Color("#c9d5e1"), "MAP_NEUTRAL": Color("#bfcbd9"),
	"SCROLL_TRACK": Color(0.0, 0.05, 0.1, 0.06), "SCROLL_GRABBER": Color("#b3bfcc"),
	"BG_HOVER": Color("#e1e8f0"), "GOLD_PRESSED": Color("#946c00"), "GOLD_MUTED_TEXT": Color("#7d6a3a"),
	"DANGER_EDGE": Color("#d8958f"), "DANGER_HOVER": Color("#fbe2df"), "DANGER_PRESSED": Color("#f4cdc8"), "DANGER_TEXT_HOVER": Color("#931c15"),
	"LINK_HOVER": Color("#5c4100"), "START_GLOW": Color("#ffffff"),
}
## COLOUR-BLIND SAFE (the commonest kinds, red-green): good-to-bad runs blue -> yellow -> orange instead of green -> red (Okabe-Ito /
## Paul Tol style colours), so a stat bar, a Rising / Falling trend or a won / lost result never depends on telling red from green.
## Faces stay blue; the women's division takes a reddish purple. One set brightened for the dark background, one deepened for the light.
const CB_ON_DARK: Dictionary = {
	"TEAL": Color("#8fa8ff"), "GREEN": Color("#56b4e9"), "LIME": Color("#a6d4ef"), "YELLOW": Color("#f0e442"),
	"ORANGE": Color("#e69f00"), "RED": Color("#e0632b"), "RED_DARK": Color("#a3401a"), "PINK": Color("#cc79a7"),
}
const CB_ON_LIGHT: Dictionary = {
	"TEAL": Color("#3b4cc0"), "GREEN": Color("#0072b2"), "LIME": Color("#3f87bd"), "YELLOW": Color("#8c7200"),
	"ORANGE": Color("#b86400"), "RED": Color("#b5441a"), "RED_DARK": Color("#7f3310"), "PINK": Color("#a3437a"),
}
## The themes the Settings offer: each is a list of layers laid over PALETTE_DARK in order (apply_palette).
const THEME_DARK: String = "Dark"
const THEME_DARK_CB: String = "Dark (colour-blind safe)"
const THEME_LIGHT: String = "Light"
const THEME_LIGHT_CB: String = "Light (colour-blind safe)"
const THEMES: Dictionary = {
	THEME_DARK: [],
	THEME_DARK_CB: [CB_ON_DARK],
	THEME_LIGHT: [PALETTE_LIGHT],
	THEME_LIGHT_CB: [PALETTE_LIGHT, CB_ON_LIGHT],
}
static var _theme_name: String = THEME_DARK

static var BG_APP: Color = PALETTE_DARK["BG_APP"]
static var BG_PANEL: Color = PALETTE_DARK["BG_PANEL"]
static var BG_CARD: Color = PALETTE_DARK["BG_CARD"]
static var BG_CARD_ALT: Color = PALETTE_DARK["BG_CARD_ALT"]
static var BG_ROW_STRIPE: Color = PALETTE_DARK["BG_ROW_STRIPE"]
static var BG_ROW_OWN: Color = PALETTE_DARK["BG_ROW_OWN"]
static var BG_ROW_SELECTED: Color = PALETTE_DARK["BG_ROW_SELECTED"]
static var BG_PILL: Color = PALETTE_DARK["BG_PILL"]
static var BORDER: Color = PALETTE_DARK["BORDER"]
static var GOLD: Color = PALETTE_DARK["GOLD"]
static var GOLD_LIGHT: Color = PALETTE_DARK["GOLD_LIGHT"]
static var GOLD_DARK: Color = PALETTE_DARK["GOLD_DARK"]
static var TEXT: Color = PALETTE_DARK["TEXT"]
static var TEXT_DIM: Color = PALETTE_DARK["TEXT_DIM"]
static var TEXT_MUTED: Color = PALETTE_DARK["TEXT_MUTED"]
static var TEXT_ON_GOLD: Color = PALETTE_DARK["TEXT_ON_GOLD"]
static var TEAL: Color = PALETTE_DARK["TEAL"]
static var GREEN: Color = PALETTE_DARK["GREEN"]
static var LIME: Color = PALETTE_DARK["LIME"]
static var YELLOW: Color = PALETTE_DARK["YELLOW"]
static var ORANGE: Color = PALETTE_DARK["ORANGE"]
static var RED: Color = PALETTE_DARK["RED"]
static var RED_DARK: Color = PALETTE_DARK["RED_DARK"]
static var BLUE: Color = PALETTE_DARK["BLUE"]
static var PURPLE: Color = PALETTE_DARK["PURPLE"]
static var PINK: Color = PALETTE_DARK["PINK"]
static var MAP_OCEAN: Color = PALETTE_DARK["MAP_OCEAN"]
static var MAP_GRID: Color = PALETTE_DARK["MAP_GRID"]
static var MAP_NEUTRAL: Color = PALETTE_DARK["MAP_NEUTRAL"]
static var SCROLL_TRACK: Color = PALETTE_DARK["SCROLL_TRACK"]
static var SCROLL_GRABBER: Color = PALETTE_DARK["SCROLL_GRABBER"]
static var BG_HOVER: Color = PALETTE_DARK["BG_HOVER"]
static var GOLD_PRESSED: Color = PALETTE_DARK["GOLD_PRESSED"]
static var GOLD_MUTED_TEXT: Color = PALETTE_DARK["GOLD_MUTED_TEXT"]
static var DANGER_EDGE: Color = PALETTE_DARK["DANGER_EDGE"]
static var DANGER_HOVER: Color = PALETTE_DARK["DANGER_HOVER"]
static var DANGER_PRESSED: Color = PALETTE_DARK["DANGER_PRESSED"]
static var DANGER_TEXT_HOVER: Color = PALETTE_DARK["DANGER_TEXT_HOVER"]
static var LINK_HOVER: Color = PALETTE_DARK["LINK_HOVER"]
static var START_GLOW: Color = PALETTE_DARK["START_GLOW"]


## Switches every colour above to the theme `theme_name` (a key of THEMES; an unknown one is Dark). Call build_theme() afterwards and
## rebuild what is on screen - MainLayout.apply_theme_setting does both.
static func apply_palette(theme_name: String) -> void:
	_theme_name = theme_name if THEMES.has(theme_name) else THEME_DARK
	var p: Dictionary = PALETTE_DARK.duplicate()
	for layer in THEMES[_theme_name]:
		p.merge(layer, true)
	BG_APP = p["BG_APP"]
	BG_PANEL = p["BG_PANEL"]
	BG_CARD = p["BG_CARD"]
	BG_CARD_ALT = p["BG_CARD_ALT"]
	BG_ROW_STRIPE = p["BG_ROW_STRIPE"]
	BG_ROW_OWN = p["BG_ROW_OWN"]
	BG_ROW_SELECTED = p["BG_ROW_SELECTED"]
	BG_PILL = p["BG_PILL"]
	BORDER = p["BORDER"]
	GOLD = p["GOLD"]
	GOLD_LIGHT = p["GOLD_LIGHT"]
	GOLD_DARK = p["GOLD_DARK"]
	TEXT = p["TEXT"]
	TEXT_DIM = p["TEXT_DIM"]
	TEXT_MUTED = p["TEXT_MUTED"]
	TEXT_ON_GOLD = p["TEXT_ON_GOLD"]
	TEAL = p["TEAL"]
	GREEN = p["GREEN"]
	LIME = p["LIME"]
	YELLOW = p["YELLOW"]
	ORANGE = p["ORANGE"]
	RED = p["RED"]
	RED_DARK = p["RED_DARK"]
	BLUE = p["BLUE"]
	PURPLE = p["PURPLE"]
	PINK = p["PINK"]
	MAP_OCEAN = p["MAP_OCEAN"]
	MAP_GRID = p["MAP_GRID"]
	MAP_NEUTRAL = p["MAP_NEUTRAL"]
	SCROLL_TRACK = p["SCROLL_TRACK"]
	SCROLL_GRABBER = p["SCROLL_GRABBER"]
	BG_HOVER = p["BG_HOVER"]
	GOLD_PRESSED = p["GOLD_PRESSED"]
	GOLD_MUTED_TEXT = p["GOLD_MUTED_TEXT"]
	DANGER_EDGE = p["DANGER_EDGE"]
	DANGER_HOVER = p["DANGER_HOVER"]
	DANGER_PRESSED = p["DANGER_PRESSED"]
	DANGER_TEXT_HOVER = p["DANGER_TEXT_HOVER"]
	LINK_HOVER = p["LINK_HOVER"]
	START_GLOW = p["START_GLOW"]
	NAV_DRAWER_BG = BG_CARD_ALT


## True for a light theme - for the few things that have to know which way round the page is (a dimming backdrop, a portrait's frame).
static func is_light() -> bool:
	return _theme_name == THEME_LIGHT or _theme_name == THEME_LIGHT_CB


## `color` moved `amount` toward the theme's text end - lighter on a dark theme, darker on a light one. For coloured TEXT that should
## stand out more than its colour (a hover, a tone-coloured headline). Never write `.lightened()` for text: it fades on a light page.
static func toward_text(color: Color, amount: float) -> Color:
	return color.darkened(amount) if is_light() else color.lightened(amount)


## A colour that comes from DATA rather than the palette (a news outlet's, a rival promotion's brand colour) made readable as text or a tag
## on the page: deepened on a light theme (most were picked to glow on navy), unchanged on a dark one.
static func readable(color: Color) -> Color:
	return color.darkened(0.3) if is_light() else color


## The theme in use (a key of THEMES).
static func get_theme_name() -> String:
	return _theme_name

# --- Corners (the flat restyle, after phase 103) ---------------------------------
# From the user's feedback ("the pills look cheap and childish... too many rounded containers"): the game is square-cut, Football Manager
# style. Every corner comes from one of these - a panel or card, a control (button, field, tab), or something small (a tag, a table row,
# a bar) - so the whole look can be tuned here. Pills (fully rounded ends) are gone.
const RADIUS_PANEL: int = 4
const RADIUS_CONTROL: int = 3
const RADIUS_SMALL: int = 2

# --- Type scale (the game's base resolution is 2560x1440) --------------------
const SIZE_WORDMARK: int = 96
const SIZE_DISPLAY: int = 46
const SIZE_H1: int = 34
const SIZE_H2: int = 26
const SIZE_H3: int = 21
const SIZE_BODY: int = 19
const SIZE_SMALL: int = 16
const SIZE_CAPTION: int = 15

# --- The sidebar's density (phase 59) -----------------------------------------
# Sized so every sidebar item (24 of them, in six groups) fits a 1440-high canvas without scrolling: a nav button is its text plus
# NAV_PAD_V above and below; NAV_SEPARATION between rows; NAV_SECTION_TOP above a group's caption.
const NAV_PAD_H: int = 22
const NAV_PAD_V: int = 7
const NAV_SEPARATION: int = 2
const NAV_SECTION_TOP: int = 4
const SIDEBAR_PAD_V: int = 10

static var _body_font: Font = null
static var _heading_font: Font = null
static var _caption_font: Font = null


# --- Fonts -------------------------------------------------------------------
# SystemFont uses fonts installed on the player's computer, trying each name
# in order - so nothing needs bundling, and if none exist Godot falls back
# to its built-in font.

static func body_font() -> Font:
	if _body_font == null:
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["Segoe UI", "Helvetica Neue", "Arial"])
		_body_font = font
	return _body_font


## Bold, slightly condensed - used for names, titles and numbers.
static func heading_font() -> Font:
	if _heading_font == null:
		var base := SystemFont.new()
		base.font_names = PackedStringArray(["Bahnschrift", "Segoe UI Semibold", "Segoe UI", "Arial"])
		var font := FontVariation.new()
		font.base_font = base
		font.variation_embolden = 0.35
		_heading_font = font
	return _heading_font


## Heading font with extra letter-spacing, for small ALL-CAPS section labels.
static func caption_font() -> Font:
	if _caption_font == null:
		var font := FontVariation.new()
		font.base_font = heading_font()
		font.spacing_glyph = 2
		_caption_font = font
	return _caption_font


# --- Colour helpers ------------------------------------------------------------

## Colour for a 0-100 stat: red (poor) through amber to green and teal (elite).
static func stat_color(value: float) -> Color:
	if value >= 90:
		return TEAL
	elif value >= 75:
		return GREEN
	elif value >= 60:
		return LIME
	elif value >= 45:
		return YELLOW
	elif value >= 30:
		return ORANGE
	return RED


## Colour for a confidence/reputation tier index 0 (Low) - 4 (Excellent).
static func tier_color(tier_index: int) -> Color:
	match tier_index:
		0:
			return RED
		1:
			return ORANGE
		2:
			return YELLOW
		3:
			return GREEN
	return TEAL


static func disposition_color(disposition: String) -> Color:
	match disposition:
		"Face":
			return BLUE
		"Heel":
			return RED
	return PURPLE  # Tweener / anything else


## A flat rounded rectangle, the building block of nearly every style below.
static func box(
	bg: Color, radius: int = 0, border_color: Color = Color(0, 0, 0, 0), border_width: int = 0,
	margin_h: float = 0.0, margin_v: float = 0.0
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.set_border_width_all(border_width)
	style.border_color = border_color
	style.content_margin_left = margin_h
	style.content_margin_right = margin_h
	style.content_margin_top = margin_v
	style.content_margin_bottom = margin_v
	return style


# --- The Theme ---------------------------------------------------------------

static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = SIZE_BODY

	_add_label_styles(t)
	_add_button_styles(t)
	_add_input_styles(t)
	_add_panel_styles(t)
	_add_tree_styles(t)
	_add_item_list_styles(t)
	_add_popup_menu_styles(t)
	_add_scroll_and_misc_styles(t)
	return t


static func _add_label_styles(t: Theme) -> void:
	t.set_color("font_color", "Label", TEXT)

	# Each variation: a name, font, size and colour. Set `theme_type_variation`
	# on a Label to use one.
	var variations: Array = [
		["Wordmark", heading_font(), SIZE_WORDMARK, TEXT],   # the giant title on the start screen
		["Display", heading_font(), SIZE_DISPLAY, TEXT],
		["H1", heading_font(), SIZE_H1, TEXT],
		["H2", heading_font(), SIZE_H2, TEXT],
		["H3", heading_font(), SIZE_H3, TEXT],
		# (After step 4, from the user) Small labels and section titles are plain words now - no capitals, no letter-spacing.
		["Caption", heading_font(), SIZE_SMALL, TEXT_DIM],     # a small label over a value ("Current ability", "Wage")
		["SectionTitle", heading_font(), SIZE_BODY + 1, TEXT],  # a card's title ("Status", "Recent Matches")
		["Badge", heading_font(), SIZE_SMALL, TEXT],      # a tag's text: plain case, no letter-spacing (the flat restyle)
		["Dim", body_font(), SIZE_BODY, TEXT_DIM],
		["Small", body_font(), SIZE_SMALL, TEXT_DIM],
		["Gold", heading_font(), SIZE_H3, GOLD],
		["Stars", heading_font(), SIZE_H1, GOLD],
	]
	for v in variations:
		t.set_type_variation(v[0], "Label")
		t.set_font("font", v[0], v[1])
		t.set_font_size("font_size", v[0], v[2])
		t.set_color("font_color", v[0], v[3])


static func _add_button_styles(t: Theme) -> void:
	# Default (secondary) button: a dark raised square-cut box, gold edge on hover.
	var normal := box(BG_CARD_ALT, RADIUS_CONTROL, BORDER, 1, 20, 10)
	var hover := box(BG_HOVER, RADIUS_CONTROL, GOLD_DARK, 1, 20, 10)
	var pressed := box(BG_CARD, RADIUS_CONTROL, GOLD, 1, 20, 10)
	var disabled := box(BG_PANEL, RADIUS_CONTROL, BORDER, 1, 20, 10)
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("disabled", type, disabled)
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, TEXT)
		t.set_color("font_pressed_color", type, GOLD)
		t.set_color("font_focus_color", type, TEXT)
		t.set_color("font_disabled_color", type, TEXT_MUTED)
		t.set_font_size("font_size", type, SIZE_BODY)
	t.set_stylebox("hover_pressed", "Button", pressed)

	# PrimaryButton: the gold button - one main action per screen (square-cut, no longer a pill).
	t.set_type_variation("PrimaryButton", "Button")
	t.set_stylebox("normal", "PrimaryButton", box(GOLD, RADIUS_CONTROL, Color(0, 0, 0, 0), 0, 28, 10))
	t.set_stylebox("hover", "PrimaryButton", box(GOLD_LIGHT, RADIUS_CONTROL, Color(0, 0, 0, 0), 0, 28, 10))
	t.set_stylebox("pressed", "PrimaryButton", box(GOLD_PRESSED, RADIUS_CONTROL, Color(0, 0, 0, 0), 0, 28, 10))
	t.set_stylebox("hover_pressed", "PrimaryButton", box(GOLD_PRESSED, RADIUS_CONTROL, Color(0, 0, 0, 0), 0, 28, 10))
	t.set_stylebox("disabled", "PrimaryButton", box(GOLD_DARK, RADIUS_CONTROL, Color(0, 0, 0, 0), 0, 28, 10))
	t.set_stylebox("focus", "PrimaryButton", StyleBoxEmpty.new())
	t.set_font("font", "PrimaryButton", heading_font())
	t.set_font_size("font_size", "PrimaryButton", SIZE_H3)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(color_name, "PrimaryButton", TEXT_ON_GOLD)
	t.set_color("font_disabled_color", "PrimaryButton", GOLD_MUTED_TEXT)

	# DangerButton: for destructive actions - red outline, fills red on hover.
	t.set_type_variation("DangerButton", "Button")
	t.set_stylebox("normal", "DangerButton", box(Color(0, 0, 0, 0), RADIUS_CONTROL, DANGER_EDGE, 1, 20, 10))
	t.set_stylebox("hover", "DangerButton", box(DANGER_HOVER, RADIUS_CONTROL, RED, 1, 20, 10))
	t.set_stylebox("pressed", "DangerButton", box(DANGER_PRESSED, RADIUS_CONTROL, RED, 1, 20, 10))
	t.set_stylebox("focus", "DangerButton", StyleBoxEmpty.new())
	t.set_color("font_color", "DangerButton", RED)
	t.set_color("font_hover_color", "DangerButton", DANGER_TEXT_HOVER)
	t.set_color("font_pressed_color", "DangerButton", DANGER_TEXT_HOVER)

	# NavButton: sidebar items - flat, gold bar on the left when active.
	# Sidebar buttons use toggle_mode + a ButtonGroup, so "pressed" = active.
	t.set_type_variation("NavButton", "Button")
	var nav_normal := box(Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, NAV_PAD_H, NAV_PAD_V)
	var nav_hover := box(BG_CARD, 0, Color(0, 0, 0, 0), 0, NAV_PAD_H, NAV_PAD_V)
	var nav_active := box(BG_CARD_ALT, 0, Color(0, 0, 0, 0), 0, NAV_PAD_H, NAV_PAD_V)
	nav_active.border_width_left = 4
	nav_active.border_color = GOLD
	nav_active.content_margin_left = NAV_PAD_H - 4
	t.set_stylebox("normal", "NavButton", nav_normal)
	t.set_stylebox("hover", "NavButton", nav_hover)
	t.set_stylebox("pressed", "NavButton", nav_active)
	t.set_stylebox("hover_pressed", "NavButton", nav_active)
	t.set_stylebox("focus", "NavButton", StyleBoxEmpty.new())
	t.set_font_size("font_size", "NavButton", SIZE_H3 - 1)
	t.set_color("font_color", "NavButton", TEXT_DIM)
	t.set_color("font_hover_color", "NavButton", TEXT)
	t.set_color("font_pressed_color", "NavButton", GOLD)
	t.set_color("font_hover_pressed_color", "NavButton", GOLD)

	# (After phase 89) NavStripButton: a section of the navigation strip under the top bar - square, full height, a thin divider on its
	# right; open (pressed) it takes the drawer's colour with no line under it, so it and its drop-down drawer read as one piece.
	# NavStripActive is the section of the page you're on: gold text over a gold underline.
	for variation in ["NavStripButton", "NavStripActive"]:
		var active: bool = variation == "NavStripActive"
		t.set_type_variation(variation, "Button")
		var strip_normal := _strip_section(Color(0, 0, 0, 0), active)
		var strip_hover := _strip_section(BG_CARD, active)
		var strip_open := _strip_section(NAV_DRAWER_BG, false)
		t.set_stylebox("normal", variation, strip_normal)
		t.set_stylebox("hover", variation, strip_hover)
		t.set_stylebox("pressed", variation, strip_open)
		t.set_stylebox("hover_pressed", variation, strip_open)
		t.set_stylebox("focus", variation, StyleBoxEmpty.new())
		t.set_font("font", variation, heading_font())
		t.set_font_size("font_size", variation, SIZE_H3 - 1)
		t.set_color("font_color", variation, GOLD if active else TEXT_DIM)
		t.set_color("font_hover_color", variation, GOLD_LIGHT if active else TEXT)
		t.set_color("font_pressed_color", variation, GOLD_LIGHT)
		t.set_color("font_hover_pressed_color", variation, GOLD_LIGHT)

	# BigButton / BigPrimary: large start-screen buttons.
	t.set_type_variation("BigButton", "Button")
	t.set_stylebox("normal", "BigButton", box(BG_CARD_ALT, RADIUS_PANEL, BORDER, 1, 48, 20))
	t.set_stylebox("hover", "BigButton", box(BG_HOVER, RADIUS_PANEL, GOLD_DARK, 1, 48, 20))
	t.set_stylebox("pressed", "BigButton", box(BG_CARD, RADIUS_PANEL, GOLD, 1, 48, 20))
	t.set_stylebox("focus", "BigButton", StyleBoxEmpty.new())
	t.set_font("font", "BigButton", heading_font())
	t.set_font_size("font_size", "BigButton", SIZE_H2)
	t.set_type_variation("BigPrimary", "Button")
	t.set_stylebox("normal", "BigPrimary", box(GOLD, RADIUS_PANEL, Color(0, 0, 0, 0), 0, 64, 20))
	t.set_stylebox("hover", "BigPrimary", box(GOLD_LIGHT, RADIUS_PANEL, Color(0, 0, 0, 0), 0, 64, 20))
	t.set_stylebox("pressed", "BigPrimary", box(GOLD_PRESSED, RADIUS_PANEL, Color(0, 0, 0, 0), 0, 64, 20))
	t.set_stylebox("disabled", "BigPrimary", box(GOLD_DARK, RADIUS_PANEL, Color(0, 0, 0, 0), 0, 64, 20))
	t.set_stylebox("focus", "BigPrimary", StyleBoxEmpty.new())
	t.set_font("font", "BigPrimary", heading_font())
	t.set_font_size("font_size", "BigPrimary", SIZE_H2)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(color_name, "BigPrimary", TEXT_ON_GOLD)
		t.set_color(color_name, "BigButton", TEXT)
	t.set_color("font_hover_color", "BigButton", GOLD_LIGHT)
	t.set_color("font_disabled_color", "BigPrimary", GOLD_MUTED_TEXT)

	# SegButton: a two-or-more way toggle ("Take over" / "Create new") - the
	# chosen one fills gold. Give toggle_mode = true and a shared ButtonGroup.
	t.set_type_variation("SegButton", "Button")
	t.set_stylebox("normal", "SegButton", box(BG_CARD, RADIUS_CONTROL, BORDER, 1, 34, 14))
	t.set_stylebox("hover", "SegButton", box(BG_CARD_ALT, RADIUS_CONTROL, GOLD_DARK, 1, 34, 14))
	t.set_stylebox("pressed", "SegButton", box(GOLD, RADIUS_CONTROL, GOLD, 1, 34, 14))
	t.set_stylebox("hover_pressed", "SegButton", box(GOLD, RADIUS_CONTROL, GOLD, 1, 34, 14))
	t.set_stylebox("focus", "SegButton", StyleBoxEmpty.new())
	t.set_font("font", "SegButton", heading_font())
	t.set_font_size("font_size", "SegButton", SIZE_H3)
	t.set_color("font_color", "SegButton", TEXT_DIM)
	t.set_color("font_hover_color", "SegButton", TEXT)
	t.set_color("font_pressed_color", "SegButton", TEXT_ON_GOLD)
	t.set_color("font_hover_pressed_color", "SegButton", TEXT_ON_GOLD)

	# ChipButton: a small square-cut button - a link to a person or screen (inbox), or a switch for a chart line (see link_chip and
	# toggle_chip below). (No longer a pill - the flat restyle.)
	t.set_type_variation("ChipButton", "Button")
	t.set_stylebox("normal", "ChipButton", box(BG_CARD_ALT, RADIUS_SMALL, Color(0, 0, 0, 0), 0, 12, 4))
	t.set_stylebox("hover", "ChipButton", box(BG_HOVER, RADIUS_SMALL, Color(0, 0, 0, 0), 0, 12, 4))
	t.set_stylebox("pressed", "ChipButton", box(BG_HOVER, RADIUS_SMALL, Color(0, 0, 0, 0), 0, 12, 4))
	t.set_stylebox("hover_pressed", "ChipButton", box(BG_HOVER, RADIUS_SMALL, Color(0, 0, 0, 0), 0, 12, 4))
	t.set_stylebox("focus", "ChipButton", StyleBoxEmpty.new())
	t.set_font("font", "ChipButton", heading_font())
	t.set_font_size("font_size", "ChipButton", SIZE_SMALL)
	t.set_color("font_color", "ChipButton", GOLD_LIGHT)
	t.set_color("font_hover_color", "ChipButton", LINK_HOVER)
	t.set_color("font_pressed_color", "ChipButton", GOLD_LIGHT)
	t.set_color("font_hover_pressed_color", "ChipButton", LINK_HOVER)

	# MenuButton (the hamburger): borderless icon-style button.
	t.set_stylebox("normal", "MenuButton", box(Color(0, 0, 0, 0), RADIUS_CONTROL, Color(0, 0, 0, 0), 0, 20, 8))
	t.set_stylebox("hover", "MenuButton", box(BG_CARD_ALT, RADIUS_CONTROL, Color(0, 0, 0, 0), 0, 20, 8))
	t.set_stylebox("pressed", "MenuButton", box(BG_CARD, RADIUS_CONTROL, Color(0, 0, 0, 0), 0, 20, 8))
	t.set_stylebox("focus", "MenuButton", StyleBoxEmpty.new())
	t.set_color("font_color", "MenuButton", TEXT)
	t.set_color("font_hover_color", "MenuButton", GOLD)
	t.set_color("font_pressed_color", "MenuButton", GOLD)

	# LinkButton: clickable text (manager, brand, move names, Remove).
	t.set_color("font_color", "LinkButton", GOLD_LIGHT)
	t.set_color("font_hover_color", "LinkButton", LINK_HOVER)
	t.set_color("font_pressed_color", "LinkButton", GOLD)
	t.set_font_size("font_size", "LinkButton", SIZE_BODY)

	# CheckBox
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", GOLD_LIGHT)
	t.set_color("font_pressed_color", "CheckBox", TEXT)
	t.set_color("font_disabled_color", "CheckBox", TEXT_MUTED)


static func _add_input_styles(t: Theme) -> void:
	var field := box(BG_APP, RADIUS_CONTROL, BORDER, 1, 14, 9)
	var field_focus := box(BG_APP, RADIUS_CONTROL, GOLD, 2, 13, 8)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", field_focus)
	t.set_stylebox("read_only", "LineEdit", field)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_MUTED)
	t.set_color("caret_color", "LineEdit", GOLD)
	t.set_color("selection_color", "LineEdit", GOLD_DARK)
	t.set_font_size("font_size", "LineEdit", SIZE_BODY)


static func _add_panel_styles(t: Theme) -> void:
	# Default PanelContainer: the flat dark panel used by the top bar/sidebar.
	t.set_stylebox("panel", "PanelContainer", box(BG_PANEL, 0, Color(0, 0, 0, 0), 0, 12, 8))

	var top_bar := box(BG_PANEL, 0, BORDER, 0, 24, 10)
	top_bar.border_width_bottom = 1
	t.set_type_variation("TopBarPanel", "PanelContainer")
	t.set_stylebox("panel", "TopBarPanel", top_bar)
	# (After phase 89) With the navigation strip below it, the top bar has no line of its own: the strip's line ends the two together.
	t.set_type_variation("TopBarPanelJoined", "PanelContainer")
	t.set_stylebox("panel", "TopBarPanelJoined", box(BG_PANEL, 0, BORDER, 0, 24, 10))

	var sidebar := box(BG_PANEL, 0, BORDER, 0, 14, SIDEBAR_PAD_V)
	sidebar.border_width_right = 1
	t.set_type_variation("SidebarPanel", "PanelContainer")
	t.set_stylebox("panel", "SidebarPanel", sidebar)

	# Card: the standard content block - a flat square-cut panel with a hairline edge. CardAlt (a block inside a card) and CardRow (a dense
	# list row) have NO border of their own: a lighter fill is enough to set them apart, so a card holding them doesn't read as boxes inside
	# boxes (the flat restyle).
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", box(BG_CARD, RADIUS_PANEL, BORDER, 1, 24, 18))
	t.set_type_variation("CardAlt", "PanelContainer")
	t.set_stylebox("panel", "CardAlt", box(BG_CARD_ALT, RADIUS_SMALL, Color(0, 0, 0, 0), 0, 18, 12))
	# (Phase 73) CardRow: a dense row in a list (the event page's running order) - CardAlt's colours on tight padding.
	t.set_type_variation("CardRow", "PanelContainer")
	t.set_stylebox("panel", "CardRow", box(BG_CARD_ALT, RADIUS_SMALL, Color(0, 0, 0, 0), 0, 14, 7))

	# CardSelected: a Card that has been chosen (e.g. the picked promotion) - a gold edge.
	t.set_type_variation("CardSelected", "PanelContainer")
	t.set_stylebox("panel", "CardSelected", box(BG_CARD_ALT, RADIUS_PANEL, GOLD, 2, 23, 17))

	# Hero: the big header card at the top of a profile - gold underline.
	var hero := box(BG_CARD, RADIUS_PANEL, BORDER, 1, 30, 24)
	hero.border_width_bottom = 3
	t.set_type_variation("Hero", "PanelContainer")
	t.set_stylebox("panel", "Hero", hero)

	# Popups (every dialog in the game)
	var popup := box(BG_CARD_ALT, RADIUS_PANEL, GOLD_DARK, 1, 24, 22)
	popup.shadow_color = Color(0, 0, 0, 0.5)
	popup.shadow_size = 16
	t.set_stylebox("panel", "PopupPanel", popup)


static func _add_tree_styles(t: Theme) -> void:
	t.set_stylebox("panel", "Tree", box(BG_CARD, RADIUS_PANEL, BORDER, 1, 6, 6))
	t.set_stylebox("focus", "Tree", StyleBoxEmpty.new())
	# Rows are square-cut, like a spreadsheet's.
	var selected := box(GOLD_DARK, 0)
	t.set_stylebox("selected", "Tree", selected)
	t.set_stylebox("selected_focus", "Tree", selected)
	t.set_stylebox("hovered", "Tree", box(BG_CARD_ALT, 0))
	t.set_stylebox("hovered_selected", "Tree", selected)
	t.set_stylebox("hovered_selected_focus", "Tree", selected)
	t.set_stylebox("cursor", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("cursor_unfocused", "Tree", StyleBoxEmpty.new())

	var title_bg := box(BG_PANEL, 0, BORDER, 0, 10, 12)
	title_bg.border_width_bottom = 2
	title_bg.border_color = GOLD_DARK
	t.set_stylebox("title_button_normal", "Tree", title_bg)
	t.set_stylebox("title_button_hover", "Tree", title_bg)
	t.set_stylebox("title_button_pressed", "Tree", title_bg)

	t.set_font("font", "Tree", body_font())
	t.set_font_size("font_size", "Tree", SIZE_BODY)
	# Column titles in the plain heading font (screens pass them as written - no longer upper-cased).
	t.set_font("title_button_font", "Tree", heading_font())
	t.set_font_size("title_button_font_size", "Tree", SIZE_SMALL)
	t.set_color("font_color", "Tree", TEXT)
	t.set_color("font_selected_color", "Tree", TEXT)
	t.set_color("title_button_color", "Tree", GOLD)
	t.set_color("guide_color", "Tree", Color(0, 0, 0, 0))

	# Extra breathing room between and inside rows.
	t.set_constant("v_separation", "Tree", 4)
	t.set_constant("inner_item_margin_top", "Tree", 7)
	t.set_constant("inner_item_margin_bottom", "Tree", 7)
	t.set_constant("inner_item_margin_left", "Tree", 10)
	t.set_constant("inner_item_margin_right", "Tree", 10)


## ItemList (used for pick-lists: match entrants, group members, search results).
static func _add_item_list_styles(t: Theme) -> void:
	t.set_stylebox("panel", "ItemList", box(BG_APP, RADIUS_CONTROL, BORDER, 1, 6, 6))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	var selected := box(GOLD_DARK, 0)
	t.set_stylebox("selected", "ItemList", selected)
	t.set_stylebox("selected_focus", "ItemList", selected)
	t.set_stylebox("hovered", "ItemList", box(BG_CARD_ALT, 0))
	t.set_stylebox("hovered_selected", "ItemList", selected)
	t.set_stylebox("hovered_selected_focus", "ItemList", selected)
	t.set_stylebox("cursor", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("cursor_unfocused", "ItemList", StyleBoxEmpty.new())
	t.set_font("font", "ItemList", body_font())
	t.set_font_size("font_size", "ItemList", SIZE_BODY)
	t.set_color("font_color", "ItemList", TEXT)
	t.set_color("font_hovered_color", "ItemList", GOLD_LIGHT)
	t.set_color("font_selected_color", "ItemList", TEXT)
	t.set_color("guide_color", "ItemList", Color(0, 0, 0, 0))
	t.set_constant("v_separation", "ItemList", 4)


static func _add_popup_menu_styles(t: Theme) -> void:
	# PopupMenu is the drop-down list behind every OptionButton and the
	# hamburger menu.
	t.set_stylebox("panel", "PopupMenu", box(BG_CARD_ALT, RADIUS_CONTROL, GOLD_DARK, 1, 8, 8))
	t.set_stylebox("hover", "PopupMenu", box(GOLD_DARK, 0))
	var menu_separator := StyleBoxLine.new()
	menu_separator.color = BORDER
	menu_separator.thickness = 1
	t.set_stylebox("separator", "PopupMenu", menu_separator)
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", TEXT)
	t.set_color("font_separator_color", "PopupMenu", TEXT_MUTED)
	t.set_font_size("font_size", "PopupMenu", SIZE_BODY)
	# Hide the radio-button dots the default theme draws beside dropdown items.
	var blank := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	for icon_name in ["radio_checked", "radio_unchecked", "checked", "unchecked"]:
		t.set_icon(icon_name, "PopupMenu", blank)
	t.set_constant("v_separation", "PopupMenu", 10)
	t.set_constant("item_start_padding", "PopupMenu", 12)
	t.set_constant("item_end_padding", "PopupMenu", 12)


## (After phase 99, from the user's screenshot) SCROLLBARS: a slim rounded bar (SCROLLBAR_WIDTH) that never touches what it scrolls. Every
## ScrollContainer and Tree reserves its scrollbar's whole width beside the content, so each bar's styles carry a TRANSPARENT border of
## SCROLLBAR_GAP on the content side (left for a vertical bar, top for a horizontal one): the content stops that far short of the visible
## bar, everywhere, with no per-screen margins. (ScrollContainer has no theme constant for that gap in 4.7; Tree's own scrollbar margins
## are set below too.)
const SCROLLBAR_WIDTH: int = 8
const SCROLLBAR_GAP: int = 10
# (SCROLL_TRACK and SCROLL_GRABBER are palette colours, with the rest at the top.)


static func _add_scroll_and_misc_styles(t: Theme) -> void:
	for type in ["VScrollBar", "HScrollBar"]:
		var vertical: bool = type == "VScrollBar"
		t.set_stylebox("scroll", type, _scrollbar_style(SCROLL_TRACK, vertical))
		t.set_stylebox("scroll_focus", type, _scrollbar_style(SCROLL_TRACK, vertical))
		t.set_stylebox("grabber", type, _scrollbar_style(SCROLL_GRABBER, vertical))
		t.set_stylebox("grabber_highlight", type, _scrollbar_style(TEXT_MUTED, vertical))
		t.set_stylebox("grabber_pressed", type, _scrollbar_style(GOLD, vertical))
	# A Tree's own scrollbars: inset a little from its panel's edges, clear of the column titles' corner.
	t.set_constant("scrollbar_margin_top", "Tree", 4)
	t.set_constant("scrollbar_margin_bottom", "Tree", 4)
	t.set_constant("scrollbar_margin_right", "Tree", 4)

	var separator := StyleBoxLine.new()
	separator.color = BORDER
	separator.thickness = 1
	t.set_stylebox("separator", "HSeparator", separator)
	t.set_constant("separation", "HSeparator", 20)

	t.set_stylebox("background", "ProgressBar", box(BG_APP, RADIUS_SMALL))
	t.set_stylebox("fill", "ProgressBar", box(GOLD, RADIUS_SMALL))


## One scrollbar part (track or grabber) in `color`: SCROLLBAR_WIDTH of colour across, behind a transparent SCROLLBAR_GAP border on the
## content side (see SCROLLBAR_WIDTH). The corner radius is the gap plus half the bar, so the visible part is rounded at both ends.
static func _scrollbar_style(color: Color, vertical: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0, 0, 0, 0)
	style.set_corner_radius_all(SCROLLBAR_GAP + int(SCROLLBAR_WIDTH / 2.0))
	style.corner_detail = 6
	if vertical:
		style.border_width_left = SCROLLBAR_GAP
		style.content_margin_left = SCROLLBAR_GAP
		style.content_margin_right = SCROLLBAR_WIDTH
	else:
		style.border_width_top = SCROLLBAR_GAP
		style.content_margin_top = SCROLLBAR_GAP
		style.content_margin_bottom = SCROLLBAR_WIDTH
	return style


# --- Node helpers --------------------------------------------------------------

## A Label with an optional theme variation ("H1", "Dim", "Caption", ...).
static func label(text: String, variation: String = "") -> Label:
	var node := Label.new()
	node.text = text
	if variation != "":
		node.theme_type_variation = variation
	return node


## A small dim label, e.g. "Current ability" over its value. (Since the heading change after step 4, as written: it was ALL CAPS and
## letter-spaced - "CURRENT ABILITY" - which the user found as cheap-looking as the old pills.)
static func caption(text: String) -> Label:
	return label(text, "Caption")


## A card's title: the heading font at a little over body size, in the text colour.
static func section_title(text: String) -> Label:
	return label(text, "SectionTitle")


## A rounded card. Add your content as a child (usually a VBoxContainer).
## variation: "Card", "CardAlt" or "Hero".
static func card(variation: String = "Card") -> PanelContainer:
	var node := PanelContainer.new()
	node.theme_type_variation = variation
	return node


## A card with a title (section_title) and an empty VBoxContainer body
## already set up. Fetch the body with card_body(card) and add your rows
## to that.
static func titled_card(title: String, variation: String = "Card") -> PanelContainer:
	var node := card(variation)
	var body := VBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", 10)
	node.add_child(body)
	if title != "":
		body.add_child(section_title(title))
	return node


## The VBoxContainer inside a card made by titled_card().
static func card_body(titled: PanelContainer) -> VBoxContainer:
	return titled.get_node("Body") as VBoxContainer


## A small TAG of coloured text, e.g. Face / Injured / Champion. (The flat restyle, from the user's "the pills look cheap and childish":
## it was a fully rounded, outlined pill in letter-spaced capitals; now a square-cut faint tint of its colour, no outline, the text as
## written.)
static func badge(text: String, color: Color) -> PanelContainer:
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", box(Color(color.r, color.g, color.b, 0.14), RADIUS_SMALL, Color(0, 0, 0, 0), 0, 8, 2))
	var text_label := label(text, "Badge")
	text_label.add_theme_color_override("font_color", color)
	tag.add_child(text_label)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tag


## A horizontal bar showing `value` inside min_value..max_value, coloured by
## tier (see stat_color) unless a colour is given.
static func stat_bar(
	value: float, width: float = 120.0, color: Color = Color(0, 0, 0, 0),
	min_value: float = 0.0, max_value: float = 100.0
) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = min_value
	bar.max_value = max_value
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(width, 10)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill_color: Color = color if color.a > 0.0 else stat_color(value)
	bar.add_theme_stylebox_override("fill", box(fill_color, RADIUS_SMALL))
	return bar


## A row of `total` small pills with the first `level + 1` lit - a
## gauge for the five tiers (level 0 = Low lights one pill, 4 = Excellent
## lights all five). Shows a tier without exposing any raw number.
static func pip_meter(level: int, color: Color, total: int = 5) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for i in range(total):
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(38, 10)
		pip.add_theme_stylebox_override("panel", box(color if i <= level else BORDER, RADIUS_SMALL))
		row.add_child(pip)
	return row


## Big number over a small caption - e.g. "12" / "DEFENCES".
static func stat_tile(caption_text: String, value_text: String, color: Color = TEXT) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	var value_label := label(value_text, "H1")
	value_label.add_theme_color_override("font_color", color)
	column.add_child(value_label)
	column.add_child(caption(caption_text))
	return column


## (Phase 119) A kv value longer than this wraps instead of staying on one line: a rival's three TV deals, or the shows yours is up against,
## came to 1,300-1,600 px, which made their card - and so the whole page - wider than the screen.
const KV_WRAP_LENGTH: int = 60
const KV_WRAP_MIN_WIDTH: float = 360.0


## "Label:  value" on one line - dim label, normal value.
static func kv(label_text: String, value_text: String, value_color: Color = TEXT) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(label(label_text + ":", "Dim"))
	var value_label := label(value_text)
	value_label.add_theme_color_override("font_color", value_color)
	if value_text.length() > KV_WRAP_LENGTH:
		value_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		value_label.custom_minimum_size.x = KV_WRAP_MIN_WIDTH
		value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(row.get_child(0) as Control).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(value_label)
	return row


## (Phase 66: page_header is gone - no screen draws its own title any more. The page's heading is the top bar's context strip: see
## UIManager.set_context and the frames below.)

## A compact gauge for a frame's action strip (phase 66 - what used to sit on the right of a detail page's hero card): a caption and a
## coloured value side by side, e.g. "CHEMISTRY  Great", with an optional extra control (a pip meter) after them.
static func meta_gauge(caption_text: String, value_text: String, color: Color, extra: Control = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var cap := caption(caption_text)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cap)
	var value_label := label(value_text, "H3")
	value_label.add_theme_color_override("font_color", color)
	value_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value_label)
	if extra != null:
		extra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(extra)
	return row


# --- The top bar (phase 66; the unified search / title header, phase 71) -----------------------------------------

## (Phase 71) The top bar's sizes: the bar itself, the promotion badge (a square), and the unified search / title header - its height,
## and the narrowest it may get before the fixed blocks around it would have to give way (they never do: its lines ellipsise instead).
const TOP_BAR_HEIGHT: int = 96
const TOP_BAR_BADGE_SIZE: int = 60
const SEARCH_HEADER_HEIGHT: int = 64
const SEARCH_HEADER_MIN_WIDTH: int = 260
## (After phase 89) The navigation strip under the top bar (the top-bar navigation style): its height, and the colour an open section
## shares with its drop-down drawer.
const NAV_STRIP_HEIGHT: int = 54
static var NAV_DRAWER_BG: Color = PALETTE_DARK["BG_CARD_ALT"]   # (follows BG_CARD_ALT - apply_palette)


## One section of the navigation strip: square, a divider on the right, and (the page you're on) a gold underline.
static func _strip_section(bg: Color, underline: bool) -> StyleBoxFlat:
	var style := box(bg, 0, BORDER, 0, 12, 10)
	style.border_width_right = 1
	if underline:
		style.border_width_bottom = 3
		style.border_color = GOLD
		# (The divider stays the border colour: a second, 1px box would be needed for two colours, so the active one just loses it.)
		style.border_width_right = 0
	return style


## The navigation strip itself: the top bar's colour, a line under it (the top bar above loses its own - "TopBarPanelJoined").
static func nav_strip_style() -> StyleBoxFlat:
	var style := box(BG_PANEL, 0, BORDER, 0, 0, 0)
	style.border_width_bottom = 1
	return style


## (After phase 89) Styles a navigation section's PopupMenu as a DRAWER hanging from the strip: square, the open section's colour, no top
## edge (it continues the section above), a border down the sides and along the bottom, roomy rows and gold on hover.
static func style_drawer(popup: PopupMenu) -> void:
	var panel := box(NAV_DRAWER_BG, 0, BORDER, 0, 0, 8)
	panel.border_width_left = 1
	panel.border_width_right = 1
	panel.border_width_bottom = 1
	panel.shadow_color = Color(0, 0, 0, 0.35)
	panel.shadow_size = 10
	panel.shadow_offset = Vector2(0, 6)
	popup.add_theme_stylebox_override("panel", panel)
	var hover := box(BG_CARD, 0, GOLD, 0)
	hover.border_width_left = 3
	popup.add_theme_stylebox_override("hover", hover)
	popup.add_theme_font_override("font", heading_font())
	popup.add_theme_font_size_override("font_size", SIZE_BODY)
	popup.add_theme_color_override("font_color", TEXT)
	popup.add_theme_color_override("font_hover_color", GOLD_LIGHT)
	popup.add_theme_color_override("font_separator_color", TEXT_DIM)
	popup.add_theme_constant_override("v_separation", 18)
	popup.add_theme_constant_override("item_start_padding", 18)
	popup.add_theme_constant_override("item_end_padding", 18)
	popup.add_theme_stylebox_override("separator", _drawer_separator())


## How far a drawer's popup window reaches past the drawer itself for its shadow, as (left, top) in `position` and (right, bottom) in `size`.
static func drawer_shadow_insets(popup: PopupMenu) -> Rect2:
	var panel: StyleBoxFlat = popup.get_theme_stylebox("panel") as StyleBoxFlat
	if panel == null or panel.shadow_size <= 0:
		return Rect2()
	var s: float = panel.shadow_size
	var o: Vector2 = panel.shadow_offset
	return Rect2(maxf(s - o.x, 0.0), maxf(s - o.y, 0.0), maxf(s + o.x, 0.0), maxf(s + o.y, 0.0))


static func _drawer_separator() -> StyleBoxLine:
	var line := StyleBoxLine.new()
	line.color = BORDER
	line.thickness = 1
	line.grow_begin = -12
	line.grow_end = -12
	return line


## The top bar's search box - (phase 71) the unified search / title header: a dark inset with a hairline border, a little brighter under
## the mouse, gold while you are typing a search.
static func search_box_style(focused: bool = false, hovered: bool = false) -> StyleBoxFlat:
	var edge: Color = GOLD if focused else (TEXT_MUTED if hovered else BORDER)
	return box(BG_APP, RADIUS_CONTROL, edge, 1, 18, 6)


## (Phase 71) The frame round the top bar's promotion badge: a card-coloured square edged in the promotion's accent colour.
static func entity_badge_style(accent: Color) -> StyleBoxFlat:
	return box(BG_CARD, RADIUS_CONTROL, accent, 2, 4, 4)


## A row of tab buttons (the SegButton style) for switching views inside a screen. `names` are
## the tabs, `selected` the one that starts lit, and `on_change` is called with the chosen tab's
## name when one is clicked. Screens rebuild only their tab body on a change (never the whole
## scene) and remember the choice with UIManager.set_tab().
static func tab_bar(names: Array, selected: String, on_change: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var group := ButtonGroup.new()
	for tab_name in names:
		var button := Button.new()
		button.text = tab_name
		button.theme_type_variation = "SegButton"
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = tab_name == selected
		# .bind gives each button its own tab name (a plain closure in a loop would share one).
		button.pressed.connect(on_change.bind(tab_name))
		row.add_child(button)
	return row


## FOLDER TABS: tabs joined to one large panel, like the dividers of a folder - for a page whose tabs are its main content (the wrestler
## profile). The tabs sit on a strip whose bottom edge is the panel's top edge; the selected tab is the panel's colour with a gold top
## edge and covers that line, so it reads as part of the panel; the others are darker and sit behind. Switching tabs calls `on_change`
## (the screen rebuilds only the panel's content - the "body"). Returns {"root": VBoxContainer (add it to the page), "body":
## VBoxContainer (fill it), "strip": HBoxContainer (the tabs)}.
## "trailing" in the result is an HBoxContainer at the right end of the strip (after a spacer) for a page's badges and action buttons, which
## then sit on the tab line instead of taking a row of their own.
## `page_strip` false is for a small folder inside a popup or a side panel, whose strip needs no room for a page's buttons (folder_strip_height).
static func folder_tabs(names: Array, selected: String, on_change: Callable, page_strip: bool = true) -> Dictionary:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	fill(root)
	# The strip: its bottom border is the panel's top edge (drawn first, so the selected tab can cover it).
	var strip_panel := PanelContainer.new()
	var strip_line := StyleBoxFlat.new()
	strip_line.bg_color = Color(0, 0, 0, 0)
	strip_line.border_width_bottom = 1
	strip_line.border_color = BORDER
	strip_panel.add_theme_stylebox_override("panel", strip_line)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 4)
	if page_strip:
		strip.custom_minimum_size.y = folder_strip_height()
	strip_panel.add_child(strip)
	root.add_child(strip_panel)
	var group := ButtonGroup.new()
	for tab_name in names:
		var tab := Button.new()
		tab.text = tab_name
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = tab_name == selected
		tab.focus_mode = Control.FOCUS_NONE
		tab.add_theme_font_override("font", heading_font())
		tab.add_theme_font_size_override("font_size", SIZE_BODY)
		tab.add_theme_color_override("font_color", TEXT_DIM)
		tab.add_theme_color_override("font_hover_color", TEXT)
		tab.add_theme_color_override("font_pressed_color", GOLD_LIGHT)
		tab.add_theme_color_override("font_hover_pressed_color", GOLD_LIGHT)
		tab.add_theme_stylebox_override("normal", _folder_tab_style(BG_APP, false))
		tab.add_theme_stylebox_override("hover", _folder_tab_style(BG_CARD_ALT, false))
		tab.add_theme_stylebox_override("pressed", _folder_tab_style(BG_PANEL, true))
		tab.add_theme_stylebox_override("hover_pressed", _folder_tab_style(BG_PANEL, true))
		tab.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		# .bind gives each tab its own name (a plain closure in a loop would share one).
		tab.pressed.connect(on_change.bind(tab_name))
		# Tabs hug the panel's edge even when the buttons at the right make the strip taller.
		tab.size_flags_vertical = Control.SIZE_SHRINK_END
		strip.add_child(tab)
	# Room at the right of the strip for the page's badges and buttons. They sit at the top of the strip with a clear gap above the panel's
	# edge (FOLDER_ACTION_GAP) - flush on the line they looked as if they were touching the panel.
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_child(spacer)
	var trailing_margin := MarginContainer.new()
	trailing_margin.add_theme_constant_override("margin_bottom", FOLDER_ACTION_GAP)
	trailing_margin.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	strip.add_child(trailing_margin)
	var trailing := HBoxContainer.new()
	trailing.add_theme_constant_override("separation", 10)
	trailing_margin.add_child(trailing)
	# A filter for the panel's content is a TAB of its own at the right end (filter_tab), joined to the panel like the others so it reads
	# as filtering what is inside.
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 4)
	filters.size_flags_vertical = Control.SIZE_SHRINK_END
	strip.add_child(filters)
	# The panel: no top border (the strip's line is its top edge), rounded at the bottom.
	var panel := PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = BG_PANEL
	panel_style.border_color = BORDER
	panel_style.border_width_left = 1
	panel_style.border_width_right = 1
	panel_style.border_width_bottom = 1
	panel_style.corner_radius_bottom_left = RADIUS_PANEL
	panel_style.corner_radius_bottom_right = RADIUS_PANEL
	panel_style.corner_radius_top_right = RADIUS_PANEL
	panel_style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", panel_style)
	fill(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	fill(body)
	panel.add_child(body)
	root.add_child(panel)
	return {"root": root, "body": body, "strip": strip, "trailing": trailing, "filters": filters}


## Gap between a folder's action buttons and the panel's top edge.
const FOLDER_ACTION_GAP: int = 10


## (Phase 119) Every page's tab strip is this tall, buttons or not: room for an action button (gold or plain, whichever font is taller, with
## its 10 px of padding above and below) and the gap under it. A strip used to be only as tall as what was in it, so a tab without the page's button (Events'
## Archive), and every page with none, sat a few pixels higher than the rest. Measured from the font, as that differs by computer.
static func folder_strip_height() -> float:
	return ceilf(maxf(heading_font().get_height(SIZE_H3), body_font().get_height(SIZE_BODY))) + 20.0 + FOLDER_ACTION_GAP


## A FILTER TAB: a right-aligned folder tab holding a caption and a drop-down (or any small control), joined to the panel like a selected
## tab but with a teal top edge instead of gold - so it is plainly a filter on the panel's contents, not another page. Add it to a folder's
## "filters" box: folder["filters"].add_child(UITheme.filter_tab("Show", dropdown)).
static func filter_tab(caption_text: String, control: Control) -> PanelContainer:
	var tab := PanelContainer.new()
	var style: StyleBoxFlat = _folder_tab_style(BG_PANEL, true)
	style.border_color = TEAL
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	style.content_margin_left = 18
	style.content_margin_right = 10
	tab.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	tab.add_child(row)
	var cap := caption(caption_text)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cap)
	# The drop-down loses its own box: the tab is its frame.
	if control is Button:
		for state in ["normal", "hover", "pressed", "focus"]:
			var flat: StyleBoxFlat = box(Color(0, 0, 0, 0) if state != "hover" else BG_CARD_ALT, RADIUS_SMALL, Color(0, 0, 0, 0), 0, 10, 4)
			control.add_theme_stylebox_override(state, flat)
		control.add_theme_color_override("font_color", TEXT)
		control.add_theme_font_override("font", heading_font())
		control.add_theme_font_size_override("font_size", SIZE_BODY)
		control.focus_mode = Control.FOCUS_NONE
		control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	return tab


## folder_tabs for a screen whose content is laid out in its scene (or already built): moves every current child of `page_box` into the new
## panel's body, in order (node references stay valid), and puts the folder in `page_box`. Returns folder_tabs' Dictionary - add buttons or
## filters to "trailing".
static func folder_wrap(page_box: VBoxContainer, names: Array, selected: String, on_change: Callable) -> Dictionary:
	var folder: Dictionary = folder_tabs(names, selected, on_change)
	var body: VBoxContainer = folder["body"]
	for child in page_box.get_children():
		page_box.remove_child(child)
		body.add_child(child)
	page_box.add_child(folder["root"])
	return folder


## One folder tab: rounded at the top. The selected one is the panel's colour with a gold top edge and reaches 1px down over the strip's line
## (expand_margin_bottom), so it joins the panel; the others have a hairline border and sit behind.
## (After phase 89) An ACTION TAB: a button shaped like an unselected folder tab, for a folder's "filters" box at the right end of the strip
## - an action on the panel's contents (the Inbox's Mark All Read / Delete Read) that reads as part of the tab row. `danger` makes its text red.
static func folder_action_tab(text: String, danger: bool = false) -> Button:
	var tab := Button.new()
	tab.text = text
	tab.focus_mode = Control.FOCUS_NONE
	tab.size_flags_vertical = Control.SIZE_SHRINK_END
	tab.add_theme_font_override("font", heading_font())
	tab.add_theme_font_size_override("font_size", SIZE_BODY)
	tab.add_theme_color_override("font_color", RED if danger else TEXT_DIM)
	tab.add_theme_color_override("font_hover_color", DANGER_TEXT_HOVER if danger else GOLD_LIGHT)
	tab.add_theme_color_override("font_pressed_color", GOLD_LIGHT)
	tab.add_theme_stylebox_override("normal", _folder_tab_style(BG_APP, false))
	tab.add_theme_stylebox_override("hover", _folder_tab_style(BG_CARD_ALT, false))
	tab.add_theme_stylebox_override("pressed", _folder_tab_style(BG_CARD, false))
	tab.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return tab


## (After phase 89) Narrows every tab in a folder strip (and its action tabs) - for a strip with many tabs that would otherwise run past the
## page's edge (the Inbox's eleven categories at a large interface size, or beside the sidebar).
static func compact_folder_tabs(strip: Control, margin: int = 14) -> void:
	for node in strip.find_children("*", "Button", true, false):
		for style_name in ["normal", "hover", "pressed", "hover_pressed"]:
			var style: StyleBoxFlat = (node as Button).get_theme_stylebox(style_name) as StyleBoxFlat
			if style == null:
				continue
			var narrow: StyleBoxFlat = style.duplicate()
			narrow.content_margin_left = margin
			narrow.content_margin_right = margin
			(node as Button).add_theme_stylebox_override(style_name, narrow)


static func _folder_tab_style(bg: Color, selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.corner_radius_top_left = RADIUS_CONTROL
	style.corner_radius_top_right = RADIUS_CONTROL
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	if selected:
		style.border_color = GOLD
		style.border_width_top = 3
		style.expand_margin_bottom = 1
	else:
		style.border_color = BORDER
		style.border_width_top = 1
		style.border_width_left = 1
		style.border_width_right = 1
	return style


## (Since the folder-tabs change: a page WITH tabs gets folder_tabs - the tabs joined to one large panel, with the badges and buttons at the
## right end of the tab strip; the panel's inside is "body". Without tabs, the strip below is used as before.)
## The LOCKED FRAME every screen is built in: a static page that fills the window - one strip with the tab bar on the left, then the page's
## META badges (status, type, brand... - phase 66), and the screen's action buttons / compact gauges on the right, then a body that fills the
## rest. Nothing on the page scrolls except what a screen puts inside the body (a Tree, or scroll_body()). There is NO title banner: the
## screen's title and subtitle go to the top bar's context strip (UIManager.set_context - `category` "" lets UIManager work it out), so the
## tabs and the content start at the very top of the page. The strip hides itself while it has nothing in it. Returns {"page": VBoxContainer
## (add it to the screen), "bar": HBoxContainer (the tab bar, or null for no tabs), "meta": HBoxContainer (badges), "actions": HBoxContainer
## (buttons), "body": VBoxContainer (fill it)}.
static func locked_page(title: String, subtitle: String, tabs: Array, selected: String, on_change: Callable, category: String = "") -> Dictionary:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	fill(page)
	UIManager.set_context(title, subtitle, category)
	# With tabs: FOLDER TABS (folder_tabs) - the tabs joined to one large panel, the page's badges and buttons at the right end of the tab
	# strip, and the panel's inside as the body.
	if not tabs.is_empty():
		var folder: Dictionary = folder_tabs(tabs, selected, on_change)
		var trailing: HBoxContainer = folder["trailing"]
		var folder_meta := HBoxContainer.new()
		folder_meta.add_theme_constant_override("separation", 10)
		folder_meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		trailing.add_child(folder_meta)
		var folder_actions := HBoxContainer.new()
		folder_actions.add_theme_constant_override("separation", 10)
		folder_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		trailing.add_child(folder_actions)
		page.add_child(folder["root"])
		return {"page": page, "bar": folder["strip"], "meta": folder_meta, "actions": folder_actions, "body": folder["body"]}
	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 16)
	var bar: HBoxContainer = null
	if not tabs.is_empty():
		bar = tab_bar(tabs, selected, on_change)
		bar_row.add_child(bar)
	var meta := HBoxContainer.new()
	meta.add_theme_constant_override("separation", 10)
	meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_row.add_child(meta)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_row.add_child(spacer)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_row.add_child(actions)
	page.add_child(bar_row)
	# An empty strip (no tabs, badges or buttons) would only be a gap at the top of the page.
	bar_row.visible = bar != null
	var show_strip: Callable = func(_node: Node) -> void: bar_row.visible = true
	meta.child_entered_tree.connect(show_strip)
	actions.child_entered_tree.connect(show_strip)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	fill(body)
	page.add_child(body)
	return {"page": page, "bar": bar, "meta": meta, "actions": actions, "body": body}


## Empties `page` (a screen's `Page` node) and builds a locked frame into it (see locked_page). Screens call this at the top of their rebuild function.
static func rebuild_frame(page: VBoxContainer, title: String, subtitle: String, tabs: Array, selected: String, on_change: Callable, category: String = "") -> Dictionary:
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	var frame: Dictionary = locked_page(title, subtitle, tabs, selected, on_change, category)
	page.add_child(frame["page"])
	return frame


## A locked frame with NO tabs whose whole body is one internal scroll: for a screen that is a single column of cards (a detail page, a dashboard).
## Returns {"page", "meta" (badges), "actions" (buttons / gauges for the top strip), "content" (the VBox to build into)}. Nothing outside
## `content` scrolls, and there is no title banner (phase 66) - the strip only appears once something is put in it.
static func scroll_frame(page: VBoxContainer, title: String, subtitle: String = "", category: String = "") -> Dictionary:
	var frame: Dictionary = rebuild_frame(page, title, subtitle, [], "", Callable(), category)
	var content: VBoxContainer = scroll_body(frame["body"])
	content.add_theme_constant_override("separation", 24)
	frame["content"] = content
	return frame


## Makes a Tree (or any control) fill the space its container has left, so the control scrolls inside itself.
static func fill_tree(tree: Tree, min_height: float = 120.0) -> void:
	fill(tree)
	tree.custom_minimum_size = Vector2(0, min_height)


## Makes `control` and every container above it up to (and including) `top` fill the space available - so a Tree inside a card inside a tab body
## takes the whole body and scrolls inside itself.
static func fill_chain(control: Control, top: Control) -> void:
	var node: Node = control
	while node is Control:
		fill(node)
		if node == top:
			break
		node = node.get_parent()


## A scrolling area (vertical only) filling `parent`; returns the VBoxContainer to add content to. The one place a locked-frame tab body may scroll.
static func scroll_body(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fill(scroll)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 12)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	parent.add_child(scroll)
	return inner


## A small square-cut button in `color` that acts as a link (an inbox message's people, titles and groups). Connect its `pressed` signal.
static func link_chip(text: String, color: Color = GOLD_LIGHT) -> Button:
	var chip := Button.new()
	chip.text = text
	chip.theme_type_variation = "ChipButton"
	chip.add_theme_color_override("font_color", color)
	chip.add_theme_color_override("font_hover_color", toward_text(color, 0.35))
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return chip


## A square-cut toggle (a chart line, a search category): dim when off; when on, a tint of `color` with a bar of it along the bottom.
## Connect `toggled`. (Was a pill - the flat restyle.)
static func toggle_chip(text: String, color: Color, on: bool) -> Button:
	var chip := Button.new()
	chip.text = text
	chip.theme_type_variation = "ChipButton"
	chip.toggle_mode = true
	chip.button_pressed = on
	var lit: StyleBoxFlat = box(Color(color.r, color.g, color.b, 0.18), RADIUS_SMALL, color, 0, 14, 4)
	lit.border_width_bottom = 2
	var lit_hover: StyleBoxFlat = box(Color(color.r, color.g, color.b, 0.28), RADIUS_SMALL, color, 0, 14, 4)
	lit_hover.border_width_bottom = 2
	chip.add_theme_stylebox_override("normal", box(BG_CARD, RADIUS_SMALL, Color(0, 0, 0, 0), 0, 14, 5))
	chip.add_theme_stylebox_override("hover", box(BG_CARD_ALT, RADIUS_SMALL, Color(0, 0, 0, 0), 0, 14, 5))
	chip.add_theme_stylebox_override("pressed", lit)
	chip.add_theme_stylebox_override("hover_pressed", lit_hover)
	chip.add_theme_color_override("font_color", TEXT_MUTED)
	chip.add_theme_color_override("font_hover_color", TEXT_DIM)
	chip.add_theme_color_override("font_pressed_color", toward_text(color, 0.25))
	chip.add_theme_color_override("font_hover_pressed_color", toward_text(color, 0.4))
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return chip


## Makes a control take all the space it is given (both directions) inside a container.
static func fill(control: Control) -> void:
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_EXPAND_FILL


## A square "logo" showing a promotion's initials on its accent colour (barely rounded since the flat restyle).
static func monogram(text: String, color: Color, side: float = 64.0) -> Control:
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(side, side)
	tile.add_theme_stylebox_override("panel", box(color, RADIUS_PANEL))
	var initials := Label.new()
	initials.text = text
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	initials.add_theme_font_override("font", heading_font())
	# Longer abbreviations get smaller text so they still fit the tile.
	initials.add_theme_font_size_override("font_size", int(side * (0.40 if text.length() <= 2 else (0.32 if text.length() == 3 else 0.26))))
	initials.add_theme_color_override("font_color", TEXT_ON_GOLD)
	tile.add_child(initials)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tile


## Makes a control and everything inside it ignore the mouse, so clicks fall
## through to a clickable card that contains it.
static func ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		ignore_mouse(child)


## A whole number with thousands separators: 1234567 -> "1,234,567".
static func number(value: int) -> String:
	var digits: String = str(absi(value))
	var text: String = ""
	var count: int = 0
	for i in range(digits.length() - 1, -1, -1):
		text = digits[i] + text
		count += 1
		if count % 3 == 0 and i > 0:
			text = "," + text
	return ("-" if value < 0 else "") + text


## Whole dollars: 1234567 -> "$1,234,567", -500 -> "-$500".
static func money(amount: int) -> String:
	return ("-$" if amount < 0 else "$") + number(absi(amount))


## A compact form for tight spaces: 1234567 -> "$1.2M", 45000 -> "$45k", 800 -> "$800".
static func money_short(amount: int) -> String:
	var sign_text: String = "-" if amount < 0 else ""
	var value: float = absf(float(amount))
	if value >= 1000000.0:
		return "%s$%.1fM" % [sign_text, value / 1000000.0]
	if value >= 10000.0:
		return "%s$%dk" % [sign_text, int(round(value / 1000.0))]
	if value >= 1000.0:
		return "%s$%.1fk" % [sign_text, value / 1000.0]
	return "%s$%d" % [sign_text, int(value)]


## "1 show" / "3 shows" - adds an "s" unless count is exactly 1 ("es" after ch, sh, s and x:
## "2 matches").
static func plural(count: int, word: String) -> String:
	var ending: String = "s"
	if word.ends_with("ch") or word.ends_with("sh") or word.ends_with("s") or word.ends_with("x"):
		ending = "es"
	return "%d %s%s" % [count, word, "" if count == 1 else ending]


## Colour for each kind of storyline (Feud, Title Chase, Betrayal, Push).
static func storyline_color(kind: String) -> Color:
	match kind:
		"Feud":
			return RED
		"Title Chase":
			return GOLD
		"Betrayal":
			return PURPLE
		"Push":
			return GREEN
		"Who's Behind the Mask?", "Mask vs. Hair":
			return TEAL
		# (Phase 86) The teamed angles and the stable swerve.
		"The Mentor's Shadow", "Can They Co-Exist?":
			return ORANGE
		"The Mole / Infiltration", "Corporate Mandate":
			return PURPLE
	return TEXT_DIM


## Colour for a finished storyline's grade.
static func grade_color(grade: String) -> Color:
	match grade:
		"Classic":
			return GOLD
		"Success":
			return GREEN
		"Mixed":
			return YELLOW
		"Flop":
			return RED
	return TEXT_DIM


## Makes a button the gold call-to-action pill.
## (Phase 76) A TV time slot's colour: prime time gold, afternoon teal, late night dim.
static func slot_color(slot: String) -> Color:
	match slot:
		"Prime Time":
			return GOLD_LIGHT
		"Graveyard / Late Night":
			return TEXT_DIM
	return TEAL


static func make_primary(button: Button) -> void:
	button.theme_type_variation = "PrimaryButton"


## Makes a button the red destructive-action style.
static func make_danger(button: Button) -> void:
	button.theme_type_variation = "DangerButton"
