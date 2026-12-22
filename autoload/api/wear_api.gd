class_name WearApi
extends RefCounted
## Uses left of each kind of equipment and the smith's repairs. The numbers and
## signals stay on ApiClient, which keeps the public names and forwards here.

var _api: Node


func _init(api: Node) -> void:
	_api = api


func refresh_wear() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/wear")
	if result.ok and result.data is Dictionary:
		set_wear(result.data)
	return result


## Repairs one item, or everything worn down when `item_key` is empty.
func repair(item_key: String = "") -> Dictionary:
	await _api.items_idle()
	var body := {} if item_key.is_empty() else {"item": item_key}
	var result: Dictionary = await _api.player_request("POST", "/wear/repair", body, "Entre com sua conta para consertar.")
	if result.ok and result.data is Dictionary:
		_api.set_gold(int(result.data.get("gold", _api.gold)))
		set_wear(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func set_wear(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		_api.wear_rules = (data["rules"] as Dictionary).duplicate(true)
	_api.wear = {}
	for entry in data.get("wear", []):
		if entry is Dictionary:
			_api.wear[str(entry.get("itemKey", ""))] = int(entry.get("usesLeft", 0))
	_api.wear_changed.emit()


## What a finished hunt or invasion spent: the wear and the enchantments left.
func apply_gear(gear: Variant) -> void:
	if not gear is Dictionary:
		return
	set_wear(gear)
	_api.set_enchantments({"active": gear.get("enchantments", [])})


## Uses left of the item; an item that never wears has 0 of 0.
func uses_left(item_key: String) -> int:
	var most := ItemDatabase.max_durability(item_key)
	return clampi(int(_api.wear.get(item_key, most)), 0, most)


func is_broken(item_key: String) -> bool:
	return ItemDatabase.max_durability(item_key) > 0 and uses_left(item_key) == 0


## Gold to bring the item back to new, by the server's rule.
func repair_cost(item_key: String) -> int:
	var lost := ItemDatabase.max_durability(item_key) - uses_left(item_key)
	var prices: Dictionary = _api.wear_rules.get("repairPerUse", {})
	return lost * int(prices.get(str(ItemDatabase.get_item(item_key).get("rarity", "common")), 1))
