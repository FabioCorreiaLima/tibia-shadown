class_name StaminaApi
extends ApiPart
## What each adventure costs and how much stamina the character has. The server
## decides; here the points only count on with the clock between two answers.

signal changed

const STAGE := "stage"
const TRAINING := "training"
const RAID_BOSS := "raidBoss"

## From the server: {current, max, secondsPerPoint, nextIn, costs, potion}; empty until known.
var status: Dictionary = {}
## When the last answer was read, to count on from there with the local clock.
var _read_at := 0.0


func forget() -> void:
	apply({})


func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/stamina")
	if answered(result):
		apply(result.data)
	return result


## Stores the server's status; answers
## without stamina (null) change nothing.
func apply(data: Variant) -> void:
	if not data is Dictionary:
		return
	status = (data as Dictionary).duplicate(true)
	_read_at = Time.get_unix_time_from_system()
	changed.emit()


func most() -> int:
	return int(status.get("max", 0))


## Points there are by now.
func points() -> int:
	return mini(most(), int(status.get("current", 0)) + _points_back())


## Seconds until the next point; 0 when full.
func next_in() -> int:
	if points() >= most():
		return 0
	return ceili(float(status.get("nextIn", 0)) + _points_back() * _seconds_per_point() - _elapsed())


func cost(use: String) -> int:
	var costs: Dictionary = status.get("costs", {})
	return int(costs.get(use, 0))


## Before the first answer nothing is refused here: the server checks anyway.
func has_enough(use: String) -> bool:
	return status.is_empty() or points() >= cost(use)


## Why the alchemist's potion would do nothing now; empty when it can be drunk.
func potion_problem() -> String:
	if not status.is_empty() and points() >= most():
		return ErrorText.BY_CODE["STAMINA_FULL"]
	var potion: Dictionary = status.get("potion", {})
	return "" if potion.get("available", true) else ErrorText.BY_CODE["STAMINA_POTION_USED"]


## What a button says after its name: " (10 de stamina)", or nothing when it is free.
static func price_tag(price: int) -> String:
	return " (%d de stamina)" % price if price > 0 else ""


func _points_back() -> int:
	var waited := _elapsed() - float(status.get("nextIn", 0))
	if waited < 0.0 or int(status.get("current", 0)) >= most():
		return 0
	return 1 + floori(waited / _seconds_per_point())


func _seconds_per_point() -> float:
	return maxf(1.0, float(status.get("secondsPerPoint", 600)))


func _elapsed() -> float:
	return maxf(0.0, Time.get_unix_time_from_system() - _read_at)
