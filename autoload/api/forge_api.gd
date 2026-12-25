class_name ForgeApi
extends ApiPart
## The forge: how far each item was forged and one try at the next tier.

signal changed(tiers: Dictionary)

## Forged tiers by item key ({"faca": 2}).
var tiers: Dictionary = {}
## Dismantled items leave dust; the forge spends it.
var dust := 0
## The costs, chances, bonusPerTier and maxTier of the server; empty until the first answer.
var rules: Dictionary = {}


func forget() -> void:
	rules = {}
	apply({})



## Reads how far the active character forged each item.
func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/forge")
	if answered(result):
		apply(result.data)
	return result


## One try at the next tier; the server rolls and takes the gold and the dust.
func upgrade(item_key: String) -> Dictionary:
	return await _work_on(item_key, "/forge")


## The next rarity for the worn piece of an item at the highest tier; it always works.
func raise_rarity(item_key: String) -> Dictionary:
	return await _work_on(item_key, "/forge/rarity")


func _work_on(item_key: String, path: String) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", path, {"item": item_key}, "Entre com sua conta para usar a forja.")
	if answered(result):
		_api.take_balance(result.data)
		tiers[item_key] = int(result.data.get("tier", tier_of(item_key)))
		changed.emit(tiers)
	return result


## Destroys an item of the bag; the server answers with the dust and the new bag.
func dismantle(index: int, item_key: String, quantity: int) -> Dictionary:
	var result: Dictionary = await _api.player_request("POST", "/forge/dismantle", {"index": index, "item": item_key, "quantity": quantity})
	if answered(result):
		_api.take_balance(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		rules = (data["rules"] as Dictionary).duplicate()
	tiers = {}
	for entry in data.get("upgrades", []):
		if entry is Dictionary:
			tiers[str(entry.get("itemKey", ""))] = int(entry.get("tier", 0))
	dust = int(data.get("dust", 0))
	changed.emit(tiers)


func tier_of(item_key: String) -> int:
	return int(tiers.get(item_key, 0))


## What the forge adds to one of the item's numbers (attack, defense, armor).
func bonus(item_key: String, base: int) -> int:
	return bonus_at(tier_of(item_key), base)


## The same for any tier, to show what the next one gives. The
## server counts it the same way (forgedValue).
func bonus_at(tier: int, base: int) -> int:
	var share: float = float(rules.get("bonusPerTier", 0.1)) * tier
	return maxi(1, roundi(base * share)) if base > 0 and share > 0.0 else 0
