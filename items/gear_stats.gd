class_name GearStats
extends RefCounted
## What the pieces a character wears are worth: attack, defense, armor, the
## element of the weapon and what they protect from. A piece the character
## can't use, or a broken one, gives nothing.

## The most the gear takes off the damage of one element.
const MAX_RESISTANCE := 0.3
## Damage each skill point ("+1 habilidade") of the worn pieces adds.
const DAMAGE_PER_SKILL := 0.01
const DAMAGE_PER_ATTACK := 0.02
const DEFENSE_PER_DEFENSE := 0.25
const DEFENSE_PER_ARMOR := 0.5

## The PlayerInventory autoload.
var _inventory: Node


func _init(inventory: Node) -> void:
	_inventory = inventory


## Sum of attack, defense and armor.
func totals() -> Dictionary[String, int]:
	var result: Dictionary[String, int] = {"attack": 0, "defense": 0, "armor": 0}
	for slot in _working_slots():
		if slot == "ammo":
			continue
		var item_id: String = _inventory.equipped(slot)
		var item := ItemDatabase.get_item(item_id)
		for key in result:
			var base := int(item.get(key, 0))
			if key == "attack" and slot == "weapon":
				base += _ammo_attack()
			result[key] += base + ItemQuality.bonus(item_id, _inventory.equipped_quality(slot), key) + ApiClient.forge.bonus(item_id, base)
		if slot == "weapon" and item.has("damage"):
			result["attack"] += int(ItemDatabase.attributes(item_id).get("damage", 0.0))
	return result


## What the equipment adds to a character in a hunt or battle.
func combat_bonuses() -> Dictionary[String, float]:
	var sum := totals()
	var magic: Dictionary = ApiClient.enchantments.bonuses()
	var bonus: Dictionary[String, float] = {
		"damage_multiplier": 1.0 + sum["attack"] * DAMAGE_PER_ATTACK + float(magic["damage_percent"]) / 100.0,
		"defense": sum["defense"] * DEFENSE_PER_DEFENSE + sum["armor"] * DEFENSE_PER_ARMOR + float(magic["defense"]),
		"max_health": float(magic["max_health"]),
		"speed": 0.0,
	}
	for slot in _working_slots():
		var item_id: String = _inventory.equipped(slot)
		bonus["damage_multiplier"] += ItemDatabase.skill(item_id) * DAMAGE_PER_SKILL
		for part in str(ItemDatabase.get_item(item_id).get("bonus", "")).split(","):
			_add_written_bonus(bonus, part)
	return bonus


## DamageCalculator.Element of the basic attack: the weapon's, or the arrow's in
## a bow (the server's duels do the same).
func weapon_element() -> int:
	var slot := "ammo" if ItemDatabase.uses_ammo(_inventory.equipped("weapon")) else "weapon"
	if not _works(slot):
		return DamageCalculator.Element.PHYSICAL
	var element := str(ItemDatabase.get_item(_inventory.equipped(slot)).get("element", ""))
	return maxi(Elements.KEYS.find(element), DamageCalculator.Element.PHYSICAL)


## What the worn pieces protect from, summed by element, for the character's
## StatsComponent: {Element: 0.12}. No element passes MAX_RESISTANCE.
func resistances() -> Dictionary[int, float]:
	var percent: Dictionary[String, float] = {}
	for slot in _working_slots():
		var protects: Dictionary = ItemDatabase.get_item(_inventory.equipped(slot)).get("protects", {})
		for key: String in protects:
			percent[key] = percent.get(key, 0.0) + float(protects[key])
	var result: Dictionary[int, float] = {}
	for key in percent:
		var element := Elements.KEYS.find(key)
		if element >= 0:
			result[element] = clampf(percent[key] / 100.0, -MAX_RESISTANCE, MAX_RESISTANCE)
	return result


## One bonus of an item: "+10 velocidade", "+50 vida" or "+5% dano".
static func _add_written_bonus(bonus: Dictionary[String, float], text: String) -> void:
	var number := float(text.to_int())
	if text.contains("velocidade"):
		bonus["speed"] += number
	elif text.contains("vida") and not text.contains("/s") and not text.contains("%"):
		bonus["max_health"] += number
	elif text.contains("dano") and text.contains("%"):
		bonus["damage_multiplier"] += number / 100.0


## The arrow makes the blow of a bow: it counts whole, and grows with the forge
## of the bow (the server's duels do the same). Zero for any other weapon.
func _ammo_attack() -> int:
	if not ItemDatabase.uses_ammo(_inventory.equipped("weapon")) or not _works("ammo"):
		return 0
	return int(ItemDatabase.get_item(_inventory.equipped("ammo")).get("attack", 0))


func _working_slots() -> Array[String]:
	var slots: Array[String] = []
	slots.assign(_inventory.equipment.keys().filter(_works))
	return slots


func _works(slot: String) -> bool:
	return not _inventory.equipped(slot).is_empty() and _inventory.equip_problem(_inventory.equipped(slot)).is_empty()
