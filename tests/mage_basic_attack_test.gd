extends SceneTree
## The mages' basic attack is one bolt from the wand or rod at the nearest enemy,
## which hurts it, and never something that looks like a spell.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/mage_basic_attack_test.gd
## Prints "MAGE_BASIC_ATTACK_TEST_PASSED" and exits 0 on success.

const TOWN := "res://world/town/hub_world.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for class_id in ["sorcerer", "druid"]:
		await _check_class(class_id)
	if _failures.is_empty():
		print("MAGE_BASIC_ATTACK_TEST_PASSED")
		quit(0)
	else:
		for failure in _failures:
			printerr("MAGE_BASIC_ATTACK_TEST_FAILED: ", failure)
		quit(1)


func _check_class(class_id: String) -> void:
	root.get_node("ClassManager").set_class(class_id)
	var err := change_scene_to_file(TOWN)
	if err != OK:
		_fail("%s: não abriu a cidade (erro %d)" % [class_id, err])
		return
	await _frames(6)
	var town := current_scene
	var ground: Node = town.get_node("TrainingGround")
	var player: Node2D = town.player
	player.global_position = ground.area.get_center()
	await _frames(3)
	var controller: Node = player.find_child("BowAbilityController", true, false)
	if controller == null:
		_fail("%s: personagem sem o ataque básico" % class_id)
		return
	controller.timer.stop()
	for bullet in _bullets(town):
		bullet.queue_free()
	await _frames(1)
	var dummies: Array[Node] = get_nodes_in_group(&"training_dummy")
	var before := _damage_of(dummies)
	controller._on_timer_timeout()
	var bullets := _bullets(town)
	if bullets.size() != 1:
		_fail("%s: o ataque básico soltou %d tiros de uma vez" % [class_id, bullets.size()])
		return
	var bolt := bullets[0].find_children("*", "AnimatedSprite2D", true, false)
	if bolt.is_empty() or bullets[0].texture.visible:
		_fail("%s: o tiro não tem o desenho da varinha" % class_id)
	await create_timer(1.5).timeout
	if _damage_of(dummies) <= before:
		_fail("%s: o tiro não machucou ninguém" % class_id)


func _damage_of(dummies: Array[Node]) -> float:
	return dummies.reduce(func(sum: float, dummy: Node) -> float: return sum + dummy.recent_damage(), 0.0)


func _bullets(from: Node) -> Array[Node]:
	return from.find_children("*", "Bullet", true, false)


func _fail(text: String) -> void:
	_failures.append(text)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame
