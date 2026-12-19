class_name RankingApi
extends RefCounted
## Ranking, loyalty and ranked duel tables.
## ApiClient keeps the public names and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


## Characters by level in one level range ("todos", "1-9", "10-29", "30-59", "60+").
func ranking(bracket: String = "todos", page_size: int = 30) -> Dictionary:
	return await _api.request("GET", "/ranking?bracket=%s&pageSize=%d" % [bracket.uri_encode(), page_size], null, false)


## The account's loyalty: days played, level, title and stage experience bonus.
func loyalty() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	return await _api.request("GET", "/players/%d/loyalty" % int(_api.active_player.id))


## The ranked duel table of this season (the game's calendar month).
func duel_table() -> Dictionary:
	return await _api.request("GET", "/duels", null, false)


## The active character's place this season, duels left today and latest duels.
func my_duels() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	return await _api.request("GET", "/players/%d/duels" % int(_api.active_player.id))


## Where the active character stands in their own level range and overall.
func my_ranking() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	return await _api.request("GET", "/players/%d/ranking" % int(_api.active_player.id))
