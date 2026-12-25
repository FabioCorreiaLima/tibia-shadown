class_name GearNews
extends RefCounted
## Sentences about what a hunt or an invasion did to the gear: what broke, what
## is about to, and which enchantments ended. Empty when there is nothing to say.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
## From this many uses on, the player is warned.
const FEW_USES := 5


## `gear` is the server's answer; call it after ApiClient took it in.
static func lines(gear: Variant) -> Array[String]:
	var news: Array[String] = []
	if not gear is Dictionary:
		return news
	for item_id in gear.get("broken", []):
		news.append("%s chegou a 0 usos: conserte na Ferreira Tália." % _name_of(str(item_id)))
	for item_id: String in PlayerInventory.equipment.values():
		var left: int = ApiClient.wear.uses_left(item_id)
		if left > 0 and left <= FEW_USES:
			news.append("%s: %s." % [_name_of(item_id), EnchantmentsWindow.uses_left_text(left)])
	for kind in gear.get("endedEnchantments", []):
		news.append("O encantamento %s acabou: o espaço está vazio." % ApiClient.enchantments.title(str(kind)))
	return news


## What an invasion paid, and what it did to the gear.
static func raid_prize(gold: int, gems: int, gear: Dictionary) -> String:
	var text := "Pela invasão: %d de ouro" % gold
	if gems > 0:
		text += " e " + PixelUI.count_text(gems, "gema", "gemas")
	return "\n".join([text] + lines(gear))


static func _name_of(item_id: String) -> String:
	return str(ItemDatabase.get_item(item_id).get("name", item_id))
