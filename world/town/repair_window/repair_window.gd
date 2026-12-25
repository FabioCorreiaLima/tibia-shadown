class_name RepairWindow
extends ServiceWindow
## Repair window: the smith brings worn-down weapons and armor back to new.


func open_repair() -> void:
	_open_service("Repair", "Conserto", "Ferreira Tália conserta suas armas e armaduras",
		"Cada caçada e cada invasão gasta 1 uso do que você veste. Em 0, o item só volta a servir depois do conserto.")
	_load(ApiClient.wear.refresh, not ApiClient.wear.rules.is_empty())


## Worn-down items the character has, worn ones first, each kind once.
static func worn_down_items() -> Array[String]:
	var list: Array[String] = []
	var owned: Array = PlayerInventory.equipment.values() + PlayerInventory.bag.map(func(entry: Dictionary) -> String: return entry["id"])
	for item_id: String in owned:
		if ApiClient.wear.repair_cost(item_id) > 0 and not list.has(item_id):
			list.append(item_id)
	return list


func _fill_list() -> void:
	if ApiClient.wear.rules.is_empty():
		return
	var items := worn_down_items()
	if items.is_empty():
		_show_only(_list, "Nada para consertar: tudo está inteiro.")
		return
	if items.size() > 1:
		var total := 0
		for item_id in items:
			total += ApiClient.wear.repair_cost(item_id)
		var all := IconCard.for_art("repair", "Tudo de uma vez")
		all.add_text("%d itens gastos" % items.size())
		_add_repair(all, "", total)
	for item_id in items:
		var card := IconCard.for_item(item_id)
		card.add_uses(ApiClient.wear.uses_left(item_id), ItemDatabase.max_durability(item_id))
		if ApiClient.wear.is_broken(item_id):
			card.add_text("Sem uso até o conserto", IconCard.BAD)
		_add_repair(card, item_id, ApiClient.wear.repair_cost(item_id))


## Puts the card in the list with its price and button; `item_id` empty repairs everything.
func _add_repair(card: IconCard, item_id: String, cost: int) -> void:
	var button := PixelUI.make_button("Consertar", Vector2.ZERO, true)
	button.name = "Repair_%s" % ("all" if item_id.is_empty() else item_id)
	button.disabled = PlayerInventory.gold() < cost
	button.pressed.connect(func() -> void: _request(button, ApiClient.wear.repair.bind(item_id), _result_text))
	card.add_price("gold", cost, PlayerInventory.gold())
	card.add_action(button)
	_list.add_child(card)


func _result_text(data: Dictionary) -> String:
	var repaired: Array = data.get("repaired", [])
	var spent := int(data.get("spent", 0))
	if repaired.size() == 1:
		return "%s está como novo. Gasto: %d de ouro." % [ItemDatabase.get_item(str(repaired[0])).get("name", ""), spent]
	return "%d itens consertados. Gasto: %d de ouro." % [repaired.size(), spent]
