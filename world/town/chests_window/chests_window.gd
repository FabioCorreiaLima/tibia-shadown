class_name ChestsWindow
extends ServiceWindow
## Chests the banker opens with the keys that bosses leave.

const COLORS := {"wood": Color("#C08A55"), "iron": Color("#9AA3AD"), "bronze": Color("#FF9650"),
	"silver": Color("#A9CBF5"), "gold": Color("#FFD22E"), "platinum": Color("#5FF0DC")}

## The chest being opened, over the window; null with none.
var _opening: ChestOpening


func open_chests() -> void:
	_open_service("Chests", "Baús", "Banqueira Odete guarda baús que só a chave certa abre",
		"Cada baú dá ouro, pó e um equipamento de qualquer vocação: o que você não usar, venda no mercado. As chaves caem dos chefes das fases.")
	_load(ApiClient.bank.refresh_chests, not ApiClient.bank.chest_rules.is_empty())


func _fill_list() -> void:
	var chests: Dictionary = ApiClient.bank.chest_rules.get("chests", {})
	if chests.is_empty():
		return
	var kinds := chests.keys()
	for i in kinds.size():
		var next_level := int(chests[kinds[i + 1]].get("fromStageLevel", 0)) if i + 1 < kinds.size() else 0
		_list.add_child(_chest_card(str(kinds[i]), chests[kinds[i]], next_level))


func _chest_card(kind: String, chest: Dictionary, next_level: int) -> IconCard:
	var color: Color = COLORS.get(kind, PixelUI.GOLD)
	var card := IconCard.for_art("chest_%s" % kind, str(chest.get("title", kind)), color)
	card.set_outline(color)
	card.name = "Chest_%s" % kind
	card.add_text("%s de ouro e %s de pó" % [_range(chest.get("gold", [])), _range(chest.get("dust", []))], IconCard.GOOD, 16)
	card.add_text("Itens de nível %s" % _range(chest.get("itemLevels", [])), color, 16)
	card.add_text(odds_text(chest.get("rarities", {})))
	card.add_text(source_text(int(chest.get("fromStageLevel", 1)), next_level, int(chest.get("keyChance", 0))))
	var key := str(chest.get("key", ""))
	card.add_foot(card.item_count(key, 1))
	var button := PixelUI.make_button("Abrir", Vector2.ZERO, true)
	button.name = "OpenChest_%s" % kind
	button.disabled = PlayerInventory.count_free(key) <= 0
	button.pressed.connect(_open.bind(button, kind, chest))
	card.add_action(button)
	return card


## The closed chest shows at once and opens when the server says what is inside.
func _open(button: Button, kind: String, chest: Dictionary) -> void:
	if _busy:
		return
	if not is_instance_valid(_opening):
		_opening = ChestOpening.new(kind, str(chest.get("title", kind)), COLORS.get(kind, PixelUI.GOLD))
		_opening.again_pressed.connect(_open.bind(kind, chest))
		_hub.add_child(_opening)
	else:
		_opening.shake()
	var found := {}
	await _request(button, ApiClient.bank.open_chest.bind(kind), func(data: Dictionary) -> String:
		found.merge(data.get("found", {}))
		return found_text(found))
	if not is_instance_valid(_opening):
		return
	if found.is_empty():
		# Refused: the window behind says why.
		_opening.queue_free()
	else:
		_opening.reveal(found, PlayerInventory.count_free(str(chest.get("key", ""))))


static func found_text(found: Dictionary) -> String:
	var item_id := str(found.get("item", ""))
	return "Você ganhou %s, %d de ouro e %d de pó." % [
		str(ItemDatabase.get_item(item_id).get("name", item_id)), int(found.get("gold", 0)), int(found.get("dust", 0))]


static func _range(limits: Array) -> String:
	return "%d a %d" % [int(limits[0]), int(limits[1])] if limits.size() == 2 else "?"


## "Item: Raro 55%, Épico 30%".
static func odds_text(rarities: Dictionary) -> String:
	var parts: Array[String] = []
	for rarity: String in rarities:
		parts.append("%s %d%%" % [str(ItemDatabase.RARITIES.get(rarity, {}).get("name", rarity)), int(rarities[rarity])])
	return "Item: " + ", ".join(parts)


## Which bosses leave the key; `next_level` is where the next chest's begin, 0 for the last one.
static func source_text(from_level: int, next_level: int, chance: int) -> String:
	var stages := "de nível %d ou mais" % from_level if next_level <= 0 else "até o nível %d" % (next_level - 1) if from_level <= 1 \
		else "do nível %d ao %d" % [from_level, next_level - 1]
	return "Chave: %d%% nos chefes das fases %s. O perigo aumenta a chance." % [chance, stages]
