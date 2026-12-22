class_name CharacterApi
extends RefCounted
## The active character's save, level and stage runs timed by the server.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


func list_players() -> Dictionary:
	return await _api.request("GET", "/players")


## Loads the server save into the game, or uploads the local one if the
## server has none yet.
func sync_active_player(class_id: String = "") -> Dictionary:
	var remote: Dictionary = await _api.player_request("GET", "/state", null, "Nenhum personagem conectado.")
	if not remote.ok:
		return remote
	if not remote.data is Dictionary:
		return _api.fail(0, ErrorText.GENERIC)
	_api.save_synced = true
	var has_save: bool = remote.data.get("state") is Dictionary \
		and not (remote.data.get("state") as Dictionary).is_empty()
	if not has_save:
		# A new character starts from a fresh save, never from whatever
		# another account or character left on this device.
		SaveManager.replace_player_data({})
		_prepare_class(class_id)
		return await push_state_now()
	SaveManager.replace_player_data(remote.data.state)
	_prepare_class(class_id)
	return remote


func _prepare_class(class_id: String) -> void:
	if class_id.is_empty():
		return
	SaveManager.ensure_class(class_id)
	SaveManager.set_class_stat(class_id, "unlocked", true)
	SaveManager.set_current_class(class_id)
	_adopt_server_level(class_id)


## The server is what grows a character's level. The save may show more (from
## before the server counted experience), but it never stays below the server.
func apply_server_level(level: int, experience: int) -> void:
	if not _api.has_active_player() or level < 1:
		return
	_api.active_player["level"] = level
	_api.active_player["experience"] = max(experience, 0)
	_adopt_server_level(SaveManager.get_current_class())


func _adopt_server_level(class_id: String) -> void:
	if class_id.is_empty() or not _api.has_active_player():
		return
	var server_level := int(_api.active_player.get("level", 1))
	var server_xp := int(_api.active_player.get("experience", 0))
	var saved_level := int(SaveManager.get_class_stat(class_id, "level", 1))
	var saved_xp := int(SaveManager.get_class_stat(class_id, "xp", 0))
	if server_level < saved_level or (server_level == saved_level and server_xp <= saved_xp):
		return
	SaveManager.set_class_stat(class_id, "level", server_level)
	SaveManager.set_class_stat(class_id, "xp", server_xp)
	SaveManager.set_player_stat("level", server_level)
	SaveManager.set_player_stat("xp", server_xp)


## Asks the server to start timing a stage run. The server keeps the clock,
## so a run only counts if it was started here first.
func start_stage_run(stage_id: String) -> Dictionary:
	_api.stage_run = {}
	if stage_id.is_empty():
		return _api.fail(0, "Offline")
	var result: Dictionary = await _api.player_request("POST", "/stages/%s/start" % stage_id, {"danger": _api.current_danger})
	if result.ok and result.data is Dictionary:
		_api.stage_run = {"stage_id": stage_id, "run_id": str(result.data.runId)}
	return result


## Starts a run for the stage whose scene is open, if it is one.
func start_stage_run_for_scene(scene_path: String) -> void:
	var stage_id := StageRegistry.id_of_scene(scene_path)
	if not stage_id.is_empty():
		await start_stage_run(stage_id)


## Says how the run ended. Time, score, experience and gold are worked out by
## the server, so the game only sends whether the stage was cleared and the kills.
func report_stage_run(stage_id: String, cleared: bool, kills: int = 0) -> Dictionary:
	if _api.stage_run.is_empty() or str(_api.stage_run.get("stage_id", "")) != stage_id:
		return _api.fail(0, "Esta partida não foi iniciada no servidor")
	var body := {"runId": _api.stage_run.run_id, "cleared": cleared, "kills": max(kills, 0)}
	var result: Dictionary = await _api.player_request("POST", "/stages/%s/runs" % stage_id, body)
	# Without an answer the run stays open on the server, so it can be sent again; it pays only once.
	if result.ok or str(result.code) == "RUN_NOT_OPEN":
		_api.stage_run = {}
	if result.ok and result.data is Dictionary and result.data.get("gems") is Dictionary:
		_api.set_gems(int(result.data.gems.get("balance", _api.gems)))
	if result.ok and result.data is Dictionary and result.data.get("gold") is Dictionary:
		_api.set_gold(int(result.data.gold.get("balance", _api.gold)))
	if result.ok and result.data is Dictionary and result.data.get("experience") is Dictionary:
		var xp: Dictionary = result.data.experience
		apply_server_level(int(xp.get("level", 1)), int(xp.get("experience", 0)))
	if result.ok and result.data is Dictionary:
		_api.apply_items(result.data.get("items"))
		_api.apply_gear(result.data.get("gear"))
	return result


func push_state_now() -> Dictionary:
	if not _api.save_synced:
		return _api.fail(0, "O save do servidor ainda não carregou.")
	var state := SaveManager.get_player_data()
	# The e-mail and "remember me" belong to this device.
	(state["player"] as Dictionary).erase("login")
	var body := {"state": state}
	var result: Dictionary = await _api.player_request("PUT", "/state", body)
	if not result.ok and result.code != _api.OTHER_CHARACTER:
		_api.sync_failed.emit(result.error)
		if result.status == 0 or result.status >= 500:
			_api.retry_save_later()
	return result
