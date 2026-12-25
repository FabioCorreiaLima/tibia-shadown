class_name WearApi
extends ApiPart
## Uses left of each kind of equipment and the smith's repairs.

signal changed

## Uses left by kind of item ({"faca": 12}); missing: as good as new.
var uses_by_item: Dictionary = {}
## What the smith charges for each lost use, by rarity.
var rules: Dictionary = {}


func forget() -> void:
	rules = {}
	apply({})



func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/wear")
	if answered(result):
		apply(result.data)
	return result


## Repairs one item, or everything worn down when `item_key` is empty.
func repair(item_key: String = "") -> Dictionary:
	await _api.items.settled()
	var body := {} if item_key.is_empty() else {"item": item_key}
	var result: Dictionary = await _api.player_request("POST", "/wear/repair", body, "Entre com sua conta para consertar.")
	if answered(result):
		_api.take_balance(result.data)
		apply(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		rules = (data["rules"] as Dictionary).duplicate(true)
	uses_by_item = {}
	for entry in data.get("wear", []):
		if entry is Dictionary:
			uses_by_item[str(entry.get("itemKey", ""))] = int(entry.get("usesLeft", 0))
	changed.emit()


## What a finished hunt or invasion spent: the wear and the enchantments left.
func apply_gear(gear: Variant) -> void:
	if not gear is Dictionary:
		return
	apply(gear)
	_api.enchantments.apply({"active": gear.get("enchantments", [])})


## Uses left of the item; an item that never wears has 0 of 0.
func uses_left(item_key: String) -> int:
	var most := ItemDatabase.max_durability(item_key)
	return clampi(int(uses_by_item.get(item_key, most)), 0, most)


func is_broken(item_key: String) -> bool:
	return ItemDatabase.max_durability(item_key) > 0 and uses_left(item_key) == 0


## Gold to bring the item back to new, by the server's rule.
func repair_cost(item_key: String) -> int:
	var lost := ItemDatabase.max_durability(item_key) - uses_left(item_key)
	var prices: Dictionary = rules.get("repairPerUse", {})
	return lost * int(prices.get(str(ItemDatabase.get_item(item_key).get("rarity", "common")), 1))
