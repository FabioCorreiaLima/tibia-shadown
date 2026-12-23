class_name StaminaApi
extends RefCounted
## What each adventure costs and how much stamina the character has. The server
## decides; here the points only count on with the clock between two answers.
## The numbers and signals stay on ApiClient, which forwards to this file.

const STAGE := "stage"
const TRAINING := "training"
const RAID_BOSS := "raidBoss"

var _api: Node
## When the last answer was read, to count on from there with the local clock.
var _read_at := 0.0


func _init(api: Node) -> void:
	_api = api


func refresh_stamina() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/stamina")
	if result.ok and result.data is Dictionary:
		set_stamina(result.data)
	return result


## Stores the server's {current, max, secondsPerPoint, nextIn, costs}; answers
## without stamina (null) change nothing.
func set_stamina(data: Variant) -> void:
	if not data is Dictionary:
		return
	_api.stamina = (data as Dictionary).duplicate(true)
	_read_at = Time.get_unix_time_from_system()
	_api.stamina_changed.emit()


func most() -> int:
	return int(_api.stamina.get("max", 0))


## Points there are by now.
func points() -> int:
	return mini(most(), int(_api.stamina.get("current", 0)) + _points_back())


## Seconds until the next point; 0 when full.
func next_in() -> int:
	if points() >= most():
		return 0
	return ceili(float(_api.stamina.get("nextIn", 0)) + _points_back() * _seconds_per_point() - _elapsed())


func cost(use: String) -> int:
	var costs: Dictionary = _api.stamina.get("costs", {})
	return int(costs.get(use, 0))


## Before the first answer nothing is refused here: the server checks anyway.
func has_enough(use: String) -> bool:
	return _api.stamina.is_empty() or points() >= cost(use)


## What a button says after its name: " (10 de stamina)", or nothing when it is free.
static func price_tag(price: int) -> String:
	return " (%d de stamina)" % price if price > 0 else ""


func _points_back() -> int:
	var waited := _elapsed() - float(_api.stamina.get("nextIn", 0))
	if waited < 0.0 or int(_api.stamina.get("current", 0)) >= most():
		return 0
	return 1 + floori(waited / _seconds_per_point())


func _seconds_per_point() -> float:
	return maxf(1.0, float(_api.stamina.get("secondsPerPoint", 600)))


func _elapsed() -> float:
	return maxf(0.0, Time.get_unix_time_from_system() - _read_at)
