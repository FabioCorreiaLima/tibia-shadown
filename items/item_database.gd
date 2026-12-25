class_name ItemDatabase
extends RefCounted
## Every item the player can own, buy or equip.  Pure data, read by the
## PlayerInventory autoload, the item cards and the market.

## Item pictures live in one folder per kind: weapons, equipment, consumables.
const ICON_DIRS := ["res://items/weapons/", "res://items/equipment/", "res://items/consumables/", "res://items/materials/"]
## The items whose icon moves and the time of its pictures (tools/items/animate_icons.py).
const ICON_TIMES_PATH := "res://items/data/moving_icons.json"

## Equipment slots in the order the paperdoll shows them.
const SLOTS := ["amulet", "head", "backpack", "weapon", "body", "shield", "ring", "legs", "ammo", "boots", "trinket"]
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
	"trinket": "Bugiganga",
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
	"trinket": "espelho_lunar",
}

const RARITIES := {
	"common": {"name": "Comum", "color": Color("#C9C2B4")},
	"uncommon": {"name": "Incomum", "color": Color("#7FD06A")},
	"rare": {"name": "Raro", "color": Color("#5EA8F0")},
	"epic": {"name": "Épico", "color": Color("#B57CF0")},
	"legendary": {"name": "Lendário", "color": Color("#F0A63C")},
}

const CATEGORIES := {
	"weapon": "Armas",
	"armor": "Defesa",
	"accessory": "Acessórios",
	"consumable": "Consumíveis",
	"material": "Materiais e chaves",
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
	"key": "Chave",
	"trinket": "Bugiganga",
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
## hands, bonus (text), protects ({element: percent}, see Elements.KEYS), effect (consumables), price (buy), sell, stack,
## durability (missing = never wears), desc.
static var _items: Dictionary = {}
static var _order: Array[String] = []
static var _merchants: Dictionary = {}
## Version of the content in use; 0 means the file that ships with the game.
static var _version := 0
## Comes with the game, like the icons: the content of the server doesn't change it.
static var _icon_times: Dictionary = {}
## Item -> its moving picture, made the first time it is shown.
static var _moving_icons: Dictionary = {}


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
	var parsed := _read_json(DATA_PATH)
	_items = parsed.get("items", {})
	_merchants = parsed.get("merchants", {})
	_order.clear()
	for key in _items.keys():
		_order.append(str(key))


static func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("ItemDatabase: cannot read %s" % path)
		return {}
	return parsed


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


## The names of the NPCs' shops that sell the item.
static func sellers(item_id: String) -> Array[String]:
	_ensure_loaded()
	var names: Array[String] = []
	for key in _merchants.keys():
		if (_merchants[key].get("items", []) as Array).has(item_id):
			names.append(merchant_name(str(key)))
	return names


## The picture of the item; the same moving one for every place that shows it.
static func icon(item_id: String) -> Texture2D:
	if _icon_times.is_empty():
		_icon_times = _read_json(ICON_TIMES_PATH)
	if _moving_icons.has(item_id):
		return _moving_icons[item_id]
	if _icon_times.has(item_id):
		_moving_icons[item_id] = _moving_icon(_icon_file(item_id + "_frames"), _icon_times[item_id])
		return _moving_icons[item_id]
	return _icon_file(item_id)


static func _icon_file(file: String) -> Texture2D:
	for dir in ICON_DIRS:
		var path: String = dir + file + ".png"
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null


## `strip` has the pictures side by side; the first one stays `rest` seconds more.
static func _moving_icon(strip: Texture2D, times: Dictionary) -> AnimatedTexture:
	var image := strip.get_image()
	var side := image.get_height()
	var moving := AnimatedTexture.new()
	moving.frames = image.get_width() / side
	for frame in moving.frames:
		moving.set_frame_texture(frame, ImageTexture.create_from_image(image.get_region(Rect2i(frame * side, 0, side, side))))
		moving.set_frame_duration(frame, float(times["frame"]) + (float(times["rest"]) if frame == 0 else 0.0))
	return moving


## What makes this piece of the bag, of the loot or of an offer better than the
## ordinary item; empty for a common one.
static func quality_of(entry: Dictionary) -> Dictionary:
	return entry["quality"] if entry.get("quality") is Dictionary else {}


## The rarity belongs to each piece, not to the item: `quality` is what the
## server rolled for it ({rarity, attack, defense}), empty for a common one.
static func rarity_of(quality: Dictionary) -> String:
	var rarity := str(quality.get("rarity", "common"))
	return rarity if RARITIES.has(rarity) else "common"


static func rarity_color(rarity: String) -> Color:
	return RARITIES[rarity]["color"]


static func rarity_name(rarity: String) -> String:
	return RARITIES[rarity]["name"]


## The rarity after this one, or empty after the last.
static func next_rarity(rarity: String) -> String:
	var order := RARITIES.keys()
	var next := order.find(rarity) + 1
	return order[next] if next < order.size() else ""


## What the piece gained over the ordinary item in "attack", "defense" or
## "armor". An item has defense or armor, and the piece's "defense" is for it.
static func quality_bonus(item_id: String, quality: Dictionary, stat: String) -> int:
	if quality.is_empty() or int(get_item(item_id).get(stat, 0)) <= 0:
		return 0
	return int(quality.get("attack" if stat == "attack" else "defense", 0))


static func type_name(item_id: String) -> String:
	return TYPE_NAMES.get(str(get_item(item_id).get("type", "")), "Item")


static func category(item_id: String) -> String:
	return category_of_type(str(get_item(item_id).get("type", "")))


## The group of CATEGORIES a kind of item belongs to.
static func category_of_type(kind: String) -> String:
	if WEAPON_TYPES.has(kind) or kind == "ammo":
		return "weapon"
	if ["shield", "spellbook", "head", "body", "legs", "boots"].has(kind):
		return "armor"
	if ["amulet", "ring", "backpack", "trinket"].has(kind):
		return "accessory"
	if kind == "material" or kind == "key":
		return "material"
	return "consumable"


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


## Dust the forge gets from one of the item; 0 when it can't be dismantled.
static func dust(item_id: String) -> int:
	return int(get_item(item_id).get("dust", 0))


## Bows and crossbows shoot what is in the ammo slot; spears and stars are thrown.
static func uses_ammo(item_id: String) -> bool:
	return item_id.begins_with("arco_") or item_id.begins_with("besta_")


## Skill points of the piece: 3 for "+3 habilidade, +10 velocidade".
static func skill(item_id: String) -> int:
	for part in str(get_item(item_id).get("bonus", "")).split(","):
		if part.contains("habilidade"):
			return part.to_int()
	return 0


## Equipment this class can wear: made for it or for everyone.
static func is_worn_by(item_id: String, vocation: String) -> bool:
	var vocations: Array = get_item(item_id).get("vocations", [])
	return is_equipment(item_id) and (vocations.is_empty() or vocations.has(vocation))


## The same items: equipment before the rest, then the lowest level and price.
static func by_level(item_ids: Array[String]) -> Array[String]:
	var sorted := item_ids.duplicate()
	sorted.sort_custom(func(a: String, b: String) -> bool: return _place(a) < _place(b))
	return sorted


static func _place(item_id: String) -> Array:
	var item := get_item(item_id)
	return [0 if is_equipment(item_id) else 1, int(item.get("level", 1)), int(item.get("price", 0)), str(item.get("name", ""))]


static func vocation_text(item_id: String) -> String:
	var vocations: Array = get_item(item_id).get("vocations", [])
	if vocations.is_empty():
		return "Todas"
	var names: PackedStringArray = []
	for v in vocations:
		names.append(VOCATION_NAMES.get(str(v), str(v).capitalize()))
	return ", ".join(names)


## Short line for listings: the stat that matters most for this item.
static func key_stat(item_id: String, quality: Dictionary = {}) -> String:
	var item := get_item(item_id)
	if item.has("damage"):
		return "Dano %s" % str(item["damage"])
	if item.has("attack"):
		return "Ataque %d" % (int(item["attack"]) + quality_bonus(item_id, quality, "attack"))
	if item.has("defense"):
		return "Defesa %d" % (int(item["defense"]) + quality_bonus(item_id, quality, "defense"))
	if item.has("armor"):
		return "Armadura %d" % (int(item["armor"]) + quality_bonus(item_id, quality, "armor"))
	if item.has("bonus"):
		return str(item["bonus"])
	if item.has("protects"):
		return "Protege de %s" % Elements.shares_text(item["protects"])
	return str(item.get("effect", ""))


## Numbers that can be compared between two pieces of the same slot.
static func attributes(item_id: String, quality: Dictionary = {}) -> Dictionary:
	var item := get_item(item_id)
	var out := {}
	for key in ["attack", "defense", "armor", "range"]:
		if item.has(key):
			out[key] = float(item[key]) + quality_bonus(item_id, quality, key)
	if item.has("damage"):
		var parts := str(item["damage"]).split("-")
		if parts.size() == 2:
			out["damage"] = (float(parts[0]) + float(parts[1])) * 0.5
	return out
