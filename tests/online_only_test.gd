extends SceneTree
## The game is only played online: without the connection the portal stays shut,
## and a hunt that already started keeps a record to report later.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/online_only_test.gd
## Prints "ONLINE_ONLY_TEST_PASSED" and exits 0 on success.

const TOWN := "res://world/town/hub_world.tscn"
const STAGE := {"id": "dark_forest", "title": "Floresta Sombria", "scene": "res://world/stages/dark_forest.tscn"}

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		printerr("ONLINE_ONLY_TEST_FAILED: ", label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await process_frame
	var net: Node = root.get_node("NetworkManager")
	var reply: Dictionary = await net.stage.enter("dark_forest")
	_check(not reply.ok and reply.message == net.OFFLINE_TEXT, "no stage opens without a connection")

	_check(change_scene_to_file(TOWN) == OK, "town opens")
	await _frames(6)
	var town := current_scene
	town.trips.choose_stage(STAGE)
	_check(not town.trips.is_portal_open(), "the portal doesn't open without a connection")
	# The connection drops with the portal already open.
	var portal: Node2D = town.get_node("Portal")
	portal.open(STAGE, 0)
	town.player.global_position = portal.global_position + Vector2(0, 8)
	await _frames(3)
	_check(not portal.is_open() and town.player.modulate.a == 1.0, "the portal turns the player back")
	_check(current_scene == town and not town.trips.leaving, "the player stays in town and can try again")
	net.set_status("Reconectando...")
	var status := town.find_child("NetStatusLabel", true, false) as Label
	_check(status.text == "Reconectando...", "the panel shows the reconnection, got %s" % status.text)

	# Entered online: the stage still opens the record used if the connection drops.
	var api: Node = root.get_node("ApiClient")
	api.base_url = "http://127.0.0.1:9"
	api.stages.run = {"stage_id": "old", "run_id": "old"}
	net.stage.current = "dark_forest"
	_check(change_scene_to_file(STAGE["scene"]) == OK, "stage opens")
	await _frames(4)
	_check(api.stages.run.is_empty(), "the stage asks the server for a new record")
	net.stage.current = ""
	if _failures.is_empty():
		print("ONLINE_ONLY_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)
