class_name BestiaryWindow
extends TownWindow
## Bestiary window: every boss, where it lives and its story.


func open_bestiary() -> void:
	var book: Dictionary = _hub.open_modal("Chefões", "O que o Caçador Davi já enfrentou", Vector2(620, 820))
	var body: VBoxContainer = book["body"]
	var list := _add_list(body, "BestiaryList", 10)
	for boss in BossRegistry.all():
		list.add_child(_boss_card(boss))


func _boss_card(boss: BossData) -> Control:
	var panel := PanelContainer.new()
	panel.name = "Boss_%s" % boss.enemy_id
	panel.add_theme_stylebox_override("panel", FantasySkin.card_style(false))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var face := PixelUI.make_icon(boss.portrait, 96.0)
	if face.texture == null and boss.sprite_frames != null:
		for anim in ["idle", "idledown"]:
			if boss.sprite_frames.has_animation(anim):
				face.texture = boss.sprite_frames.get_frame_texture(anim, 0)
				break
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
