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


## Asks before sending a ranked duel invite to a character nearby.
func open_duel_invite(player_id: int) -> void:
	var state: Dictionary = NetworkManager.remote_players.get(player_id, {})
	if state.is_empty():
		return
	var shell: Dictionary = _hub.open_modal("Duelo ranqueado", "", Vector2(480, 380))
	var body: VBoxContainer = shell["body"]
	body.add_child(PixelUI.make_label("Desafiar %s, nível %d, para um duelo ranqueado?" % [str(state.get("name", "")), int(state.get("level", 1))], 15, PixelUI.LIGHT_TEXT, true))
	body.add_child(PixelUI.make_label("O servidor faz a luta com o nível e o que cada um veste. Quem vence ganha 3 pontos na temporada e 20 de ouro.", 13, PixelUI.MUTED_TEXT, true))
	var send := PixelUI.make_button("Desafiar", Vector2(0, 46), true)
	send.name = "SendDuelInvite"
	send.pressed.connect(func() -> void:
		NetworkManager.send_duel_invite(player_id)
		shell["close"].call()
	)
	body.add_child(send)


func on_duel_invited(from_id: int, from_name: String, level: int, seconds: float) -> void:
	_close_duel_invite()
	var shell: Dictionary = _hub.open_modal("Convite de duelo", "", Vector2(480, 380))
	_duel_invite_shell = shell
	_duel_invite_from = from_id
	var body: VBoxContainer = shell["body"]
	body.add_child(PixelUI.make_label("%s, nível %d, desafia você para um duelo ranqueado." % [from_name, level], 15, PixelUI.LIGHT_TEXT, true))
	body.add_child(PixelUI.make_label("O convite fica aberto por %d segundos." % int(seconds), 13, PixelUI.MUTED_TEXT, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	for entry in [["Aceitar", "AcceptDuel", true], ["Recusar", "DeclineDuel", false]]:
		var btn := PixelUI.make_button(entry[0], Vector2(0, 46), entry[2])
		btn.name = entry[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var accept: bool = entry[2]
		btn.pressed.connect(func() -> void:
			NetworkManager.send_duel_answer(from_id, accept)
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
			NetworkManager.send_duel_answer(from_id, false)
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
	body.add_child(PixelUI.make_label("Chegue perto de outro jogador na cidade e toque em Desafiar.", 13, PixelUI.MUTED_TEXT, true))
	var mine_label := PixelUI.make_label("", 14, PixelUI.GOLD, true)
	mine_label.name = "DuelsMine"
	body.add_child(mine_label)
	var list := _add_list(body, "DuelsList", 4)
	_show_only(list, LOADING_TEXT)
	var mine: Dictionary = await ApiClient.my_duels()
	if mine.ok and mine.data is Dictionary and is_instance_valid(mine_label):
		mine_label.text = duels_mine_text(mine.data)
	var table: Dictionary = await ApiClient.duel_table()
	if not is_instance_valid(list):
		return
	if table.ok and table.data is Dictionary:
		show_duel_table(list, table.data)
	else:
		_show_only(list, str(table.error))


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
