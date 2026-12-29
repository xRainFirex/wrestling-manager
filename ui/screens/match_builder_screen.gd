extends Control

## (Phase 88) The MATCH BUILDER as a full page (UIManager.open_match_builder opens it from a show's card): a locked frame whose body is a
## MatchBuilderPopup in page mode (see MatchBuilderPopup.page_mode / _present_page) - the configuration bar on top, the sides and a
## built-in roster selector side by side, the inspector and the actions at the bottom. Nothing scrolls as a page.
## The request (the show, the match being edited, a dark-match preset, the card slot) is UIManager.booking_request; Save hands the
## match to UIManager.finish_match_builder, which goes Back to the show - the event screen puts it on the card (_take_built_match).
## Cancel goes Back with nothing (a new match is kept as the show's draft, as the overlay did).

@onready var page: VBoxContainer = $Page

var _builder: MatchBuilderPopup = null
var _finished: bool = false


func _ready() -> void:
	var request: Dictionary = UIManager.booking_request
	var target_show: Show = request.get("show") as Show
	var existing: Dictionary = request.get("existing", {})
	var title_text: String = "Edit Match" if not existing.is_empty() else "Book a Match"
	var frame: Dictionary = UITheme.rebuild_frame(page, title_text, target_show.show_name if target_show != null else "", [], "", Callable())
	var body: VBoxContainer = frame["body"]
	if request.is_empty():
		body.add_child(UITheme.label("Nothing to book here: open the Match Builder from a show's card.", "Dim"))
		return

	_builder = MatchBuilderPopup.new()
	_builder.page_mode = true
	_builder.preset_dark = bool(request.get("preset_dark", false))
	UITheme.fill(_builder)
	body.add_child(_builder)
	_builder.built.connect(_on_built)
	_builder.closed.connect(_on_closed)
	_builder.open(target_show, existing)


func _on_built(match_data: Dictionary) -> void:
	_finished = true
	UIManager.finish_match_builder.call_deferred(match_data)


## Cancel (the builder's close() also runs after a save - then _on_built has already sent the match).
func _on_closed() -> void:
	if _finished:
		return
	_finished = true
	UIManager.finish_match_builder.call_deferred({})


## Left through the sidebar or Back instead of Save / Cancel: keep an unfinished new match as the show's draft.
func _exit_tree() -> void:
	if not _finished and is_instance_valid(_builder):
		_builder.save_draft_on_leave()
