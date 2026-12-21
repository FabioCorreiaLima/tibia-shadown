class_name MarketWindow
extends TownWindow
## The player market window: buy offers from other players, put bag items on
## sale and take back your own offers.


var _market_body: VBoxContainer = null
var _market_status: Label = null
var _gold_label: Label = null
var _gems_label: Label = null
## Grows every time a view starts, so an answer that arrives after the player
## moved to another tab is dropped instead of drawn into the wrong one.
var _view_token := 0


static func market_error_text(code: String) -> String:
	match code:
		"NOT_ENOUGH_GEMS":
			return "Você não tem gemas suficientes para essa oferta."
		"NOT_ENOUGH_GOLD":
			return "Você não tem ouro suficiente para essa oferta."
		"LISTING_GONE":
			return "Essa oferta já saiu do mercado."
		"OWN_LISTING":
			return "Essa oferta é sua."
		"TOO_MANY_LISTINGS":
			return "Você já tem o máximo de ofertas. Retire uma antes de vender outra."
		"INVALID_QUANTITY":
			return "Essa quantidade não cabe numa oferta."
		"ITEM_NOT_FOUND":
			return "Esse item não pode ser vendido no mercado."
	return "Não deu agora. Tente de novo em instantes."


## Opens the market on "buy", "sell" or "mine".
func open_market(view: String = "buy") -> void:
	var shell: Dictionary = _hub.open_modal("Mercado dos jogadores", "Compre e venda itens por ouro ou gemas", Vector2(580, 800))
	var body: VBoxContainer = shell["body"]
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	body.add_child(tabs)
	for tab in [["Comprar", "MarketTabBuy", "buy"], ["Vender", "MarketTabSell", "sell"], ["Minhas ofertas", "MarketTabMine", "mine"]]:
		var btn := PixelUI.make_button(tab[0], Vector2(0, 42), false)
		btn.name = tab[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(show_market_view.bind(tab[2]))
		tabs.add_child(btn)
	body.add_child(_build_balance())
	_market_status = PixelUI.make_label("", 14, PixelUI.LIGHT_TEXT, true)
	_market_status.name = "MarketStatus"
	body.add_child(_market_status)
	_market_body = VBoxContainer.new()
	_market_body.name = "MarketList"
	_market_body.add_theme_constant_override("separation", 8)
	body.add_child(_market_body)
	show_market_view(view)


## Gold and gems of the character, always in sight.
func _build_balance() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "MarketBalance"
	row.add_theme_constant_override("separation", 18)
	_gold_label = PixelUI.make_label("", 15, PixelUI.GOLD, false)
	row.add_child(PixelUI.with_icon("gold", _gold_label))
	_gems_label = PixelUI.make_label("", 15, PixelUI.GOLD, false)
	row.add_child(PixelUI.with_icon("gem", _gems_label))
	_refresh_balance()
	return row


func _refresh_balance() -> void:
	if is_instance_valid(_gold_label):
		_gold_label.text = "Seu ouro: %d" % PlayerInventory.gold()
		_gems_label.text = "Suas gemas: %d" % maxi(ApiClient.gems, 0)


func _market_clear() -> bool:
	if not is_instance_valid(_market_body):
		return false
	for child in _market_body.get_children():
		child.queue_free()
	return true


func _market_say(text: String) -> void:
	if is_instance_valid(_market_status):
		_market_status.text = text
		_market_status.visible = not text.is_empty()
	_refresh_balance()


## currency ("gold" or "gems") shows its picture beside an offer.
func _market_row(text: String, button_text: String, button_name: String, action: Callable, currency: String = "") -> void:
	var row := _make_row(text, 14)
	if not currency.is_empty():
		row.add_child(PixelUI.make_pixel_icon("gem" if currency == "gems" else "gold", Vector2(18, 18)))
	if not button_text.is_empty():
		var btn := PixelUI.make_button(button_text, Vector2(130, 40), false)
		btn.name = button_name
		btn.pressed.connect(func() -> void:
			btn.disabled = true
			action.call()
		)
		row.add_child(btn)
	_market_body.add_child(row)


static func market_offer_text(listing: Dictionary) -> String:
	var key := str(listing.get("itemKey", ""))
	var item_name := str(ItemDatabase.get_item(key).get("name", (listing.get("item", {}) as Dictionary).get("name", key)))
	var qty := int(listing.get("quantity", 1))
	return "%s%s por %s" % [item_name, (" x%d" % qty) if qty > 1 else "", market_price_text(int(listing.get("price", 0)), str(listing.get("currency", "gold")))]


## "120 ouro" or "15 gemas".
static func market_price_text(amount: int, currency: String) -> String:
	return ("%d ouro" if currency == "gold" else "%d gemas") % amount


## The message says what just happened (a purchase, a refusal).
func show_market_view(view: String, message: String = "") -> void:
	if not _market_clear():
		return
	_view_token += 1
	_market_say(message)
	match view:
		"buy":
			await _market_buy_view()
		"sell":
			_market_sell_view()
		"mine":
			await _market_mine_view()


func _market_buy_view(search: String = "") -> void:
	_view_token += 1
	var token := _view_token
	var search_row := HBoxContainer.new()
	var input := LineEdit.new()
	input.name = "MarketSearch"
	input.placeholder_text = "Nome do item"
	input.max_length = 40
	input.text = search
	input.custom_minimum_size = Vector2(0, 42)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_row.add_child(input)
	var find := PixelUI.make_button("Buscar", Vector2(100, 42), false)
	find.name = "MarketFind"
	find.pressed.connect(func() -> void:
		if _market_clear():
			await _market_buy_view(input.text)
	)
	search_row.add_child(find)
	_market_body.add_child(search_row)
	var answer: Dictionary = await ApiClient.market_offers(search)
	if token != _view_token or not is_instance_valid(_market_body):
		return
	if not answer.ok:
		_market_body.add_child(PixelUI.make_label(market_error_text(str(answer.get("code", ""))), 14, PixelUI.MUTED_TEXT, true))
		return
	var own_id := _own_id()
	var offers := []
	for listing in (answer.data.get("items", []) as Array):
		if listing is Dictionary and int(listing.get("sellerId", 0)) != own_id and ItemDatabase.has(str(listing.get("itemKey", ""))):
			offers.append(listing)
	if offers.is_empty():
		_market_body.add_child(PixelUI.make_label("Nenhuma oferta de outros jogadores agora.", 14, PixelUI.MUTED_TEXT, true))
		return
	for listing in offers:
		var id := int(listing.get("id", 0))
		var text := "%s, de %s" % [market_offer_text(listing), listing.get("sellerName", "")]
		_market_row(text, "Comprar", "MarketBuy_%d" % id, func() -> void:
			var key := str(listing.get("itemKey", ""))
			var qty := int(listing.get("quantity", 1))
			if not PlayerInventory.can_fit(key, qty):
				show_market_view("buy", "Sua mochila não tem espaço para esse item.")
				return
			var bought: Dictionary = await ApiClient.market_buy(id)
			if bought.ok:
				_market_say("Você comprou %s." % market_offer_text(listing))
			else:
				_market_say(market_error_text(str(bought.get("code", ""))))
			if is_instance_valid(_market_body) and _market_clear():
				await _market_buy_view(input.text if is_instance_valid(input) else "")
		, str(listing.get("currency", "gold")))


func _market_sell_view() -> void:
	var rules: Dictionary = ApiClient.market_rules
	_market_body.add_child(PixelUI.make_label("O mercado fica com %d%% do preço. A oferta fica à venda por %d dias, e você pode retirá-la quando quiser." % [int(rules.get("feePercent", 5)), int(rules.get("days", 7))], 13, PixelUI.MUTED_TEXT, true))
	var counts := {}
	for entry in PlayerInventory.bag:
		counts[str(entry["id"])] = int(counts.get(str(entry["id"]), 0)) + int(entry["qty"])
	if counts.is_empty():
		_market_body.add_child(PixelUI.make_label("Sua mochila está vazia.", 14, PixelUI.MUTED_TEXT, true))
		return
	for key in counts.keys():
		var item_name := str(ItemDatabase.get_item(key).get("name", key))
		var have := int(counts[key])
		_market_row("%s%s" % [item_name, (" x%d" % have) if have > 1 else ""], "Vender", "MarketSellItem_%s" % key, _market_sell_form.bind(key, have))


func _market_sell_form(item_key: String, have: int) -> void:
	if not _market_clear():
		return
	var rules: Dictionary = ApiClient.market_rules
	var item_name := str(ItemDatabase.get_item(item_key).get("name", item_key))
	_market_body.add_child(PixelUI.make_label("Vender %s" % item_name, 16, PixelUI.GOLD, true))
	var max_qty := mini(have, mini(ItemDatabase.max_stack(item_key), int(rules.get("maxQuantity", 100))))
	var qty_input := _market_number("MarketQty", "Quantidade", 1, maxi(max_qty, 1), 1)
	qty_input.editable = max_qty > 1
	_market_body.add_child(qty_input)
	var currency_input := OptionButton.new()
	currency_input.name = "MarketCurrency"
	currency_input.add_item("Cobrar em ouro")
	currency_input.add_item("Cobrar em gemas")
	currency_input.custom_minimum_size = Vector2(0, 42)
	_market_body.add_child(currency_input)
	var currency := func() -> String:
		return "gems" if currency_input.selected == 1 else "gold"
	var min_price := int(rules.get("minPrice", 2))
	var price_input := _market_number("MarketPrice", "Preço", min_price, int(rules.get("maxPrice", 100000)), maxi(min_price, 10))
	_market_body.add_child(price_input)
	var payout := PixelUI.make_label("", 14, PixelUI.MUTED_TEXT, true)
	payout.name = "MarketPayout"
	_market_body.add_child(payout)
	var update_payout := func(_v: float = 0.0) -> void:
		payout.text = "Você recebe %s quando alguém comprar." % market_price_text(ApiClient.market_payout(int(price_input.value)), currency.call())
	price_input.value_changed.connect(update_payout)
	currency_input.item_selected.connect(func(_i: int) -> void: update_payout.call())
	update_payout.call()
	var confirm := PixelUI.make_button("Pôr à venda", Vector2(0, 46), true)
	confirm.name = "MarketConfirmSell"
	_market_body.add_child(confirm)
	var back := PixelUI.make_button("Voltar", Vector2(0, 40), false)
	back.name = "MarketBack"
	back.pressed.connect(show_market_view.bind("sell"))
	_market_body.add_child(back)
	confirm.pressed.connect(func() -> void:
		var qty := int(qty_input.value)
		if PlayerInventory.count_of(item_key) < qty:
			show_market_view("sell", "Você não tem mais esse item na mochila.")
			return
		confirm.disabled = true
		var answer: Dictionary = await ApiClient.market_sell(item_key, qty, int(price_input.value), currency.call())
		if answer.ok:
			show_market_view("mine", "%s está à venda por %s." % [item_name, market_price_text(int(price_input.value), currency.call())])
		else:
			_market_say(market_error_text(str(answer.get("code", ""))))
			if is_instance_valid(confirm):
				confirm.disabled = false
	)


func _market_number(input_name: String, prefix: String, lowest: int, highest: int, start: int) -> SpinBox:
	var input := SpinBox.new()
	input.name = input_name
	input.min_value = lowest
	input.max_value = highest
	input.value = start
	input.prefix = prefix
	input.custom_minimum_size = Vector2(0, 42)
	return input


func _market_mine_view() -> void:
	_view_token += 1
	var token := _view_token
	var answer: Dictionary = await ApiClient.my_market()
	if token != _view_token or not is_instance_valid(_market_body):
		return
	if not answer.ok:
		_market_body.add_child(PixelUI.make_label(market_error_text(str(answer.get("code", ""))), 14, PixelUI.MUTED_TEXT, true))
		return
	var listings: Array = answer.data.get("listings", [])
	_market_body.add_child(PixelUI.make_label("%d de %d ofertas" % [listings.size(), int(ApiClient.market_rules.get("maxListings", 10))], 13, PixelUI.MUTED_TEXT, false))
	if listings.is_empty():
		_market_body.add_child(PixelUI.make_label("Você não tem ofertas no mercado.", 14, PixelUI.MUTED_TEXT, true))
		return
	for listing in listings:
		var id := int(listing.get("id", 0))
		var text := market_offer_text(listing) + (" (venceu)" if bool(listing.get("expired", false)) else "")
		_market_row(text, "Retirar", "MarketCancel_%d" % id, func() -> void:
			var key := str(listing.get("itemKey", ""))
			var qty := int(listing.get("quantity", 1))
			if not PlayerInventory.can_fit(key, qty):
				show_market_view("mine", "Libere espaço na mochila para retirar a oferta.")
				return
			var back: Dictionary = await ApiClient.market_cancel(id)
			var note := "A oferta saiu do mercado e o item voltou para a mochila." if back.ok else market_error_text(str(back.get("code", "")))
			show_market_view("mine", note)
		, str(listing.get("currency", "gold")))
