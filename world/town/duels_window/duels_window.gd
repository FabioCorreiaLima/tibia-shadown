class_name DuelsWindow
extends TownWindow
## Ranked duels: invites, the duel table and duel results with the replay.


const DUEL_REASONS := {
	"declined": "%s recusou o duelo.",
	"expired": "%s não respondeu ao convite de duelo.",
	"busy": "%s não pode duelar agora.",
	"left": "O outro personagem saiu do jogo.",
	"DUEL_LEVEL_RANGE": "Duelos ranqueados são entre personagens da mesma faixa de nível.",
	"DUEL_DAILY_LIMIT": "Você já fez todos os duelos ranqueados de hoje.",
	"DUEL_OPPONENT_LIMIT": "%s já fez todos os duelos ranqueados de hoje.",
	"DUEL_PAIR_LIMIT": "Vocês dois já duelaram o bastante hoje.",
}
var _duel_invite_shell: Dictionary = {}
var _duel_invite_from := 0
var _look_button: Button


## Asks before sending a ranked duel invite to a character nearby.
func open_duel_invite(player_id: int) -> void:
	var state: Dictionary = NetworkManager.room.players.get(player_id, {})
	if state.is_empty():
		return
	if not ApiClient.unlocks.is_unlocked(UnlocksApi.DUEL):
		_hub.notice(ApiClient.unlocks.locked_text(UnlocksApi.DUEL))
		return
	var shell: Dictionary = _hub.open_modal("Duelo ranqueado", "", Vector2(480, 440 if ApiClient.is_gm() else 380))
	var body: VBoxContainer = shell["body"]
	body.add_child(PixelUI.make_label("Desafiar %s, nível %d, para um duelo ranqueado?" % [str(state.get("name", "")), int(state.get("level", 1))], 16, PixelUI.LIGHT_TEXT, true))
	body.add_child(PixelUI.make_label("Quem vence ganha 3 pontos na temporada e 20 de ouro. Quem perde não perde nada.", 16, PixelUI.MUTED_TEXT, true))
	_add_challenge(body, shell, player_id, true)
	_add_challenge(body, shell, player_id, false)
	if ApiClient.is_gm():
		var ban := PixelUI.make_button("Banir jogador", Vector2(0, 46))
		ban.name = "BanPlayer"
		ban.pressed.connect(func() -> void:
			shell["close"].call()
			_hub.windows.bans.open_bans(str(state.get("name", "")))
		)
		body.add_child(ban)


## One way to fight: live in the arena, or fought by the server.
func _add_challenge(body: VBoxContainer, shell: Dictionary, player_id: int, live: bool) -> void:
	var send := PixelUI.make_button("Lutar na arena" if live else "Duelo automático", Vector2(0, 46), live)
	send.name = "SendArenaInvite" if live else "SendDuelInvite"
	send.pressed.connect(func() -> void:
		NetworkManager.duels.invite(player_id, live)
		shell["close"].call()
	)
	body.add_child(send)
	body.add_child(PixelUI.make_label("Vocês dois andam, atacam e usam magias." if live
		else "O servidor luta por vocês, com o nível e o que cada um veste.", 16, PixelUI.MUTED_TEXT, true))


func on_duel_invited(from_id: int, from_name: String, level: int, seconds: float, live: bool) -> void:
	_close_duel_invite()
	var shell: Dictionary = _hub.open_modal("Convite de duelo", "", Vector2(480, 380))
	_duel_invite_shell = shell
	_duel_invite_from = from_id
	var body: VBoxContainer = shell["body"]
	body.add_child(PixelUI.make_label("%s, nível %d, desafia você para %s." % [from_name, level, "uma luta na arena" if live else "um duelo automático"], 16, PixelUI.LIGHT_TEXT, true))
	body.add_child(PixelUI.make_label("O convite fica aberto por %d segundos." % int(seconds), 16, PixelUI.MUTED_TEXT, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	for entry in [["Aceitar", "AcceptDuel", true], ["Recusar", "DeclineDuel", false]]:
		var btn := PixelUI.make_button(entry[0], Vector2(0, 46), entry[2])
		btn.name = entry[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var accept: bool = entry[2]
		btn.pressed.connect(func() -> void:
			NetworkManager.duels.answer(from_id, accept)
			_close_duel_invite()
		)
		row.add_child(btn)
	# Closing the window any other way answers "no", so the other player isn't
	# left waiting.
	var layer: Node = shell["layer"]
	layer.tree_exiting.connect(func() -> void:
		if _duel_invite_shell.get("layer") == layer:
			_duel_invite_shell = {}
			_duel_invite_from = 0
			NetworkManager.duels.answer(from_id, false)
	)
	# The time of this window, not of the player: they may invite again.
	_hub.get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if is_instance_valid(layer) and _duel_invite_shell.get("layer") == layer:
			_close_duel_invite()
	)


func _close_duel_invite() -> void:
	var shell := _duel_invite_shell
	_duel_invite_shell = {}
	_duel_invite_from = 0
	if not shell.is_empty() and is_instance_valid(shell["layer"]):
		shell["close"].call()


func on_duel_cancelled(from_id: int) -> void:
	if from_id == _duel_invite_from:
		_close_duel_invite()


func on_duel_declined(_by_id: int, by_name: String, reason: String) -> void:
	var text := str(DUEL_REASONS.get(reason, "O duelo não aconteceu."))
	_hub.notice(text % by_name if text.contains("%s") else text)


## Plays back a duel the server fought and shows the result.
func show_duel_result(duel: Dictionary) -> Node:
	_close_duel_invite()
	var shell: Dictionary = _hub.open_modal("Duelo ranqueado", "", Vector2(520, 520))
	var replay := DuelReplay.new()
	replay.name = "DuelReplay"
	replay.setup(duel, _own_id())
	shell["body"].add_child(replay)
	var skip := PixelUI.make_button("Pular", Vector2(0, 40), false)
	skip.name = "SkipDuel"
	skip.pressed.connect(replay.skip)
	shell["body"].add_child(skip)
	replay.finished.connect(func() -> void:
		if is_instance_valid(skip):
			skip.text = "Fechar"
			skip.pressed.disconnect(replay.skip)
			skip.pressed.connect(shell["close"])
	)
	return replay


## The season's duel table, the character's place and latest duels (Mestra Iara).
func open_duels() -> void:
	var shell: Dictionary = _hub.open_modal("Duelos ranqueados", "Temporada do mês", Vector2(560, 800))
	var body: VBoxContainer = shell["body"]
	body.add_child(PixelUI.make_label("Toque em Procurar adversário, ou chegue perto de alguém na cidade e toque em Desafiar.", 16, PixelUI.MUTED_TEXT, true))
	_look_button = PixelUI.make_button("", Vector2(0, 46), true)
	_look_button.name = "LookForOpponent"
	_look_button.pressed.connect(func() -> void: NetworkManager.arena.look_for_opponent(not NetworkManager.arena.waiting))
	body.add_child(_look_button)
	_refresh_look_button()
	var mine_label := PixelUI.make_label("", 14, PixelUI.GOLD, true)
	mine_label.name = "DuelsMine"
	body.add_child(mine_label)
	var list := _add_list(body, "DuelsList", 4)
	_show_only(list, LOADING_TEXT)
	var mine: Dictionary = await ApiClient.ranking.my_duels()
	if mine.ok and mine.data is Dictionary and is_instance_valid(mine_label):
		mine_label.text = duels_mine_text(mine.data)
	var table: Dictionary = await ApiClient.ranking.duel_table()
	if not is_instance_valid(list):
		return
	if table.ok and table.data is Dictionary:
		show_duel_table(list, table.data)
	else:
		_show_only(list, str(table.error))


## The server put this character in the queue for the arena, or took them out.
func on_arena_waiting(waiting: bool) -> void:
	_hub.notice("Procurando adversário do seu nível. Pode continuar andando pela cidade." if waiting else "A procura por adversário terminou.")
	_refresh_look_button()


func _refresh_look_button() -> void:
	if not is_instance_valid(_look_button):
		return
	_look_button.disabled = not ApiClient.unlocks.is_unlocked(UnlocksApi.DUEL)
	if _look_button.disabled:
		_look_button.text = ApiClient.unlocks.locked_text(UnlocksApi.DUEL)
	else:
		_look_button.text = "Procurando... toque para parar" if NetworkManager.arena.waiting else "Procurar adversário"


static func duels_mine_text(data: Dictionary) -> String:
	var left := int(data.get("duelsLeftToday", 0))
	var left_text := "Resta 1 duelo hoje." if left == 1 else "Restam %d duelos hoje." % left
	var position: Variant = data.get("position")
	if position == null:
		return "Você ainda não duelou nesta temporada. %s" % left_text
	var s: Dictionary = data.get("standing", {})
	var wins := int(s.get("wins", 0))
	var losses := int(s.get("losses", 0))
	return "Você está em %dº, com %d pontos (%s, %s). %s" % [int(position), int(s.get("points", 0)),
		PixelUI.count_text(wins, "vitória", "vitórias"), PixelUI.count_text(losses, "derrota", "derrotas"), left_text]


func show_duel_table(list: VBoxContainer, data: Dictionary) -> void:
	PixelUI.clear(list)
	var items: Array = data.get("items", [])
	if items.is_empty():
		list.add_child(PixelUI.make_label("Ninguém duelou nesta temporada ainda.", 14, PixelUI.MUTED_TEXT, true))
		return
	var own_id := _own_id()
	var position := 0
	for line in items:
		position += 1
		var card := IconCard.for_player(line, "%dº" % position, int(line.get("playerId", 0)) == own_id, IconCard.place_color(position))
		card.name = "DuelRow_%d" % position
		var points := PixelUI.make_label(PixelUI.count_text(int(line.get("points", 0)), "ponto", "pontos"), 16, PixelUI.GOLD, false)
		card.add_side(PixelUI.make_pill("battle", points))
		list.add_child(card)
