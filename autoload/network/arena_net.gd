class_name ArenaNet
extends NetPart
## The live duel arena: the queue for an opponent and the fight, which the
## server runs. The dictionaries are the ones of ServerMessages.arena*().

signal waiting_changed(waiting: bool)
signal started
signal state_changed(state: Dictionary)
signal cast_seen(cast: Dictionary)
signal life_changed(change: Dictionary)
signal ended(end: Dictionary)

## The fight this character is in, as the server opened it; empty outside the arena.
var fight: Dictionary = {}
## In the queue for an opponent.
var waiting := false


func handlers() -> Dictionary:
	return {
		"arena_waiting": _on_waiting,
		"arena_start": _on_start,
		"arena_state": _on_state,
		"arena_cast": _on_cast,
		"arena_hit": _on_hit,
		"arena_heal": _on_heal,
		"arena_end": _on_end,
	}


func on_closed() -> void:
	_set_waiting(false)
	if not fight.is_empty():
		fight = {}
		ended.emit({"lost": true})


## Enters or leaves the queue for an opponent of the same level range.
func look_for_opponent(on: bool) -> void:
	if _net.is_in_town():
		_net.send({"t": "arena_look", "on": on})


## Casts at the opponent; the server decides if the spell is ready and if it hits.
func cast(spell: String) -> void:
	if not fight.is_empty():
		_net.send({"t": "arena_cast", "spell": spell})


## Gives the fight up.
func leave() -> void:
	if not fight.is_empty():
		_net.send({"t": "arena_leave"})


func _set_waiting(now: bool) -> void:
	if now != waiting:
		waiting = now
		waiting_changed.emit(now)


func _on_waiting(message: Dictionary) -> void:
	_set_waiting(bool(message.get("waiting", false)))


func _on_start(message: Dictionary) -> void:
	var opened := ServerMessages.arena(message)
	if opened.is_empty():
		_net.send({"t": "arena_leave"})
		return
	fight = opened
	_net.room.send_again()
	_set_waiting(false)
	_net.raid.set_view({})
	_net.room.clear()
	started.emit()


func _on_state(message: Dictionary) -> void:
	if not fight.is_empty():
		state_changed.emit(ServerMessages.arena_state(message, fight))


func _on_cast(message: Dictionary) -> void:
	cast_seen.emit(ServerMessages.arena_cast(message))


func _on_hit(message: Dictionary) -> void:
	life_changed.emit(ServerMessages.arena_life(message, false))


func _on_heal(message: Dictionary) -> void:
	life_changed.emit(ServerMessages.arena_life(message, true))


func _on_end(message: Dictionary) -> void:
	fight = {}
	_net.room.send_again()
	if message.get("duel") is Dictionary:
		_net.duels.take_gold(message["duel"])
	ended.emit(ServerMessages.arena_end(message))
