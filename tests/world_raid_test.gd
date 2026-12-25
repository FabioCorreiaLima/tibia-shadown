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
	root.get_node("NetworkManager").raid.changed.emit(_view([
		{"id": 1, "pos": Vector2(530, 620), "hp": 400.0, "max": 400.0},
		{"id": 2, "pos": Vector2(690, 620), "hp": 400.0, "max": 400.0},
		{"id": 3, "pos": Vector2(608, 760), "hp": 120.0, "max": 400.0},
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
	root.get_node("NetworkManager").raid.changed.emit(_view([
		{"id": 1, "pos": Vector2(530, 620), "hp": 300.0, "max": 400.0},
		{"id": 2, "pos": Vector2(690, 620), "hp": 400.0, "max": 400.0},
	]))
	await _frames(2)
	if raid.invader_count() != 2 or not is_equal_approx(raid.invader(1).life(), 300.0):
		_fail("depois do servidor: %d invasores, vida %s" % [raid.invader_count(), raid.invader(1).life() if raid.invader(1) else -1.0])

	await _check_fall(town, raid)
	await _check_portal(town, raid)

	root.get_node("NetworkManager").raid.changed.emit({})
	await _frames(25)
	if raid.portal() != null:
		_fail("o portal deveria fechar com a invasão")
	if raid.is_active() or raid.invader_count() != 0:
		_fail("ao acabar a invasão os monstros deveriam sumir")
	if town.get_tree().get_nodes_in_group(&"raid_invader").size() != 0:
		_fail("sobraram invasores na cidade")
	if banner.visible:
		_fail("a faixa deveria sumir no fim da invasão")
	if abilities.process_mode != Node.PROCESS_MODE_DISABLED:
		_fail("depois da invasão as armas deveriam desligar fora do campo de treino")


## Falling in town is a pause, not the end of the character.
func _check_fall(town: Node, raid: Node) -> void:
	var health: HealthComponent = town.player.health_component
	var full := health.max_health
	health.damage(full * 2.0)
	await _frames(3)
	if not is_instance_valid(town.player) or town.player.get_node("Abilities").process_mode != Node.PROCESS_MODE_DISABLED:
		_fail("caído, o jogador deveria continuar na cidade com as armas desligadas")
	await create_timer(raid.KNOCK_OUT_SECONDS + 0.3).timeout
	if health.current_health < full:
		_fail("o jogador deveria voltar com a vida cheia: %s" % health.current_health)


## The monsters fell: the portal to the boss opens and the weapons rest.
func _check_portal(town: Node, raid: Node) -> void:
	var opened: Array = []
	raid.portal_opened.connect(func(boss_name: String) -> void: opened.append(boss_name))
	var view := _view([])
	view["portal"] = {"boss": "ossuary_king", "pos": town.player.global_position + Vector2(0, -30)}
	root.get_node("ApiClient").stamina.apply({"current": 30, "max": 30, "costs": {"raidBoss": 10}})
	root.get_node("NetworkManager").raid.view = view
	root.get_node("NetworkManager").raid.changed.emit(view)
	await _frames(3)
	if raid.portal() == null or opened != ["Rei Ossário"]:
		_fail("o portal do chefe deveria abrir e avisar: %s" % str(opened))
		return
	if town.player.get_node("Abilities").process_mode != Node.PROCESS_MODE_DISABLED:
		_fail("com a praça livre as armas deveriam descansar")
	var banner := raid.get_parent().find_child("RaidBanner", true, false) as Label
	if not banner.text.contains("Rei Ossário espera no portal vermelho"):
		_fail("a faixa deveria mandar para o portal: %s" % banner.text)
	var button := town.find_child("TalkButton", true, false) as Button
	if not button.visible or button.text.strip_edges() != "Enfrentar Rei Ossário (10 de stamina)":
		_fail("perto do portal o botão deveria oferecer a luta: %s" % button.text)
	# Without the server nobody goes in.
	button.pressed.emit()
	await _frames(3)
	if town != current_scene or town.trips.leaving:
		_fail("sem servidor o jogador deveria continuar na cidade")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _fail(message: String) -> void:
	_failures.append(message)
