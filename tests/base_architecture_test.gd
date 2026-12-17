extends SceneTree
# Phase 1 of the architecture plan: the shared base every entity builds on.
# Checks the DamageCalculator, StatsComponent, ManaComponent, the state
# machine, EntityBase on its own, Groups, GameData and the new GameEvents.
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
	var hit := DamageCalculator.calculate(10.0, 3.0)
	_check(is_equal_approx(hit.damage_applied, 7.0), "defense takes 3 off 10")
	_check(is_equal_approx(hit.damage_mitigated, 3.0), "mitigated is 3")
	_check(not hit.is_critical, "no critical without chance")
	var immune := PackedInt32Array([DamageCalculator.Element.FIRE])
	_check(DamageCalculator.calculate(10.0, 0.0, 1.0, DamageCalculator.Element.FIRE, immune).is_blocked, "fire blocked")
	_check(is_equal_approx(DamageCalculator.calculate(10.0, 0.0, 1.0, -1, immune).damage_applied, 10.0), "no element is never blocked")
	_check(is_equal_approx(DamageCalculator.calculate(4.0, 9.0).damage_applied, 0.0), "defense never heals")
	_check(DamageCalculator.calculate(10.0, 0.0, 1.0, -1, PackedInt32Array(), 1.0, 2.0).damage_applied == 20.0, "sure critical doubles")
	_check(is_equal_approx(DamageCalculator.calculate_heal(50.0, 1.0, 100.0, 80.0), 20.0), "heal stops at max")


func _stats_component() -> void:
	var stats := StatsComponent.new()
	root.add_child(stats)
	stats.base_damage_multiplier = 1.5
	_check(is_equal_approx(stats.damage_multiplier, 1.5), "base multiplier applies at once")
	var buff := stats.add_buff(2.0, 4.0, 1.25, 30.0)
	_check(is_equal_approx(stats.damage_multiplier, 3.0), "buff stacks on base")
	_check(is_equal_approx(stats.total_defense(), 4.0), "buff adds defense")
	_check(is_equal_approx(stats.movement_speed(), 100.0), "buff speeds up 80 to 100")
	stats.remove_buff(buff)
	_check(stats.active_buff_count() == 0 and is_equal_approx(stats.damage_multiplier, 1.5), "buff removed")
	stats.immune_elements = PackedInt32Array([6])
	_check(stats.is_element_immune(6) and not stats.is_element_immune(-1), "immunities")
	stats.free()


func _mana_component() -> void:
	var mana := ManaComponent.new()
	mana.max_mana = 50.0
	mana.regeneration = 10.0
	mana.refill()
	_check(mana.spend(20.0) and is_equal_approx(mana.current_mana, 30.0), "spend")
	_check(not mana.spend(40.0), "cannot spend more than it has")
	mana._process(1.0)
	_check(is_equal_approx(mana.current_mana, 40.0), "regenerates per second")
	mana.paused = true
	mana._process(1.0)
	_check(is_equal_approx(mana.current_mana, 40.0), "paused does not regenerate")
	_check(is_equal_approx(mana.restore(30.0), 10.0), "restore stops at max")
	mana.free()


func _state_machine() -> void:
	var machine := EntityStateMachine.new()
	_check(machine.transition_to(EntityStateMachine.State.MOVING), "idle to moving")
	_check(not machine.transition_to(EntityStateMachine.State.MOVING), "same state is no change")
	machine.transition_to(EntityStateMachine.State.STUNNED)
	_check(not machine.can_act(), "stunned cannot act")
	machine.lock()
	_check(not machine.transition_to(EntityStateMachine.State.IDLE), "locked stays")


func _entity_base() -> void:
	var entity := EntityBase.new()
	entity.base_max_health = 40.0
	entity.base_defense = 2.0
	entity.base_max_mana = 30.0
	entity.mana_regeneration = 5.0
	entity.immune_elements = PackedInt32Array([1])
	root.add_child(entity)
	_check(entity.get_node_or_null("StatsComponent") is StatsComponent, "has StatsComponent")
	_check(entity.get_node_or_null("ManaComponent") is ManaComponent, "has ManaComponent")
	_check(is_equal_approx(entity.current_health, 40.0), "starts at full life")
	_check(is_equal_approx(entity.current_mana, 30.0), "starts at full mana")
	_check(is_equal_approx(entity.take_damage(10.0), 8.0), "take_damage removes defense")
	_check(is_equal_approx(entity.take_damage(10.0, 1), 0.0), "immune element")
	_check(is_equal_approx(entity.heal(100.0), 8.0), "heal up to max")
	entity.apply_spell_buff(2.0, 0.0, 1.0, 30.0)
	_check(is_equal_approx(entity.damage_multiplier, 2.0), "buff through EntityBase")
	entity.set_state(EntityStateMachine.State.MOVING)
	_check(entity.state == EntityStateMachine.State.MOVING, "state changes")
	var died := [false]
	entity.entity_died.connect(func(_e: EntityBase) -> void: died[0] = true)
	entity.take_damage(1000.0)
	_check(died[0] and entity.is_dead(), "dies at zero life")
	_check(entity.state == EntityStateMachine.State.DEAD, "dead state")
	entity.set_state(EntityStateMachine.State.IDLE)
	_check(entity.state == EntityStateMachine.State.DEAD, "dead stays dead")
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
	_check(spell.get_id() == "exori", "id from the file name")
	var data := spell.to_dict()
	_check(data.get("display_name") == spell.display_name, "to_dict has the name")
	var copy := SpellData.new().from_dict(data) as SpellData
	_check(copy.to_dict() == data, "from_dict gives the same data back")
	_check(load("res://entities/player/vocations/knight.tres") is GameData, "VocationData is GameData")
	_check(load("res://entities/bosses/data/magma_smith.tres") is GameData, "BossData is GameData")


func _game_events() -> void:
	var events := root.get_node("GameEvents")
	var seen := [""]
	events.stage_started.connect(func(stage: String) -> void: seen[0] = stage)
	events.stage_kills = 7
	events.emit_stage_started("res://world/stages/dark_forest.tscn")
	_check(events.stage_kills == 0, "stage start resets kills")
	_check(seen[0] == "res://world/stages/dark_forest.tscn", "stage_started sent")
