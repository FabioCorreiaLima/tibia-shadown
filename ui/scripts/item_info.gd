class_name ItemInfo
extends RefCounted
## The details of an item under its row in a list: one tap opens them, another
## closes them, and opening one closes the other.


## Opens or closes the card right below `row`, or below the grid `row` is in;
## returns whether it is open now.
static func toggle(row: Control, item_id: String, note: String = "", quality: Dictionary = {}, grid: Control = null) -> bool:
	var above := row if grid == null else grid
	var list := above.get_parent()
	var was_open := false
	for child in list.get_children():
		if child.has_meta("item_info_of"):
			was_open = was_open or child.get_meta("item_info_of") == row
			list.remove_child(child)
			child.queue_free()
	if was_open or not ItemDatabase.has(item_id):
		return false
	var card := ItemCard.detail(item_id, 1, [], note, quality)
	card.name = "ItemInfo"
	card.set_meta("item_info_of", row)
	above.add_sibling(card)
	return true
