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

	var hero := "Heroi %s" % _letters(Time.get_ticks_usec())
	var reg: Dictionary = await api.register(email, "senha123", hero, "paladin")
	_check(reg.ok and api.is_logged_in(), "register: %s" % reg.error)
	_check(int(api.active_player.get("id", 0)) > 0, "register should return the first character")
	var cls: String = await api.class_for_player(api.active_player)
	_check(cls == "paladin", "first character should be a paladin, got %s" % cls)
	var taken: Dictionary = await api.register("outro%s" % email, "senha123", hero, "knight")
	_check(not taken.ok and taken.status == 409, "a taken name should be 409, got %d" % taken.status)
	var worlds: Dictionary = await api.list_servers()
	_check(worlds.ok, "list worlds: %s" % worlds.error)
	var bad: Dictionary = await api.login(email, "errada1")
	_check(not bad.ok and bad.status == 401, "wrong password should be 401, got %d" % bad.status)
	var good: Dictionary = await api.login(email, "senha123")
	_check(good.ok, "login: %s" % good.error)

	var players: Dictionary = await api.list_players()
	_check(players.ok and players.data.items.size() == 1, "login should see the one character")
	var second: Dictionary = await api.create_player("Segundo %s" % _letters(Time.get_ticks_usec() + 7), "druid")
	_check(second.ok and second.status == 201, "create second character: %s" % second.error)
	api.select_player(players.data.items[0])

	var saves: Node = root.get_node("DataPersistenceManager")
	saves.set_meta_upgrade_currency(999)
	var synced: Dictionary = await api.sync_active_player("paladin")
	_check(synced.ok, "first sync saves a fresh game: %s" % synced.error)
	_check(saves.get_meta_upgrade_currency() != 999, "a new character must not inherit another save")
	_check(saves.get_current_class() == "paladin", "current class should follow the character")
	var state: Dictionary = await api.request("GET", "/players/%d/state" % int(api.active_player.id))
	_check(state.ok and state.data.state.has("player"), "server should hold the save")

	var unstarted: Dictionary = await api.report_stage_run("dark_forest", true, 15)
	_check(not unstarted.ok, "a run that was not started should not count")
	var started: Dictionary = await api.start_stage_run("dark_forest")
	_check(started.ok, "start run: %s" % started.error)
	var run: Dictionary = await api.report_stage_run("dark_forest", true, 15)
	# The server timed it at a few seconds, so it can't count as cleared.
	_check(run.ok and int(run.data.runs) == 1 and int(run.data.clears) == 0, "stage run: %s" % run.error)

	# Forgot password: the server answers the same for any address, and a
	# wrong code is refused.  The full reset is covered by the API tests.
	var asked: Dictionary = await api.forgot_password(email)
	_check(asked.ok and asked.status == 202, "forgot password: %d %s" % [asked.status, asked.error])
	var nobody: Dictionary = await api.forgot_password("ninguem_%s" % email)
	_check(nobody.ok and nobody.status == 202, "unknown address should also get 202, got %d" % nobody.status)
	var wrong: Dictionary = await api.reset_password(email, "000000", "outrasenha")
	_check(not wrong.ok and wrong.status == 400, "a wrong code should be 400, got %d" % wrong.status)

	api.base_url = "http://127.0.0.1:9"
	var down: Dictionary = await api.request("GET", "/stages", null, false)
	_check(not down.ok and down.status == 0 and api.offline, "unreachable server should report status 0")

	print("API_CLIENT_TEST_PASSED")
	quit(0)


func _letters(n: int) -> String:
	var out := ""
	while n > 0:
		out += char(97 + n % 26)
		n /= 26
	return out.substr(0, 8)


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error("API_CLIENT_TEST_FAILED: " + message)
		print("API_CLIENT_TEST_FAILED: " + message)
		quit(1)
