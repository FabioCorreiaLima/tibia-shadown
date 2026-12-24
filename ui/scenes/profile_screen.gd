extends CanvasLayer
## The active character: vocation, level, attributes and worn equipment, and
## the way to the options and to the other characters.

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const OPTIONS_SCREEN := preload("res://ui/scenes/options_menu.tscn")
const CHARACTER_SELECT := "res://ui/scenes/CharacterSelectScreen.tscn"

var _detail_holder: VBoxContainer
## The slot whose item is open below the equipment.
var _shown_slot := ""


func _ready() -> void:
	var shell := ModalShell.build(
		self,
		"Perfil do Personagem",
		back_pressed.emit,
		Vector2.INF
	)
	var body: VBoxContainer = shell["body"]

	var scroll := TouchScroll.new(12)
	var content := scroll.content
	body.add_child(scroll)

	content.add_child(_identity_card())
	content.add_child(PixelUI.make_label("Atributos", 18, PixelUI.INK, false))
	content.add_child(_stats_card())
	content.add_child(PixelUI.make_label("Experiência", 18, PixelUI.INK, false))
	var experience := ExperienceBar.new()
	experience.show_level(_class_id(), _level())
	content.add_child(experience)
	content.add_child(PixelUI.make_label("Equipamento", 18, PixelUI.GOLD, false))
	content.add_child(_equipment_card())
	_detail_holder = VBoxContainer.new()
	content.add_child(_detail_holder)
	content.add_child(_actions_row())


func _class_id() -> String:
	return ClassManager.current_class.id


func _level() -> int:
	return int(SaveManager.get_class_stat(_class_id(), "level", 1))


## Portrait, name, level and vocation.
func _identity_card() -> PanelContainer:
	var identity_card := PixelUI.make_panel(PixelUI.PEACH_CARD, Vector2(0, 0), Color("#A8843E"))

	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation", 12)
	identity_card.add_child(identity)
	identity.add_child(PixelUI.make_portrait(ClassManager.current_class.portrait(), 72.0))

	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation", 3)
	details.add_child(PixelUI.make_label(str(SaveManager.get_player_name()), 20, PixelUI.INK, false))
	details.add_child(PixelUI.make_label("Nível %d  •  %s" % [_level(), ClassManager.current_class.title], 14, PixelUI.MUTED_TEXT, false))
	identity.add_child(details)
	return identity_card


func _stats_card() -> PanelContainer:
	var vocation := ClassManager.current_vocation_data
	var stats_card := PixelUI.make_panel(PixelUI.PEACH_CARD, Vector2(0, 0), Color("#A8843E"))

	var stats_grid := GridContainer.new()
	stats_grid.columns = 3
	stats_grid.add_theme_constant_override("h_separation", 12)
	stats_grid.add_theme_constant_override("v_separation", 8)
	stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_card.add_child(stats_grid)

	# The save has what the server sent; before that, the vocation's own.
	for attribute in [
		["Vida máxima", "max_health", vocation.max_health, Color("#8EE08A"), "health"],
		["Mana máxima", "max_mana", vocation.max_mana, Color("#8FD3F0"), "mana"],
		["Defesa", "defense", vocation.defense, Color("#E9C46A"), "defense"],
		["Velocidade", "movement_speed", vocation.movement_speed, Color("#8EE08A"), "speed"],
	]:
		_stats_grid_add(stats_grid, attribute[0], str(int(SaveManager.get_player_stat(attribute[1], attribute[2]))), attribute[3], attribute[4])
	return stats_card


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
		slot.set_item(PlayerInventory.equipped(slot_name), 1, slot_name, PlayerInventory.equipped_quality(slot_name))
		slot.show_own_copy()
		slot.pressed.connect(_show_item.bind(PlayerInventory.equipped(slot_name), slot_name))
		slots.add_child(slot)

	var totals := PlayerInventory.totals()
	equip_box.add_child(PixelUI.make_label(
		"Ataque %d   •   Defesa %d   •   Armadura %d" % [totals["attack"], totals["defense"], totals["armor"]],
		14, PixelUI.LIGHT_TEXT, false
	))
	return equip_card


func _actions_row() -> HFlowContainer:
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	var options_btn := PixelUI.make_button("Opções", Vector2(120, 40))
	options_btn.name = "OptionsButton"
	options_btn.pressed.connect(_open_options)
	actions.add_child(options_btn)
	var switch_btn := PixelUI.make_button("Trocar personagem", Vector2(180, 40))
	switch_btn.name = "SwitchCharacterButton"
	switch_btn.pressed.connect(_switch_character)
	actions.add_child(switch_btn)
	var feedback_btn := PixelUI.make_button("Enviar feedback", Vector2(180, 40))
	feedback_btn.name = "FeedbackButton"
	feedback_btn.pressed.connect(FeedbackWindow.open.bind(self))
	actions.add_child(feedback_btn)
	return actions


func _show_item(item_id: String, slot_name: String) -> void:
	PixelUI.clear(_detail_holder)
	# A second tap on the same item closes its card.
	_shown_slot = slot_name if slot_name != _shown_slot and not item_id.is_empty() else ""
	if not item_id.is_empty() and _shown_slot.is_empty():
		return
	if item_id.is_empty():
		Toasts.say(self, "Nada equipado em %s." % ItemDatabase.SLOT_NAMES.get(slot_name, ""), PixelUI.MUTED_TEXT)
		return
	_detail_holder.add_child(ItemCard.detail(item_id, 1, [], "Equipado em: %s" % ItemDatabase.SLOT_NAMES.get(slot_name, ""), PlayerInventory.equipped_quality(slot_name)))


func _stats_grid_add(grid: GridContainer, label_text: String, value_text: String, color: Color, picture: String) -> void:
	grid.add_child(PixelUI.make_icon(ArtIcons.texture(picture), 28.0))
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

