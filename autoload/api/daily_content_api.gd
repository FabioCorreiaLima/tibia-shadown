class_name DailyContentApi
extends RefCounted
## What changes each day: creature of the day, timed events and the daily boss.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


## Asks the server for today's creature; needs no login. Keeps the last answer
## when the server can't be reached.
func refresh_daily_creature() -> Dictionary:
	var result: Dictionary = await _api.request("GET", "/daily-creature", null, false)
	if result.ok and result.data is Dictionary:
		set_daily_creature(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func set_daily_creature(data: Dictionary) -> void:
	var creature: Variant = data.get("creature")
	_api.daily_creature = creature if creature is Dictionary else {}
	_api._daily_creature_day = str(data.get("day", ""))
	_api.daily_creature_changed.emit(_api.daily_creature)


## How much more experience a monster of this family leaves today (1 = normal).
func daily_experience_multiplier(family: String) -> float:
	if family.is_empty() or _api.daily_creature.is_empty():
		return 1.0
	if str(_api.daily_creature.get("family", "")) != family:
		return 1.0
	return maxf(1.0, float(_api.daily_creature.get("experienceMultiplier", 1.0)))


## Asks the server which timed events run now and which come next; needs no
## login. Keeps the last answer when the server can't be reached.
func refresh_timed_events() -> Dictionary:
	var result: Dictionary = await _api.request("GET", "/events", null, false)
	if result.ok and result.data is Dictionary:
		_api.timed_events = result.data
		_api.timed_events_changed.emit(_api.timed_events)
	return result


## One line for the town banner: the running event, else the next one.
func timed_event_text(events: Dictionary) -> String:
	var active: Array = events.get("active", []) if events.get("active") is Array else []
	if not active.is_empty() and active[0] is Dictionary:
		var e: Dictionary = active[0]
		return "%s agora: %s Vale %s." % [str(e.get("title", "")), str(e.get("description", "")), str(e.get("when", ""))]
	var upcoming: Array = events.get("upcoming", []) if events.get("upcoming") is Array else []
	if not upcoming.is_empty() and upcoming[0] is Dictionary:
		var n: Dictionary = upcoming[0]
		return "Próximo evento: %s, %s." % [str(n.get("title", "")), str(n.get("when", ""))]
	return ""


## Reads which stage boss pays a bonus today for the active character.
func refresh_daily_boss() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	var result: Dictionary = await _api.request("GET", "/players/%d/daily-boss" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary:
		set_daily_boss(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func set_daily_boss(data: Dictionary) -> void:
	_api.daily_boss = data.duplicate()
	_api.daily_boss_changed.emit(_api.daily_boss)


## The id of today's boss stage, or "" when there is none or it was already paid.
func daily_boss_stage_id() -> String:
	var stage: Variant = _api.daily_boss.get("stage")
	if not stage is Dictionary or bool(_api.daily_boss.get("claimed", false)):
		return ""
	return str((stage as Dictionary).get("id", ""))
