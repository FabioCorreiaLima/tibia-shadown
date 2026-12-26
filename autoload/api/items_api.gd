class_name ItemsApi
extends ApiPart
## The bag and worn items the server keeps. Changes go out one at a time.

## What the server keeps: {bag, equipment, ...}.
signal changed(view: Dictionary)

## Waits before each try to read the bag again after a change failed.
const RELOAD_WAITS: Array[float] = [0.0, 2.0, 5.0, 10.0]

## Bag changes on their way, in the order they were made: [action, body].
var _queue: Array[Array] = []
var _busy := false


## Reads the bag and the worn items the server keeps.
func refresh() -> Dictionary:
	await settled()
	var result: Dictionary = await _api.player_request("GET", "/items")
	if answered(result):
		apply(result.data)
	return result


## Hands the server's bag to the game. Ignored while changes made here are
## still on their way, so a late answer never undoes them; the last answer wins.
func apply(view: Variant) -> void:
	if not (view is Dictionary) or not (view as Dictionary).has("bag"):
		return
	if _busy or not _queue.is_empty():
		return
	changed.emit(view)


## Sends one bag change ("equip", "unequip", "move", "use", "lock" or "discard"). Changes
## go out one at a time in order. They point at places in the bag, so when the
## server refuses one the rest is dropped and the game takes the server's bag.
func change(action: String, body: Dictionary) -> void:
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
		if answered(result):
			var data: Dictionary = result.data
			last = data["items"] if data.get("items") is Dictionary else data
			_api.stamina.apply(data.get("stamina"))
		elif result.code != _api.OTHER_CHARACTER:
			failed = result
			_queue.clear()
	_busy = false
	if not failed.is_empty():
		_api.sync_failed.emit(str(failed.error))
		_reload_bag()
	elif not last.is_empty():
		apply(last)


## The bag on screen may no longer match the server's: reads it until it answers.
func _reload_bag() -> void:
	var player_id: Variant = _api.active_player.get("id")
	for wait in RELOAD_WAITS:
		if wait > 0.0:
			await _api.get_tree().create_timer(wait).timeout
		if _api.active_player.get("id") != player_id or (await refresh()).ok:
			return


## The changes not sent yet were for this character, and its bag must not show
## for who comes next.
func forget() -> void:
	_queue.clear()
	changed.emit({"bag": []})


## Waits until no bag change is on its way.
func settled() -> void:
	while _busy:
		await _api.get_tree().process_frame
