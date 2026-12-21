class_name OutfitsWindow
extends RefCounted
## Outfit and enchantment windows: pick looks, buy outfits and timed enchantments.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _hub: Node


func _init(hub: Node) -> void:
	_hub = hub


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


# ---------------------------------------------------------------- outfits
## Outfits from the traveler Caio: each one is bought once with gems and can be
## worn again at any time. They only change the colors of the clothes.
func open_outfits() -> void:
	var modal: Dictionary = _hub.open_modal("Trajes", "Viajante Caio trouxe tecidos de todas as terras do portal", Vector2(560, 660))
	var body: VBoxContainer = modal["body"]
	var gems_label := PixelUI.make_label("", 15, PixelUI.GOLD, false)
	gems_label.name = "OutfitGems"
	body.add_child(gems_label)
	body.add_child(PixelUI.make_label("Os trajes só mudam a cor da roupa, na cidade e nas fases. Todos os jogadores online veem.", 13, PixelUI.MUTED_TEXT, true))
	var list := VBoxContainer.new()
	list.name = "OutfitList"
	list.add_theme_constant_override("separation", 8)
	body.add_child(list)
	var result_label := PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, true)
	result_label.name = "OutfitResult"
	body.add_child(result_label)
	var fill := func(_self: Callable) -> void:
		if not is_instance_valid(list):
			return
		gems_label.text = "Suas gemas: %d" % maxi(ApiClient.gems, 0)
		for child in list.get_children():
			child.queue_free()
		if ApiClient.outfit_catalog.is_empty():
			list.add_child(PixelUI.make_label("Entre com sua conta para ver os trajes.", 14, PixelUI.MUTED_TEXT, true))
			return
		var worn := Outfits.DEFAULT if ApiClient.worn_outfit.is_empty() else ApiClient.worn_outfit
		for entry in ApiClient.outfit_catalog:
			var key := str(entry.get("key", ""))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var swatch := ColorRect.new()
			swatch.custom_minimum_size = Vector2(28, 28)
			swatch.color = Color.html(str(entry.get("tint", "#ffffff"))) if float(entry.get("strength", 0.0)) > 0.0 else Color(0.55, 0.45, 0.35)
			swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(swatch)
			var label := PixelUI.make_label(outfit_row_text(entry, worn), 14, PixelUI.LIGHT_TEXT, true)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			if key != worn:
				var owned := ApiClient.owned_outfits.has(key)
				var btn := PixelUI.make_button("Vestir" if owned else "Comprar: %d gemas" % int(entry.get("priceGems", 0)), Vector2(190, 42), false)
				btn.name = "Outfit_%s" % key
				btn.pressed.connect(func() -> void:
					btn.disabled = true
					var answer: Dictionary
					if owned:
						answer = await ApiClient.wear_outfit(key)
					else:
						answer = await ApiClient.buy_outfit(key)
					if not is_instance_valid(result_label):
						return
					result_label.text = ("Você está com o %s." % str(entry.get("title", key))) if answer.ok else outfit_error_text(str(answer.get("code", "")))
					_self.call(_self)
				)
				row.add_child(btn)
			list.add_child(row)
	fill.call(fill)
	if ApiClient.has_active_player():
		await ApiClient.refresh_outfits()
		fill.call(fill)


## "Traje rubi: 25 gemas", "Traje rubi: seu", "Traje rubi: você está usando".
static func outfit_row_text(entry: Dictionary, worn: String) -> String:
	var key := str(entry.get("key", ""))
	var title := str(entry.get("title", key))
	if key == worn:
		return "%s: você está usando" % title
	if ApiClient.owned_outfits.has(key):
		return "%s: seu" % title
	return "%s: %d gemas" % [title, int(entry.get("priceGems", 0))]


static func outfit_error_text(code: String) -> String:
	match code:
		"NOT_ENOUGH_GEMS":
			return "Você não tem gemas suficientes para esse traje."
		"OUTFIT_OWNED":
			return "Esse traje já é seu."
		"OUTFIT_NOT_OWNED":
			return "Compre esse traje antes de vestir."
	return "Não deu para trocar de traje agora. Tente de novo em instantes."


func open_enchantments(shell: Dictionary) -> void:
	shell["close"].call()
	var modal: Dictionary = _hub.open_modal("Encantamentos", "Maga Selene encanta a arma ou a armadura que você veste", Vector2(560, 660))
	var body: VBoxContainer = modal["body"]
	var gems_label := PixelUI.make_label("", 15, PixelUI.GOLD, false)
	gems_label.name = "EnchantGold"
	body.add_child(gems_label)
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
