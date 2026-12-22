class_name MarketSellForm
extends VBoxContainer
## Puts one bag item on sale: how many, in which currency and for how much.
## It only asks; the market window talks to the server.

signal confirmed(quantity: int, price: int, currency: String)
signal cancelled

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const STARTING_PRICE := 10
## In the order of the list.
const CURRENCIES := [["gold", "Cobrar em ouro"], ["gems", "Cobrar em gemas"]]

var _quantity: SpinBox
var _price: SpinBox
var _currency: OptionButton
var _payout: Label
var _confirm: Button


## max_quantity: the most that fits in one offer.
func _init(item_name: String, max_quantity: int, rules: Dictionary) -> void:
	add_theme_constant_override("separation", 8)
	add_child(PixelUI.make_label("Vender %s" % item_name, 16, PixelUI.GOLD, true))
	_quantity = _add_number("MarketQty", "Quantidade", 1, maxi(max_quantity, 1), 1)
	_quantity.editable = max_quantity > 1
	_currency = OptionButton.new()
	_currency.name = "MarketCurrency"
	for option in CURRENCIES:
		_currency.add_item(option[1])
	_currency.custom_minimum_size = Vector2(0, 42)
	add_child(_currency)
	var min_price := int(rules.get("minPrice", 2))
	_price = _add_number("MarketPrice", "Preço", min_price, int(rules.get("maxPrice", 100000)), maxi(min_price, STARTING_PRICE))
	_payout = PixelUI.make_label("", 14, PixelUI.MUTED_TEXT, true)
	_payout.name = "MarketPayout"
	add_child(_payout)

	_confirm = PixelUI.make_button("Pôr à venda", Vector2(0, 46), true)
	_confirm.name = "MarketConfirmSell"
	_confirm.pressed.connect(_on_confirm)
	add_child(_confirm)
	var back := PixelUI.make_button("Voltar", Vector2(0, 40), false)
	back.name = "MarketBack"
	back.pressed.connect(cancelled.emit)
	add_child(back)

	_price.value_changed.connect(func(_value: float) -> void: _refresh_payout())
	_currency.item_selected.connect(func(_index: int) -> void: _refresh_payout())
	_refresh_payout()


## After a refusal: the player may change the offer and try again.
func unlock() -> void:
	_confirm.disabled = false


func _on_confirm() -> void:
	_confirm.disabled = true
	confirmed.emit(int(_quantity.value), int(_price.value), _chosen_currency())


func _chosen_currency() -> String:
	return CURRENCIES[maxi(_currency.selected, 0)][0]


func _refresh_payout() -> void:
	_payout.text = "Você recebe %s quando alguém comprar." % MarketText.price(ApiClient.market_payout(int(_price.value)), _chosen_currency())


func _add_number(input_name: String, prefix: String, lowest: int, highest: int, start: int) -> SpinBox:
	var input := SpinBox.new()
	input.name = input_name
	input.min_value = lowest
	input.max_value = highest
	input.value = start
	input.prefix = prefix
	input.custom_minimum_size = Vector2(0, 42)
	add_child(input)
	return input
