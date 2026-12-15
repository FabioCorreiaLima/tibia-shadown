extends SceneTree
## Two copies of the game share the town: one hosts, one joins, and each must
## receive the other's position.
##   godot --headless --path . --script res://tests/network_test.gd -- host
##   godot --headless --path . --script res://tests/network_test.gd -- join
## Prints NETWORK_TEST_PASSED <role> on success.

var _role := "host"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_role = args[0]
	_run.call_deferred()


func _run() -> void:
	var net := root.get_node("NetworkManager")
	net.local_name = "Teste_" + _role
	var err: String = net.host(7791) if _role == "host" else net.join("127.0.0.1", 7791)
	if not err.is_empty():
		printerr("NETWORK_TEST_FAILED: ", err)
		quit(1)
		return
	var mine := Vector2(100, 200) if _role == "host" else Vector2(300, 400)
	var expected := Vector2(300, 400) if _role == "host" else Vector2(100, 200)
	for i in 300:
		net.send_state(mine)
		await create_timer(0.05).timeout
		for state in net.remote_players.values():
			if state["pos"] == expected:
				print("NETWORK_TEST_PASSED ", _role, " saw ", state["name"])
				# keep talking for a moment so the other side hears us too
				for k in 40:
					net.send_state(mine)
					await create_timer(0.05).timeout
				net.leave()
				quit(0)
				return
	printerr("NETWORK_TEST_FAILED: ", _role, " saw nobody")
	quit(1)
