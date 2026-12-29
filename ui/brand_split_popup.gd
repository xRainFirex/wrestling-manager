extends PopupPanel
class_name BrandSplitPopup

## Splitting the roster into two or three brands: pick how many, name them, and choose how the roster is divided
## (a draft lottery, a balanced split, or assigning everyone yourself). Rules are in simulation/brands.gd. Built in
## code like every popup.
##
## Usage:
##   var popup := BrandSplitPopup.new()
##   add_child(popup)
##   popup.done.connect(_on_split)      # the picks made (see Brands.split)
##   popup.open()

## Emitted after the roster has been split, with the picks made ([{"round", "pick", "brand", "wrestler"}]).
signal done(picks: Array)

var _count_dropdown: OptionButton = null
var _name_edits: Array[LineEdit] = []
var _method_dropdown: OptionButton = null
var _blurb: Label = null
var _warning: Label = null
var _tv_warning: Label = null


func open() -> void:
	exclusive = true
	popup_hide.connect(queue_free)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(520, 0)
	add_child(body)

	body.add_child(UITheme.label("Split the Roster into Brands", "H1"))
	var intro := UITheme.label("Each brand has its own roster. A branded show books only its own brand's wrestlers (plus a couple of guests); PPVs and Main Events are open to everyone. Titles stay open to every brand until you give them a brand on the title's page.", "Small")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	intro.custom_minimum_size = Vector2(500, 62)
	body.add_child(intro)

	body.add_child(UITheme.label("How many brands", "Dim"))
	_count_dropdown = OptionButton.new()
	_count_dropdown.add_item("Two brands")
	_count_dropdown.add_item("Three brands")
	_count_dropdown.item_selected.connect(func(_i): _refresh_names())
	body.add_child(_count_dropdown)

	body.add_child(UITheme.label("Names", "Dim"))
	for i in range(Brands.MAX_BRANDS):
		var edit := LineEdit.new()
		edit.text = Brands.DEFAULT_NAMES[i]
		_name_edits.append(edit)
		body.add_child(edit)

	body.add_child(UITheme.label("How to divide the roster", "Dim"))
	_method_dropdown = OptionButton.new()
	for method in Brands.METHODS:
		_method_dropdown.add_item(method)
	_method_dropdown.item_selected.connect(func(_i): _refresh_blurb())
	body.add_child(_method_dropdown)
	_blurb = UITheme.label("", "Small")
	_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	_blurb.custom_minimum_size = Vector2(500, 48)
	body.add_child(_blurb)

	# (Phase 87) Amber: more brands than weekly TV shows (Brands.get_tv_split_warning). It doesn't stop the split.
	_tv_warning = UITheme.label("", "Small")
	_tv_warning.add_theme_color_override("font_color", UITheme.YELLOW)
	_tv_warning.autowrap_mode = TextServer.AUTOWRAP_WORD
	_tv_warning.custom_minimum_size = Vector2(500, 0)
	body.add_child(_tv_warning)

	_warning = UITheme.label(" ")
	_warning.add_theme_color_override("font_color", UITheme.RED)
	_warning.autowrap_mode = TextServer.AUTOWRAP_WORD
	_warning.custom_minimum_size = Vector2(500, 44)
	body.add_child(_warning)

	var split_button := Button.new()
	split_button.text = "Split the Roster"
	UITheme.make_primary(split_button)
	split_button.pressed.connect(_on_split)
	body.add_child(split_button)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(hide)
	body.add_child(cancel)

	_refresh_names()
	_refresh_blurb()
	await get_tree().process_frame
	var fit: Vector2 = body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)


func _brand_count() -> int:
	return 2 + _count_dropdown.get_selected()


func _refresh_names() -> void:
	for i in range(_name_edits.size()):
		_name_edits[i].visible = i < _brand_count()
	_warning.text = " "
	if _tv_warning != null:
		_tv_warning.text = Brands.get_tv_split_warning(_brand_count())
		_tv_warning.visible = _tv_warning.text != ""


func _refresh_blurb() -> void:
	_blurb.text = String(Brands.METHOD_BLURBS[Brands.METHODS[_method_dropdown.get_selected()]])


func _on_split() -> void:
	var names: Array[String] = []
	for i in range(_brand_count()):
		names.append(_name_edits[i].text.strip_edges())
	var result: Dictionary = Brands.split(names, Brands.METHODS[_method_dropdown.get_selected()])
	if not result["ok"]:
		_warning.text = String(result["text"])
		return
	UIManager.show_toast(String(result["text"]))
	done.emit(result.get("picks", []))
	hide()
