class_name RoomNet
extends NetPart
## The room the character is in: who else is there and where everyone stands.
## The server owns the positions and checks each step.

signal players_changed
## The server moved the local player (welcome, a step it refused, leaving a stage).
signal position_corrected(pos: Vector2)
## Someone in the room, or this character, put on another outfit.
signal outfit_changed(player_id: int, outfit: String)

## Positions sent each second.
const SEND_RATE := 10.0

## server player id -> {name, vocation, level, pos (Vector2), anim, time}
var players: Dictionary = {}
var _last_sent := {}


func handlers() -> Dictionary:
	return {
		"welcome": _on_welcome,
		"joined": _on_joined,
		"left": _on_left,
		"state": _on_state,
		"correction": move_to,
		"outfit": _on_outfit,
	}


func on_closed() -> void:
	_last_sent = {}
	if not players.is_empty():
		clear()


func count() -> int:
	return players.size() + 1


## The character went to another room.
func clear() -> void:
	players.clear()
	players_changed.emit()


## The next position goes out even if it is the same as the last one.
func send_again() -> void:
	_last_sent = {}


## Called a few times a second with the local player's state.
## `anim` is the sprite's animation name, such as "walkright".
func send_state(pos: Vector2, anim: String = "") -> void:
	if not _net.is_in_town():
		return
	var kind := "walk" if anim.begins_with("walk") else "idle"
	var dir := "down"
	for d in ["down", "up", "left", "right"]:
		if anim.ends_with(d):
			dir = d
	var msg := {"t": "move", "x": snappedf(pos.x, 0.1), "y": snappedf(pos.y, 0.1), "dir": dir, "anim": kind}
	if msg == _last_sent:
		return
	_last_sent = msg
	_net.send(msg)


## Takes the local player to where the server says.
func move_to(message: Dictionary) -> void:
	position_corrected.emit(ServerMessages.position(message))


func _on_welcome(message: Dictionary) -> void:
	players.clear()
	for player in message.get("players", []):
		_put(player)
	players_changed.emit()
	move_to(message.get("you", {}))
	_net.set_status(_net.ONLINE_TEXT)


func _on_joined(message: Dictionary) -> void:
	_put(message.get("player", {}))
	players_changed.emit()
	_net.set_status(_net.ONLINE_TEXT)


func _on_left(message: Dictionary) -> void:
	if players.erase(int(message.get("id", 0))):
		players_changed.emit()
		_net.set_status(_net.ONLINE_TEXT)


## The server always sends the whole room, so this list replaces ours.
func _on_state(message: Dictionary) -> void:
	var seen := {}
	var changed := false
	for player in message.get("players", []):
		seen[int(player.get("id", 0))] = true
		changed = _put(player) or changed
	for id in players.keys():
		if not seen.has(id):
			players.erase(id)
			changed = true
	if changed:
		players_changed.emit()


func _on_outfit(message: Dictionary) -> void:
	var id := int(message.get("id", 0))
	var outfit := ServerMessages.text(message, "outfit", ServerMessages.OUTFIT_LIMIT)
	if players.has(id):
		players[id]["outfit"] = outfit
	outfit_changed.emit(id, outfit)


## Returns true when the player was not in the room yet.
func _put(player: Dictionary) -> bool:
	var id := int(player.get("id", 0))
	if id <= 0:
		return false
	var is_new := not players.has(id)
	players[id] = ServerMessages.remote_player(player)
	return is_new
