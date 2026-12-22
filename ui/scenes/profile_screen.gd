extends CanvasLayer
## The active character: vocation, level, attributes and worn equipment, and
## the way to the options and to the other characters.

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const OPTIONS_SCREEN := preload("res://ui/scenes/options_menu.tscn")
const CHARACTER_SELECT := "res://ui/scenes/CharacterSelectScreen.tscn"
## Level L needs L times this to reach L + 1 (the server's rule).
const EXPERIENCE_PER_LEVEL_STEP := 5

var _detail_holder: VBoxContainer


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(
		self,
		"Perfil do Personagem",
		back_pressed.emit,
		Vector2.INF
	)
	var body: VBoxContainer = shell["body"]

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)

	content.add_child(_identity_card())
	content.add_child(PixelUI.make_label("Atributos", 18, PixelUI.INK, false))
	content.add_child(_stats_card())
	content.add_child(PixelUI.make_label("Experiência", 18, PixelUI.INK, false))
	content.add_child(_experience_bar())
	content.add_child(PixelUI.make_label("Equipamento", 18, PixelUI.GOLD, false))
	content.add_child(_equipment_card())
	_detail_holder = VBoxContainer.new()
	content.add_child(_detail_holder)
	content.add_child(_actions_row())


func _class_id() -> String:
	return ClassManager.current_class.id


func _level() -> int:
	return int(SaveManager.get_class_stat(_class_id(), "level", 1))


## Portrait, vocation and level.
func _identity_card() -> PanelContainer:
	var vocation_name := ClassManager.current_vocation_data.display_name
	if vocation_name.is_empty():
		vocation_name = ClassManager.current_class.title
	var identity_card := PixelUI.make_panel(PixelUI.PEACH_CARD, Vector2(0, 0), Color("#A8843E"))

	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation", 12)
	identity_card.add_child(identity)
	identity.add_child(_avatar())

	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation", 3)
	details.add_child(PixelUI.make_label(vocation_name, 20, PixelUI.INK, false))
	details.add_child(PixelUI.make_label("Nível %d  •  %s" % [_level(), vocation_name], 14, PixelUI.MUTED_TEXT, false))
	identity.add_child(details)
	return identity_card


func _avatar() -> PanelContainer:
	var avatar_frame := PanelContainer.new()
	avatar_frame.custom_minimum_size = Vector2(72, 72)
	avatar_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	avatar_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color("#0E0C0A")
	frame_style.border_color = PixelUI.GOLD_LINE
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(6)
	avatar_frame.add_theme_stylebox_override("panel", frame_style)

	var avatar := TextureRect.new()
	avatar.custom_minimum_size = Vector2(60, 60)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	avatar.texture = ClassManager.current_class.portrait()
	avatar_frame.add_child(avatar)
	return avatar_frame


func _stats_card() -> PanelContainer:
	var vocation := ClassManager.current_vocation_data
	var stats_card := PixelUI.make_panel(PixelUI.PEACH_CARD, Vector2(0, 0), Color("#A8843E"))

	var stats_grid := GridContainer.new()
	stats_grid.columns = 2
	stats_grid.add_theme_constant_override("h_separation", 12)
	stats_grid.add_theme_constant_override("v_separation", 8)
	stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_card.add_child(stats_grid)

	# The save has what the server sent; before that, the vocation's own.
	for attribute in [
		["Vida máxima", "max_health", vocation.max_health, Color("#8EE08A")],
		["Mana máxima", "max_mana", vocation.max_mana, Color("#8FD3F0")],
		["Defesa", "defense", vocation.defense, Color("#E9C46A")],
		["Velocidade", "movement_speed", vocation.movement_speed, Color("#8EE08A")],
	]:
		_stats_grid_add(stats_grid, attribute[0], str(int(SaveManager.get_player_stat(attribute[1], attribute[2]))), attribute[3])
	return stats_card


## Experience inside the current level, as the server counts it.
func _experience_bar() -> ProgressBar:
	var xp_bar := ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 18)
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.max_value = _level() * EXPERIENCE_PER_LEVEL_STEP
	xp_bar.value = float(SaveManager.get_class_stat(_class_id(), "xp", 0))
	xp_bar.show_percentage = true
	PixelUI.style_progress_bar(xp_bar, PixelUI.GREEN)
	return xp_bar


func _equipment_card() -> PanelContainer:
	var equip_card := PixelUI.make_panel(PixelUI.PEACH_CARD, Vector2(0, 0), Color("#A8843E"))
	var equip_box := VBoxContainer.new()
	equip_box.add_theme_constant_override("separation", 8)
	equip_card.add_child(equip_box)

	var slots := HFlowContainer.new()
	slots.add_theme_constant_override("h_separation", 6)
	slots.add_theme_constant_override("v_separation", 6)
	equip_box.add_child(slots)
	for slot_name in ItemDatabase.SLOTS:
		var slot := ItemSlot.new(48.0)
		slot.set_item(PlayerInventory.equipped(slot_name), 1, slot_name)
		slot.pressed.connect(_show_item.bind(PlayerInventory.equipped(slot_name), slot_name))
		slots.add_child(slot)

	var totals := PlayerInventory.totals()
	equip_box.add_child(PixelUI.make_label(
		"Ataque %d   •   Defesa %d   •   Armadura %d" % [totals["attack"], totals["defense"], totals["armor"]],
		14, PixelUI.LIGHT_TEXT, false
	))
	return equip_card


func _actions_row() -> HBoxContainer:
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	var options_btn := PixelUI.make_button("Opções", Vector2(120, 40))
	options_btn.name = "OptionsButton"
	options_btn.pressed.connect(_open_options)
	actions.add_child(options_btn)
	var switch_btn := PixelUI.make_button("Trocar personagem", Vector2(180, 40))
	switch_btn.name = "SwitchCharacterButton"
	switch_btn.pressed.connect(_switch_character)
	actions.add_child(switch_btn)
	return actions


func _show_item(item_id: String, slot_name: String) -> void:
	for child in _detail_holder.get_children():
		child.queue_free()
	if item_id.is_empty():
		PixelUI.show_toast(self, "Nada equipado em %s." % ItemDatabase.SLOT_NAMES.get(slot_name, ""), PixelUI.MUTED_TEXT)
		return
	_detail_holder.add_child(ItemCard.detail(item_id, 1, [], "Equipado em: %s" % ItemDatabase.SLOT_NAMES.get(slot_name, "")))


func _stats_grid_add(grid: GridContainer, label_text: String, value_text: String, color: Color) -> void:
	var lbl := PixelUI.make_label(label_text, 14, PixelUI.INK, false)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(lbl)

	var val := PixelUI.make_label(value_text, 15, color, false)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.autowrap_mode = TextServer.AUTOWRAP_OFF
	grid.add_child(val)


func _open_options() -> void:
	var options := OPTIONS_SCREEN.instantiate()
	options.layer = layer + 1
	options.back_pressed.connect(options.queue_free)
	add_child(options)


func _switch_character() -> void:
	ScreenTransition.transition_to_scene(CHARACTER_SELECT)

