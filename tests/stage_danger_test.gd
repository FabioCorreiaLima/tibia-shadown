extends SceneTree
## Danger levels: the portal offers the levels the server opened, and the run
## makes monsters tougher and experience worth more.
##
## Prints "STAGE_DANGER_TEST_PASSED" and exits 0 on success.

const TOWN := "res://world/town/hub_world.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		print("FAIL: " + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var err := change_scene_to_file(TOWN)
	_check(err == OK, "town opens")
	await _frames(6)
	var api: Node = root.get_node("ApiClient")
	_check(api.danger.current == 0, "town starts at normal danger")
	_check(is_equal_approx(api.danger.health_multiplier(), 1.0), "normal danger keeps monsters as they are")
	api.danger.apply({
		"rules": {"maxLevel": 5, "winsToOpen": 8, "monsterHealthPerLevel": 0.3, "monsterDamagePerLevel": 0.15, "experiencePerLevel": 0.25, "gemsPerLevel": 2},
		"items": [{"stageId": "dark_forest", "bestCleared": 1, "wins": 9, "unlocked": 2}, {"stageId": "poison_swamp", "bestCleared": -1, "wins": 0, "unlocked": 0}],
	})
	_check(api.danger.unlocked_for("dark_forest") == 2 and api.danger.unlocked_for("poison_swamp") == 0, "unlocked levels stored")
	var town := current_scene
	town.windows.portal.open_portal()
	await _frames(2)
	var forest := root.find_child("Stage_dark_forest", true, false)
	var danger: Button = forest.find_child("Danger", true, false) if forest != null else null
	_check(danger != null and danger.text == "Perigo: normal", "forest offers danger, starting at normal")
	if danger != null:
		danger.pressed.emit()
		_check(danger.text.begins_with("Perigo 1:"), "one press goes to danger 1, got %s" % danger.text)
		danger.pressed.emit()
		danger.pressed.emit()
		_check(danger.text == "Perigo: normal", "past the last open level it wraps to normal")
	var swamp := root.find_child("Stage_poison_swamp", true, false)
	_check(swamp == null or swamp.find_child("Danger", true, false) == null, "no danger button where none is open")

	api.danger.apply({"items": [{"stageId": "dark_forest", "bestCleared": 0, "wins": 3, "unlocked": 0}]})
	var forest_entry: Dictionary = load("res://world/stages/stage_registry.gd").all().filter(func(s: Dictionary) -> bool: return s["id"] == "dark_forest")[0]
	var card: Control = town.windows.portal._stage_texts(forest_entry)
	var progress := card.find_child("DangerProgress", true, false) as Label
	_check(progress != null and progress.text.ends_with("3/8"), "a closed danger shows the wins that count: %s" % (progress.text if progress != null else "nothing"))
	card.free()

	api.danger.current = 2
	_check(is_equal_approx(api.danger.health_multiplier(), 1.6), "danger 2 gives monsters +60% health")
	_check(is_equal_approx(api.danger.experience_multiplier(), 1.5), "danger 2 gives +50% experience")
	api.danger.current = 0
	if _failures.is_empty():
		print("STAGE_DANGER_TEST_PASSED")
		quit(0)
	else:
		quit(1)
