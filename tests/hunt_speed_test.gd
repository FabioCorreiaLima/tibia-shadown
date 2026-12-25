extends SceneTree
## The 2x button of a stage: the hunt runs twice as fast, windows that pause it
## don't, and the town is back to normal.
##
## Prints "HUNT_SPEED_TEST_PASSED" and exits 0 on success.

const REAL_SECONDS := 2.0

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
	stage.get_node("%Player").health_component.invulnerable = true
	stage.get_node("%Player").get_node("Abilities").process_mode = Node.PROCESS_MODE_DISABLED
	var clock: Timer = stage.get_node("ArenaTimeManager").timer
	var button: Button = stage.get_node("GameHUD").find_child("SpeedButton", true, false)
	_check(button.text == "1x" and is_equal_approx(Engine.time_scale, 1.0), "a hunt starts at normal speed")
	button.pressed.emit()
	await process_frame
	await process_frame
	_check(button.text == "2x" and is_equal_approx(Engine.time_scale, 2.0), "one press doubles it")

	var before := clock.time_left
	await create_timer(REAL_SECONDS, true, false, true).timeout
	_check(absf(before - clock.time_left - 2.0 * REAL_SECONDS) < 0.5, "the clock runs twice as fast: %.1f s" % (before - clock.time_left))

	paused = true
	await process_frame
	await process_frame
	_check(is_equal_approx(Engine.time_scale, 1.0), "a pause is at normal speed")
	paused = false
	await process_frame
	await process_frame
	_check(is_equal_approx(Engine.time_scale, 2.0), "and the hunt goes on at double")

	stage.free()
	_check(is_equal_approx(Engine.time_scale, 1.0), "leaving puts the speed back")
	for failure in _failures:
		printerr("HUNT_SPEED_TEST_FAILED: ", failure)
	if _failures.is_empty():
		print("HUNT_SPEED_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)
