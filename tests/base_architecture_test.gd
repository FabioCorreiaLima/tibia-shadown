extends SceneTree
# Phase 1 of the architecture plan: the shared base every entity builds on.
# Checks how EntityBase uses its components, Groups in the scenes, GameData
# on the real .tres files and the new GameEvents. The unit checks of each
# component are in base_test.gd and base_test_part2.gd.
# Run: godot --headless --path . --script res://tests/base_architecture_test.gd

var problems := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_damage_calculator()
	_stats_component()
	_mana_component()
	_state_machine()
	_entity_base()
	_groups()
	_game_data()
	_game_events()
	_health_bar()
	await _enemy_death_event()
	if problems == 0:
		print("BASE_ARCHITECTURE_TEST_PASSED")
		quit(0)
	else:
		print("BASE_ARCHITECTURE_TEST_FAILED (%d)" % problems)
		quit(1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		problems += 1
		print("FAIL: ", what)


func _damage_calculator() -> void:
	# As contas básicas estão em base_test_part2; aqui só o que a EntityBase usa.
	_check(is_equal_approx(DamageCalculator.calculate_heal(50.0, 100.0, 80.0), 20.0), "heal stops at max")
	_check(is_equal_approx(DamageCalculator.calculate(10.0, 0.0, -0.15).final_damage, 11.5), "no element is never blocked")


func _stats_component() -> void:
	var stats := StatsComponent.new()
	root.add_child(stats)
	stats.base_damage_multiplier = 1.5
	_check(is_equal_approx(stats.damage_multiplier, 1.5), "base multiplier applies at once")
	var buff := stats.add_modifier(2.0, 4.0, 1.25, 30.0)
	_check(is_equal_approx(stats.damage_multiplier, 3.0), "buff stacks on base")
	stats.base_damage_multiplier = 1.0
	_check(is_equal_approx(stats.damage_multiplier, 2.0), "buff survives a base change")
	_check(is_equal_approx(stats.movement_speed, 100.0), "buff speeds up 80 to 100")
	stats.remove_modifier(buff)
	_check(stats.modifier_count() == 0 and is_equal_approx(stats.damage_multiplier, 1.0), "buff removed")
	stats.free()


func _mana_component() -> void:
	var mana := ManaComponent.new()
	mana.max_mana = 50.0
	mana.regeneration_per_second = 10.0
	mana.refill()
	mana.spend(20.0)
	mana._process(1.0)
	_check(is_equal_approx(mana.current_mana, 40.0), "regenerates per second")
	mana.paused = true
	mana._process(1.0)
	_check(is_equal_approx(mana.current_mana, 40.0), "paused does not regenerate")
	mana.free()


func _state_machine() -> void:
	var machine := StateMachine.new()
	_check(machine.transition_to(StateMachine.State.DEAD), "idle to dead")
	_check(machine.is_locked(), "dead is locked")
	machine.free()


func _entity_base() -> void:
	var entity := EntityBase.new()
	entity.base_max_health = 40.0
	entity.base_defense = 2.0
	entity.base_max_mana = 30.0
	entity.mana_regeneration = 5.0
	entity.resistances = {1: 0.5, 2: -0.5}
	root.add_child(entity)
	_check(entity.get_node_or_null("StatsComponent") is StatsComponent, "has StatsComponent")
	_check(entity.get_node_or_null("ManaComponent") is ManaComponent, "has ManaComponent")
	_check(entity.get_node_or_null("StateMachine") is StateMachine, "has StateMachine")
	_check(is_equal_approx(entity.current_health, 40.0), "starts at full life")
	_check(is_equal_approx(entity.current_mana, 30.0), "starts at full mana")
	_check(is_equal_approx(entity.take_damage(10.0), 8.0), "take_damage removes defense")
	_check(is_equal_approx(entity.take_damage(10.0, 1), 3.0), "resists the element, then defends")
	_check(is_equal_approx(entity.take_damage(10.0, 2), 13.0), "a weakness takes more")
	_check(is_equal_approx(entity.heal(100.0), 24.0), "heal up to max")
	entity.apply_spell_buff(2.0, 0.0, 1.0, 30.0)
	_check(is_equal_approx(entity.damage_multiplier, 2.0), "buff through EntityBase")
	entity.set_state(StateMachine.State.MOVING)
	_check(entity.state == StateMachine.State.MOVING, "state changes")
	var died := [false]
	entity.entity_died.connect(func(_e: EntityBase) -> void: died[0] = true)
	entity.take_damage(1000.0)
	_check(died[0] and entity.is_dead(), "dies at zero life")
	_check(entity.state == StateMachine.State.DEAD, "dead state")
	entity.set_state(StateMachine.State.IDLE)
	_check(entity.state == StateMachine.State.DEAD, "dead stays dead")
	_check(entity.mana.paused, "mana stops when dead")


func _groups() -> void:
	var text := FileAccess.get_file_as_string("res://entities/player/scenes/player.tscn")
	_check(text.contains('groups=["%s"]' % Groups.PLAYER), "player scene uses Groups.PLAYER")
	var enemy := FileAccess.get_file_as_string("res://entities/enemies/scenes/animated_enemy.tscn")
	_check(enemy.contains('"%s"' % Groups.ENEMY), "enemy scene uses Groups.ENEMY")


func _game_data() -> void:
	var path := "res://abilities/spells/knight/exori.tres"
	var spell := load(path) as SpellData
	_check(spell is GameData, "SpellData is GameData")
	_check(spell.get_id() == &"exori", "id from the file name")
	var data := spell.to_dict()
	_check(data.get("display_name") == spell.display_name, "to_dict has the name")
	var copy := SpellData.new().apply_dict(data) as SpellData
	_check(copy.to_dict() == data, "apply_dict gives the same data back")
	_check(load("res://entities/player/vocations/knight.tres") is GameData, "VocationData is GameData")
	_check(load("res://entities/bosses/data/magma_smith.tres") is GameData, "BossData is GameData")


func _game_events() -> void:
	var events := root.get_node("GameEvents")
	var seen := [""]
	events.stage_started.connect(func(stage: StringName) -> void: seen[0] = String(stage))
	events.stage_kills = 7
	events.emit_stage_started(&"res://world/stages/dark_forest.tscn")
	_check(events.stage_kills == 0, "stage start resets kills")
	_check(seen[0] == "res://world/stages/dark_forest.tscn", "stage_started sent")


func _health_bar() -> void:
	var entity := EntityBase.new()
	entity.base_max_health = 50.0
	var bar := ProgressBar.new()
	bar.name = "HealthBar"
	entity.add_child(bar)
	root.add_child(entity)
	_check(entity.health_bar_component != null, "entity with a HealthBar gets a HealthBarComponent")
	entity.take_damage(25.0)
	_check(is_equal_approx(bar.value, 0.5), "the component draws the bar")
	_check(bar.visible, "entity bar stays visible")
	var plain := EntityBase.new()
	root.add_child(plain)
	_check(plain.health_bar_component == null, "no bar, no component")
	entity.queue_free()
	plain.queue_free()


func _enemy_death_event() -> void:
	var data := EnemyData.new()
	data.display_name = "Teste"
	var enemy := EnemyBase.new()
	enemy.add_to_group(Groups.ENEMY)
	var health := HealthComponent.new()
	health.name = "HealthComponent"
	health.max_health = 5.0
	enemy.add_child(health)
	health.owner = enemy
	root.add_child(enemy)
	enemy.enemy_data = data
	var got := [null, null]
	var events := root.get_node("GameEvents")
	var listener := func(who: Node2D, what: Resource) -> void:
		got[0] = who
		got[1] = what
	events.enemy_died.connect(listener)
	health.damage(10.0)
	await process_frame
	events.enemy_died.disconnect(listener)
	_check(got[0] == enemy, "enemy_died says which monster died")
	_check(got[1] == data, "enemy_died carries the monster data")
