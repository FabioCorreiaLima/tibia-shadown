extends SceneTree
## Training and hunting offline: the town shows the button at the camp, hides
## who is away, counts what was earned on and lets nothing else happen until
## the character is back.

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
	var training := {"experiencePerHour": 0, "goldPerHour": 0, "trainingPerHour": 5, "maxHours": 12, "minMinutes": 10}
	var hunting := {"experiencePerHour": 9.0, "goldPerHour": 20.0, "maxHours": 8, "minMinutes": 10}
	var away := func(seconds: int, stage: Variant = null) -> void:
		api.idle.apply({"training": true, "stageId": stage, "elapsedSeconds": seconds, "rules": training if stage == null else hunting})
	away.call(5 * 60)
	_check(api.idle.gains() == {"experience": 0, "gold": 0, "training": 0}, "nothing before 10 minutes")
	away.call(2 * 3600)
	_check(api.idle.gains() == {"experience": 0, "gold": 0, "training": 10}, "two hours of training make 10 points and nothing else")
	away.call(40 * 3600)
	_check(api.idle.gains()["training"] == 60 and api.idle.seconds_away() == 12 * 3600, "capped at 12 hours")
	away.call(40 * 3600, "dark_forest")
	_check(api.idle.gains() == {"experience": 72, "gold": 160, "training": 0} and api.idle.seconds_away() == 8 * 3600, "a hunt pays gold too, for 8 hours: %s" % api.idle.gains())
	api.idle.apply({})

	# Nobody answers there: the real server would refuse this login in the middle of the test.
	api.base_url = "http://127.0.0.1:9"
	api.token = "teste"
	api.active_player = {"id": 99, "level": 1, "experience": 0}
	_check(change_scene_to_file(TOWN) == OK, "town opens")
	await _frames(6)
	await _check_town(current_scene, api, away)
	api.idle.apply({})
	api.active_player = {}
	api.token = ""
	await _frames(2)
	if _failures.is_empty():
		print("IDLE_TRAINING_TEST_PASSED")
		quit(0)
	else:
		quit(1)


func _check_town(town: Node, api: Node, away: Callable) -> void:
	var button: Button = town.find_child("IdleTrainingButton", true, false)
	var panel: Control = town.find_child("AwayPanel", true, false)
	var player: Node2D = town.player
	_check(not button.visible and not panel.visible and player.visible, "in town, nothing of it shows")
	player.global_position = town.training.area.get_center()
	await _frames(3)
	_check(button.visible and button.text == "Treinar", "at the camp it offers to start: %s" % button.text)

	away.call(3725)
	await _frames(3)
	_check(not player.visible and not player.can_process(), "who trains disappears and stands still")
	_check(not town.training.is_active(), "and stops hitting the dummies")
	_check(panel.visible and not button.visible, "the panel takes the place of the button")
	_check(_text(town, "AwayClock") == "01:02:05" and _text(town, "AwayGains") == "+5 pontos de treino", "it counts: %s %s" % [_text(town, "AwayClock"), _text(town, "AwayGains")])
	town.trips.choose_stage(_stage())
	_check(not town.trips.is_portal_open(), "nobody hunts while training")

	api.idle.apply({})
	await _frames(3)
	_check(player.visible and player.can_process() and not panel.visible, "back in town")

	# The guard sends to an offline hunt; the portal takes the character there.
	town.windows.portal.open_portal()
	await _frames(3)
	_check(root.find_child("GoOffline", true, false) != null, "the guard offers the offline hunt")
	town.trips._portal.open(_stage(), 0, true)
	_check(town.trips._portal._trip["offline"], "the portal knows it is offline")
	town.trips._portal.turn_back()
	away.call(60, "dark_forest")
	await _frames(2)
	_check(_text(town, "AwayTitle") == "Caçando offline: Floresta Sombria", "the panel names the stage: %s" % _text(town, "AwayTitle"))
	_check(_text(town, "AwayGains").begins_with("Começa a render"), "and says it still earns nothing")
	var paid := {"stageId": "dark_forest", "experience": {"gained": 54}, "gold": {"gained": 120}, "loot": [{}, {}], "lootLost": 1, "sold": {"items": 3, "gold": 40}}
	var trained: String = town.idle_training._report({"stageId": null, "experience": {"gained": 0}, "training": {"gained": 60, "points": 75}})
	_check(trained == "Treino: +60 pontos. Gaste em Menu > Treino.", "the camp pays training points: %s" % trained)
	_check(town.idle_training._report(paid) == "Caçada offline: +54 de experiência, +120 de ouro e 2 itens.\nMochila cheia: 1 item ficou para trás.\nSeu filtro vendeu 3 itens por 40 de ouro.", "tells what it paid: %s" % town.idle_training._report(paid))


func _text(town: Node, label: String) -> String:
	return (town.find_child(label, true, false) as Label).text


func _stage() -> Dictionary:
	for stage in load("res://world/stages/stage_registry.gd").all():
		if str(stage["id"]) == "dark_forest":
			return stage
	return {}
