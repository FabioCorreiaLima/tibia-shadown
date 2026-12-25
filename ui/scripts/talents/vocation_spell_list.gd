class_name VocationSpellList
extends GridContainer
## Every spell of the character's vocation, with its level, its mana and
## whether it is already unlocked.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("h_separation", 8)
	add_theme_constant_override("v_separation", 6)


func fill(vocation: VocationData, unlocked_names: Array) -> void:
	for spell in vocation.spells:
		if spell != null:
			add_child(_build_card(spell, spell.unlocked_by_default or unlocked_names.has(spell.spell_name)))


func _build_card(spell: SpellData, unlocked: bool) -> PanelContainer:
	var card := PixelUI.make_panel(PixelUI.PEACH_CARD if unlocked else PixelUI.PEACH_CARD_ALT, Vector2.ZERO, Color("#A8843E"))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	if spell.icon != null:
		var icon: TextureRect = PixelUI.make_icon(spell.icon, 32)
		if not unlocked:
			icon.modulate = Color(0.55, 0.55, 0.55, 0.85)
		row.add_child(icon)
	var title := PixelUI.make_label(spell.display_name, 14, PixelUI.INK, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	_add_note(row, "Nv.%d" % spell.level_required, PixelUI.MUTED_TEXT)
	if spell.mana_cost > 0.0:
		_add_note(row, "%d de mana" % int(spell.mana_cost), Color("#8FD3F0"))
	if spell.is_supreme():
		_add_note(row, "Suprema", PixelUI.GOLD)
	_add_note(row, "Liberada" if unlocked else "Bloq.", Color("#8EE08A") if unlocked else PixelUI.RED)
	return card


func _add_note(row: HBoxContainer, text: String, color: Color) -> void:
	var label := PixelUI.make_label(text, 12, color, false)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(label)
