class_name RankingApi
extends ApiPart
## Ranking, loyalty and ranked duel tables.


## Characters by level in one level range ("todos", "1-9", "10-29", "30-49", "50-100"...).
func table(bracket: String = "todos", page_size: int = 30) -> Dictionary:
	return await _api.request("GET", "/ranking?bracket=%s&pageSize=%d" % [bracket.uri_encode(), page_size], null, false)


## The account's loyalty: days played, level, title and stage experience bonus.
func loyalty() -> Dictionary:
	return await _api.player_request("GET", "/loyalty")


## The ranked duel table of this season (the game's calendar month).
func duel_table() -> Dictionary:
	return await _api.request("GET", "/duels", null, false)


## The active character's place this season, duels left today and latest duels.
func my_duels() -> Dictionary:
	return await _api.player_request("GET", "/duels")


## Where the active character stands in their own level range and overall.
func mine() -> Dictionary:
	return await _api.player_request("GET", "/ranking")
