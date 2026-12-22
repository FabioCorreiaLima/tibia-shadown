extends CanvasLayer
## The market: buy from the merchant's stock or sell from the bag.  Items are
## listed as cards grouped by category; the selected one opens a detail card.

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _currency_label: Label
var _list: GridContainer
var _detail_holder: Container
var _tabs: HFlowContainer
var _category_buttons := {}
var _cards: Array[Control] = []
var _refresh_queued := false
## True while the server answers, so two taps don't buy or sell twice.
var _busy := false
var _mode := "buy"
var _category := "all"
var _selected_id := ""
var _selected_index := -1
## Which NPC is selling: "general", "smith", "magic", or "" for everything.
var merchant := ""
var _only_mine: CheckBox
var _only_level: CheckBox


func _ready() -> void:
	var shell := ModalShell.build(self, ItemDatabase.merchant_name(merchant) if not merchant.is_empty() else "Mercado", back_pressed.emit, Vector2.INF, " ")
	_currency_label = shell["subtitle"]
	PixelUI.put_icon_before("gold", _currency_label)
	var body: VBoxContainer = shell["body"]

	_build_tabs(body)
	_build_categories(body)
	_build_filters(body)
	_build_list_and_detail(body)

	PlayerInventory.changed.connect(_refresh_soon)
	_refresh()


func _build_tabs(body: VBoxContainer) -> void:
	_tabs = PixelUI.make_tabs([["buy", "Comprar"], ["sell", "Vender"]], _mode, "Tab", _set_mode)
	body.add_child(_tabs)


func _build_categories(body: VBoxContainer) -> void:
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	body.add_child(chips)
	for key in ItemDatabase.CATEGORIES:
		var chip := Button.new()
		chip.text = ItemDatabase.CATEGORIES[key]
		chip.name = "Cat_%s" % key
		chip.custom_minimum_size = Vector2(0, 40)
		FantasySkin.apply_button(chip, "navy", 16)
		chip.pressed.connect(_set_category.bind(key))
		chips.add_child(chip)
		_category_buttons[key] = chip


func _build_filters(body: VBoxContainer) -> void:
	var filters := HFlowContainer.new()
	filters.add_theme_constant_override("h_separation", 12)
	body.add_child(filters)
	_only_mine = _add_filter(filters, "OnlyMyVocation", "Só da minha vocação")
	_only_level = _add_filter(filters, "OnlyMyLevel", "Só do meu nível")


func _add_filter(filters: HFlowContainer, filter_name: String, text: String) -> CheckBox:
	var box := CheckBox.new()
	box.name = filter_name
	box.custom_minimum_size = Vector2(0, 40)
	box.text = text
	FantasySkin.apply_check_box(box)
	box.add_theme_font_size_override("font_size", 14)
	box.add_theme_color_override("font_color", PixelUI.LIGHT_TEXT)
	box.toggled.connect(func(_on: bool) -> void: _refresh())
	filters.add_child(box)
	return box


func _build_list_and_detail(body: VBoxContainer) -> void:
	_list = GridContainer.new()
	_list.add_theme_constant_override("h_separation", 8)
	_list.add_theme_constant_override("v_separation", 8)
	var layout := ListAndDetail.new(TouchScroll.new(0, _list))
	_detail_holder = layout.detail
	body.add_child(layout)


func _set_mode(mode: String) -> void:
	_mode = mode
	_selected_id = ""
	_selected_index = -1
	_refresh()


func _set_category(category: String) -> void:
	_category = category
	_refresh()


# ---------------------------------------------------------------- listing
func _entries() -> Array:
	return _stock_entries() if _mode == "buy" else _bag_entries()


func _stock_entries() -> Array:
	var stock := ItemDatabase.merchant_stock(merchant) if not merchant.is_empty() else ItemDatabase.all_stock()
	stock.sort_custom(_cheaper_level_first)
	var result := []
	for item_id in stock:
		if _in_category(item_id) and _passes_filters(item_id):
			result.append({"id": item_id, "qty": 1, "index": -1})
	return result


func _bag_entries() -> Array:
	var result := []
	for i in PlayerInventory.bag.size():
		var entry: Dictionary = PlayerInventory.bag[i]
		if _in_category(entry["id"]):
			result.append({"id": entry["id"], "qty": int(entry["qty"]), "index": i, "quality": ItemDatabase.quality_of(entry)})
	return result


## Lower level first; same level, the cheaper one.
func _cheaper_level_first(a: String, b: String) -> bool:
	var first := ItemDatabase.get_item(a)
	var second := ItemDatabase.get_item(b)
	if int(first.get("level", 1)) != int(second.get("level", 1)):
		return int(first.get("level", 1)) < int(second.get("level", 1))
	return int(first.get("price", 0)) < int(second.get("price", 0))


func _in_category(item_id: String) -> bool:
	return _category == "all" or ItemDatabase.category(item_id) == _category


func _passes_filters(item_id: String) -> bool:
	var problem := str(PlayerInventory.equip_problem(item_id)) if ItemDatabase.is_equipment(item_id) else ""
	if _only_mine.button_pressed and problem.begins_with("Só"):
		return false
	return not (_only_level.button_pressed and problem.begins_with("Requer"))


## A purchase changes the gold and then the bag; the list is drawn once.
func _refresh_soon() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	_currency_label.text = "Seu ouro: %d" % PlayerInventory.gold()
	for key in _category_buttons:
		FantasySkin.apply_button(_category_buttons[key], "gold" if key == _category else "navy", 16)
	if _mode == "sell" and _selected_index >= PlayerInventory.bag.size():
		_selected_index = -1
		_selected_id = ""
	_refresh_list()
	_refresh_detail()


func _refresh_list() -> void:
	PixelUI.clear(_list)
	_cards.clear()
	var entries := _entries()
	for entry in entries:
		var price := int(ItemDatabase.get_item(entry["id"]).get("price" if _mode == "buy" else "sell", 0))
		var card := ItemCard.listing(entry["id"], int(entry["qty"]), str(price), _is_selected(entry), _select.bind(entry["id"], int(entry["index"])), ItemDatabase.quality_of(entry))
		card.name = "Item_%s" % entry["id"]
		card.set_meta("entry", entry)
		_cards.append(card)
		_list.add_child(card)
	if entries.is_empty():
		var text := "Nada para vender nesta categoria." if _mode == "sell" else "Sem itens nesta categoria."
		_list.add_child(PixelUI.make_label(text, 14, PixelUI.MUTED_TEXT, true))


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
	for card in _cards:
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
	var error: String = await PlayerInventory.buy(item_id, merchant)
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

