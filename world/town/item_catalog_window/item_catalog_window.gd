class_name ItemCatalogWindow
extends TownWindow
## Every item of the game and where to get it, by name, kind and class.

var _list: PagedList
var _detail: Container
var _filter: ItemFilter
var _count: Label
var _selected := ""


func open_catalog() -> void:
	_selected = ""
	var shell: Dictionary = _hub.desk.open_modal("Catálogo de itens", "Tudo o que existe e onde conseguir", Vector2(580, 820))
	var body: VBoxContainer = shell["body"]
	_filter = ItemFilter.new(ItemDatabase.all_ids())
	_filter.changed.connect(_refresh)
	body.add_child(_filter)
	_count = PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, true)
	_count.name = "CatalogCount"
	body.add_child(_count)
	_list = PagedList.new("CatalogList")
	var layout := ListAndDetail.new(_list)
	_detail = layout.detail
	body.add_child(layout)
	_refresh()
	# An item opened meanwhile says the places now.
	if await ItemSources.refresh() and is_instance_valid(_detail):
		_show_detail()


func _refresh() -> void:
	var found := ItemDatabase.by_level(ItemDatabase.all_ids().filter(_filter.accepts))
	_count.text = PixelUI.count_text(found.size(), "item", "itens")
	_list.fill(found, _tile, "Nenhum item assim.", true)


func _tile(item_id: String) -> TapCard:
	return ItemCard.tile(item_id, 1, ItemCard.text_line("Nível %d" % int(ItemDatabase.get_item(item_id).get("level", 1))), item_id == _selected, _select.bind(item_id))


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
		var card := ItemCard.detail(_selected, 1, [], ItemSources.text(_selected))
		card.name = "ItemInfo"
		_detail.add_child(card)
