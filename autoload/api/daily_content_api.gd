class_name DailyContentApi
extends ApiPart
## What changes each day: creature of the day, timed events and the daily boss.

signal creature_changed(creature: Dictionary)
signal events_changed(events: Dictionary)
signal boss_changed(boss: Dictionary)

## {family, name, description, experienceMultiplier}; empty when there is none.
var creature: Dictionary = {}
## {active: [...], upcoming: [...]}, each with title, description and when.
var events: Dictionary = {}
## {day, bonusGold, stage: {id, title, levelRequired} or null, claimed}, for the active character.
var boss: Dictionary = {}


func forget() -> void:
	apply_boss({})



## Asks the server for today's creature; needs no login. Keeps the last answer
## when the server can't be reached.
func refresh_creature() -> Dictionary:
	var result: Dictionary = await _api.request("GET", "/daily-creature", null, false)
	if answered(result):
		apply_creature(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply_creature(data: Dictionary) -> void:
	var today: Variant = data.get("creature")
	creature = today if today is Dictionary else {}
	creature_changed.emit(creature)


## How much more experience a monster of this family leaves today (1 = normal).
func experience_multiplier(family: String) -> float:
	if family.is_empty() or creature.is_empty():
		return 1.0
	if str(creature.get("family", "")) != family:
		return 1.0
	return maxf(1.0, float(creature.get("experienceMultiplier", 1.0)))


## Asks the server which timed events run now and which come next; needs no
## login. Keeps the last answer when the server can't be reached.
func refresh_events() -> Dictionary:
	var result: Dictionary = await _api.request("GET", "/events", null, false)
	if answered(result):
		apply_events(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply_events(data: Dictionary) -> void:
	events = data
	events_changed.emit(events)


## One line for the town banner: the running event, else the next one.
static func event_text(events_now: Dictionary) -> String:
	var active: Array = events_now.get("active", [])
	if not active.is_empty() and active[0] is Dictionary:
		var e: Dictionary = active[0]
		return "%s agora: %s Vale %s." % [str(e.get("title", "")), str(e.get("description", "")), str(e.get("when", ""))]
	var upcoming: Array = events_now.get("upcoming", [])
	if not upcoming.is_empty() and upcoming[0] is Dictionary:
		var n: Dictionary = upcoming[0]
		return "Próximo evento: %s, %s." % [str(n.get("title", "")), str(n.get("when", ""))]
	return ""


## Reads which stage boss pays a bonus today for the active character.
func refresh_boss() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/daily-boss")
	if answered(result):
		apply_boss(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply_boss(data: Dictionary) -> void:
	boss = data.duplicate()
	boss_changed.emit(boss)


## The id of today's boss stage, or "" when there is none or it was already paid.
func boss_stage_id() -> String:
	var stage: Variant = boss.get("stage")
	if not stage is Dictionary or bool(boss.get("claimed", false)):
		return ""
	return str((stage as Dictionary).get("id", ""))
