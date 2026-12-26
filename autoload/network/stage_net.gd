class_name StageNet
extends NetPart
## Going through the portal to hunt and back: the server opens the stage,
## measures the time and pays for it.

signal recorded(result: Dictionary)

## Stage the server has us in, or empty while in town.
var current := ""
## What this hunt will drop, as the server rolled it on entry: {drops, boss}.
var loot: Dictionary = {}


func handlers() -> Dictionary:
	return {
		"stage_entered": _on_entered,
		"stage_left": _on_left_stage,
		"stage_recorded": _on_recorded,
		"revived": _on_revived,
	}


func on_closed() -> void:
	current = ""


func on_left() -> void:
	loot = {}


## Asks the server to enter a stage. Returns {ok} or {ok: false, message}.
func enter(stage_id: String, danger: int = 0) -> Dictionary:
	return await _net.ask("stage", {"t": "enter_stage", "stageId": stage_id, "danger": danger})


func leave() -> void:
	if _net.is_online() and not current.is_empty():
		_net.send({"t": "leave_stage"})
	current = ""


## Pays the revive cost in gems for the stage this session is in.
## The server checks the balance and allows one revive per entry.
func revive() -> Dictionary:
	if current.is_empty():
		return {"ok": false, "message": "Você não está numa fase online."}
	return await _net.ask("revive", {"t": "revive"})


## Sends the end of a stage run; the server measures the time itself.
## Returns false when there is no online run to report.
func report_result(cleared: bool, kills: int = 0, fortune: int = 0, monsters: Dictionary = {}) -> bool:
	if not _net.is_online() or current.is_empty():
		return false
	_net.send({"t": "stage_result", "cleared": cleared, "kills": maxi(kills, 0), "fortune": fortune, "monsters": monsters})
	return true


func _on_entered(message: Dictionary) -> void:
	if not _net.is_asking("stage"):
		# The answer came too late and the player is still in town: undo it.
		_net.send({"t": "leave_stage"})
		return
	current = str(message.get("stageId", ""))
	loot = message["loot"] if message.get("loot") is Dictionary else {}
	ApiClient.stamina.apply(message.get("stamina"))
	_net.raid.set_view({})
	_net.room.clear()
	_net.reply("stage", {"ok": true})


func _on_left_stage(message: Dictionary) -> void:
	current = ""
	loot = {}
	_net.room.send_again()
	_net.room.move_to(message)


## The server's word on a finished stage: gems, gold, level and items.
func _on_recorded(message: Dictionary) -> void:
	ApiClient.take_balance(message)
	if message.has("level"):
		ApiClient.character.take_experience(message)
	ApiClient.wear.apply_gear(message.get("gear"))
	recorded.emit(message)


func _on_revived(message: Dictionary) -> void:
	ApiClient.take_balance(message)
	_net.reply("revive", {"ok": true, "gems": ApiClient.wallet.gems})
