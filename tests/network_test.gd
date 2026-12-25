extends SceneTree
## Two copies of the game meet in the online town through the game server.
## Start the test server first (cd tibia-back-end; npx tsx tests/e2e/memory-server.ts 3456),
## then run both at the same time:
##   godot --headless --path . --script res://tests/network_test.gd -- a http://127.0.0.1:3456
##   godot --headless --path . --script res://tests/network_test.gd -- b http://127.0.0.1:3456
## Prints NETWORK_TEST_PASSED <role> on success.

## The town's "spawn" in hub_layout.json, and where each game walks to.
const SPAWN := Vector2(608, 690)
const EAST := Vector2(640, 690)
const WEST := Vector2(570, 694)

var _role := "a"
var _heard := ""
var _corrected := Vector2.INF
var _recorded := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_role = args[0]
	_run.call_deferred(args[1] if args.size() > 1 else "http://127.0.0.1:3456")


func _run(base_url: String) -> void:
	var api: Node = root.get_node("ApiClient")
	api.base_url = base_url
	var net: Node = root.get_node("NetworkManager")
	var other := "b" if _role == "a" else "a"
	var stamp := Time.get_unix_time_from_system()
	var tag := ""
	for i in 6:
		tag += char(97 + randi() % 26)
	var hero := "Teste %s %s" % [_role.to_upper(), tag]
	var reg: Dictionary = await api.account.register("rede_%s_%d_%d@example.com" % [_role, stamp, randi() % 100000], "senha123", hero, "knight")
	_check(reg.ok, "register: %s" % reg.get("error", ""))
	# The sign-up already made the character and picked it.
	_check(api.has_active_player(), "sign-up should leave the new character selected")

	net.chat.received.connect(func(_c: String, n: String, t: String) -> void: _heard += "%s|%s\n" % [n, t])
	net.room.position_corrected.connect(func(p: Vector2) -> void: _corrected = p)
	var err: String = net.connect_online()
	_check(err.is_empty(), err)
	await _until(func() -> bool: return net.is_online(), 5.0, "never got into the world")
	_check(_corrected == SPAWN, "welcome should place us at the town spawn, got %s" % _corrected)

	# Walk a few steps so the other game sees us move.
	var mine := SPAWN
	var target := EAST if _role == "a" else WEST
	for i in 30:
		mine = mine.move_toward(target, 9.0)
		net.room.send_state(mine, "walkright" if _role == "a" else "walkleft")
		await create_timer(0.1).timeout
	net.room.send_state(mine, "idleright" if _role == "a" else "idleleft")

	var expected := WEST if _role == "a" else EAST
	await _until(func() -> bool:
		for p in net.room.players.values():
			if str(p["name"]).begins_with("Teste %s" % other.to_upper()) and (p["pos"] as Vector2).distance_to(expected) < 2.0:
				return true
		return false, 12.0, "never saw the other player arrive")

	net.chat.send("oi do jogador %s" % _role)
	await _until(func() -> bool: return _heard.contains("oi do jogador %s\n" % other), 8.0, "never heard the other player's chat")

	# A teleport across the map is refused and we are put back.
	_corrected = Vector2.INF
	net.room.send_state(Vector2(100, 100), "idledown")
	await _until(func() -> bool: return _corrected == mine, 4.0, "teleport was not corrected")

	# The portal: the server lets us in and starts the clock, then back to town.
	var locked: Dictionary = await net.stage.enter("poison_swamp")
	_check(not locked.ok, "a level 35 stage should be refused")
	var entered: Dictionary = await net.stage.enter("dark_forest")
	_check(entered.ok and net.stage.current == "dark_forest", "enter stage: %s" % str(entered))
	_check(api.stamina.points() == 25, "the stage takes 5 of the 30 stamina, got %d" % api.stamina.points())
	net.stage.recorded.connect(func(r: Dictionary) -> void: _recorded = r)
	_check(net.stage.report_result(true, 9999), "result should go to the server")
	await _until(func() -> bool: return not _recorded.is_empty(), 5.0, "stage result was not recorded")
	_check(not bool(_recorded.get("cleared", true)) and int(_recorded.get("kills", 9999)) < 9999, "the server should refuse an instant clear: %s" % str(_recorded))
	await _until(func() -> bool: return net.stage.current.is_empty(), 3.0, "server did not send us back to town")

	await _go_offline(api, net, other)
	await _fight(net)

	await create_timer(2.0).timeout
	net.leave()
	print("NETWORK_TEST_PASSED ", _role)
	quit(0)


## "b" leaves to hunt offline and comes back; "a" sees it disappear and return.
func _go_offline(api: Node, net: Node, other: String) -> void:
	var sees := func() -> bool:
		return net.room.players.values().any(func(p: Dictionary) -> bool: return str(p["name"]).begins_with("Teste %s" % other.to_upper()))
	await _until(sees, 8.0, "never saw the other player again")
	if _role == "a":
		await _until(func() -> bool: return not sees.call(), 6.0, "who hunts offline should disappear")
		await _until(sees, 6.0, "and be there again afterwards")
		return
	await create_timer(1.0).timeout
	var left: Dictionary = await api.idle.start("dark_forest")
	_check(left.ok and api.idle.is_away() and api.idle.stage_id() == "dark_forest", "leave to hunt offline: %s" % str(left))
	_check(not (await net.stage.enter("dark_forest")).ok, "nobody plays a stage while hunting offline")
	await create_timer(1.5).timeout
	_check(sees.call(), "who is away still sees the town")
	var back: Dictionary = await api.idle.claim()
	_check(back.ok and not api.idle.is_away(), "come back: %s" % str(back))


## Both look for an opponent and meet in the arena: they walk to each other,
## "a" hits "b", and "b" gives up.
func _fight(net: Node) -> void:
	var seen := {"end": {}, "hits": 0, "state": {}}
	net.arena.state_changed.connect(func(state: Dictionary) -> void: seen["state"] = state)
	net.arena.life_changed.connect(func(change: Dictionary) -> void: seen["hits"] += 0 if change["heal"] else 1)
	net.arena.ended.connect(func(end: Dictionary) -> void: seen["end"] = end)
	net.arena.look_for_opponent(true)
	await _until(func() -> bool: return not net.arena.fight.is_empty(), 15.0, "never got into the arena")
	var side := int(net.arena.fight["you"])
	var here: Vector2 = net.arena.fight["fighters"][side - 1]["pos"]
	await _until(func() -> bool: return not seen["state"].is_empty() and seen["state"]["to_start"] <= 0.0, 8.0, "the fight never started")
	var middle := Vector2(here.x, 288.0 + (20.0 if side == 1 else -20.0))
	for i in 30:
		here = here.move_toward(middle, 9.0)
		net.room.send_state(here, "walkup" if side == 1 else "walkdown")
		await create_timer(0.1).timeout
	if _role == "a":
		await _until(func() -> bool:
			net.arena.cast("attack")
			return seen["hits"] > 0, 5.0, "the attack never hit")
	else:
		await _until(func() -> bool: return seen["hits"] > 0, 8.0, "never saw the hit")
		net.arena.leave()
	await _until(func() -> bool: return not seen["end"].is_empty(), 5.0, "the fight never ended")
	var won: bool = int(seen["end"]["winner"]) == side
	_check(won == (_role == "a") and seen["end"]["counted"], "who gives up should lose: %s" % str(seen["end"]))


func _until(condition: Callable, seconds: float, failure: String) -> void:
	var waited := 0.0
	while not condition.call():
		if waited > seconds:
			_check(false, failure)
			return
		await create_timer(0.1).timeout
		waited += 0.1


func _check(ok: bool, message: String) -> void:
	if not ok:
		print("NETWORK_TEST_FAILED %s: %s" % [_role, message])
		quit(1)
