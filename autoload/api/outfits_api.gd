class_name OutfitsApi
extends RefCounted
## Outfits: the catalog, the ones the character owns and the one worn.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


func refresh_outfits() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	var result: Dictionary = await _api.request("GET", "/players/%d/outfits" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary:
		set_outfits(result.data)
	return result


## Buys an outfit with gems (once) and puts it on.
func buy_outfit(key: String) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Entre com sua conta para comprar trajes.")
	var result: Dictionary = await _api.request("POST", "/players/%d/outfits/buy" % int(_api.active_player.id), {"outfit": key})
	if result.ok and result.data is Dictionary:
		set_outfits(result.data)
	return result


## Puts on an outfit the character owns.
func wear_outfit(key: String) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Entre com sua conta para vestir trajes.")
	var result: Dictionary = await _api.request("POST", "/players/%d/outfits/wear" % int(_api.active_player.id), {"outfit": key})
	if result.ok and result.data is Dictionary:
		set_outfits(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func set_outfits(data: Dictionary) -> void:
	if data.get("catalog") is Array:
		_api.outfit_catalog = (data["catalog"] as Array).duplicate(true)
	if data.get("owned") is Array:
		_api.owned_outfits = (data["owned"] as Array).duplicate()
	if data.has("worn"):
		var worn := str(data["worn"])
		_api.worn_outfit = "" if worn == "aventureiro" else worn
		if not _api.active_player.is_empty():
			_api.active_player["outfitName"] = _api.worn_outfit
	if data.has("gems"):
		_api._set_gems(int(data["gems"]))
	_api.outfits_changed.emit()
