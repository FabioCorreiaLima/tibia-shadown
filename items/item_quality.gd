class_name ItemQuality
extends RefCounted
## The rarity belongs to each piece, not to the item: `quality` is what the
## server rolled for that piece ({rarity, attack, defense}), empty for a common one.

const RARITIES := {
	"common": {"name": "Comum", "color": Color("#C9C2B4")},
	"uncommon": {"name": "Incomum", "color": Color("#7FD06A")},
	"rare": {"name": "Raro", "color": Color("#5EA8F0")},
	"epic": {"name": "Épico", "color": Color("#B57CF0")},
	"legendary": {"name": "Lendário", "color": Color("#F0A63C")},
}


## What makes this piece of the bag, of the loot or of an offer better than the
## ordinary item.
static func of(entry: Dictionary) -> Dictionary:
	return entry["quality"] if entry.get("quality") is Dictionary else {}


static func rarity(quality: Dictionary) -> String:
	var found := str(quality.get("rarity", "common"))
	return found if RARITIES.has(found) else "common"


static func color(rarity_id: String) -> Color:
	return RARITIES[rarity_id]["color"]


static func title(rarity_id: String) -> String:
	return RARITIES[rarity_id]["name"]


## The rarity after this one, or empty after the last.
static func next(rarity_id: String) -> String:
	var order := RARITIES.keys()
	var place := order.find(rarity_id) + 1
	return order[place] if place < order.size() else ""


## What the piece gained over the ordinary item in "attack", "defense" or
## "armor". An item has defense or armor, and the piece's "defense" is for it.
static func bonus(item_id: String, quality: Dictionary, stat: String) -> int:
	if quality.is_empty() or int(ItemDatabase.get_item(item_id).get(stat, 0)) <= 0:
		return 0
	return int(quality.get("attack" if stat == "attack" else "defense", 0))
