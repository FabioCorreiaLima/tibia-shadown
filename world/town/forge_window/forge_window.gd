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
		list.append({"slot": slot, "id": item_id, "name": str(item.get("name", item_id)), "tier": ApiClient.forge.tier_of(item_id), "quality": PlayerInventory.equipped_quality(slot)})
	return list


func open_forge() -> void:
	_open_service("Forge", "Forja", "Ferreira Tália sobe o nível do que você veste",
		"Cada nível dá %d%% a mais. Se falhar, o item fica como estava, mas o ouro e o pó são gastos. No máximo, a raridade pode subir. Desmanche itens na mochila para ganhar pó." % _bonus_percent())
	_load(ApiClient.forge.refresh, not ApiClient.forge.rules.is_empty())


## What each level adds, by the server's rule.
func _bonus_percent() -> int:
	return roundi(float(ApiClient.forge.rules.get("bonusPerTier", 0.1)) * 100.0)


func _fill_list() -> void:
	if ApiClient.forge.rules.is_empty():
		return
	var candidates := forge_candidates()
	var dust := PixelUI.make_label("Seu pó: %d" % ApiClient.forge.dust, 15, PixelUI.GOLD, false)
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
	var quality: Dictionary = entry["quality"]
	var card := IconCard.for_item(item_id, 1, " +%d" % tier, quality)
	card.add_detail(_tier_marks(tier))
	var rules: Dictionary = ApiClient.forge.rules
	var costs: Array = rules.get("costs", [])
	var chances: Array = rules.get("chances", [])
	var dust: Array = rules.get("dust", [])
	if tier < mini(int(rules.get("maxTier", 0)), mini(costs.size(), mini(chances.size(), dust.size()))):
		_add_gain(card, entry)
		_add_offer(card, int(costs[tier]), int(dust[tier]), int(chances[tier]))
		_add_forge_button(card, "Forjar", "Forge_%s" % item_id, _on_forge_pressed.bind(entry))
		return card
	var next := ItemDatabase.next_rarity(ItemDatabase.rarity_of(quality))
	var prices: Dictionary = rules.get("rarityCosts", {})
	if not prices.has(next):
		card.add_text("Nível e raridade no máximo" if not prices.is_empty() else "Nível máximo", PixelUI.GOLD)
		return card
	card.add_text("Vira %s e continua +%d" % [ItemDatabase.rarity_name(next), tier], ItemDatabase.rarity_color(next))
	card.add_text(_rarity_gain_text(next), IconCard.GOOD)
	_add_offer(card, int(prices[next]["gold"]), int(prices[next]["dust"]), 100)
	_add_forge_button(card, "Subir raridade", "Raise_%s" % item_id, _on_raise_pressed.bind(entry))
	return card


## "A peça passa a ter de 10% a 20% a mais que o item comum".
static func _rarity_gain_text(rarity: String) -> String:
	var share: Array = ApiClient.forge.rules.get("rarityBonus", {}).get(rarity, [])
	return "A peça passa a ter de %d%% a %d%% a mais que uma comum" % share if share.size() == 2 else "A peça fica melhor"


## What the next level gives, in green only when a number really goes up.
func _add_gain(card: IconCard, entry: Dictionary) -> void:
	var item_id := str(entry["id"])
	var tier := int(entry["tier"]) + 1
	var grows := ["attack", "defense", "armor"].any(func(stat: String) -> bool:
		var base := int(ItemDatabase.get_item(item_id).get(stat, 0))
		return ApiClient.forge.bonus_at(tier, base) > ApiClient.forge.bonus(item_id, base))
	card.add_text(gain_text(item_id, tier, entry["quality"]), IconCard.GOOD if grows else PixelUI.MUTED_TEXT)


func _add_offer(card: IconCard, gold: int, dust: int, chance: int) -> void:
	card.add_price("gold", gold, PlayerInventory.gold())
	card.add_price("dust", dust, ApiClient.forge.dust)
	card.add_foot(_chance_label(chance))


func _add_forge_button(card: IconCard, text: String, node_name: String, on_press: Callable) -> void:
	var button := PixelUI.make_button(text, Vector2.ZERO, true)
	button.name = node_name
	button.pressed.connect(func() -> void: on_press.call(button))
	card.add_action(button)


## One mark for each level, lit up to the current one.
func _tier_marks(tier: int) -> HBoxContainer:
	var marks := HBoxContainer.new()
	marks.add_theme_constant_override("separation", 4)
	for level in int(ApiClient.forge.rules.get("maxTier", 0)):
		var mark := ColorRect.new()
		mark.custom_minimum_size = Vector2(12, 8)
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
static func gain_text(item_id: String, tier: int, quality: Dictionary) -> String:
	var parts: Array[String] = []
	for stat: Array in [["attack", "Ataque"], ["defense", "Defesa"], ["armor", "Armadura"]]:
		var base := int(ItemDatabase.get_item(item_id).get(stat[0], 0))
		if base > 0:
			var piece := base + ItemDatabase.quality_bonus(item_id, quality, stat[0])
			parts.append("%s %d → %d" % [stat[1], piece + ApiClient.forge.bonus(item_id, base), piece + ApiClient.forge.bonus_at(tier, base)])
	return "\n".join(parts)


func _on_forge_pressed(button: Button, entry: Dictionary) -> void:
	_request(button, ApiClient.forge.upgrade.bind(str(entry["id"])), _forge_result_text.bind(entry))


func _forge_result_text(data: Dictionary, entry: Dictionary) -> String:
	var text := "A forja deu certo: %s agora é +%d." if bool(data.get("success", false)) else "A forja falhou, e %s continua +%d."
	return text % [entry["name"], int(data.get("tier", entry["tier"]))]


func _on_raise_pressed(button: Button, entry: Dictionary) -> void:
	_request(button, ApiClient.forge.raise_rarity.bind(str(entry["id"])), func(data: Dictionary) -> String:
		return "%s agora é %s." % [entry["name"], ItemDatabase.rarity_name(ItemDatabase.rarity_of(data))])
