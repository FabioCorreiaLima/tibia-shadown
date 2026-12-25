class_name OutfitsApi
extends ApiPart
## Outfits: the catalog, the ones the character owns and the one worn.

signal changed

## The adventurer's outfit, which everyone has.
const FREE := "aventureiro"

var catalog: Array = []
## The keys the character owns.
var owned: Array = [FREE]
## The key worn; empty is the free one.
var worn := ""


func forget() -> void:
	owned = [FREE]
	worn = ""



func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/outfits")
	if answered(result):
		apply(result.data)
	return result


## Buys an outfit with gems (once) and puts it on.
func buy(key: String) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/outfits/buy", {"outfit": key}, "Entre com sua conta para comprar trajes.")
	if answered(result):
		apply(result.data)
	return result


## Puts on an outfit the character owns.
func wear(key: String) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/outfits/wear", {"outfit": key}, "Entre com sua conta para vestir trajes.")
	if answered(result):
		apply(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	if data.get("catalog") is Array:
		catalog = (data["catalog"] as Array).duplicate(true)
	if data.get("owned") is Array:
		owned = (data["owned"] as Array).duplicate()
	if data.has("worn"):
		var key := str(data["worn"])
		worn = "" if key == FREE else key
		if not _api.active_player.is_empty():
			_api.active_player["outfitName"] = worn
	_api.take_balance(data)
	changed.emit()
