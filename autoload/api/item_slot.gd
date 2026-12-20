class_name ItemSlot
extends RefCounted
## Um item da mochila ou equipamento do personagem, conforme retornado
## pelo servidor em GET /players/:id/items.

var item_key: String
var quantity: int
var equipped: bool
var slot: String = ""

func _init(item_key: String = "", quantity: int = 0, equipped: bool = false, slot: String = "") -> void:
	this.item_key = item_key
	this.quantity = quantity
	this.equipped = equipped
	this.slot = slot

static func from_dict(data: Dictionary) -> ItemSlot:
	var slot := ItemSlot.new()
	slot.item_key = str(data.get("item_key", data.get("item", "")))
	slot.quantity = int(data.get("quantity", 1))
	slot.equipped = bool(data.get("equipped", false))
	slot.slot = str(data.get("slot", ""))
	return slot