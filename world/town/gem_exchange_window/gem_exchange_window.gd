class_name GemExchangeWindow
extends ServiceWindow
## Players trade gems for gold: who has gems gets gold, and who has gold gets
## gems for the VIP. Everything on sale is of other players.

const TABS := [["buy", "Comprar gemas"], ["sell", "Vender gemas"]]
const STARTING := {"gems": 10, "gold": 1000}

var _tab := "buy"


func open_exchange() -> void:
	_tab = "buy"
	_open_service("Exchange", "Troca de gemas", "Entre jogadores, por ouro", "Você troca com outros jogadores: o preço é de quem vende.", "gem")
	_load(ApiClient.gem_exchange.refresh, false)


func _refresh() -> void:
	super._refresh()
	if is_instance_valid(_balance):
		_balance.text = "%s   %s" % [_gems_text(), _gold_text()]


func _pick(tab: String) -> void:
	_tab = tab
	_refresh.call_deferred()


func _fill_list() -> void:
	if ApiClient.gem_exchange.rules.is_empty():
		return
	var tabs := PixelUI.make_tabs(TABS, _tab, "ExchangeTab", _pick)
	_list.add_child(tabs)
	var closed := ApiClient.unlocks.locked_text(UnlocksApi.MARKET)
	if not closed.is_empty():
		_add_note(closed)
		return
	if _tab == "buy":
		_add_offers()
	else:
		_add_own()


func _add_offers() -> void:
	if ApiClient.gem_exchange.offers.is_empty():
		_add_note("Ninguém está vendendo gemas agora.")
	for offer: Dictionary in ApiClient.gem_exchange.offers:
		var card := _offer_card(offer)
		card.add_text("%s vende. Cada gema sai por %s de ouro." % [offer["sellerName"], _each(offer)])
		card.add_price("gold", int(offer["gold"]), PlayerInventory.gold())
		var buy := _add_button(card, "Comprar", "ExchangeBuy", offer, ApiClient.gem_exchange.buy, func(data: Dictionary) -> String:
			return "Você recebeu %s." % _gems(int(data["bought"])))
		buy.disabled = PlayerInventory.gold() < int(offer["gold"])
		_list.add_child(card)


func _add_own() -> void:
	var exchange := ApiClient.gem_exchange
	var most := int(exchange.rules["maxOffers"])
	if exchange.mine.size() < most:
		_add_form()
	_list.add_child(PixelUI.make_label("Suas ofertas: %d de %d" % [exchange.mine.size(), most], 16, PixelUI.GOLD, false))
	for offer: Dictionary in exchange.mine:
		var card := _offer_card(offer)
		card.add_text("Cada gema sai por %s de ouro." % _each(offer))
		card.add_price("gold", int(offer["gold"]), int(offer["gold"]))
		_add_button(card, "Retirar", "ExchangeCancel", offer, exchange.cancel, func(_data: Dictionary) -> String:
			return "Suas gemas voltaram.")
		_list.add_child(card)


func _add_form() -> void:
	var rules := ApiClient.gem_exchange.rules
	var gems := _number("ExchangeGems", "Gemas", int(rules["minGems"]), int(rules["maxGems"]), STARTING["gems"])
	var gold := _number("ExchangeGold", "Ouro pelo total", int(rules["minGold"]), int(rules["maxGold"]), STARTING["gold"])
	var payout := PixelUI.make_label("", 14, PixelUI.MUTED_TEXT, true)
	payout.name = "ExchangePayout"
	_list.add_child(payout)
	var show_payout := func(_value: float) -> void:
		payout.text = "Você recebe %d de ouro quando alguém comprar. A troca fica com %d%%." % [
			ApiClient.gem_exchange.payout(int(gold.value)), int(rules["feePercent"])]
	gold.value_changed.connect(show_payout)
	show_payout.call(gold.value)
	var button := PixelUI.make_button("Pôr à venda", Vector2(0, 46), true)
	button.name = "ExchangeSell"
	button.pressed.connect(func() -> void:
		_request(button, ApiClient.gem_exchange.sell.bind(int(gems.value), int(gold.value)), func(_data: Dictionary) -> String:
			return "Sua oferta está à venda. As gemas ficam guardadas até alguém comprar ou você retirar."))
	_list.add_child(button)


func _number(input_name: String, prefix: String, lowest: int, highest: int, start: int) -> SpinBox:
	var input := SpinBox.new()
	input.name = input_name
	input.min_value = lowest
	input.max_value = highest
	input.value = start
	input.prefix = prefix
	input.custom_minimum_size = Vector2(0, 42)
	_list.add_child(input)
	return input


func _offer_card(offer: Dictionary) -> IconCard:
	var card := IconCard.for_art("gem", _gems(int(offer["gems"])))
	card.name = "Offer_%d" % int(offer["id"])
	return card


func _add_button(card: IconCard, text: String, prefix: String, offer: Dictionary, action: Callable, on_success: Callable) -> Button:
	var id := int(offer["id"])
	var button := PixelUI.make_button(text, Vector2.ZERO, true)
	button.name = "%s_%d" % [prefix, id]
	button.pressed.connect(func() -> void: _request(button, action.bind(id), on_success))
	card.add_action(button)
	return button


func _add_note(text: String) -> void:
	_list.add_child(PixelUI.make_label(text, 14, PixelUI.MUTED_TEXT, true))


static func _gems(amount: int) -> String:
	return PixelUI.count_text(amount, "gema", "gemas")


static func _each(offer: Dictionary) -> String:
	return ("%.1f" % (float(offer["gold"]) / int(offer["gems"]))).replace(".", ",")
