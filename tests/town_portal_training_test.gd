extends SceneTree
## Checks the portal countdown and the training ground in the town.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/town_portal_training_test.gd
## Prints "TOWN_PORTAL_TRAINING_TEST_PASSED" and exits 0 on success.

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
		var town := current_scene
		# As if the server had welcomed us; without processing nothing is sent.
		var net: Node = root.get_node("NetworkManager")
		net.set_process(false)
		net._ws = WebSocketPeer.new()
		net._welcomed = true
		await _check_portal(town)
		await _check_remote_departure(town)
		await _check_training(town)
	if _failures.is_empty():
		print("TOWN_PORTAL_TRAINING_TEST_PASSED")
		quit(0)
	else:
		for failure in _failures:
			printerr("TOWN_PORTAL_TRAINING_TEST_FAILED: ", failure)
		quit(1)


func _check_portal(town: Node) -> void:
	var modes: Array = town.windows.portal.portal_modes()
	if modes.size() != 1 or modes[0]["id"] != "hunt":
		_fail("sem fases de desafio, o portal deveria ter só Caçar: %s" % str(modes))
	var player: Node2D = town.player
	var portal: Node2D = town.get_node("Portal")
	player.global_position = portal.global_position + Vector2(0, 40)
	var stage: Dictionary = {}
	for s in load("res://world/stages/stage_registry.gd").all():
		if str(s["id"]) == "dark_forest":
			stage = s
	town.begin_departure(stage)
	await _frames(2)
	var departures: Node = portal.get_node("Departures")
	if not departures.has_countdown(0):
		_fail("Entrar não começou a contagem em cima do portal")
		return
	var label := departures.get_node("Departure_0") as Label
	if label == null or not label.text.begins_with("Você vai para Floresta Sombria em"):
		_fail("texto da contagem errado: %s" % (label.text if label != null else "<sem texto>"))
	if town.get_node("TownHud").find_child("TalkButton", true, false).text.strip_edges() != "Cancelar saída":
		_fail("durante a contagem o botão deveria ser Cancelar saída")
	# Walking away from the portal stops the trip.
	player.global_position = portal.global_position + Vector2(0, 400)
	await _frames(3)
	if departures.has_countdown(0) or town.is_departing():
		_fail("se afastar do portal não cancelou a saída")
	# Pressing Cancelar also stops it.
	player.global_position = portal.global_position + Vector2(0, 40)
	town.begin_departure(stage)
	await _frames(2)
	town.cancel_departure()
	await _frames(2)
	if departures.has_countdown(0):
		_fail("Cancelar saída não tirou a contagem")


func _check_remote_departure(town: Node) -> void:
	var departures: Node = town.get_node("Portal/Departures")
	root.get_node("NetworkManager").portal_countdown.emit(77, "Bia", "dark_forest", 3.0)
	await _frames(2)
	var label := departures.get_node_or_null("Departure_77") as Label
	if label == null or not label.text.begins_with("Bia vai para Floresta Sombria em"):
		_fail("contagem de outro jogador não apareceu: %s" % (label.text if label != null else "<nada>"))
	root.get_node("NetworkManager").portal_cancelled.emit(77)
	await _frames(2)
	if departures.has_countdown(77):
		_fail("a contagem de outro jogador não saiu quando ele desistiu")


func _check_training(town: Node) -> void:
	var ground: Node = town.get_node_or_null("TrainingGround")
	if ground == null:
		_fail("cidade sem campo de treino")
		return
	var dummies := ground.get_tree().get_nodes_in_group(&"training_dummy")
	if dummies.size() != 3:
		_fail("campo de treino deveria ter 3 bonecos, tem %d" % dummies.size())
		return
	var player: Node2D = town.player
	var abilities: Node = player.get_node("Abilities")
	if abilities.process_mode != Node.PROCESS_MODE_DISABLED:
		_fail("fora do treino os ataques deveriam estar desligados")
	player.global_position = ground.area.get_center()
	await _frames(3)
	if not ground.is_active():
		_fail("entrar no campo de treino não ligou o treino")
		return
	if abilities.process_mode == Node.PROCESS_MODE_DISABLED:
		_fail("no treino os ataques deveriam estar ligados")
	var book: Node = ground.spell_book()
	if book == null or book.learned.is_empty():
		_fail("no treino o personagem deveria ter as magias do nível dele")
	# Left alone for a moment, the character's own attacks hit the dummies.
	await create_timer(3.0).timeout
	var hit_by_attacks := false
	for d in dummies:
		if d.recent_damage() > 0.0:
			hit_by_attacks = true
	if not hit_by_attacks:
		_fail("em 3 s no treino nenhum ataque acertou os bonecos")
	var dummy: Node = dummies[0]
	dummy.take_damage(6.0)
	await create_timer(0.07).timeout
	dummy.take_damage(6.0)
	await create_timer(0.4).timeout
	if dummy.visual_root.modulate != Color.WHITE:
		_fail("o boneco acertado duas vezes seguidas ficou vermelho")
	await _frames(1)
	if dummy.recent_damage() <= 0.0 or dummy.is_dead():
		_fail("o boneco não contou o dano ou quebrou")
	if not dummy.get_node("DamageTotal").text.contains("de dano em"):
		_fail("o boneco não mostra o dano somado")
	player.global_position = ground.area.position - Vector2(80, 80)
	await _frames(3)
	if ground.is_active() or abilities.process_mode != Node.PROCESS_MODE_DISABLED or ground.spell_book() != null:
		_fail("sair do campo de treino não desligou ataques e magias")


func _fail(text: String) -> void:
	_failures.append(text)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame
