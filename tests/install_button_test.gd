extends SceneTree
## The "install" button of the login: hidden where the game can't be installed,
## asks the browser on Android and says how on an iPhone.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/install_button_test.gd
## Prints "INSTALL_BUTTON_TEST_PASSED" and exits 0 on success.

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		printerr("INSTALL_BUTTON_TEST_FAILED: ", label)


func _run() -> void:
	await process_frame
	# Built at run time: the class uses autoloads, which a test script can't name.
	var fake := GDScript.new()
	fake.source_code = """extends "res://ui/scripts/login/install_button.gd"
var way := ""
var asked := 0
func _way() -> String: return way
func _ask() -> void: asked += 1
"""
	fake.reload()
	var button: Button = fake.new()
	root.add_child(button)
	var told: Array[String] = []
	button.connect("told_how", func(how: String) -> void: told.append(how))
	_check(not button.visible, "hidden when it can't be installed")

	button.set("way", "ask")
	button.call("_refresh")
	_check(button.visible, "shown when the browser offers it")
	button.pressed.emit()
	_check(button.get("asked") == 1 and told.is_empty() and not button.visible, "asks the browser once")

	button.set("way", "by_hand")
	button.call("_refresh")
	button.pressed.emit()
	_check(button.get("asked") == 1 and told.size() == 1 and button.visible, "says how on an iPhone")
	button.queue_free()

	change_scene_to_file("res://ui/scenes/LoginScreen.tscn")
	for i in 6:
		await process_frame
	var on_login := current_scene.find_child("InstallButton", true, false) as Button
	_check(on_login != null and not on_login.visible, "on the login, hidden outside the browser")
	if _failures.is_empty():
		print("INSTALL_BUTTON_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)
