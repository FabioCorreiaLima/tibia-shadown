class_name EnchantmentsApi
extends ApiPart
## Enchantments on the worn weapon or armor and the bonuses they give.

signal changed(active: Dictionary)

## Uses left of each running enchantment, by kind.
var active: Dictionary = {}
## The item each one is on; its bonus counts only while worn.
var item_by_kind: Dictionary = {}
## The kinds with title, cost and what each adds, from the server.
var rules: Dictionary = {}


func forget() -> void:
	rules = {}
	apply({})



func refresh() -> Dictionary:
	var result: Dictionary = await _api.player_request("GET", "/enchantments")
	if answered(result):
		apply(result.data)
	return result


## Puts or renews an enchantment on the worn weapon or armor. The server reads
## the worn item and the materials from the bag it keeps, takes the gold and the
## materials, and sends the bag back.
func put(kind: String) -> Dictionary:
	await _api.items.settled()
	var result: Dictionary = await _api.player_request("POST", "/enchantments", {"kind": kind}, "Entre com sua conta para usar encantamentos.")
	if answered(result):
		_api.take_balance(result.data)
		apply(result.data)
	return result


## Stores the server's answer; public so tests can feed it.
func apply(data: Dictionary) -> void:
	if data.get("rules") is Dictionary:
		rules = (data["rules"] as Dictionary).duplicate(true)
	active = {}
	item_by_kind = {}
	for entry in data.get("active", []):
		if entry is Dictionary:
			var kind := str(entry.get("kind", ""))
			active[kind] = int(entry.get("usesLeft", 0))
			item_by_kind[kind] = str(entry.get("itemKey", ""))
	changed.emit(active)


## The item an enchantment is on; "" when none.
func item_of(kind: String) -> String:
	return str(item_by_kind.get(kind, ""))


## Uses left of one enchantment; 0 when it is not running.
func uses_left(kind: String) -> int:
	return maxi(0, int(active.get(kind, 0)))


func title(kind: String) -> String:
	var rule: Variant = _kinds().get(kind)
	return str(rule.get("title", kind)) if rule is Dictionary else kind


## The names of the enchantments that spend this material.
func using(item_key: String) -> Array[String]:
	var titles: Array[String] = []
	for kind: String in _kinds():
		if (_kinds()[kind].get("materials", {}) as Dictionary).has(item_key):
			titles.append(title(kind))
	return titles


func _kinds() -> Dictionary:
	var kinds: Variant = rules.get("kinds")
	return kinds if kinds is Dictionary else {}


## What the running enchantments add: damage_percent, defense and
## max_health count everywhere; "stage" holds what only helps in a stage, by the
## names of the talents' bonuses.
func bonuses() -> Dictionary:
	var bonus := {"damage_percent": 0.0, "defense": 0.0, "max_health": 0.0, "stage": {}}
	var kinds := _kinds()
	for kind in active:
		if uses_left(kind) <= 0 or not kinds.get(kind) is Dictionary:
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
	var item_key := item_of(kind)
	var inventory: Node = _api.get_node_or_null("/root/PlayerInventory")
	if item_key.is_empty() or slot.is_empty() or inventory == null:
		return false
	return inventory.equipped(slot) == item_key and not _api.wear.is_broken(item_key)
