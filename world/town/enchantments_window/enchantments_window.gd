class_name EnchantmentsWindow
extends TownWindow
## Enchantments window: timed bonuses for the worn weapon or armor.

## The parts of the open window that change.
var _balance: Label
var _list: VBoxContainer
var _result: Label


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
	var hours := int(ApiClient.enchantment_rules.get("durationHours", 6))
	var most := int(ApiClient.enchantment_rules.get("maxHours", 12))
	var modal: Dictionary = _hub.open_modal("Encantamentos", "Maga Selene encanta a arma ou a armadura que você veste", Vector2(560, 660))
	var body: VBoxContainer = modal["body"]
	_balance = PixelUI.make_label("", 15, PixelUI.GOLD, false)
	_balance.name = "EnchantGold"
	body.add_child(PixelUI.with_icon("gold", _balance))
	body.add_child(PixelUI.make_label("Cada encantamento dura %d horas, contando mesmo com o jogo fechado. Renovar soma mais %d horas, até %d no total." % [hours, hours, most], 13, PixelUI.MUTED_TEXT, true))
	_list = _add_list(body, "EnchantList")
	_result = PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, true)
	_result.name = "EnchantResult"
	body.add_child(_result)
	_refresh()


func _refresh() -> void:
	_balance.text = "Seu ouro: %d" % PlayerInventory.gold()
	_clear(_list)
	var rules: Variant = ApiClient.enchantment_rules.get("kinds", {})
	var kinds: Dictionary = rules if rules is Dictionary else {}
	if kinds.is_empty():
		_list.add_child(PixelUI.make_label("Entre com sua conta para ver os encantamentos.", 14, PixelUI.MUTED_TEXT, true))
		return
	for kind in kinds:
		_list.add_child(_make_row(_enchantment_text(str(kind), kinds[kind]), 14, _enchantment_button(str(kind), kinds[kind])))


## Effect and time left, the item it goes on and the materials, one per line.
func _enchantment_text(kind: String, rule: Dictionary) -> String:
	var left := ApiClient.enchantment_seconds_left(kind)
	var text := "%s: %s" % [str(rule.get("title", kind)), enchantment_effect_text(rule)]
	if left > 0:
		text += " (falta %s)" % time_left_text(left)
	text += "\n" + enchantment_item_text(rule, ApiClient.enchantment_item(kind) if left > 0 else "")
	var needs := enchantment_materials_text(rule)
	return text if needs.is_empty() else text + "\n" + needs


func _enchantment_button(kind: String, rule: Dictionary) -> Button:
	var running := ApiClient.enchantment_seconds_left(kind) > 0
	var button := PixelUI.make_button("%s: %d ouro" % ["Renovar" if running else "Encantar", int(rule.get("cost", 0))], Vector2(190, 42), false)
	button.name = "Enchant_%s" % kind
	PixelUI.add_price_icon(button, "gold")
	button.pressed.connect(_on_enchant_pressed.bind(kind, rule, button))
	return button


func _on_enchant_pressed(kind: String, rule: Dictionary, button: Button) -> void:
	button.disabled = true
	var answer: Dictionary = await ApiClient.enchant(kind)
	if not is_instance_valid(_result):
		return
	_result.text = "%s está ativo." % str(rule.get("title", kind)) if answer.ok else enchantment_error_text(str(answer.get("code", "")))
	_refresh()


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
