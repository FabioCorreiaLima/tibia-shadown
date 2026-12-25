class_name StageInfoWindow
extends TownWindow
## What to expect from a stage before entering it: its picture, how long it
## lasts and pays, its monsters and boss, and every item each of them can drop.
## Pay and drops come from the server; touching a picture explains it.

const PREVIEW_HEIGHT := 150.0
const CREATURE_SIZE := Vector2(104, 116)
const CREATURE_ART := 58.0
const SLOT_SIZE := 58.0
## Smaller, so four fit beside a monster.
const MONSTER_SLOT_SIZE := 46.0
const KILLS_SHOWN := 100
const HINT := "Toque em um monstro ou item para ver os detalhes."

var _hint: Label


func open_stage_info(stage: Dictionary) -> void:
	var stage_id := str(stage["id"])
	var shell: Dictionary = _hub.open_modal(str(stage["title"]), "Nível %d ou mais" % int(stage.get("level", 1)), Vector2(560, 820))
	var body: VBoxContainer = shell["body"]
	var list := _add_list(body, "StageInfo")
	_hint = PixelUI.make_label(HINT, 13, PixelUI.LIGHT_TEXT, true)
	_hint.name = "Hint"
	_hint.custom_minimum_size.y = 38
	body.add_child(_hint)

	list.add_child(make_preview(stage_id))
	var loading := PixelUI.make_label("Carregando as informações...", 14, PixelUI.MUTED_TEXT, true)
	list.add_child(loading)
	var result: Dictionary = await ApiClient.stages.info(stage_id)
	# The player may have closed the window while the server answered.
	if not is_instance_valid(list):
		return
	loading.queue_free()
	var info: Dictionary = result.data if result.ok and result.data is Dictionary else {}
	if info.is_empty():
		list.add_child(PixelUI.make_label("O servidor não respondeu. Feche e abra de novo para ver os ganhos.", 14, PixelUI.GOLD, true))
	fill(list, stage, info)


## Builds the sections. Without the server's answer only the creatures show.
func fill(list: VBoxContainer, stage: Dictionary, info: Dictionary) -> void:
	var stage_id := str(stage["id"])
	var loot: Dictionary = info["loot"] if info.get("loot") is Dictionary else {}
	var monster_loot: Dictionary = loot.get("monsters", {})
	var boss_loot: Dictionary = loot.get("boss", {})
	if not info.is_empty():
		_add_facts(list, info)

	_add_monsters(list, stage_id, monster_loot)

	var boss := BossRegistry.for_stage(stage)
	if boss != null:
		_add_title(list, "Chefe")
		_flow(list, "Boss").add_child(_creature(boss.display_name, StageCreatures.picture(boss.sprite_frames),
			"%s: vida %d. %s %s" % [boss.display_name, roundi(boss.max_health), _resistance_text(boss.resistances), _boss_drop_text(boss_loot)],
			boss.sprite_tint, boss.resistances))
	if not boss_loot.is_empty():
		_add_title(list, "Possíveis ganhos (chefe)")
		_add_rarities(list, boss_loot)
		_add_items(_flow(list, "BossLoot"), boss_loot.get("items", []), SLOT_SIZE, boss_loot)


## One row per monster: its picture and, beside it, what it can drop here.
func _add_monsters(list: VBoxContainer, stage_id: String, loot: Dictionary) -> void:
	_add_title(list, "Monstros e o que cada um solta")
	if not loot.is_empty():
		list.add_child(PixelUI.make_label(_monster_drop_text(loot), 13, PixelUI.MUTED_TEXT, true))
		_add_rarities(list, loot)
	var items_of: Dictionary = {}
	for creature in loot.get("creatures", []):
		items_of[str(creature.get("key", ""))] = creature.get("items", [])
	var rows := VBoxContainer.new()
	rows.name = "Monsters"
	rows.add_theme_constant_override("separation", 6)
	list.add_child(rows)
	for monster in StageCreatures.monsters(stage_id):
		var row := HBoxContainer.new()
		row.name = "Monster_%s" % monster["id"]
		row.add_theme_constant_override("separation", 8)
		rows.add_child(row)
		var tile := _creature(monster["name"], monster["picture"], "%s: vida %d. %s" % [monster["name"], roundi(monster["health"]), _nature_text(monster["nature"])],
			Color.WHITE, EnemyNature.KINDS[monster["nature"]]["resistances"])
		tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(tile)
		_add_items(_flow(row, "Items", FlowContainer.ALIGNMENT_BEGIN), items_of.get(monster["id"], []), MONSTER_SLOT_SIZE)


## The stage's picture, cut to a strip. The portal cards use it too.
static func make_preview(stage_id: String) -> TextureRect:
	var picture := TextureRect.new()
	picture.name = "Preview"
	picture.texture = StageRegistry.preview(stage_id)
	picture.custom_minimum_size = Vector2(0, PREVIEW_HEIGHT)
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return picture


func _add_facts(list: VBoxContainer, info: Dictionary) -> void:
	_add_title(list, "Informações")
	var seconds := int(info.get("huntSeconds", 0))
	_add_fact(list, "Tempo até o chefe", "%02d:%02d" % [seconds / 60, seconds % 60])
	_add_fact(list, "Experiência (%d monstros)" % KILLS_SHOWN, str(roundi(float(info.get("experiencePerKill", 0)) * KILLS_SHOWN)))
	_add_fact(list, "Ouro (%d monstros)" % KILLS_SHOWN, str(roundi(float(info.get("goldPerKill", 0)) * KILLS_SHOWN)), "gold")
	_add_fact(list, "Gemas ao vencer", "%d (+%d na primeira vez)" % [int(info.get("clearGems", 0)), int(info.get("firstClearGems", 0))], "gem")


func _add_fact(list: VBoxContainer, what: String, value: String, icon: String = "") -> void:
	var row := HBoxContainer.new()
	list.add_child(row)
	var left := PixelUI.make_label(what, 14, PixelUI.LIGHT_TEXT, false)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var right := PixelUI.make_label(value, 14, PixelUI.GOLD, false)
	right.autowrap_mode = TextServer.AUTOWRAP_OFF
	var value_cell: Control = right
	if not icon.is_empty():
		value_cell = PixelUI.with_icon(icon, right)
	row.add_child(value_cell)


func _add_title(list: VBoxContainer, text: String) -> void:
	list.add_child(PixelUI.make_label(text, 17, PixelUI.GOLD, false))


func _flow(list: Container, node_name: String, alignment: FlowContainer.AlignmentMode = FlowContainer.ALIGNMENT_CENTER) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.name = node_name
	flow.alignment = alignment
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	list.add_child(flow)
	return flow


func _creature(creature_name: String, picture: Texture2D, details: String, tint: Color, resistances: Dictionary) -> Button:
	var btn := _touchable(CREATURE_SIZE, details)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(column)
	var art := PixelUI.make_icon(picture, CREATURE_ART)
	art.modulate = tint
	column.add_child(art)
	var label := PixelUI.make_label(creature_name, 11, PixelUI.LIGHT_TEXT, true)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(label)
	var weak := PixelUI.make_label("Fraco: %s" % Elements.names_in(resistances, true), 11, PixelUI.GOLD, true)
	weak.name = "Weak"
	weak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(weak)
	return btn


## The chance of each rarity for the weapons and armor that fall, in its color.
func _add_rarities(list: VBoxContainer, loot: Dictionary) -> void:
	var odds: Variant = loot.get("rarities")
	if not odds is Dictionary:
		return
	list.add_child(PixelUI.make_label("Cada arma e armadura cai com uma raridade sorteada:", 13, PixelUI.LIGHT_TEXT, true))
	var flow := _flow(list, "Rarities")
	for rarity: String in ItemDatabase.RARITIES:
		var text := "%s %s%%" % [ItemDatabase.rarity_name(rarity), _percent(float(odds.get(rarity, 0.0)))]
		var label := PixelUI.make_label(text, 14, ItemDatabase.rarity_color(rarity), false)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		flow.add_child(label)


## A grid of item slots, the rarest first. A boss adds the materials it
## always leaves and the key of a chest.
func _add_items(flow: HFlowContainer, items: Array, slot: float, boss_loot: Dictionary = {}) -> void:
	for item_id in boss_loot.get("materials", []):
		_add_item(flow, slot, str(item_id), "sempre cai, de %d a %d" % [int(boss_loot.get("materialMin", 1)), int(boss_loot.get("materialMax", 1))])
	if boss_loot.get("key") is Dictionary:
		_add_item(flow, slot, str(boss_loot["key"]["id"]), "%s%% de chance ao vencer, mais com o perigo; abre um baú com a Banqueira Odete" % _percent(float(boss_loot["key"]["chance"])))
	for entry in items:
		_add_item(flow, slot, str(entry["id"]), "%s%% de cada item que ele solta" % _percent(float(entry["chance"])))


func _add_item(flow: HFlowContainer, slot: float, item_id: String, chance: String) -> void:
	if not ItemDatabase.has(item_id):
		return
	var item := ItemDatabase.get_item(item_id)
	var btn := _touchable(Vector2.ONE * slot, "%s (%s, nível %d): %s." % [
		item.get("name", item_id), ItemDatabase.type_name(item_id),
		maxi(1, int(item.get("level", 1))), chance])
	btn.name = "Item_%s" % item_id
	var art := PixelUI.make_icon(ItemDatabase.icon(item_id), slot - 16.0)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	btn.add_child(art)
	flow.add_child(btn)


## A dark tile that writes its details in the line at the foot of the window.
func _touchable(tile_size: Vector2, details: String, border: Color = Color("#5A4634")) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = tile_size
	btn.tooltip_text = details
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#241A1C") if state == "normal" else Color("#3A2A2A")
		style.border_color = border
		style.set_border_width_all(2)
		style.set_corner_radius_all(4)
		btn.add_theme_stylebox_override(state, style)
	btn.pressed.connect(func() -> void:
		if is_instance_valid(_hint):
			_hint.text = HINT if _hint.text == details else details
	)
	return btn


func _nature_text(nature: StringName) -> String:
	var kind: Dictionary = EnemyNature.KINDS[nature]
	return "Ataca com %s. %s" % [Elements.NAMES[kind["attack"]], _resistance_text(kind["resistances"])]


func _resistance_text(resistances: Dictionary) -> String:
	var strong := Elements.names_in(resistances, false)
	return "%sFraco contra %s." % ["" if strong.is_empty() else "Resiste a %s. " % strong, Elements.names_in(resistances, true)]


func _monster_drop_text(loot: Dictionary) -> String:
	if loot.is_empty():
		return ""
	return "Cai um item a cada %d a %d monstros derrotados, até %d por caçada." % [
		int(loot.get("killsPerDropMin", 0)), int(loot.get("killsPerDropMax", 0)), int(loot.get("maxDrops", 0))]


func _boss_drop_text(loot: Dictionary) -> String:
	return "" if loot.is_empty() else "Solta %d itens da lista do chefe e os materiais da fase. Quanto maior o perigo, maior a chance dos itens melhores." % int(loot.get("count", 0))


## 0.0345 -> "3,5"; small chances keep two digits so none reads as zero.
static func _percent(chance: float) -> String:
	var share := chance * 100.0
	return (("%.1f" if share >= 1.0 else "%.2f") % share).replace(".", ",")
