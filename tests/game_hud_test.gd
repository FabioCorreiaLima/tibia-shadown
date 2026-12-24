extends SceneTree
## The HUD of a stage shows what happens in it: life, kills, spell charge,
## the clock and the boss's turn.

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://world/stages/templo_em_ruinas.tscn")
	for i in 10:
		await process_frame
	var hud := current_scene.get_node("GameHUD")
	var player: Node = current_scene.get_node("%Player")
	var health: Node = player.health_component
	var life: Label = hud.find_child("HealthBar", true, false).get_child(0)
	health.damage(20.0)
	_check(life.text == "%d/%d" % [ceili(health.current_health), ceili(health.max_health)], "life after a hit: %s" % life.text)
	_check(hud.find_child("Portrait", true, false).texture != null, "the portrait has a picture")

	var texts := func() -> Array: return hud.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	var events: Node = root.get_node("GameEvents")
	events.stage_kills = 41
	events.enemy_killed.emit()
	_check("41" in texts.call(), "kills are counted: %s" % [texts.call()])

	var charge: Node = get_first_node_in_group("stage_charge")
	charge.charge_updated.emit(3.0, 12.0, 2, 38)
	var bar: ProgressBar = hud.find_child("ChargeBar", true, false)
	_check(bar.value == 3.0 and bar.max_value == 12.0 and "Magias 2/38" in texts.call(), "the spell charge shows")

	var clock: Label = hud.find_child("TimeLabel", true, false)
	await process_frame
	_check(clock.text.length() == 5 and clock.text[2] == ":", "the clock counts: %s" % clock.text)
	current_scene.get_node("ArenaTimeManager").boss_time = true
	await process_frame
	await process_frame
	_check(clock.text == "Chefe", "the clock says it is the boss's turn: %s" % clock.text)

	var eye: Button = hud.find_child("HudToggle", true, false)
	eye.pressed.emit()
	_check(not clock.is_visible_in_tree() and not bar.is_visible_in_tree(), "the eye hides the data of the stage")
	_check(hud.pause_button.is_visible_in_tree(), "the pause stays")
	eye.pressed.emit()
	_check(clock.is_visible_in_tree(), "the eye brings the data back")

	if not _failed:
		print("GAME_HUD_TEST_PASSED")
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		push_error("GAME_HUD_TEST_FAILED: " + what)
