extends SceneTree
## The "new version" button: hidden until the page says there is a newer game,
## on the login and in the town only, and one tap opens the new game once.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/update_notice_test.gd
## Prints "UPDATE_NOTICE_TEST_PASSED" and exits 0 on success.

const SCREENS := ["res://ui/scenes/LoginScreen.tscn", "res://world/town/hub_world.tscn"]

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		printerr("UPDATE_NOTICE_TEST_FAILED: ", label)


func _run() -> void:
	await process_frame
	await _check_button()
	for path: String in SCREENS:
		change_scene_to_file(path)
		for i in 6:
			await process_frame
		var notice := current_scene.find_child("UpdateNotice", true, false) as Button
		_check(notice != null, "%s has the button" % path)
		_check(notice != null and not notice.visible, "%s hides it with no news" % path)
	if _failures.is_empty():
		print("UPDATE_NOTICE_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


func _check_button() -> void:
	# Built at run time: the class uses autoloads, which a test script can't name.
	var fake := GDScript.new()
	fake.source_code = """extends "res://ui/scripts/update_notice.gd"
var news := false
var opened := 0
func _has_new_version() -> bool: return news
func _open_new_version() -> void: opened += 1
"""
	fake.reload()
	var notice: Button = fake.new()
	root.add_child(notice)
	_check(not notice.visible, "hidden without a new version")
	notice.set("news", true)
	notice.call("_refresh")
	_check(notice.visible, "shown when the site has a new version")
	notice.pressed.emit()
	await process_frame
	_check(notice.get("opened") == 1, "one tap opens the new game")
	_check(notice.disabled, "a second tap does nothing")
	notice.queue_free()
	_check(fake.call("_is_newer", 12, "11"), "a newer app is news")
	_check(not fake.call("_is_newer", 11, "11"), "the same app is not")
	_check(not fake.call("_is_newer", 12, ""), "an app without a number is not compared")
