class_name ItemInfo
extends RefCounted
## The details of an item under its row in a list: one tap opens them, another
## closes them, and opening one closes the other.


## Opens or closes the card right below `row`; returns whether it is open now.
static func toggle(row: Control, item_id: String, note: String = "") -> bool:
	var list := row.get_parent()
	var was_open := false
	for child in list.get_children():
		if child.has_meta("item_info_of"):
			was_open = was_open or child.get_meta("item_info_of") == row
			list.remove_child(child)
			child.queue_free()
	if was_open or not ItemDatabase.has(item_id):
		return false
	var card := ItemCard.detail(item_id, 1, [], note)
	card.name = "ItemInfo"
	card.set_meta("item_info_of", row)
	row.add_sibling(card)
	return true


## A small slot at the start of the row that opens the details.
static func add_slot(row: Control, item_id: String) -> void:
	if not ItemDatabase.has(item_id):
		return
	var slot := ItemSlot.new(44.0)
	slot.name = "Info_%s" % item_id
	slot.set_item(item_id)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.pressed.connect(func() -> void: ItemInfo.toggle(row, item_id))
	row.add_child(slot)
	row.move_child(slot, 0)
