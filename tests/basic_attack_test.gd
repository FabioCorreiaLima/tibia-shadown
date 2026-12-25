extends SceneTree
## The basic attack of each vocation, in a stage, hits with the element of what it holds.
## Run: godot --headless --path . --script res://tests/basic_attack_test.gd

const STAGE := "res://world/stages/praca_da_capela.tscn"
## vocation -> [[equipment, the element it hits with]]
const HANDS := {
	"knight": [[{"weapon": "faca"}, "physical"], [{"weapon": "machado_de_fogo"}, "fire"], [{"weapon": "machado_cristalino"}, "ice"]],
	"paladin": [[{"weapon": "arco_basico", "ammo": "flecha_basica"}, "physical"], [{"weapon": "arco_basico", "ammo": "flecha_congelada"}, "ice"],
		[{"weapon": "lanca_encantada"}, "holy"]],
	"sorcerer": [[{"weapon": "varinha_basica"}, "fire"], [{"weapon": "varinha_da_alma"}, "death"]],
	"druid": [[{"weapon": "cajado_basico"}, "ice"], [{"weapon": "cajado_da_alma"}, "death"]],
}

var _failures := 0
var _seen: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: ", what)


func _run() -> void:
	await process_frame
	for vocation: String in HANDS:
		await _check_vocation(vocation)
	print("BASIC_ATTACK_TEST_PASSED" if _failures == 0 else "BASIC_ATTACK_TEST_FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _check_vocation(vocation: String) -> void:
	root.get_node("ClassManager").set_class(vocation)
	root.get_node("SaveManager").set_class_stat(vocation, "level", 400)
	change_scene_to_file(STAGE)
	await process_frame
	await process_frame
	var spawner: Node = current_scene.get_node("EnemyManager")
	spawner.timer.stop()
	for enemy in get_nodes_in_group("enemy"):
		enemy.free()
	var player: Node2D = current_scene.get_node("%Player")
	var target: Node2D = spawner._new_monster()
	player.get_parent().add_child(target)
	target.global_position = player.global_position + Vector2(50, 0)
	target.set_physics_process(false)
	target.health_component.max_health = 1e6
	target.health_component.current_health = 1e6
	target.health_component.hurt.connect(func(_amount: float, element: int) -> void: _seen.append(element))
	for hands: Array in HANDS[vocation]:
		for item: String in hands[0].values():
			_check(not ItemDatabase.get_item(item).is_empty(), "%s exists" % item)
		root.get_node("PlayerInventory").equipment = hands[0]
		# What was already flying lands first.
		await create_timer(1.0).timeout
		_seen.clear()
		await create_timer(2.0).timeout
		var wanted := Elements.KEYS.find(hands[1])
		_check(not _seen.is_empty() and _seen.all(func(element: int) -> bool: return element == wanted),
			"%s with %s hits with %s (%s)" % [vocation, hands[0], hands[1], _seen])
