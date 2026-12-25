class_name BansApi
extends ApiPart
## The GM's bans, by account and by network; the server refuses everyone else.


## {items: [{userId, characters, until, reason, addressUntil}]}
func list_all() -> Dictionary:
	return await _api.request("GET", "/gm/bans")


## Bans the account of this character; `close_address` also closes the network it plays from.
func ban(character: String, days: int, reason: String, close_address: bool) -> Dictionary:
	return await _api.request("POST", "/gm/bans", {"character": character, "days": days, "reason": reason, "closeAddress": close_address})


func lift(user_id: int) -> Dictionary:
	return await _api.request("DELETE", "/gm/bans/%d" % user_id)
