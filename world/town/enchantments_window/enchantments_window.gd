class_name EnchantmentsWindow
extends TownWindow
## Enchantments window: timed bonuses for the worn weapon or armor.


## "2 h 05 min" for a time left in seconds.
static func time_left_text(seconds: int) -> String:
	var hours := seconds / 3600
	var minutes := (seconds % 3600) / 60
	return "%d h %02d min" % [hours, minutes] if hours > 0 else "%d min" % maxi(1, minutes)


static func enchantment_effect_text(rule: Dictionary) -> String:
	if int(rule.get("damagePercent", 0)) > 0:
		return "+%d%% de dano" % int(rule["damagePercent"])
	if int(rule.get("defense", 0)) > 0:
		return "+%d de defesa" % int(rule["defense"])
	if int(rule.get("maxHealth", 0)) > 0:
		return "+%d de vida máxima" % int(rule["maxHealth"])
	return ""


func open_enchantments() -> void:
	var modal: Dictionary = _hub.open_modal("Encantamentos", "Maga Selene encanta a arma ou a armadura que você veste", Vector2(560, 660))
	var body: VBoxContainer = modal["body"]
	var gems_label := PixelUI.make_label("", 15, PixelUI.GOLD, false)
	gems_label.name = "EnchantGold"
	body.add_child(PixelUI.with_icon("gold", gems_label))
	var hours := int(ApiClient.enchantment_rules.get("durationHours", 6))
	body.add_child(PixelUI.make_label("Cada encantamento dura %d horas, contando mesmo com o jogo fechado. Renovar soma mais %d horas, até %d no total." % [hours, hours, int(ApiClient.enchantment_rules.get("maxHours", 12))], 13, PixelUI.MUTED_TEXT, true))
	var list := VBoxContainer.new()
	list.name = "EnchantList"
	list.add_theme_constant_override("separation", 8)
	body.add_child(list)
	var result_label := PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, true)
	result_label.name = "EnchantResult"
	body.add_child(result_label)
	var fill := func(_self: Callable) -> void:
		gems_label.text = "Seu ouro: %d" % PlayerInventory.gold()
		for child in list.get_children():
			child.queue_free()
		var kinds: Dictionary = ApiClient.enchantment_rules.get("kinds", {}) if ApiClient.enchantment_rules.get("kinds") is Dictionary else {}
		if kinds.is_empty():
			list.add_child(PixelUI.make_label("Entre com sua conta para ver os encantamentos.", 14, PixelUI.MUTED_TEXT, true))
			return
		for kind in kinds:
			var rule: Dictionary = kinds[kind]
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var left := ApiClient.enchantment_seconds_left(str(kind))
			var text := "%s: %s" % [str(rule.get("title", kind)), enchantment_effect_text(rule)]
			if left > 0:
				text += " (falta %s)" % time_left_text(left)
			text += "\n" + enchantment_item_text(rule, ApiClient.enchantment_item(str(kind)) if left > 0 else "")
			var needs := enchantment_materials_text(rule)
			if not needs.is_empty():
				text += "\n" + needs
			var label := PixelUI.make_label(text, 14, PixelUI.LIGHT_TEXT, true)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			var btn := PixelUI.make_button("%s: %d ouro" % ["Renovar" if left > 0 else "Encantar", int(rule.get("cost", 0))], Vector2(190, 42), false)
			btn.name = "Enchant_%s" % kind
			btn.pressed.connect(func() -> void:
				btn.disabled = true
				var answer: Dictionary = await ApiClient.enchant(str(kind))
				if not is_instance_valid(result_label):
					return
				if answer.ok:
					result_label.text = "%s está ativo." % str(rule.get("title", kind))
				else:
					result_label.text = enchantment_error_text(str(answer.get("code", "")))
				_self.call(_self)
			)
			row.add_child(btn)
			list.add_child(row)
	fill.call(fill)


## Which item the enchantment goes on: the one worn in its slot.
static func enchantment_item_text(rule: Dictionary, enchanted: String) -> String:
	var slot := str(rule.get("slot", ""))
	var worn := PlayerInventory.equipped(slot)
	var place := "na arma" if slot == "weapon" else "na armadura"
	if worn.is_empty():
		return "Vai %s: vista uma primeiro." % place
	var worn_name := str(ItemDatabase.get_item(worn).get("name", worn))
	if not enchanted.is_empty() and enchanted != worn:
		return "Está em %s, que você não veste agora. Encantar passa para %s." % [str(ItemDatabase.get_item(enchanted).get("name", enchanted)), worn_name]
	return "Vai %s: %s." % [place, worn_name]


## "Materiais: Cristal Flamejante 3/5, Marfim Afiado 4/3", counting what is in the bag.
static func enchantment_materials_text(rule: Dictionary) -> String:
	var needs: Variant = rule.get("materials", {})
	if not (needs is Dictionary) or (needs as Dictionary).is_empty():
		return ""
	var parts: Array[String] = []
	for key in needs:
		parts.append("%s %d/%d" % [str(ItemDatabase.get_item(str(key)).get("name", key)), PlayerInventory.count_of(str(key)), int(needs[key])])
	return "Materiais: " + ", ".join(parts)


static func enchantment_error_text(code: String) -> String:
	match code:
		"NOT_ENOUGH_GOLD":
			return "Você não tem ouro suficiente para esse encantamento."
		"NO_ITEM_IN_SLOT":
			return "Vista a arma ou a armadura que vai receber o encantamento."
		"MISSING_MATERIALS":
			return "Faltam materiais. Eles caem nas caçadas de cada fase."
		"ENCHANTMENT_FULL":
			return "Esse encantamento já está com o tempo máximo."
	return "Não deu para encantar agora. Tente de novo em instantes."
