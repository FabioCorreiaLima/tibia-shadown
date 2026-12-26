class_name LootFilterApi
extends ApiPart
## Items the character sells at the end of a hunt instead of carrying. A piece
## better than the ordinary one is always kept; the server sees to it.

## Ids of the items sold on the spot.
var ignored: Array[String] = []


func forget() -> void:
	ignored = []


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	ignored.assign(data.get("ignored", []))


func set_ignored(item_id: String, on: bool) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/loot-filter", {"item": item_id, "ignored": on})
	if answered(result):
		apply(result.data)
	return result
