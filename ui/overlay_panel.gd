extends Control
class_name OverlayPanel

## A MODAL OVERLAY, the base of the booking popups (MatchBuilderPopup, SegmentPopup, PostMatchPopup). It is an ordinary Control drawn over the whole window - a dimmed
## backdrop that swallows clicks, and a centred panel - instead of a PopupPanel. A PopupPanel is a separate operating-system window that closes whenever the game
## window loses focus (alt-tabbing to another program used to throw away a half-built match); an overlay is just part of the scene, so it stays until you add or cancel.
## It is put on UIManager.overlay_host (the main layout) so it covers the sidebar and top bar too; with no layout (a test) it stays where it was added.
##
## Subclasses build their content in open(...) and call present(content). `close()` removes it; Escape closes it too.
##
## Usage (the same as the old popups):
##   var popup := MatchBuilderPopup.new()
##   add_child(popup)
##   popup.built.connect(_on_match_built)
##   popup.open(show)

## Emitted when the overlay is closed (added, cancelled or Escape).
signal closed

var _panel: PanelContainer = null
var _scroll: ScrollContainer = null


## Shows `content` in the centred panel. The panel is as big as the content wants (up to the window, less a margin) and scrolls only if the window is too small.
func present(content: Control) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	var host: Control = UIManager.overlay_host
	if is_instance_valid(host) and get_parent() != host:
		reparent(host)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not (get_parent() is Control):
		position = Vector2.ZERO
		size = get_viewport_rect().size

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.04, 0.08, 0.72)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = UITheme.card("Hero")
	center.add_child(_panel)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	_scroll.add_child(content)

	await get_tree().process_frame
	_fit()


## Sizes the panel to its content again: call it (it waits a frame) after showing or hiding parts of the form, so the card grows or shrinks to fit.
func refit() -> void:
	if _scroll == null:
		return
	await get_tree().process_frame
	_fit()


func _fit() -> void:
	if not is_instance_valid(_scroll) or _scroll.get_child_count() == 0:
		return
	var content: Control = _scroll.get_child(0)
	var fit: Vector2 = content.get_combined_minimum_size()
	var view: Vector2 = get_viewport_rect().size
	_scroll.custom_minimum_size = Vector2(minf(fit.x + 6.0, view.x - 60.0), minf(fit.y + 4.0, view.y - 110.0))


func close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		close()
