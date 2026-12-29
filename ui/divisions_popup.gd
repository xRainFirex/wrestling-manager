extends PopupPanel
class_name DivisionsPopup

## The men's and women's divisions at a glance (see simulation/divisions.gd), and the one decision that belongs to you: whether men and women may work matches
## against each other in your promotion (Never / Rarely / Freely). Built in code like every popup.
##
## Usage:
##   var popup := DivisionsPopup.new()
##   add_child(popup)
##   popup.open()

const WIDTH: int = 500

var _policy_dropdown: OptionButton = null
var _blurb_label: Label = null


func open() -> void:
	exclusive = true
	popup_hide.connect(queue_free)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(body)

	body.add_child(UITheme.label("Divisions", "H2"))
	body.add_child(UITheme.caption("Your roster"))
	var men: Array[Wrestler] = Divisions.get_men()
	var women: Array[Wrestler] = Divisions.get_women()
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 40)
	tiles.add_child(UITheme.stat_tile("Men", "%d" % men.size(), UITheme.BLUE))
	tiles.add_child(UITheme.stat_tile("Women", "%d" % women.size(), UITheme.PINK))
	tiles.add_child(UITheme.stat_tile("Men's popularity", "%d" % Divisions.get_average_popularity(men), UITheme.TEXT))
	tiles.add_child(UITheme.stat_tile("Women's popularity", "%d" % Divisions.get_average_popularity(women), UITheme.TEXT))
	body.add_child(tiles)

	body.add_child(UITheme.caption("Titles"))
	for division in Divisions.DIVISIONS:
		var titles: Array[Title] = Divisions.get_titles(division)
		var names: Array[String] = []
		for title in titles:
			names.append(title.title_name)
		body.add_child(UITheme.kv("%s division" % division, ", ".join(names) if not names.is_empty() else "No titles"))

	body.add_child(UITheme.caption("Men against women"))
	_policy_dropdown = OptionButton.new()
	for policy in Divisions.POLICIES:
		_policy_dropdown.add_item(policy)
	_policy_dropdown.select(Divisions.POLICIES.find(Divisions.get_policy()))
	_policy_dropdown.item_selected.connect(_on_policy_chosen)
	body.add_child(_policy_dropdown)
	_blurb_label = UITheme.label("", "Small")
	_blurb_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_blurb_label.custom_minimum_size = Vector2(WIDTH - 20, 0)
	body.add_child(_blurb_label)
	var usual: String = Divisions.get_default_policy(GameState.promotion.tier)
	var usual_label := UITheme.label("A %s promotion usually books it %s." % [GameState.promotion.tier.to_lower(), usual.to_lower()], "Dim")
	usual_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	usual_label.custom_minimum_size = Vector2(WIDTH - 20, 0)
	body.add_child(usual_label)
	_refresh()

	var done := Button.new()
	done.text = "Done"
	UITheme.make_primary(done)
	done.pressed.connect(hide)
	body.add_child(done)

	await get_tree().process_frame
	var fit: Vector2 = body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)
	popup_centered(size)


func _on_policy_chosen(index: int) -> void:
	Divisions.set_policy(Divisions.POLICIES[index])
	_refresh()


func _refresh() -> void:
	_blurb_label.text = String(Divisions.POLICY_BLURBS[Divisions.get_policy()])
