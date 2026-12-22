class_name EnchantmentsApi
extends RefCounted
## Enchantments on the worn weapon or armor and the bonuses they give.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


func refresh_enchantments() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/enchantments")
	if result.ok and result.data is Dictionary:
		set_enchantments(result.data)
	return result


## Puts or renews an enchantment on the worn weapon or armor. The server reads
## the worn item and the materials from the bag it keeps, takes the gold and the
## materials, and sends the bag back.
func enchant(kind: String) -> Dictionary:
	await _api.items_idle()
	var result: Dictionary = await _api.player_request("POST", "/enchantments", {"kind": kind}, "Entre com sua conta para usar encantamentos.")
	if result.ok and result.data is Dictionary:
		_api.set_gold(int(result.data.get("gold", _api.gold)))
		_api.apply_items(result.data.get("items"))
		set_enchantments(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func set_enchantments(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		_api.enchantment_rules = (data["rules"] as Dictionary).duplicate(true)
	_api.enchantments = {}
	_api.enchantment_items = {}
	for entry in data.get("active", []):
		if entry is Dictionary:
			var kind := str(entry.get("kind", ""))
			_api.enchantments[kind] = int(entry.get("usesLeft", 0))
			_api.enchantment_items[kind] = str(entry.get("itemKey", ""))
	_api.enchantments_changed.emit(_api.enchantments)


## The item an enchantment is on; "" when none.
func enchantment_item(kind: String) -> String:
	return str(_api.enchantment_items.get(kind, ""))


## Uses left of one enchantment; 0 when it is not running.
func enchantment_uses_left(kind: String) -> int:
	return maxi(0, int(_api.enchantments.get(kind, 0)))


func enchantment_title(kind: String) -> String:
	var rule: Variant = _kinds().get(kind)
	return str(rule.get("title", kind)) if rule is Dictionary else kind


## The names of the enchantments that spend this material.
func enchantments_using(item_key: String) -> Array[String]:
	var titles: Array[String] = []
	for kind: String in _kinds():
		if (_kinds()[kind].get("materials", {}) as Dictionary).has(item_key):
			titles.append(enchantment_title(kind))
	return titles


func _kinds() -> Dictionary:
	var kinds: Variant = _api.enchantment_rules.get("kinds")
	return kinds if kinds is Dictionary else {}


## What the running enchantments add: damage_percent, defense and
## max_health count everywhere; "stage" holds what only helps in a stage, by the
## names of the talents' bonuses.
func enchantment_bonuses() -> Dictionary:
	var bonus := {"damage_percent": 0.0, "defense": 0.0, "max_health": 0.0, "stage": {}}
	var kinds := _kinds()
	for kind in _api.enchantments:
		if enchantment_uses_left(kind) <= 0 or not kinds.get(kind) is Dictionary:
			continue
		var rule: Dictionary = kinds[kind]
		if not _enchanted_item_works(kind, str(rule.get("slot", ""))):
			continue
		bonus["damage_percent"] += float(rule.get("damagePercent", 0))
		bonus["defense"] += float(rule.get("defense", 0))
		bonus["max_health"] += float(rule.get("maxHealth", 0))
		var stage: Dictionary = rule.get("stageBonus", {})
		for key: String in stage:
			bonus["stage"][key] = float(bonus["stage"].get(key, 0.0)) + float(stage[key])
	return bonus


## Worn, and not waiting for a repair.
func _enchanted_item_works(kind: String, slot: String) -> bool:
	var item_key := enchantment_item(kind)
	var inventory: Node = _api.get_node_or_null("/root/PlayerInventory")
	if item_key.is_empty() or slot.is_empty() or inventory == null:
		return false
	return inventory.equipped(slot) == item_key and not _api.is_broken(item_key)
