extends Node
## The player's bag and worn equipment, announced through `changed`.
## With an account the server keeps them (home_inventoryitem, home_equipmentitem):
## each change shows here at once and goes to the server, and the server's answer
## is what stays. Without an account they are saved with the rest of the player.

signal changed

const BAG_SIZE := 20
const STARTER_GOLD := 300
const STARTER_BAG := [
	["potion_health", 5], ["potion_mana", 3], ["potion_antidote", 1],
	["rope", 1], ["torch", 6], ["escudo_basico", 1], ["capacete_basico", 1],
	["varinha_basica", 1], ["arco_basico", 1], ["flecha_basica", 50], ["anel_do_tempo", 1], ["scroll_xp", 1],
]
const STARTER_EQUIPMENT := {
	"weapon": "espada_basica",
	"body": "camiseta_basica",
	"legs": "calcas_basicas",
	"boots": "botas_basicas",
	"backpack": "mochila_da_sustentacao",
}

var bag: Array = []
var equipment: Dictionary = {}
## How many arrows or bolts are in the ammo slot.
var ammo_count := 0
## Gold kept at the bank in town, and the last day the daily reward was taken.
var bank_gold := 0
var last_daily := ""


func _ready() -> void:
	_load()
	var persistence := get_node_or_null("/root/DataPersistenceManager")
	if persistence != null and persistence.has_signal("player_data_loaded"):
		persistence.player_data_loaded.connect(func(_data: Dictionary) -> void:
			call_deferred("_load")
		)
	var api := get_node_or_null("/root/ApiClient")
	if api != null:
		api.gold_changed.connect(_on_server_gold)
		if api.has_signal("items_changed"):
			api.items_changed.connect(apply_server_view)


# ---------------------------------------------------------------- storage
func _load() -> void:
	# With an account the bag comes from the server, never from the save.
	if on_server():
		return
	var data: Dictionary = SaveManager.get_inventory()
	if not data.has("bag"):
		bag = []
		for entry in STARTER_BAG:
			bag.append({"id": entry[0], "qty": entry[1]})
		equipment = STARTER_EQUIPMENT.duplicate()
		# a little starting gold so the market can be tried right away
		if SaveManager.get_meta_upgrade_currency() <= 0:
			SaveManager.set_meta_upgrade_currency(STARTER_GOLD)
		_save(false)
		return
	bag = []
	for entry in data["bag"]:
		if entry is Dictionary and ItemDatabase.has(str(entry.get("id", ""))):
			bag.append({"id": str(entry["id"]), "qty": int(entry.get("qty", 1))})
	equipment = {}
	var stored: Dictionary = data.get("equipment", {})
	for slot in stored:
		if ItemDatabase.has(str(stored[slot])):
			equipment[str(slot)] = str(stored[slot])
	ammo_count = int(data.get("ammo_count", 0)) if equipment.has("ammo") else 0
	bank_gold = int(data.get("bank_gold", 0))
	last_daily = str(data.get("last_daily", ""))
	changed.emit()


## persist=false keeps the starter kit in memory only, so merely opening a
## screen never writes a save file.
func _save(persist: bool = true) -> void:
	if persist and not on_server():
		SaveManager.set_inventory({"bag": bag.duplicate(true), "equipment": equipment.duplicate(), "ammo_count": ammo_count, "bank_gold": bank_gold, "last_daily": last_daily})
	changed.emit()


# ---------------------------------------------------------------- server
## True when the server keeps the bag: a character of an account is chosen.
func on_server() -> bool:
	return ApiClient.has_active_player()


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
	if on_server():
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


## Extra from the forge for one number of an item; 0 without an account.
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
func add_item(item_id: String, qty: int = 1) -> bool:
	if not ItemDatabase.has(item_id) or not can_fit(item_id, qty):
		return false
	var stack := ItemDatabase.max_stack(item_id)
	if stack > 1:
		for entry in bag:
			if entry["id"] == item_id and int(entry["qty"]) + qty <= stack:
				entry["qty"] = int(entry["qty"]) + qty
				_save()
				return true
	var left := qty
	while left > 0:
		var take := mini(left, maxi(stack, 1))
		bag.append({"id": item_id, "qty": take})
		left -= take
	_save()
	return true


## Takes `qty` of an item out of the bag, from as many stacks as needed.
## Returns false, changing nothing, when the bag doesn't hold that many.
func remove_item(item_id: String, qty: int = 1) -> bool:
	if count_of(item_id) < qty:
		return false
	var left := qty
	for i in range(bag.size() - 1, -1, -1):
		if left <= 0:
			break
		var entry: Dictionary = bag[i]
		if entry["id"] != item_id:
			continue
		var take := mini(left, int(entry["qty"]))
		entry["qty"] = int(entry["qty"]) - take
		left -= take
		if int(entry["qty"]) <= 0:
			bag.remove_at(i)
	_save()
	return true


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
	_save()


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
	_save()
	_tell_server("equip", {"index": index})
	return ""


## Drag and drop: puts the bag item at `from_index` in front of `to_index`.
func move_in_bag(from_index: int, to_index: int) -> void:
	if from_index < 0 or from_index >= bag.size() or from_index == to_index:
		return
	var entry: Dictionary = bag[from_index]
	bag.remove_at(from_index)
	bag.insert(clampi(to_index, 0, bag.size()), entry)
	_save()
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
	_save()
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


## True when gold comes from the server: a character is chosen and its gold is known.
func gold_on_server() -> bool:
	return ApiClient.has_active_player() and ApiClient.gold >= 0


## The character's gold. With an account it is the server's; the local save
## only counts when playing without one.
func gold() -> int:
	if gold_on_server():
		return ApiClient.gold
	return SaveManager.get_meta_upgrade_currency()


## Buys one item; with an account the server takes the gold first. Returns an
## error text, or "" when the item is in the bag.
func buy(item_id: String, merchant: String = "") -> String:
	var price := int(ItemDatabase.get_item(item_id).get("price", 0))
	if gold() < price:
		return "Ouro insuficiente."
	if not can_fit(item_id):
		return "A mochila está cheia."
	if on_server():
		# The server puts the item in the bag it keeps and sends the bag back.
		var result: Dictionary = await ApiClient.shop_buy(merchant, item_id, 1)
		if not result.get("ok", false):
			return _gold_error(result, "Não deu para comprar agora.")
		return ""
	SaveManager.set_meta_upgrade_currency(gold() - price)
	add_item(item_id)
	return ""


## Sells one of the item at this bag slot. Returns the gold received (0 when
## the sale didn't go through; `last_sale_error` says why).
var last_sale_error := ""


func sell_at(index: int) -> int:
	last_sale_error = ""
	if index < 0 or index >= bag.size():
		return 0
	var item_id: String = bag[index]["id"]
	var value := int(ItemDatabase.get_item(item_id).get("sell", 0))
	if on_server():
		# The server takes the item from the bag it keeps and sends the bag back.
		var result: Dictionary = await ApiClient.shop_sell(item_id, 1)
		if not result.get("ok", false):
			last_sale_error = _gold_error(result, "Não deu para vender agora.")
			return 0
		return int(result.data.get("earned", value)) if result.data is Dictionary else value
	SaveManager.set_meta_upgrade_currency(gold() + value)
	# The bag may have changed while the server answered: take the same item out.
	if index < bag.size() and bag[index]["id"] == item_id:
		remove_at(index, 1)
	else:
		remove_item(item_id, 1)
	return value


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



## Rolls loot for a won hunt and puts it in the bag. Returns the ids added;
## anything that does not fit is left out.
func grant_hunt_loot(count: int) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var added: Array[String] = []
	for i in count:
		var item_id := ItemDatabase.random_loot(player_level() + 5, rng)
		if not item_id.is_empty() and add_item(item_id):
			added.append(item_id)
	return added



## Materials for enchantments after a won hunt: each material of this stage
## drops 1 or 2. Returns [[item_id, qty], ...] of what went into the bag.
func grant_stage_materials(stage_id: String, rng: RandomNumberGenerator = null) -> Array:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var added := []
	for item_id in ItemDatabase.stage_materials(stage_id):
		var qty := rng.randi_range(1, 2)
		if add_item(item_id, qty):
			added.append([item_id, qty])
	return added


## Takes the materials an enchantment used out of the bag. With an account the
## server already took them and sent the bag back, so nothing changes here.
func spend_materials(materials: Dictionary) -> void:
	if on_server():
		return
	for item_id in materials:
		var qty := mini(count_of(str(item_id)), int(materials[item_id]))
		if qty > 0:
			remove_item(str(item_id), qty)


# ---------------------------------------------------------------- bank
## With an account the bank is only a place to see the gold: the server keeps it,
## and the gold that was in the bank was added to it once (migration 019).
func bank_on_server() -> bool:
	return ApiClient.has_active_player()


func _on_server_gold(value: int) -> void:
	if value >= 0 and bank_gold > 0:
		bank_gold = 0
		_save()
	changed.emit()


func deposit(amount: int) -> int:
	if bank_on_server():
		return 0
	amount = clampi(amount, 0, gold())
	if amount <= 0:
		return 0
	SaveManager.set_meta_upgrade_currency(gold() - amount)
	bank_gold += amount
	_save()
	return amount


func withdraw(amount: int) -> int:
	if bank_on_server():
		return 0
	amount = clampi(amount, 0, bank_gold)
	if amount <= 0:
		return 0
	bank_gold -= amount
	SaveManager.set_meta_upgrade_currency(gold() + amount)
	_save()
	return amount


## Daily reward from the mission giver in town: once per calendar day.
const DAILY_REWARD := 100


func daily_available() -> bool:
	if ApiClient.has_active_player():
		return ApiClient.daily_gold_available()
	return last_daily != Time.get_date_string_from_system()


## The daily prize; with an account the server pays it once a game day.
func claim_daily() -> int:
	if ApiClient.has_active_player():
		var result: Dictionary = await ApiClient.claim_daily_gold()
		return int(result.data.get("gained", 0)) if result.get("ok", false) and result.data is Dictionary else 0
	if not daily_available():
		return 0
	last_daily = Time.get_date_string_from_system()
	SaveManager.set_meta_upgrade_currency(gold() + DAILY_REWARD)
	_save()
	return DAILY_REWARD
