class_name IdleTrainingApi
extends ApiPart
## Offline time: training at the camp or hunting in a stage while the character
## is away from the town. Start, claim and what was earned so far.

signal changed(status: Dictionary)

## From the server: {training, stageId, elapsedSeconds, experienceReady, rules}.
var status: Dictionary = {}

## When the last answer was read, to count on from there with the local clock.
var _read_at := 0.0


func forget() -> void:
	apply({})


## Leaves to hunt offline in this stage; without one, to train.
func start(stage: String = "") -> Dictionary:
	var body := {} if stage.is_empty() else {"stageId": stage}
	var result: Dictionary = await _api.player_request("POST", "/training/start", body)
	if answered(result):
		_api.stamina.apply(result.data.get("stamina"))
		apply(result.data)
	return result


## Comes back to town; the server gives what was earned.
func claim() -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/training/claim", {})
	if answered(result):
		_api.take_balance(result.data)
		_api.character.take_experience(result.data.get("experience"))
		_api.wear.apply_gear(result.data.get("gear"))
		apply({"training": false, "rules": _rules()})
	return result


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	status = data.duplicate()
	_read_at = Time.get_unix_time_from_system()
	changed.emit(status)


## Training or hunting offline: the character is not in town.
func is_away() -> bool:
	return bool(status.get("training", false))


## The stage of the offline hunt; empty while training.
func stage_id() -> String:
	var stage: Variant = status.get("stageId")
	return str(stage) if stage != null else ""


## Seconds away, counted on from the last read, up to the most that pays.
func seconds_away() -> float:
	if not is_away():
		return 0.0
	var seconds := float(status.get("elapsedSeconds", 0)) + maxf(0.0, Time.get_unix_time_from_system() - _read_at)
	return minf(seconds, rule("maxHours") * 3600.0)


## {experience, gold, training} earned by now, with the pace the server gave. The server
## still decides what is paid, and which items the monsters left.
func gains() -> Dictionary:
	var seconds := seconds_away()
	var hours := seconds / 3600.0 if seconds >= rule("minMinutes") * 60.0 else 0.0
	return {"experience": floori(hours * rule("experiencePerHour")), "gold": floori(hours * rule("goldPerHour")),
		"training": floori(hours * rule("trainingPerHour"))}


## One number of the server's pace: experiencePerHour, goldPerHour,
## trainingPerHour, maxHours or minMinutes.
func rule(key: String) -> float:
	return float(_rules().get(key, 0))


func _rules() -> Dictionary:
	var rules: Variant = status.get("rules")
	return rules if rules is Dictionary else {}
