class_name RepairWindow
extends ServiceWindow
## Repair window: the smith brings worn-down weapons and armor back to new.


func open_repair() -> void:
	_open_service("Repair", "Conserto", "Ferreira Tália conserta suas armas e armaduras",
		"Cada caçada e cada invasão gasta 1 uso do que você veste. Em 0 o item não serve mais até ser consertado. O encantamento tem a conta dele e não se perde no conserto.")


## Worn-down items the character has, worn ones first, each kind once.
static func worn_down_items() -> Array[String]:
	var list: Array[String] = []
	var owned: Array = PlayerInventory.equipment.values() + PlayerInventory.bag.map(func(entry: Dictionary) -> String: return entry["id"])
	for item_id: String in owned:
		if ApiClient.repair_cost(item_id) > 0 and not list.has(item_id):
			list.append(item_id)
	return list


func _fill_list() -> void:
	var items := worn_down_items()
	if items.is_empty():
		_show_only(_list, "Nada para consertar: tudo está inteiro.")
		return
	if items.size() > 1:
		var total := 0
		for item_id in items:
			total += ApiClient.repair_cost(item_id)
		_list.add_child(_make_row("Tudo de uma vez", 15, _repair_button("", "Consertar tudo", total)))
	for item_id in items:
		var text := "%s\n%s" % [ItemDatabase.get_item(item_id).get("name", item_id), ItemCard.uses_text(item_id)]
		var row := _make_row(text, 15, _repair_button(item_id, "Consertar", ApiClient.repair_cost(item_id)))
		ItemInfo.add_slot(row, item_id)
		_list.add_child(row)


## `item_id` empty repairs everything.
func _repair_button(item_id: String, label: String, cost: int) -> Button:
	var button := PixelUI.make_button("%s: %d ouro" % [label, cost], Vector2(200, 42), false)
	button.name = "Repair_%s" % ("all" if item_id.is_empty() else item_id)
	button.disabled = PlayerInventory.gold() < cost
	PixelUI.add_price_icon(button, "gold")
	button.pressed.connect(func() -> void: _request(button, ApiClient.repair.bind(item_id), _result_text))
	return button


func _result_text(data: Dictionary) -> String:
	var repaired: Array = data.get("repaired", [])
	var spent := int(data.get("spent", 0))
	if repaired.size() == 1:
		return "%s está como novo. Gasto: %d de ouro." % [ItemDatabase.get_item(str(repaired[0])).get("name", ""), spent]
	return "%d itens consertados. Gasto: %d de ouro." % [repaired.size(), spent]
