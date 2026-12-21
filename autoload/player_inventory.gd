extends Node
## The character's bag and worn equipment, announced through `changed`.
## The server keeps them (home_inventoryitem, home_equipmentitem): each change
## shows here at once and goes to the server, and the server's answer is what
## stays. Gold, purchases, sales and the daily prize are the server's too.

signal changed

const BAG_SIZE := 20

var bag: Array = []
var equipment: Dictionary = {}
## How many arrows or bolts are in the ammo slot.
var ammo_count := 0


func _ready() -> void:
	var api := get_node_or_null("/root/ApiClient")
	if api != null:
		api.gold_changed.connect(func(_gold: int) -> void: changed.emit())
		api.items_changed.connect(apply_server_view)


# ---------------------------------------------------------------- server
## Takes the bag and gear the server sent ({slots, bag, equipment, ammo_count}).
func apply_server_view(view: Dictionary) -> void:
	bag = []
	for entry in view.get("bag", []):
		if entry is Dictionary and ItemDatabase.has(str(entry.get("id", ""))):
			bag.append({"id": str(entry["id"]), "qty": int(entry.get("qty", 1))})
	equipment = {}
	var worn: Variant = view.get("equipment", {})
	if worn is Dictionary:
		for slot in worn:
			if ItemDatabase.has(str(worn[slot])):
				equipment[str(slot)] = str(worn[slot])
	ammo_count = int(view.get("ammo_count", 0)) if equipment.has("ammo") else 0
	changed.emit()


func _tell_server(action: String, body: Dictionary) -> void:
	ApiClient.items_action(action, body)


# ---------------------------------------------------------------- queries
func used_slots() -> int:
	return bag.size()


func is_full() -> bool:
	return bag.size() >= BAG_SIZE


func equipped(slot: String) -> String:
	return str(equipment.get(slot, ""))


func count_of(item_id: String) -> int:
	var total := 0
	for entry in bag:
		if entry["id"] == item_id:
			total += int(entry["qty"])
	return total


## Sum of attack, defense and armor of everything worn that the current
## character can use.
func totals() -> Dictionary:
	var result := {"attack": 0, "defense": 0, "armor": 0}
	for slot in equipment:
		var item_id := str(equipment[slot])
		if slot == "ammo" or not equip_problem(item_id).is_empty():
			continue
		var item := ItemDatabase.get_item(item_id)
		for key in result:
			var base := int(item.get(key, 0))
			result[key] += base + _forge_bonus(item_id, base)
	var weapon := ItemDatabase.get_item(equipped("weapon"))
	if weapon.has("damage") and equip_problem(equipped("weapon")).is_empty():
		result["attack"] += int(ItemDatabase.attributes(equipped("weapon")).get("damage", 0.0))
	if str(weapon.get("type", "")) == "distance" and not equipped("ammo").is_empty():
		result["attack"] += int(ItemDatabase.get_item(equipped("ammo")).get("attack", 0)) / 5
	return result


## Extra from the forge for one number of an item.
func _forge_bonus(item_id: String, base: int) -> int:
	var api := get_node_or_null("/root/ApiClient")
	if api == null:
		return 0
	return int(api.forge_bonus(item_id, base))


## What the equipment adds to a character in a hunt or battle.
func combat_bonuses() -> Dictionary:
	var t := totals()
	var bonus := {
		"damage_multiplier": 1.0 + float(t["attack"]) * 0.02,
		"defense": float(t["defense"]) * 0.25 + float(t["armor"]) * 0.5,
		"max_health": 0.0,
		"speed": 0.0,
	}
	for slot in equipment:
		var item_id := str(equipment[slot])
		if not equip_problem(item_id).is_empty():
			continue
		var text := str(ItemDatabase.get_item(item_id).get("bonus", ""))
		var number := text.to_int()
		if text.contains("velocidade"):
			bonus["speed"] += float(number)
		elif text.contains("vida") and not text.contains("/s"):
			bonus["max_health"] += float(number) if not text.contains("%") else 0.0
		elif text.contains("dano") and text.contains("%"):
			bonus["damage_multiplier"] += float(number) / 100.0
	var api := get_node_or_null("/root/ApiClient")
	if api != null:
		var magic: Dictionary = api.enchantment_bonuses()
		bonus["damage_multiplier"] += float(magic["damage_percent"]) / 100.0
		bonus["defense"] += float(magic["defense"])
		bonus["max_health"] += float(magic["max_health"])
	return bonus


# ---------------------------------------------------------------- who wears it
func vocation_id() -> String:
	var manager := get_node_or_null("/root/ClassManager")
	if manager != null and manager.get("current_class") != null:
		var current: Variant = manager.current_class
		if current != null and current.get("id") != null and not str(current.id).is_empty():
			return str(current.id)
	return "knight"


func player_level() -> int:
	return maxi(int(SaveManager.get_class_stat(vocation_id(), "level", 1)), 1)


## Empty when the current character can wear the item; otherwise the reason.
func equip_problem(item_id: String) -> String:
	var item := ItemDatabase.get_item(item_id)
	if item.is_empty():
		return "Item desconhecido."
	var vocations: Array = item.get("vocations", [])
	if not vocations.is_empty() and not vocations.has(vocation_id()):
		return "Só para %s." % ItemDatabase.vocation_text(item_id)
	var level := int(item.get("level", 1))
	if player_level() < level:
		return "Requer nível %d." % level
	return ""


func can_fit(item_id: String, qty: int = 1) -> bool:
	var stack := ItemDatabase.max_stack(item_id)
	if stack > 1:
		for entry in bag:
			if entry["id"] == item_id and int(entry["qty"]) + qty <= stack:
				return true
	return used_slots() + int(ceil(float(qty) / float(maxi(stack, 1)))) <= BAG_SIZE


# ---------------------------------------------------------------- changes
func remove_at(index: int, qty: int = 1) -> void:
	if index < 0 or index >= bag.size():
		return
	_remove_at_local(index, qty)
	_tell_server("discard", {"index": index, "quantity": qty})


func _remove_at_local(index: int, qty: int) -> void:
	var entry: Dictionary = bag[index]
	entry["qty"] = int(entry["qty"]) - qty
	if int(entry["qty"]) <= 0:
		bag.remove_at(index)
	changed.emit()


## Moves the bag item at `index` into its slot, swapping out whatever was worn.
func equip_from_bag(index: int) -> String:
	if index < 0 or index >= bag.size():
		return "Item não encontrado."
	var item_id: String = bag[index]["id"]
	var slot := str(ItemDatabase.get_item(item_id).get("slot", ""))
	if slot.is_empty():
		return "Esse item não pode ser equipado."
	var problem := equip_problem(item_id)
	if not problem.is_empty():
		return problem
	var previous := equipped(slot)
	var qty := int(bag[index]["qty"])
	bag.remove_at(index)
	if not previous.is_empty():
		bag.insert(index, {"id": previous, "qty": ammo_count if slot == "ammo" else 1})
	equipment[slot] = item_id
	if slot == "ammo":
		ammo_count = qty
	changed.emit()
	_tell_server("equip", {"index": index})
	return ""


## Drag and drop: puts the bag item at `from_index` in front of `to_index`.
func move_in_bag(from_index: int, to_index: int) -> void:
	if from_index < 0 or from_index >= bag.size() or from_index == to_index:
		return
	var entry: Dictionary = bag[from_index]
	bag.remove_at(from_index)
	bag.insert(clampi(to_index, 0, bag.size()), entry)
	changed.emit()
	_tell_server("move", {"from": from_index, "to": maxi(to_index, 0)})


func unequip(slot: String) -> String:
	var item_id := equipped(slot)
	if item_id.is_empty():
		return "Nada equipado aqui."
	if is_full():
		return "A mochila está cheia."
	equipment.erase(slot)
	bag.append({"id": item_id, "qty": ammo_count if slot == "ammo" else 1})
	if slot == "ammo":
		ammo_count = 0
	changed.emit()
	_tell_server("unequip", {"slot": slot})
	return ""


## Consumables: spends one and reports the effect.
func use_at(index: int) -> String:
	if index < 0 or index >= bag.size():
		return ""
	var item_id: String = bag[index]["id"]
	if not ItemDatabase.is_usable(item_id):
		return ""
	_remove_at_local(index, 1)
	_tell_server("use", {"index": index})
	return str(ItemDatabase.get_item(item_id).get("effect", "Usado"))


## The character's gold, as the server counts it; 0 until the first answer.
func gold() -> int:
	return maxi(ApiClient.gold, 0)


## Buys one item: the server takes the gold and puts it in the bag. Returns an
## error text, or "" when the item is in the bag.
func buy(item_id: String, merchant: String = "") -> String:
	var price := int(ItemDatabase.get_item(item_id).get("price", 0))
	if gold() < price:
		return "Ouro insuficiente."
	if not can_fit(item_id):
		return "A mochila está cheia."
	var result: Dictionary = await ApiClient.shop_buy(merchant, item_id, 1)
	return "" if result.get("ok", false) else _gold_error(result, "Não deu para comprar agora.")


## Sells one of the item at this bag slot. Returns the gold received (0 when
## the sale didn't go through; `last_sale_error` says why).
var last_sale_error := ""


func sell_at(index: int) -> int:
	last_sale_error = ""
	if index < 0 or index >= bag.size():
		return 0
	var item_id: String = bag[index]["id"]
	var value := int(ItemDatabase.get_item(item_id).get("sell", 0))
	var result: Dictionary = await ApiClient.shop_sell(item_id, 1)
	if not result.get("ok", false):
		last_sale_error = _gold_error(result, "Não deu para vender agora.")
		return 0
	return int(result.data.get("earned", value)) if result.data is Dictionary else value


func _gold_error(result: Dictionary, fallback: String) -> String:
	match str(result.get("code", "")):
		"NOT_ENOUGH_GOLD":
			return "Ouro insuficiente."
		"NOT_SOLD_HERE":
			return "Este mercador não vende isso."
		"NOT_BOUGHT":
			return "Os mercadores não compram isso."
		"BAG_FULL":
			return "A mochila está cheia."
		"ITEM_NOT_IN_BAG":
			return "Esse item não está mais na mochila."
	return fallback


## Daily reward from the mission giver in town: once per calendar day.
const DAILY_REWARD := 100


## Asks the server for the daily prize; 0 when it was already taken today.
func claim_daily() -> int:
	var result: Dictionary = await ApiClient.claim_daily_gold()
	return int(result.data.get("gained", 0)) if result.get("ok", false) and result.data is Dictionary else 0
