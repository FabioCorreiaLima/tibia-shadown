extends SceneTree
## End-to-end check of ApiClient against a running API.
## Usage: godot --headless --script res://tests/api_client_test.gd -- http://127.0.0.1:3456

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var api: Node = root.get_node("ApiClient")
	api.base_url = args[0] if args.size() > 0 else "http://127.0.0.1:3456"
	var email := "teste%d@example.com" % Time.get_ticks_usec()

	var reg: Dictionary = await api.register(email, "senha123", "Fabio")
	_check(reg.ok and api.is_logged_in(), "register: %s" % reg.error)
	var bad: Dictionary = await api.login(email, "errada1")
	_check(not bad.ok and bad.status == 401, "wrong password should be 401, got %d" % bad.status)
	var good: Dictionary = await api.login(email, "senha123")
	_check(good.ok, "login: %s" % good.error)

	var linked: Dictionary = await api.ensure_player_for_class("knight", "Fabio")
	_check(linked.ok and int(api.active_player.get("id", 0)) > 0, "ensure player: %s" % linked.error)
	var again: Dictionary = await api.ensure_player_for_class("knight", "Fabio")
	_check(again.ok and again.data.id == linked.data.id, "second ensure should reuse the character")

	var synced: Dictionary = await api.sync_active_player()
	_check(synced.ok, "first sync uploads the local save: %s" % synced.error)
	var state: Dictionary = await api.request("GET", "/players/%d/state" % int(api.active_player.id))
	_check(state.ok and state.data.state.has("player"), "server should hold the save")

	var unstarted: Dictionary = await api.report_stage_run("dark_forest", true, 15)
	_check(not unstarted.ok, "a run that was not started should not count")
	var started: Dictionary = await api.start_stage_run("dark_forest")
	_check(started.ok, "start run: %s" % started.error)
	var run: Dictionary = await api.report_stage_run("dark_forest", true, 15)
	# The server timed it at a few seconds, so it can't count as cleared.
	_check(run.ok and int(run.data.runs) == 1 and int(run.data.clears) == 0, "stage run: %s" % run.error)

	api.base_url = "http://127.0.0.1:9"
	var down: Dictionary = await api.request("GET", "/stages", null, false)
	_check(not down.ok and down.status == 0 and api.offline, "unreachable server should report status 0")

	print("API_CLIENT_TEST_PASSED")
	quit(0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error("API_CLIENT_TEST_FAILED: " + message)
		print("API_CLIENT_TEST_FAILED: " + message)
		quit(1)
