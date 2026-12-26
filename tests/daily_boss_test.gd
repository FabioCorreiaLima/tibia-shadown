extends SceneTree
## Today's boss shows in the town and marks its stage in the portal.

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
	await process_frame
	var api: Node = root.get_node("ApiClient")
	_check(api.daily.boss_stage_id() == "", "no boss before the server answers")
	var boss := {"day": "2026-12-18", "bonusGold": 100, "claimed": false, "stage": {"id": "dark_forest", "title": "Floresta Sombria", "levelRequired": 1}}
	api.daily.apply_boss(boss)
	_check(api.daily.boss_stage_id() == "dark_forest", "today's boss stage is known")

	var err := change_scene_to_file(TOWN)
	_check(err == OK, "town opens")
	await _frames(6)
	var town := current_scene
	api.daily.apply_boss(boss)
	var label: Label = town.get_node("TownHud").find_child("DailyBossLabel", true, false)
	_check(label != null and label.visible and label.text == "Chefe do dia: Floresta Sombria, +100 de ouro", "town shows the boss, got %s" % (label.text if label != null else "<none>"))
	town.windows.portal.open_portal()
	await _frames(3)
	var card: Node = town.find_child("Stage_dark_forest", true, false)
	var marked := false
	if card != null:
		for node in card.find_children("*", "Label", true, false):
			if (node as Label).text == "Floresta Sombria (chefe do dia)":
				marked = true
	_check(marked, "portal marks the boss stage")
	var claimed := boss.duplicate(true)
	claimed["claimed"] = true
	api.daily.apply_boss(claimed)
	_check(label != null and label.text == "Chefe do dia: Floresta Sombria (bônus recebido)", "claimed bonus is shown")
	_check(api.daily.boss_stage_id() == "", "a paid boss no longer marks the stage")
	api.daily.apply_boss({})
	await _frames(2)
	if _failures.is_empty():
		print("DAILY_BOSS_TEST_PASSED")
		quit(0)
	else:
		quit(1)
