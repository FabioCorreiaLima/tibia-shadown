class_name ItemDatabase
extends RefCounted
## Every item the player can own, buy or equip.  Pure data, read by the
## PlayerInventory autoload, the item cards and the market.

## Item pictures live in one folder per kind: weapons, equipment, consumables.
const ICON_DIRS := ["res://items/weapons/", "res://items/equipment/", "res://items/consumables/", "res://items/materials/"]

## Equipment slots in the order the paperdoll shows them.
const SLOTS := ["amulet", "head", "backpack", "weapon", "body", "shield", "ring", "legs", "ammo", "boots"]
const DATA_PATH := "res://items/data/items.json"

const SLOT_NAMES := {
	"amulet": "Amuleto",
	"head": "Cabeça",
	"backpack": "Mochila",
	"weapon": "Arma",
	"body": "Armadura",
	"shield": "Escudo",
	"ring": "Anel",
	"legs": "Pernas",
	"ammo": "Munição",
	"boots": "Botas",
}

## Icon drawn faintly inside an empty equipment slot.
const SLOT_PLACEHOLDER := {
	"amulet": "colar_do_dragao",
	"head": "capacete_de_minotauro",
	"backpack": "mochila_da_sustentacao",
	"weapon": "espada_de_espinho",
	"body": "armadura_de_aco",
	"shield": "escudo_de_ossos",
	"ring": "anel_do_tempo",
	"legs": "calcas_de_aco",
	"ammo": "flecha_basica",
	"boots": "botas_de_minotauro",
}

const RARITIES := {
	"common": {"name": "Comum", "color": Color("#C9C2B4")},
	"uncommon": {"name": "Incomum", "color": Color("#7FD06A")},
	"rare": {"name": "Raro", "color": Color("#5EA8F0")},
	"epic": {"name": "Épico", "color": Color("#B57CF0")},
	"legendary": {"name": "Lendário", "color": Color("#F0A63C")},
}

const CATEGORIES := {
	"all": "Todos",
	"weapon": "Armas",
	"armor": "Defesa",
	"accessory": "Acessórios",
	"consumable": "Consumíveis",
	"material": "Materiais",
}

const TYPE_NAMES := {
	"material": "Material",
	"sword": "Espada",
	"axe": "Machado",
	"club": "Clava",
	"distance": "Distância",
	"ammo": "Munição",
	"wand": "Varinha",
	"rod": "Bastão",
	"shield": "Escudo",
	"spellbook": "Grimório",
	"head": "Capacete",
	"body": "Armadura",
	"legs": "Calças",
	"boots": "Botas",
	"amulet": "Amuleto",
	"ring": "Anel",
	"backpack": "Mochila",
	"consumable": "Consumível",
	"tool": "Ferramenta",
	"trinket": "Bibelô",
}

const WEAPON_TYPES := ["sword", "axe", "club", "distance", "wand", "rod"]

const VOCATION_NAMES := {
	"knight": "Cavaleiro",
	"paladin": "Paladino",
	"sorcerer": "Feiticeiro",
	"druid": "Druida",
}

## Items come from the server (home_item in the database) through the
## ContentService autoload. Until the server answers, and when it can't, they
## come from items/data/items.json, which ships with the game.
## Fields: name, type, slot (equipment slot or ""), rarity, level,
## vocations (empty = all), attack, defense, armor, damage, element, range,
## hands, bonus (text), effect (consumables), price (buy), sell, stack,
## durability (missing = never wears), desc.
static var _items: Dictionary = {}
static var _order: Array[String] = []
static var _merchants: Dictionary = {}
## Version of the content in use; 0 means the file that ships with the game.
static var _version := 0


## Replaces every item and merchant with content from the server.
## Keeps what is loaded and returns false when the data is not usable.
static func apply_content(data: Dictionary) -> bool:
	var items: Variant = data.get("items")
	var merchants: Variant = data.get("merchants", {})
	if not items is Dictionary or (items as Dictionary).is_empty() or not merchants is Dictionary:
		return false
	for key in items:
		if not items[key] is Dictionary or not (items[key] as Dictionary).has("name"):
			return false
	_items = items
	_merchants = merchants
	_order.clear()
	for key in _items.keys():
		_order.append(str(key))
	_version = int(data.get("version", 0))
	return true


## Goes back to the file that ships with the game (used by the tests).
static func use_bundled_file() -> void:
	_items = {}
	_merchants = {}
	_order.clear()
	_version = 0
	_ensure_loaded()


static func content_version() -> int:
	_ensure_loaded()
	return _version


static func _ensure_loaded() -> void:
	if not _items.is_empty():
		return
	_version = 0
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("ItemDatabase: cannot open %s" % DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("ItemDatabase: bad JSON in %s" % DATA_PATH)
		return
	_items = parsed.get("items", {})
	_merchants = parsed.get("merchants", {})
	_order.clear()
	for key in _items.keys():
		_order.append(str(key))


static func all_ids() -> Array[String]:
	_ensure_loaded()
	return _order.duplicate()


static func has(item_id: String) -> bool:
	_ensure_loaded()
	return _items.has(item_id)


static func get_item(item_id: String) -> Dictionary:
	_ensure_loaded()
	return _items.get(item_id, {})


## Items an NPC sells: "general" (Mercado), "smith" (Ferreiro), "magic".
static func merchant_stock(merchant: String = "general") -> Array[String]:
	_ensure_loaded()
	var ids: Array[String] = []
	for item_id in _merchants.get(merchant, {}).get("items", []):
		ids.append(str(item_id))
	return ids


static func merchant_name(merchant: String) -> String:
	_ensure_loaded()
	return str(_merchants.get(merchant, {}).get("name", "Mercado"))


## Every item that any NPC sells, without repeats.
static func all_stock() -> Array[String]:
	_ensure_loaded()
	var ids: Array[String] = []
	for key in _merchants.keys():
		for item_id in merchant_stock(str(key)):
			if not ids.has(item_id):
				ids.append(item_id)
	return ids


static func icon(item_id: String) -> Texture2D:
	for dir in ICON_DIRS:
		var path: String = dir + item_id + ".png"
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null


static func rarity_color(item_id: String) -> Color:
	var rarity := str(get_item(item_id).get("rarity", "common"))
	return RARITIES.get(rarity, RARITIES["common"])["color"]


static func rarity_name(item_id: String) -> String:
	var rarity := str(get_item(item_id).get("rarity", "common"))
	return RARITIES.get(rarity, RARITIES["common"])["name"]


static func type_name(item_id: String) -> String:
	return TYPE_NAMES.get(str(get_item(item_id).get("type", "")), "Item")


static func category(item_id: String) -> String:
	var kind := str(get_item(item_id).get("type", ""))
	if WEAPON_TYPES.has(kind) or kind == "ammo":
		return "weapon"
	if ["shield", "spellbook", "head", "body", "legs", "boots"].has(kind):
		return "armor"
	if ["amulet", "ring", "backpack", "trinket"].has(kind):
		return "accessory"
	if kind == "material":
		return "material"
	return "consumable"


static func is_material(item_id: String) -> bool:
	return str(get_item(item_id).get("type", "")) == "material"


## Materials that drop after a won hunt in this stage (drops_in in the item data).
static func stage_materials(stage_id: String) -> Array[String]:
	_ensure_loaded()
	var found: Array[String] = []
	if stage_id.is_empty():
		return found
	for item_id in _order:
		var stages: Variant = _items[item_id].get("drops_in", [])
		if str(_items[item_id].get("type", "")) == "material" and stages is Array and (stages as Array).has(stage_id):
			found.append(item_id)
	return found


static func is_equipment(item_id: String) -> bool:
	return not str(get_item(item_id).get("slot", "")).is_empty()


static func is_usable(item_id: String) -> bool:
	return str(get_item(item_id).get("type", "")) == "consumable"


static func max_stack(item_id: String) -> int:
	if is_equipment(item_id) and not get_item(item_id).has("stack"):
		return 1
	return int(get_item(item_id).get("stack", 1))


## Durability of a new copy of the item; 0 when it never wears.
static func max_durability(item_id: String) -> int:
	return int(get_item(item_id).get("durability", 0))


static func vocation_text(item_id: String) -> String:
	var vocations: Array = get_item(item_id).get("vocations", [])
	if vocations.is_empty():
		return "Todas"
	var names: PackedStringArray = []
	for v in vocations:
		names.append(VOCATION_NAMES.get(str(v), str(v).capitalize()))
	return ", ".join(names)


## Short line for listings: the stat that matters most for this item.
static func key_stat(item_id: String) -> String:
	var item := get_item(item_id)
	if item.has("damage"):
		return "Dano %s" % str(item["damage"])
	if item.has("attack"):
		return "Ataque %d" % int(item["attack"])
	if item.has("defense"):
		return "Defesa %d" % int(item["defense"])
	if item.has("armor"):
		return "Armadura %d" % int(item["armor"])
	if item.has("bonus"):
		return str(item["bonus"])
	return str(item.get("effect", ""))


## Numbers that can be compared between two items of the same slot.
static func attributes(item_id: String) -> Dictionary:
	var item := get_item(item_id)
	var out := {}
	for key in ["attack", "defense", "armor", "range"]:
		if item.has(key):
			out[key] = float(item[key])
	if item.has("damage"):
		var parts := str(item["damage"]).split("-")
		if parts.size() == 2:
			out["damage"] = (float(parts[0]) + float(parts[1])) * 0.5
	return out


## Picks a random item for hunt loot, weighted by rarity, up to max_level.
static func random_loot(max_level: int, rng: RandomNumberGenerator = null) -> String:
	_ensure_loaded()
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var weights := {"common": 50.0, "uncommon": 25.0, "rare": 10.0, "epic": 3.0, "legendary": 0.6}
	var pool: Array[String] = []
	var pool_weights: Array[float] = []
	var total := 0.0
	for item_id in _order:
		var item: Dictionary = _items[item_id]
		# Materials only drop in their own stages (stage_materials).
		if int(item.get("level", 1)) > max_level or str(item.get("type", "")) in ["backpack", "material"]:
			continue
		var weight := float(weights.get(str(item.get("rarity", "common")), 1.0))
		pool.append(item_id)
		pool_weights.append(weight)
		total += weight
	if pool.is_empty():
		return ""
	var roll := rng.randf() * total
	for i in pool.size():
		roll -= pool_weights[i]
		if roll <= 0.0:
			return pool[i]
	return pool[pool.size() - 1]
