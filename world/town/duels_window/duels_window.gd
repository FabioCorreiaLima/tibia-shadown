class_name DuelsWindow
extends TownWindow
## The table of the ranked duels and the replay of the ones the server fought.

var _look_button: Button


## Plays back a duel the server fought and shows the result.
func show_duel_result(duel: Dictionary) -> Node:
	_hub.windows.duel_invites.close()
	var shell: Dictionary = _hub.desk.open_modal("Duelo ranqueado", "", Vector2(520, 520))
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
	var shell: Dictionary = _hub.desk.open_modal("Duelos ranqueados", "Temporada do mês", Vector2(560, 800))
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
