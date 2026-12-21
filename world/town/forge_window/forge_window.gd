class_name ForgeWindow
extends TownWindow
## Forge window: upgrade items from the bag.

## The parts of the open window that change.
var _balance: Label
var _list: VBoxContainer
var _result: Label


## What the character wears that the forge can raise: weapons and armor.
func forge_candidates() -> Array:
	var list := []
	for slot in ItemDatabase.SLOTS:
		if slot == "ammo" or slot == "backpack":
			continue
		var item_id := PlayerInventory.equipped(slot)
		if item_id.is_empty():
			continue
		var item := ItemDatabase.get_item(item_id)
		if int(item.get("attack", 0)) <= 0 and int(item.get("defense", 0)) <= 0 and int(item.get("armor", 0)) <= 0:
			continue
		list.append({"slot": slot, "id": item_id, "name": str(item.get("name", item_id)), "tier": ApiClient.forge_tier(item_id)})
	return list


## Portuguese text for the forge's error codes from the server.
static func forge_error_text(code: String) -> String:
	match code:
		"NOT_ENOUGH_GOLD":
			return "Você não tem ouro suficiente para essa forja."
		"MAX_TIER":
			return "Esse item já está no nível máximo."
		"NOT_FORGEABLE":
			return "Só armas e armaduras podem ser forjadas."
		"FORGE_CONFLICT":
			return "O item mudou durante a forja. Tente de novo; o ouro voltou."
	return "Não deu para forjar agora. Tente de novo em instantes."


func open_forge() -> void:
	var modal: Dictionary = _hub.open_modal("Forja", "Ferreira Tália sobe o nível do que você veste", Vector2(540, 680))
	var body: VBoxContainer = modal["body"]
	_balance = PixelUI.make_label("", 15, PixelUI.GOLD, false)
	_balance.name = "ForgeGold"
	body.add_child(PixelUI.with_icon("gold", _balance))
	body.add_child(PixelUI.make_label("Cada nível dá 10% a mais de ataque, defesa e armadura do item. Se a forja falhar, o item fica como estava e o ouro é gasto.", 13, PixelUI.MUTED_TEXT, true))
	_list = _add_list(body, "ForgeList")
	_result = PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, true)
	_result.name = "ForgeResult"
	body.add_child(_result)
	_refresh()


func _refresh() -> void:
	_balance.text = "Seu ouro: %d" % PlayerInventory.gold()
	_clear(_list)
	var candidates := forge_candidates()
	if candidates.is_empty():
		_list.add_child(PixelUI.make_label("Vista uma arma ou armadura para forjar.", 14, PixelUI.MUTED_TEXT, true))
	for entry in candidates:
		_list.add_child(_make_row("%s +%d" % [entry["name"], entry["tier"]], 15, _forge_button(entry)))


func _forge_button(entry: Dictionary) -> Button:
	var rules: Dictionary = ApiClient.forge_rules
	var tier := int(entry["tier"])
	var button := PixelUI.make_button("Nível máximo", Vector2(200, 42), false)
	button.name = "Forge_%s" % entry["id"]
	if tier >= int(rules.get("maxTier", 5)):
		button.disabled = true
		return button
	button.text = "Forjar: %d ouro, %d%%" % [int((rules.get("costs", []) as Array)[tier]), int((rules.get("chances", []) as Array)[tier])]
	PixelUI.add_price_icon(button, "gold")
	button.pressed.connect(_on_forge_pressed.bind(entry, button))
	return button


func _on_forge_pressed(entry: Dictionary, button: Button) -> void:
	button.disabled = true
	var answer: Dictionary = await ApiClient.forge_item(str(entry["id"]))
	if not is_instance_valid(_result):
		return
	_result.text = _forge_result_text(entry, answer.data) if answer.ok else forge_error_text(str(answer.get("code", "")))
	_refresh()


func _forge_result_text(entry: Dictionary, data: Dictionary) -> String:
	var text := "A forja deu certo: %s agora é +%d." if bool(data.get("success", false)) else "A forja falhou, e %s continua +%d."
	return text % [entry["name"], int(data.get("tier", entry["tier"]))]
