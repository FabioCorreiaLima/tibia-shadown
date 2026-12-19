class_name DangerApi
extends RefCounted
## Danger levels: what each stage has unlocked and what the chosen level changes.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


## Reads which danger level each stage is open to for the active character.
func refresh_danger_levels() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	var result: Dictionary = await _api.request("GET", "/players/%d/stages/danger" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary:
		set_danger_levels(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func set_danger_levels(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		_api.danger_rules.merge(data.rules, true)
	_api.danger_unlocked = {}
	for item in data.get("items", []):
		if item is Dictionary:
			_api.danger_unlocked[str(item.get("stageId", ""))] = int(item.get("unlocked", 0))


func danger_unlocked_for(stage_id: String) -> int:
	return int(_api.danger_unlocked.get(stage_id, 0))


func danger_health_multiplier() -> float:
	return 1.0 + float(_api.danger_rules.get("monsterHealthPerLevel", 0.0)) * _api.current_danger


func danger_damage_multiplier() -> float:
	return 1.0 + float(_api.danger_rules.get("monsterDamagePerLevel", 0.0)) * _api.current_danger


func danger_experience_multiplier() -> float:
	return 1.0 + float(_api.danger_rules.get("experiencePerLevel", 0.0)) * _api.current_danger
