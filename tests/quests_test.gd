extends SceneTree
## The missions window: the chapter being played, its prize and the next ones.
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/quests_test.gd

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


func _chapter(key: String, level: int, kind: String, target: String, target_name: String, amount: int) -> Dictionary:
	return {"key": key, "title": "Título de " + key, "description": "Conto de " + key, "requiredLevel": level, "kind": kind, "target": target,
		"targetName": target_name, "amount": amount, "reward": {"gold": 110, "experience": 20, "training": 17, "items": [{"id": "potion_health", "qty": 3}]}}


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	change_scene_to_file("res://world/town/hub_world.tscn")
	await _frames(6)
	var level: int = root.get_node("PlayerInventory").player_level()
	var story := [_chapter("a", 1, "kills", "skeleton", "Esqueleto", 60), _chapter("b", 1, "clear", "dark_forest", "Floresta Sombria", 1),
		_chapter("c", level + 1, "danger", "dark_forest", "Floresta Sombria", 2)]
	var quests: RefCounted = api.quests
	quests.apply({"done": 0, "progress": 59, "chapters": story})
	var window: RefCounted = current_scene.windows.quests
	window.open_quests()
	await _frames(2)
	var card: Node = window._list.get_node("CurrentQuest")
	_check(_texts(card).contains("Derrote 60: Esqueleto") and _texts(card).contains("59 de 60"), "what it asks and how far: %s" % _texts(card))
	_check(_claim(window).disabled, "59 are not enough")
	_check(window._list.get_node_or_null("Quest_b") != null and _texts(window._list).contains("Próximos capítulos"), "the next ones show")
	_check(not _texts(window._list).contains("Conto de b"), "without telling the story")
	quests.apply({"done": 0, "progress": 60, "chapters": story})
	window._refresh()
	_check(not _claim(window).disabled, "60 are")

	quests.apply({"done": 1, "progress": 0, "chapters": story})
	window._refresh()
	_check(_texts(window._list.get_node("CurrentQuest")).contains("Vença Floresta Sombria") and _texts(window._list).contains("Conto de a"), "the done one can be read again")
	quests.apply({"done": 2, "progress": 2, "chapters": story})
	window._refresh()
	card = window._list.get_node("CurrentQuest")
	_check(_texts(card).contains("no perigo 2") and _texts(card).contains("Pede nível %d." % (level + 1)) and _claim(window).disabled, "the level is asked too")
	quests.apply({"done": 3, "progress": 0, "chapters": story})
	window._refresh()
	_check(_texts(window._list).contains("Você terminou a história") and window._list.get_node_or_null("CurrentQuest") == null, "and it has an end")
	if _failures == 0:
		print("QUESTS_TEST_PASSED")
	quit(mini(_failures, 1))


func _claim(window: RefCounted) -> Button:
	return window._list.find_child("ClaimQuest", true, false) as Button
