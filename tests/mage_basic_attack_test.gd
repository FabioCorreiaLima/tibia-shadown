extends SceneTree
## The mages' basic attack stays a small cone of bolts toward the enemy: no
## ring around the character and no field of bolts covering the screen.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/mage_basic_attack_test.gd
## Prints "MAGE_BASIC_ATTACK_TEST_PASSED" and exits 0 on success.

const TOWN := "res://world/town/hub_world.tscn"
const MAX_BOLTS := 12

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
	# Several shots in a row: every one of them has to stay small.
	for _shot in 4:
		controller._on_timer_timeout()
		await _frames(1)
	var spells := _mage_spells(town)
	if spells.is_empty():
		_fail("%s: o ataque básico não soltou nenhuma magia perto dos bonecos" % class_id)
	for spell in spells:
		if spell._ring_radius > 0.0:
			_fail("%s: o ataque básico desenhou um círculo de %.0f px" % [class_id, spell._ring_radius])
		if spell._impact_offsets.size() > MAX_BOLTS:
			_fail("%s: o ataque básico soltou %d bolas de uma vez" % [class_id, spell._impact_offsets.size()])
	for spell in spells:
		spell.queue_free()
	await _frames(2)


func _mage_spells(from: Node) -> Array:
	var found: Array = []
	for node in from.find_children("*", "Node2D", true, false):
		if node is MageIceSpell:
			found.append(node)
	return found


func _fail(text: String) -> void:
	_failures.append(text)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame
