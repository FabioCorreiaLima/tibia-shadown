extends SceneTree
## The feedback window: opens from the character screen and from the options,
## only sends a message of the right size and keeps the text when it fails.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/feedback_test.gd
## Prints "FEEDBACK_TEST_PASSED" and exits 0 on success.

const SCREENS := ["res://ui/scenes/profile_screen.tscn", "res://ui/scenes/options_menu.tscn"]

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		printerr("FEEDBACK_TEST_FAILED: ", label)


func _run() -> void:
	await process_frame
	for path: String in SCREENS:
		var screen: CanvasLayer = (load(path) as PackedScene).instantiate()
		root.add_child(screen)
		await process_frame
		(screen.find_child("FeedbackButton", true, false) as Button).pressed.emit()
		await process_frame
		var window := screen.find_child("FeedbackWindow", true, false) as CanvasLayer
		_check(window != null and window.layer > screen.layer, "%s opens it on top" % path)
		if window != null:
			await _check_window(window)
		screen.queue_free()
		await process_frame
	if _failures.is_empty():
		print("FEEDBACK_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


func _check_window(window: CanvasLayer) -> void:
	var text := window.find_child("FeedbackText", true, false) as TextEdit
	var send := window.find_child("SendFeedbackButton", true, false) as Button
	_check(send.disabled, "nothing written, nothing to send")
	for case: Array in [["   oi   ", true], ["O portal travou", false], ["a".repeat(1001), true], ["Quero mais fases", false]]:
		text.text = case[0]
		text.text_changed.emit()
		_check(send.disabled == case[1], "%d letters" % str(case[0]).length())
	# No character is playing in this test, so the server is not even asked.
	send.pressed.emit()
	await process_frame
	_check(is_instance_valid(window) and text.text == "Quero mais fases" and not send.disabled, "a failure keeps the text to try again")
