class_name IdleTrainingApi
extends RefCounted
## Idle training at the camp: start, claim and the experience earned so far.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


## Reads whether the active character is training at the camp and what it earned.
func refresh_idle_training() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	var result: Dictionary = await _api.request("GET", "/players/%d/training" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary:
		set_idle_training(result.data)
	return result


func start_idle_training() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	var result: Dictionary = await _api.request("POST", "/players/%d/training/start" % int(_api.active_player.id), {})
	if result.ok and result.data is Dictionary:
		set_idle_training(result.data)
	return result


## Ends training; the server gives the experience it earned.
func claim_idle_training() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	var result: Dictionary = await _api.request("POST", "/players/%d/training/claim" % int(_api.active_player.id), {})
	if result.ok and result.data is Dictionary:
		var xp: Variant = result.data.get("experience")
		if xp is Dictionary:
			_api.apply_server_level(int(xp.get("level", 1)), int(xp.get("experience", 0)))
		set_idle_training({"training": false, "elapsedSeconds": 0, "experienceReady": 0, "rules": _api.idle_training.get("rules", {})})
	return result


## Stores the server's answer; public so tests can feed it.
func set_idle_training(data: Dictionary) -> void:
	_api.idle_training = data.duplicate()
	_api._idle_training_read_at = Time.get_unix_time_from_system()
	_api.idle_training_changed.emit(_api.idle_training)


func is_idle_training() -> bool:
	return bool(_api.idle_training.get("training", false))


## Experience the training has earned by now, counted on from the last read
## with the server's rules. The server still decides what is paid.
func idle_training_experience_now() -> int:
	if not is_idle_training():
		return 0
	var rules: Dictionary = _api.idle_training.get("rules", {}) if _api.idle_training.get("rules") is Dictionary else {}
	var per_hour := float(rules.get("experiencePerHour", 6))
	var max_hours := float(rules.get("maxHours", 12))
	var min_minutes := float(rules.get("minMinutes", 10))
	var seconds := float(_api.idle_training.get("elapsedSeconds", 0)) + maxf(0.0, Time.get_unix_time_from_system() - _api._idle_training_read_at)
	if seconds < min_minutes * 60.0:
		return 0
	return int(floor(minf(seconds, max_hours * 3600.0) / 3600.0 * per_hour))
