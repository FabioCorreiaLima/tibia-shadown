class_name TownApi
extends RefCounted
## Everything the town shows as the character enters it, read in one call
## (GET /players/:id/town). Each part goes to the file that looks after it.

## Waits before each try: without this answer the town has nothing to show.
const WAITS: Array[float] = [0.0, 2.0, 5.0, 10.0]

var _api: Node
## Asked for when the character was picked, for the first time it enters.
var _asked_ahead := false


func _init(api: Node) -> void:
	_api = api


## Asks while the town is still loading; its first refresh uses this answer.
func ask_ahead() -> void:
	refresh_town()
	_asked_ahead = true


func forget() -> void:
	_asked_ahead = false


func refresh_town() -> void:
	if _asked_ahead:
		_asked_ahead = false
		return
	var player_id: Variant = _api.active_player.get("id")
	for wait in WAITS:
		if wait > 0.0:
			await _api.get_tree().create_timer(wait).timeout
		if not _api.has_active_player() or _api.active_player.get("id") != player_id:
			return
		# A bag change on its way would make this bag an old one.
		await _api.items_idle()
		var result: Dictionary = await _api.player_request("GET", "/town")
		if result.ok and result.data is Dictionary:
			set_town(result.data)
			return


## Stores the server's answer; public so tests can feed it.
func set_town(data: Dictionary) -> void:
	var takers := {
		"items": _api.apply_items, "wear": _api.set_wear, "forge": _api.set_forge, "enchantments": _api.set_enchantments,
		"gems": _api.set_gem_wallet, "gold": _api.set_gold_wallet, "outfits": _api.set_outfits, "stamina": _api.set_stamina,
		"training": _api.set_idle_training, "danger": _api.set_danger_levels, "creature": _api.set_daily_creature,
		"boss": _api.set_daily_boss, "events": _api.set_timed_events,
	}
	for part: String in takers:
		if data.get(part) is Dictionary:
			(takers[part] as Callable).call(data[part])
