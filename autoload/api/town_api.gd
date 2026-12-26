class_name TownApi
extends ApiPart
## Everything the town shows as the character enters it, read in one call
## (GET /players/:id/town). Each part goes to the file that looks after it.

## Waits before each try: without this answer the town has nothing to show.
const WAITS: Array[float] = [0.0, 2.0, 5.0, 10.0]

## Asked for when the character was picked, for the first time it enters.
var _asked_ahead := false


## Asks while the town is still loading; its first refresh uses this answer.
func ask_ahead() -> void:
	refresh()
	_asked_ahead = true


func forget() -> void:
	_asked_ahead = false


func refresh() -> void:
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
		await _api.items.settled()
		var result: Dictionary = await _api.player_request("GET", "/town")
		if answered(result):
			apply(result.data)
			return


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	var takers := {
		"items": _api.items.apply, "wear": _api.wear.apply, "forge": _api.forge.apply, "enchantments": _api.enchantments.apply,
		"gems": _api.wallet.apply_gems, "gold": _api.wallet.apply_gold, "outfits": _api.outfits.apply, "stamina": _api.stamina.apply,
		"training": _api.idle.apply, "danger": _api.danger.apply, "creature": _api.daily.apply_creature,
		"boss": _api.daily.apply_boss, "events": _api.daily.apply_events, "vip": _api.vip.apply, "bestiary": _api.bestiary.apply,
		"skills": _api.skills.apply, "lootFilter": _api.loot_filter.apply, "friends": _api.friends.apply_waiting,
	}
	for part: String in takers:
		if data.get(part) is Dictionary:
			(takers[part] as Callable).call(data[part])
