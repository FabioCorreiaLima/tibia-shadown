class_name FeedbackApi
extends RefCounted
## What the player writes to the makers of the game.
## ApiClient keeps the public name and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


## `kind`: "suggestion", "bug" or "praise".
func send_feedback(kind: String, message: String) -> Dictionary:
	return await _api.player_request("POST", "/feedback", {"kind": kind, "message": message})
