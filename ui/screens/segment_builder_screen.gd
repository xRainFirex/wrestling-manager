extends Control

## (Phase 91) The SEGMENT BUILDER as a full page (UIManager.open_segment_builder opens it from a show's card - Add a Segment, a segment
## slot, or Edit on a booked segment): a locked frame whose body is a SegmentPopup in page mode (see SegmentPopup.page_mode /
## _present_page) - the Match Builder page's layout, with the roster and profile on the right. Nothing scrolls as a page.
## The request (the show, the segment being edited, the card slot, the kind to start on) is UIManager.booking_request; Add to Card hands the
## segment to UIManager.finish_segment_builder, which goes Back to the show - the event screen puts it on the card (_take_built_segment).
## Cancel, or leaving the page any other way, goes Back with nothing.

@onready var page: VBoxContainer = $Page

var _builder: SegmentPopup = null
var _finished: bool = false


func _ready() -> void:
	var request: Dictionary = UIManager.booking_request
	var target_show: Show = request.get("show") as Show
	var existing: Dictionary = request.get("existing", {})
	var title_text: String = "Edit Segment" if not existing.is_empty() else "Add a Segment"
	var frame: Dictionary = UITheme.rebuild_frame(page, title_text, target_show.show_name if target_show != null else "", [], "", Callable())
	var body: VBoxContainer = frame["body"]
	if target_show == null or String(request.get("path", "")) != UIManager.SEGMENT_BUILDER_PATH:
		body.add_child(UITheme.label("Nothing to book here: add a segment from a show's card.", "Dim"))
		return

	_builder = SegmentPopup.new()
	_builder.page_mode = true
	_builder.preferred_kind = String(request.get("preferred_kind", ""))
	UITheme.fill(_builder)
	body.add_child(_builder)
	_builder.built.connect(_on_built)
	_builder.closed.connect(_on_closed)
	_builder.open(target_show, existing)


func _on_built(segment: Dictionary) -> void:
	_finished = true
	UIManager.finish_segment_builder.call_deferred(segment)


## Cancel (the builder's close() also runs after Add - then _on_built has already sent the segment).
func _on_closed() -> void:
	if _finished:
		return
	_finished = true
	UIManager.finish_segment_builder.call_deferred({})
