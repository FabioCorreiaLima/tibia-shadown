class_name DuelNet
extends NetPart
## Ranked duels: invites between characters in town and their results.

signal invited(from_id: int, from_name: String, level: int, seconds: float, live: bool)
signal sent(to_id: int, to_name: String)
signal declined(by_id: int, by_name: String, reason: String)
signal cancelled(from_id: int)
signal finished(duel: Dictionary)

## Seconds an invite stays open (the server's own number).
const INVITE_SECONDS := 20.0


func handlers() -> Dictionary:
	return {
		"duel_invited": _on_invited,
		"duel_sent": _on_sent,
		"duel_declined": _on_declined,
		"duel_cancel": _on_cancel,
		"duel_result": _on_result,
	}


## Asks another character in town for a duel: live in the arena, or fought by
## the server.
func invite(player_id: int, live: bool = false) -> void:
	if _net.is_in_town() and player_id > 0:
		_net.send({"t": "duel_invite", "to": player_id, "arena": live})


func answer(from_id: int, accept: bool) -> void:
	if _net.is_online() and from_id > 0:
		_net.send({"t": "duel_answer", "from": from_id, "accept": accept})


## The winner's gold, as the server left it.
func take_gold(duel: Dictionary) -> void:
	if ApiClient.has_active_player() and int(duel.get("winnerId", 0)) == int(ApiClient.active_player.id):
		ApiClient.take_balance({"gold": duel.get("goldBalance")})


func _on_invited(message: Dictionary) -> void:
	invited.emit(int(message.get("from", 0)), ServerMessages.text(message, "name"), int(message.get("level", 1)), INVITE_SECONDS, bool(message.get("arena", false)))


func _on_sent(message: Dictionary) -> void:
	sent.emit(int(message.get("to", 0)), ServerMessages.text(message, "name"))


func _on_declined(message: Dictionary) -> void:
	declined.emit(int(message.get("by", 0)), ServerMessages.text(message, "name"), ServerMessages.text(message, "reason", ServerMessages.REASON_LIMIT))


func _on_cancel(message: Dictionary) -> void:
	cancelled.emit(int(message.get("from", 0)))


func _on_result(message: Dictionary) -> void:
	var duel: Variant = message.get("duel")
	if duel is Dictionary:
		take_gold(duel)
		finished.emit(duel)
