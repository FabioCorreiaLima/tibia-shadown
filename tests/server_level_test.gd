extends SceneTree
## The level the server gives a character is the one the game shows, higher or lower.

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		print("FAIL: " + label)


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	var data: Node = root.get_node("SaveManager")
	data.replace_player_data({})
	data.ensure_class("knight")
	data.set_current_class("knight")
	data.set_class_stat("knight", "level", 2)
	data.set_class_stat("knight", "xp", 4)
	api.token = "teste"
	api.active_player = {"id": 99, "level": 1, "experience": 0}

	api.character.apply_level(5, 3)
	_check(int(data.get_class_stat("knight", "level", 0)) == 5, "server level 5 reaches the save")
	_check(int(data.get_class_stat("knight", "xp", -1)) == 3, "server experience reaches the save")
	_check(int(api.active_player.level) == 5, "active character remembers the level")

	data.set_class_stat("knight", "level", 8)
	data.set_class_stat("knight", "xp", 1)
	api.character.apply_level(6, 0)
	_check(int(data.get_class_stat("knight", "level", 0)) == 6, "the server's level replaces a higher one of the device")

	api.character.apply_level(0, 0)
	_check(int(api.active_player.level) == 6, "a broken level is ignored")
	api.active_player = {}
	api.token = ""
	data.replace_player_data({})
	await process_frame
	if _failures.is_empty():
		print("SERVER_LEVEL_TEST_PASSED")
		quit(0)
	else:
		quit(1)
