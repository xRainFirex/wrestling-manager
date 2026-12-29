extends OverlayPanel
class_name ModManagerPopup

## "Custom Databases & Community Mods", from the main menu: open the databases folder, export a starter template, see which
## databases are installed (and validate each in an ImportLogPopup), with a short walkthrough of how a mod is put together.
## Picking a database to play happens in the New Game wizard's Database step (see StartScreen).
##
## Usage:
##   var popup := ModManagerPopup.new()
##   add_child(popup)
##   popup.open()

const DATABASES_DIR: String = "user://databases/"
const STEPS: Array[String] = [
	"Create a subfolder inside user://databases/<ModName>/ (Open Databases Folder takes you there).",
	"Add any of the JSON data files you want: wrestlers.json, promotion.json, titles.json, staff.json, rivals.json, storylines.json, moves.json. Anything you leave out is generated as normal.",
	"Include 256x256 PNGs for portraits and logos.",
	"Start a New Game and pick your database at Step 0.",
]

var _list: VBoxContainer = null


func open() -> void:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.custom_minimum_size = Vector2(760, 0)

	var header := HBoxContainer.new()
	var title_label := UITheme.label("Custom Databases & Community Mods", "H2")
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.tooltip_text = "Close (Esc)"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	header.add_child(close_button)
	body.add_child(header)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 10)
	var open_button := Button.new()
	open_button.text = "Open Databases Folder"
	UITheme.make_primary(open_button)
	open_button.pressed.connect(_open_folder)
	toolbar.add_child(open_button)
	var export_button := Button.new()
	export_button.text = "Export Starter Template"
	export_button.pressed.connect(_export_template)
	toolbar.add_child(export_button)
	var refresh_button := Button.new()
	refresh_button.text = "Refresh List"
	refresh_button.pressed.connect(_refresh_list)
	toolbar.add_child(refresh_button)
	body.add_child(toolbar)

	body.add_child(_build_walkthrough())

	body.add_child(UITheme.caption("Installed Databases"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 240)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	body.add_child(scroll)

	var done_button := Button.new()
	done_button.text = "Close"
	done_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	done_button.pressed.connect(close)
	body.add_child(done_button)

	_refresh_list()
	present(body)


func _build_walkthrough() -> Control:
	var card: PanelContainer = UITheme.card("CardAlt")
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	column.add_child(UITheme.label("Installing a Mod", "H3"))
	for i in range(STEPS.size()):
		var step := UITheme.label("%d.  %s" % [i + 1, STEPS[i]], "Small")
		step.autowrap_mode = TextServer.AUTOWRAP_WORD
		step.custom_minimum_size = Vector2(700, 0)
		column.add_child(step)
	return card


func _refresh_list() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var mods: Array[String] = Importer.list_mods()
	if mods.is_empty():
		var none := UITheme.label("No custom databases found. Click 'Export Starter Template' or 'Open Databases Folder' to begin.", "Dim")
		none.autowrap_mode = TextServer.AUTOWRAP_WORD
		none.custom_minimum_size = Vector2(700, 0)
		_list.add_child(none)
		return
	for mod_name in mods:
		_list.add_child(_build_row(mod_name))


## One installed database: its name, what it holds, how many notes validation raised, and a Validate button.
func _build_row(mod_name: String) -> Control:
	var report: Dictionary = Importer.validate(mod_name)
	var card: PanelContainer = UITheme.card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UITheme.label(mod_name, "H3"))
	var bits: Array[String] = [UITheme.plural(int(report["wrestler_count"]), "wrestler"), UITheme.plural(int(report["title_count"]), "title")]
	if bool(report["has_promotion"]):
		bits.append("a promotion")
	for key in [["staff_count", "staff member"], ["storyline_count", "storyline"], ["rival_count", "rival"]]:
		if int(report[key[0]]) > 0:
			bits.append(UITheme.plural(int(report[key[0]]), key[1]))
	var contents := UITheme.label(", ".join(PackedStringArray(bits)), "Small")
	contents.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	contents.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.add_child(contents)
	row.add_child(info)
	var errors: int = (report["errors"] as Array).size()
	var warnings: int = (report["warnings"] as Array).size()
	if errors > 0:
		row.add_child(UITheme.badge(UITheme.plural(errors, "error"), UITheme.RED))
	elif warnings > 0:
		row.add_child(UITheme.badge(UITheme.plural(warnings, "warning"), UITheme.ORANGE))
	else:
		row.add_child(UITheme.badge("OK", UITheme.GREEN))
	var validate_button := Button.new()
	validate_button.text = "Validate"
	validate_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	validate_button.pressed.connect(_open_import_log.bind(mod_name))
	row.add_child(validate_button)
	return card


func _open_import_log(mod_name: String) -> void:
	var popup := ImportLogPopup.new()
	add_child(popup)
	popup.open(mod_name)


func _open_folder() -> void:
	var path: String = ProjectSettings.globalize_path(DATABASES_DIR)
	var error: Error = DirAccess.make_dir_recursive_absolute(path)
	if error != OK and error != ERR_ALREADY_EXISTS:
		UIManager.show_toast("Couldn't create the databases folder (%s)" % error_string(error), true)
		return
	error = OS.shell_open(path)
	if error != OK:
		UIManager.show_toast("Couldn't open %s (%s)" % [path, error_string(error)], true)


func _export_template() -> void:
	var path: String = Importer.export_template()
	if path == "":
		UIManager.show_toast("Couldn't write the template.", true)
		return
	_refresh_list()
	refit()
	UIManager.show_toast("Template written to %s" % path)
