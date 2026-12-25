extends SceneTree
## Stamina: the points count on with the clock, and the town shows them and the
## price of each adventure.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/stamina_test.gd
## Prints "STAMINA_TEST_PASSED" and exits 0 on success.

const TOWN := "res://world/town/hub_world.tscn"
const COSTS := {"stage": 5, "training": 10, "raidBoss": 10}

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		printerr("STAMINA_TEST_FAILED: ", label)


## What the server says of a character with this many points.
func _view(current: int, next_in: int) -> Dictionary:
	return {"current": current, "max": 30, "secondsPerPoint": 600, "nextIn": next_in, "costs": COSTS}


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	_check(api.stamina.has_enough("stage"), "before the first answer the server decides")
	_check_clock(api)
	api.stamina.apply(_view(3, 420))
	_check(change_scene_to_file(TOWN) == OK, "town opens")
	for i in 6:
		await process_frame
	var town := current_scene
	var label := town.find_child("StaminaLabel", true, false) as Label
	_check(label != null and label.is_visible_in_tree() and label.text == "3/30", "the panel shows the points")
	_check((town.find_child("StaminaNext", true, false) as Label).text.begins_with("+1 em "), "and when the next one comes")
	town._training.set_active(true)
	await process_frame
	_check((town.find_child("IdleTrainingButton", true, false) as Button).text.contains("(10 de stamina)"), "training tells its price")
	town.windows.portal.open_portal()
	await process_frame
	var go := town.find_child("Stage_dark_forest", true, false).find_child("Go", true, false) as Button
	_check(go.disabled and go.text == "Sem stamina", "no stage opens without stamina")
	api.stamina.apply(null)
	_check(api.stamina.points() == 3, "an answer without stamina changes nothing")
	if _failures.is_empty():
		print("STAMINA_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


func _check_clock(api: Node) -> void:
	api.stamina.apply(_view(4, 100))
	_check(not api.stamina.has_enough("stage") and api.stamina.next_in() == 100, "4 points are not enough for a stage")
	# As if the answer had come 750 seconds ago: one point after 100 and another after 700.
	api.stamina._read_at -= 750.0
	_check(api.stamina.points() == 6, "two points came back, got %d" % api.stamina.points())
	_check(absi(api.stamina.next_in() - 550) <= 1, "550 seconds to the next one, got %d" % api.stamina.next_in())
	_check(api.stamina.has_enough("stage"), "now there is enough")
	api.stamina._read_at -= 100000.0
	_check(api.stamina.points() == 30 and api.stamina.next_in() == 0, "it stops at the limit")
