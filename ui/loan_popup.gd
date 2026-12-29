extends OverlayPanel
class_name LoanPopup

## Loans and brand trades (phase 61 - see Contracts' loans and Brands.trade_workers), from the wrestler profile:
##  - open_out(w): send one of yours to a rival on loan - pick the rival and the length; the fee they pay is shown.
##  - open_in(w): borrow a rival's wrestler - pick the length; the fee you pay is shown (plus their wage per show while here).
##  - open_trade(w): swap one of yours for a wrestler on another brand.
## Each shows why it can't go ahead (the same check the logic makes) and emits `done` after it does.
##
## Usage:
##   var popup := LoanPopup.new()
##   add_child(popup)
##   popup.done.connect(_build_profile)
##   popup.open_out(w)

signal done

const WIDTH: float = 560.0

var _wrestler: Wrestler = null
var _mode: String = ""
var _rival_names: Array[String] = []
var _partners: Array[Wrestler] = []
var _choice: OptionButton = null
var _weeks: SpinBox = null
var _terms_label: Label = null
var _problem_label: Label = null
var _confirm: Button = null


func open_out(w: Wrestler) -> void:
	_wrestler = w
	_mode = "out"
	var body: VBoxContainer = _start("Loan %s to a rival" % w.wrestler_name,
		"They work the rival's shows for a few weeks and come back more popular and experienced. The rival pays a fee; their contract waits for them. Champions, wrestlers in storylines, tag teams or stables can't go.")
	body.add_child(UITheme.label("Rival promotion", "Dim"))
	_choice = OptionButton.new()
	for rival in Rivals.get_active():
		_rival_names.append(rival.rival_name)
		_choice.add_item("%s  (%s)" % [rival.rival_name, rival.tier])
	_choice.item_selected.connect(func(_i): _refresh())
	body.add_child(_choice)
	_finish(body)


func open_in(w: Wrestler) -> void:
	_wrestler = w
	_mode = "in"
	var rival: Rival = Bidding.get_employer(w)
	_start("Borrow %s" % w.wrestler_name,
		"%s lends them to you for a few weeks: you pay a fee now and their usual wage (%s) for each show they work. Then they go back." % [rival.rival_name if rival != null else "Their promotion", UITheme.money(w.salary_per_show)])
	_finish(_body_box)


func open_trade(w: Wrestler) -> void:
	_wrestler = w
	_mode = "trade"
	var body: VBoxContainer = _start("Trade %s to another brand" % w.wrestler_name,
		"%s (%s) swaps brands with someone from another brand." % [w.wrestler_name, w.brand])
	body.add_child(UITheme.label("Trade for", "Dim"))
	_choice = OptionButton.new()
	for other in GameState.roster:
		if other != w and other.brand != w.brand:
			_partners.append(other)
	_partners.sort_custom(func(a: Wrestler, b: Wrestler) -> bool: return a.popularity > b.popularity)
	for other in _partners:
		_choice.add_item("%s  (%s, %s)" % [other.wrestler_name, other.brand, GameState.get_reputation_tier(other.popularity).to_lower()])
	_choice.item_selected.connect(func(_i): _refresh())
	body.add_child(_choice)
	_finish(body)


var _body_box: VBoxContainer = null


func _start(title: String, blurb: String) -> VBoxContainer:
	_body_box = VBoxContainer.new()
	_body_box.add_theme_constant_override("separation", 10)
	_body_box.custom_minimum_size = Vector2(WIDTH, 0)
	_body_box.add_child(UITheme.label(title, "H2"))
	var note := UITheme.label(blurb, "Small")
	note.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(WIDTH, 0)
	_body_box.add_child(note)
	return _body_box


func _finish(body: VBoxContainer) -> void:
	if _mode != "trade":
		var weeks_row := HBoxContainer.new()
		weeks_row.add_theme_constant_override("separation", 12)
		weeks_row.add_child(UITheme.label("Weeks:", "Dim"))
		_weeks = SpinBox.new()
		_weeks.min_value = Contracts.LOAN_WEEKS_MIN
		_weeks.max_value = Contracts.LOAN_WEEKS_MAX
		_weeks.value = 8
		_weeks.value_changed.connect(func(_v): _refresh())
		weeks_row.add_child(_weeks)
		body.add_child(weeks_row)
	_terms_label = UITheme.label(" ", "H3")
	body.add_child(_terms_label)
	_problem_label = UITheme.label(" ", "Small")
	_problem_label.add_theme_color_override("font_color", UITheme.RED)
	_problem_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_problem_label.custom_minimum_size = Vector2(WIDTH, 0)
	body.add_child(_problem_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	actions.alignment = BoxContainer.ALIGNMENT_END
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(close)
	actions.add_child(cancel)
	_confirm = Button.new()
	_confirm.text = {"out": "Send on loan", "in": "Borrow them", "trade": "Make the trade"}[_mode]
	UITheme.make_primary(_confirm)
	_confirm.pressed.connect(_do_it)
	actions.add_child(_confirm)
	body.add_child(actions)
	_refresh()
	present(body)


## The terms and why it can't go ahead (if it can't) - the same checks the logic makes.
func _refresh() -> void:
	var problem: String = ""
	match _mode:
		"out":
			var rival_name: String = _selected_rival()
			var weeks: int = int(_weeks.value)
			_terms_label.text = "%s pays you %s" % [rival_name if rival_name != "" else "The rival", UITheme.money(Contracts.get_loan_fee(_wrestler, weeks))]
			problem = Contracts.check_can_loan_out(_wrestler, rival_name, weeks) if rival_name != "" else "There are no rival promotions."
		"in":
			var weeks: int = int(_weeks.value)
			_terms_label.text = "Loan fee: %s" % UITheme.money(Contracts.get_loan_fee(_wrestler, weeks))
			problem = Contracts.check_can_loan_in(_wrestler, weeks)
		"trade":
			var partner: Wrestler = _selected_partner()
			_terms_label.text = ("%s goes to %s, %s comes to %s" % [_wrestler.wrestler_name, partner.brand, partner.wrestler_name, _wrestler.brand]) if partner != null else " "
			problem = Brands.check_trade(_wrestler, partner) if partner != null else "Nobody on another brand to trade with."
	_problem_label.text = problem if problem != "" else " "
	_confirm.disabled = problem != ""


func _selected_rival() -> String:
	var index: int = _choice.get_selected() if _choice != null else -1
	return _rival_names[index] if index >= 0 and index < _rival_names.size() else ""


func _selected_partner() -> Wrestler:
	var index: int = _choice.get_selected() if _choice != null else -1
	return _partners[index] if index >= 0 and index < _partners.size() else null


func _do_it() -> void:
	var problem: String = ""
	match _mode:
		"out":
			problem = Contracts.loan_out(_wrestler, _selected_rival(), int(_weeks.value))
		"in":
			problem = Contracts.loan_in(_wrestler, int(_weeks.value))
		"trade":
			problem = Brands.trade_workers(_wrestler, _selected_partner())
	if problem != "":
		_problem_label.text = problem
		return
	UIManager.show_toast({"out": "%s is off on loan." , "in": "%s joins on loan.", "trade": "%s has been traded."}[_mode] % _wrestler.wrestler_name)
	UIManager.request_topbar_refresh()
	done.emit()
	close()
