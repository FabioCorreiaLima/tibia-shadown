class_name ForgeWindow
extends RefCounted
## Forge window: upgrade items from the bag.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _hub: Node


func _init(hub: Node) -> void:
	_hub = hub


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


func open_forge(shell: Dictionary) -> void:
	shell["close"].call()
	var forge: Dictionary = _hub.open_modal("Forja", "Ferreira Tália sobe o nível do que você veste", Vector2(540, 680))
	var body: VBoxContainer = forge["body"]
	var gems_label := PixelUI.make_label("", 15, PixelUI.GOLD, false)
	gems_label.name = "ForgeGold"
	body.add_child(gems_label)
	body.add_child(PixelUI.make_label("Cada nível dá 10% a mais de ataque, defesa e armadura do item. Se a forja falhar, o item fica como estava e o ouro é gasto.", 13, PixelUI.MUTED_TEXT, true))
	var list := VBoxContainer.new()
	list.name = "ForgeList"
	list.add_theme_constant_override("separation", 8)
	body.add_child(list)
	var result_label := PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, true)
	result_label.name = "ForgeResult"
	body.add_child(result_label)
	var fill := func(_self: Callable) -> void:
		gems_label.text = "Seu ouro: %d" % PlayerInventory.gold()
		for child in list.get_children():
			child.queue_free()
		var candidates := forge_candidates()
		if candidates.is_empty():
			list.add_child(PixelUI.make_label("Vista uma arma ou armadura para forjar.", 14, PixelUI.MUTED_TEXT, true))
			return
		var rules: Dictionary = ApiClient.forge_rules
		var max_tier := int(rules.get("maxTier", 5))
		for entry in candidates:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var tier := int(entry["tier"])
			var name_label := PixelUI.make_label("%s +%d" % [entry["name"], tier], 15, PixelUI.LIGHT_TEXT, true)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_label)
			var btn := PixelUI.make_button("Nível máximo", Vector2(200, 42), false)
			btn.name = "Forge_%s" % entry["id"]
			if tier < max_tier:
				var cost := int((rules.get("costs", []) as Array)[tier])
				var chance := int((rules.get("chances", []) as Array)[tier])
				btn.text = "Forjar: %d ouro, %d%%" % [cost, chance]
				btn.pressed.connect(func() -> void:
					btn.disabled = true
					var answer: Dictionary = await ApiClient.forge_item(str(entry["id"]))
					if not is_instance_valid(result_label):
						return
					if answer.ok:
						var data: Dictionary = answer.data
						result_label.text = ("A forja deu certo: %s agora é +%d." if bool(data.get("success", false)) else "A forja falhou, e %s continua +%d.") % [entry["name"], int(data.get("tier", tier))]
					else:
						result_label.text = forge_error_text(str(answer.get("code", "")))
					_self.call(_self)
				)
			else:
				btn.disabled = true
			row.add_child(btn)
			list.add_child(row)
	fill.call(fill)
