extends CanvasLayer
## A merchant's shop: buy from the stock or sell from the bag, by kind of item and
## class; the selected item opens a detail card. The town's market also shows
## what no merchant sells, saying where it drops.

signal back_pressed

## The merchant that sells what any other sells.
const MARKET := "general"
const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _currency_label: Label
var _list: PagedList
var _detail_holder: Container
var _tabs: HFlowContainer
var _refresh_queued := false
## True while the server answers, so two taps don't buy or sell twice.
var _busy := false
var _mode := "buy"
var _selected_id := ""
var _selected_index := -1
## Which NPC is selling: "general", "smith", "magic", "alchemy".
var merchant := MARKET
var _filter: ItemFilter
var _only_level: CheckBox
var _only_sold: CheckBox


func _ready() -> void:
	var shell := ModalShell.build(self, ItemDatabase.merchant_name(merchant), back_pressed.emit, Vector2.INF, " ")
	_currency_label = shell["subtitle"]
	PixelUI.put_icon_before("gold", _currency_label)
	var body: VBoxContainer = shell["body"]

	_build_tabs(body)
	_build_filters(body)
	_build_list_and_detail(body)

	PlayerInventory.changed.connect(_refresh_soon)
	_refresh()
	# A card opened meanwhile says where the item drops now.
	if merchant == MARKET and await ItemSources.refresh() and is_inside_tree():
		_refresh_detail()


func _build_tabs(body: VBoxContainer) -> void:
	_tabs = PixelUI.make_tabs([["buy", "Comprar"], ["sell", "Vender"]], _mode, "Tab", _set_mode)
	body.add_child(_tabs)


func _build_filters(body: VBoxContainer) -> void:
	_filter = ItemFilter.new(_stock())
	_filter.changed.connect(_refresh.bind(true))
	body.add_child(_filter)
	var boxes := HFlowContainer.new()
	boxes.add_theme_constant_override("h_separation", 12)
	body.add_child(boxes)
	_only_level = _add_filter(boxes, "OnlyMyLevel", "Só do meu nível")
	_only_sold = _add_filter(boxes, "OnlySold", "Só à venda")
	_only_sold.visible = merchant == MARKET


func _add_filter(filters: HFlowContainer, filter_name: String, text: String) -> CheckBox:
	var box := CheckBox.new()
	box.name = filter_name
	box.custom_minimum_size = Vector2(0, 40)
	box.text = text
	FantasySkin.apply_check_box(box)
	box.add_theme_font_size_override("font_size", 14)
	box.add_theme_color_override("font_color", PixelUI.LIGHT_TEXT)
	box.toggled.connect(func(_on: bool) -> void: _refresh(true))
	filters.add_child(box)
	return box


func _build_list_and_detail(body: VBoxContainer) -> void:
	_list = PagedList.new("ShopList")
	var layout := ListAndDetail.new(_list)
	_detail_holder = layout.detail
	body.add_child(layout)


func _set_mode(mode: String) -> void:
	_mode = mode
	_selected_id = ""
	_selected_index = -1
	_filter.choose("")


# ---------------------------------------------------------------- listing
func _entries() -> Array:
	return _stock_entries() if _mode == "buy" else _bag_entries()


func _stock_entries() -> Array:
	return ItemDatabase.by_level(_stock().filter(_passes_filters)).map(func(item_id: String) -> Dictionary:
		return {"id": item_id, "qty": 1, "index": -1})


## What this merchant shows; the market shows every item of the game.
func _stock() -> Array[String]:
	return ItemDatabase.all_ids() if merchant == MARKET else ItemDatabase.merchant_stock(merchant)


func _is_sold(item_id: String) -> bool:
	return merchant != MARKET or not ItemDatabase.sellers(item_id).is_empty()


func _bag_entries() -> Array:
	var result := []
	for i in PlayerInventory.bag.size():
		var entry: Dictionary = PlayerInventory.bag[i]
		if _filter.accepts(entry["id"]):
			result.append({"id": entry["id"], "qty": int(entry["qty"]), "index": i, "quality": ItemDatabase.quality_of(entry)})
	return result


func _passes_filters(item_id: String) -> bool:
	if not _filter.accepts(item_id) or (_only_sold.button_pressed and not _is_sold(item_id)):
		return false
	return not _only_level.button_pressed or int(ItemDatabase.get_item(item_id).get("level", 1)) <= PlayerInventory.player_level()


## A purchase changes the gold and then the bag; the list is drawn once.
func _refresh_soon() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_refresh.call_deferred()


## Goes back to the start of the list when what it shows is another thing.
func _refresh(from_start := false) -> void:
	_refresh_queued = false
	_currency_label.text = "Seu ouro: %d" % PlayerInventory.gold()
	PixelUI.mark_tab(_tabs, _mode)
	for box: CheckBox in [_only_level, _only_sold]:
		(box.get_parent() as Control).visible = _mode == "buy"
	if _mode == "sell" and _selected_index >= PlayerInventory.bag.size():
		_selected_index = -1
		_selected_id = ""
	_list.fill(_entries(), _card, "Nada para vender aqui." if _mode == "sell" else "Nenhum item com esses filtros.", from_start)
	_refresh_detail()


func _card(entry: Dictionary) -> PanelContainer:
	var item_id: String = entry["id"]
	var sold := _mode == "sell" or _is_sold(item_id)
	var price := str(int(ItemDatabase.get_item(item_id).get("price" if _mode == "buy" else "sell", 0))) if sold else ""
	var card := ItemCard.listing(item_id, int(entry["qty"]), price, _is_selected(entry), _select.bind(item_id, int(entry["index"])), ItemDatabase.quality_of(entry))
	card.name = "Item_%s" % item_id
	card.set_meta("entry", entry)
	if not sold:
		ItemCard.add_tag(card, "Só cai")
	return card


func _is_selected(entry: Dictionary) -> bool:
	return entry["id"] == _selected_id if _mode == "buy" else int(entry["index"]) == _selected_index


func _refresh_detail() -> void:
	PixelUI.clear(_detail_holder)
	if _selected_id.is_empty():
		_detail_holder.add_child(ItemCard.hint("Escolha um item para ver os atributos e o preço." if _mode == "buy" else "Escolha um item da sua bolsa para vender."))
	elif _mode == "buy":
		_detail_holder.add_child(_buying_card())
	else:
		_detail_holder.add_child(_selling_card())


func _buying_card() -> PanelContainer:
	if not _is_sold(_selected_id):
		return ItemCard.detail(_selected_id, 1, [], ItemSources.text(_selected_id))
	var price := int(ItemDatabase.get_item(_selected_id).get("price", 0))
	var owned := PlayerInventory.count_of(_selected_id)
	var action := {
		"label": "Comprar por %d" % price, "kind": "green", "name": "BuyButton", "price_icon": "gold",
		"callback": _buy.bind(_selected_id), "disabled": _busy or PlayerInventory.gold() < price,
	}
	return ItemCard.detail(_selected_id, 1, [action], "Você tem %d na bolsa." % owned if owned > 0 else "")


func _selling_card() -> PanelContainer:
	var entry: Dictionary = PlayerInventory.bag[_selected_index]
	var locked := PlayerInventory.is_locked(entry)
	var action := {
		"label": "Vender por %d" % int(ItemDatabase.get_item(_selected_id).get("sell", 0)), "kind": "gold", "name": "SellButton",
		"price_icon": "gold", "callback": _sell.bind(_selected_index), "disabled": _busy or locked,
	}
	return ItemCard.detail(_selected_id, int(entry["qty"]), [action], "Travado: destrave na mochila para vender." if locked else "", ItemDatabase.quality_of(entry))


func _select(item_id: String, index: int) -> void:
	# A second tap on the same item closes its card.
	var again := item_id == _selected_id and index == _selected_index
	_selected_id = "" if again else item_id
	_selected_index = -1 if again else index
	for card in _list.content.get_children().filter(func(row: Node) -> bool: return row.has_meta("entry")):
		ItemCard.mark(card, _is_selected(card.get_meta("entry")))
	_refresh_detail()


func _set_busy(on: bool) -> void:
	_busy = on
	if is_inside_tree():
		_refresh_detail()


func _buy(item_id: String) -> void:
	if _busy:
		return
	_set_busy(true)
	var error: String = await PlayerInventory.buy(item_id, "" if merchant == MARKET else merchant)
	_set_busy(false)
	if not is_inside_tree():
		return
	if error.is_empty():
		Toasts.say(self, "Comprou: %s" % ItemDatabase.get_item(item_id)["name"], PixelUI.GREEN)
	else:
		Toasts.say(self, error, PixelUI.ERROR_TEXT)
	_refresh()


func _sell(index: int) -> void:
	if _busy or index < 0 or index >= PlayerInventory.bag.size():
		return
	var item_name := str(ItemDatabase.get_item(PlayerInventory.bag[index]["id"])["name"])
	_set_busy(true)
	var value: int = await PlayerInventory.sell_at(index)
	_busy = false
	if not is_inside_tree():
		return
	if value <= 0 and not PlayerInventory.last_sale_error.is_empty():
		Toasts.say(self, PlayerInventory.last_sale_error, PixelUI.ERROR_TEXT)
	else:
		Toasts.say(self, "Vendeu %s por %d de ouro" % [item_name, value], PixelUI.GOLD)
	if index >= PlayerInventory.bag.size() or PlayerInventory.bag[index]["id"] != _selected_id:
		_selected_id = ""
		_selected_index = -1
	_refresh()
