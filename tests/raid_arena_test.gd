extends SceneTree
## The arena of the invasion's boss: it opens from what the server sent, the
## boss walks and hurts, hits only ask the server, and it ends well.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/raid_arena_test.gd
## Prints "RAID_ARENA_TEST_PASSED" and exits 0 on success.

const ARENA := "res://world/raid_arena/raid_arena.tscn"
const MAP := {"width": 640, "height": 640, "walls": [
	[0, 0, 640, 64], [0, 624, 640, 16], [0, 0, 16, 640], [624, 0, 16, 640],
	[144, 192, 32, 32], [464, 192, 32, 32], [144, 432, 32, 32], [464, 432, 32, 32]]}

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		printerr("RAID_ARENA_TEST_FAILED: ", label)


func _run() -> void:
	await process_frame
	var net: Node = root.get_node("NetworkManager")
	_check_messages()
	var arena := await _open(net)
	await _check_fight(arena, net)
	await _check_potions(arena)
	net.raid.ended.emit(true)
	net.raid.rewarded.emit(150, 3, {})
	await process_frame
	var prize := arena.find_child("Prize", true, false) as Label
	_check(prize != null and prize.text == "Pela invasão: 150 de ouro e 3 gemas", "the prize shows with the victory")
	_check(not arena.boss.visible, "the boss is gone")
	_check(arena.player.get_node("Abilities").process_mode == Node.PROCESS_MODE_DISABLED, "weapons rest after the end")

	arena = await _open(net)
	arena.player.health_component.damage(100000.0)
	await process_frame
	await process_frame
	_check((arena.find_child("Message", true, false) as Label).text.begins_with("Você caiu!"), "falling says the portal stays open")
	await create_timer(arena.FALL_SECONDS + 0.2).timeout
	_check(net.raid.arena.is_empty(), "who falls leaves the arena")
	if _failures.is_empty():
		print("RAID_ARENA_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


func _opening() -> Dictionary:
	return load("res://autoload/network/server_messages.gd").raid_arena({
		"id": 9, "boss": "ossuary_king", "x": 320, "y": 480, "hp": 900, "max": 1000,
		"endsAt": Time.get_unix_time_from_system() * 1000.0 + 300000.0, "you": {"x": 320, "y": 560}, "map": MAP,
	})


func _check_messages() -> void:
	var messages: GDScript = load("res://autoload/network/server_messages.gd")
	_check(messages.raid_arena({"id": 1}).is_empty(), "an arena without a map is refused")
	_check(_opening()["pos"] == Vector2(320, 480), "the boss's place is read")


func _open(net: Node) -> Node:
	net.raid.arena = _opening()
	change_scene_to_file(ARENA)
	await process_frame
	await process_frame
	await process_frame
	return current_scene


func _check_potions(arena: Node) -> void:
	var inventory: Node = root.get_node("PlayerInventory")
	var health: Node = arena.player.health_component
	inventory.bag = [{"id": "potion_strong_health", "qty": 1}, {"id": "potion_health", "qty": 2}]
	inventory.changed.emit()
	var button := arena.find_child("PotionButton", true, false) as Button
	health.current_health = health.max_health
	health.health_changed.emit()
	button.drink()
	_check(inventory.count_of("potion_health") == 2, "full life has nothing to heal, so the button is off")
	health.current_health = health.max_health * 0.25
	health.health_changed.emit()
	button.drink()
	_check(is_equal_approx(health.current_health, health.max_health * 0.65), "40%% of the life comes back, got %s of %s" % [health.current_health, health.max_health])
	_check(inventory.count_of("potion_health") == 1 and inventory.count_of("potion_strong_health") == 1, "the weak one is spent first")
	button.drink()
	_check(inventory.count_of("potion_health") == 1, "it rests before the next")
	inventory.bag = []
	inventory.changed.emit()
	_check(not button.visible, "no potion, no button")
	health.current_health = health.max_health
	await process_frame


func _check_fight(arena: Node, net: Node) -> void:
	_check(arena.boss.boss_data.enemy_id == "ossuary_king", "the boss is the one the server sent")
	_check(arena.player.get_node("Abilities").process_mode != Node.PROCESS_MODE_DISABLED, "the weapons are on")
	var life := arena.find_child("BossLife", true, false) as ProgressBar
	_check(is_equal_approx(life.value, 900.0) and is_equal_approx(life.max_value, 1000.0), "the bar shows the shared life")
	var sent: Array = []
	arena.boss.hit_sent.connect(func(id: int) -> void: sent.append(id))
	_check(HealthComponent.hit(arena.boss, 6.0) != HealthComponent.CANT_BE_HURT and sent == [9], "a blow asks the server: %s" % str(sent))
	_check(is_equal_approx(arena.boss.life(), 900.0), "the life only drops when the server says so")
	net.room.players[88] = {"pos": Vector2(300, 520), "name": "Bia", "vocation": "druid", "anim": ""}
	net.room.players_changed.emit()
	await process_frame
	_check(arena.find_child("Remote_88", true, false) != null, "another fighter shows up")
	_check((arena.find_child("Fighters", true, false) as Label).text == "2 lutando", "it counts who fights")
	net._handle({"t": "raid_blows", "blows": [[88, 9], [77, 9], [88, 5], "x"]})
	var blows: Node = arena.get_node("RaidBlows")
	_check(blows.get_child_count() == 1, "only a known fighter on the boss shows a shot: %d" % blows.get_child_count())
	_check(arena.find_child("Remote_88", true, false).is_attacking(), "the other fighter strikes")
	var shot: WeakRef = weakref(blows.get_child(0))
	await create_timer(1.0).timeout
	_check(shot.get_ref() == null, "the shot ends on the boss")
	_check(is_equal_approx(arena.boss.life(), 900.0), "a shown blow takes no life")
	net.room.players.clear()
	net.raid.boss_changed.emit({"pos": Vector2(320, 500), "hp": 400.0, "max": 1000.0})
	_check(is_equal_approx(arena.boss.life(), 400.0), "the server's life reaches the boss")
	var health: HealthComponent = arena.player.health_component
	var full := health.max_health
	var waited := 0.0
	while health.current_health >= full and waited < 12.0:
		await create_timer(0.1).timeout
		waited += 0.1
	_check(health.current_health < full, "the boss hurts the player with its attacks")
	_check(arena.boss.position.distance_to(Vector2(320, 500)) < 2.0, "the boss walks to where the server has it")
