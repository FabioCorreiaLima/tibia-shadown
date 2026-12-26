extends SceneTree
## Training points: the window that spends them and what they change in a fight.
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/training_points_test.gd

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


func _view(points: int) -> Dictionary:
	return {"points": points, "skills": [
		{"skill": "attack", "step": 11, "steps": 50, "percent": 5.5, "cost": 65, "nextPercent": 6.0},
		{"skill": "defense", "step": 50, "steps": 50, "percent": 15.0, "cost": null, "nextPercent": null}]}


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	change_scene_to_file("res://world/town/hub_world.tscn")
	await _frames(6)
	await _check_window(api)
	await _check_fight(api)
	if _failures == 0:
		print("TRAINING_POINTS_TEST_PASSED")
	quit(mini(_failures, 1))


func _check_window(api: Node) -> void:
	api.town.apply({"skills": _view(64)})
	var window: RefCounted = current_scene.windows.skills
	window.open_skills()
	await _frames(2)
	var texts := _texts(window._list)
	_check(window._balance.text == "Seus pontos: 64", "says the points: %s" % window._balance.text)
	for expected: String in ["Você causa +5,5% de dano", "Próximo passo: +6%", "Você recebe -15% de dano", "No máximo."]:
		_check(texts.contains(expected), "%s in %s" % [expected, texts])
	_check((window._list.find_child("Train_attack", true, false) as Button).disabled, "64 points don't pay 65")
	_check(window._list.find_child("Train_defense", true, false) == null, "nothing to train at the top")
	api.take_balance({"training": {"gained": 1, "points": 65}})
	window._refresh()
	_check(not (window._list.find_child("Train_attack", true, false) as Button).disabled, "one more pays it")


## The same character with and without training.
func _check_fight(api: Node) -> void:
	api.skills.forget()
	var plain := await _strength()
	api.skills.apply(_view(0))
	var trained := await _strength()
	_check(is_equal_approx(trained[0], plain[0] * 1.055), "hits 5.5%% harder: %s, %s" % [trained[0], plain[0]])
	_check(is_equal_approx(trained[1], plain[1] * 0.85), "and is hurt 15%% less: %s, %s" % [trained[1], plain[1]])


## [damage multiplier, life lost to a blow]
func _strength() -> Array:
	change_scene_to_file("res://world/arena/main.tscn")
	await _frames(6)
	var player := get_first_node_in_group("player")
	player.health_component.max_health = 1000.0
	player.health_component.current_health = 1000.0
	player.take_monster_hit(100.0, 0, "Lobo")
	return [player.base_damage_multiplier, 1000.0 - player.health_component.current_health]
