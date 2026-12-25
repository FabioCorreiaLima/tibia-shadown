class_name DuelInvites
extends TownWindow
## The invites to a ranked duel: the one this player sends to someone nearby
## and the one they get.

const REASONS := {
	"declined": "%s recusou o duelo.",
	"expired": "%s não respondeu ao convite de duelo.",
	"busy": "%s não pode duelar agora.",
	"left": "O outro personagem saiu do jogo.",
	"DUEL_LEVEL_RANGE": "Duelos ranqueados são entre personagens da mesma faixa de nível.",
	"DUEL_DAILY_LIMIT": "Você já fez todos os duelos ranqueados de hoje.",
	"DUEL_OPPONENT_LIMIT": "%s já fez todos os duelos ranqueados de hoje.",
	"DUEL_PAIR_LIMIT": "Vocês dois já duelaram o bastante hoje.",
}
const BUTTON := Vector2(0, 46)

## The invite on the screen: its window and who sent it.
var _layer: Node
var _from := 0


## Asks before sending an invite to a character nearby.
func challenge(player_id: int) -> void:
	var state: Dictionary = NetworkManager.room.players.get(player_id, {})
	if state.is_empty():
		return
	if not ApiClient.unlocks.is_unlocked(UnlocksApi.DUEL):
		_hub.notice(ApiClient.unlocks.locked_text(UnlocksApi.DUEL))
		return
	var who := str(state.get("name", ""))
	var shell := _hub.desk.open_modal("Duelo ranqueado", "", Vector2(480, 440 if ApiClient.is_gm() else 380))
	var body: VBoxContainer = shell["body"]
	var done: Callable = shell["close"]
	_add_line(body, "Desafiar %s, nível %d, para um duelo ranqueado?" % [who, int(state.get("level", 1))], PixelUI.LIGHT_TEXT)
	_add_line(body, "Quem vence ganha 3 pontos na temporada e 20 de ouro. Quem perde não perde nada.")
	_add_button(body, "SendArenaInvite", "Lutar na arena", true, done, NetworkManager.duels.invite.bind(player_id, true))
	_add_line(body, "Vocês dois andam, atacam e usam magias.")
	_add_button(body, "SendDuelInvite", "Duelo automático", false, done, NetworkManager.duels.invite.bind(player_id, false))
	_add_line(body, "O servidor luta por vocês, com o nível e o que cada um veste.")
	if ApiClient.is_gm():
		_add_button(body, "BanPlayer", "Banir jogador", false, done, _hub.windows.bans.open_bans.bind(who))


func on_invited(from_id: int, from_name: String, level: int, seconds: float, live: bool) -> void:
	close()
	var shell := _hub.desk.open_modal("Convite de duelo", "", Vector2(480, 380))
	var layer: Node = shell["layer"]
	_layer = layer
	_from = from_id
	var body: VBoxContainer = shell["body"]
	_add_line(body, "%s, nível %d, desafia você para %s." % [from_name, level, "uma luta na arena" if live else "um duelo automático"], PixelUI.LIGHT_TEXT)
	_add_line(body, "O convite fica aberto por %d segundos." % int(seconds))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	_add_button(row, "AcceptDuel", "Aceitar", true, close, NetworkManager.duels.answer.bind(from_id, true))
	_add_button(row, "DeclineDuel", "Recusar", false, close, NetworkManager.duels.answer.bind(from_id, false))
	# Closing the window any other way answers "no", so the other player isn't
	# left waiting.
	layer.tree_exiting.connect(func() -> void:
		if _layer == layer:
			_forget()
			NetworkManager.duels.answer(from_id, false)
	)
	# The time of this window, not of the player: they may invite again.
	_hub.get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if is_instance_valid(layer) and _layer == layer:
			close()
	)


func on_cancelled(from_id: int) -> void:
	if from_id == _from:
		close()


func on_declined(_by_id: int, by_name: String, reason: String) -> void:
	var text := str(REASONS.get(reason, "O duelo não aconteceu."))
	_hub.notice(text % by_name if text.contains("%s") else text)


## Takes the invite off the screen without answering it.
func close() -> void:
	var layer := _layer
	_forget()
	if is_instance_valid(layer):
		layer.queue_free()


func _forget() -> void:
	_layer = null
	_from = 0


static func _add_line(body: Container, text: String, color: Color = PixelUI.MUTED_TEXT) -> void:
	body.add_child(PixelUI.make_label(text, 16, color, true))


## Its window closes first, then the button does its work.
static func _add_button(parent: Container, button_name: String, text: String, primary: bool, close_window: Callable, action: Callable) -> void:
	var button := PixelUI.make_button(text, BUTTON, primary)
	button.name = button_name
	button.pressed.connect(func() -> void:
		close_window.call()
		action.call()
	)
	parent.add_child(button)
