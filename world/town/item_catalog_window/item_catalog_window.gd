class_name ItemCatalogWindow
extends TownWindow
## Every item of the game and where to get it, by name, kind and class.

var _list: PagedList
var _filter: ItemFilter
var _count: Label
var _search := ""


func open_catalog() -> void:
	_search = ""
	var shell: Dictionary = _hub.open_modal("Catálogo de itens", "Tudo o que existe e onde conseguir", Vector2(580, 820))
	var body: VBoxContainer = shell["body"]
	body.add_child(PixelUI.make_search("Catalog", "Nome do item", _set_search))
	_filter = ItemFilter.new(ItemDatabase.all_ids())
	_filter.changed.connect(_refresh)
	body.add_child(_filter)
	_count = PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, true)
	_count.name = "CatalogCount"
	body.add_child(_count)
	_list = PagedList.new("CatalogList")
	body.add_child(_list)
	_refresh()
	# A card opened meanwhile says the places now.
	if await ItemSources.refresh() and is_instance_valid(_list):
		_refresh(false)


func _set_search(text: String) -> void:
	_search = text.strip_edges()
	_refresh()


func _refresh(from_start := true) -> void:
	var found := ItemDatabase.by_level(ItemDatabase.all_ids().filter(_matches))
	_count.text = PixelUI.count_text(found.size(), "item", "itens")
	_list.fill(found, _card, "Nenhum item assim.", from_start)


func _matches(item_id: String) -> bool:
	return _filter.accepts(item_id) and (_search.is_empty() or str(ItemDatabase.get_item(item_id)["name"]).containsn(_search))


## The item's row; a tap opens its attributes and where to get it.
func _card(item_id: String) -> PanelContainer:
	var card: Array[PanelContainer] = []
	card.append(ItemCard.listing(item_id, 1, "", false, func() -> void: ItemInfo.toggle(card[0], item_id, ItemSources.text(item_id))))
	card[0].name = "Item_%s" % item_id
	return card[0]
