extends SceneTree
## Checks that content from the server replaces items.json, is kept on the
## device, and that bad content is refused. Run:
## godot --headless --path . --audio-driver Dummy --script res://tests/content_service_test.gd

const TEST_CACHE := "user://content_test.json"
var _failed := false


func _initialize() -> void:
	_run()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error("CONTENT_TEST_FAILED: " + message)


func _run() -> void:
	await process_frame
	ItemDatabase.use_bundled_file()
	_check(ItemDatabase.content_version() == 0, "starts from the bundled file")
	_check(ItemDatabase.all_ids().size() == 331, "bundled file has 331 items (319 of the sheet + 6 potions and tools + 6 keys)")
	_check(ItemDatabase.max_durability("espada_basica") == 40, "common sword has 40 uses")
	_check(ItemDatabase.max_durability("potion_health") == 0, "potion never wears")

	var service: Node = root.get_node("ContentService")
	var versions: Array = []
	var on_update := func(v: int) -> void: versions.append(v)
	root.get_node("GameEvents").content_updated.connect(on_update)

	var content := {
		"version": 7,
		"items": {"blade": {"name": "Lâmina", "type": "sword", "slot": "weapon", "rarity": "rare", "level": 3, "vocations": [], "price": 10, "sell": 2, "desc": "", "attack": 9, "durability": 200}},
		"merchants": {"smith": {"name": "Ferreiro", "items": ["blade"]}},
	}
	_check(not service.apply({"version": 8, "items": {}, "merchants": {}}), "empty content refused")
	_check(not service.apply({"version": 8, "items": {"x": 1}}), "broken item refused")
	_check(ItemDatabase.has("espada_basica"), "refused content keeps the old items")

	_check(service.apply(content), "good content applied")
	_check(service.version == 7 and ItemDatabase.content_version() == 7, "version 7 in use")
	_check(ItemDatabase.all_ids() == ["blade"], "items come from the server")
	_check(ItemDatabase.merchant_stock("smith") == ["blade"], "merchant stock from the server")
	_check(ItemDatabase.max_durability("blade") == 200, "durability from the server")
	_check(versions == [7], "content_updated sent once")

	service.cache_path = TEST_CACHE
	service.save_cache(content)
	ItemDatabase.use_bundled_file()
	service.version = 0
	_check(service.load_cache(), "saved copy loads")
	_check(service.version == 7 and ItemDatabase.has("blade"), "saved copy in use")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CACHE))
	_check(not service.load_cache(), "no saved copy, nothing changes")
	ItemDatabase.use_bundled_file()
	service.cache_path = service.DEFAULT_CACHE_PATH
	print("CONTENT_TEST_FAILED" if _failed else "CONTENT_TEST_PASSED")
	quit(1 if _failed else 0)
