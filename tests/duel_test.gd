extends SceneTree
## Checks ranked duels in town: a nearby character can be challenged, an
## invite shows Accept and Decline and closes when cancelled, and a result
## from the server plays back to the same end the server reported.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/duel_test.gd
## Prints "DUEL_TEST_PASSED" and exits 0 on success.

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
		await _check_duels(current_scene)
	if _failures.is_empty():
		print("DUEL_TEST_PASSED")
		quit(0)
	else:
		for failure in _failures:
			printerr("DUEL_TEST_FAILED: ", failure)
		quit(1)


func _check_duels(town: Node) -> void:
	var net: Node = root.get_node("NetworkManager")

	# Another character standing next to the player can be challenged.
	net.room.players[77] = {"name": "Teo", "vocation": "knight", "level": 5, "pos": town.player.global_position + Vector2(20, 0)}
	net.room.players_changed.emit()
	await _frames(3)
	town._update_nearby()
	var nearby: Dictionary = town._nearby
	if str(nearby.get("kind", "")) != "player" or int(nearby.get("id", 0)) != 77:
		_fail("perto de outro jogador o botão deveria oferecer o duelo, veio %s" % str(nearby))
	elif not str(town._town_hud.talk_button.text).contains("Desafiar Teo"):
		_fail("o botão deveria dizer Desafiar Teo, diz %s" % town._town_hud.talk_button.text)

	# An invite from the server shows Accept and Decline, and closes when cancelled.
	net.duels.invited.emit(77, "Teo", 5, 20.0, true)
	await _frames(2)
	if town.find_child("AcceptDuel", true, false) == null or town.find_child("DeclineDuel", true, false) == null:
		_fail("o convite deveria mostrar Aceitar e Recusar")
	net.duels.cancelled.emit(77)
	await _frames(3)
	if town.find_child("AcceptDuel", true, false) != null:
		_fail("o convite cancelado deveria fechar")

	# The result plays back to the health the server reported.
	var duel := {
		"id": 1, "winner": 1, "winnerId": 5,
		"challenger": {"id": 5, "name": "Lia", "level": 5, "health": 100},
		"opponent": {"id": 77, "name": "Teo", "level": 5, "health": 90},
		"turns": [
			{"by": 2, "damage": 30, "crit": false, "left": 70},
			{"by": 1, "damage": 50, "crit": true, "left": 40},
			{"by": 2, "damage": 20, "crit": false, "left": 50},
			{"by": 1, "damage": 40, "crit": false, "left": 0},
		],
		"healthLeft": [50, 0], "goldGained": 20, "goldBalance": null, "points": {"win": 3, "draw": 1},
	}
	var replay = town.windows.duels.show_duel_result(duel)
	await _frames(2)
	if replay == null or replay.is_done():
		_fail("o duelo deveria começar a ser mostrado, não terminar na hora")
	else:
		replay.skip()
		var bars := [replay.get_node("Health_challenger") as ProgressBar, replay.get_node("Health_opponent") as ProgressBar]
		if int(bars[0].value) != 50 or int(bars[1].value) != 0:
			_fail("as barras deveriam terminar em 50 e 0, ficaram %d e %d" % [int(bars[0].value), int(bars[1].value)])
		var text := (replay.get_node("DuelResult") as Label).text
		if not text.contains("Lia venceu"):
			_fail("o resultado deveria dizer que Lia venceu, diz: %s" % text)
		var as_winner := DuelReplay.result_text(duel, 5)
		if not as_winner.begins_with("Você venceu! +3 pontos") or not as_winner.contains("20 de ouro"):
			_fail("para quem venceu o texto deveria falar dos pontos e do ouro: %s" % as_winner)

	# The table and the character's own line read clearly.
	var mine: String = town.windows.duels.duels_mine_text({"position": 2, "standing": {"points": 6, "wins": 2, "losses": 1}, "duelsLeftToday": 7})
	if mine != "Você está em 2º, com 6 pontos (2 vitórias, 1 derrota). Restam 7 duelos hoje.":
		_fail("linha do personagem errada: %s" % mine)
	net.room.players.erase(77)
	net.room.players_changed.emit()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _fail(message: String) -> void:
	_failures.append(message)
