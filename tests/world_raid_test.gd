extends SceneTree
## Checks the world invasion in town: the invaders follow the server's view,
## a hit asks the server instead of taking life, and the weapons switch on
## only while the invasion runs.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/world_raid_test.gd
## Prints "WORLD_RAID_TEST_PASSED" and exits 0 on success.

const TOWN := "res://world/town/hub_world.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var err := change_scene_to_file(TOWN)
	if err != OK:
		_fail("não abriu a cidade (erro %d)" % err)
	else:
		await _frames(6)
		await _check_raid(current_scene)
	if _failures.is_empty():
		print("WORLD_RAID_TEST_PASSED")
		quit(0)
	else:
		for failure in _failures:
			printerr("WORLD_RAID_TEST_FAILED: ", failure)
		quit(1)


func _view(invaders: Array, active := true) -> Dictionary:
	var ends := Time.get_unix_time_from_system() * 1000.0 + 300_000.0
	return {"active": active, "endsAt": ends, "invaders": invaders}


func _check_raid(town: Node) -> void:
	var raid = town.get_node_or_null("RaidLayer")
	if raid == null:
		_fail("a cidade não tem a camada da invasão")
		return
	var abilities: Node = town.player.get_node("Abilities")
	if abilities.process_mode != Node.PROCESS_MODE_DISABLED:
		_fail("fora da invasão as armas deveriam ficar desligadas na cidade")

	# The server's view arrives through the network signal, like online.
	root.get_node("NetworkManager").raid_changed.emit(_view([
		{"id": 1, "pos": Vector2(700, 760), "hp": 400.0, "max": 400.0},
		{"id": 2, "pos": Vector2(860, 760), "hp": 400.0, "max": 400.0},
		{"id": 3, "pos": Vector2(784, 650 + 300), "hp": 120.0, "max": 400.0},
	]))
	await _frames(2)
	if raid.invader_count() != 3:
		_fail("deveriam aparecer 3 invasores, apareceram %d" % raid.invader_count())
	if abilities.process_mode != Node.PROCESS_MODE_INHERIT:
		_fail("durante a invasão as armas deveriam ligar")
	var banner := raid.get_parent().find_child("RaidBanner", true, false) as Label
	if not banner.visible or not banner.text.begins_with("Invasão na praça: 3 monstros"):
		_fail("faixa da invasão errada: %s" % banner.text)

	var first = raid.invader(1)
	var sent: Array = []
	first.hit_sent.connect(func(id: int) -> void: sent.append(id))
	first.take_damage(50.0)
	first.take_damage(50.0)
	if sent != [1]:
		_fail("dois golpes seguidos deveriam mandar só 1 pedido ao servidor: %s" % str(sent))
	if not is_equal_approx(first.life(), 400.0):
		_fail("a vida só cai quando o servidor manda: %s" % first.life())
	if not first.is_in_group(Groups.ENEMY):
		_fail("o invasor deveria ser alvo das armas")

	# The server says one fell and another lost life.
	root.get_node("NetworkManager").raid_changed.emit(_view([
		{"id": 1, "pos": Vector2(700, 760), "hp": 300.0, "max": 400.0},
		{"id": 2, "pos": Vector2(860, 760), "hp": 400.0, "max": 400.0},
	]))
	await _frames(2)
	if raid.invader_count() != 2 or not is_equal_approx(raid.invader(1).life(), 300.0):
		_fail("depois do servidor: %d invasores, vida %s" % [raid.invader_count(), raid.invader(1).life() if raid.invader(1) else -1.0])

	await _check_boss(town, raid)

	root.get_node("NetworkManager").raid_changed.emit({})
	await _frames(25)
	if raid.is_active() or raid.invader_count() != 0:
		_fail("ao acabar a invasão os monstros deveriam sumir")
	if town.get_tree().get_nodes_in_group(&"raid_invader").size() != 0:
		_fail("sobraram invasores na cidade")
	if banner.visible:
		_fail("a faixa deveria sumir no fim da invasão")
	if abilities.process_mode != Node.PROCESS_MODE_DISABLED:
		_fail("depois da invasão as armas deveriam desligar fora do campo de treino")


## The monsters fell: the server sends the boss, one of the stage bosses.
func _check_boss(town: Node, raid: Node) -> void:
	var spot: Vector2 = town.player.global_position + Vector2(0, -60)
	root.get_node("NetworkManager").raid_changed.emit(_view([
		{"id": 9, "pos": spot, "hp": 1000.0, "max": 1000.0, "boss": "ossuary_king"},
	]))
	await _frames(2)
	var boss = raid.boss()
	if boss == null or boss.boss_data.enemy_id != "ossuary_king":
		_fail("o chefe da invasão deveria ser o Rei Ossário")
		return
	var banner := raid.get_parent().find_child("RaidBanner", true, false) as Label
	if not banner.text.contains("derrote Rei Ossário"):
		_fail("a faixa deveria mandar derrotar o chefe: %s" % banner.text)
	# Every weapon reaches it: the sword and the mage's bolts used to need a HealthComponent.
	var sent: Array = []
	boss.hit_sent.connect(func(id: int) -> void: sent.append(id))
	if not HealthComponent.hit(boss, 6.0) or sent != [9]:
		_fail("o golpe básico deveria chegar ao chefe da invasão: %s" % str(sent))
	# It attacks with its own spells and hurts the player.
	var health: HealthComponent = town.player.health_component
	var full := health.max_health
	var waited := 0.0
	while health.current_health >= full and waited < 12.0:
		await create_timer(0.1).timeout
		waited += 0.1
	if health.current_health >= full:
		_fail("o chefe da invasão deveria ferir o jogador com seus ataques")
	# Falling in town is a pause, not the end of the character.
	health.damage(full * 2.0)
	await _frames(3)
	if not is_instance_valid(town.player) or town.player.get_node("Abilities").process_mode != Node.PROCESS_MODE_DISABLED:
		_fail("caído, o jogador deveria continuar na cidade com as armas desligadas")
	await create_timer(raid.KNOCK_OUT_SECONDS + 0.3).timeout
	if health.current_health < full:
		_fail("o jogador deveria voltar com a vida cheia: %s" % health.current_health)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _fail(message: String) -> void:
	_failures.append(message)
