class_name ApiPart
extends RefCounted
## One subject of the server (the forge, the market, the bag...): its calls and
## what it last answered. ApiClient has one of each and the session they share.

var _api: Node


func _init(api: Node) -> void:
	_api = api


## Drops what belongs to the character who left.
func forget() -> void:
	pass


## True when the server did it and sent something back.
static func answered(result: Dictionary) -> bool:
	return result.ok and result.data is Dictionary
