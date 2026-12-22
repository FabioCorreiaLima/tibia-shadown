class_name MarketWindow
extends TownWindow
## The player market window: buy offers from other players, put bag items on
## sale and take back your own offers.

const TABS := [["Comprar", "MarketTabBuy", "buy"], ["Vender", "MarketTabSell", "sell"], ["Minhas ofertas", "MarketTabMine", "mine"]]

var _body: VBoxContainer
var _status: Label
var _gold_label: Label
var _gems_label: Label
## Grows every time a view starts, so an answer that arrives after the player
## moved to another tab is dropped instead of drawn into the wrong one.
var _view_token := 0


## Opens the market on "buy", "sell" or "mine".
func open_market(view: String = "buy") -> void:
	var shell: Dictionary = _hub.open_modal("Mercado dos jogadores", "Compre e venda itens por ouro ou gemas", Vector2(580, 800))
	var body: VBoxContainer = shell["body"]
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	body.add_child(tabs)
	for tab in TABS:
		var button := PixelUI.make_button(tab[0], Vector2(0, 42), false)
		button.name = tab[1]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(show_view.bind(tab[2]))
		tabs.add_child(button)
	body.add_child(_build_balance())
	_status = PixelUI.make_label("", 14, PixelUI.LIGHT_TEXT, true)
	_status.name = "MarketStatus"
	body.add_child(_status)
	_body = _add_list(body, "MarketList")
	show_view(view)


## The message says what just happened (a purchase, a refusal).
func show_view(view: String, message: String = "", search: String = "") -> void:
	if not _start_view(message):
		return
	match view:
		"buy":
			_show_offers(search)
		"sell":
			_show_bag()
		"mine":
			_show_own_offers()


# ---------------------------------------------------------------- the window
## Gold and gems of the character, always in sight.
func _build_balance() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "MarketBalance"
	row.add_theme_constant_override("separation", 18)
	_gold_label = PixelUI.make_label("", 15, PixelUI.GOLD, false)
	row.add_child(PixelUI.with_icon("gold", _gold_label))
	_gems_label = PixelUI.make_label("", 15, PixelUI.GOLD, false)
	row.add_child(PixelUI.with_icon("gem", _gems_label))
	return row


## Empties the list for a new view; false when the window is already closed.
func _start_view(message: String = "") -> bool:
	_view_token += 1
	if not is_instance_valid(_body):
		return false
	_clear(_body)
	_say(message)
	return true


func _say(text: String) -> void:
	if not is_instance_valid(_status):
		return
	_status.text = text
	_status.visible = not text.is_empty()
	_gold_label.text = "Seu ouro: %d" % PlayerInventory.gold()
	_gems_label.text = "Suas gemas: %d" % maxi(ApiClient.gems, 0)


## After an action: shows its result in `view`, or only says it when the
## player went elsewhere while the server answered.
func _finish(token: int, view: String, message: String, search: String = "") -> void:
	if token == _view_token:
		show_view(view, message, search)
	else:
		_say(message)


## What the server answered for the view on screen, or {} when it failed (the
## list says so) or the player already left the view.
func _fetch(request: Callable) -> Dictionary:
	var token := _view_token
	var answer: Dictionary = await request.call()
	if token != _view_token or not is_instance_valid(_body):
		return {}
	if not answer.ok:
		_add_note(MarketText.error(answer))
		return {}
	return answer.data


func _add_note(text: String, font_size := 14, centered := true) -> void:
	_body.add_child(PixelUI.make_label(text, font_size, PixelUI.MUTED_TEXT, centered))


## currency ("gold" or "gems") shows its picture beside an offer.
func _add_row(text: String, button_text: String, button_name: String, action: Callable, currency: String = "") -> void:
	var row := _make_row(text, 14)
	if not currency.is_empty():
		row.add_child(PixelUI.make_pixel_icon("gem" if currency == "gems" else "gold", Vector2(18, 18)))
	var button := PixelUI.make_button(button_text, Vector2(130, 40), false)
	button.name = button_name
	button.pressed.connect(func() -> void:
		button.disabled = true
		action.call()
	)
	row.add_child(button)
	_body.add_child(row)


func _fits_in_bag(listing: Dictionary) -> bool:
	return PlayerInventory.can_fit(str(listing.get("itemKey", "")), int(listing.get("quantity", 1)))


# ---------------------------------------------------------------- buy
func _show_offers(search: String) -> void:
	_add_search(search)
	var data: Dictionary = await _fetch(ApiClient.market_offers.bind(search))
	if data.is_empty():
		return
	var offers: Array = data.get("items", []).filter(_can_buy)
	if offers.is_empty():
		_add_note("Nenhuma oferta de outros jogadores agora.")
	for listing: Dictionary in offers:
		var text := "%s, de %s" % [MarketText.offer(listing), listing.get("sellerName", "")]
		_add_row(text, "Comprar", "MarketBuy_%d" % int(listing.get("id", 0)), _buy.bind(listing, search), str(listing.get("currency", "gold")))


## Someone else's offer, of an item this version of the game knows.
func _can_buy(listing: Variant) -> bool:
	return listing is Dictionary and int(listing.get("sellerId", 0)) != _own_id() and ItemDatabase.has(str(listing.get("itemKey", "")))


func _add_search(search: String) -> void:
	var row := HBoxContainer.new()
	var input := LineEdit.new()
	input.name = "MarketSearch"
	input.placeholder_text = "Nome do item"
	input.max_length = 40
	input.text = search
	input.custom_minimum_size = Vector2(0, 42)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(input)
	var find := PixelUI.make_button("Buscar", Vector2(100, 42), false)
	find.name = "MarketFind"
	find.pressed.connect(func() -> void: show_view("buy", "", input.text))
	row.add_child(find)
	_body.add_child(row)


func _buy(listing: Dictionary, search: String) -> void:
	if not _fits_in_bag(listing):
		show_view("buy", "Sua mochila não tem espaço para esse item.", search)
		return
	var token := _view_token
	var answer: Dictionary = await ApiClient.market_buy(int(listing.get("id", 0)))
	_finish(token, "buy", "Você comprou %s." % MarketText.offer(listing) if answer.ok else MarketText.error(answer), search)


# ---------------------------------------------------------------- sell
func _show_bag() -> void:
	var rules: Dictionary = ApiClient.market_rules
	_add_note("O mercado fica com %d%% do preço. A oferta fica à venda por %d dias, e você pode retirá-la quando quiser." % [int(rules.get("feePercent", 5)), int(rules.get("days", 7))], 13)
	# The same item may take more than one slot of the bag.
	var counts := {}
	for entry in PlayerInventory.bag:
		counts[str(entry["id"])] = PlayerInventory.count_of(str(entry["id"]))
	if counts.is_empty():
		_add_note("Sua mochila está vazia.")
	for key: String in counts:
		_add_row(MarketText.item(_item_name(key), counts[key]), "Vender", "MarketSellItem_%s" % key, _show_sell_form.bind(key))


func _item_name(key: String) -> String:
	return str(ItemDatabase.get_item(key).get("name", key))


func _show_sell_form(key: String) -> void:
	if not _start_view():
		return
	var rules: Dictionary = ApiClient.market_rules
	var most := mini(PlayerInventory.count_of(key), mini(ItemDatabase.max_stack(key), int(rules.get("maxQuantity", 100))))
	var form := MarketSellForm.new(_item_name(key), most, rules)
	form.confirmed.connect(_sell.bind(key, form))
	form.cancelled.connect(show_view.bind("sell"))
	_body.add_child(form)


func _sell(quantity: int, price: int, currency: String, key: String, form: MarketSellForm) -> void:
	if PlayerInventory.count_of(key) < quantity:
		show_view("sell", "Você não tem mais esse item na mochila.")
		return
	var token := _view_token
	var answer: Dictionary = await ApiClient.market_sell(key, quantity, price, currency)
	if answer.ok:
		_finish(token, "mine", "%s está à venda por %s." % [_item_name(key), MarketText.price(price, currency)])
		return
	_say(MarketText.error(answer))
	if is_instance_valid(form):
		form.unlock()


# ---------------------------------------------------------------- own offers
func _show_own_offers() -> void:
	var data: Dictionary = await _fetch(ApiClient.my_market)
	if data.is_empty():
		return
	var listings: Array = data.get("listings", [])
	_add_note("%d de %d ofertas" % [listings.size(), int(ApiClient.market_rules.get("maxListings", 10))], 13, false)
	if listings.is_empty():
		_add_note("Você não tem ofertas no mercado.")
	for listing: Dictionary in listings:
		var text := MarketText.offer(listing) + (" (venceu)" if bool(listing.get("expired", false)) else "")
		_add_row(text, "Retirar", "MarketCancel_%d" % int(listing.get("id", 0)), _take_back.bind(listing), str(listing.get("currency", "gold")))


func _take_back(listing: Dictionary) -> void:
	if not _fits_in_bag(listing):
		show_view("mine", "Libere espaço na mochila para retirar a oferta.")
		return
	var token := _view_token
	var answer: Dictionary = await ApiClient.market_cancel(int(listing.get("id", 0)))
	_finish(token, "mine", "A oferta saiu do mercado e o item voltou para a mochila." if answer.ok else MarketText.error(answer))
