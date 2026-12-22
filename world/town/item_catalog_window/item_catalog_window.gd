class_name ItemCatalogWindow
extends TownWindow
## Every item of the game and where to get it: which shops sell it and which
## monsters and bosses drop it, as the server says.

## Cards built at a time; more come with the button at the end of the list.
const PAGE := 40

var _list: VBoxContainer
var _chips: HFlowContainer
var _count: Label
var _category := "all"
var _search := ""
var _shown := PAGE
## Item id -> [{stage, who}] and the same for bosses; empty until the server answers.
var _monsters := {}
var _bosses := {}
var _loading := false


func open_catalog() -> void:
	_category = "all"
	_search = ""
	_shown = PAGE
	var shell: Dictionary = _hub.open_modal("Catálogo de itens", "Tudo o que existe e onde conseguir", Vector2(580, 820))
	var body: VBoxContainer = shell["body"]
	body.add_child(PixelUI.make_search("Catalog", "Nome do item", _set_search))
	_chips = HFlowContainer.new()
	_chips.add_theme_constant_override("h_separation", 6)
	_chips.add_theme_constant_override("v_separation", 6)
	body.add_child(_chips)
	for key: String in ItemDatabase.CATEGORIES:
		var chip := Button.new()
		chip.name = "Catalog_%s" % key
		chip.text = ItemDatabase.CATEGORIES[key]
		chip.custom_minimum_size = Vector2(0, 40)
		chip.pressed.connect(_set_category.bind(key))
		_chips.add_child(chip)
	_count = PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, true)
	_count.name = "CatalogCount"
	body.add_child(_count)
	_list = _add_list(body, "CatalogList")
	_refresh()
	if _monsters.is_empty():
		_loading = true
		var answer: Dictionary = await ApiClient.stage_drops()
		_loading = false
		if answer.ok and answer.data is Dictionary:
			read_drops(answer.data)
			# A card opened meanwhile says the places now.
			if is_instance_valid(_list):
				_refresh()


## Turns the server's list of stages into one of items.
func read_drops(data: Dictionary) -> void:
	_loading = false
	_monsters = {}
	_bosses = {}
	for stage: Dictionary in data.get("stages", []):
		var title := BossRegistry.stage_title(str(stage.get("stageId", "")))
		for monster: Dictionary in stage.get("monsters", []):
			for item_id in monster.get("items", []):
				var places: Dictionary = _monsters.get_or_add(str(item_id), {})
				places.get_or_add(title, []).append(str(monster.get("name", "")))
		for item_id in stage.get("boss", []):
			_bosses.get_or_add(str(item_id), []).append(title)


## Where the item comes from, one place per line.
func sources_text(item_id: String) -> String:
	var lines: Array[String] = []
	var shops := ItemDatabase.sellers(item_id)
	if not shops.is_empty():
		lines.append("Loja: %s, por %d de ouro." % [", ".join(shops), int(ItemDatabase.get_item(item_id).get("price", 0))])
	var places: Dictionary = _monsters.get(item_id, {})
	for title: String in places:
		lines.append("%s: %s." % [title, ", ".join(places[title])])
	if _bosses.has(item_id):
		lines.append("Chefe de %s." % ", ".join(_bosses[item_id]))
	if _loading:
		lines.append("Procurando nas caçadas...")
	if lines.is_empty():
		return "Sem resposta do servidor sobre onde esse item cai." if _monsters.is_empty() else "Ainda não aparece em lojas nem caçadas."
	return "Onde conseguir:\n" + "\n".join(lines)


func _set_category(category: String) -> void:
	_category = category
	_shown = PAGE
	_refresh()


func _set_search(text: String) -> void:
	_search = text.strip_edges()
	_shown = PAGE
	_refresh()


func _show_more() -> void:
	_shown += PAGE
	_refresh()


## The items of this category and search, the lowest level first.
func _found() -> Array[String]:
	var found: Array[String] = []
	for item_id in ItemDatabase.all_ids():
		var matches := _search.is_empty() or str(ItemDatabase.get_item(item_id)["name"]).containsn(_search)
		if matches and (_category == "all" or ItemDatabase.category(item_id) == _category):
			found.append(item_id)
	found.sort_custom(func(a: String, b: String) -> bool:
		var first := _level(a)
		var second := _level(b)
		return first < second if first != second else ItemDatabase.get_item(a)["name"] < ItemDatabase.get_item(b)["name"])
	return found


func _refresh() -> void:
	if not is_instance_valid(_list):
		return
	for chip: Button in _chips.get_children():
		FantasySkin.apply_button(chip, "gold" if chip.name == "Catalog_%s" % _category else "navy", 16)
	var found := _found()
	_count.text = PixelUI.count_text(found.size(), "item", "itens")
	PixelUI.clear(_list)
	for item_id in found.slice(0, _shown):
		_list.add_child(_card(item_id))
	if found.is_empty():
		_show_only(_list, "Nenhum item com esse nome.")
	elif found.size() > _shown:
		var more := PixelUI.make_button("Mostrar mais %d" % mini(PAGE, found.size() - _shown), Vector2(0, 44))
		more.name = "CatalogMore"
		more.pressed.connect(_show_more)
		_list.add_child(more)


## The item's row; a tap opens its attributes and where to get it.
func _card(item_id: String) -> PanelContainer:
	var card: Array[PanelContainer] = []
	card.append(ItemCard.listing(item_id, 1, "", false, func() -> void: ItemInfo.toggle(card[0], item_id, sources_text(item_id))))
	card[0].name = "Item_%s" % item_id
	var level := PixelUI.make_label("Nível %d" % _level(item_id), 13, PixelUI.GOLD, false)
	level.autowrap_mode = TextServer.AUTOWRAP_OFF
	level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card[0].get_child(0).add_child(level)
	return card[0]


static func _level(item_id: String) -> int:
	return maxi(1, int(ItemDatabase.get_item(item_id).get("level", 1)))
