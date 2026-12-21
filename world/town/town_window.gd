class_name TownWindow
extends RefCounted
## Base of every window of the town. A window gets the town, opens itself with
## _hub.open_modal() and reaches the other windows through _hub.windows.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _hub: Node


func _init(hub: Node) -> void:
	_hub = hub


## The active character's id on the server, or 0 without one.
func _own_id() -> int:
	return int(ApiClient.active_player.get("id", 0)) if ApiClient.has_active_player() else 0
