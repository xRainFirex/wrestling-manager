extends PanelContainer
class_name WrestlerHoverCard

## A condensed read on a wrestler, shown on hover over a Match Builder pick (a dropdown or a
## card): disposition / champion / injury badges, then condition, morale and momentum bars and a hair row (Phase 47) -
## mirroring wrestler_detail_screen.gd's Status section at a smaller scale. One instance is made
## per MatchBuilderPopup.open() and reused for every hover (show_for/hide_card), not rebuilt each
## time. Positioned with plain global_position (added as a direct sibling of the popup's own
## scrolling content, not inside it, so it's never clipped or scrolled with the form). New UI
## infrastructure scoped to the Match Builder popup only (Phase 34) - not a generalized
## hover-flyout framework.

const WIDTH: float = 260.0


func _ready() -> void:
	theme_type_variation = "CardAlt"
	custom_minimum_size = Vector2(WIDTH, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 50
	visible = false


## Fills in and shows the card for `w`, positioned just to the right of `near_control` (or to its
## left, if it would run off the screen). `is_champion` is passed in rather than worked out here,
## so this class never has to know how MatchBuilderPopup caches its own title scan.
func show_for(w: Wrestler, near_control: Control, is_champion: bool) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	add_child(body)

	body.add_child(UITheme.label(w.get_display_name(), "H3"))

	var badges := HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 8)
	badges.add_theme_constant_override("v_separation", 4)
	badges.add_child(UITheme.badge(w.disposition, UITheme.disposition_color(w.disposition)))
	if is_champion:
		badges.add_child(UITheme.badge("Champion", UITheme.GOLD))
	if w.is_injured:
		badges.add_child(UITheme.badge("Injured", UITheme.RED))
	elif w.is_resting:
		badges.add_child(UITheme.badge("Resting", UITheme.ORANGE))
	elif Alignment.is_repackaging(w):
		badges.add_child(UITheme.badge("Repackaging", UITheme.TEAL))
	elif Resistance.is_walked_out(w):
		badges.add_child(UITheme.badge("Walked out", UITheme.RED))
	elif Discipline.is_suspended(w):
		badges.add_child(UITheme.badge("Suspended", UITheme.RED))
	body.add_child(badges)

	body.add_child(_stat_row("Condition", w.condition, "%d%%" % w.condition))
	body.add_child(_stat_row("Morale", w.morale, str(w.morale)))
	var momentum_color: Color = UITheme.GREEN if w.momentum > 0 else (UITheme.RED if w.momentum < 0 else UITheme.TEXT_DIM)
	body.add_child(_stat_row("Momentum", w.momentum, "%+d" % w.momentum, momentum_color, -50.0, 50.0))
	body.add_child(_hair_row(w))

	visible = true
	await get_tree().process_frame
	_position_near(near_control)


func hide_card() -> void:
	visible = false


func _stat_row(label_text: String, value: float, value_text: String, color: Color = Color(0, 0, 0, 0), min_value: float = 0.0, max_value: float = 100.0) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_label := UITheme.label(label_text, "Dim")
	name_label.custom_minimum_size.x = 76
	row.add_child(name_label)
	var bar: ProgressBar = UITheme.stat_bar(value, 90, color, min_value, max_value)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bar)
	var value_label := UITheme.label(value_text)
	value_label.custom_minimum_size.x = 44
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	return row


## Their hair, lined up with the stat rows (Phase 47 - see Wrestler.hair_style): the style, a muted "Naturally Bald" tag, or an
## amber "Shaved Head" badge with how long until it starts growing back - worth knowing before booking a Hair vs. Hair match.
func _hair_row(w: Wrestler) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_label := UITheme.label("Hair", "Dim")
	name_label.custom_minimum_size.x = 76
	row.add_child(name_label)
	if w.is_naturally_bald:
		row.add_child(UITheme.badge("Naturally Bald", UITheme.TEXT_MUTED))
	elif w.hair_style == "Bald / Shaved":
		row.add_child(UITheme.badge("Shaved Head", UITheme.ORANGE))
		var days_left: int = w.shaved_until_day - GameState.get_total_days_elapsed()
		if days_left > 0:
			var regrow := UITheme.label("Regrowing in %dd" % days_left, "Small")
			regrow.add_theme_color_override("font_color", UITheme.TEXT_DIM)
			row.add_child(regrow)
	else:
		row.add_child(UITheme.label(w.hair_style))
	return row


func _position_near(near_control: Control) -> void:
	if not is_instance_valid(near_control):
		hide_card()
		return
	var anchor: Rect2 = near_control.get_global_rect()
	var viewport_size: Vector2 = get_viewport_rect().size
	var target: Vector2 = anchor.position + Vector2(anchor.size.x + 8.0, 0.0)
	if target.x + size.x > viewport_size.x:
		target.x = anchor.position.x - size.x - 8.0
	target.y = clampf(target.y, 8.0, maxf(8.0, viewport_size.y - size.y - 8.0))
	global_position = target
