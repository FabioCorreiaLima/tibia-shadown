class_name RaidNet
extends NetPart
## The world invasion: the monsters in the town square, the red portal and the
## arena of its boss. The server decides if a hit lands and how hard.

## The invasion as the server sees it: see ServerMessages.raid().
signal changed(view: Dictionary)
signal started(count: int)
signal ended(won: bool)
signal rewarded(gold: int, gems: int, gear: Dictionary)
## In the arena of the boss: where it is and its life, {pos, hp, max}.
signal boss_changed(state: Dictionary)
## The connection fell in there.
signal arena_lost
## Hits of everyone in the room: [{by, on}], the player and the monster.
signal blows_seen(blows: Array[Dictionary])

## The last state from the server; empty when there is no invasion.
var view: Dictionary = {}
## The arena of the boss as the server opened it; empty outside it.
var arena: Dictionary = {}
## The end of the invasion whose boss this character already paid to face.
var _paid_until := 0.0


func handlers() -> Dictionary:
	return {
		"raid_state": _on_state,
		"raid_start": _on_start,
		"raid_end": _on_end,
		"raid_reward": _on_reward,
		"raid_arena_entered": _on_arena_entered,
		"raid_boss": _on_boss,
		"raid_blows": _on_blows,
	}


func on_closed() -> void:
	if not arena.is_empty():
		arena = {}
		arena_lost.emit()
	if not view.is_empty():
		set_view({})


func set_view(next: Dictionary) -> void:
	view = next if bool(next.get("active", false)) else {}
	changed.emit(view)


func send_hit(invader_id: int) -> void:
	if _net.is_in_town() and invader_id > 0:
		_net.send({"t": "raid_hit", "id": invader_id})


## Asks to go through the red portal. Returns {ok} or {ok: false, message}.
func enter_arena() -> Dictionary:
	return await _net.ask("raid_arena", {"t": "raid_arena_enter"})


## Fell or walked out; the portal stays open while the boss stands.
func leave_arena() -> void:
	if not arena.is_empty():
		_net.send({"t": "raid_arena_leave"})
	arena = {}


## Stamina the red portal would take now: nothing for who already went through it.
func arena_price() -> int:
	if view.is_empty() or is_equal_approx(_paid_until, view["endsAt"]):
		return 0
	return ApiClient.stamina.cost(StaminaApi.RAID_BOSS)


func _on_state(message: Dictionary) -> void:
	set_view(ServerMessages.raid(message))


func _on_start(message: Dictionary) -> void:
	started.emit(clampi(int(message.get("count", 0)), 0, 99))


func _on_end(message: Dictionary) -> void:
	arena = {}
	ended.emit(bool(message.get("won", false)))


func _on_reward(message: Dictionary) -> void:
	ApiClient.take_balance({"gold": message.get("goldBalance"), "gems": message.get("gemsBalance")})
	var gear: Variant = message.get("gear")
	ApiClient.wear.apply_gear(gear)
	rewarded.emit(maxi(0, int(message.get("gold", 0))), maxi(0, int(message.get("gems", 0))), gear if gear is Dictionary else {})


func _on_arena_entered(message: Dictionary) -> void:
	ApiClient.stamina.apply(message.get("stamina"))
	var opened := ServerMessages.raid_arena(message)
	if opened.is_empty() or not _net.is_asking("raid_arena"):
		# The answer came too late and the player is still in town: walk back out.
		_net.send({"t": "raid_arena_leave"})
		return
	arena = opened
	_paid_until = opened["endsAt"]
	_net.room.send_again()
	set_view({})
	_net.reply("raid_arena", {"ok": true})


func _on_boss(message: Dictionary) -> void:
	if not arena.is_empty():
		boss_changed.emit(ServerMessages.raid_life(message))


func _on_blows(message: Dictionary) -> void:
	blows_seen.emit(ServerMessages.raid_blows(message))
