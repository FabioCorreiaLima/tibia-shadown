extends SceneTree
## Idle training: the town shows the button at the camp and while training,
## counts the experience on and holds the portal until training ends.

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
	var rules := {"experiencePerHour": 6, "maxHours": 12, "minMinutes": 10}
	api.set_idle_training({"training": true, "elapsedSeconds": 5 * 60, "experienceReady": 0, "rules": rules})
	_check(api.idle_training_experience_now() == 0, "nothing before 10 minutes")
	api.set_idle_training({"training": true, "elapsedSeconds": 2 * 3600, "experienceReady": 12, "rules": rules})
	_check(api.idle_training_experience_now() == 12, "two hours make 12")
	api.set_idle_training({"training": true, "elapsedSeconds": 40 * 3600, "experienceReady": 72, "rules": rules})
	_check(api.idle_training_experience_now() == 72, "capped at 12 hours")

	api.token = "teste"
	api.active_player = {"id": 99, "level": 1, "experience": 0}
	var err := change_scene_to_file(TOWN)
	_check(err == OK, "town opens")
	await _frames(6)
	var town := current_scene
	var button: Button = town.get_node("TownHud").find_child("IdleTrainingButton", true, false)
	_check(button != null, "the town has the idle training button")
	if button != null:
		api.set_idle_training({"training": false, "elapsedSeconds": 0, "experienceReady": 0, "rules": rules})
		await _frames(2)
		_check(not button.visible, "hidden away from the camp when not training")
		town._training.set_active(true)
		town._refresh_idle_button()
		_check(button.visible and button.text == "Começar treino parado", "at the camp it offers to start")
		town._training.set_active(false)
		api.set_idle_training({"training": true, "elapsedSeconds": 3600, "experienceReady": 6, "rules": rules})
		await _frames(2)
		_check(button.visible and button.text.begins_with("Treino parado: 6 de experiência"), "while training it shows what is ready, got %s" % button.text)
		var stage: Dictionary = {}
		for s in load("res://world/stages/stage_registry.gd").all():
			if str(s["id"]) == "dark_forest":
				stage = s
		town.begin_departure(stage)
		await _frames(2)
		_check(town._departure.is_empty(), "the portal waits until training is collected")
	api.set_idle_training({})
	api.active_player = {}
	api.token = ""
	await _frames(2)
	if _failures.is_empty():
		print("IDLE_TRAINING_TEST_PASSED")
		quit(0)
	else:
		quit(1)
