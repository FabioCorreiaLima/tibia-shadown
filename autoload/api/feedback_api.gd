class_name FeedbackApi
extends ApiPart
## What the player writes to the makers of the game.


## `kind`: "suggestion", "bug" or "praise".
func send(kind: String, message: String) -> Dictionary:
	return await _api.player_request("POST", "/feedback", {"kind": kind, "message": message})
