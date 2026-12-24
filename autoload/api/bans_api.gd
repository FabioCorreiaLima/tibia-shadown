class_name BansApi
extends RefCounted
## The GM's bans, by account and by network; the server refuses everyone else.
## ApiClient keeps the public name and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


## {items: [{userId, characters, until, reason, addressUntil}]}
func bans() -> Dictionary:
	return await _api.request("GET", "/gm/bans")


## Bans the account of this character; `close_address` also closes the network it plays from.
func ban(character: String, days: int, reason: String, close_address: bool) -> Dictionary:
	return await _api.request("POST", "/gm/bans", {"character": character, "days": days, "reason": reason, "closeAddress": close_address})


func lift_ban(user_id: int) -> Dictionary:
	return await _api.request("DELETE", "/gm/bans/%d" % user_id)
