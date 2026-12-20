class_name ItemsApi
extends RefCounted
## The bag and worn items the server keeps. Changes go out one at a time.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


## Reads the bag and the worn items the server keeps.
func refresh_items() -> ItemBagResponse:
	if not _api.has_active_player():
		_api._fail(0, "Offline")
		return ItemBagResponse.new()
	await _items_idle()
	var result: Dictionary = await _api.request("GET", "/players/%d/items" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary:
		var response := ItemBagResponse.from_dict(result.data)
		apply_items(response)
		return response
	return ItemBagResponse.new()


## Hands the server's bag to the game. Ignored while changes made here are
## still on their way, so a late answer never undoes them; the last answer wins.
func apply_items(view: Variant) -> void:
	var bag_data: Dictionary = {}
	if view is ItemBagResponse:
		bag_data = view.raw
	elif view is Dictionary:
		bag_data = view
	else:
		return
	if not bag_data.has("bag"):
		return
	if _api._items_busy or not _api._items_queue.is_empty():
		return
	_api.items_changed.emit(bag_data)


## Sends one bag change ("equip", "unequip", "move", "use" or "discard"). Changes
## go out one at a time in order. When the server refuses one, the game takes
## the server's bag again.
func items_action(action: String, body: Dictionary) -> void:
	if not _api.has_active_player():
		return
	_api._items_queue.append([action, body])
	if _api._items_busy:
		return
	_api._items_busy = true
	var last: Dictionary = {}
	var refused := false
	while not _api._items_queue.is_empty():
		var next: Array = _api._items_queue.pop_front()
		var result: Dictionary = await _api.request("POST", "/players/%d/items/%s" % [int(_api.active_player.id), str(next[0])], next[1])
		if result.ok and result.data is Dictionary:
			var data: Dictionary = result.data
			last = data.get("items", data) if data.get("items") is Dictionary else data
		else:
			refused = true
			_api.sync_failed.emit(str(result.get("error", "")))
	_api._items_busy = false
	if refused or last.is_empty():
		refresh_items()
	else:
		apply_items(last)


func _items_idle() -> void:
	while _api._items_busy:
		await _api.get_tree().process_frame
