extends PopupPanel
class_name ContractPopup

## Contract talks with one person: a free agent you would like to sign, a wrestler whose
## deal is running out (or who wants a raise), a candidate on the staff job market, or a
## member of staff whose contract is ending. Wrestlers are signed for YEARS, staff for
## MONTHS. You pick a wage and a length (and, for a wrestler, can add a PROMISE to bring the
## price down - but break it and they will be furious); "Make offer" asks them. They accept,
## counter-offer, or say no; after three failed offers the talks break down for a while (you are told how
## they feel about it, never for how long - see Contracts.get_negotiation_mood_text).
## A wrestler's deal can also carry the phase 53 clauses (a wage floor, a win bonus, injury protection), behind the
## "Other clauses" check box so the popup stays short until you want them; showing or hiding them re-fits the popup.
## POACHING mode approaches a rival's wrestler (see Bidding.lodge_offer): the same talks, plus a buyout to their promotion.
## The rules are in simulation/contracts.gd. Built in code like every popup.
##
## Usage:
##   var popup := ContractPopup.new()
##   add_child(popup)
##   popup.agreed.connect(_build_screen)
##   popup.open_wrestler(wrestler, true)    # true = signing a free agent, false = a new deal
##   popup.open_staff(member, true)         # true = hiring a candidate, false = renewing
##   popup.open_poach(wrestler)             # a rival's wrestler (Bidding.is_poachable)

## Emitted once terms are agreed and applied - the screen should rebuild.
signal agreed

const WIDTH: int = 640

var _wrestler: Wrestler = null
var _staff: StaffMember = null
var _is_new: bool = false            # signing / hiring, rather than renewing
var _body: VBoxContainer = null
var _salary: SpinBox = null
var _length: OptionButton = null
var _promise: OptionButton = null
var _clause: CheckBox = null          # creative control (wrestlers only)
var _type: OptionButton = null        # Written / Verbal / Exclusive (wrestlers only)
var _type_blurb: Label = null
var _cut: SpinBox = null              # merchandise cut, percent (wrestlers only)
var _cut_label: Label = null
var _poaching: bool = false           # approaching a rival's wrestler
var _clauses_toggle: CheckBox = null  # shows the three clause rows (wrestlers only)
var _clause_rows: Array[Control] = []
var _floor: SpinBox = null            # wage floor, dollars a show
var _win_bonus: SpinBox = null        # percent of the wage per win
var _injury: SpinBox = null           # percent of the wage per show missed injured
var _limited: CheckBox = null         # phase 63: limited (home-region) dates - only shown for a homebody you'd make travel
var _ask_label: Label = null
var _fee_label: Label = null
var _response: Label = null
var _offer_button: Button = null
var _counter_button: Button = null
var _rounds_label: Label = null
var _rounds: int = 0
var _counter_salary: int = 0
var _finished: bool = false          # talks are over (agreed or broken down)


func open_wrestler(w: Wrestler, is_signing: bool) -> void:
	_wrestler = w
	_is_new = is_signing
	_open()


func open_staff(member: StaffMember, is_hiring: bool) -> void:
	_staff = member
	_is_new = is_hiring
	_open()


## Approach a rival's wrestler (their deal there is nearly up, or they are unhappy - see Bidding.check_can_poach).
func open_poach(w: Wrestler) -> void:
	_wrestler = w
	_is_new = true
	_poaching = true
	_open()


func _open() -> void:
	exclusive = true
	popup_hide.connect(queue_free)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	_body.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(_body)
	_build()
	await get_tree().process_frame
	_fit_to_body()
	popup_centered(size)


func _fit_to_body() -> void:
	var fit: Vector2 = _body.get_combined_minimum_size()
	size = Vector2(fit.x + 48, fit.y + 44)


## After rows are shown or hidden: fit the popup to its content again, keeping it centred where it was.
func _refit() -> void:
	await get_tree().process_frame
	var old_height: int = size.y
	_fit_to_body()
	position.y += int((old_height - size.y) / 2.0)


func _person_name() -> String:
	return _wrestler.wrestler_name if _wrestler != null else _staff.staff_name


func _build() -> void:
	var title_format: String = "New contract for %s"
	if _poaching:
		title_format = "Approach %s"
	elif _is_new:
		title_format = "Sign %s" if _wrestler != null else "Hire %s"
	_body.add_child(UITheme.label(title_format % _person_name(), "H1"))
	_body.add_child(UITheme.label(_summary_line(), "Dim"))
	if _poaching:
		var rival: Rival = Bidding.get_employer(_wrestler)
		var buyout: int = Bidding.get_buyout_fee(_wrestler)
		var poach_label := UITheme.label("%s. %s" % [Bidding.describe_poach_window(_wrestler),
			("Signing them means paying %s a buyout of %s for the rest of their deal." % [rival.rival_name, UITheme.money(buyout)]) if rival != null and buyout > 0 else "Their deal is up, so there is no buyout."], "Small")
		poach_label.add_theme_color_override("font_color", UITheme.ORANGE)
		poach_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		poach_label.custom_minimum_size = Vector2(WIDTH - 20, 0)
		_body.add_child(poach_label)

	var feelings := HFlowContainer.new()
	feelings.add_theme_constant_override("h_separation", 10)
	var opinion: int = _wrestler.opinion_of_you if _wrestler != null else _staff.opinion_of_you
	feelings.add_child(UITheme.badge("Opinion of you: %s" % Contracts.get_opinion_word(opinion), UITheme.tier_color(clampi(int(opinion / 20.0), 0, 4))))
	var company: int = _wrestler.company_opinion if _wrestler != null else _staff.company_opinion
	feelings.add_child(UITheme.badge("Opinion of the company: %s" % Contracts.get_opinion_word(company), UITheme.tier_color(clampi(int(company / 20.0), 0, 4))))
	var morale: int = -1
	if _wrestler != null and GameState.roster.has(_wrestler):
		morale = _wrestler.morale
	elif _staff != null and Staff.get_staff().has(_staff):
		morale = _staff.morale
	if morale >= 0:
		feelings.add_child(UITheme.badge("Morale: %s" % GameState.get_reputation_tier(morale), UITheme.tier_color(GameState.get_tier_index(morale))))
	_body.add_child(feelings)

	# A rival's bid is the price to beat.
	if _wrestler != null:
		for offer in Bidding.get_offers(_wrestler):
			var bid_label := UITheme.label(Bidding.describe(offer), "Small")
			bid_label.add_theme_color_override("font_color", UITheme.ORANGE)
			bid_label.autowrap_mode = TextServer.AUTOWRAP_WORD
			bid_label.custom_minimum_size = Vector2(WIDTH - 20, 0)
			_body.add_child(bid_label)

	if not _is_new:
		_body.add_child(UITheme.kv("Current deal", _current_deal_text()))

	var refusal: String = Contracts.get_staff_refusal(_staff) if _wrestler == null else (Bidding.check_can_poach(_wrestler) if _poaching else Contracts.get_refusal(_wrestler))

	# --- The offer ---
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)

	grid.add_child(UITheme.label("Wage %s" % ("per show" if _wrestler != null else "per month"), "Dim"))
	_salary = SpinBox.new()
	_salary.min_value = 50
	_salary.max_value = 250000
	_salary.step = 10 if _wrestler != null else 50
	_salary.prefix = "$"
	_salary.custom_minimum_size = Vector2(220, 0)
	grid.add_child(_salary)

	grid.add_child(UITheme.label("Length", "Dim"))
	_length = OptionButton.new()
	if _wrestler != null:
		for years in range(Contracts.MIN_YEARS, Contracts.MAX_YEARS + 1):
			_length.add_item(UITheme.plural(years, "year"), years)
		_length.select(1)
	else:
		for months in Contracts.STAFF_MONTH_OPTIONS:
			_length.add_item(UITheme.plural(months, "month"), months)
		_length.select(Contracts.STAFF_MONTH_OPTIONS.find(12))
	grid.add_child(_length)

	if _wrestler != null:
		grid.add_child(UITheme.label("Contract type", "Dim"))
		_type = OptionButton.new()
		for i in range(Contracts.CONTRACT_TYPES.size()):
			_type.add_item(Contracts.CONTRACT_TYPES[i], i)
		_type.select(Contracts.CONTRACT_TYPES.find(_wrestler.contract_type) if not _is_new and Contracts.CONTRACT_TYPES.has(_wrestler.contract_type) else 0)
		grid.add_child(_type)
		grid.add_child(UITheme.label("Merch cut", "Dim"))
		var cut_row := HBoxContainer.new()
		cut_row.add_theme_constant_override("separation", 12)
		_cut = SpinBox.new()
		_cut.min_value = 0
		_cut.max_value = Contracts.MERCH_CUT_MAX
		_cut.step = 1
		_cut.suffix = "%"
		_cut.value = 0 if _is_new else _wrestler.merch_cut
		_cut.tooltip_text = "A share of the merchandise sold at the shows they work. Big sellers value it: it lowers the wage they ask and cheers them up, but it comes out of your merchandise income."
		cut_row.add_child(_cut)
		_cut_label = UITheme.label("", "Small")
		_cut_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cut_row.add_child(_cut_label)
		grid.add_child(cut_row)
		grid.add_child(UITheme.label("Promise", "Dim"))
		_promise = OptionButton.new()
		_promise.add_item("No promise", 0)
		var kinds: Array[String] = Promises.get_offerable_kinds()
		for i in range(kinds.size()):
			var discount: int = int(round(float(Contracts.PROMISE_DISCOUNT[kinds[i]]) * 100.0))
			_promise.add_item("%s (about %d%% cheaper)" % [Promises.KINDS[kinds[i]]["label"], discount], i + 1)
		grid.add_child(_promise)
		grid.add_child(UITheme.label("Creative control", "Dim"))
		_clause = CheckBox.new()
		_clause.text = "A say in booking - they can refuse to lose (about %d%% cheaper)" % int(round(Resistance.CLAUSE_DISCOUNT * 100.0))
		_clause.tooltip_text = "With this clause they will object whenever they are booked to do the job or lose a title, and overriding them is a breach of contract. It ends with the contract."
		_clause.button_pressed = _wrestler.creative_control and not _is_new
		grid.add_child(_clause)
		# Phase 63: a homebody asked to tour wants a travel premium - or a deal limited to shows in their home region.
		if Contracts.get_travel_premium(_wrestler) > 0.0 or (_wrestler.limited_dates and not _is_new):
			grid.add_child(UITheme.label("Travel", "Dim"))
			_limited = CheckBox.new()
			_limited.text = "Limited dates - home region (%s) shows only" % Contracts.get_home_region(_wrestler)
			_limited.tooltip_text = "They dislike travel and want about %d%% more to go on the road. With limited dates they drop that premium, but they can't be booked on your shows in other regions." % int(round(Contracts.get_travel_premium(_wrestler) * 100.0))
			_limited.button_pressed = _wrestler.limited_dates and not _is_new
			grid.add_child(_limited)
		_build_clause_rows(grid)
	_body.add_child(grid)

	if _wrestler != null:
		_type_blurb = UITheme.label("", "Small")
		_type_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
		_type_blurb.custom_minimum_size = Vector2(WIDTH - 20, 40)
		_body.add_child(_type_blurb)
	_ask_label = UITheme.label("", "Small")
	_ask_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_ask_label.custom_minimum_size = Vector2(WIDTH - 20, 40)
	_body.add_child(_ask_label)
	_fee_label = UITheme.label("", "Small")
	_body.add_child(_fee_label)
	if _wrestler != null:
		var warning := UITheme.label("A promise is written on their profile with a deadline. Keep it and they are delighted; break it and their morale and opinion of you collapse.", "Small")
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD
		warning.custom_minimum_size = Vector2(WIDTH - 20, 0)
		_body.add_child(warning)

	_response = UITheme.label("", "")
	_response.autowrap_mode = TextServer.AUTOWRAP_WORD
	_response.custom_minimum_size = Vector2(WIDTH - 20, 74)
	_body.add_child(_response)
	_rounds_label = UITheme.label("", "Small")
	_body.add_child(_rounds_label)

	_offer_button = Button.new()
	_offer_button.text = "Make offer"
	UITheme.make_primary(_offer_button)
	_offer_button.pressed.connect(_on_offer)
	_body.add_child(_offer_button)
	_counter_button = Button.new()
	_counter_button.text = "Accept their counter-offer"
	_counter_button.disabled = true
	_counter_button.pressed.connect(_on_accept_counter)
	_body.add_child(_counter_button)
	var walk := Button.new()
	walk.text = "Walk away"
	walk.pressed.connect(hide)
	_body.add_child(walk)

	if _clause != null:
		_clause.toggled.connect(func(_p): _refresh_labels())
	if _limited != null:
		_limited.toggled.connect(func(_p): _on_length_changed())
	_salary.value_changed.connect(func(_v): _refresh_labels())
	_length.item_selected.connect(func(_i): _on_length_changed())
	if _promise != null:
		_promise.item_selected.connect(func(_i): _refresh_labels())
	if _type != null:
		_type.item_selected.connect(func(_i): _on_length_changed())
		_cut.value_changed.connect(func(_v): _refresh_labels())
	if _clauses_toggle != null:
		_clauses_toggle.toggled.connect(_on_clauses_toggled)
		for spin in [_floor, _win_bonus, _injury]:
			spin.value_changed.connect(func(_v): _refresh_labels())
	_on_length_changed()
	_update_rounds()

	if refusal != "":
		_response.text = refusal
		_response.add_theme_color_override("font_color", UITheme.ORANGE)
		_offer_button.disabled = true
		_finished = true


## The "Other clauses" check box and, under it, the wage floor, win bonus and injury protection rows (hidden until it is ticked; a
## renewal of a deal that already has clauses starts with them showing, at their current values).
func _build_clause_rows(grid: GridContainer) -> void:
	var current: Dictionary = {} if _is_new else Contracts.get_clauses(_wrestler)
	grid.add_child(UITheme.label("Other clauses", "Dim"))
	_clauses_toggle = CheckBox.new()
	_clauses_toggle.text = "Wage floor, win bonus, injury protection"
	_clauses_toggle.tooltip_text = "Extras that bring their price down but cost you money later. They are paid every Monday for the week's shows, and end with the contract."
	_clauses_toggle.button_pressed = not current.is_empty()
	grid.add_child(_clauses_toggle)

	_floor = _clause_spin("$", "", 10, 0, int(current.get("wage_floor", 0)),
		"Guaranteed pay for every show of yours they could have worked but weren't booked on. At most half the wage. The lower down the card, the more they value it.")
	_add_clause_row(grid, "Wage floor", _floor, "a show they aren't booked on")
	_win_bonus = _clause_spin("", "%", Contracts.WIN_BONUS_STEP, Contracts.WIN_BONUS_MAX, int(current.get("win_bonus", 0)),
		"A share of the wage on top for every win, traded for a lower base fee. They judge it by how often they win - and you decide who wins.")
	_add_clause_row(grid, "Win bonus", _win_bonus, "of the wage on every win")
	_injury = _clause_spin("", "%", Contracts.INJURY_PROTECTION_STEP, Contracts.INJURY_PROTECTION_MAX, int(current.get("injury_protection", 0)),
		"A share of the wage for every show missed injured (instead of the wage floor, if it is more). Veterans and the injury-prone value it most, and it cheers them up.")
	_add_clause_row(grid, "Injury protection", _injury, "of the wage per show missed injured")
	for row in _clause_rows:
		row.visible = _clauses_toggle.button_pressed


func _clause_spin(prefix: String, suffix: String, step: int, max_value: int, value: int, tooltip: String) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = 0
	spin.max_value = maxi(max_value, value)
	spin.step = step
	spin.prefix = prefix
	spin.suffix = suffix
	spin.value = value
	spin.tooltip_text = tooltip
	return spin


func _add_clause_row(grid: GridContainer, title: String, spin: SpinBox, hint: String) -> void:
	var title_label := UITheme.label(title, "Dim")
	grid.add_child(title_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(spin)
	var hint_label := UITheme.label(hint, "Small")
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(hint_label)
	grid.add_child(row)
	_clause_rows.append(title_label)
	_clause_rows.append(row)


func _on_clauses_toggled(on: bool) -> void:
	for row in _clause_rows:
		row.visible = on
	_refresh_labels()
	_refit()


func _summary_line() -> String:
	if _wrestler != null:
		var w: Wrestler = _wrestler
		var ability: float = w.get_overall_rating() if GameState.roster.has(w) else float(FreeAgency.estimate_ability(w))
		return "%s  -  age %d  -  %s  -  %s" % [w.disposition, w.age, MatchEngine.format_star_rating(ability / 20.0, false), GameState.get_reputation_tier(w.popularity) + " popularity"]
	return "%s  -  age %d  -  %s  -  %s" % [_staff.role, _staff.age, MatchEngine.format_star_rating(_staff.ability / 20.0, false), _staff.personality]


func _current_deal_text() -> String:
	if _wrestler != null:
		var clauses: String = Contracts.describe_clauses(Contracts.get_clauses(_wrestler))
		return "%s a show, %s left%s" % [UITheme.money(_wrestler.salary_per_show), Contracts.describe_weeks(_wrestler.contract_weeks_remaining), ("; " + clauses) if clauses != "" else ""]
	return "%s a month, %s left" % [UITheme.money(_staff.salary_per_month), UITheme.plural(_staff.contract_months_remaining, "month")]


func _selected_length() -> int:
	return _length.get_selected_id()


func _selected_promise() -> String:
	if _promise == null or _promise.get_selected_id() == 0:
		return ""
	return Promises.get_offerable_kinds()[_promise.get_selected_id() - 1]


func _wants_clause() -> bool:
	return _clause != null and _clause.button_pressed


func _wants_limited() -> bool:
	return _limited != null and _limited.button_pressed


func _selected_type() -> String:
	return Contracts.CONTRACT_TYPES[_type.get_selected_id()] if _type != null else "Written"


func _selected_cut() -> int:
	return int(_cut.value) if _cut != null else 0


## The wage floor, win bonus and injury protection on offer (all 0 while "Other clauses" is unticked).
func _selected_clauses() -> Dictionary:
	if _clauses_toggle == null or not _clauses_toggle.button_pressed:
		return {"wage_floor": 0, "win_bonus": 0, "injury_protection": 0}
	return {"wage_floor": int(_floor.value), "win_bonus": int(_win_bonus.value), "injury_protection": int(_injury.value)}


## What is on the table besides the wage (see Contracts.evaluate_terms).
func _terms(wage: int) -> Dictionary:
	var terms: Dictionary = {"salary": wage, "years": _selected_length(), "promise": _selected_promise(), "clause": _wants_clause(), "type": _selected_type(), "merch_cut": _selected_cut(), "limited_dates": _wants_limited()}
	terms.merge(_selected_clauses())
	return terms


## Their opening ask, before anything you give them (a promise, creative control, a merch cut) takes it down.
func _ask() -> int:
	if _wrestler != null:
		return Contracts.get_ask(_wrestler, _selected_length(), _selected_type(), _wants_limited())
	return Contracts.get_staff_ask(_staff, _selected_length())


## The length or the contract type changed: their opening ask changes too, so put the wage field on it.
func _on_length_changed() -> void:
	_salary.value = _ask()
	_refresh_labels()


func _refresh_labels() -> void:
	var discount: float = float(Contracts.PROMISE_DISCOUNT.get(_selected_promise(), 0.0))
	var ask: int = _ask()
	var cut: int = _selected_cut()
	var wage: int = int(_salary.value)
	# A wage floor is at most half the wage on offer.
	if _floor != null:
		_floor.max_value = floorf(wage * Contracts.WAGE_FLOOR_MAX_FRACTION / 10.0) * 10.0
	var clauses: String = Contracts.describe_clauses(_selected_clauses())
	_ask_label.text = "They open by asking %s %s for this length." % [UITheme.money(ask), "a show" if _wrestler != null else "a month"]
	if _wrestler != null and (discount > 0.0 or _wants_clause() or cut > 0 or clauses != ""):
		var prices: Dictionary = Contracts.get_terms_prices(_wrestler, _terms(wage))
		var given: Array[String] = []
		if discount > 0.0:
			given.append("the promise")
		if _wants_clause():
			given.append("creative control")
		if cut > 0:
			given.append("the merch cut")
		if clauses != "":
			given.append("the %s" % clauses)
		_ask_label.text += " With %s, they would settle for about %s." % [" and ".join(given), UITheme.money(int(prices["floor"]))]
	if _type_blurb != null:
		_type_blurb.text = String(Contracts.get_type_info(_selected_type())["blurb"])
		_cut_label.text = "about %s a show they work" % UITheme.money(Contracts.estimate_merch_payout(_wrestler, cut)) if cut > 0 else "no cut"
	if _poaching:
		var signing: int = FreeAgency.get_signing_fee(_wrestler, wage)
		var buyout: int = Bidding.get_buyout_fee(_wrestler)
		_fee_label.text = "Signing fee: %s, plus a buyout of %s (you have %s)." % [UITheme.money(signing), UITheme.money(buyout), UITheme.money(GameState.finances.balance)]
	elif _is_new:
		var fee: int = FreeAgency.get_signing_fee(_wrestler, wage) if _wrestler != null else wage
		_fee_label.text = "Signing fee: %s (you have %s)." % [UITheme.money(fee), UITheme.money(GameState.finances.balance)]
	elif _wrestler != null:
		_fee_label.text = "There is no signing fee for a new deal."
	else:
		_fee_label.text = "There is no signing fee for a renewal."


func _on_offer() -> void:
	_try_offer(int(_salary.value))


func _on_accept_counter() -> void:
	_salary.value = _counter_salary
	_try_offer(_counter_salary)


func _try_offer(wage: int) -> void:
	if _finished:
		return
	var years: int = _selected_length()
	var result: Dictionary
	if _poaching:
		# Lodging the offer signs them on the spot if they accept (see Bidding.lodge_offer).
		result = Bidding.lodge_offer(_wrestler, _terms(wage))
	elif _wrestler != null:
		result = Contracts.evaluate_terms(_wrestler, _terms(wage))
	else:
		result = Contracts.evaluate_staff(_staff, wage, years)
	_response.text = String(result["message"])
	match result["result"]:
		"accept":
			_apply(wage, years, String(result.get("error", "")))
		"counter":
			_counter_salary = int(result["counter"])
			_counter_button.disabled = false
			_counter_button.text = "Accept their counter-offer (%s)" % UITheme.money(_counter_salary)
			_response.add_theme_color_override("font_color", UITheme.YELLOW)
			_failed_round(wage, int(result["floor"]))
		"reject":
			_counter_button.disabled = true
			_response.add_theme_color_override("font_color", UITheme.ORANGE)
			_failed_round(wage, int(result["floor"]))
		_:
			_response.add_theme_color_override("font_color", UITheme.ORANGE)
			_finish_talks()


## An offer of `wage` was turned down; `floor_value` is the least they would have taken (how close you came decides how long they sulk).
func _failed_round(wage: int, floor_value: int) -> void:
	_rounds += 1
	_update_rounds()
	if _rounds >= Contracts.MAX_ROUNDS:
		var person: Object = _wrestler if _wrestler != null else _staff
		Contracts.break_down_talks(person, wage, floor_value)
		_response.text += "\nThat's the third offer: %s has had enough and the talks have broken down. %s" % [_person_name(), Contracts.get_negotiation_mood_text(person)]
		_response.add_theme_color_override("font_color", UITheme.RED)
		_finish_talks()


func _update_rounds() -> void:
	_rounds_label.text = "Offers made: %d of %d" % [_rounds, Contracts.MAX_ROUNDS]


func _finish_talks() -> void:
	_finished = true
	_offer_button.disabled = true
	_counter_button.disabled = true


## They said yes: sign, renew or hire. A poached wrestler is already signed by Bidding.lodge_offer - `poach_error` is what went wrong, if anything.
func _apply(wage: int, years: int, poach_error: String = "") -> void:
	var error: String = ""
	if _poaching:
		error = poach_error
	elif _wrestler != null:
		if _is_new:
			error = FreeAgency.sign(_wrestler, wage, years, _selected_promise(), _wants_clause(), _selected_type(), _selected_cut())
			if error == "":
				Contracts.set_clauses(_wrestler, _selected_clauses())
		else:
			Contracts.renew_wrestler(_wrestler, wage, years, _selected_promise(), _wants_clause(), _selected_type(), _selected_cut(), _selected_clauses())
	else:
		if _is_new:
			error = Staff.hire(_staff, wage, years)
		else:
			Staff.renew(_staff, wage, years)
	if error != "":
		_response.text = error
		_response.add_theme_color_override("font_color", UITheme.RED)
		return
	if _wrestler != null:
		_wrestler.limited_dates = _wants_limited()
	_finished = true
	UIManager.show_toast("%s agreed to the contract" % _person_name())
	agreed.emit()
	hide()
