extends SceneTree
## Checks the end of a stage: the clock brings the boss, every kind of hit hurts
## it, only its defeat ends the stage, and the items the server rolled fall on
## the ground.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/stage_boss_test.gd
## Prints "STAGE_BOSS_TEST_PASSED" and exits 0 on success.

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)


func _run() -> void:
	await process_frame
	_check_every_stage_has_a_boss()
	root.get_node("NetworkManager").stage.loot = {
		"drops": [{"kill": 1, "monster": "nobody", "id": "potion_health", "qty": 1}, {"kill": 1, "monster": "skeletonelite", "id": "rope", "qty": 1}, {"kill": 500, "monster": "skeleton", "id": "potion_mana", "qty": 1}],
		"boss": [{"id": "espada_basica", "qty": 1}],
	}
	change_scene_to_file("res://world/stages/mina_abandonada.tscn")
	await create_timer(1.0).timeout
	var stage := current_scene
	var player: Node = stage.get_node("%Player")
	player.health_component.max_health = 100000.0
	player.health_component.current_health = 100000.0
	player.get_node("Abilities").process_mode = Node.PROCESS_MODE_DISABLED
	(stage.get_node("UpgradeManager").spell_book as Node).set_process(false)
	var clock: Node = stage.get_node("ArenaTimeManager")
	_check(get_nodes_in_group("boss").is_empty(), "the boss waits for the clock")

	_check_monster_drop(player)
	clock.get_node("Timer").start(0.05)
	await create_timer(0.4).timeout
	var bosses := get_nodes_in_group("boss")
	_check(bosses.size() == 1, "one boss when the time ends, got %d" % bosses.size())
	if bosses.size() == 1:
		await _check_fight(bosses[0], clock)
	if _failures.is_empty():
		print("STAGE_BOSS_TEST_PASSED")
		quit(0)
	else:
		for failure in _failures:
			printerr("STAGE_BOSS_TEST_FAILED: ", failure)
		quit(1)


## An item waits for the monster that carries it.
func _check_monster_drop(player: Node2D) -> void:
	var creatures: GDScript = load("res://entities/enemies/stage_creatures/stage_creatures.gd")
	for id in ["skeletonsoldier", "skeletonelite"]:
		var enemy: Node2D = load("res://entities/enemies/scenes/animated_enemy.tscn").instantiate()
		var entry: Dictionary = creatures.roster_by_id()[id]
		enemy.configure(entry, creatures.frames_for(entry["family"]), StageBalance.new(1, [entry] as Array[Dictionary]))
		player.get_parent().add_child(enemy)
		enemy.global_position = player.global_position + Vector2(300, 0)
		root.get_node("GameEvents").emit_enemy_killed(enemy)
		var fallen := get_nodes_in_group(&"loot_drop")
		_check(fallen.size() == (1 if id == "skeletonelite" else 0), "%s dropped %d items" % [id, fallen.size()])
		for drop in fallen:
			drop.free()
		enemy.free()


func _check_every_stage_has_a_boss() -> void:
	for stage in StageRegistry.all():
		if not StageRegistry.is_available(stage):
			continue
		var state := (load(str(stage["scene"])) as PackedScene).get_state()
		var found := false
		for i in state.get_node_count():
			for p in state.get_node_property_count(i):
				if str(state.get_node_property_name(i, p)) == "data_boss":
					found = state.get_node_property_value(i, p) is BossData
		_check(found, "%s has a boss" % stage["id"])


func _check_fight(boss, clock: Node) -> void:
	_check(clock.boss_time and _end_screen(clock) == null, "the stage goes on while the boss lives")
	_check(boss.get_node("HurtboxComponent/Collision").shape != null, "arrows have something to hit")

	# A sword blow, a weak spell (the golem has 16 of defense) and the element it resists.
	var life: float = boss.current_health
	_check(is_equal_approx(HealthComponent.hit(boss, 6.0), 6.0) and is_equal_approx(boss.current_health, life - 6.0), "a basic hit takes life")
	_check(is_equal_approx(boss.take_damage(16.0, DamageCalculator.Element.PHYSICAL), 8.0), "defense stops at most half")
	_check(is_equal_approx(boss.take_damage(100.0, DamageCalculator.Element.EARTH), 54.0), "it resists its own element")

	await _check_arrows(boss)
	var player: Node = current_scene.get_node("%Player")
	_check(player.take_damage(player.stats.defense * 0.5 + 2.0) > 0.0, "armor never cancels a spell")
	player.animation.play_hurt()
	player.animation.play_attack(player.global_position + Vector2(50, 0))
	player.animation._on_sprite_animation_finished()
	_check(not player.animation.is_busy(), "a blow right after being hurt doesn't freeze the hero")

	boss.apply_damage(boss.current_health)
	await create_timer(0.5).timeout
	_check(not is_instance_valid(boss), "the boss dies")
	var names := get_nodes_in_group(&"loot_drop").map(func(d: Node) -> String: return d.item_id)
	names.sort()
	_check(names == ["espada_basica", "potion_health"], "the kill's item and the boss's fall, got %s" % str(names))
	_check(_end_screen(clock) == null, "there is time to see the items")
	player.health_component.damage(player.health_component.current_health)
	_check(player.health_component.current_health > 0.0, "nothing kills the hero after the victory")
	await create_timer(clock.VICTORY_DELAY).timeout
	_check(_end_screen(clock) != null, "then the stage is won")


## An arrow hurts the boss from every side, also from below its feet, less the 30% it resists of earth.
func _check_arrows(boss: Node2D) -> void:
	boss.set_physics_process(false)
	var missed: Array[int] = []
	for i in 16:
		var side := Vector2.RIGHT.rotated(TAU * i / 16.0)
		var arrow: Node2D = load("res://abilities/projectiles/bullet/bullet.tscn").instantiate()
		current_scene.add_child(arrow)
		arrow.global_position = boss.global_position + side * 110.0
		var before: float = boss.current_health
		arrow.launch(-side, 3.0, DamageCalculator.Element.EARTH)
		await create_timer(0.4).timeout
		if not is_equal_approx(boss.current_health, before - 2.1):
			missed.append(roundi(rad_to_deg(side.angle())))
		if is_instance_valid(arrow):
			arrow.free()
	_check(missed.is_empty(), "arrows did not hit once from the angles %s" % str(missed))
	boss.set_physics_process(true)


func _end_screen(clock: Node) -> Node:
	for child in clock.get_children():
		if child is CanvasLayer:
			return child
	return null
