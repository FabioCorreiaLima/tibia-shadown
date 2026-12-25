extends Node
## The character's bag and worn equipment, announced through `changed`.
## The server keeps them (home_inventoryitem, home_equipmentitem): each change
## shows here at once and goes to the server, and the server's answer is what
## stays. Gold, purchases, sales and the daily prize are the server's too.

signal changed

## The most the gear takes off the damage of one element.
const MAX_RESISTANCE := 0.3
## Damage each skill point ("+1 habilidade") of the worn pieces adds.
const DAMAGE_PER_SKILL := 0.01
const BAG_SIZE := 20

var bag: Array = []
var equipment: Dictionary = {}
## Slot -> what makes the worn piece better than the ordinary item. In the bag it
## is the entry's "quality"; a common piece has none.
var equipment_quality: Dictionary = {}
## How many arrows or bolts are in the ammo slot.
var ammo_count := 0
## Slots whose worn item is locked. In the bag the mark is the entry's "locked".
## A locked item can be worn and used, but not dropped, dismantled, sold or spent.
var equipment_locked: Array = []


func _ready() -> void:
	# ApiClient enters the tree after this autoload, but it already exists.
	ApiClient.wallet.gold_changed.connect(func(_gold: int) -> void: changed.emit())
	ApiClient.items.changed.connect(apply_server_view)
	ApiClient.wear.changed.connect(changed.emit)


# ---------------------------------------------------------------- server
## Takes the bag and gear the server sent ({slots, bag, equipment, ammo_count}).
func apply_server_view(view: Dictionary) -> void:
	bag = []
	for entry in view.get("bag", []):
		# An item this version doesn't know keeps its place: the bag changes
		# sent to the server point at places.
		if entry is Dictionary:
			bag.append(_stack(str(entry.get("id", "")), int(entry.get("qty", 1)), entry.get("locked") == true, ItemDatabase.quality_of(entry)))
	equipment = {}
	equipment_quality = {}
	var worn: Variant = view.get("equipment", {})
	if worn is Dictionary:
		for slot in worn:
			if ItemDatabase.has(str(worn[slot])):
				equipment[str(slot)] = str(worn[slot])
	var better: Variant = view.get("equipment_quality")
	if better is Dictionary:
		equipment_quality = (better as Dictionary).duplicate(true)
	var locks: Variant = view.get("equipment_locked", [])
	equipment_locked = locks if locks is Array else []
	ammo_count = int(view.get("ammo_count", 0)) if equipment.has("ammo") else 0
	changed.emit()


func _tell_server(action: String, body: Dictionary) -> void:
	ApiClient.items.change(action, body)


# ---------------------------------------------------------------- queries
func used_slots() -> int:
	return bag.size()


func is_full() -> bool:
	return bag.size() >= BAG_SIZE


func equipped(slot: String) -> String:
	return str(equipment.get(slot, ""))


func equipped_quality(slot: String) -> Dictionary:
	return equipment_quality.get(slot, {})


func count_of(item_id: String) -> int:
	var total := 0
	for entry in bag:
		if entry["id"] == item_id:
			total += int(entry["qty"])
	return total


## How many can be sold or spent: the locked ones stay.
func count_free(item_id: String) -> int:
	var total := 0
	for entry in bag:
		if entry["id"] == item_id and not is_locked(entry):
			total += int(entry["qty"])
	return total


func is_locked(entry: Dictionary) -> bool:
	return entry.get("locked", false) == true


static func _stack(item_id: String, qty: int, locked: bool, quality: Dictionary = {}) -> Dictionary:
	var entry := {"id": item_id, "qty": qty}
	if locked:
		entry["locked"] = true
	if not quality.is_empty():
		entry["quality"] = quality
	return entry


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
			if key == "attack" and slot == "weapon":
				base += _ammo_attack()
			result[key] += base + ItemDatabase.quality_bonus(item_id, equipped_quality(slot), key) + ApiClient.forge.bonus(item_id, base)
	var weapon := ItemDatabase.get_item(equipped("weapon"))
	if weapon.has("damage") and equip_problem(equipped("weapon")).is_empty():
		result["attack"] += int(ItemDatabase.attributes(equipped("weapon")).get("damage", 0.0))
	return result


## The arrow makes the blow of a bow: it counts whole, and grows with the forge
## of the bow (the server's duels do the same). Zero for any other weapon.
func _ammo_attack() -> int:
	var ammo := equipped("ammo")
	if ammo.is_empty() or not ItemDatabase.uses_ammo(equipped("weapon")) or not equip_problem(ammo).is_empty():
		return 0
	return int(ItemDatabase.get_item(ammo).get("attack", 0))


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
		bonus["damage_multiplier"] += ItemDatabase.skill(item_id) * DAMAGE_PER_SKILL
		var text := str(ItemDatabase.get_item(item_id).get("bonus", ""))
		var number := text.to_int()
		if text.contains("velocidade"):
			bonus["speed"] += float(number)
		elif text.contains("vida") and not text.contains("/s"):
			bonus["max_health"] += float(number) if not text.contains("%") else 0.0
		elif text.contains("dano") and text.contains("%"):
			bonus["damage_multiplier"] += float(number) / 100.0
	var magic: Dictionary = ApiClient.enchantments.bonuses()
	bonus["damage_multiplier"] += float(magic["damage_percent"]) / 100.0
	bonus["defense"] += float(magic["defense"])
	bonus["max_health"] += float(magic["max_health"])
	return bonus


## DamageCalculator.Element of the basic attack: the weapon's, or the arrow's in
## a bow (the server's duels do the same).
func weapon_element() -> int:
	var item_id := equipped("weapon")
	if ItemDatabase.uses_ammo(item_id):
		item_id = equipped("ammo")
	if item_id.is_empty() or not equip_problem(item_id).is_empty():
		return DamageCalculator.Element.PHYSICAL
	return maxi(Elements.KEYS.find(str(ItemDatabase.get_item(item_id).get("element", ""))), DamageCalculator.Element.PHYSICAL)


## What the worn pieces protect from, summed by element, for the character's
## StatsComponent: {Element: 0.12}. No element passes MAX_RESISTANCE.
func resistances() -> Dictionary[int, float]:
	var percent := {}
	for slot in equipment:
		var item_id := str(equipment[slot])
		if not equip_problem(item_id).is_empty():
			continue
		var protects: Dictionary = ItemDatabase.get_item(item_id).get("protects", {})
		for key: String in protects:
			percent[key] = float(percent.get(key, 0.0)) + float(protects[key])
	var result: Dictionary[int, float] = {}
	for key: String in percent:
		var element := Elements.KEYS.find(key)
		if element >= 0:
			result[element] = clampf(percent[key] / 100.0, -MAX_RESISTANCE, MAX_RESISTANCE)
	return result


# ---------------------------------------------------------------- who wears it
func vocation_id() -> String:
	var id := str(ClassManager.current_class.id)
	return id if not id.is_empty() else "knight"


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
	if ApiClient.wear.is_broken(item_id):
		return ErrorText.of("ITEM_BROKEN")
	return ""


## The same count the server makes: what is left over after filling the stacks already there takes new slots.
func can_fit(item_id: String, qty: int = 1) -> bool:
	var stack := maxi(ItemDatabase.max_stack(item_id), 1)
	var left := qty
	if stack > 1:
		for entry in bag:
			if entry["id"] == item_id:
				left -= maxi(stack - int(entry["qty"]), 0)
	return used_slots() + ceili(maxi(left, 0) / float(stack)) <= BAG_SIZE


# ---------------------------------------------------------------- changes
func remove_at(index: int, qty: int = 1) -> void:
	if index < 0 or index >= bag.size() or is_locked(bag[index]):
		return
	var item_id := str(bag[index]["id"])
	_remove_at_local(index, qty)
	_tell_server("discard", {"index": index, "item": item_id, "quantity": qty})


func _remove_at_local(index: int, qty: int) -> void:
	var entry: Dictionary = bag[index]
	entry["qty"] = int(entry["qty"]) - qty
	if int(entry["qty"]) <= 0:
		bag.remove_at(index)
	changed.emit()


## Locks or frees the item at this place of the bag.
func lock_bag(index: int, on: bool) -> void:
	if index < 0 or index >= bag.size():
		return
	bag[index] = _stack(bag[index]["id"], int(bag[index]["qty"]), on, ItemDatabase.quality_of(bag[index]))
	changed.emit()
	_tell_server("lock", {"index": index, "locked": on})


func lock_worn(slot: String, on: bool) -> void:
	if equipped(slot).is_empty():
		return
	_set_slot_lock(slot, on)
	changed.emit()
	_tell_server("lock", {"slot": slot, "locked": on})


## Returns how the slot was before.
func _set_slot_lock(slot: String, on: bool) -> bool:
	var was := equipment_locked.has(slot)
	equipment_locked.erase(slot)
	if on:
		equipment_locked.append(slot)
	return was


## Destroys the whole stack for its dust. Only the server does it: returns
## {gained, error}, with an empty error when it worked.
func dismantle_at(index: int) -> Dictionary:
	if index < 0 or index >= bag.size():
		return {"gained": 0, "error": "Item não encontrado."}
	var entry: Dictionary = bag[index]
	if not await is_still_at(index, entry):
		return {"gained": 0, "error": ErrorText.of("ITEM_NOT_IN_BAG")}
	var result: Dictionary = await ApiClient.forge.dismantle(index, entry["id"], int(entry["qty"]))
	if not result.get("ok", false):
		return {"gained": 0, "error": str(result.error)}
	return {"gained": int(result.data.get("gained", 0)), "error": ""}


## Waits for the changes on their way and says if this piece is still at that
## place: the same item, as many and as good. The lock doesn't matter.
func is_still_at(index: int, piece: Dictionary) -> bool:
	await ApiClient.items.settled()
	return index < bag.size() and bag[index]["id"] == piece["id"] \
		and int(bag[index]["qty"]) == int(piece["qty"]) and ItemDatabase.quality_of(bag[index]) == ItemDatabase.quality_of(piece)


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
	var piece: Dictionary = bag[index]
	bag.remove_at(index)
	if not equipped(slot).is_empty():
		bag.insert(index, _take_off(slot))
	equipment[slot] = item_id
	_set_slot_lock(slot, is_locked(piece))
	if not ItemDatabase.quality_of(piece).is_empty():
		equipment_quality[slot] = ItemDatabase.quality_of(piece)
	if slot == "ammo":
		ammo_count = int(piece["qty"])
	changed.emit()
	_tell_server("equip", {"index": index})
	return ""


## Empties the slot and returns what was worn there, ready for the bag.
func _take_off(slot: String) -> Dictionary:
	var piece := _stack(equipped(slot), ammo_count if slot == "ammo" else 1, _set_slot_lock(slot, false), equipped_quality(slot))
	equipment.erase(slot)
	equipment_quality.erase(slot)
	if slot == "ammo":
		ammo_count = 0
	return piece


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
	if equipped(slot).is_empty():
		return "Nada equipado aqui."
	if is_full():
		return "A bolsa está cheia."
	bag.append(_take_off(slot))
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
	return maxi(ApiClient.wallet.gold, 0)


## Buys one item: the server takes the gold and puts it in the bag. Returns an
## error text, or "" when the item is in the bag.
func buy(item_id: String, merchant: String = "") -> String:
	var price := int(ItemDatabase.get_item(item_id).get("price", 0))
	if gold() < price:
		return "Ouro insuficiente."
	if not can_fit(item_id):
		return "A bolsa está cheia."
	var result: Dictionary = await ApiClient.wallet.buy(merchant, item_id, 1)
	return "" if result.get("ok", false) else str(result.error)


## Sells one of the item at this bag slot. Returns the gold received (0 when
## the sale didn't go through; `last_sale_error` says why).
var last_sale_error := ""


func sell_at(index: int) -> int:
	last_sale_error = ""
	if index < 0 or index >= bag.size():
		return 0
	var piece: Dictionary = bag[index]
	if not await is_still_at(index, piece):
		last_sale_error = ErrorText.of("ITEM_NOT_IN_BAG")
		return 0
	var item_id: String = piece["id"]
	var value := int(ItemDatabase.get_item(item_id).get("sell", 0))
	var result: Dictionary = await ApiClient.wallet.sell(item_id, 1, index)
	if not result.get("ok", false):
		last_sale_error = str(result.error)
		return 0
	return int(result.data.get("earned", value)) if result.data is Dictionary else value


## Daily reward from the mission giver in town: once per calendar day.
const DAILY_REWARD := 100