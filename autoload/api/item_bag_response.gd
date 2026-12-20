class_name ItemBagResponse
extends RefCounted
## Dados de GET /players/:id/items.
## Use com result.data; o envelope (ok, code, error) continua no Dictionary.

var bag: Array[ItemBagSlot] = []
var raw: Dictionary = {}

static func from_dict(data: Dictionary) -> ItemBagResponse:
	var resp := ItemBagResponse.new()
	resp.raw = data
	var bag_data: Variant = data.get("bag")
	if bag_data is Array:
		for item in bag_data:
			if item is Dictionary:
				resp.bag.append(ItemBagSlot.from_dict(item))
	elif bag_data is Dictionary:
		# Às vezes o servidor envia { "item_key": {quantity, equipped} }
		for key in bag_data.keys():
			var entry: Variant = bag_data[key]
			if entry is Dictionary:
				var slot := ItemBagSlot.from_dict(entry)
				slot.item_key = str(key)
				resp.bag.append(slot)
	return resp

func get_slot(item_key: String) -> ItemBagSlot:
	for slot in bag:
		if slot.item_key == item_key:
			return slot
	return null

func has_item(item_key: String, quantity: int = 1) -> bool:
	var slot := get_slot(item_key)
	return slot != null and slot.quantity >= quantity
