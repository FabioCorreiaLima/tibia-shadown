class_name StagesApi
extends ApiPart
## The hunts: what a stage pays and drops, the run the server times over HTTP
## and the revive. While connected the world server times the run (NetworkManager).

## The open run: {stage_id, run_id}; empty when none.
var run: Dictionary = {}
## Gems to get back up in a stage.
var revive_cost := 15


func forget() -> void:
	run = {}


## What every stage's monsters and boss drop, for the item catalogue.
func drops() -> Dictionary:
	return await _api.request("GET", "/stages/drops", null, false)


## What a stage pays and can drop, for the portal's info window.
func info(stage_id: String) -> Dictionary:
	return await _api.request("GET", "/stages/%s/info" % stage_id.uri_encode(), null, false)


## Asks the server to start timing a run. The server keeps the clock, so a run
## only counts if it was started here first.
func start(stage_id: String) -> Dictionary:
	run = {}
	if stage_id.is_empty():
		return _api.fail(0, "Offline")
	var result: Dictionary = await _api.player_request("POST", "/stages/%s/start" % stage_id, {"danger": _api.danger.current})
	if answered(result):
		run = {"stage_id": stage_id, "run_id": str(result.data.runId)}
	return result


## Starts a run for the stage whose scene is open, if it is one.
func start_for_scene(scene_path: String) -> void:
	var stage_id := StageRegistry.id_of_scene(scene_path)
	if not stage_id.is_empty():
		await start(stage_id)


## Says how the run ended. Time, score, experience and gold are worked out by
## the server, so the game only sends whether the stage was cleared, the kills,
## the luck with items (SpellBoons) and how many fell of each monster.
func report(stage_id: String, cleared: bool, kills: int = 0, fortune: int = 0, monsters: Dictionary = {}) -> Dictionary:
	if str(run.get("stage_id", "")) != stage_id:
		return _api.fail(0, "Esta partida não foi iniciada no servidor")
	var body := {"runId": run.run_id, "cleared": cleared, "kills": maxi(kills, 0), "fortune": fortune, "monsters": monsters}
	var result: Dictionary = await _api.player_request("POST", "/stages/%s/runs" % stage_id, body)
	# Without an answer the run stays open on the server, so it can be sent again; it pays only once.
	if result.ok or str(result.code) == "RUN_NOT_OPEN":
		run = {}
	if answered(result):
		_api.take_balance(result.data)
		_api.character.take_experience(result.data.get("experience"))
		_api.wear.apply_gear(result.data.get("gear"))
	return result


## Pays the revive in the stage being played: through the world server, or
## through the run opened with the stage if the connection dropped.
func revive() -> Dictionary:
	if not NetworkManager.stage.current.is_empty():
		var reply: Dictionary = await NetworkManager.stage.revive()
		return _revive_answer({"ok": bool(reply.get("ok", false)), "error": str(reply.get("message", "")), "code": str(reply.get("code", ""))})
	if run.is_empty():
		return _api.fail(0, "Esta partida não foi iniciada no servidor.")
	var result: Dictionary = await _api.player_request("POST", "/stages/%s/revive" % str(run.stage_id), {"runId": run.run_id}, "Entre com sua conta para usar gemas.")
	if answered(result):
		_api.take_balance(result.data)
	return _revive_answer(result)


## The game asks for one revive in each run, so "already used" means that the
## first try was paid and only its answer got lost.
func _revive_answer(result: Dictionary) -> Dictionary:
	if not result.ok and str(result.code) == "REVIVE_USED":
		result["ok"] = true
		_api.wallet.refresh_gems()
	return result
