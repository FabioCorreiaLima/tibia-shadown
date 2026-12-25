extends SceneTree
## Checks the live arena: the server's message opens the scene with both
## fighters, nobody moves before the countdown ends, spells are asked to the
## server and recharge when it takes them, life follows the server, and the
## result leads back to town.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/duel_arena_test.gd
## Prints "DUEL_ARENA_TEST_PASSED" and exits 0 on success.

const TOWN := "res://world/town/hub_world.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file(TOWN)
	await _frames(6)
	var net: Node = root.get_node("NetworkManager")
	_check_queue(net)
	net._handle(_start_message())
	await _until(func() -> bool: return current_scene != null and current_scene.name == "DuelArena")
	if current_scene == null or current_scene.name != "DuelArena":
		_fail("arena_start deveria abrir a arena")
	else:
		await _check_arena(net, current_scene)
		_check_results()
	if _failures.is_empty():
		print("DUEL_ARENA_TEST_PASSED")
		quit(0)
	else:
		for failure in _failures:
			printerr("DUEL_ARENA_TEST_FAILED: ", failure)
		quit(1)


func _check_queue(net: Node) -> void:
	# Duels open with the level.
	root.get_node("SaveManager").set_class_stat(root.get_node("PlayerInventory").vocation_id(), "level", root.get_node("ApiClient").unlocks.level_for("duel"))
	current_scene.windows.duels.open_duels()
	var button := current_scene.find_child("LookForOpponent", true, false) as Button
	if button == null or button.text != "Procurar adversário":
		_fail("a janela de duelos deveria ter o botão Procurar adversário")
		return
	net._handle({"t": "arena_waiting", "waiting": true})
	if not button.text.begins_with("Procurando"):
		_fail("na fila o botão deveria dizer que está procurando, diz %s" % button.text)


func _check_arena(net: Node, arena: Node) -> void:
	await _frames(3)
	var own: Node2D = arena.player
	if own.global_position.distance_to(Vector2(208, 456)) > 1.0 or arena.opponent.position.distance_to(Vector2(208, 120)) > 1.0:
		_fail("cada um deveria começar no seu lugar: %s e %s" % [own.global_position, arena.opponent.position])
	if own.input.enabled:
		_fail("ninguém anda antes da contagem acabar")
	if arena.hud.buttons.size() != 5:
		_fail("deveriam aparecer o ataque e quatro magias, vieram %d" % arena.hud.buttons.size())

	net._handle(_state_message(0, 119000, 500, 300))
	await _frames(2)
	if not own.input.enabled:
		_fail("depois da contagem o jogador deveria andar")
	var life := arena.find_child("Life_2", true, false) as ProgressBar
	if int(life.value) != 300:
		_fail("a vida do outro deveria ser a do servidor (300), é %d" % int(life.value))
	if absf(own.movement.max_speed - 100.0) > 0.01:
		_fail("na arena os dois andam na velocidade do servidor, veio %s" % own.movement.max_speed)

	var button: Control = arena.hud.buttons["exori hur"]
	net._handle({"t": "arena_cast", "by": 2, "spell": "exori hur", "kind": "bolt", "x": 208, "y": 120, "tx": 208, "ty": 456})
	if not button.is_ready():
		_fail("a magia do outro não gasta a recarga da minha")
	net._handle({"t": "arena_cast", "by": 1, "spell": "exori hur", "kind": "bolt", "x": 208, "y": 456, "tx": 208, "ty": 120})
	if button.is_ready():
		_fail("a magia que o servidor aceitou deveria recarregar")
	for kind in [["attack", "strike"], ["exori", "burst"], ["utamo tempo", "guard"], ["exura ico", "heal"], ["exori", "mark"]]:
		net._handle({"t": "arena_cast", "by": 1, "spell": kind[0], "kind": kind[1], "x": 208, "y": 456, "tx": 208, "ty": 400})
	net._handle({"t": "arena_hit", "on": 2, "spell": "exori hur", "amount": 25, "crit": true, "left": 275})
	net._handle({"t": "arena_hit", "on": 1, "spell": "attack", "amount": 9, "crit": false, "left": 491})
	net._handle({"t": "arena_heal", "on": 1, "amount": 9, "left": 500})
	await _frames(5)

	net._handle({"t": "arena_end", "winner": 1, "reason": "ko", "counted": true,
		"duel": {"winnerId": 5, "goldGained": 20, "goldBalance": null, "points": {"win": 3, "draw": 1}}})
	await _frames(2)
	if arena.find_child("ArenaResult", true, false) == null or own.input.enabled:
		_fail("o fim deveria mostrar o resultado e parar o jogador")
	arena.hud.left.emit()
	await _until(func() -> bool: return current_scene != null and current_scene.name == "HubWorld")
	if current_scene == null or current_scene.name != "HubWorld":
		_fail("o resultado deveria levar de volta à cidade")


func _check_results() -> void:
	var hud: GDScript = load("res://world/duel_arena/duel_arena_hud.gd")
	var won: PackedStringArray = hud.result_lines({"winner": 2, "reason": "time", "counted": true, "gold": 20, "points": {"win": 3}}, 2)
	if won[0] != "Você venceu!" or not won[-1].contains("+3 pontos") or not won[-1].contains("20 de ouro"):
		_fail("texto de quem venceu errado: %s" % won)
	var early: PackedStringArray = hud.result_lines({"winner": 1, "reason": "left", "counted": false}, 1)
	if not early[-1].contains("não contou"):
		_fail("uma luta que não contou deveria dizer isso: %s" % early)


func _start_message() -> Dictionary:
	var spells := [
		{"key": "attack", "kind": "strike", "power": 0.7, "cooldown": 700, "range": 58},
		{"key": "exori hur", "kind": "bolt", "power": 0.9, "cooldown": 4000, "speed": 300, "range": 320},
		{"key": "exori", "kind": "burst", "power": 1.3, "cooldown": 5000, "radius": 90},
		{"key": "utamo tempo", "kind": "guard", "share": 0.5, "duration": 4000, "cooldown": 14000},
		{"key": "exura ico", "kind": "heal", "share": 0.15, "cooldown": 12000},
	]
	var fighters := _fighters(500, 500)
	fighters[0].merge({"id": 5, "name": "Lia", "level": 10, "vocation": "Knight", "outfit": "", "spells": spells})
	fighters[1].merge({"id": 77, "name": "Teo", "level": 9, "vocation": "Knight", "outfit": "", "spells": spells})
	return {"t": "arena_start", "you": 1, "countdownMs": 5000, "fightMs": 120000, "walkSpeed": 100, "fighters": fighters,
		"map": {"width": 416, "height": 512, "walls": [[0, 0, 416, 64], [0, 496, 416, 16], [0, 0, 16, 512], [400, 0, 16, 512], [112, 176, 32, 32]]}}


func _state_message(to_start: int, left: int, own_life: int, other_life: int) -> Dictionary:
	return {"t": "arena_state", "toStart": to_start, "left": left, "fighters": _fighters(own_life, other_life)}


func _fighters(own_life: int, other_life: int) -> Array:
	return [
		{"x": 208, "y": 456, "dir": "up", "anim": "idle", "hp": own_life, "max": 500, "guard": false},
		{"x": 208, "y": 120, "dir": "down", "anim": "idle", "hp": other_life, "max": 500, "guard": false},
	]


func _until(condition: Callable) -> void:
	for i in 300:
		if condition.call():
			return
		await create_timer(0.02).timeout


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _fail(message: String) -> void:
	_failures.append(message)
