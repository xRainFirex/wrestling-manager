extends Control

## Attach to ComingSoonScreen root. A simple placeholder shown for any
## sidebar section that doesn't have a real screen built yet.

@onready var section_label: Label = $CenterContainer/Card/SectionLabel
@onready var accent_bar: ColorRect = $CenterContainer/Card/AccentBar
@onready var sub_label: Label = $CenterContainer/Card/SubLabel


func _ready() -> void:
	section_label.theme_type_variation = "Display"
	accent_bar.color = UITheme.GOLD
	sub_label.theme_type_variation = "H3"
	sub_label.text = "COMING SOON"
	sub_label.add_theme_color_override("font_color", UITheme.TEXT_MUTED)


## (Phase 66) The section's name is also the top bar's heading, so the placeholder card is the page's only content, not a title banner.
func set_section_name(section: String) -> void:
	section_label.text = section
	UIManager.set_context(section, "Coming soon", section)
