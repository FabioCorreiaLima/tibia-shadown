class_name UpdatesApi
extends ApiPart
## What is new in the game, version by version.


## {items: [{date, title, lines}]}, the newest first; needs no login.
func latest() -> Dictionary:
	return await _api.request("GET", "/updates", null, false)
