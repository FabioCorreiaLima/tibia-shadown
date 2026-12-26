extends SceneTree
## The item filter: chosen in the catalogue, only for what merchants buy.
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/loot_filter_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: " + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _texts(node: Node) -> String:
	return "\n".join(node.find_children("*", "Label", true, false).map(func(l: Node) -> String: return str(l.get("text"))))


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	change_scene_to_file("res://world/town/hub_world.tscn")
	await _frames(6)
	api.town.apply({"lootFilter": {"ignored": ["faca"]}})
	var catalog: RefCounted = current_scene.windows.items
	catalog.open_catalog()
	await _frames(2)
	_check(catalog._sold_button.text.contains("(1)"), "counts what is sold: %s" % catalog._sold_button.text)
	catalog._select("faca")
	_check(_action(catalog).text == "Voltar a guardar", "what is sold can be kept again: %s" % _action(catalog).text)
	catalog._select("espada_cristalina")
	_check(_action(catalog).text.begins_with("Vender ao fim da caçada"), "what is kept can be sold")
	catalog._sold_button.pressed.emit()
	await _frames(2)
	_check(catalog._list.tiles.get_node_or_null("Item_faca") != null and catalog._count.text == "1 item", "shows only what is sold: %s" % catalog._count.text)
	api.loot_filter.apply({"ignored": []})
	catalog._refresh()
	_check(catalog._count.text == "0 itens", "and none after it is kept")
	if _failures == 0:
		print("LOOT_FILTER_TEST_PASSED")
	quit(mini(_failures, 1))


func _action(catalog: RefCounted) -> Button:
	var card: Node = catalog._detail.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())[0]
	return card.find_children("*", "Button", true, false).back() as Button
