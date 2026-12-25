extends SceneTree
## The catalogue lists every item, finds them by name and says where each comes from.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/item_catalog_test.gd
## Prints "ITEM_CATALOG_TEST_PASSED" and exits 0 on success.

const DROPS := {"stages": [
	{"stageId": "dark_forest", "monsters": [{"name": "Esqueleto", "items": ["faca"]}, {"name": "Orc", "items": ["faca"]}], "boss": ["espada_cristalina"]},
]}

const PAGE := 40

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Nobody listens on this port, so the game finds no server.
	root.get_node("ApiClient").base_url = "http://127.0.0.1:9"
	change_scene_to_file("res://world/town/hub_world.tscn")
	for i in 6:
		await process_frame
	var catalog: RefCounted = current_scene.windows.items
	catalog.open_catalog()
	await process_frame
	var list: Container = catalog._list.tiles
	_check(catalog._count.text == "%d itens" % ItemDatabase.all_ids().size(), "every item is counted: %s" % catalog._count.text)
	_check(list.get_child_count() == PAGE, "one page and the button for more")
	(catalog._list.find_child("ShowMore", true, false) as Button).pressed.emit()
	_check(list.get_child_count() == PAGE * 2, "the button brings another page")

	var torch := ItemDatabase.icon("tocha_acesa") as AnimatedTexture
	_check(torch != null and torch.frames > 1 and torch.get_width() == 64, "the flame of the torch moves")
	_check(torch == ItemDatabase.icon("tocha_acesa"), "every place shares the same moving icon")
	for id: String in JSON.parse_string(FileAccess.get_file_as_string("res://items/data/moving_icons.json")):
		var moving := ItemDatabase.icon(id) as AnimatedTexture
		_check(moving != null and moving.frames > 1 and moving.get_width() == 64, "%s has its moving pictures" % id)
	_check(not ItemDatabase.icon("faca") is AnimatedTexture, "the other icons stay still")

	var sources: GDScript = load("res://items/item_sources.gd")
	sources.apply(DROPS)
	_check(sources.text("faca").contains("Loja: Ferreiro, por 25 de ouro.\nFloresta Sombria: Esqueleto, Orc."), "shops and monsters: %s" % sources.text("faca"))
	_check(sources.text("espada_cristalina") == "Onde conseguir:\nChefe de Floresta Sombria.", "the boss: %s" % sources.text("espada_cristalina"))

	catalog._filter.choose("", "", "CRISTALINA")
	var card := list.get_node("Item_espada_cristalina") as Control
	_check(card != null, "found by name, in any case")
	if card != null:
		card.emit_signal("tapped")
		_check(catalog._detail.has_node("ItemInfo"), "a tap opens the item")
		card.emit_signal("tapped")
		_check(not catalog._detail.has_node("ItemInfo"), "another tap closes it")
	catalog._filter.choose("key")
	_check(list.get_child_count() == 6, "the 6 keys")
	catalog._filter.choose("sword", "druid")
	_check(catalog._count.text == "0 itens", "no sword for a druid: %s" % catalog._count.text)
	await _check_market()
	for failure in _failures:
		printerr("ITEM_CATALOG_TEST_FAILED: ", failure)
	if _failures.is_empty():
		print("ITEM_CATALOG_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


## The market shows the whole game: what is sold with its price, the rest with
## where it drops. The other shops show only what they sell.
func _check_market() -> void:
	for merchant: String in ["general", "smith"]:
		var shop: Node = load("res://ui/scenes/shop_screen.tscn").instantiate()
		shop.merchant = merchant
		root.add_child(shop)
		await process_frame
		var expected := ItemDatabase.all_ids().size() if merchant == "general" else ItemDatabase.merchant_stock(merchant).size()
		_check(shop._entries().size() == expected, "%s shows %d items" % [merchant, shop._entries().size()])
		if merchant == "general":
			await _check_filters(shop)
		shop.queue_free()
		await process_frame


func _check_filters(shop: Node) -> void:
	shop._select("espada_cristalina", -1)
	_check(shop.find_child("BuyButton", true, false) == null, "what only drops can't be bought")
	shop._select("faca", -1)
	_check(shop.find_child("BuyButton", true, false) != null, "what the smith sells is bought here too")
	shop._filter.choose("", "paladin")
	_check(shop._entries().all(func(e: Dictionary) -> bool: return ItemDatabase.is_worn_by(e["id"], "paladin")), "only what a paladin wears")
	shop._filter.choose("wand", "knight")
	await process_frame
	var note: Control = shop._list.find_child("EmptyText", true, false)
	_check(note is Label and note.size.x > 200.0 and note.size.y < 60.0, "an empty list says so in one line")


func _check(ok: bool, text: String) -> void:
	if not ok:
		_failures.append(text)
