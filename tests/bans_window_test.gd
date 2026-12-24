extends SceneTree
## The GM's bans: only a GM sees the button, nobody is banned without a name
## and a reason, and each banned account has its line.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/bans_window_test.gd
## Prints "BANS_WINDOW_TEST_PASSED" and exits 0 on success.

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		printerr("BANS_WINDOW_TEST_FAILED: ", label)


func _run() -> void:
	await process_frame
	var api := root.get_node("ApiClient")
	api.base_url = "http://127.0.0.1:1"
	api.token = "test"
	for gm: bool in [false, true]:
		api.active_player = {"id": 1, "isGm": gm}
		var screen: CanvasLayer = (load("res://ui/scenes/options_menu.tscn") as PackedScene).instantiate()
		root.add_child(screen)
		await process_frame
		var button := screen.find_child("BansButton", true, false) as Button
		_check((button != null) == gm, "the button is there only for a GM (%s)" % gm)
		if button != null:
			button.pressed.emit()
			await process_frame
			_check_window(screen.find_child("BansWindow", true, false))
		screen.queue_free()
		await process_frame
	if _failures.is_empty():
		print("BANS_WINDOW_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


func _check_window(window: Node) -> void:
	var ban := window.find_child("BanButton", true, false) as Button
	for case: Array in [["", "", true], ["Ana", "", true], ["", "Trapaça", true], ["Ana", "Trapaça", false]]:
		for field: Array in [["BanCharacter", case[0]], ["BanReason", case[1]]]:
			var line := window.find_child(field[0], true, false) as LineEdit
			line.text = field[1]
			line.text_changed.emit(line.text)
		_check(ban.disabled == case[2], "name '%s', reason '%s'" % [case[0], case[1]])
	ban.pressed.emit()
	_check(window.find_child("ConfirmYes", true, false) != null, "asks before banning")
	window.show_bans([
		{"userId": 7, "characters": ["Ana", "Bia"], "until": "2026-12-31T10:00:00.000Z", "reason": "Trapaça", "addressUntil": "2026-12-30T10:00:00.000Z"},
		{"userId": 8, "characters": [], "until": "2027-01-02T10:00:00.000Z", "reason": null, "addressUntil": null}])
	var list := window.find_child("BanList", true, false)
	_check(list.get_child_count() == 2 and list.find_child("Lift_7", true, false) != null, "one line for each account")
	_check((list.get_child(0).get_child(0) as Label).text == "Ana, Bia\nAté 31/12/2026  •  IP até 30/12/2026\nTrapaça", "says who, until when and why")
