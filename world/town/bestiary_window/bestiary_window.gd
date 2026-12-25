class_name BestiaryWindow
extends TownWindow
## Bestiary window: every boss, where it lives and its story.


func open_bestiary() -> void:
	var book: Dictionary = _hub.desk.open_modal("Chefões", "O que o Caçador Davi já enfrentou", Vector2(620, 820))
	var body: VBoxContainer = book["body"]
	var list := _add_list(body, "BestiaryList", 10)
	for boss in BossRegistry.all():
		list.add_child(_boss_card(boss))


func _boss_card(boss: BossData) -> IconCard:
	var face := PixelUI.make_icon(boss.portrait, 96.0)
	if face.texture == null and boss.sprite_frames != null:
		for anim in ["idle", "idledown"]:
			if boss.sprite_frames.has_animation(anim):
				face.texture = boss.sprite_frames.get_frame_texture(anim, 0)
				break
	var card := IconCard.new(face, boss.display_name, PixelUI.GOLD)
	card.name = "Boss_%s" % boss.enemy_id
	card.add_text(boss.title)
	card.add_text("Onde: %s\nVida: %d   Fases: %d" % [BossRegistry.stage_title(boss.stage_id), int(boss.max_health), boss.phases.size()], PixelUI.LIGHT_TEXT)
	if not boss.lore.is_empty():
		card.add_text(boss.lore)
	return card
