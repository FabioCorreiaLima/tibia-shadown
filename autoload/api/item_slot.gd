class_name ItemBagSlot
extends RefCounted
## Um item da mochila ou equipamento do personagem, conforme retornado
## pelo servidor em GET /players/:id/items.
## (Não confundir com ItemSlot, o controle de interface em ui/scripts.)

var item_key: String = ""
var quantity: int = 0
var equipped: bool = false
var slot: String = ""

static func from_dict(data: Dictionary) -> ItemBagSlot:
	var entry := ItemBagSlot.new()
	entry.item_key = str(data.get("itemKey", data.get("item_key", data.get("item", ""))))
	entry.quantity = int(data.get("quantity", 1))
	entry.equipped = bool(data.get("equipped", false))
	entry.slot = str(data.get("slot", ""))
	return entry
