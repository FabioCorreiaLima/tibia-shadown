class_name BestiaryWindow
extends RefCounted
## Bestiary window and the daily reward claim.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _hub: Node


func _init(hub: Node) -> void:
	_hub = hub


func open_bestiary(shell: Dictionary) -> void:
	shell["close"].call()
	var book: Dictionary = _hub.open_modal("Chefões", "O que o Caçador Davi já enfrentou", Vector2(620, 820))
	var body: VBoxContainer = book["body"]
	var scroll := ScrollContainer.new()
	scroll.name = "BestiaryList"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for boss in BossRegistry.all():
		list.add_child(_boss_card(boss))


func _boss_card(boss: BossData) -> Control:
	var panel := PanelContainer.new()
	panel.name = "Boss_%s" % boss.enemy_id
	panel.add_theme_stylebox_override("panel", FantasySkin.card_style(false))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var face := TextureRect.new()
	face.texture = boss.portrait
	if face.texture == null and boss.sprite_frames != null:
		for anim in ["idle", "idledown"]:
			if boss.sprite_frames.has_animation(anim):
				face.texture = boss.sprite_frames.get_frame_texture(anim, 0)
				break
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2(96, 96)
	row.add_child(face)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	row.add_child(text)
	text.add_child(PixelUI.make_label(boss.display_name, 18, PixelUI.GOLD, true))
	text.add_child(PixelUI.make_label(boss.title, 13, PixelUI.MUTED_TEXT, true))
	var facts := "Onde: %s\nVida: %d   Fases: %d" % [BossRegistry.stage_title(boss.stage_id), int(boss.max_health), boss.phases.size()]
	text.add_child(PixelUI.make_label(facts, 14, PixelUI.LIGHT_TEXT, true))
	if not boss.lore.is_empty():
		text.add_child(PixelUI.make_label(boss.lore, 13, PixelUI.MUTED_TEXT, true))
	return panel


func claim_daily(shell: Dictionary) -> void:
	var gained: int = await PlayerInventory.claim_daily()
	if not is_instance_valid(shell["layer"]):
		return
	if gained > 0:
		PixelUI.show_toast(shell["layer"], "Você recebeu %d de ouro. Volte amanhã!" % gained, PixelUI.GREEN)
	else:
		PixelUI.show_toast(shell["layer"], "Você já pegou a recompensa de hoje.", PixelUI.MUTED_TEXT)
