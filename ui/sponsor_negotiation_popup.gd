extends OverlayPanel
class_name SponsorNegotiationPopup

## (Phase 87) Negotiating a sponsorship instead of taking an offer as it stands, like TvNegotiationPopup: the monthly fee, the length of
## the deal (3 to 24 months), a clean content clause (the sponsor pays more, but fines you for Bra & Panties and hardcore matches) and an
## activation (the sponsor names your Main Event or PPV shows: a signing bonus now and a fee for every one). Each change updates the
## sponsor's fair fee and the chance it agrees (Finances.get_sponsor_fair_fee / get_sponsor_terms_chance); Make Offer puts the terms to it
## (Finances.negotiate_sponsor_deal) - it agrees and signs, counters at its fair fee (the form takes the counter), or walks away after
## Finances.NEGOTIATION_ROUNDS answers or an insulting ask. Built in code like every popup.
##
## Usage:
##   var popup := SponsorNegotiationPopup.new()
##   add_child(popup)
##   popup.signed.connect(_on_sponsor_signed)
##   popup.open(offer)          # an offer from Finances.generate_sponsor_offers()

## Emitted when the sponsor agrees and the deal is signed.
signal signed(deal_terms: Dictionary)

const WIDTH: float = 720.0
## The activation choices, in the order the dropdown lists them ("" = none).
const ACTIVATIONS: Array[String] = ["", "Main Event", "PPV"]

var _offer: Dictionary = {}
var _months: OptionButton = null
var _clean: CheckBox = null
var _activation: OptionButton = null
var _fee: SpinBox = null
var _fair_label: Label = null
var _chance_label: Label = null
var _answer_label: Label = null
var _offer_button: Button = null


func open(offer: Dictionary) -> void:
	_offer = offer
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(WIDTH, 0)
	root.add_theme_constant_override("separation", 12)
	root.add_child(UITheme.label("Negotiate with %s" % offer["name"], "H1"))
	var intro := UITheme.label("Their opening terms: %s a month for %s. Ask for more and they may say no; ask far too much and they walk. After %d answers the talks are over." % [
		UITheme.money(int(offer["monthly_fee"])), UITheme.plural(int(offer["months_remaining"]), "month"), Finances.NEGOTIATION_ROUNDS], "Dim")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	intro.custom_minimum_size = Vector2(WIDTH - 20, 0)
	root.add_child(intro)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 10)
	root.add_child(grid)

	grid.add_child(UITheme.label("Deal length", "H3"))
	_months = OptionButton.new()
	for months in Finances.SPONSOR_TERM_OPTIONS:
		_months.add_item(UITheme.plural(months, "month"))
	_months.select(maxi(Finances.SPONSOR_TERM_OPTIONS.find(int(offer["months_remaining"])), 0))
	_months.item_selected.connect(_on_terms_changed.unbind(1))
	grid.add_child(_months)

	grid.add_child(UITheme.label("Clean content clause", "H3"))
	_clean = CheckBox.new()
	_clean.text = "+%d%% a month" % int(round(Finances.CLEAN_CONTENT_PREMIUM * 100.0))
	_clean.tooltip_text = "The sponsor pays more, but fines you %d%% of a month's fee for every Bra & Panties or hardcore match on any show." % int(round(Finances.CLEAN_BREACH_FINE * 100.0))
	_clean.toggled.connect(_on_terms_changed.unbind(1))
	grid.add_child(_clean)

	grid.add_child(UITheme.label("Card activation", "H3"))
	_activation = OptionButton.new()
	for activation in ACTIVATIONS:
		_activation.add_item("None" if activation == "" else "Presents every %s" % activation)
	_activation.select(0)
	_activation.tooltip_text = "The sponsor puts its name on every show of that type: a signing bonus now and a fee for each one - but it docks you if none runs for %d days." % Finances.ACTIVATION_GRACE_DAYS
	_activation.item_selected.connect(_on_terms_changed.unbind(1))
	grid.add_child(_activation)

	grid.add_child(UITheme.label("Asking fee per month", "H3"))
	_fee = SpinBox.new()
	_fee.min_value = 0
	_fee.max_value = int(offer["monthly_fee"]) * 4
	_fee.step = maxf(round(int(offer["monthly_fee"]) / 200.0), 1.0)
	_fee.value = int(offer["monthly_fee"])
	_fee.prefix = "$"
	_fee.value_changed.connect(_on_terms_changed.unbind(1))
	grid.add_child(_fee)

	_fair_label = UITheme.label("", "Small")
	_fair_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_fair_label.custom_minimum_size = Vector2(WIDTH - 20, 0)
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
	fair_button.pressed.connect(func(): _fee.value = Finances.get_sponsor_fair_fee(_offer, _terms()))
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


## The terms on the form: {"months", "clean", "activation", "fee"}.
func _terms() -> Dictionary:
	return {
		"months": Finances.SPONSOR_TERM_OPTIONS[maxi(_months.selected, 0)],
		"clean": _clean.button_pressed,
		"activation": ACTIVATIONS[maxi(_activation.selected, 0)],
		"fee": int(_fee.value),
	}


func _on_terms_changed() -> void:
	var terms: Dictionary = _terms()
	var fair_text: String = "Their fair fee for these terms: %s a month." % UITheme.money(Finances.get_sponsor_fair_fee(_offer, terms))
	var bonus: int = Finances.get_activation_bonus(_offer, String(terms["activation"]))
	if bonus > 0:
		fair_text += " Signing bonus for naming your %s shows: %s." % [terms["activation"], UITheme.money(bonus)]
	_fair_label.text = fair_text
	var problem: String = Finances.check_sponsor_terms(terms)
	if problem != "":
		_chance_label.text = problem
		_chance_label.add_theme_color_override("font_color", UITheme.RED)
		_offer_button.disabled = true
		return
	var chance: float = Finances.get_sponsor_terms_chance(_offer, terms)
	_chance_label.text = "Chance they agree: %d%%" % int(round(chance * 100.0)) if chance > 0.0 else "They would take that as an insult."
	_chance_label.add_theme_color_override("font_color", UITheme.GREEN if chance >= 0.75 else (UITheme.YELLOW if chance >= 0.4 else UITheme.RED))
	_offer_button.disabled = int(_offer.get("rounds", 0)) >= Finances.NEGOTIATION_ROUNDS or bool(_offer.get("walked", false))


func _make_offer() -> void:
	var answer: Dictionary = Finances.negotiate_sponsor_deal(_offer, _terms())
	_answer_label.text = String(answer["text"])
	match String(answer["result"]):
		"accepted":
			_answer_label.add_theme_color_override("font_color", UITheme.GREEN)
			signed.emit(answer["terms"])
			UIManager.show_toast("Signed with %s" % _offer["name"])
			close()
			return
		"countered":
			_answer_label.add_theme_color_override("font_color", UITheme.YELLOW)
			_fee.value = int(answer["terms"]["fee"])
		_:
			_answer_label.add_theme_color_override("font_color", UITheme.RED)
	_on_terms_changed()
	if String(answer["result"]) == "walked":
		_offer_button.disabled = true
