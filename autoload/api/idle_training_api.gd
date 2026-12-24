class_name IdleTrainingApi
extends RefCounted
## Offline time: training at the camp or hunting in a stage while the character
## is away from the town. Start, claim and what was earned so far.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node
## When the last answer was read, to count on from there with the local clock.
var _read_at := 0.0


func _init(api: Node) -> void:
	_api = api


## Reads whether the active character is away and what it earned.
func refresh_idle_training() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/training")
	if result.ok and result.data is Dictionary:
		set_idle_training(result.data)
	return result


## Leaves to hunt offline in this stage; without one, to train.
func start_idle_training(stage_id: String = "") -> Dictionary:
	var body := {} if stage_id.is_empty() else {"stageId": stage_id}
	var result: Dictionary = await _api.player_request("POST", "/training/start", body)
	if result.ok and result.data is Dictionary:
		_api.set_stamina(result.data.get("stamina"))
		set_idle_training(result.data)
	return result


## Comes back to town; the server gives what was earned.
func claim_idle_training() -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/training/claim", {})
	if result.ok and result.data is Dictionary:
		var xp: Variant = result.data.get("experience")
		if xp is Dictionary:
			_api.apply_server_level(int(xp.get("level", 1)), int(xp.get("experience", 0)))
		if result.data.get("gold") is Dictionary:
			_api.set_gold(int(result.data["gold"].get("balance", 0)))
		_api.apply_items(result.data.get("items"))
		_api.apply_gear(result.data.get("gear"))
		set_idle_training({"training": false, "rules": _rules()})
	return result


## Stores the server's answer; public so tests can feed it.
func set_idle_training(data: Dictionary) -> void:
	_api.idle_training = data.duplicate()
	_read_at = Time.get_unix_time_from_system()
	_api.idle_training_changed.emit(_api.idle_training)


## Training or hunting offline: the character is not in town.
func is_away() -> bool:
	return bool(_api.idle_training.get("training", false))


## The stage of the offline hunt; empty while training.
func offline_stage() -> String:
	var stage: Variant = _api.idle_training.get("stageId")
	return str(stage) if stage != null else ""


## Seconds away, counted on from the last read, up to the most that pays.
func offline_seconds() -> float:
	if not is_away():
		return 0.0
	var seconds := float(_api.idle_training.get("elapsedSeconds", 0)) + maxf(0.0, Time.get_unix_time_from_system() - _read_at)
	return minf(seconds, rule("maxHours") * 3600.0)


## {experience, gold} earned by now, with the server's rules. The server still
## decides what is paid, and which items the monsters left.
func offline_gains() -> Dictionary:
	var seconds := offline_seconds()
	if seconds < rule("minMinutes") * 60.0:
		return {"experience": 0, "gold": 0}
	var hours := seconds / 3600.0
	if offline_stage().is_empty():
		return {"experience": floori(hours * rule("experiencePerHour")), "gold": 0}
	var kills := floori(hours * rule("killsPerHour"))
	return {"experience": roundi(kills * rule("experiencePerKill")), "gold": roundi(kills * rule("goldPerKill"))}


## One of the server's rules; the values here serve until it answers.
func rule(key: String) -> float:
	const UNTIL_ANSWER := {"experiencePerHour": 6, "killsPerHour": 10, "experiencePerKill": 0.45, "goldPerKill": 1, "maxHours": 12, "minMinutes": 10}
	return float(_rules().get(key, UNTIL_ANSWER[key]))


func _rules() -> Dictionary:
	var rules: Variant = _api.idle_training.get("rules")
	return rules if rules is Dictionary else {}
