class_name ItemBagResponse
extends RefCounted
## Resposta de GET /players/:id/items.
## Valida a estrutura do servidor e expõe a bolsa como lista de ItemSlot.

var bag: Array[ItemSlot]
var raw: Dictionary

func _init() -> void:
	bag = []
	raw = {}

static func from_dict(data: Dictionary) -> ItemBagResponse:
	var resp := ItemBagResponse.new()
	resp.raw = data
	var bag_data := data.get("bag")
	if bag_data is Array:
		resp.bag = bag_data.map(func(item: Dictionary): ItemSlot:
			return ItemSlot.from_dict(item)
		)
	elif bag_data is Dictionary:
		# Às vezes o servidor envia { "item_key": {quantity, equipped} }
		var slots: Array[ItemSlot] = []
		for key in bag_data.keys():
			var entry := bag_data[key]
			var slot := ItemSlot.from_dict(entry)
			slot.item_key = key
			slots.append(slot)
		resp.bag = slots
	return resp

func get_slot(item_key: String) -> ItemSlot:
	for slot in bag:
		if slot.item_key == item_key:
			return slot
	return null

func has_item(item_key: String, quantity: int = 1) -> bool:
	var slot := get_slot(item_key)
	return slot != null and slot.quantity >= quantity