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
	var result: Dictionary = await _api.player_request("GET", "/forge")
	if result.ok and result.data is Dictionary:
		set_forge(result.data)
	return result


## One try at the next tier; the server rolls and takes the gold and the dust.
func forge_item(item_key: String) -> Dictionary:
	return await _work_on(item_key, "/forge")


## The next rarity for an item at the highest tier; it always works.
func raise_rarity(item_key: String) -> Dictionary:
	return await _work_on(item_key, "/forge/rarity")


func _work_on(item_key: String, path: String) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", path, {"item": item_key}, "Entre com sua conta para usar a forja.")
	if result.ok and result.data is Dictionary:
		_api.set_gold(int(result.data.get("gold", _api.gold)))
		_api.dust = int(result.data.get("dust", _api.dust))
		_api.forge_tiers[item_key] = int(result.data.get("tier", forge_tier(item_key)))
		_api.forge_rarities[item_key] = int(result.data.get("raised", forge_raised(item_key)))
		_api.forge_changed.emit(_api.forge_tiers)
	return result


## Destroys an item of the bag; the server answers with the dust and the new bag.
func dismantle_item(index: int, item_key: String, quantity: int) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/forge/dismantle", {"index": index, "item": item_key, "quantity": quantity})
	if result.ok and result.data is Dictionary:
		_api.dust = int(result.data.get("dust", _api.dust))
		_api.apply_items(result.data.get("items"))
	return result


## Stores the server's answer; public so tests can feed it.
func set_forge(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		_api.forge_rules = (data["rules"] as Dictionary).duplicate()
	_api.forge_tiers = {}
	_api.forge_rarities = {}
	for entry in data.get("upgrades", []):
		if entry is Dictionary:
			_api.forge_tiers[str(entry.get("itemKey", ""))] = int(entry.get("tier", 0))
			_api.forge_rarities[str(entry.get("itemKey", ""))] = int(entry.get("raised", 0))
	_api.dust = int(data.get("dust", 0))
	_api.forge_changed.emit(_api.forge_tiers)


func forge_tier(item_key: String) -> int:
	return int(_api.forge_tiers.get(item_key, 0))


## Rarities the item gained at the forge.
func forge_raised(item_key: String) -> int:
	return int(_api.forge_rarities.get(item_key, 0))


## What the forge adds to one of the item's numbers (attack, defense, armor).
func forge_bonus(item_key: String, base: int) -> int:
	return forge_bonus_at(forge_tier(item_key), forge_raised(item_key), base)


## The same for any tier and rarity, to show what the next ones give. The
## server counts it the same way (forgedValue).
func forge_bonus_at(tier: int, raised: int, base: int) -> int:
	var share: float = float(_api.forge_rules.get("bonusPerTier", 0.1)) * tier + float(_api.forge_rules.get("bonusPerRarity", 0.25)) * raised
	return maxi(1, roundi(base * share)) if base > 0 and share > 0.0 else 0
