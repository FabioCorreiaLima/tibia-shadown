class_name ForgeWindow
extends ServiceWindow
## Forge window: raises the weapons and armor the character wears.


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



func open_forge() -> void:
	_open_service("Forge", "Forja", "Ferreira Tália sobe o nível do que você veste",
		"Cada nível dá %d%% a mais de ataque, defesa e armadura do item. Se a forja falhar, o item fica como estava, e o ouro e o pó são gastos. Desmanche itens na mochila para ganhar pó." % _bonus_percent())


## What each level adds, by the server's rule.
func _bonus_percent() -> int:
	return roundi(float(ApiClient.forge_rules.get("bonusPerTier", 0.1)) * 100.0)


func _fill_list() -> void:
	var candidates := forge_candidates()
	var dust := PixelUI.make_label("Seu pó: %d" % ApiClient.dust, 15, PixelUI.GOLD, false)
	dust.name = "ForgeDust"
	if candidates.is_empty():
		_show_only(_list, "Vista uma arma ou armadura para forjar.")
	_list.add_child(PixelUI.with_icon("dust", dust))
	for entry: Dictionary in candidates:
		var row := _make_row("%s +%d" % [entry["name"], entry["tier"]], 15, _forge_button(entry))
		ItemInfo.add_slot(row, str(entry["id"]))
		_list.add_child(row)


func _forge_button(entry: Dictionary) -> Button:
	var rules: Dictionary = ApiClient.forge_rules
	var tier := int(entry["tier"])
	var costs: Array = rules.get("costs", [])
	var chances: Array = rules.get("chances", [])
	var button := PixelUI.make_button("Nível máximo", Vector2(200, 42), false)
	button.name = "Forge_%s" % entry["id"]
	if tier >= mini(int(rules.get("maxTier", 5)), mini(costs.size(), chances.size())):
		button.disabled = true
		return button
	var dust: Array = rules.get("dust", [])
	var needs_dust := int(dust[tier]) if tier < dust.size() else 0
	button.text = "Forjar: %d ouro, %s%d%%" % [int(costs[tier]), "%d pó, " % needs_dust if needs_dust > 0 else "", int(chances[tier])]
	PixelUI.add_price_icon(button, "gold")
	button.pressed.connect(_on_forge_pressed.bind(entry, button))
	return button


func _on_forge_pressed(entry: Dictionary, button: Button) -> void:
	_request(button, ApiClient.forge_item.bind(str(entry["id"])), _forge_result_text.bind(entry))


func _forge_result_text(data: Dictionary, entry: Dictionary) -> String:
	var text := "A forja deu certo: %s agora é +%d." if bool(data.get("success", false)) else "A forja falhou, e %s continua +%d."
	return text % [entry["name"], int(data.get("tier", entry["tier"]))]
