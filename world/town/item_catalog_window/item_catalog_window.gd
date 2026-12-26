class_name ItemCatalogWindow
extends TownWindow
## Every item of the game and where to get it, by name, kind and class. What the
## character doesn't want to carry is chosen here, to be sold at the end of the hunt.

var _list: PagedList
var _detail: Container
var _filter: ItemFilter
var _count: Label
var _selected := ""
var _only_sold := false
var _busy := false
var _sold_button: Button


func open_catalog() -> void:
	_selected = ""
	_only_sold = false
	var shell: Dictionary = _hub.desk.open_modal("Catálogo de itens", "Tudo o que existe e onde conseguir", Vector2(580, 820))
	var body: VBoxContainer = shell["body"]
	_filter = ItemFilter.new(ItemDatabase.all_ids())
	_filter.changed.connect(_refresh)
	body.add_child(_filter)
	_count = PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, true)
	_count.name = "CatalogCount"
	body.add_child(_count)
	_sold_button = PixelUI.make_button("", Vector2(0, 40))
	_sold_button.name = "OnlySold"
	_sold_button.pressed.connect(func() -> void:
		_only_sold = not _only_sold
		_refresh()
	)
	body.add_child(_sold_button)
	_list = PagedList.new("CatalogList")
	var layout := ListAndDetail.new(_list)
	_detail = layout.detail
	body.add_child(layout)
	_refresh()
	# An item opened meanwhile says the places now.
	if await ItemSources.refresh() and is_instance_valid(_detail):
		_show_detail()


func _refresh(from_start: bool = true) -> void:
	var found := ItemDatabase.by_level((ApiClient.loot_filter.ignored if _only_sold else ItemDatabase.all_ids()).filter(_filter.accepts))
	_sold_button.text = "Mostrar todos os itens" if _only_sold else "Ver os que vendo ao fim da caçada (%d)" % ApiClient.loot_filter.ignored.size()
	_count.text = PixelUI.count_text(found.size(), "item", "itens")
	_list.fill(found, _tile, "Nenhum item assim.", from_start)


func _tile(item_id: String) -> TapCard:
	return ItemCard.tile(item_id, 1, ItemCard.text_line(_line_text(item_id)), item_id == _selected, _select.bind(item_id))


func _line_text(item_id: String) -> String:
	var level := "Nível %d" % int(ItemDatabase.get_item(item_id).get("level", 1))
	return level + ", vende na hora" if ApiClient.loot_filter.ignored.has(item_id) else level


## Opens the attributes and where to get it; a second tap closes them.
func _select(item_id: String) -> void:
	_selected = "" if item_id == _selected else item_id
	for tile in _list.tiles.get_children():
		if tile is TapCard:
			ItemCard.mark(tile, tile.name == "Item_%s" % _selected)
	_show_detail()


func _show_detail() -> void:
	PixelUI.clear(_detail)
	if not _selected.is_empty():
		var card := ItemCard.detail(_selected, 1, _actions(_selected), ItemSources.text(_selected))
		card.name = "ItemInfo"
		_detail.add_child(card)


## Sell it at the end of the hunt, or carry it again; only what merchants buy.
func _actions(item_id: String) -> Array:
	var price := int(ItemDatabase.get_item(item_id).get("sell", 0))
	if price <= 0:
		return []
	var sold := ApiClient.loot_filter.ignored.has(item_id)
	return [{"label": "Voltar a guardar" if sold else "Vender ao fim da caçada (%d)" % price, "kind": "navy" if sold else "gold",
		"callback": _set_sold.bind(item_id, not sold)}]


func _set_sold(item_id: String, on: bool) -> void:
	if _busy:
		return
	_busy = true
	var answer: Dictionary = await ApiClient.loot_filter.set_ignored(item_id, on)
	_busy = false
	if not is_instance_valid(_detail):
		return
	if not answer.ok:
		Toasts.say(_hub, str(answer.error), PixelUI.ERROR_TEXT)
		return
	_refresh(false)
	_show_detail()
