extends OverlayPanel
class_name TvNegotiationPopup

## (Phase 78: the first field names the new weekly show - checked by Finances.check_show_name, signed as sign_tv_deal's custom_name.)
## (Phase 76) Negotiating a TV deal, instead of taking an offer as it stands: the rights fee per episode, the length of the deal, the
## production standard you promise the network and the time slot you want. Each change updates the network's fair fee for those terms and
## the chance it agrees to your asking fee (Finances.get_fair_fee / get_tv_terms_chance); Make Offer puts them to it
## (Finances.negotiate_tv_deal) - it agrees and the deal is signed, counters at its fair fee (the form takes the counter), or walks away after
## Finances.NEGOTIATION_ROUNDS answers. Built in code like every popup.
##
## Usage:
##   var popup := TvNegotiationPopup.new()
##   add_child(popup)
##   popup.signed.connect(_on_tv_signed)
##   popup.open(offer)          # an offer from Finances.generate_tv_offers()

## (Phase 90) The form also asks for the show's LENGTH (the lengths a network gives a promotion your size - Finances.get_tv_length_options -
## the fee re-rated for it). open_renegotiation(deal) reuses the form for a SIGNED deal (the Series tab's settings): the night, slot, length
## and fee, put to the network with Finances.renegotiate_tv_deal - its current terms first, the months left unchanged.
##
## Emitted when the network agrees and the deal is signed.
signal signed(deal_terms: Dictionary)
## (Phase 90) Emitted when the network agrees to renegotiated terms (they are already applied).
signal renegotiated(deal_terms: Dictionary)

const WIDTH: float = 720.0

var _offer: Dictionary = {}
var _slot: OptionButton = null
var _months: OptionButton = null
var _production: SpinBox = null
var _fee: SpinBox = null
var _fair_label: Label = null
var _chance_label: Label = null
var _answer_label: Label = null
var _offer_button: Button = null
var _name_edit: LineEdit = null
var _length: OptionButton = null        # (phase 90) the show's length
var _lengths: Array[int] = []           # the minutes behind each _length item (0 = a pre-phase-90 deal's usual range)
var _night: OptionButton = null         # (phase 90, renegotiation only) the night it airs
var _renegotiating: bool = false        # the form is for a signed deal (open_renegotiation)


func open(offer: Dictionary) -> void:
	_offer = offer
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(WIDTH, 0)
	root.add_theme_constant_override("separation", 12)
	root.add_child(UITheme.label("Negotiate with %s" % offer["network"], "H1"))
	var intro := UITheme.label("%s, every %s. Their opening terms: %s an episode, %s, %s, production standard %d. Ask for more and they may say no; after %d answers they walk away." % [
		offer["show_name"], GameState.WEEKDAY_NAMES[int(offer["weekday"])], UITheme.money(int(offer["fee_per_episode"])), UITheme.plural(int(offer["months_remaining"]), "month"),
		Finances.get_slot(offer), Production.get_required(offer), Finances.NEGOTIATION_ROUNDS], "Dim")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	intro.custom_minimum_size = Vector2(WIDTH - 20, 0)
	root.add_child(intro)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 10)
	root.add_child(grid)

	# (Phase 78) Name the new weekly show: its series and every episode carry it (Finances.sign_tv_deal's custom_name).
	grid.add_child(UITheme.label("Show name", "H3"))
	_name_edit = LineEdit.new()
	_name_edit.text = String(offer["show_name"])
	_name_edit.max_length = Finances.SHOW_NAME_MAX
	_name_edit.placeholder_text = "Name your weekly show"
	_name_edit.text_changed.connect(_on_terms_changed.unbind(1))
	grid.add_child(_name_edit)

	grid.add_child(UITheme.label("Time slot", "H3"))
	_slot = OptionButton.new()
	for slot_name in Finances.SLOT_NAMES:
		_slot.add_item(slot_name)
	_slot.select(Finances.SLOT_NAMES.find(Finances.get_slot(offer)))
	_slot.item_selected.connect(_on_terms_changed.unbind(1))
	grid.add_child(_slot)

	grid.add_child(UITheme.label("Show length", "H3"))
	grid.add_child(_make_length_dropdown(Finances.get_deal_runtime(offer)))

	grid.add_child(UITheme.label("Deal length", "H3"))
	_months = OptionButton.new()
	for months in Finances.TERM_OPTIONS:
		_months.add_item(UITheme.plural(months, "month"))
	_months.select(maxi(Finances.TERM_OPTIONS.find(int(offer["months_remaining"])), 0))
	_months.item_selected.connect(_on_terms_changed.unbind(1))
	grid.add_child(_months)

	grid.add_child(UITheme.label("Production standard", "H3"))
	_production = SpinBox.new()
	_production.min_value = maxi(Production.get_required(offer) - Finances.PRODUCTION_RANGE, 0)
	_production.max_value = mini(Production.get_required(offer) + Finances.PRODUCTION_RANGE, Production.MAX_SCORE)
	_production.value = Production.get_required(offer)
	_production.tooltip_text = "Promise the network better production and it pays more per episode - but it docks the fee whenever the show falls short (you are at %d)." % Production.get_score()
	_production.value_changed.connect(_on_terms_changed.unbind(1))
	grid.add_child(_production)

	grid.add_child(UITheme.label("Asking fee per episode", "H3"))
	_fee = SpinBox.new()
	_fee.min_value = 0
	_fee.max_value = int(offer["fee_per_episode"]) * 4
	_fee.step = maxf(round(int(offer["fee_per_episode"]) / 200.0), 1.0)
	_fee.value = int(offer["fee_per_episode"])
	_fee.prefix = "$"
	_fee.value_changed.connect(_on_terms_changed.unbind(1))
	grid.add_child(_fee)

	_fair_label = UITheme.label("", "Small")
	root.add_child(_fair_label)
	_chance_label = UITheme.label("", "H3")
	root.add_child(_chance_label)
	_answer_label = UITheme.label("", "")
	_answer_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_answer_label.custom_minimum_size = Vector2(WIDTH - 20, 0)
	root.add_child(_answer_label)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	var fair_button := Button.new()
	fair_button.text = "Ask Their Fair Fee"
	fair_button.pressed.connect(func(): _fee.value = Finances.get_fair_fee(_offer, _terms()))
	buttons.add_child(fair_button)
	_offer_button = Button.new()
	_offer_button.text = "Make Offer"
	UITheme.make_primary(_offer_button)
	_offer_button.pressed.connect(_make_offer)
	buttons.add_child(_offer_button)
	var walk := Button.new()
	walk.text = "Walk Away"
	walk.pressed.connect(close)
	buttons.add_child(walk)
	root.add_child(buttons)
	_on_terms_changed()
	present(root)


## (Phase 90) The Show length drop-down: the lengths the network gives a promotion your size, plus `current` if it isn't one of them (a
## pre-phase-90 deal's 0 reads "Usual (as now)").
func _make_length_dropdown(current: int) -> OptionButton:
	_length = OptionButton.new()
	_lengths = Finances.get_tv_length_options()
	if not _lengths.has(current):
		_lengths.push_front(current)
	for minutes in _lengths:
		_length.add_item("Usual (as now)" if minutes == 0 else "%d minutes" % minutes)
	_length.select(maxi(_lengths.find(current), 0))
	_length.tooltip_text = "How long every episode runs. A longer show earns more per episode (though not in proportion) - and needs a bigger card to fill it every week."
	_length.item_selected.connect(_on_terms_changed.unbind(1))
	return _length


## (Phase 90) The form for a signed deal: its night, slot, length and fee, starting from its current terms.
func open_renegotiation(deal: Dictionary) -> void:
	_offer = deal
	_renegotiating = true
	var current: Dictionary = Finances.get_deal_terms(deal)
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(WIDTH, 0)
	root.add_theme_constant_override("separation", 12)
	root.add_child(UITheme.label("Renegotiate with %s" % deal["network"], "H1"))
	var intro := UITheme.label("%s: %ss, %s, %s, %s an episode, %s left. Change the night, the slot, the length or the fee and put it to %s - ask for more than it thinks fair and it may say no; after %d answers, or once it agrees, it won't talk again for %s. Moving the night costs a little of its confidence." % [
		deal["show_name"], GameState.WEEKDAY_NAMES[int(current["weekday"])], current["slot"], "the usual length" if int(current["runtime"]) == 0 else "%d minutes" % int(current["runtime"]),
		UITheme.money(int(current["fee"])), UITheme.plural(int(deal["months_remaining"]), "month"), deal["network"], Finances.NEGOTIATION_ROUNDS,
		UITheme.plural(Finances.RENEGOTIATE_COOLDOWN_DAYS, "day")], "Dim")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	intro.custom_minimum_size = Vector2(WIDTH - 20, 0)
	root.add_child(intro)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 10)
	root.add_child(grid)
	grid.add_child(UITheme.label("Night", "H3"))
	_night = OptionButton.new()
	for day_name in GameState.WEEKDAY_NAMES:
		_night.add_item(day_name)
	_night.select(int(current["weekday"]))
	_night.item_selected.connect(_on_terms_changed.unbind(1))
	grid.add_child(_night)
	grid.add_child(UITheme.label("Time slot", "H3"))
	_slot = OptionButton.new()
	for slot_name in Finances.SLOT_NAMES:
		_slot.add_item(slot_name)
	_slot.select(Finances.SLOT_NAMES.find(String(current["slot"])))
	_slot.item_selected.connect(_on_terms_changed.unbind(1))
	grid.add_child(_slot)
	grid.add_child(UITheme.label("Show length", "H3"))
	grid.add_child(_make_length_dropdown(int(current["runtime"])))
	grid.add_child(UITheme.label("Asking fee per episode", "H3"))
	_fee = SpinBox.new()
	_fee.min_value = 0
	_fee.max_value = maxi(int(current["fee"]), 1) * 5
	_fee.step = maxf(round(int(current["fee"]) / 200.0), 1.0)
	_fee.value = int(current["fee"])
	_fee.prefix = "$"
	_fee.value_changed.connect(_on_terms_changed.unbind(1))
	grid.add_child(_fee)

	_fair_label = UITheme.label("", "Small")
	_fair_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_fair_label.custom_minimum_size = Vector2(WIDTH - 20, 0)
	root.add_child(_fair_label)
	_chance_label = UITheme.label("", "H3")
	_chance_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_chance_label.custom_minimum_size = Vector2(WIDTH - 20, 0)
	root.add_child(_chance_label)
	_answer_label = UITheme.label("", "")
	_answer_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_answer_label.custom_minimum_size = Vector2(WIDTH - 20, 0)
	root.add_child(_answer_label)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	var fair_button := Button.new()
	fair_button.text = "Ask Their Fair Fee"
	fair_button.pressed.connect(func(): _fee.value = Finances.get_renegotiation_fair_fee(_offer, _terms()))
	buttons.add_child(fair_button)
	_offer_button = Button.new()
	_offer_button.text = "Make Offer"
	UITheme.make_primary(_offer_button)
	_offer_button.pressed.connect(_make_offer)
	buttons.add_child(_offer_button)
	var leave := Button.new()
	leave.text = "Leave It"
	leave.pressed.connect(close)
	buttons.add_child(leave)
	root.add_child(buttons)
	_on_terms_changed()
	present(root)


## The terms on the form: {"slot", "months", "production", "fee", "runtime", "name"} - or, renegotiating, {"weekday", "slot", "runtime", "fee"}.
func _terms() -> Dictionary:
	var runtime: int = _lengths[maxi(_length.selected, 0)] if _length != null and not _lengths.is_empty() else Finances.get_deal_runtime(_offer)
	if _renegotiating:
		return {"weekday": maxi(_night.selected, 0), "slot": Finances.SLOT_NAMES[maxi(_slot.selected, 0)], "runtime": runtime, "fee": int(_fee.value)}
	return {
		"slot": Finances.SLOT_NAMES[maxi(_slot.selected, 0)],
		"months": Finances.TERM_OPTIONS[maxi(_months.selected, 0)],
		"production": int(_production.value),
		"fee": int(_fee.value),
		"name": _name_edit.text.strip_edges(),
		"runtime": runtime,
	}


func _on_terms_changed() -> void:
	var terms: Dictionary = _terms()
	if _renegotiating:
		_on_renegotiation_changed(terms)
		return
	var problem: String = Finances.check_tv_terms(_offer, terms)
	if problem == "":
		problem = Finances.check_show_name(String(terms["name"]))
	_fair_label.text = "%s  -  their fair fee for these terms: %s an episode. %s" % [terms["slot"], UITheme.money(Finances.get_fair_fee(_offer, terms)), Finances.TV_SLOTS[terms["slot"]]["blurb"]]
	if problem != "":
		_chance_label.text = problem
		_chance_label.add_theme_color_override("font_color", UITheme.RED)
		_offer_button.disabled = true
		return
	var chance: float = Finances.get_tv_terms_chance(_offer, terms)
	_chance_label.text = "Chance they agree: %d%%" % int(round(chance * 100.0))
	_chance_label.add_theme_color_override("font_color", UITheme.GREEN if chance >= 0.75 else (UITheme.YELLOW if chance >= 0.4 else UITheme.RED))
	_offer_button.disabled = int(_offer.get("rounds", 0)) >= Finances.NEGOTIATION_ROUNDS


## (Phase 90) The renegotiation form's fair fee, chance and any reason it can't be put to the network.
func _on_renegotiation_changed(terms: Dictionary) -> void:
	var slot: String = String(terms["slot"])
	_fair_label.text = "%s  -  their fair fee for these terms: %s an episode. %s" % [slot, UITheme.money(Finances.get_renegotiation_fair_fee(_offer, terms)), Finances.TV_SLOTS[slot]["blurb"]]
	var problem: String = Finances.check_renegotiation(_offer, terms)
	if problem != "":
		_chance_label.text = problem
		_chance_label.add_theme_color_override("font_color", UITheme.RED)
		_offer_button.disabled = true
		return
	var chance: float = Finances.get_renegotiation_chance(_offer, terms)
	_chance_label.text = "Chance they agree: %d%%" % int(round(chance * 100.0))
	_chance_label.add_theme_color_override("font_color", UITheme.GREEN if chance >= 0.75 else (UITheme.YELLOW if chance >= 0.4 else UITheme.RED))
	_offer_button.disabled = false


func _make_offer() -> void:
	if _renegotiating:
		_make_renegotiation_offer()
		return
	var answer: Dictionary = Finances.negotiate_tv_deal(_offer, _terms())
	_answer_label.text = String(answer["text"])
	match String(answer["result"]):
		"accepted":
			_answer_label.add_theme_color_override("font_color", UITheme.GREEN)
			signed.emit(answer["terms"])
			UIManager.show_toast("Signed with %s" % _offer["network"])
			close()
		"countered":
			_answer_label.add_theme_color_override("font_color", UITheme.YELLOW)
			_fee.value = int(answer["terms"]["fee"])
		_:
			_answer_label.add_theme_color_override("font_color", UITheme.RED)
			_offer_button.disabled = true
	_on_terms_changed()


func _make_renegotiation_offer() -> void:
	var answer: Dictionary = Finances.renegotiate_tv_deal(_offer, _terms())
	_answer_label.text = String(answer["text"])
	match String(answer["result"]):
		"accepted":
			renegotiated.emit(answer["terms"])
			UIManager.show_toast("%s agreed the new terms" % _offer["network"])
			close()
			return
		"countered":
			_answer_label.add_theme_color_override("font_color", UITheme.YELLOW)
			_fee.value = int(answer["terms"]["fee"])
		_:
			_answer_label.add_theme_color_override("font_color", UITheme.RED)
	_on_terms_changed()
