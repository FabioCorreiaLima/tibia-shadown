extends CanvasLayer
## The market: buy from the merchant's stock or sell from the bag.  Items are
## listed as cards grouped by category; the selected one opens a detail card.

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const WIDE_LAYOUT := 700.0

var _currency_label: Label = null
var _layout: BoxContainer
var _list: GridContainer
var _detail_holder: VBoxContainer
var _tab_buttons := {}
var _category_buttons := {}
var _mode := "buy"
var _category := "all"
var _selected_id := ""
var _selected_index := -1
var _panel: Control
## Which NPC is selling: "general", "smith", "magic", or "" for everything.
var merchant := ""
var _only_mine: CheckBox
var _only_level: CheckBox


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(self, ItemDatabase.merchant_name(merchant) if not merchant.is_empty() else "Mercado", _on_back, Vector2.INF, " ")
	_currency_label = shell["subtitle"]
	PixelUI.put_icon_before("gold", _currency_label)
	_panel = shell["panel"]
	var body: VBoxContainer = shell["body"]

	_build_tabs(body)
	_build_categories(body)
	_build_filters(body)
	_build_list_and_detail(body)

	PlayerInventory.changed.connect(_refresh)
	tree_exiting.connect(func() -> void:
		if PlayerInventory.changed.is_connected(_refresh):
			PlayerInventory.changed.disconnect(_refresh)
	)
	_panel.resized.connect(_apply_layout)
	_apply_layout()
	_refresh()


func _build_tabs(body: VBoxContainer) -> void:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	body.add_child(tabs)
	for pair in [["buy", "Comprar"], ["sell", "Vender"]]:
		var tab := PixelUI.make_button(pair[1], Vector2(0, 42))
		tab.name = "Tab_%s" % pair[0]
		tab.pressed.connect(_set_mode.bind(pair[0]))
		tabs.add_child(tab)
		_tab_buttons[pair[0]] = tab


func _build_categories(body: VBoxContainer) -> void:
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	body.add_child(chips)
	for key in ItemDatabase.CATEGORIES:
		var chip := Button.new()
		chip.text = ItemDatabase.CATEGORIES[key]
		chip.name = "Cat_%s" % key
		chip.custom_minimum_size = Vector2(0, 36)
		FantasySkin.apply_button(chip, "navy", 13)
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
	box.text = text
	FantasySkin.apply_check_box(box)
	box.add_theme_font_size_override("font_size", 14)
	box.add_theme_color_override("font_color", PixelUI.LIGHT_TEXT)
	box.toggled.connect(func(_on: bool) -> void: _refresh())
	filters.add_child(box)
	return box


## The list and the chosen item: one over the other on phones, side by side
## on wide screens (see _apply_layout).
func _build_list_and_detail(body: VBoxContainer) -> void:
	_layout = BoxContainer.new()
	_layout.vertical = true
	_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_theme_constant_override("separation", 10)
	body.add_child(_layout)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_layout.add_child(scroll)
	_list = GridContainer.new()
	_list.columns = 1
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("h_separation", 8)
	_list.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_list)

	_detail_holder = VBoxContainer.new()
	_detail_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout.add_child(_detail_holder)


func _currency() -> int:
	return PlayerInventory.gold()


func _refresh_currency() -> void:
	if _currency_label != null:
		_currency_label.text = "Seu ouro: %d" % _currency()


func _apply_layout() -> void:
	var wide := _panel.size.x >= WIDE_LAYOUT
	_layout.vertical = not wide
	_detail_holder.custom_minimum_size = Vector2(330 if wide else 0, 0)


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
			result.append({"id": entry["id"], "qty": int(entry["qty"]), "index": i})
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


func _refresh() -> void:
	_refresh_currency()
	for key in _tab_buttons:
		FantasySkin.apply_button(_tab_buttons[key], "gold" if key == _mode else "red", 16)
	for key in _category_buttons:
		FantasySkin.apply_button(_category_buttons[key], "gold" if key == _category else "navy", 13)
	for child in _list.get_children():
		child.queue_free()
	var entries := _entries()
	if _mode == "sell" and _selected_index >= PlayerInventory.bag.size():
		_selected_index = -1
		_selected_id = ""
	for entry in entries:
		var item := ItemDatabase.get_item(entry["id"])
		var price := int(item.get("price" if _mode == "buy" else "sell", 0))
		var selected: bool = entry["id"] == _selected_id if _mode == "buy" else int(entry["index"]) == _selected_index
		var card := ItemCard.listing(entry["id"], int(entry["qty"]), str(price), selected, _select.bind(entry["id"], int(entry["index"])))
		card.name = "Item_%s" % entry["id"]
		_list.add_child(card)
	if entries.is_empty():
		_list.add_child(PixelUI.make_label(
			"Nada para vender nesta categoria." if _mode == "sell" else "Sem itens nesta categoria.",
			14, PixelUI.MUTED_TEXT, true
		))
	_refresh_detail()


func _refresh_detail() -> void:
	for child in _detail_holder.get_children():
		child.queue_free()
	if _selected_id.is_empty():
		var hint := PanelContainer.new()
		hint.add_theme_stylebox_override("panel", FantasySkin.card_style(true))
		hint.add_child(PixelUI.make_label(
			"Escolha um item para ver os atributos e o preço." if _mode == "buy" else "Escolha um item da sua bolsa para vender.",
			14, PixelUI.MUTED_TEXT, true
		))
		_detail_holder.add_child(hint)
		return
	var item := ItemDatabase.get_item(_selected_id)
	var actions := []
	var note := ""
	if _mode == "buy":
		var price := int(item.get("price", 0))
		var owned := PlayerInventory.count_of(_selected_id)
		if owned > 0:
			note = "Você tem %d na bolsa." % owned
		actions.append({
			"label": "Comprar por %d" % price, "kind": "green", "name": "BuyButton", "price_icon": "gold",
			"callback": _buy.bind(_selected_id), "disabled": _currency() < price,
		})
	else:
		var value := int(item.get("sell", 0))
		actions.append({
			"label": "Vender por %d" % value, "kind": "gold", "name": "SellButton", "price_icon": "gold",
			"callback": _sell.bind(_selected_index),
		})
	var qty := 1
	if _mode == "sell" and _selected_index >= 0 and _selected_index < PlayerInventory.bag.size():
		qty = int(PlayerInventory.bag[_selected_index]["qty"])
	_detail_holder.add_child(ItemCard.detail(_selected_id, qty, actions, note))


func _select(item_id: String, index: int) -> void:
	_selected_id = item_id
	_selected_index = index
	_refresh()


func _buy(item_id: String) -> void:
	var error: String = await PlayerInventory.buy(item_id, merchant)
	if not is_inside_tree():
		return
	if error.is_empty():
		PixelUI.show_toast(self, "Comprou: %s" % ItemDatabase.get_item(item_id)["name"], PixelUI.GREEN)
	else:
		PixelUI.show_toast(self, error, PixelUI.RED)
	_refresh()


func _sell(index: int) -> void:
	if index < 0 or index >= PlayerInventory.bag.size():
		return
	var item_name := str(ItemDatabase.get_item(PlayerInventory.bag[index]["id"])["name"])
	var value: int = await PlayerInventory.sell_at(index)
	if not is_inside_tree():
		return
	if value <= 0 and not PlayerInventory.last_sale_error.is_empty():
		PixelUI.show_toast(self, PlayerInventory.last_sale_error, PixelUI.RED)
	else:
		PixelUI.show_toast(self, "Vendeu %s por %d de ouro" % [item_name, value], PixelUI.GOLD)
	if index >= PlayerInventory.bag.size() or PlayerInventory.bag[index]["id"] != _selected_id:
		_selected_id = ""
		_selected_index = -1
	_refresh()


func _on_back() -> void:
	back_pressed.emit()
