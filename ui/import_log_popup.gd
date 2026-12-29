extends PopupPanel
class_name ImportLogPopup

## Shows what Importer.validate() found for one mod: errors (a file is unusable as written,
## generated content fills the gap entirely) in red, warnings (one entry or field was skipped,
## the rest of the file still applies) in amber - each with the file and a best-effort line
## number. Built in code like every popup.
##
## Usage:
##   var popup := ImportLogPopup.new()
##   add_child(popup)
##   popup.open("MyMod")

const WIDTH: int = 620
const MAX_ROWS: int = 30


func open(mod_name: String) -> void:
	exclusive = true
	popup_hide.connect(queue_free)

	var report: Dictionary = Importer.validate(mod_name)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(body)

	body.add_child(UITheme.label("Database: %s" % mod_name, "H2"))
	var bits: Array[String] = [UITheme.plural(int(report["wrestler_count"]), "wrestler"), UITheme.plural(int(report["title_count"]), "title")]
	if bool(report["has_promotion"]):
		bits.append("a promotion")
	if int(report["staff_count"]) > 0:
		bits.append(UITheme.plural(int(report["staff_count"]), "staff member"))
	if int(report["storyline_count"]) > 0:
		bits.append(UITheme.plural(int(report["storyline_count"]), "storyline"))
	if int(report["rival_count"]) > 0:
		bits.append(UITheme.plural(int(report["rival_count"]), "rival"))
	if int(report["move_count"]) > 0:
		bits.append(UITheme.plural(int(report["move_count"]), "named move"))
	var summary := UITheme.label(", ".join(bits) + ".", "Dim")
	body.add_child(summary)

	var errors: Array = report["errors"]
	var warnings: Array = report["warnings"]
	if errors.is_empty() and warnings.is_empty():
		var clean := UITheme.label("Everything checks out - nothing to report.", "Dim")
		clean.add_theme_color_override("font_color", UITheme.GREEN)
		body.add_child(clean)
	else:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(WIDTH - 20, minf((errors.size() + warnings.size()) * 26.0 + 10.0, 360.0))
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 4)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		if not errors.is_empty():
			list.add_child(UITheme.caption("Errors - the whole file is skipped, generated content fills the gap"))
			for entry in (errors as Array).slice(0, MAX_ROWS):
				list.add_child(_row(entry, UITheme.RED))
		if not warnings.is_empty():
			list.add_child(UITheme.caption("Warnings - just that one entry (or field) was skipped"))
			for entry in (warnings as Array).slice(0, MAX_ROWS):
				list.add_child(_row(entry, UITheme.ORANGE))
		body.add_child(scroll)

	var close_button := Button.new()
	close_button.text = "Close"
	UITheme.make_primary(close_button)
	close_button.pressed.connect(hide)
	body.add_child(close_button)

	await get_tree().process_frame
	var fit: Vector2 = body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)


func _row(entry: Dictionary, color: Color) -> Control:
	var where: String = "%s:%d" % [entry["file"], int(entry["line"])] if int(entry["line"]) > 0 else String(entry["file"])
	var label := UITheme.label("%s - %s" % [where, entry["message"]], "Small")
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.custom_minimum_size = Vector2(WIDTH - 40, 0)
	return label
