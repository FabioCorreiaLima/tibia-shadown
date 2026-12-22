class_name MarketWindow
extends TownWindow
## The player market window: buy offers from other players, put bag items on
## sale and take back your own offers.

const TABS := [["buy", "Comprar"], ["sell", "Vender"], ["mine", "Minhas ofertas"]]

var _tabs: HBoxContainer
## The search field, only for the offers of the others.
var _search: Control
var _body: VBoxContainer
var _status: Label
var _gold_label: Label
var _gems_label: Label
## Grows every time a view starts, so an answer that arrives after the player
## moved to another tab is dropped instead of drawn into the wrong one.
var _view_token := 0
## True while a purchase, a sale or a return waits for the server.
var _busy := false


## Opens the market on "buy", "sell" or "mine".
func open_market(view: String = "buy") -> void:
	var shell: Dictionary = _hub.open_modal("Mercado dos jogadores", "Compre e venda itens por ouro ou gemas", Vector2(580, 800))
	var body: VBoxContainer = shell["body"]
	_tabs = PixelUI.make_tabs(TABS, view, "MarketTab", show_view)
	body.add_child(_tabs)
	var balance := HBoxContainer.new()
	balance.name = "MarketBalance"
	balance.add_theme_constant_override("separation", 18)
	body.add_child(balance)
	_gold_label = _add_balance(balance, "gold", "MarketGold")
	_gems_label = _add_balance(balance, "gem", "MarketGems")
	_status = PixelUI.make_label("", 14, PixelUI.LIGHT_TEXT, true)
	_status.name = "MarketStatus"
	body.add_child(_status)
	_search = PixelUI.make_search("Market", "Nome do item", func(text: String) -> void: show_view("buy", "", text))
	body.add_child(_search)
	_body = _add_list(body, "MarketList")
	_busy = false
	show_view(view)


## The message says what just happened (a purchase, a refusal).
func show_view(view: String, message: String = "", search: String = "") -> void:
	if not _start_view(message):
		return
	PixelUI.mark_tab(_tabs, view)
	_search.visible = view == "buy"
	match view:
		"buy":
			_show_offers(search)
		"sell":
			_show_bag()
		"mine":
			_show_own_offers()


# ---------------------------------------------------------------- the window
## Empties the list for a new view; false when the window is already closed.
func _start_view(message: String = "") -> bool:
	_view_token += 1
	if not is_instance_valid(_body):
		return false
	PixelUI.clear(_body)
	_say(message)
	return true


func _say(text: String) -> void:
	if not is_instance_valid(_status):
		return
	_status.text = text
	_status.visible = not text.is_empty()
	_gold_label.text = _gold_text()
	_gems_label.text = _gems_text()


## Asks the server for a purchase, a sale or a return, one at a time. Then
## shows the result in `view`, or only says it
## when the player went elsewhere while the server answered.
func _act(request: Callable, view: String, success_text: String, search: String = "") -> void:
	if _busy:
		return
	_busy = true
	var token := _view_token
	var answer: Dictionary = await request.call()
	_busy = false
	var message := success_text if answer.ok else str(answer.error)
	if token == _view_token:
		show_view(view, message, search)
	else:
		_say(message)


## What the server answered for the view on screen, or {} when it failed (the
## list says so) or the player already left the view.
func _fetch(request: Callable) -> Dictionary:
	var token := _view_token
	_show_only(_body, LOADING_TEXT)
	var answer: Dictionary = await request.call()
	if token != _view_token or not is_instance_valid(_body):
		return {}
	PixelUI.clear(_body)
	if not answer.ok:
		_add_note(str(answer.error))
		return {}
	return answer.data


func _add_note(text: String, font_size := 14, centered := true) -> void:
	_body.add_child(PixelUI.make_label(text, font_size, PixelUI.MUTED_TEXT, centered))


## Touching the item's picture opens its details. currency ("gold" or "gems")
## shows its picture beside an offer.
func _add_row(text: String, button_text: String, button_name: String, action: Callable, item_id: String, currency: String = "") -> void:
	var row := _make_row(text, 14)
	ItemInfo.add_slot(row, item_id)
	if not currency.is_empty():
		row.add_child(PixelUI.make_pixel_icon("gem" if currency == "gems" else "gold", Vector2(18, 18)))
	var button := PixelUI.make_button(button_text, Vector2(130, 40), false)
	button.name = button_name
	button.pressed.connect(action)
	_dock(button)
	row.add_child(button)
	_body.add_child(row)


func _fits_in_bag(listing: Dictionary) -> bool:
	return PlayerInventory.can_fit(str(listing.get("itemKey", "")), int(listing.get("quantity", 1)))


# ---------------------------------------------------------------- buy
func _show_offers(search: String) -> void:
	var data: Dictionary = await _fetch(ApiClient.market_offers.bind(search))
	if data.is_empty():
		return
	var offers: Array = data.get("items", []).filter(_can_buy)
	if offers.is_empty():
		_add_note("Nenhuma oferta de outros jogadores agora.")
	for listing: Dictionary in offers:
		var text := "%s, de %s" % [MarketText.offer(listing), listing.get("sellerName", "")]
		_add_row(text, "Comprar", "MarketBuy_%d" % int(listing.get("id", 0)), _buy.bind(listing, search), str(listing.get("itemKey", "")), str(listing.get("currency", "gold")))


## Someone else's offer, of an item this version of the game knows.
func _can_buy(listing: Variant) -> bool:
	return listing is Dictionary and int(listing.get("sellerId", 0)) != _own_id() and ItemDatabase.has(str(listing.get("itemKey", "")))


func _buy(listing: Dictionary, search: String) -> void:
	if not _fits_in_bag(listing):
		show_view("buy", "Sua mochila não tem espaço para esse item.", search)
		return
	_act(ApiClient.market_buy.bind(int(listing.get("id", 0))), "buy", "Você comprou %s." % MarketText.offer(listing), search)


# ---------------------------------------------------------------- sell
func _show_bag() -> void:
	var rules: Dictionary = ApiClient.market_rules
	_add_note("O mercado fica com %d%% do preço. A oferta fica à venda por %d dias, e você pode retirá-la quando quiser." % [int(rules.get("feePercent", 5)), int(rules.get("days", 7))], 13)
	# The same item may take more than one slot of the bag.
	var counts := {}
	for entry in PlayerInventory.bag:
		if not PlayerInventory.is_locked(entry):
			counts[str(entry["id"])] = PlayerInventory.count_free(str(entry["id"]))
	if counts.is_empty():
		_add_note("Nada para vender na mochila. Itens travados não aparecem aqui.")
	for key: String in counts:
		_add_row(MarketText.item(_item_name(key), counts[key]), "Vender", "MarketSellItem_%s" % key, _show_sell_form.bind(key), key)


func _item_name(key: String) -> String:
	return str(ItemDatabase.get_item(key).get("name", key))


func _show_sell_form(key: String) -> void:
	if not _start_view():
		return
	var rules: Dictionary = ApiClient.market_rules
	var most := mini(PlayerInventory.count_free(key), mini(ItemDatabase.max_stack(key), int(rules.get("maxQuantity", 100))))
	var form := MarketSellForm.new(_item_name(key), most, rules)
	form.confirmed.connect(_sell.bind(key, form))
	form.cancelled.connect(show_view.bind("sell"))
	_body.add_child(form)


func _sell(quantity: int, price: int, currency: String, key: String, form: MarketSellForm) -> void:
	if PlayerInventory.count_free(key) < quantity:
		show_view("sell", "Você não tem mais esse item na mochila.")
		return
	if _busy:
		return
	_busy = true
	var token := _view_token
	var answer: Dictionary = await ApiClient.market_sell(key, quantity, price, currency)
	_busy = false
	if answer.ok:
		var done := "%s está à venda por %s." % [_item_name(key), MarketText.price(price, currency)]
		if token == _view_token:
			show_view("mine", done)
		else:
			_say(done)
		return
	_say(str(answer.error))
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
		_add_row(text, "Retirar", "MarketCancel_%d" % int(listing.get("id", 0)), _take_back.bind(listing), str(listing.get("itemKey", "")), str(listing.get("currency", "gold")))


func _take_back(listing: Dictionary) -> void:
	if not _fits_in_bag(listing):
		show_view("mine", "Libere espaço na mochila para retirar a oferta.")
		return
	_act(ApiClient.market_cancel.bind(int(listing.get("id", 0))), "mine", "A oferta saiu do mercado e o item voltou para a mochila.")
