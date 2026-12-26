class_name HuntGains
extends VBoxContainer
## What the server paid for a hunt: experience, gold and items as one
## grid of pictures with the amount on each. Touching an item explains it.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SLOT := 58.0


func _init() -> void:
	name = "HuntGains"
	add_theme_constant_override("separation", 6)


## How the recording is going, in place of the gains.
func say(text: String) -> void:
	PixelUI.clear(self)
	_add_line(text)


## `result` is the online world's stage_recorded message.
func show_result(result: Dictionary) -> void:
	PixelUI.clear(self)
	add_child(PixelUI.make_label("Ganhos", 16, PixelUI.GOLD, true))
	var grid := HFlowContainer.new()
	grid.name = "Grid"
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	add_child(grid)
	_add_counter(grid, "experience", int(result.get("experienceGained", 0)), "Experiência")
	_add_counter(grid, "gold", int(result.get("goldGained", 0)), "Ouro")
	_add_counter(grid, "training", _training(result.get("training")), "Pontos de treino")
	var loot: Variant = result.get("loot")
	var items := _known(loot if loot is Array else [])
	for entry in items:
		_add_item(grid, entry)
	if int(result.get("levelsGained", 0)) > 0:
		add_child(PixelUI.make_label("Você subiu para o nível %d!" % int(result.get("level", 1)), 16, PixelUI.GOLD, true))
	var lost := int(result.get("lootLost", 0))
	if lost > 0:
		_add_line("1 item ficou para trás: a mochila encheu." if lost == 1 else "%d itens ficaram para trás: a mochila encheu." % lost)
	elif items.is_empty():
		_add_line("Nenhum item caiu desta vez.")
	for line in sold_lines(result.get("sold")):
		_add_line(line)
	for step: Dictionary in result.get("bestiary", []):
		add_child(PixelUI.make_label("Bestiário: %d de %s! Pegue o prêmio com o Caçador Davi." % [int(step["kills"]), step["name"]], 15, PixelUI.GOLD, true))
	for line in GearNews.lines(result.get("gear")):
		add_child(PixelUI.make_label(line, 15, PixelUI.GOLD, true))


static func _training(raw: Variant) -> int:
	return int(raw.get("gained", 0)) if raw is Dictionary else 0


## What the item filter sold in the hunt; none when it sold nothing.
static func sold_lines(sold: Variant) -> Array[String]:
	if not sold is Dictionary or int(sold.get("items", 0)) <= 0:
		return []
	return ["Seu filtro vendeu %s por %d de ouro." % [PixelUI.count_text(int(sold["items"]), "item", "itens"), int(sold["gold"])]]


## The items this version of the game knows, equipment first.
static func _known(loot: Array) -> Array:
	var items := loot.filter(func(entry: Variant) -> bool: return entry is Dictionary and ItemDatabase.has(str(entry.get("id", ""))))
	return items.filter(_is_equipment) + items.filter(func(entry: Dictionary) -> bool: return not _is_equipment(entry))


static func _is_equipment(entry: Dictionary) -> bool:
	return str(ItemDatabase.get_item(str(entry["id"])).get("type", "")) != "material"


func _add_item(grid: Control, entry: Dictionary) -> void:
	var item_id := str(entry["id"])
	var quality: Dictionary = ItemQuality.of(entry)
	var slot := IconCard.item_slot(item_id, int(entry.get("qty", 1)), SLOT, quality)
	slot.pressed.connect(func() -> void: ItemInfo.toggle(slot, item_id, "", quality, grid))
	grid.add_child(slot)


## Experience and money, in a slot like the items'.
func _add_counter(grid: Control, picture: String, amount: int, title: String) -> void:
	if amount <= 0:
		return
	var slot := Panel.new()
	slot.name = "Gain_%s" % picture
	slot.custom_minimum_size = Vector2(SLOT, SLOT)
	slot.tooltip_text = title
	slot.add_theme_stylebox_override("panel", FantasySkin.field_style())
	var icon := PixelUI.make_icon(ArtIcons.texture(picture), SLOT - 20.0)
	icon.position = Vector2(10, 10)
	icon.size = Vector2.ONE * (SLOT - 20.0)
	slot.add_child(icon)
	var label := HudParts.centered_over(slot, HudParts.outlined_label(14, Color.WHITE))
	label.name = "Amount"
	label.text = str(amount)
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	grid.add_child(slot)


func _add_line(text: String) -> void:
	add_child(PixelUI.make_label(text, 14, PixelUI.MUTED_TEXT, true))
