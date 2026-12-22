extends SceneTree
## The catalogue lists every item, finds them by name and says where each comes from.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/item_catalog_test.gd
## Prints "ITEM_CATALOG_TEST_PASSED" and exits 0 on success.

const DROPS := {"stages": [
	{"stageId": "dark_forest", "monsters": [{"name": "Esqueleto", "items": ["faca"]}, {"name": "Orc", "items": ["faca"]}], "boss": ["espada_cristalina"]},
]}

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
	_check(catalog._count.text == "%d itens" % ItemDatabase.all_ids().size(), "every item is counted: %s" % catalog._count.text)
	_check(catalog._list.get_child_count() == catalog.PAGE + 1, "one page and the button for more")
	(catalog._list.get_child(-1) as Button).pressed.emit()
	_check(catalog._list.get_child_count() == catalog.PAGE * 2 + 1, "the button brings another page")

	catalog.read_drops(DROPS)
	_check(catalog.sources_text("faca").contains("Loja: Ferreiro, por 25 de ouro.\nFloresta Sombria: Esqueleto, Orc."), "shops and monsters: %s" % catalog.sources_text("faca"))
	_check(catalog.sources_text("espada_cristalina") == "Onde conseguir:\nChefe de Floresta Sombria.", "the boss: %s" % catalog.sources_text("espada_cristalina"))

	catalog._set_search("CRISTALINA")
	var card := catalog._list.get_node("Item_espada_cristalina") as Control
	_check(card != null, "found by name, in any case")
	if card != null:
		card.emit_signal("tapped")
		_check(catalog._list.has_node("ItemInfo"), "a tap opens the item")
		card.emit_signal("tapped")
		_check(not catalog._list.has_node("ItemInfo"), "another tap closes it")
	catalog._set_category("material")
	catalog._set_search("")
	_check(catalog._list.get_child_count() == 32, "the 29 materials and the 3 keys")
	for failure in _failures:
		printerr("ITEM_CATALOG_TEST_FAILED: ", failure)
	if _failures.is_empty():
		print("ITEM_CATALOG_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


func _check(ok: bool, text: String) -> void:
	if not ok:
		_failures.append(text)
