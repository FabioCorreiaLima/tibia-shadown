extends Node
## The player's bag and worn equipment.  Saved through SaveManager with the rest
## of the player, and announced through `changed`.

signal changed

const BAG_SIZE := 20
const STARTER_GOLD := 300
const STARTER_BAG := [
	["potion_health", 5], ["potion_mana", 3], ["potion_antidote", 1],
	["rope", 1], ["torch", 6], ["shield_wood", 1], ["helmet_leather", 1],
	["staff_wood", 1], ["ring_life", 1], ["scroll_xp", 1],
]
const STARTER_EQUIPMENT := {
	"weapon": "sword_short",
	"body": "armor_leather",
	"legs": "legs_leather",
	"boots": "boots_leather",
	"backpack": "backpack",
}

var bag: Array = []
var equipment: Dictionary = {}


func _ready() -> void:
	_load()
	var persistence := get_node_or_null("/root/DataPersistenceManager")
	if persistence != null and persistence.has_signal("player_data_loaded"):
		persistence.player_data_loaded.connect(func(_data: Dictionary) -> void:
			call_deferred("_load")
		)


# ---------------------------------------------------------------- storage
func _load() -> void:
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
	changed.emit()


## persist=false keeps the starter kit in memory only, so merely opening a
## screen never writes a save file.
func _save(persist: bool = true) -> void:
	if persist:
		SaveManager.set_inventory({"bag": bag.duplicate(true), "equipment": equipment.duplicate()})
	changed.emit()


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


## Sum of attack, defense and armor of everything worn.
func totals() -> Dictionary:
	var result := {"attack": 0, "defense": 0, "armor": 0}
	for slot in equipment:
		var item := ItemDatabase.get_item(str(equipment[slot]))
		for key in result:
			result[key] += int(item.get(key, 0))
	return result


func can_fit(item_id: String, qty: int = 1) -> bool:
	var stack := ItemDatabase.max_stack(item_id)
	if stack > 1:
		for entry in bag:
			if entry["id"] == item_id and int(entry["qty"]) + qty <= stack:
				return true
	return not is_full()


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
	bag.append({"id": item_id, "qty": qty})
	_save()
	return true


func remove_at(index: int, qty: int = 1) -> void:
	if index < 0 or index >= bag.size():
		return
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
	var previous := equipped(slot)
	bag.remove_at(index)
	if not previous.is_empty():
		bag.insert(index, {"id": previous, "qty": 1})
	equipment[slot] = item_id
	_save()
	return ""


func unequip(slot: String) -> String:
	var item_id := equipped(slot)
	if item_id.is_empty():
		return "Nada equipado aqui."
	if is_full():
		return "A mochila está cheia."
	equipment.erase(slot)
	bag.append({"id": item_id, "qty": 1})
	_save()
	return ""


## Consumables: spends one and reports the effect.
func use_at(index: int) -> String:
	if index < 0 or index >= bag.size():
		return ""
	var item_id: String = bag[index]["id"]
	if not ItemDatabase.is_usable(item_id):
		return ""
	remove_at(index, 1)
	return str(ItemDatabase.get_item(item_id).get("effect", "Usado"))


func gold() -> int:
	return SaveManager.get_meta_upgrade_currency()


func buy(item_id: String) -> String:
	var price := int(ItemDatabase.get_item(item_id).get("price", 0))
	if gold() < price:
		return "Ouro insuficiente."
	if not can_fit(item_id):
		return "A mochila está cheia."
	SaveManager.set_meta_upgrade_currency(gold() - price)
	add_item(item_id)
	return ""


func sell_at(index: int) -> int:
	if index < 0 or index >= bag.size():
		return 0
	var item_id: String = bag[index]["id"]
	var value := int(ItemDatabase.get_item(item_id).get("sell", 0))
	SaveManager.set_meta_upgrade_currency(gold() + value)
	remove_at(index, 1)
	return value
