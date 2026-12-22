class_name ItemsApi
extends RefCounted
## The bag and worn items the server keeps. Changes go out one at a time.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node
## Bag changes on their way, in the order they were made: [action, body].
var _queue: Array[Array] = []
var _busy := false


func _init(api: Node) -> void:
	_api = api


## Reads the bag and the worn items the server keeps.
func refresh_items() -> Dictionary:
	await items_idle()
	var result: Dictionary = await _api.player_request("GET", "/items")
	if result.ok and result.data is Dictionary:
		apply_items(result.data)
	return result


## Hands the server's bag to the game. Ignored while changes made here are
## still on their way, so a late answer never undoes them; the last answer wins.
func apply_items(view: Variant) -> void:
	if not (view is Dictionary) or not (view as Dictionary).has("bag"):
		return
	if _busy or not _queue.is_empty():
		return
	_api.items_changed.emit(view)


## Sends one bag change ("equip", "unequip", "move", "use", "lock" or "discard"). Changes
## go out one at a time in order. They point at places in the bag, so when the
## server refuses one the rest is dropped and the game takes the server's bag.
func items_action(action: String, body: Dictionary) -> void:
	if not _api.has_active_player():
		return
	_queue.append([action, body])
	if _busy:
		return
	_busy = true
	var last: Dictionary = {}
	var failed: Dictionary = {}
	while not _queue.is_empty():
		var next: Array = _queue.pop_front()
		var result: Dictionary = await _api.player_request("POST", "/items/%s" % str(next[0]), next[1])
		if result.ok and result.data is Dictionary:
			var data: Dictionary = result.data
			last = data["items"] if data.get("items") is Dictionary else data
		elif result.code != _api.OTHER_CHARACTER:
			failed = result
			_queue.clear()
	_busy = false
	if not failed.is_empty():
		_api.sync_failed.emit(str(failed.error))
		refresh_items()
	elif not last.is_empty():
		apply_items(last)


## Drops the changes not sent yet; they were for a character no longer played.
func forget_queue() -> void:
	_queue.clear()


## Waits until no bag change is on its way.
func items_idle() -> void:
	while _busy:
		await _api.get_tree().process_frame
