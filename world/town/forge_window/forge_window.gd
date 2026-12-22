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
		"Cada nível dá %d%% a mais. Se falhar, o item fica como estava, mas o ouro e o pó são gastos. Desmanche itens na mochila para ganhar pó." % _bonus_percent())


## What each level adds, by the server's rule.
func _bonus_percent() -> int:
	return roundi(float(ApiClient.forge_rules.get("bonusPerTier", 0.1)) * 100.0)


func _fill_list() -> void:
	var candidates := forge_candidates()
	var dust := PixelUI.make_label("Seu pó: %d" % ApiClient.dust, 15, PixelUI.GOLD, false)
	dust.name = "ForgeDust"
	if candidates.is_empty():
		_show_only(_list, "Vista uma arma ou armadura para forjar.")
	var pill := PixelUI.make_pill("dust", dust)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_list.add_child(pill)
	for entry: Dictionary in candidates:
		_list.add_child(_item_card(entry))


## The item, how far it was forged, what the next level gives and its price.
func _item_card(entry: Dictionary) -> IconCard:
	var item_id := str(entry["id"])
	var tier := int(entry["tier"])
	var card := IconCard.for_item(item_id, 1, " +%d" % tier)
	card.add_detail(_tier_marks(tier))
	var rules: Dictionary = ApiClient.forge_rules
	var costs: Array = rules.get("costs", [])
	var chances: Array = rules.get("chances", [])
	if tier >= mini(int(rules.get("maxTier", 5)), mini(costs.size(), chances.size())):
		card.add_text("Nível máximo", PixelUI.GOLD)
		return card
	card.add_text(next_level_text(item_id, tier), IconCard.GOOD)
	card.add_price("gold", int(costs[tier]), PlayerInventory.gold())
	var dust: Array = rules.get("dust", [])
	if tier < dust.size():
		card.add_price("dust", int(dust[tier]), ApiClient.dust)
	card.add_foot(_chance_label(int(chances[tier])))
	var button := PixelUI.make_button("Forjar", Vector2.ZERO, true)
	button.name = "Forge_%s" % item_id
	button.pressed.connect(_on_forge_pressed.bind(entry, button))
	card.add_action(button)
	return card


## One mark for each level, lit up to the current one.
func _tier_marks(tier: int) -> HBoxContainer:
	var marks := HBoxContainer.new()
	marks.add_theme_constant_override("separation", 4)
	for level in int(ApiClient.forge_rules.get("maxTier", 5)):
		var mark := ColorRect.new()
		mark.custom_minimum_size = Vector2(16, 8)
		mark.color = PixelUI.GOLD if level < tier else Color("#1A1512")
		marks.add_child(mark)
	return marks


func _chance_label(chance: int) -> Label:
	var color := IconCard.GOOD if chance >= 85 else (PixelUI.GOLD if chance >= 60 else IconCard.BAD)
	var label := PixelUI.make_label("%d%%" % chance, 16, color, false)
	label.name = "Chance"
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


## "Ataque 11 → 12", for each number the forge raises.
static func next_level_text(item_id: String, tier: int) -> String:
	var parts: Array[String] = []
	for stat: Array in [["attack", "Ataque"], ["defense", "Defesa"], ["armor", "Armadura"]]:
		var base := int(ItemDatabase.get_item(item_id).get(stat[0], 0))
		if base > 0:
			parts.append("%s %d → %d" % [stat[1], base + ApiClient.forge_bonus_at(tier, base), base + ApiClient.forge_bonus_at(tier + 1, base)])
	return "\n".join(parts)


func _on_forge_pressed(entry: Dictionary, button: Button) -> void:
	_request(button, ApiClient.forge_item.bind(str(entry["id"])), _forge_result_text.bind(entry))


func _forge_result_text(data: Dictionary, entry: Dictionary) -> String:
	var text := "A forja deu certo: %s agora é +%d." if bool(data.get("success", false)) else "A forja falhou, e %s continua +%d."
	return text % [entry["name"], int(data.get("tier", entry["tier"]))]
