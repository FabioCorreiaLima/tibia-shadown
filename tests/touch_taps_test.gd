extends SceneTree
## Checks that one tap is enough on a phone: a finger that shakes a little still
## presses the buttons of a list, a real drag scrolls instead, and the HUD answers
## the other hand while a thumb is on the joystick.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/touch_taps_test.gd
## Prints "TOUCH_TAPS_TEST_PASSED" and exits 0 on success.

const TOWN := "res://world/town/hub_world.tscn"
## How much a finger moves between touching and leaving the screen.
const SHAKE := Vector2(3, 5)

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)


func _run() -> void:
	await process_frame
	# Without a screen, this is what makes the engine believe there is a touch one.
	Input.emulate_touch_from_mouse = true
	root.size = Vector2i(432, 960)
	change_scene_to_file(TOWN)
	for i in 8:
		await process_frame
	var town := current_scene
	await _check_hud(town)
	await _check_notices(town)
	await _check_list(town)
	for failure in _failures:
		printerr("TOUCH_TAPS_TEST_FAILED: ", failure)
	if _failures.is_empty():
		print("TOUCH_TAPS_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


func _check_hud(town: Node) -> void:
	var menu := town.find_child("MenuButton", true, false) as Button
	var presses := [0]
	menu.pressed.connect(func() -> void: presses[0] += 1)
	await _tap(_center(menu), SHAKE)
	_check(presses[0] == 1, "one tap on the menu button counts %d" % presses[0])
	await _close_windows(town)

	var stick := town.find_child("Joystick", true, false) as Control
	(stick.get_parent() as Control).visible = true
	presses[0] = 0
	await _touch(_center(stick) + Vector2(20, 0), true, 0)
	await _tap(_center(menu), SHAKE, 1)
	_check(presses[0] == 1, "with a thumb on the joystick, one tap on the menu button counts %d" % presses[0])
	await _touch(_center(stick), false, 0)
	await _close_windows(town)


## The notices of the day arrive after the town opens: the buttons stay in place.
func _check_notices(town: Node) -> void:
	# There is no server here, and its error must not land in the middle.
	var network := root.get_node("NetworkManager")
	for connection in network.status_changed.get_connections():
		network.status_changed.disconnect(connection["callable"])
	var notices: Array[Label] = []
	for label_name in ["NetStatusLabel", "DailyCreatureLabel", "DailyBossLabel", "EventBanner"]:
		notices.append(town.find_child(label_name, true, false) as Label)
	var menu := town.find_child("MenuButton", true, false) as Button
	for label in notices:
		label.visible = false
	await process_frame
	await process_frame
	var before := _center(menu)
	for label in notices:
		label.text = "Aviso do dia"
		label.visible = true
	# The longest one takes two lines.
	notices[3].text = "Invasão da cidade agora: Limpe a praça e vença o chefe no portal. Quem lutar ganha ouro e gemas. Vale até 22:00."
	await process_frame
	await process_frame
	_check(_center(menu) == before, "the notices move the menu button from %s to %s" % [before, _center(menu)])


func _check_list(town: Node) -> void:
	var shell: Dictionary = town.desk.open_modal("Lista", "", Vector2(400, 500))
	var scroll := TouchScroll.new()
	(shell["body"] as Control).add_child(scroll)
	var presses := [0]
	var buttons: Array[Button] = []
	for i in 30:
		var button := Button.new()
		button.text = "Linha %d" % i
		button.custom_minimum_size = Vector2(0, 44)
		button.pressed.connect(func() -> void: presses[0] += 1)
		scroll.content.add_child(button)
		buttons.append(button)
	for i in 3:
		await process_frame
	await _tap(_center(buttons[3]), SHAKE)
	_check(presses[0] == 1, "one tap on a line of a list counts %d" % presses[0])
	_check(scroll.scroll_vertical == 0, "and doesn't scroll")
	presses[0] = 0
	await _tap(_center(buttons[6]), Vector2(0, -120))
	_check(presses[0] == 0, "a drag presses nothing")
	_check(scroll.scroll_vertical > 60, "a drag scrolls the list, got %d" % scroll.scroll_vertical)


func _close_windows(town: Node) -> void:
	for child in town.get_children():
		if child is CanvasLayer and (child as CanvasLayer).layer == town.desk.WINDOW_LAYER:
			child.queue_free()
	await process_frame
	await process_frame


func _center(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


## A finger that touches, moves in small steps and leaves.
func _tap(at: Vector2, moved: Vector2, finger: int = 0) -> void:
	await _touch(at, true, finger)
	for i in range(1, 7):
		var drag := InputEventScreenDrag.new()
		drag.index = finger
		drag.position = _on_window(at + moved * i / 6.0)
		drag.relative = moved / 6.0
		Input.parse_input_event(drag)
		await process_frame
	await _touch(at + moved, false, finger)


func _touch(at: Vector2, pressed: bool, finger: int) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = _on_window(at)
	event.pressed = pressed
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _on_window(at: Vector2) -> Vector2:
	return root.get_final_transform() * at
