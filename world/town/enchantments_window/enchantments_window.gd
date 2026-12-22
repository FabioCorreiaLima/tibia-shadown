class_name EnchantmentsWindow
extends ServiceWindow
## Enchantments window: bonuses for the worn weapon or armor that last
## some uses. Each slot holds one, and is empty when its uses end.

const STAGE_EFFECTS := {
	"move_speed": "+%d%% de velocidade nas fases",
	"cooldown": "Magias recarregam %d%% mais rápido nas fases",
	"spell_area": "+%d%% de área das magias nas fases",
}
const SLOT_NAMES := {"weapon": "Arma", "body": "Armadura"}


static func enchantment_effect_text(rule: Dictionary) -> String:
	if int(rule.get("damagePercent", 0)) > 0:
		return "+%d%% de dano" % int(rule["damagePercent"])
	if int(rule.get("defense", 0)) > 0:
		return "+%d de defesa" % int(rule["defense"])
	if int(rule.get("maxHealth", 0)) > 0:
		return "+%d de vida máxima" % int(rule["maxHealth"])
	var stage: Dictionary = rule.get("stageBonus", {})
	if stage.has("health_regen"):
		return "Recupera %d de vida por segundo nas fases" % int(stage["health_regen"])
	for bonus: String in stage:
		if STAGE_EFFECTS.has(bonus):
			return STAGE_EFFECTS[bonus] % roundi(float(stage[bonus]) * 100.0)
	return ""


func open_enchantments() -> void:
	_open_service("Enchant", "Encantamentos", "Maga Selene encanta a arma ou a armadura que você veste",
		"Dura %d usos: cada caçada ou invasão com o item vestido gasta 1. Renovar enche de novo." % _most_uses())
	if _kinds().is_empty():
		_show_only(_list, LOADING_TEXT)
		await ApiClient.refresh_enchantments()
		_refresh()


func _most_uses() -> int:
	return int(ApiClient.enchantment_rules.get("uses", 40))


func _kinds() -> Dictionary:
	var kinds: Variant = ApiClient.enchantment_rules.get("kinds", {})
	return kinds if kinds is Dictionary else {}


func _fill_list() -> void:
	var kinds := _kinds()
	if kinds.is_empty():
		_show_only(_list, "Não deu para ler os encantamentos. Feche e abra de novo.")
		return
	for slot: String in SLOT_NAMES:
		_list.add_child(_slot_card(slot))
	for slot: String in SLOT_NAMES:
		_list.add_child(PixelUI.make_label("Para a %s" % str(SLOT_NAMES[slot]).to_lower(), 16, PixelUI.GOLD, false))
		for kind: String in kinds:
			if str(kinds[kind].get("slot", "")) == slot:
				_list.add_child(_enchantment_card(kind, kinds[kind]))


## The worn weapon or armor and the enchantment it holds now.
func _slot_card(slot: String) -> IconCard:
	var worn := PlayerInventory.equipped(slot)
	var picture := ItemSlot.new(IconCard.PICTURE)
	picture.set_item(worn, 1, slot)
	picture.show_own_copy()
	var card := IconCard.new(picture, SLOT_NAMES[slot], PixelUI.LIGHT_TEXT)
	card.name = "EnchantSlot_%s" % slot
	picture.pressed.connect(func() -> void: ItemInfo.toggle(card, worn))
	var kind := enchantment_on(worn)
	if kind.is_empty():
		card.add_text("Encantamento: vazio")
		return card
	card.add_text(ApiClient.enchantment_title(kind), PixelUI.GOLD)
	card.add_uses(ApiClient.enchantment_uses_left(kind), _most_uses())
	card.add_side(PixelUI.make_icon(ArtIcons.texture(kind), 40.0))
	return card


## The running enchantment on this item; "" when none.
static func enchantment_on(item_id: String) -> String:
	for kind: String in ApiClient.enchantments:
		if not item_id.is_empty() and ApiClient.enchantment_item(kind) == item_id and ApiClient.enchantment_uses_left(kind) > 0:
			return kind
	return ""


static func uses_left_text(uses: int) -> String:
	return "falta 1 uso" if uses == 1 else "faltam %d usos" % uses


## What it does, the item it goes on, the materials and the price.
func _enchantment_card(kind: String, rule: Dictionary) -> IconCard:
	var left := ApiClient.enchantment_uses_left(kind)
	var card := IconCard.for_art(kind, str(rule.get("title", kind)))
	card.add_text(enchantment_effect_text(rule), IconCard.GOOD, 16)
	card.add_text(enchantment_item_text(rule, ApiClient.enchantment_item(kind) if left > 0 else ""))
	card.add_detail(_materials(card, rule))
	card.add_price("gold", int(rule.get("cost", 0)), PlayerInventory.gold())
	var button := PixelUI.make_button("Renovar" if left > 0 else "Encantar", Vector2.ZERO, true)
	button.name = "Enchant_%s" % kind
	button.pressed.connect(_on_enchant_pressed.bind(kind, rule, button))
	card.add_action(button)
	return card


## Each material with how many the bag has of what is needed; touching one
## opens its information under the card.
func _materials(card: IconCard, rule: Dictionary) -> HFlowContainer:
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 10)
	var needs: Dictionary = rule.get("materials", {})
	for key: String in needs:
		var has := PlayerInventory.count_free(key)
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		var slot := IconCard.item_slot(key, 1, 40.0)
		slot.pressed.connect(func() -> void: ItemInfo.toggle(card, key))
		box.add_child(slot)
		var count := PixelUI.make_label("%d/%d" % [has, int(needs[key])], 16, IconCard.GOOD if has >= int(needs[key]) else IconCard.BAD, false)
		count.autowrap_mode = TextServer.AUTOWRAP_OFF
		box.add_child(count)
		line.add_child(box)
	return line


func _on_enchant_pressed(kind: String, rule: Dictionary, button: Button) -> void:
	_request(button, ApiClient.enchant.bind(kind), func(_data: Dictionary) -> String:
		return "%s está ativo." % str(rule.get("title", kind)))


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
