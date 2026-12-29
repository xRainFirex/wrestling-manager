extends Control

## Attach to InboxScreen root. The message centre: a list of messages (newest
## first, unread in bold: Subject / From / When) beside a reading pane laid out like an email (From, To, Date and Subject in a header block, and
## the text with its people, titles and groups as links). Data comes from
## GameState.inbox via the Inbox logic class. The page is rebuilt by
## _build_screen(); selecting a message only updates the reading pane and that
## row's styling, so the list doesn't jump.
## A locked frame (phase 59) with no header (phase 66): the panes fill the page - the message list scrolls on its own (its scrollbar always
## showing), and the reading pane stays where it is (a long message scrolls inside it, back to its top whenever another message is opened),
## so opening a message never moves the list.
##
## (Reworked after phase 89, from the user's screenshot.) ONE container. Inside the panel: a search box over the message list on the left
## (it filters by subject, text and sender as you type - _fill_list rebuilds only the list, so the box keeps its focus), and the message in a
## sub-card on the right. The message's names are links in its text (no separate "Mentioned" chips any more), and where it relates to a
## screen or someone in particular a "Regarding" line in its header links there (it replaced the Open button; the per-message Delete button
## went too - Delete Read clears read messages).
## (Phase 96) No folder tab strip any more: the category filter is a drop-down (an OptionButton) beside the search box - "All Messages" and
## every Inbox.CATEGORIES entry with its live counts ("Roster (2 new / 9)", refreshed in place by _refresh_category_counts) - and choosing
## one only refills the list (_fill_list), so nothing flickers. Mark All Read and Delete Read sit in a small toolbar pinned under the
## message list; with the strip gone, both panes get its height back.

## (A getter, not a const: the colours follow the Settings theme - UITheme.apply_palette.)
static var CATEGORY_COLORS: Dictionary:
	get: return {
	"Board": UITheme.GOLD,
	"Shows": UITheme.BLUE,
	"Roster": UITheme.TEAL,
	"Medical": UITheme.RED,
	"Storylines": UITheme.PURPLE,
	"Staff": UITheme.ORANGE,
	"Finance": UITheme.GREEN,
	"Talent": UITheme.LIME,
	"Academy": UITheme.YELLOW,
	"Around the World": UITheme.PINK,
}
## (Phase 96) The category drop-down's first item.
const ALL_ITEM: String = "All Messages"

## Minimum width of the reading pane's text (px) on a squeezed window - it otherwise expands to
## fill the (now much wider) preview card; see _show_preview / _build_header_block.
const PANE_WIDTH: float = 380.0

@onready var page: VBoxContainer = $Page
var content: VBoxContainer = null    # the locked frame's body (rebuilt with the page) - it doesn't scroll; the two panes do
var _list_scroll: ScrollContainer = null      # the message list's own scroll
var _list: VBoxContainer = null               # the rows inside it (refilled by _fill_list)
var _preview_scroll: ScrollContainer = null   # the reading pane's own scroll (for a long message)
var _category: OptionButton = null            # (phase 96) the category filter beside the search box

var _refs: Array[Dictionary] = []        # the people, titles and groups named in the message being read (see Inbox.find_refs)
var _filter: String = ""                 # "" = all categories
var _query: String = ""                  # (after phase 89) the search box's text ("" = no search)
var _selected: Dictionary = {}           # the message being read ({} = none)
## One entry per row on the list card: {"message", "row" (the PanelContainer), "subject" (its Label)} -
## an Array, not a Dictionary keyed by message, because a message's own "read" flag mutates in
## place (Inbox.mark_read), and a Dictionary key's hash can go stale the moment its content changes.
var _message_rows: Array[Dictionary] = []
## The inbox has no size limit, so the list shows the newest PAGE_SIZE messages and a "Show older messages" button loads PAGE_SIZE more
## (building thousands of message cards at once would make the page slow to open). Reset when the filter or the search changes.
const PAGE_SIZE: int = 150
var _shown_count: int = PAGE_SIZE
var _preview_slot: VBoxContainer = null


func _ready() -> void:
	# (Phase 77) Opened from a Home screen news link: read that message.
	if not GameState.selected_inbox_message.is_empty():
		_selected = GameState.selected_inbox_message
		GameState.selected_inbox_message = {}
		Inbox.mark_read(_selected)
	_build_screen()


func _build_screen() -> void:
	# A locked frame with no page-wide scroll: the panes below scroll by themselves.
	var frame: Dictionary = UITheme.rebuild_frame(page, "Inbox", "", [], "", Callable())
	content = frame["body"]
	_list_scroll = null
	_list = null
	_preview_scroll = null

	if GameState.promotion == null:
		content.add_child(UITheme.label("No game in progress.", "Dim"))
		return

	UIManager.set_context("Inbox", _subtitle_text())
	# (Phase 96) One plain panel - the filters are a drop-down in the list column now, not a tab strip.
	var panel: PanelContainer = UITheme.card()
	UITheme.fill(panel)
	content.add_child(panel)
	var body := VBoxContainer.new()
	UITheme.fill(body)
	panel.add_child(body)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	UITheme.fill(row)
	row.add_child(_build_list_column())
	# The message sits in a card of its own inside the one panel.
	var preview_card: PanelContainer = UITheme.card("CardAlt")
	UITheme.fill(preview_card)
	preview_card.size_flags_stretch_ratio = 2.4
	_preview_scroll = ScrollContainer.new()
	_preview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.fill(_preview_scroll)
	_preview_slot = VBoxContainer.new()
	_preview_slot.add_theme_constant_override("separation", 12)
	_preview_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_scroll.add_child(_preview_slot)
	preview_card.add_child(_preview_scroll)
	row.add_child(preview_card)
	body.add_child(row)
	_fill_list()
	_show_preview()
	_select_default()


## (After phase 99, the user's request) The reading pane is never empty while there is mail: with nothing selected, the OLDEST UNREAD
## message in the list (the one waiting longest) is opened - or, with everything read, the newest. Opening it marks it read, as a click
## would.
func _select_default() -> void:
	if not _selected.is_empty():
		return
	var messages: Array[Dictionary] = get_visible_messages()
	if messages.is_empty():
		return
	var pick: Dictionary = messages[0]   # newest first
	for i in range(messages.size() - 1, -1, -1):
		if not messages[i]["read"]:
			pick = messages[i]
			break
	_select_message(pick)
	# Bring its row into view (it can be far down the list) once the list is laid out.
	_scroll_to_selected.call_deferred()


func _scroll_to_selected() -> void:
	if _list_scroll == null or not is_instance_valid(_list_scroll):
		return
	for entry in _message_rows:
		if entry["message"] == _selected:
			_list_scroll.ensure_control_visible(entry["row"])
			return


## (Phase 96) The toolbar pinned under the message list: Mark All Read and Delete Read. Both refresh the list, the counts and the reading
## pane in place rather than rebuilding the page.
func _build_list_toolbar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	var read_button := Button.new()
	read_button.name = "MarkAllRead"
	read_button.text = "Mark All Read"
	read_button.pressed.connect(func():
		Inbox.mark_all_read()
		_refresh_after_change()
	)
	bar.add_child(read_button)
	var clear_button := Button.new()
	clear_button.name = "DeleteRead"
	clear_button.text = "Delete Read"
	UITheme.make_danger(clear_button)
	clear_button.tooltip_text = "Delete every message you have read"
	clear_button.pressed.connect(func():
		Inbox.delete_read()
		if not _selected.is_empty() and not GameState.inbox.has(_selected):
			_selected = {}
		_refresh_after_change()
		_show_preview()
		_select_default()
	)
	bar.add_child(clear_button)
	return bar


## (Phase 96) After the toolbar changes messages: the list (keeping its scroll), the drop-down's counts and the top bar's context.
func _refresh_after_change() -> void:
	_fill_list(true)
	_refresh_category_counts()
	UIManager.set_context("Inbox", _subtitle_text())


func _subtitle_text() -> String:
	var unread: int = Inbox.get_unread_count()
	return "%s  -  %d unread" % [UITheme.plural(GameState.inbox.size(), "message"), unread]


## (Phase 96) A category drop-down item's text: "Roster (9)", or "Roster (2 new / 9)" with unread messages in it ("" = All Messages).
static func get_category_text(category: String) -> String:
	var total: int = 0
	var unread: int = 0
	for message in GameState.inbox:
		if category == "" or message["category"] == category:
			total += 1
			if not message["read"]:
				unread += 1
	var label_text: String = ALL_ITEM if category == "" else category
	return "%s (%d new / %d)" % [label_text, unread, total] if unread > 0 else "%s (%d)" % [label_text, total]


## (Phase 96) Rewrites the drop-down's counts in place (the choice stays).
func _refresh_category_counts() -> void:
	if _category == null or not is_instance_valid(_category):
		return
	_category.set_item_text(0, get_category_text(""))
	for i in range(Inbox.CATEGORIES.size()):
		_category.set_item_text(i + 1, get_category_text(Inbox.CATEGORIES[i]))


## (Phase 96) A category was chosen: only the list is refilled.
func _set_filter(index: int) -> void:
	_filter = "" if index <= 0 else Inbox.CATEGORIES[index - 1]
	_shown_count = PAGE_SIZE
	_fill_list(true)


## The left of the panel: the search box and the category drop-down, the message list scrolling on its own, and (phase 96) the toolbar
## pinned under it.
func _build_list_column() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	UITheme.fill(column)
	column.size_flags_stretch_ratio = 0.85
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 10)
	var search := LineEdit.new()
	search.placeholder_text = "Search messages..."
	search.clear_button_enabled = true
	search.text = _query
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(text: String):
		_query = text.strip_edges()
		_shown_count = PAGE_SIZE
		_fill_list()
	)
	filters.add_child(search)
	_category = OptionButton.new()
	_category.name = "CategoryFilter"
	_category.add_item(get_category_text(""))
	for category in Inbox.CATEGORIES:
		_category.add_item(get_category_text(category))
	_category.select(Inbox.CATEGORIES.find(_filter) + 1 if _filter != "" else 0)
	_category.item_selected.connect(_set_filter)
	filters.add_child(_category)
	column.add_child(filters)
	# The list scrolls on its own, with its scrollbar always showing so a long log is obviously scrollable.
	_list_scroll = ScrollContainer.new()
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	UITheme.fill(_list_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.add_child(_list)
	column.add_child(_list_scroll)
	column.add_child(_build_list_toolbar())
	return column


## The messages in the current tab that match the search: subject, text or sender, ignoring case.
func get_visible_messages() -> Array[Dictionary]:
	var messages: Array[Dictionary] = Inbox.get_messages(_filter)
	if _query == "":
		return messages
	var needle: String = _query.to_lower()
	var found: Array[Dictionary] = []
	for message in messages:
		if String(message["subject"]).to_lower().contains(needle) or String(message["body"]).to_lower().contains(needle) or Inbox.get_sender(message).to_lower().contains(needle):
			found.append(message)
	return found


## (Re)fills the message list only - the search box and the reading pane stay as they are. (Phase 96) `hold_scroll`: stay where the list
## was scrolled to (as far as the new list goes) - a filter change or a toolbar action.
func _fill_list(hold_scroll: bool = false) -> void:
	if _list == null:
		return
	if hold_scroll and _list_scroll != null:
		var scroll_to: int = _list_scroll.scroll_vertical
		_restore_scroll.call_deferred(scroll_to)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_message_rows = []
	var messages: Array[Dictionary] = get_visible_messages()
	if messages.is_empty():
		var empty_text: String = "No messages match \"%s\"." % _query if _query != "" else ("Nothing here." if _filter != "" else "Your inbox is empty. Things worth knowing will show up here.")
		var empty := UITheme.label(empty_text, "Dim")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(empty)
		return
	for i in range(mini(_shown_count, messages.size())):
		_list.add_child(_build_message_row(messages[i]))
	if messages.size() > _shown_count:
		var more := Button.new()
		more.text = "Show older messages (%d more)" % (messages.size() - _shown_count)
		more.pressed.connect(func():
			var keep_scroll: int = _list_scroll.scroll_vertical
			_shown_count += PAGE_SIZE
			_fill_list()
			await get_tree().process_frame
			if is_instance_valid(_list_scroll):
				_list_scroll.scroll_vertical = keep_scroll
		)
		_list.add_child(more)


## (Phase 96) Puts the list back at `scroll_to` once the refilled list has been laid out (the ScrollContainer clamps it to the new length).
func _restore_scroll(scroll_to: int) -> void:
	if _list_scroll != null and is_instance_valid(_list_scroll):
		_list_scroll.scroll_vertical = scroll_to


## One message as a clickable card: subject (bold via "H3" while unread, plain once read) on top,
## then "From: sender" in the category's colour with the age right-aligned after it. The whole
## card is the click target (UITheme.ignore_mouse on everything inside it, gui_input on the card
## itself - the same click-to-select recipe start_screen.gd's preset/database cards use), and a
## gold "CardSelected" border marks the one currently open in the reading pane.
func _build_message_row(message: Dictionary) -> PanelContainer:
	var row: PanelContainer = UITheme.card("CardSelected" if message == _selected else "Card")
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	row.add_child(inner)

	var subject_text: String = ("(!)  " if Requests.is_open(message) else "") + String(message["subject"])
	var subject: Label = UITheme.label(subject_text, "H3" if not message["read"] else "")
	subject.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(subject)

	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 12)
	var from_label := UITheme.label("From: %s" % Inbox.get_sender(message))
	from_label.add_theme_color_override("font_color", CATEGORY_COLORS.get(message["category"], UITheme.TEXT_DIM))
	from_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(from_label)
	meta_row.add_child(UITheme.label(Inbox.get_age_text(message), "Small"))
	inner.add_child(meta_row)

	UITheme.ignore_mouse(inner)
	row.gui_input.connect(_on_row_input.bind(message))
	_message_rows.append({"message": message, "row": row, "subject": subject})
	return row


func _on_row_input(event: InputEvent, message: Dictionary) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_select_message(message)


## Reads a message: marks it read and opens it in the preview pane, restyling only the
## previously- and newly-selected rows in place (never rebuilding the list - it stays exactly
## where it was scrolled to).
func _select_message(message: Dictionary) -> void:
	var previous: Dictionary = _selected
	_selected = message
	Inbox.mark_read(_selected)
	_restyle_row(previous)
	_restyle_row(_selected)
	# (The unread count lives in the top bar's context now.)
	UIManager.set_context("Inbox", _subtitle_text())
	_refresh_category_counts()
	_show_preview()


func _restyle_row(message: Dictionary) -> void:
	for entry in _message_rows:
		if entry["message"] == message:
			var row: PanelContainer = entry["row"]
			row.theme_type_variation = "CardSelected" if message == _selected else "Card"
			var subject: Label = entry["subject"]
			subject.theme_type_variation = "H3" if not message["read"] else ""
			return


## Opens the card for answering a request (see RequestPopup).
func _open_request(message: Dictionary) -> void:
	var popup := RequestPopup.new()
	add_child(popup)
	popup.answered.connect(_build_screen)
	popup.negotiate_requested.connect(_open_request_negotiation)
	popup.open(message)


## The request card has closed and the player wants to negotiate: a new deal for the requester
## (a raise), or a free agent they asked you to sign.
func _open_request_negotiation(message: Dictionary, subject: Wrestler, is_signing: bool) -> void:
	await get_tree().process_frame
	var popup := ContractPopup.new()
	add_child(popup)
	popup.agreed.connect(func():
		Requests.resolve(message)
		if is_signing:
			var asker: Wrestler = GameState.get_wrestler_by_name(message["request"]["wrestler"])
			if asker != null:
				asker.morale = mini(asker.morale + 8, 100)
				Contracts.change_opinion(asker, 8)
		_build_screen()
	)
	popup.open_wrestler(subject, is_signing)


## (After phase 89) What a message's link points at, in words for its "Regarding" line: a screen's name ("Staff" for
## res://ui/screens/staff_screen.tscn), or the person, storyline, group, title or show it names. "" for no link.
static func describe_link(link: String) -> String:
	if link == "":
		return ""
	if link.begins_with("res://"):
		var screen_name: String = link.get_file().get_basename().trim_suffix("_screen").replace("_", " ")
		return screen_name.capitalize()
	var parts: PackedStringArray = link.split(":", true, 1)
	return parts[1] if parts.size() >= 2 else link


## The top of an email: the subject in big letters, then From / To / Date lines - and Regarding, a link to what the message is about - with
## a category badge, and a rule under them.
func _build_header_block(message: Dictionary) -> Control:
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 8)
	var subject := UITheme.label(String(message["subject"]), "H2")
	subject.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subject.custom_minimum_size = Vector2(PANE_WIDTH, 0)
	subject.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	block.add_child(subject)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	var recipient: String = GameState.player.get_full_name() if GameState.player != null else "Booker"
	var color: Color = CATEGORY_COLORS.get(message["category"], UITheme.TEXT_DIM)
	var rows: Array = [
		["From:", Inbox.get_sender(message), color],
		["To:", "%s (Booker)" % recipient, UITheme.TEXT],
		["Date:", "%s  (%s)" % [GameState.get_date_from_total_days(int(message["day"])), Inbox.get_age_text(message).to_lower()], UITheme.TEXT],
	]
	for row in rows:
		var key_label := UITheme.label(String(row[0]), "Dim")
		key_label.name = "Key%s" % String(row[0]).trim_suffix(":")
		grid.add_child(key_label)
		var value_label := UITheme.label(String(row[1]))
		value_label.name = "Value%s" % String(row[0]).trim_suffix(":")
		value_label.add_theme_color_override("font_color", row[2])
		grid.add_child(value_label)
	# (After phase 89) Where the message leads - the old Open button, as a link in the header.
	var regarding: String = describe_link(String(message.get("link", "")))
	if regarding != "":
		var key_label := UITheme.label("Regarding:", "Dim")
		key_label.name = "KeyRegarding"
		grid.add_child(key_label)
		var link := LinkButton.new()
		link.name = "ValueRegarding"
		link.text = "%s  ›" % regarding
		link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
		link.tooltip_text = "Open %s" % regarding
		link.pressed.connect(func():
			if not Inbox.open_link(String(message["link"])):
				UIManager.show_toast("That is no longer available.", true)
		)
		grid.add_child(link)
	block.add_child(grid)

	var badge_row := HFlowContainer.new()
	badge_row.add_theme_constant_override("h_separation", 10)
	badge_row.add_child(UITheme.badge(String(message["category"]), color))
	block.add_child(badge_row)
	block.add_child(HSeparator.new())
	return block


## A link in the message was clicked: `meta` is the index into _refs.
func _on_meta_clicked(meta: Variant) -> void:
	var index: int = int(str(meta))
	if index < 0 or index >= _refs.size():
		return
	if not Inbox.open_link(String(_refs[index]["link"])):
		UIManager.show_toast("%s is no longer available." % _refs[index]["name"], true)


func _show_preview() -> void:
	for child in _preview_slot.get_children():
		_preview_slot.remove_child(child)
		child.queue_free()
	# A newly opened message starts at its top (the list keeps its own scroll).
	if _preview_scroll != null:
		_preview_scroll.scroll_vertical = 0
	if _selected.is_empty():
		_preview_slot.add_child(UITheme.label("Select a message to read it.", "Dim"))
		return

	_preview_slot.add_child(_build_header_block(_selected))

	# The text, with every person, title and group in it a link. (A RichTextLabel is a Godot label that understands [url] tags: clicking one
	# fires meta_clicked with whatever was in the tag - here the index into _refs.)
	_refs = Inbox.find_refs("%s\n%s" % [_selected["subject"], _selected["body"]])
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(PANE_WIDTH, 0)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_font_override("normal_font", UITheme.body_font())
	body.add_theme_font_size_override("normal_font_size", UITheme.SIZE_BODY)
	body.add_theme_color_override("default_color", UITheme.TEXT)
	body.text = Inbox.to_bbcode(String(_selected["body"]), _refs)
	body.meta_clicked.connect(_on_meta_clicked)
	_preview_slot.add_child(body)

	# A request from a wrestler needs an answer.
	var request: Dictionary = Requests.get_request(_selected)
	if not request.is_empty():
		var status: String = request["status"]
		if status == "open":
			var days_left: int = int(request["expires_day"]) - GameState.get_total_days_elapsed()
			var due := UITheme.label("A response is needed within %s." % UITheme.plural(maxi(days_left, 0), "day"), "H3")
			due.add_theme_color_override("font_color", UITheme.GOLD)
			due.autowrap_mode = TextServer.AUTOWRAP_WORD
			due.custom_minimum_size = Vector2(380, 0)
			_preview_slot.add_child(due)
			var respond := Button.new()
			respond.text = "Respond"
			UITheme.make_primary(respond)
			respond.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			respond.pressed.connect(_open_request.bind(_selected))
			_preview_slot.add_child(respond)
		else:
			_preview_slot.add_child(UITheme.label({"resolved": "You have answered this.", "expired": "You never answered: it counted as a no.", "closed": "No longer relevant."}.get(status, ""), "Dim"))
