class_name MarketWindow
extends TownWindow
## The player market window: buy offers from other players, put bag items on
## sale and take back your own offers.

const TABS := [["buy", "Comprar"], ["sell", "Vender"], ["mine", "Minhas ofertas"]]

var _tabs: HFlowContainer
## Only for the offers of the others.
var _filter: ItemFilter
var _body: Container
## The offers of the item picked, under the grid.
var _detail: Container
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
	_filter = ItemFilter.new(ItemDatabase.all_ids())
	_filter.changed.connect(show_view.bind("buy"))
	body.add_child(_filter)
	var list := TouchScroll.new(8)
	list.content.name = "MarketList"
	_body = list.content
	var layout := ListAndDetail.new(list)
	_detail = layout.detail
	body.add_child(layout)
	_busy = false
	show_view(view)


## The message says what just happened (a purchase, a refusal).
func show_view(view: String, message: String = "") -> void:
	if not _start_view(message):
		return
	PixelUI.mark_tab(_tabs, view)
	_filter.visible = view == "buy"
	match view:
		"buy":
			_show_offers()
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
	PixelUI.clear(_detail)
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
func _act(request: Callable, view: String, success_text: String) -> void:
	if _busy:
		return
	_busy = true
	var token := _view_token
	var answer: Dictionary = await request.call()
	_busy = false
	var message := success_text if answer.ok else str(answer.error)
	if token == _view_token:
		show_view(view, message)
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


## Says from which level on the market opens; true while it is closed.
func _note_if_locked() -> bool:
	var text := ApiClient.unlocks.locked_text(UnlocksApi.MARKET)
	if text.is_empty():
		return false
	_add_note(text)
	return true


func _add_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	_body.add_child(grid)
	return grid


func _add_button(card: IconCard, button_text: String, button_name: String, action: Callable) -> void:
	var button := PixelUI.make_button(button_text, Vector2.ZERO, true)
	button.name = button_name
	button.pressed.connect(action)
	card.add_action(button)


## The item of an offer and its price.
func _offer_card(listing: Dictionary, note: String) -> IconCard:
	var card := IconCard.for_item(str(listing.get("itemKey", "")), int(listing.get("quantity", 1)), "", ItemDatabase.quality_of(listing))
	if not note.is_empty():
		card.add_text(note)
	var price := int(listing.get("price", 0))
	if str(listing.get("currency", "gold")) == "gems":
		card.add_price_detail("gem", price, ApiClient.wallet.gems)
	else:
		card.add_price_detail("gold", price, PlayerInventory.gold())
	return card


func _fits_in_bag(listing: Dictionary) -> bool:
	return PlayerInventory.can_fit(str(listing.get("itemKey", "")), int(listing.get("quantity", 1)))


# ---------------------------------------------------------------- buy
func _show_offers() -> void:
	var data: Dictionary = await _fetch(ApiClient.market.offers.bind(_filter.search(), _filter.type(), _filter.vocation()))
	if data.is_empty():
		return
	_list_offers(data.get("items", []).filter(_can_buy))


func _list_offers(offers: Array) -> void:
	if offers.is_empty():
		_add_note("Nenhuma oferta assim agora. Aqui só aparece o que outros jogadores puseram à venda; os itens do jogo estão em \"Ver mercadorias\", com o Mercador Bruno.")
	_note_if_locked()
	var by_item := {}
	for listing: Dictionary in offers:
		(by_item.get_or_add(str(listing["itemKey"]), []) as Array).append(listing)
	var grid := _add_grid()
	for key: String in by_item:
		grid.add_child(_offers_tile(key, by_item[key], grid))


## An item on sale, with how many offers it has; touching it shows them below.
func _offers_tile(key: String, offers: Array, grid: GridContainer) -> TapCard:
	var tile: Array[TapCard] = []
	tile.append(ItemCard.tile(key, 1, ItemCard.text_line(PixelUI.count_text(offers.size(), "oferta", "ofertas")), false, func() -> void:
		for other in grid.get_children():
			ItemCard.mark(other, other == tile[0])
		_show_offers_of(offers)))
	tile[0].name = "MarketItem_%s" % key
	return tile[0]


## The cheapest first, the ones in gold before the ones in gems.
func _show_offers_of(offers: Array) -> void:
	PixelUI.clear(_detail)
	var locked := not ApiClient.unlocks.locked_text(UnlocksApi.MARKET).is_empty()
	var sorted := offers.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _price_place(a) < _price_place(b))
	for listing: Dictionary in sorted:
		var card := _offer_card(listing, "Vende: %s" % listing.get("sellerName", ""))
		if not locked:
			_add_button(card, "Comprar", "MarketBuy_%d" % int(listing.get("id", 0)), _buy.bind(listing))
		_detail.add_child(card)


static func _price_place(listing: Dictionary) -> Array:
	return [str(listing.get("currency", "gold")) == "gems", float(listing.get("price", 0)) / maxi(int(listing.get("quantity", 1)), 1)]


## Someone else's offer, of an item this version of the game knows.
func _can_buy(listing: Variant) -> bool:
	return listing is Dictionary and int(listing.get("sellerId", 0)) != _own_id() and ItemDatabase.has(str(listing.get("itemKey", "")))


func _buy(listing: Dictionary) -> void:
	if not _fits_in_bag(listing):
		show_view("buy", "Sua mochila não tem espaço para esse item.")
		return
	_act(ApiClient.market.buy.bind(int(listing.get("id", 0))), "buy", "Você comprou %s." % MarketText.offer(listing))


# ---------------------------------------------------------------- sell
func _show_bag() -> void:
	if _note_if_locked():
		return
	var rules: Dictionary = ApiClient.market.rules
	_add_note("O mercado fica com %d%% do preço. A oferta fica à venda por %d dias, e você pode retirá-la quando quiser." % [int(rules.get("feePercent", 5)), int(rules.get("days", 7))], 13)
	var pieces := _pieces_for_sale()
	if pieces.is_empty():
		_add_note("Nada para vender na mochila. Itens travados não aparecem aqui.")
	var grid := _add_grid()
	for piece in pieces:
		grid.add_child(_bag_tile(piece))


## What of the bag can be offered: each piece of equipment by itself, with its
## place in the bag, and what comes in stacks once, with all there is of it.
static func _pieces_for_sale() -> Array[Dictionary]:
	var pieces: Array[Dictionary] = []
	var stacked := {}
	for i in PlayerInventory.bag.size():
		var entry: Dictionary = PlayerInventory.bag[i]
		var key := str(entry["id"])
		if PlayerInventory.is_locked(entry) or stacked.has(key):
			continue
		if ItemDatabase.max_stack(key) > 1:
			stacked[key] = true
			pieces.append({"id": key, "qty": PlayerInventory.count_free(key), "index": -1})
		else:
			pieces.append({"id": key, "qty": int(entry["qty"]), "index": i, "quality": ItemDatabase.quality_of(entry)})
	return pieces


## An item of the bag; touching it goes on to the sale, which shows its information.
func _bag_tile(piece: Dictionary) -> TapCard:
	var key := str(piece["id"])
	var tile := ItemCard.tile(key, int(piece["qty"]), ItemCard.text_line(ItemDatabase.type_name(key)), false, _show_sell_form.bind(piece), ItemDatabase.quality_of(piece))
	tile.name = "MarketSellItem_%s" % key
	return tile


func _item_name(key: String) -> String:
	return str(ItemDatabase.get_item(key).get("name", key))


func _show_sell_form(piece: Dictionary) -> void:
	var key := str(piece["id"])
	if not _start_view():
		return
	var rules: Dictionary = ApiClient.market.rules
	var most := mini(int(piece["qty"]), mini(ItemDatabase.max_stack(key), int(rules.get("maxQuantity", 100))))
	var form := MarketSellForm.new(most, rules)
	form.confirmed.connect(_sell.bind(piece, form))
	form.cancelled.connect(show_view.bind("sell"))
	var item := IconCard.for_item(key, int(piece["qty"]), "", ItemDatabase.quality_of(piece))
	item.add_text(ItemDatabase.type_name(key))
	_body.add_child(item)
	_body.add_child(form)


func _sell(quantity: int, price: int, currency: String, piece: Dictionary, form: MarketSellForm) -> void:
	if _busy:
		return
	_busy = true
	var token := _view_token
	var key := str(piece["id"])
	var index := int(piece["index"])
	var there: bool = await PlayerInventory.is_still_at(index, piece) if index >= 0 else PlayerInventory.count_free(key) >= quantity
	if not there:
		_busy = false
		if token == _view_token:
			show_view("sell", "Você não tem mais esse item na mochila.")
		return
	var answer: Dictionary = await ApiClient.market.sell(key, quantity, price, currency, index)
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
	var data: Dictionary = await _fetch(ApiClient.market.mine)
	if data.is_empty():
		return
	var listings: Array = data.get("listings", [])
	_add_note("%d de %d ofertas" % [listings.size(), int(ApiClient.market.rules.get("maxListings", 10))], 13, false)
	if listings.is_empty():
		_add_note("Você não tem ofertas no mercado.")
	for listing: Dictionary in listings:
		var card := _offer_card(listing, "O prazo venceu" if bool(listing.get("expired", false)) else "À venda")
		_add_button(card, "Retirar", "MarketCancel_%d" % int(listing.get("id", 0)), _take_back.bind(listing))
		_body.add_child(card)


func _take_back(listing: Dictionary) -> void:
	if not _fits_in_bag(listing):
		show_view("mine", "Libere espaço na mochila para retirar a oferta.")
		return
	_act(ApiClient.market.cancel.bind(int(listing.get("id", 0))), "mine", "A oferta saiu do mercado e o item voltou para a mochila.")
