class_name ForgeApi
extends RefCounted
## The forge: how far each item was forged and one try at the next tier.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


## Reads how far the active character forged each item.
func refresh_forge() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	var result: Dictionary = await _api.request("GET", "/players/%d/forge" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary:
		set_forge(result.data)
	return result


## One try at the next tier; the server rolls and takes the gems.
func forge_item(item_key: String) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Entre com sua conta para usar a forja.")
	var result: Dictionary = await _api.request("POST", "/players/%d/forge" % int(_api.active_player.id), {"item": item_key})
	if result.ok and result.data is Dictionary:
		_api._set_gold(int(result.data.get("gold", _api.gold)))
		_api.forge_tiers[item_key] = int(result.data.get("tier", forge_tier(item_key)))
		_api.forge_changed.emit(_api.forge_tiers)
	return result


## Stores the server's answer; public so tests can feed it.
func set_forge(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		_api.forge_rules = (data["rules"] as Dictionary).duplicate()
	_api.forge_tiers = {}
	for entry in data.get("upgrades", []):
		if entry is Dictionary:
			_api.forge_tiers[str(entry.get("itemKey", ""))] = int(entry.get("tier", 0))
	_api.forge_changed.emit(_api.forge_tiers)


func forge_tier(item_key: String) -> int:
	return int(_api.forge_tiers.get(item_key, 0))


## What the item's forged tier adds to one of its numbers (attack, defense, armor).
func forge_bonus(item_key: String, base: int) -> int:
	var tier := forge_tier(item_key)
	if tier <= 0 or base <= 0:
		return 0
	return maxi(tier, int(floor(float(base) * float(_api.forge_rules.get("bonusPerTier", 0.1)) * tier)))
