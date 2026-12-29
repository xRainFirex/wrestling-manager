extends OverlayPanel
class_name BoardRequestPopup

## (Phase 75) "Board Requests": ask the owners for more roster places, a bigger star allowance, a staff slot, or a facility upgrade (see
## Boardroom.get_available_board_requests / submit_board_request). One card per request - what it does, where you are and where it would
## take you, what it costs up front and a month, and whether the board will hear it (and on what grounds it would say no) - with a Submit
## button. The board's answer shows at the top; recent decisions are listed underneath. Built in code like every popup.
##
## Usage:
##   var popup := BoardRequestPopup.new()
##   add_child(popup)
##   popup.decided.connect(_on_board_decided)   # optional - fires after every submitted request
##   popup.open()          # or open("academy_facility") to put that request first

## Emitted after a request is put to the board (accepted or not), so the screen behind can refresh.
signal decided(result: Dictionary)

const WIDTH: float = 820.0

var _body: VBoxContainer = null
var _focus: String = ""
var _last_result: Dictionary = {}


func open(focus_request: String = "") -> void:
	_focus = focus_request
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(WIDTH, 0)
	root.add_theme_constant_override("separation", 12)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 12)
	root.add_child(_body)
	var close_row := HBoxContainer.new()
	close_row.alignment = BoxContainer.ALIGNMENT_END
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close)
	close_row.add_child(close_button)
	root.add_child(close_row)
	_rebuild()
	present(root)


func _rebuild() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_body.add_child(UITheme.label("Board Requests", "H1"))
	var confidence: int = int(GameState.boardroom.confidence["board"])
	var standing := UITheme.label("The board is %s. Cash: %s. Requests need the board at least fairly confident; each also has its own test (money in the bank, or a profitable month). A request that's turned down can't be asked again for %d days, and the board takes one facility project every %d days." % [
		GameState.get_confidence_tier(confidence).to_lower(), UITheme.money(int(GameState.finances.balance)), Boardroom.REJECT_COOLDOWN_DAYS, Boardroom.FACILITY_COOLDOWN_DAYS], "Dim")
	standing.autowrap_mode = TextServer.AUTOWRAP_WORD
	standing.custom_minimum_size = Vector2(WIDTH - 20, 0)
	_body.add_child(standing)

	if not _last_result.is_empty():
		var accepted: bool = String(_last_result["result"]) == "accepted"
		var verdict := UITheme.label("%s: %s" % ["Approved" if accepted else ("Turned down" if String(_last_result["result"]) == "rejected" else "Not now"), _last_result["reason"]])
		verdict.add_theme_color_override("font_color", UITheme.GREEN if accepted else UITheme.ORANGE)
		verdict.autowrap_mode = TextServer.AUTOWRAP_WORD
		verdict.custom_minimum_size = Vector2(WIDTH - 20, 0)
		_body.add_child(verdict)

	var requests: Array[Dictionary] = Boardroom.get_available_board_requests()
	requests.sort_custom(func(a, b): return a["id"] == _focus and b["id"] != _focus)
	for request in requests:
		_body.add_child(_build_request_card(request))

	var history: Array = Boardroom.get_request_history()
	if not history.is_empty():
		_body.add_child(UITheme.caption("Recent decisions"))
		for entry in history.slice(0, 5):
			var line := UITheme.label("%s  %s - %s%s" % [entry["date"], entry["label"], "approved" if entry["accepted"] else "turned down", (" (%s)" % entry["reason"]) if not entry["accepted"] else ""], "Small")
			line.add_theme_color_override("font_color", UITheme.GREEN if entry["accepted"] else UITheme.TEXT_DIM)
			line.autowrap_mode = TextServer.AUTOWRAP_WORD
			line.custom_minimum_size = Vector2(WIDTH - 20, 0)
			_body.add_child(line)


func _build_request_card(request: Dictionary) -> Control:
	var card: PanelContainer = UITheme.card("CardRow")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	title_row.add_child(UITheme.label(String(request["label"]), "H3"))
	title_row.add_child(UITheme.badge("%s -> %s" % [request["current"], request["next"]], UITheme.BLUE))
	info.add_child(title_row)
	var text := UITheme.label(String(request["text"]), "Small")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size = Vector2(WIDTH - 220, 0)
	info.add_child(text)
	if int(request["cost"]) > 0 or int(request["upkeep"]) > 0:
		var money := UITheme.label("Costs %s up front, then %s a month more upkeep." % [UITheme.money(int(request["cost"])), UITheme.money(int(request["upkeep"]))], "Small")
		money.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
		info.add_child(money)
	var reason: String = String(request["reason"])
	if reason != "":
		var why := UITheme.label(reason, "Small")
		why.add_theme_color_override("font_color", UITheme.ORANGE if bool(request["available"]) else UITheme.TEXT_MUTED)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD
		why.custom_minimum_size = Vector2(WIDTH - 220, 0)
		info.add_child(why)
	row.add_child(info)
	var submit := Button.new()
	submit.text = "Submit Request"
	submit.custom_minimum_size = Vector2(160, 0)
	submit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	submit.disabled = not bool(request["available"])
	if bool(request["available"]) and reason == "":
		UITheme.make_primary(submit)
	submit.tooltip_text = "The board will turn this down: %s" % reason if reason != "" and bool(request["available"]) else ""
	submit.pressed.connect(_submit.bind(String(request["id"])))
	row.add_child(submit)
	return card


func _submit(request_id: String) -> void:
	_last_result = Boardroom.submit_board_request(request_id)
	decided.emit(_last_result)
	UIManager.request_topbar_refresh()
	_rebuild()
