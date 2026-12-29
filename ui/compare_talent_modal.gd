extends OverlayPanel
class_name CompareTalentModal

## (Phase 99) Two or three free agents (or rivals' wrestlers) side by side, from the Free Agency screen's ticked rows: one column each,
## one row per fact - where they're from, sex, age, size, style, gimmick, alignment, ability and potential (as your scouts see them),
## interest in you, the pay they'd want and whether a work visa is needed. The best value in a numeric row is picked out in gold.
## Built from the screen's view entries (TalentMarket.get_entries), so nothing is materialised just to compare.
##
## Usage:
##   var modal := CompareTalentModal.new()
##   add_child(modal)
##   modal.open(entries)

const COLUMN_WIDTH: int = 300
const LABEL_WIDTH: int = 170


func open(entries: Array[Dictionary]) -> void:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.add_child(UITheme.label("Compare", "H2"))

	var grid := GridContainer.new()
	grid.columns = entries.size() + 1
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 10)
	grid.add_child(Control.new())
	for entry in entries:
		var title := UITheme.label(String(entry["name"]), "H3")
		title.add_theme_font_override("font", UITheme.heading_font())
		title.custom_minimum_size.x = COLUMN_WIDTH
		grid.add_child(title)

	# [caption, getter (entry -> text), numeric key for "best" (higher is better unless it's pay), lower_is_better]
	var rows: Array = [
		["Territory", func(e: Dictionary): return String(e["territory"]), Callable(), false],
		["Nationality", func(e: Dictionary): return String(e["nationality"]), Callable(), false],
		["Sex", func(e: Dictionary): return String(e["gender"]), Callable(), false],
		["Age", func(e: Dictionary): return str(int(e["age"])), Callable(), false],
		["Height", func(e: Dictionary): return FreeAgencyFilters.format_height(int(e["height"])), Callable(), false],
		["Weight", func(e: Dictionary): return "%d lbs" % int(e["weight"]), Callable(), false],
		["Best style", func(e: Dictionary): return FreeAgencyFilters.style_label(String(e["style"])), Callable(), false],
		["Gimmick", func(e: Dictionary): return String(e["gimmick"]), Callable(), false],
		["Alignment", func(e: Dictionary): return String(e["disposition"]), Callable(), false],
		["Ability", func(e: Dictionary): return String(e["ability"]["display"]), func(e: Dictionary): return float(e["ability"].get("stars", -1.0)), false],
		["Potential", func(e: Dictionary): return String(e["potential"]["display"]), func(e: Dictionary): return float(e["potential"].get("stars", -1.0)), false],
		["Interest in you", func(e: Dictionary): return TalentMarket.get_interest_word(int(e["interest"])), func(e: Dictionary): return float(e["interest"]), false],
		["Wants about", func(e: Dictionary): return "%s / show" % UITheme.money(int(e["wage"])), func(e: Dictionary): return float(e["wage"]), true],
		["Work visa", func(e: Dictionary): return "Needed" if bool(e["visa"]) else "No", Callable(), false],
		["Contract", func(e: Dictionary): return String(e["status"]) if String(e["employer"]) != "" else "Free agent", Callable(), false],
	]
	for row in rows:
		var caption := UITheme.label(String(row[0]), "Small")
		caption.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		caption.custom_minimum_size.x = LABEL_WIDTH
		grid.add_child(caption)
		var best: float = -INF
		var scorer: Callable = row[2]
		if scorer.is_valid():
			for entry in entries:
				var value: float = float(scorer.call(entry))
				if value < 0.0:
					continue
				var score: float = -value if bool(row[3]) else value
				best = maxf(best, score)
		for entry in entries:
			var value_label := UITheme.label(String(row[1].call(entry)))
			value_label.autowrap_mode = TextServer.AUTOWRAP_WORD
			value_label.custom_minimum_size.x = COLUMN_WIDTH
			if scorer.is_valid() and best > -INF and entries.size() > 1:
				var mine: float = float(scorer.call(entry))
				if mine >= 0.0 and is_equal_approx(-mine if bool(row[3]) else mine, best):
					value_label.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
			grid.add_child(value_label)
	body.add_child(grid)

	var close_button := Button.new()
	close_button.text = "Close"
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_button.pressed.connect(close)
	body.add_child(close_button)
	present(body)
