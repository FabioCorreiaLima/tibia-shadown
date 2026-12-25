extends SceneTree
## A monster left alive gets angrier, step by step up to a limit: it hits harder,
## walks faster and shows a redder outline. Its corpse and the bosses don't.
##
## Prints "MONSTER_RAGE_TEST_PASSED" and exits 0 on success.

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)


func _run() -> void:
	await process_frame
	change_scene_to_file("res://world/stages/mina_abandonada.tscn")
	await create_timer(0.5).timeout
	var stage := current_scene
	var player: Node2D = stage.get_node("%Player")
	player.get_node("Abilities").process_mode = Node.PROCESS_MODE_DISABLED
	stage.get_node("EnemyManager").process_mode = Node.PROCESS_MODE_DISABLED
	for enemy in get_nodes_in_group("enemy"):
		enemy.free()

	var layer := player.get_parent()
	var shooter: Node2D = stage.get_node("EnemyManager")._new_monster()
	layer.add_child(shooter)
	_check_rage(shooter)
	var hit: float = shooter._blow() / shooter._damage
	_check(is_equal_approx(hit, shooter.rage.damage_multiplier()) and hit > 1.0, "its own blow is stronger: x%.2f" % hit)
	var orc: Node2D = load("res://entities/enemies/scenes/orc/orc_enemy.tscn").instantiate()
	layer.add_child(orc)
	_check_rage(orc)
	player.on_body_entered(orc)
	_check(is_equal_approx(player._touch_damage, player.CONTACT_DAMAGE * orc.rage.damage_multiplier()), "and so is its touch")
	var bat: Node2D = load("res://entities/enemies/scenes/bat_enemy/bat_enemy.tscn").instantiate()
	layer.add_child(bat)
	_check_rage(bat)

	var rage: GDScript = load("res://entities/enemies/components/enemy_rage.gd")
	_check(rage.step_seconds(0) == rage.FIRST_STEP_SECONDS and rage.step_seconds(60) == rage.LAST_STEP_SECONDS
		and rage.step_seconds(12) < rage.step_seconds(0), "the later it comes, the sooner it gets angry")

	for failure in _failures:
		printerr("MONSTER_RAGE_TEST_FAILED: ", failure)
	if _failures.is_empty():
		print("MONSTER_RAGE_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


func _check_rage(monster: Node2D) -> void:
	var rage: Timer = monster.rage
	var calm: int = monster.velocity_component.max_speed
	var look := func() -> Variant: return monster.get_node("Visuals/Texture").material.get_shader_parameter("outline_color")
	_check(is_equal_approx(rage.damage_multiplier(), 1.0) and look.call() == null, "%s comes calm" % monster.name)
	_check(not rage.is_stopped(), "%s counts the time it is alive" % monster.name)
	for expected: Color in rage.OUTLINES:
		rage.timeout.emit()
		_check(look.call() == expected, "%s shows how angry it is" % monster.name)
	_check(rage.is_stopped(), "%s has a limit" % monster.name)
	_check(monster.velocity_component.max_speed == roundi(calm * rage.speed_multiplier()) and rage.speed_multiplier() > 1.0, "%s walks faster" % monster.name)
