class_name EnchantmentsApi
extends RefCounted
## Timed enchantments on the worn weapon or armor and the bonuses they give.
## The numbers and signals stay on ApiClient, which keeps the public names
## and forwards to this file.

var _api: Node


func _init(api: Node) -> void:
	_api = api


func refresh_enchantments() -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Offline")
	var result: Dictionary = await _api.request("GET", "/players/%d/enchantments" % int(_api.active_player.id))
	if result.ok and result.data is Dictionary:
		set_enchantments(result.data)
	return result


## Puts or renews an enchantment on the worn weapon or armor. The server reads
## the worn item and the materials from the bag it keeps, takes the gold and the
## materials, and sends the bag back.
func enchant(kind: String) -> Dictionary:
	if not _api.has_active_player():
		return _api._fail(0, "Entre com sua conta para usar encantamentos.")
	await _api._items_idle()
	var result: Dictionary = await _api.request("POST", "/players/%d/enchantments" % int(_api.active_player.id), {"kind": kind})
	if result.ok and result.data is Dictionary:
		_api._set_gold(int(result.data.get("gold", _api.gold)))
		_api.apply_items(result.data.get("items"))
		set_enchantments(result.data)
	return result


## Stores the server's answer; public so tests can feed it. Times left are
## turned into the local clock, so they count down without asking again.
func set_enchantments(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		_api.enchantment_rules = (data["rules"] as Dictionary).duplicate(true)
	var now := Time.get_unix_time_from_system()
	_api.enchantments = {}
	_api.enchantment_items = {}
	for entry in data.get("active", []):
		if entry is Dictionary:
			var kind := str(entry.get("kind", ""))
			_api.enchantments[kind] = now + float(entry.get("secondsLeft", 0))
			_api.enchantment_items[kind] = str(entry.get("itemKey", ""))
	_api.enchantments_changed.emit(_api.enchantments)


## The item an enchantment is on; "" when none.
func enchantment_item(kind: String) -> String:
	return str(_api.enchantment_items.get(kind, ""))


## Seconds left of one enchantment; 0 when it is not running.
func enchantment_seconds_left(kind: String) -> int:
	return maxi(0, int(float(_api.enchantments.get(kind, 0.0)) - Time.get_unix_time_from_system()))


## What the running enchantments add: damage_percent, defense and max_health.
func enchantment_bonuses() -> Dictionary:
	var bonus := {"damage_percent": 0.0, "defense": 0.0, "max_health": 0.0}
	var kinds: Dictionary = _api.enchantment_rules.get("kinds", {}) if _api.enchantment_rules.get("kinds") is Dictionary else {}
	for kind in _api.enchantments:
		if enchantment_seconds_left(kind) <= 0 or not kinds.get(kind) is Dictionary:
			continue
		var rule: Dictionary = kinds[kind]
		if not _enchanted_item_worn(kind, str(rule.get("slot", ""))):
			continue
		bonus["damage_percent"] += float(rule.get("damagePercent", 0))
		bonus["defense"] += float(rule.get("defense", 0))
		bonus["max_health"] += float(rule.get("maxHealth", 0))
	return bonus


func _enchanted_item_worn(kind: String, slot: String) -> bool:
	var item_key := enchantment_item(kind)
	var inventory: Node = _api.get_node_or_null("/root/PlayerInventory")
	if item_key.is_empty() or slot.is_empty() or inventory == null:
		return false
	return inventory.equipped(slot) == item_key
