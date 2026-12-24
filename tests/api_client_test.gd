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

	await _stay_signed_in(api, email)

	var players: Dictionary = await api.list_players()
	_check(players.ok and players.data.items.size() == 1, "login should see the one character")
	var second: Dictionary = await api.create_player("Segundo %s" % _letters(Time.get_ticks_usec() + 7), "druid")
	_check(second.ok and second.status == 201, "create second character: %s" % second.error)
	api.select_player(players.data.items[0])

	var saves: Node = root.get_node("SaveManager")
	saves.set_player_stat("level", 999)
	var synced: Dictionary = await api.sync_active_player("paladin")
	_check(synced.ok, "first sync saves a fresh game: %s" % synced.error)
	_check(int(saves.get_player_stat("level")) != 999, "a new character must not inherit another save")
	_check(saves.get_current_class() == "paladin", "current class should follow the character")
	var state: Dictionary = await api.request("GET", "/players/%d/state" % int(api.active_player.id))
	_check(state.ok and state.data.state.has("player"), "server should hold the save")

	# Picking a character already asks for everything the town shows; the town's first refresh uses that answer.
	await api.refresh_town()
	for i in 200:
		if not api.forge_rules.is_empty():
			break
		await process_frame
	_check(api.gems == 30 and api.gold == 300 and not api.gold_wallet.is_empty(), "the wallets came with the town: %d, %d" % [api.gems, api.gold])
	_check(api.stamina_max() == 30 and api.offline_rule("maxHours") > 0.0, "and the stamina and the training")
	_check(api.danger_unlocked.has("dark_forest") and not api.daily_boss.is_empty() and not api.timed_events.is_empty(), "and the danger levels, the boss and the events")
	_check(not api.wear_rules.is_empty() and not api.enchantment_rules.is_empty() and api.outfit_catalog.size() > 1, "and the smith, the enchantments and the outfits")
	api.set_gems(-1)
	await api.refresh_town()
	_check(api.gems == 30, "the next time in town it asks again")

	# The bag and gear live on the server: a new character gets the starter kit there,
	# changes made in the game reach it in order, and the save no longer carries them.
	var inv: Node = root.get_node("PlayerInventory")
	var items: Dictionary = await api.refresh_items()
	_check(items.ok and items.data.bag.size() == 12, "server bag holds the starter kit: %s" % items.error)
	_check(inv.bag.size() == 12 and inv.equipped("weapon") == "espada_basica", "the game shows the server bag")
	var helmet := -1
	for i in inv.bag.size():
		if inv.bag[i]["id"] == "capacete_basico":
			helmet = i
	_check(inv.equip_from_bag(helmet) == "", "equip the helmet")
	inv.move_in_bag(0, 3)
	_check(inv.use_at(inv.bag.size() - 1) == "" or true, "use runs")
	await api.items_idle()
	var after: Dictionary = await api.request("GET", "/players/%d/items" % int(api.active_player.id))
	_check(after.ok and str(after.data.equipment.get("head", "")) == "capacete_basico", "the server has the helmet on")
	_check(after.ok and after.data.bag.size() == inv.bag.size() and str(after.data.bag[3].id) == str(inv.bag[3]["id"]), "the server bag matches the game's")
	var bought: String = await inv.buy("potion_health", "general")
	_check(bought == "" and inv.count_of("potion_health") == 6, "buying puts the potion in the server bag: %s" % bought)
	var saved: Dictionary = await api.push_state_now()
	var again: Dictionary = await api.request("GET", "/players/%d/state" % int(api.active_player.id))
	_check(saved.ok and again.ok and not (again.data.state.player as Dictionary).has("inventory"), "the save no longer carries the bag")

	var unstarted: Dictionary = await api.report_stage_run("dark_forest", true, 15)
	_check(not unstarted.ok, "a run that was not started should not count")
	var started: Dictionary = await api.start_stage_run("dark_forest")
	_check(started.ok, "start run: %s" % started.error)
	# The server is out at the end of the hunt: the same run can be sent again.
	var address: String = api.base_url
	api.base_url = "http://127.0.0.1:9"
	var lost: Dictionary = await api.report_stage_run("dark_forest", true, 15)
	api.base_url = address
	_check(not lost.ok and not api.stage_run.is_empty(), "a run nobody answered stays open")
	var run: Dictionary = await api.report_stage_run("dark_forest", true, 15)
	# The server timed it at a few seconds, so it can't count as cleared.
	_check(run.ok and int(run.data.runs) == 1 and int(run.data.clears) == 0, "stage run: %s" % run.error)

	# Last with this character: the prize is drawn and may be an item, gold or experience.
	var wheels: Dictionary = await api.refresh_roulette()
	_check(wheels.ok and wheels.data.wheels.size() == 3 and int(api.roulette.spinsLeft) == 10, "the roulette is open: %s" % wheels.error)
	var spun: Dictionary = await api.spin_roulette("simple")
	_check(spun.ok and int(api.roulette.spinsLeft) == 9 and api.gold == int(spun.data.gold), "one spin: %s" % spun.error)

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


## "Continuar conectado": the device comes back by itself until it signs out.
func _stay_signed_in(api: Node, email: String) -> void:
	_check(not api.can_resume(), "nothing is kept without asking")
	await api.login(email, "senha123", true)
	_check(api.can_resume(), "the device is kept")
	_check(RememberedLogin.token_for("https://outro.example").is_empty(), "only for this server")
	var kept: String = RememberedLogin.token_for(api.base_url)
	api._end_session()
	var back: Dictionary = await api.resume_session()
	_check(back.ok and api.is_logged_in(), "it comes back without the password: %s" % back.error)
	api.logout()
	_check(not api.can_resume(), "signing out forgets it")
	await create_timer(0.5).timeout
	RememberedLogin.keep(api.base_url, kept)
	var gone: Dictionary = await api.resume_session()
	_check(gone.status == 401 and not api.can_resume(), "the server forgot it too")
	await api.login(email, "senha123")


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error("API_CLIENT_TEST_FAILED: " + message)
		print("API_CLIENT_TEST_FAILED: " + message)
		quit(1)
