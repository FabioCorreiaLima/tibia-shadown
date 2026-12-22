class_name GearNews
extends RefCounted
## Sentences about what a hunt or an invasion did to the gear: what broke, what
## is about to, and which enchantments ended. Empty when there is nothing to say.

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
		var left: int = ApiClient.uses_left(item_id)
		if left > 0 and left <= FEW_USES:
			news.append("%s: %s." % [_name_of(item_id), EnchantmentsWindow.uses_left_text(left)])
	for kind in gear.get("endedEnchantments", []):
		news.append("O encantamento %s acabou: o espaço está vazio." % ApiClient.enchantment_title(str(kind)))
	return news


static func _name_of(item_id: String) -> String:
	return str(ItemDatabase.get_item(item_id).get("name", item_id))
