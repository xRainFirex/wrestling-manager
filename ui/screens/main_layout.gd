extends Control

## Attach to MainLayout root. This becomes the game's Main Scene - it never
## reloads. Navigation (the top bar's menus by default, or the sidebar - see
## "Top-bar navigation" below) swaps what's shown in ContentArea via
## UIManager, rather than changing the whole scene.
##
## All colours, fonts and styles live in UITheme (ui/ui_theme.gd) - this
## script just builds the theme once, applies it to the root (where it
## cascades to every screen and popup), and lays out the app shell.

## Sidebar items organized into groups. Each group has an optional "title"
## (shown as a small label above its items - blank means no label, just a
## separator) and a list of items (name + scene path). An empty "scene"
## means that section doesn't have a real screen yet - clicking it shows a
## "Coming Soon" placeholder instead. Add real paths here as we build each
## section out.
const NAV_GROUPS: Array[Dictionary] = [
	{"title": "", "items": [
		{"name": "Home", "scene": "res://ui/screens/home_screen.tscn"},
	]},
	{"title": "", "items": [
		{"name": "Inbox", "scene": "res://ui/screens/inbox_screen.tscn"},
	]},
	{"title": "Personnel", "items": [
		{"name": "Roster", "scene": "res://ui/screens/roster_screen.tscn"},
		# (One item for both since the folder-tabs change: the screen has Tag Teams and Stables tabs - see factions_screen.gd.)
		{"name": "Tag Teams & Stables", "scene": "res://ui/screens/tag_teams_screen.tscn"},
		{"name": "Brands", "scene": "res://ui/screens/brands_screen.tscn"},
		{"name": "Locker Room", "scene": "res://ui/screens/locker_room_screen.tscn"},
		{"name": "Staff", "scene": "res://ui/screens/staff_screen.tscn"},
		{"name": "Training", "scene": "res://ui/screens/training_screen.tscn"},
		{"name": "Medical", "scene": "res://ui/screens/medical_screen.tscn"},
	]},
	{"title": "Creative", "items": [
		{"name": "Storylines", "scene": "res://ui/screens/storylines_screen.tscn"},
		{"name": "Feuds", "scene": "res://ui/screens/feuds_screen.tscn"},
		{"name": "Events", "scene": "res://ui/screens/events_screen.tscn"},
		{"name": "Tournaments", "scene": "res://ui/screens/tournaments_screen.tscn"},
		{"name": "Titles", "scene": "res://ui/screens/titles_screen.tscn"},
	]},
	{"title": "Talent", "items": [
		{"name": "Free Agency", "scene": "res://ui/screens/free_agency_screen.tscn"},
		{"name": "Alumni", "scene": "res://ui/screens/alumni_screen.tscn"},
	]},
	{"title": "Business", "items": [
		{"name": "Boardroom", "scene": "res://ui/screens/boardroom_screen.tscn"},
		{"name": "Rivals", "scene": "res://ui/screens/rivals_screen.tscn"},
		{"name": "Internet", "scene": "res://ui/screens/internet_screen.tscn"},
		{"name": "Finances", "scene": "res://ui/screens/finances_screen.tscn"},
		{"name": "Development", "scene": "res://ui/screens/development_screen.tscn"},
	]},
]

const SIDEBAR_WIDTH: int = 290
const CONTENT_MARGIN_SIDE: int = 40
const CONTENT_MARGIN_TOP: int = 32
const CONTENT_MARGIN_BOTTOM: int = 28

@onready var sidebar_list: VBoxContainer = $RootVBox/BodyHBox/SidebarPanel/Sidebar/SidebarList
@onready var sidebar_scroll: ScrollContainer = $RootVBox/BodyHBox/SidebarPanel/Sidebar
@onready var content_area: MarginContainer = $RootVBox/BodyHBox/ContentArea
@onready var sim_button: Button = $RootVBox/TopBarPanel/TopBar/SimButton
@onready var date_label: Label = $RootVBox/TopBarPanel/TopBar/DateLabel
@onready var hamburger_menu: MenuButton = $RootVBox/TopBarPanel/TopBar/HamburgerMenu
@onready var search_line_edit: LineEdit = $RootVBox/TopBarPanel/TopBar/SearchLineEdit
@onready var top_bar: HBoxContainer = $RootVBox/TopBarPanel/TopBar
@onready var top_bar_panel: PanelContainer = $RootVBox/TopBarPanel
@onready var sidebar_panel: PanelContainer = $RootVBox/BodyHBox/SidebarPanel
@onready var background: ColorRect = $Background

var nav_button_group: ButtonGroup = ButtonGroup.new()
var _nav_buttons: Dictionary = {}     # scene path -> its sidebar button (kept so history can re-highlight it)
var _back_button: Button = null       # the top bar's browser-style history buttons
var _forward_button: Button = null
var _history_menu: PopupMenu = null   # the right-click list of recent pages
var _history_menu_goes_back: bool = true
var _home_button: Button = null   # kept so we can re-highlight Home after a load / new game
var _inbox_button: Button = null  # kept so its label can show the unread count
## (Phase 103) The search results drop-down under the top bar's search box (ui/search_dropdown.gd), while it is showing.
const SEARCH_DROPDOWN = preload("res://ui/search_dropdown.gd")
var _search_dropdown: PanelContainer = null
var _current_toast: Control = null   # only one toast is shown at a time
var _start_screen: Control = null    # the start-screen overlay, while it's showing
var _sim_modal: SimProcessingModal = null   # the day-advance modal, while a day is being simmed

# Top-bar identity widgets (the promotion's name/logo colour and the booker),
# refreshed by _refresh_identity() whenever a game starts or loads.
var _logo_slot: PanelContainer = null   # the promotion's badge: its logo, or its monogram (phase 71 - it replaced the name / booker block)
var _logo_hint: Label = null            # the monogram ("ACW"), shown when the promotion has no logo
var _logo_rect: TextureRect = null      # the promotion's actual logo (a mod's Importer.build_promotion), when there is one
# (Phase 71) The unified search / title header - FM24's search box that IS the page heading (see _build_search_header). Idle, it shows
# the page's title over `CATEGORY • subtitle` (UIManager.get_context); clicked, the same box becomes the search field.
var _search_header: PanelContainer = null
var _header_idle: VBoxContainer = null
var _header_title: Label = null
var _header_category: Label = null
var _header_subtitle: Label = null
var _header_hovered: bool = false
## The amber "Nothing booked: in N days" note left of the date (built in _style_top_bar; null until then).
var _empty_card_note: Button = null


func _ready() -> void:
	_apply_theme()
	UIManager.register_content_area(content_area)
	UIManager.register_overlay_host(self)
	UIManager.screen_changed.connect(_on_screen_changed)
	UIManager.history_changed.connect(_refresh_history_buttons)
	UIManager.topbar_refresh_requested.connect(_update_sim_button_text)
	UIManager.toast_requested.connect(_show_toast)
	GameState.game_state_replaced.connect(_on_game_state_replaced)
	GameState.inbox_changed.connect(_update_inbox_badge)
	GameState.incident_raised.connect(_on_incident_raised)
	GameState.discipline_incident_raised.connect(_on_discipline_incident_raised)
	UIManager.screen_changed.connect(func(_path): _close_search())
	# (A card booked on the event page or in the Match Builder clears the top bar's empty-card note once you move on.)
	UIManager.screen_changed.connect(func(_path): _update_empty_card_note())
	UIManager.context_changed.connect(_refresh_context)
	Settings.apply()
	_build_sidebar()
	sim_button.pressed.connect(_on_sim_pressed)
	_update_date_label()
	_update_sim_button_text()
	_build_hamburger_menu()
	_style_top_bar()
	_setup_search()
	_refresh_context()
	# (After phase 89) The top bar's own navigation - the default - or the sidebar, whichever Settings asks for.
	_build_top_nav()
	UIManager.navigation_style_changed.connect(_apply_nav_style)
	_apply_nav_style()
	UIManager.theme_changed.connect(_on_theme_changed)

	# (After phase 103) Rebuilt for a new colour theme in the middle of a game: back to the page you were on, not the main menu.
	if UIManager.rebuild_pending and GameState.game_active:
		UIManager.rebuild_pending = false
		_refresh_identity()
		_update_date_label()
		_update_inbox_badge()
		_refresh_history_buttons()
		UIManager.reopen_current()
		return
	UIManager.rebuild_pending = false
	# Nothing is shown in the shell until a game exists: open the start screen
	# (an overlay covering the whole window). Starting or loading a game fires
	# game_state_replaced, which removes it and shows Home.
	show_start_screen("menu")


## (After phase 103) The Settings popup picked another colour theme: every screen has its colours baked in, so the whole interface is
## rebuilt - this scene reloads (after the popup's own signal has finished) and the new MainLayout reopens the current page.
func _on_theme_changed() -> void:
	UIManager.rebuild_pending = true
	get_tree().reload_current_scene.call_deferred()


## Builds the theme in code (see UITheme.build_theme()) and applies it to
## this Control - a Theme set on a Control cascades down to every child
## automatically, including every screen later added to ContentArea and
## every popup. Then applies the app-shell specifics: panel styles and the
## padding around the content area.
func _apply_theme() -> void:
	# (After phase 103) The player's colour theme first - the Theme and every screen read UITheme's colours as they are built.
	UITheme.apply_palette(String(Settings.get_value("theme")))
	self.theme = UITheme.build_theme()

	background.color = UITheme.BG_APP
	top_bar_panel.theme_type_variation = "TopBarPanel"
	sidebar_panel.theme_type_variation = "SidebarPanel"

	# ContentArea is a MarginContainer, so every screen shown in it gets this
	# padding for free instead of hugging the window edges.
	content_area.add_theme_constant_override("margin_left", CONTENT_MARGIN_SIDE)
	content_area.add_theme_constant_override("margin_right", CONTENT_MARGIN_SIDE)
	content_area.add_theme_constant_override("margin_top", CONTENT_MARGIN_TOP)
	content_area.add_theme_constant_override("margin_bottom", CONTENT_MARGIN_BOTTOM)

	sidebar_panel.custom_minimum_size.x = SIDEBAR_WIDTH
	sidebar_scroll.custom_minimum_size.x = SIDEBAR_WIDTH - 28
	sidebar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED


## Every item fits a 1440-high canvas without scrolling (phase 59): the spacing is UITheme's NAV_* constants (the scroll stays for a
## bigger interface size).
func _build_sidebar() -> void:
	sidebar_list.add_theme_constant_override("separation", UITheme.NAV_SEPARATION)
	var is_first_group: bool = true

	for group in NAV_GROUPS:
		# A separator line between groups (skipped before the very first group).
		if not is_first_group:
			sidebar_list.add_child(HSeparator.new())
		is_first_group = false

		# Optional small section label above this group's items.
		if group["title"] != "":
			var label_margin := MarginContainer.new()
			label_margin.add_theme_constant_override("margin_left", 22)
			label_margin.add_theme_constant_override("margin_top", UITheme.NAV_SECTION_TOP)
			var section_label := UITheme.caption(group["title"])
			section_label.add_theme_color_override("font_color", UITheme.toward_text(UITheme.GOLD_DARK, 0.35))
			label_margin.add_child(section_label)
			sidebar_list.add_child(label_margin)

		for item in group["items"]:
			var button := Button.new()
			button.text = item["name"]
			button.theme_type_variation = "NavButton"
			button.toggle_mode = true
			button.button_group = nav_button_group
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			# .bind(item) attaches this specific item to the signal connection -
			# safer than a loop-variable closure, since each button gets its
			# own fixed copy of "item" rather than sharing one changing variable.
			button.pressed.connect(_on_nav_pressed.bind(item))
			sidebar_list.add_child(button)

			_nav_buttons[item["scene"]] = button
			if item["name"] == "Home":
				button.button_pressed = true  # visually active on launch
				_home_button = button
			if item["name"] == "Inbox":
				_inbox_button = button


func _on_nav_pressed(item: Dictionary) -> void:
	if item["scene"] == "":
		UIManager.show_coming_soon(item["name"])
	else:
		UIManager.show_section(item["scene"])


func _on_sim_pressed() -> void:
	var todays_show: Show = _find_show_scheduled_today()
	if todays_show != null:
		GameState.selected_event = todays_show
		UIManager.show_screen("res://ui/screens/event_detail_screen.tscn")
		return

	# One day at a time: a second press (Enter on a still-focused button) while the modal is up does nothing.
	if is_instance_valid(_sim_modal):
		return
	# (Phase 117) Today's shows the Head Booker runs (Delegation "running") are run before the day moves on.
	for line in Delegation.run_todays_shows(self):
		UIManager.show_toast(line)
	_sim_modal = SimProcessingModal.new()
	add_child(_sim_modal)
	_sim_modal.day_advanced.connect(func():
		_update_date_label()
		_update_sim_button_text()
	)
	_sim_modal.view_inbox_requested.connect(func(): UIManager.show_section("res://ui/screens/inbox_screen.tscn"))
	_sim_modal.finished.connect(func():
		_update_date_label()
		_update_sim_button_text()
		# The booker's contract may have run out: the board has to decide.
		if Career.decision_pending():
			_open_board_offer()
	)
	_sim_modal.run()


## A wrestler went online and caused trouble: pop up the decision (one popup at a time; others wait their turn). Left undecided,
## it stays on the Internet screen and is ignored for you after a week.
var _incident_queue: Array[Dictionary] = []
var _incident_popup_open: bool = false


func _on_incident_raised(incident: Dictionary) -> void:
	_incident_queue.append(incident)
	_try_show_incident()


func _try_show_incident() -> void:
	if _incident_popup_open or _incident_queue.is_empty():
		return
	# Wait if another popup is up (only one exclusive popup can be open at a time).
	if _popup_busy():
		get_tree().create_timer(0.6).timeout.connect(_try_show_incident)
		return
	var incident: Dictionary = _incident_queue.pop_front()
	if incident["status"] != "open":
		_try_show_incident()
		return
	_incident_popup_open = true
	var popup := IncidentPopup.new()
	add_child(popup)
	popup.closed.connect(func():
		_incident_popup_open = false
		UIManager.request_topbar_refresh()
		_try_show_incident()
	)
	popup.open(incident)


## A no-show, stiff work or a backstage brawl needs a decision (see simulation/discipline.gd): the same one-at-a-time queue as the online incidents,
## kept separate so the two never race each other for the same popup slot.
var _discipline_queue: Array[Dictionary] = []
var _discipline_popup_open: bool = false


## Is an exclusive popup up - or about to be? (2026-10-12) Both popups wait a frame inside open() before they show, so an incident and
## a discipline case raised on the same day each saw no visible popup and both opened (Godot: "the parent window already has another
## exclusive child"). The two "open" flags are set before that frame, so they close the gap.
func _popup_busy() -> bool:
	if _incident_popup_open or _discipline_popup_open:
		return true
	for child in get_children():
		if child is PopupPanel and child.visible:
			return true
	return false


func _on_discipline_incident_raised(incident: Dictionary) -> void:
	_discipline_queue.append(incident)
	_try_show_discipline()


func _try_show_discipline() -> void:
	if _discipline_popup_open or _discipline_queue.is_empty():
		return
	if _popup_busy():
		get_tree().create_timer(0.6).timeout.connect(_try_show_discipline)
		return
	var incident: Dictionary = _discipline_queue.pop_front()
	if incident["status"] != "open":
		_try_show_discipline()
		return
	_discipline_popup_open = true
	var popup := DisciplinePopup.new()
	add_child(popup)
	popup.closed.connect(func():
		_discipline_popup_open = false
		UIManager.request_topbar_refresh()
		_try_show_discipline()
	)
	popup.open(incident)


## The board's decision on the booker's expired contract (see BoardOfferPopup). If the career
## ends (dismissed, or resigned) the main menu comes up.
func _open_board_offer() -> void:
	var popup := BoardOfferPopup.new()
	add_child(popup)
	popup.finished.connect(func(career_ended: bool):
		UIManager.request_topbar_refresh()
		if career_ended:
			show_start_screen("menu")
	)
	popup.open()


## Called whenever UIManager switches screens: the main button is re-checked ("Go to Show"
## or "Sim to Next Day") and, when the page is a sidebar section, that item is lit (so going
## Back or Forward keeps the sidebar honest).
func _on_screen_changed(scene_path: String) -> void:
	_update_sim_button_text()
	if _nav_buttons.has(scene_path):
		# (Setting `button_pressed` doesn't emit `pressed`, so this doesn't navigate; the
		# ButtonGroup un-lights the previous item.)
		_nav_buttons[scene_path].button_pressed = true
		_highlight_top_nav(scene_path)


## Sets the main button's label to "Go to Show" if a show is scheduled
## for today, otherwise "Sim to Next Day".
func _update_sim_button_text() -> void:
	sim_button.text = "Go to Show" if _find_show_scheduled_today() != null else "Sim to Next Day"
	_update_empty_card_note()


## (2026-10-11) The amber note left of the date: the soonest show within Inbox.EMPTY_CARD_WARN_DAYS that has nothing booked
## (Shows.get_unbooked_soon), hidden when there is none. Clicking it opens that show's event page (where "Have ... Book It" is).
## Refreshed with the sim button (the day moving on, request_topbar_refresh) and on every screen change, so booking a card clears it.
func _update_empty_card_note() -> void:
	if _empty_card_note == null:
		return
	var unbooked: Array[Show] = Shows.get_unbooked_soon(Inbox.EMPTY_CARD_WARN_DAYS) if GameState.game_active else ([] as Array[Show])
	_empty_card_note.visible = not unbooked.is_empty()
	if unbooked.is_empty():
		return
	var soonest: Show = unbooked[0]
	var days_left: int = soonest.scheduled_total_days - GameState.get_total_days_elapsed()
	_empty_card_note.text = "Nothing booked: %s" % ("tomorrow" if days_left == 1 else "in %d days" % days_left)
	_empty_card_note.add_theme_color_override("font_color", UITheme.YELLOW)
	_empty_card_note.add_theme_color_override("font_hover_color", UITheme.YELLOW)
	var lines: Array[String] = []
	for unbooked_show in unbooked:
		var left: int = unbooked_show.scheduled_total_days - GameState.get_total_days_elapsed()
		lines.append("%s (%s) - %s" % [unbooked_show.show_name, unbooked_show.show_type, "tomorrow" if left == 1 else "in %d days" % left])
	_empty_card_note.tooltip_text = "Nothing on the card yet:\n%s\n\nClick to open %s." % ["\n".join(PackedStringArray(lines)), soonest.show_name]
	_empty_card_note.set_meta("show", soonest)


func _on_empty_card_note_pressed() -> void:
	var target: Show = _empty_card_note.get_meta("show", null)
	if target == null or not GameState.events.has(target):
		return
	GameState.selected_event = target
	UIManager.show_screen("res://ui/screens/event_detail_screen.tscn")


## Returns the first non-completed show scheduled for today's date, or
## null if none. If more than one show is scheduled the same day, the
## first one found is used. (Phase 117) A show the Head Booker will run (Delegation.will_run) doesn't count: the button sims on, and the
## show is run on the way (_on_sim_pressed).
func _find_show_scheduled_today() -> Show:
	var today: int = GameState.get_total_days_elapsed()
	for scheduled_show in GameState.events:
		if not scheduled_show.is_completed and not scheduled_show.is_cancelled and scheduled_show.scheduled_total_days == today and not Delegation.will_run(scheduled_show):
			return scheduled_show
	return null


func _update_date_label() -> void:
	date_label.text = GameState.get_date_string()


## Builds the hamburger dropdown menu (top-right): New Game, Save, Quick Save,
## Load Game, Settings, Report a Bug, About..., then Quit to Main Menu (the start screen - the game stays loaded, so Resume works) and
## Quit to Desktop (asks first - see _confirm_quit_to_desktop).
func _build_hamburger_menu() -> void:
	var popup: PopupMenu = hamburger_menu.get_popup()
	popup.add_item("New Game", 0)
	popup.add_item("Save", 1)
	popup.add_item("Quick Save", 2)
	popup.add_item("Load Game", 3)
	popup.add_separator()
	popup.add_item("Settings", 4)
	popup.add_item("Report a Bug", 6)
	popup.add_item("About...", 7)
	popup.add_separator()
	popup.add_item("Quit to Main Menu", 5)
	popup.add_item("Quit to Desktop", 8)
	popup.id_pressed.connect(_on_hamburger_item_selected)


func _on_hamburger_item_selected(id: int) -> void:
	match id:
		0:
			show_start_screen("new_game")
		5:
			show_start_screen("menu")
		1:
			_open_save_load_popup(SaveLoadPopup.Purpose.SAVE)
		2:
			_quick_save()
		3:
			_open_save_load_popup(SaveLoadPopup.Purpose.LOAD)
		4:
			_open_settings()
		6:
			var bug_popup := BugReportPopup.new()
			add_child(bug_popup)
			bug_popup.open()
		7:
			var about_popup := AboutPopup.new()
			add_child(about_popup)
			about_popup.open()
		8:
			_confirm_quit_to_desktop()


## Quit to Desktop: with a game running, asks first - quick save and quit, quit without saving, or cancel. With no game, just quits.
func _confirm_quit_to_desktop() -> void:
	if not GameState.game_active:
		get_tree().quit()
		return
	var popup := PopupPanel.new()
	add_child(popup)
	popup.exclusive = true
	popup.popup_hide.connect(popup.queue_free)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.custom_minimum_size = Vector2(460, 0)
	popup.add_child(vbox)
	vbox.add_child(UITheme.label("Quit to Desktop", "H1"))
	var message := UITheme.label("Anything since your last save will be lost unless you save now.")
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.custom_minimum_size = Vector2(420, 0)
	vbox.add_child(message)

	var save_quit := Button.new()
	save_quit.text = "Quick Save and Quit"
	UITheme.make_primary(save_quit)
	save_quit.pressed.connect(func():
		var error: Error = SaveManager.save_to_slot(SaveManager.QUICK_SLOT)
		if error == OK:
			get_tree().quit()
		else:
			popup.hide()
			UIManager.show_toast("Couldn't save (%s) - not quitting" % error_string(error), true)
	)
	vbox.add_child(save_quit)

	var quit_only := Button.new()
	quit_only.text = "Quit Without Saving"
	UITheme.make_danger(quit_only)
	quit_only.pressed.connect(func(): get_tree().quit())
	vbox.add_child(quit_only)

	var cancel_button := Button.new()
	cancel_button.text = "Cancel"
	cancel_button.pressed.connect(popup.hide)
	vbox.add_child(cancel_button)

	await get_tree().process_frame
	var fit: Vector2 = vbox.get_combined_minimum_size()
	popup.size = Vector2(fit.x + 48, fit.y + 44)
	popup.popup_centered(popup.size)


## The Settings window - from the hamburger menu or the top bar's gear button (phase 59).
func _open_settings() -> void:
	var settings_popup := SettingsPopup.new()
	add_child(settings_popup)
	settings_popup.open()


func _open_save_load_popup(purpose: SaveLoadPopup.Purpose) -> void:
	var popup := SaveLoadPopup.new()
	add_child(popup)
	popup.open(purpose)


## Saves straight into the Quick Save slot - no dialog, just a toast.
func _quick_save() -> void:
	var error: Error = SaveManager.save_to_slot(SaveManager.QUICK_SLOT)
	if error == OK:
		UIManager.show_toast("Quick saved")
	else:
		UIManager.show_toast("Couldn't quick save (%s)" % error_string(error), true)


## Shows the start screen on top of everything. `view` is "menu" (main menu)
## or "new_game" (straight into the New Game wizard). If a game is running,
## the menu offers Resume, which just removes the overlay again.
func show_start_screen(view: String) -> void:
	_close_start_screen()
	_start_screen = load("res://ui/screens/start_screen.tscn").instantiate()
	add_child(_start_screen)   # added last, so it draws over the whole shell
	_start_screen.resume_requested.connect(_close_start_screen)
	_start_screen.open(view)
	# (Phase 71) A half-typed search doesn't survive going to the menu.
	_deactivate_search()
	_refresh_context()


func _close_start_screen() -> void:
	if is_instance_valid(_start_screen):
		_start_screen.queue_free()
	_start_screen = null
	_refresh_context()

## The whole game world was just replaced (new game, or a save was loaded):
## everything on screen may be stale, so refresh the date and go back Home.
func _on_game_state_replaced() -> void:
	_incident_queue.clear()
	_close_start_screen()
	UIManager.clear_history()      # a new world: nothing to go back to
	_refresh_identity()
	_update_date_label()
	_update_inbox_badge()
	if _home_button != null:
		_home_button.button_pressed = true
	UIManager.show_section("res://ui/screens/home_screen.tscn")


## A brief message that floats at the bottom of the window and fades away.
## Triggered by UIManager.show_toast().
func _show_toast(message: String, is_error: bool) -> void:
	# A new message replaces any still on screen, rather than stacking on it.
	if is_instance_valid(_current_toast):
		_current_toast.queue_free()

	var toast := PanelContainer.new()
	_current_toast = toast
	var accent: Color = UITheme.RED if is_error else UITheme.GREEN
	toast.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG_CARD_ALT, UITheme.RADIUS_PANEL, accent, 2, 30, 14))
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := UITheme.label(message, "H3")
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(text)
	add_child(toast)

	# Pin to the bottom-centre of the window, lifted 70px off the edge.
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	toast.offset_top -= 70
	toast.offset_bottom -= 70

	# The tween belongs to the toast itself, so it stops if the toast is replaced.
	var tween := toast.create_tween()
	tween.tween_interval(2.2)
	tween.tween_property(toast, "modulate:a", 0.0, 0.6)
	tween.tween_callback(toast.queue_free)

## (Phase 71) Lays out the FM24-style top bar, left to right:
##   [ < ] [ > ] [ promotion badge ] [ the unified search / title header - takes all the room left ] [ ⚙ ] [ ☰ ] [ date ] [ Sim button ]
## Everything is vertically centred. Only the header can give way: the arrows, the badge and the right-hand block keep their size at
## any window width, and the header's lines end in "..." instead of pushing the Sim button off-screen.
func _style_top_bar() -> void:
	top_bar_panel.custom_minimum_size.y = UITheme.TOP_BAR_HEIGHT
	top_bar.add_theme_constant_override("separation", 16)

	# Browser-style back / forward buttons first. Click to step one page; right-click for a list of the last few pages to jump to.
	var nav_box := HBoxContainer.new()
	nav_box.add_theme_constant_override("separation", 8)
	nav_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_back_button = _make_history_button("<", "Back (Alt+Left). Right-click for recent pages.", true)
	_forward_button = _make_history_button(">", "Forward (Alt+Right). Right-click for pages you came back from.", false)
	nav_box.add_child(_back_button)
	nav_box.add_child(_forward_button)
	top_bar.add_child(nav_box)
	top_bar.move_child(nav_box, 0)
	_history_menu = PopupMenu.new()
	_history_menu.id_pressed.connect(_on_history_menu_chosen)
	add_child(_history_menu)
	_refresh_history_buttons()

	# The promotion's badge (FM's club crest): its logo when a mod's promotion.json supplies one (Promotion.get_logo_texture), otherwise
	# its abbreviation as a monogram, framed in the promotion's accent colour. Clicking it opens your profile. Filled in by _refresh_identity().
	_logo_slot = PanelContainer.new()
	_logo_slot.custom_minimum_size = Vector2(UITheme.TOP_BAR_BADGE_SIZE, UITheme.TOP_BAR_BADGE_SIZE)
	_logo_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_logo_slot.add_theme_stylebox_override("panel", UITheme.entity_badge_style(UITheme.GOLD))
	_logo_slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_logo_slot.tooltip_text = "Your profile"
	_logo_hint = UITheme.label("WM", "H3")
	_logo_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_logo_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_logo_hint.add_theme_color_override("font_color", UITheme.GOLD)
	_logo_hint.clip_text = true
	_logo_slot.add_child(_logo_hint)
	_logo_rect = TextureRect.new()
	_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo_rect.visible = false
	_logo_slot.add_child(_logo_rect)
	UITheme.ignore_mouse(_logo_slot)
	_logo_slot.mouse_filter = Control.MOUSE_FILTER_STOP
	_logo_slot.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and GameState.game_active:
			UIManager.show_section("res://ui/screens/profile_screen.tscn")
	)
	top_bar.add_child(_logo_slot)
	top_bar.move_child(_logo_slot, 1)

	# The unified search / title header (see _build_search_header), in the place of the scene's search box.
	_build_search_header()
	top_bar.add_child(_search_header)
	top_bar.move_child(_search_header, 2)
	# The right spacer becomes a fixed gap, so only the header stretches.
	var right_spacer: Control = top_bar.get_node_or_null("RightSpacer")
	if right_spacer != null:
		right_spacer.size_flags_horizontal = Control.SIZE_FILL
		right_spacer.custom_minimum_size.x = 8
	# Nothing else may be squeezed.
	for fixed in [nav_box, _logo_slot]:
		fixed.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	date_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	date_label.theme_type_variation = "H3"
	# Fixed width sized for the longest realistic date ("30 September"),
	# so switching months doesn't reflow the hamburger/sim button position.
	date_label.custom_minimum_size.x = 170

	UITheme.make_primary(sim_button)
	# Fixed width sized for the longest label ("Sim to Next Day"), so
	# switching between that / "Go to Show" / "< Back" doesn't resize
	# the pill.
	sim_button.custom_minimum_size.x = 230

	# (2026-10-11) The empty-card note, just left of the date (see _update_empty_card_note). Plain text, no warning glyph: Windows draws
	# symbols like that from its colour emoji font, which ignores the theme (see the gear below).
	_empty_card_note = Button.new()
	_empty_card_note.flat = true
	_empty_card_note.focus_mode = Control.FOCUS_NONE
	_empty_card_note.visible = false
	_empty_card_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_empty_card_note.pressed.connect(_on_empty_card_note_pressed)
	top_bar.add_child(_empty_card_note)
	top_bar.move_child(_empty_card_note, date_label.get_index())
	_update_empty_card_note()

	var controls_to_center: Array[Control] = [date_label, sim_button, hamburger_menu]
	for control in controls_to_center:
		control.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	hamburger_menu.custom_minimum_size = Vector2(72, 0)
	hamburger_menu.add_theme_font_size_override("font_size", 34)

	# A gear pinned just left of the hamburger menu (phase 59): Settings in one click.
	# (After phase 103) Drawn (GearGlyph), not the "⚙" character: Windows draws that from its colour emoji font, which ignores the theme.
	var gear := Button.new()
	gear.tooltip_text = "Settings"
	gear.focus_mode = Control.FOCUS_NONE
	gear.flat = true
	gear.custom_minimum_size = Vector2(56, 56)
	gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var gear_glyph := GearGlyph.new()
	gear_glyph.color = UITheme.TEXT_DIM
	gear_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gear.add_child(gear_glyph)
	gear.mouse_entered.connect(func():
		gear_glyph.color = UITheme.GOLD
		gear_glyph.queue_redraw()
	)
	gear.mouse_exited.connect(func():
		gear_glyph.color = UITheme.TEXT_DIM
		gear_glyph.queue_redraw()
	)
	gear.pressed.connect(_open_settings)
	top_bar.add_child(gear)
	top_bar.move_child(gear, hamburger_menu.get_index())


func _make_history_button(text: String, tip: String, goes_back: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.custom_minimum_size = Vector2(52, 52)
	button.add_theme_font_size_override("font_size", UITheme.SIZE_H2)
	button.pressed.connect(_on_history_button_pressed.bind(goes_back))
	button.gui_input.connect(_on_history_button_input.bind(button, goes_back))
	return button


func _on_history_button_pressed(goes_back: bool) -> void:
	if goes_back:
		UIManager.go_back()
	else:
		UIManager.go_forward()


## The buttons are lit only when there is somewhere to go.
func _refresh_history_buttons() -> void:
	if _back_button == null:
		return
	_back_button.disabled = not UIManager.can_go_back()
	_forward_button.disabled = not UIManager.can_go_forward()


## Right-click on a history button: a menu of the last ten pages in that direction.
func _on_history_button_input(event: InputEvent, button: Button, goes_back: bool) -> void:
	if not (event is InputEventMouseButton) or not event.pressed or event.button_index != MOUSE_BUTTON_RIGHT:
		return
	var entries: Array[Dictionary] = UIManager.get_history_menu(goes_back, 10)
	if entries.is_empty():
		return
	_history_menu.clear()
	_history_menu_goes_back = goes_back
	for i in range(entries.size()):
		_history_menu.add_item(String(entries[i]["label"]), i)
	var below: Vector2 = button.get_global_rect().position + Vector2(0, button.size.y + 4)
	_history_menu.popup_on_parent(Rect2i(Vector2i(below), Vector2i.ZERO))
	get_viewport().set_input_as_handled()


func _on_history_menu_chosen(index: int) -> void:
	UIManager.jump(_history_menu_goes_back, index + 1)


## Updates the top bar's left-hand block from GameState.promotion / .player.
func _refresh_identity() -> void:
	if GameState.promotion == null or GameState.player == null:
		return
	# (Phase 71) The badge: the promotion's monogram (its abbreviation, or the initials of its name) in its accent colour - the full name
	# and the booker are its tooltip.
	var monogram: String = GameState.promotion.abbreviation.to_upper()
	if monogram == "":
		for word in GameState.promotion.promotion_name.split(" ", false):
			monogram += word.left(1).to_upper()
	_logo_hint.text = monogram.left(4)
	_logo_hint.add_theme_color_override("font_color", GameState.promotion.accent_color)
	_logo_slot.add_theme_stylebox_override("panel", UITheme.entity_badge_style(GameState.promotion.accent_color))
	_logo_slot.tooltip_text = "%s\nBooker: %s\nClick for your profile." % [GameState.promotion.promotion_name, GameState.player.get_full_name()]
	if _name_menu != null:
		_name_menu.tooltip_text = "%s - your profile, saving and loading, quitting" % GameState.player.get_full_name()
		_refresh_name_menu()
	_refresh_context()
	var logo: Texture2D = GameState.promotion.get_logo_texture()
	_logo_rect.texture = logo
	_logo_rect.visible = logo != null
	_logo_hint.visible = logo == null

## The sidebar's Inbox button shows how many messages are unread: "Inbox (3)" - and so does the navigation strip's.
func _update_inbox_badge() -> void:
	if _inbox_button == null:
		return
	var unread: int = Inbox.get_unread_count() if GameState.game_active else 0
	_inbox_button.text = "Inbox (%d)" % unread if unread > 0 else "Inbox"
	var top_inbox: Button = _top_nav_buttons.get("res://ui/screens/inbox_screen.tscn")
	if top_inbox != null:
		top_inbox.text = _inbox_button.text


## The mouse's back / forward side buttons work like the top bar's.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	if not GameState.game_active or is_instance_valid(_start_screen):
		return
	if event.button_index == MOUSE_BUTTON_XBUTTON1:
		UIManager.go_back()
	elif event.button_index == MOUSE_BUTTON_XBUTTON2:
		UIManager.go_forward()


## The screens the phase 65 shortcuts open (see Settings.HOTKEY_ACTIONS; "sim" presses the main button instead).
const HOTKEY_SCREENS: Dictionary = {
	"inbox": "res://ui/screens/inbox_screen.tscn", "roster": "res://ui/screens/roster_screen.tscn",
	"events": "res://ui/screens/events_screen.tscn", "storylines": "res://ui/screens/storylines_screen.tscn",
}


## F5 quick saves and F9 quick loads (only while a game is running and the start
## screen isn't covering everything). (Phase 65) The rebindable shortcuts too - F1-F4 and Space by default (see _run_hotkey).
func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if not GameState.game_active or is_instance_valid(_start_screen):
		return
	if event.alt_pressed and event.keycode == KEY_LEFT:
		UIManager.go_back()
		get_viewport().set_input_as_handled()
		return
	if event.alt_pressed and event.keycode == KEY_RIGHT:
		UIManager.go_forward()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_F5:
		_quick_save()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_F9:
		if SaveManager.has_save(SaveManager.QUICK_SLOT) and SaveManager.load_from_slot(SaveManager.QUICK_SLOT):
			UIManager.show_toast("Quick loaded")
		else:
			UIManager.show_toast("There's no quick save to load", true)
		get_viewport().set_input_as_handled()
		return
	# (Phase 71) Ctrl+F: straight into the search header.
	if event.ctrl_pressed and event.keycode == KEY_F:
		_activate_search()
		get_viewport().set_input_as_handled()
		return
	# (Phase 65) A bare key (no Ctrl / Alt / Shift) bound to a shortcut. (A focused text box or button has already had the key if
	# it wanted it: this is _unhandled_ input.)
	if event.ctrl_pressed or event.alt_pressed or event.shift_pressed or event.meta_pressed:
		return
	var action: String = Settings.get_hotkey_action(event.keycode)
	if action != "" and _run_hotkey(action):
		get_viewport().set_input_as_handled()


## Runs a shortcut, unless a modal is up (an OverlayPanel - the search overlay and the sim modal are ones too - which present() moves onto
## this layout) - a key must never act behind one. PopupPanels are windows of their own, so their keys never reach here.
## Returns whether it did anything.
func _run_hotkey(action: String) -> bool:
	for child in get_children():
		if child is OverlayPanel and child.visible:
			return false
	if is_instance_valid(_sim_modal):
		return false
	if action == "sim":
		_on_sim_pressed()
		return true
	if HOTKEY_SCREENS.has(action):
		UIManager.show_section(String(HOTKEY_SCREENS[action]))
		return true
	return false


# --- Top-bar navigation (after phase 89) -----------------------------------------------------------
#
# The default way round the game (Settings "nav_style"; the sidebar is the other). Both are drawn from NAV_GROUPS, so a screen added
# there appears in both. (Reworked from the user's feedback.) The top bar keeps its row - the search header across almost all of it - and
# a NAVIGATION STRIP (`_nav_strip`, UITheme.NAV_STRIP_HEIGHT) runs under it, the width of the window, in EQUAL-WIDTH square sections:
#   [ Home | Inbox (n) | Events | Personnel ▾ | Creative ▾ | Talent ▾ | Business ▾ | Your Name ▾ ]
# - A section with a menu opens a DRAWER: its PopupMenu hangs from the section's bottom edge at the section's width (MenuButton places it
#   there), styled by UITheme.style_drawer - square, no top edge, the open section's colour (NAV_DRAWER_BG) - so the two read as one piece.
# - Your name's drawer: your profile, save / quick save / load / new game, settings, bug report and about, and quitting - the hamburger's
#   items, so the ☰ is hidden in this style.
# - TOP_PINNED screens are one-click sections (the Inbox with its unread count); every screen is also in its group's drawer, whose items
#   carry a count where one helps (_nav_item_note) and a gold dot beside the page you're on.
# - The section of the page you're on is lit (UITheme "NavStripActive"); like the sidebar, a page that isn't a menu item (a wrestler's
#   profile) leaves the last one lit.

## Screens (by NAV_GROUPS name) with a button of their own in the top bar.
const TOP_PINNED: Array[String] = ["Home", "Inbox", "Events"]
## Your name menu's own id (the rest reuse the hamburger's ids - _on_hamburger_item_selected).
const NAME_MENU_PROFILE: int = 20

var _nav_strip: PanelContainer = null
var _top_nav: HBoxContainer = null      # the strip's sections
var _top_nav_buttons: Dictionary = {}   # scene path -> its pinned Button
var _group_menus: Dictionary = {}       # group title -> its MenuButton
var _name_menu: MenuButton = null
var _top_nav_scene: String = "res://ui/screens/home_screen.tscn"   # the menu item lit (the last page that was one)
var _current_dot: Texture2D = null      # the drawer's mark beside the page you're on
var _blank_dot: Texture2D = null        # the same size, clear, so every item's text starts at the same place


func _build_top_nav() -> void:
	_current_dot = _make_dot(UITheme.GOLD)
	_blank_dot = _make_dot(Color(0, 0, 0, 0))
	_nav_strip = PanelContainer.new()
	_nav_strip.name = "NavStrip"
	_nav_strip.custom_minimum_size.y = UITheme.NAV_STRIP_HEIGHT
	_nav_strip.add_theme_stylebox_override("panel", UITheme.nav_strip_style())
	_top_nav = HBoxContainer.new()
	_top_nav.add_theme_constant_override("separation", 0)
	_nav_strip.add_child(_top_nav)
	var root_vbox: Node = top_bar_panel.get_parent()
	root_vbox.add_child(_nav_strip)
	root_vbox.move_child(_nav_strip, top_bar_panel.get_index() + 1)

	_name_menu = _make_top_menu("")
	var name_popup: PopupMenu = _name_menu.get_popup()
	name_popup.add_item("My Profile", NAME_MENU_PROFILE)
	name_popup.add_separator()
	name_popup.add_item("Save", 1)
	name_popup.add_item("Quick Save (F5)", 2)
	name_popup.add_item("Load Game", 3)
	name_popup.add_item("New Game", 0)
	name_popup.add_separator()
	name_popup.add_item("Settings", 4)
	name_popup.add_item("Report a Bug", 6)
	name_popup.add_item("About...", 7)
	name_popup.add_separator()
	name_popup.add_item("Quit to Main Menu", 5)
	name_popup.add_item("Quit to Desktop", 8)
	name_popup.id_pressed.connect(_on_name_menu_chosen)

	for group in NAV_GROUPS:
		for item in group["items"]:
			if TOP_PINNED.has(String(item["name"])):
				var button := Button.new()
				button.text = item["name"]
				_as_strip_section(button)
				button.pressed.connect(_on_nav_pressed.bind(item))
				_top_nav.add_child(button)
				_top_nav_buttons[item["scene"]] = button
	for group in NAV_GROUPS:
		if String(group["title"]) == "":
			continue
		var menu: MenuButton = _make_top_menu("%s  ▾" % group["title"])
		var names := PackedStringArray()
		for item in group["items"]:
			names.append(String(item["name"]))
		menu.tooltip_text = ", ".join(names)
		var popup: PopupMenu = menu.get_popup()
		# The items are re-made each time it opens, so their counts are current.
		popup.about_to_popup.connect(_fill_group_menu.bind(popup, group))
		popup.id_pressed.connect(_on_group_item_chosen.bind(group))
		_fill_group_menu(popup, group)
		_top_nav.add_child(menu)
		_group_menus[group["title"]] = menu
	# Your name is the last section (the strip starts with Home).
	_top_nav.add_child(_name_menu)
	_highlight_top_nav(_top_nav_scene)


## A strip section: every one expands equally (clip_text, so a long name can't make its section wider than the rest), fills the strip's
## height, and has its text centred.
func _as_strip_section(button: Button) -> void:
	button.theme_type_variation = "NavStripButton"
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_FILL
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER


## A strip section with a drawer: MenuButtons are `flat` by default (no theme boxes), so that's turned off; with one drawer open, moving
## along the strip opens the next (switch_on_hover), like a desktop menu bar. MenuButton hangs the popup from its bottom-left corner at its
## own width - the drawer.
func _make_top_menu(text: String) -> MenuButton:
	var menu := MenuButton.new()
	menu.text = text
	menu.flat = false
	menu.switch_on_hover = true
	_as_strip_section(menu)
	UITheme.style_drawer(menu.get_popup())
	menu.get_popup().visibility_changed.connect(_widen_drawer.bind(menu))
	return menu


## MenuButton hangs the drawer from the section's bottom-left corner already, but only as wide as its items: once it shows, it is widened to
## the section's width. (The popup window is larger than the drawer by its shadow - UITheme.drawer_shadow_insets - which Godot adds around
## it; setting the size before it shows doesn't stick, as PopupMenu sizes itself to its items when it opens.)
func _widen_drawer(menu: MenuButton) -> void:
	var popup: PopupMenu = menu.get_popup()
	if not popup.visible:
		return
	var insets: Rect2 = UITheme.drawer_shadow_insets(popup)
	var wanted: int = int(ceil(menu.get_global_rect().size.x + insets.position.x + insets.size.x))
	if popup.size.x < wanted:
		popup.size = Vector2i(wanted, popup.size.y)


func _fill_group_menu(popup: PopupMenu, group: Dictionary) -> void:
	popup.clear()
	var items: Array = group["items"]
	for i in range(items.size()):
		var current: bool = String(items[i]["scene"]) == _top_nav_scene
		popup.add_icon_item(_current_dot if current else _blank_dot, String(items[i]["name"]) + _nav_item_note(String(items[i]["name"])), i)


## A small round dot (Image -> ImageTexture), for the drawers' "you are here" mark.
func _make_dot(color: Color) -> Texture2D:
	var image := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for x in range(14):
		for y in range(14):
			if Vector2(x + 0.5, y + 0.5).distance_to(Vector2(7, 7)) <= 4.5:
				image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


func _on_group_item_chosen(id: int, group: Dictionary) -> void:
	var items: Array = group["items"]
	if id >= 0 and id < items.size():
		_on_nav_pressed(items[id])


func _on_name_menu_chosen(id: int) -> void:
	if id == NAME_MENU_PROFILE:
		if GameState.game_active:
			UIManager.show_section("res://ui/screens/profile_screen.tscn")
		return
	_on_hamburger_item_selected(id)


## A count beside a drop-down item where it tells you something at a glance (what the sidebar's always-visible list used to): "" for none.
func _nav_item_note(item_name: String) -> String:
	if not GameState.game_active:
		return ""
	match item_name:
		"Medical":
			var injured: int = 0
			for w in GameState.roster:
				if w.is_injured:
					injured += 1
			return "  (%d injured)" % injured if injured > 0 else ""
		"Storylines":
			var active: int = Storylines.get_active().size()
			return "  (%d active)" % active if active > 0 else ""
		# (Phase 115) Trainees ready for the main roster, like Medical's injured count.
		"Development":
			var ready: int = GameState.trainees.filter(func(t: Wrestler) -> bool: return Development.is_ready(t)).size()
			return "  (%d ready)" % ready if ready > 0 else ""
	return ""


## Lights the pinned button or the group of the page you're on (a menu item's scene; anything else keeps the last one lit).
func _highlight_top_nav(scene_path: String) -> void:
	_top_nav_scene = scene_path
	for path in _top_nav_buttons:
		(_top_nav_buttons[path] as Button).theme_type_variation = "NavStripActive" if path == scene_path else "NavStripButton"
	for group in NAV_GROUPS:
		if not _group_menus.has(group["title"]):
			continue
		var lit: bool = false
		for item in group["items"]:
			# (Events is pinned: the pinned button is lit for it, not Creative as well.)
			if String(item["scene"]) == scene_path and not _top_nav_buttons.has(scene_path):
				lit = true
		(_group_menus[group["title"]] as MenuButton).theme_type_variation = "NavStripActive" if lit else "NavStripButton"


## Shows the navigation strip or the sidebar (Settings "nav_style"); the hamburger's items are in your name's drawer in the strip style,
## and the top bar joins the strip (no line between them).
func _apply_nav_style() -> void:
	if _nav_strip == null:
		return
	var top: bool = String(Settings.get_value("nav_style")) == Settings.NAV_TOP_BAR
	sidebar_panel.visible = not top
	_nav_strip.visible = top
	hamburger_menu.visible = not top
	top_bar_panel.theme_type_variation = "TopBarPanelJoined" if top else "TopBarPanel"
	# No gap between the top bar and the strip (the root VBox's default 4px would show the background between them).
	(top_bar_panel.get_parent() as VBoxContainer).add_theme_constant_override("separation", 0 if top else 4)
	_refresh_name_menu()


## Your name on its section (the booker's, once a game is running).
func _refresh_name_menu() -> void:
	if _name_menu == null:
		return
	_name_menu.text = "%s  ▾" % (GameState.player.get_full_name() if GameState.player != null else "Menu")


# --- Search ---------------------------------------------------------------------------------------

const SEARCH_PLACEHOLDER: String = "Search wrestlers, promotions, titles, shows, staff..."
## Typing this many characters opens the search overlay (Enter opens it with anything).
const SEARCH_MIN_CHARS: int = 2
const SEARCH_IDLE_HINT: String = "Click to search (Ctrl+F)"


## (Phase 71) The magnifying glass pinned to the left of the search header - drawn rather than a font glyph, so it looks the same whatever
## fonts the interface has.
class SearchGlyph extends Control:
	var color: Color = Color.WHITE

	func _draw() -> void:
		var side: float = minf(size.x, size.y)
		var radius: float = side * 0.3
		var centre := Vector2(side * 0.42, side * 0.42)
		draw_arc(centre, radius, 0.0, TAU, 32, color, 2.5, true)
		var from: Vector2 = centre + Vector2(radius, radius) * 0.72
		draw_line(from, Vector2(side * 0.92, side * 0.92), color, 3.0, true)


## (After phase 103) The Settings gear, drawn in the theme's colour: eight square teeth round a ring with a hole in the middle.
class GearGlyph extends Control:
	var color: Color = Color.WHITE

	func _draw() -> void:
		var centre: Vector2 = size / 2.0
		var radius: float = minf(size.x, size.y) * 0.19
		for i in range(8):
			var angle: float = TAU * i / 8.0
			var tooth: Transform2D = Transform2D(angle, centre + Vector2.from_angle(angle) * radius * 1.25)
			draw_set_transform_matrix(tooth)
			draw_rect(Rect2(-radius * 0.28, -radius * 0.28, radius * 0.56, radius * 0.56), color)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_circle(centre, radius * 1.1, color)
		draw_circle(centre, radius * 0.45, UITheme.BG_PANEL)


## (Phase 71) FM24's unified search / title header: ONE framed, dark inset box that is both the page heading and the search field.
##  - Idle: the magnifying glass, then the page's title in bold over `CATEGORY • subtitle` in dim text (UIManager.get_context - kept up to
##    date by context_changed, which set_context / set_crumb / set_tab and every page change fire). Both lines end in "..." when too long.
##  - Click it (or Ctrl+F): the lines hide and the scene's SearchLineEdit - moved inside the box - takes their place, focused and empty.
##    SEARCH_MIN_CHARS typed shows the results in a drop-down under the box (phase 103 - _show_dropdown); Escape, clicking away, or
##    opening a result puts the heading back (_deactivate_search).
func _build_search_header() -> void:
	_search_header = PanelContainer.new()
	_search_header.name = "UnifiedSearchContainer"
	_search_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_header.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_search_header.custom_minimum_size = Vector2(UITheme.SEARCH_HEADER_MIN_WIDTH, UITheme.SEARCH_HEADER_HEIGHT)
	_search_header.clip_contents = true
	_search_header.mouse_default_cursor_shape = Control.CURSOR_IBEAM
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_search_header.add_child(row)
	var glyph := SearchGlyph.new()
	glyph.color = UITheme.TEXT_DIM
	glyph.custom_minimum_size = Vector2(26, 26)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)
	# The idle heading and the search field share one slot (a MarginContainer lays its children on top of each other).
	var stack := MarginContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(stack)
	_header_idle = VBoxContainer.new()
	_header_idle.add_theme_constant_override("separation", -2)
	_header_idle.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(_header_idle)
	_header_title = UITheme.label("", "H2")
	_header_title.add_theme_color_override("font_color", UITheme.TEXT)
	_header_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header_idle.add_child(_header_title)
	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 8)
	_header_category = UITheme.label("", "Caption")
	_header_category.add_theme_color_override("font_color", UITheme.GOLD)
	sub_row.add_child(_header_category)
	_header_subtitle = UITheme.label("", "Small")
	_header_subtitle.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	_header_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header_subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_row.add_child(_header_subtitle)
	_header_idle.add_child(sub_row)
	# The scene's search field moves in, borderless (the box is its frame), hidden until the box is clicked.
	top_bar.remove_child(search_line_edit)
	stack.add_child(search_line_edit)
	search_line_edit.custom_minimum_size = Vector2.ZERO
	search_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_line_edit.size_flags_vertical = Control.SIZE_FILL
	search_line_edit.clear_button_enabled = true
	for style_name in ["normal", "focus", "read_only"]:
		search_line_edit.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	search_line_edit.add_theme_font_size_override("font_size", UITheme.SIZE_H3)
	search_line_edit.add_theme_color_override("font_placeholder_color", UITheme.TEXT_MUTED)
	search_line_edit.visible = false
	# Clicks anywhere on the idle box reach the box itself (the labels let them through); the field takes its own while it shows.
	UITheme.ignore_mouse(row)
	search_line_edit.mouse_filter = Control.MOUSE_FILTER_STOP
	_search_header.mouse_filter = Control.MOUSE_FILTER_STOP
	_search_header.gui_input.connect(_on_search_header_input)
	_search_header.mouse_entered.connect(func():
		_header_hovered = true
		_apply_header_style()
	)
	_search_header.mouse_exited.connect(func():
		_header_hovered = false
		_apply_header_style()
	)
	_apply_header_style()


## The box's frame: gold while searching, a little brighter under the mouse (UITheme.search_box_style).
func _apply_header_style() -> void:
	if _search_header == null:
		return
	_search_header.add_theme_stylebox_override("panel", UITheme.search_box_style(search_line_edit.visible, _header_hovered))


func _on_search_header_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_activate_search()
		_search_header.accept_event()


## Swaps the heading for the search field and focuses it.
func _activate_search() -> void:
	if _search_header == null or not GameState.game_active or is_instance_valid(_start_screen):
		return
	_header_idle.visible = false
	search_line_edit.visible = true
	search_line_edit.grab_focus()
	_apply_header_style()


## Puts the page's heading back: the field is emptied, hidden and let go of (and the results drop-down closes).
func _deactivate_search() -> void:
	if _search_header == null:
		return
	_close_search()
	search_line_edit.text = ""
	search_line_edit.visible = false
	if search_line_edit.has_focus():
		search_line_edit.release_focus()
	_header_idle.visible = true
	_apply_header_style()


## (Phase 71) The heading inside the search header: the title in bold, then `CATEGORY • subtitle` (the category only when it says something
## the title doesn't; SEARCH_IDLE_HINT when there's nothing else to say). The whole line is the box's tooltip. Hidden until a game is running.
func _refresh_context() -> void:
	if _search_header == null:
		return
	var active: bool = GameState.game_active and not is_instance_valid(_start_screen)
	_search_header.visible = active
	if not active:
		return
	var context: Dictionary = UIManager.get_context()
	var category: String = String(context["category"])
	var title: String = String(context["heading"])
	var subtitle: String = String(context["detail"])
	var show_category: bool = category != "" and category.to_lower() != title.to_lower()
	_header_title.text = title
	_header_category.text = category if show_category else ""
	_header_category.visible = show_category
	if subtitle != "":
		_header_subtitle.text = ("•  " + subtitle) if show_category else subtitle
	else:
		_header_subtitle.text = "" if show_category else SEARCH_IDLE_HINT
	_search_header.tooltip_text = "%s%s%s\n%s" % [(category + "  ") if show_category else "", title, ("  •  " + subtitle) if subtitle != "" else "", SEARCH_IDLE_HINT]


## The search field (phase 60, inside the header since phase 71). (Phase 103) SEARCH_MIN_CHARS typed shows the results in a drop-down
## hanging from the box (ui/search_dropdown.gd) - you keep typing in the same field and it filters as you go; Up / Down move the
## highlight, Enter opens it, Escape or a click anywhere else closes it. (It replaced RichSearchModal, an overlay with a second field.)
func _setup_search() -> void:
	search_line_edit.placeholder_text = SEARCH_PLACEHOLDER
	search_line_edit.text_changed.connect(_on_search_changed)
	search_line_edit.text_submitted.connect(_on_search_submitted)
	search_line_edit.focus_exited.connect(_on_search_focus_exited)
	search_line_edit.gui_input.connect(_on_search_field_input)


func _on_search_changed(text: String) -> void:
	if text.strip_edges().length() >= SEARCH_MIN_CHARS:
		_show_dropdown(text)
	else:
		_close_search()


func _on_search_submitted(_text: String) -> void:
	if is_instance_valid(_search_dropdown) and _search_dropdown.open_highlighted():
		return
	search_line_edit.grab_focus()


## Clicking away with nothing typed puts the heading back (a half-typed query stays until Escape or a click outside the results).
func _on_search_focus_exited() -> void:
	if search_line_edit.text.strip_edges() == "":
		_deactivate_search.call_deferred()


## Escape gives up the search; Up / Down move through the results.
func _on_search_field_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	match event.keycode:
		KEY_ESCAPE:
			_deactivate_search()
			search_line_edit.accept_event()
		KEY_DOWN, KEY_UP:
			if is_instance_valid(_search_dropdown):
				_search_dropdown.move(1 if event.keycode == KEY_DOWN else -1)
				search_line_edit.accept_event()


## Shows (or updates) the results drop-down under the search box, at the box's width.
func _show_dropdown(text: String) -> void:
	if not GameState.game_active or _search_header == null:
		return
	if not is_instance_valid(_search_dropdown):
		_search_dropdown = SEARCH_DROPDOWN.new()
		add_child(_search_dropdown)
		_search_dropdown.picked.connect(_on_search_picked)
	_search_dropdown.set_query(text)
	_place_dropdown()


func _place_dropdown() -> void:
	if not is_instance_valid(_search_dropdown):
		return
	var rect: Rect2 = _search_header.get_global_rect()
	_search_dropdown.custom_minimum_size.x = rect.size.x
	_search_dropdown.global_position = Vector2(rect.position.x, rect.end.y + 6.0)
	_search_dropdown.reset_size()


func _on_search_picked(result: Dictionary) -> void:
	_deactivate_search()
	Search.open(result)


## (Phase 103) A click anywhere outside the box and its results closes the search.
func _input(event: InputEvent) -> void:
	if not is_instance_valid(_search_dropdown) or not (event is InputEventMouseButton and event.pressed):
		return
	var at: Vector2 = get_global_mouse_position()
	if _search_dropdown.get_global_rect().has_point(at) or _search_header.get_global_rect().has_point(at):
		return
	_deactivate_search()


func _close_search() -> void:
	if is_instance_valid(_search_dropdown) and not _search_dropdown.is_queued_for_deletion():
		_search_dropdown.queue_free()
	_search_dropdown = null