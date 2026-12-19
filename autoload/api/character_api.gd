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
	if not _api.has_active_player():
		return _api._fail(0, "Nenhum personagem conectado.")
	var path := "/players/%d/state" % int(_api.active_player.id)
	var remote: Dictionary = await _api.request("GET", path)
	if not remote.ok:
		return remote
	var has_save: bool = remote.data is Dictionary \
		and remote.data.get("state") is Dictionary \
		and not (remote.data.get("state") as Dictionary).is_empty()
	if not has_save:
		# A new character starts from a fresh save, never from whatever
		# another account or character left on this device.
		DataPersistenceManager.replace_player_data({}, false)
		_prepare_class(class_id)
		return await _push_state_now()
	DataPersistenceManager.replace_player_data(remote.data.state, false)
	_prepare_class(class_id)
	return remote


func _prepare_class(class_id: String) -> void:
	if class_id.is_empty():
		return
	DataPersistenceManager.ensure_class(class_id)
	DataPersistenceManager.set_class_stat(class_id, "unlocked", true)
	DataPersistenceManager.set_current_class(class_id)
	_adopt_server_level(class_id)


## The server is what grows a character's level. The save may show more (from
## before the server counted experience), but it never stays below the server.
func apply_server_level(level: int, experience: int) -> void:
	if not _api.has_active_player() or level < 1:
		return
	_api.active_player["level"] = level
	_api.active_player["experience"] = max(experience, 0)
	_adopt_server_level(DataPersistenceManager.get_current_class())


func _adopt_server_level(class_id: String) -> void:
	if class_id.is_empty() or not _api.has_active_player():
		return
	var server_level := int(_api.active_player.get("level", 1))
	var server_xp := int(_api.active_player.get("experience", 0))
	var saved_level := int(DataPersistenceManager.get_class_stat(class_id, "level", 1))
	var saved_xp := int(DataPersistenceManager.get_class_stat(class_id, "xp", 0))
	if server_level < saved_level or (server_level == saved_level and server_xp <= saved_xp):
		return
	DataPersistenceManager.set_class_stat(class_id, "level", server_level)
	DataPersistenceManager.set_class_stat(class_id, "xp", server_xp)
	DataPersistenceManager.set_player_stat("level", server_level)
	DataPersistenceManager.set_player_stat("xp", server_xp)


## Asks the server to start timing a stage run. The server keeps the clock,
## so a run only counts if it was started here first.
func start_stage_run(stage_id: String) -> Dictionary:
	_api._run = {}
	if not _api.has_active_player() or stage_id.is_empty():
		return _api._fail(0, "Offline")
	var path := "/players/%d/stages/%s/start" % [int(_api.active_player.id), stage_id]
	var result: Dictionary = await _api.request("POST", path, {"danger": _api.current_danger})
	if result.ok:
		_api._run = {"stage_id": stage_id, "run_id": str(result.data.runId)}
	return result


## Starts a run for the stage whose scene is open, if it is one.
func start_stage_run_for_scene(scene_path: String) -> void:
	for stage in StageRegistry.all():
		if str(stage.get("scene", "")) == scene_path:
			await start_stage_run(str(stage.get("id", "")))
			return


## Says how the run ended. Time, score, experience and gold are worked out by
## the server, so the game only sends whether the stage was cleared and the kills.
func report_stage_run(stage_id: String, cleared: bool, kills: int = 0) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	if _api._run.is_empty() or str(_api._run.get("stage_id", "")) != stage_id:
		return _api._fail(0, "Esta partida não foi iniciada no servidor")
	var body := {"runId": _api._run.run_id, "cleared": cleared, "kills": max(kills, 0)}
	_api._run = {}
	var result: Dictionary = await _api.request("POST", "/players/%d/stages/%s/runs" % [int(_api.active_player.id), stage_id], body)
	if result.ok and result.data is Dictionary and result.data.get("gems") is Dictionary:
		_api._set_gems(int(result.data.gems.get("balance", _api.gems)))
	if result.ok and result.data is Dictionary and result.data.get("gold") is Dictionary:
		_api._set_gold(int(result.data.gold.get("balance", _api.gold)))
	if result.ok and result.data is Dictionary and result.data.get("experience") is Dictionary:
		var xp: Dictionary = result.data.experience
		apply_server_level(int(xp.get("level", 1)), int(xp.get("experience", 0)))
	if result.ok and result.data is Dictionary:
		_api.apply_items(result.data.get("items"))
	return result


func _push_state_now() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	var body := {"state": DataPersistenceManager.get_player_data()}
	var result: Dictionary = await _api.request("PUT", "/players/%d/state" % int(_api.active_player.id), body)
	if not result.ok:
		_api.sync_failed.emit(result.error)
	return result
