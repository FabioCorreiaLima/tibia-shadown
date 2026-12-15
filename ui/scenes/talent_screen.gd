extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var talent_categories: Array[Dictionary] = [
	{"id": "combat", "title": "Combate", "icon": "battle"},
	{"id": "magic", "title": "Magia", "icon": "bag"},
	{"id": "survival", "title": "Sobreviv.", "icon": "shield"},
	{"id": "utility", "title": "Utilidade", "icon": "events"},
]

var talent_definitions: Array[Dictionary] = [
	{"id": "warrior_stamina", "cat": "combat", "level": 1, "cost": 1, "title": "Resistência de Guerreiro", "desc": "+20 de vida máxima.", "type": "stat", "stat": "max_health", "value": 20.0, "icon": "shield"},
	{"id": "weapon_mastery", "cat": "combat", "level": 3, "cost": 2, "title": "Maestria em Armas", "desc": "+10% de dano físico.", "type": "stat", "stat": "damage_multiplier", "value": 0.10, "icon": "battle"},
	{"id": "critical_strike", "cat": "combat", "level": 6, "cost": 3, "title": "Golpe Crítico", "desc": "+15% de dano adicional.", "type": "stat", "stat": "damage_multiplier", "value": 0.15, "icon": "battle"},
	{"id": "taunt_mastery", "cat": "combat", "level": 8, "cost": 3, "title": "Mestre da Provocação", "desc": "Exeta Res dura 50% mais.", "type": "spell", "spell": "exeta res", "buff": "duration", "value": 1.5, "icon": "skull"},
	{"id": "mana_affinity", "cat": "magic", "level": 1, "cost": 1, "title": "Afinidade com Mana", "desc": "+30 de mana máxima.", "type": "stat", "stat": "max_mana", "value": 30.0, "icon": "bag"},
	{"id": "mana_regeneration", "cat": "magic", "level": 3, "cost": 2, "title": "Regeneração de Mana", "desc": "+1 de mana por segundo.", "type": "stat", "stat": "mana_regeneration", "value": 1.0, "icon": "bag"},
	{"id": "spell_potency", "cat": "magic", "level": 5, "cost": 3, "title": "Potência Mágica", "desc": "+10% de dano de magia.", "type": "stat", "stat": "damage_multiplier", "value": 0.10, "icon": "bag"},
	{"id": "quick_cast", "cat": "magic", "level": 7, "cost": 3, "title": "Conjuração Rápida", "desc": "-20% de cooldown em magias.", "type": "stat", "stat": "cooldown_reduction", "value": 0.20, "icon": "bag"},
	{"id": "tough_skin", "cat": "survival", "level": 2, "cost": 2, "title": "Pele Endurecida", "desc": "+3 de defesa.", "type": "stat", "stat": "defense", "value": 3.0, "icon": "shield"},
	{"id": "second_wind", "cat": "survival", "level": 5, "cost": 3, "title": "Segundo Fôlego", "desc": "+25% de cura recebida.", "type": "stat", "stat": "heal_bonus", "value": 0.25, "icon": "shield"},
	{"id": "hardy", "cat": "survival", "level": 8, "cost": 3, "title": "Resiliente", "desc": "+40 de vida máxima.", "type": "stat", "stat": "max_health", "value": 40.0, "icon": "shield"},
	{"id": "movement_training", "cat": "utility", "level": 2, "cost": 2, "title": "Treinamento de Movimento", "desc": "+15% de velocidade de movimento.", "type": "stat", "stat": "movement_speed", "value": 0.15, "icon": "person"},
	{"id": "dash_recovery", "cat": "utility", "level": 4, "cost": 3, "title": "Recuperação de Dash", "desc": "Dash recarrega 20% mais rápido.", "type": "stat", "stat": "dash_recovery", "value": 0.20, "icon": "person"},
	{"id": "loot_mastery", "cat": "utility", "level": 6, "cost": 3, "title": "Mestre do Loot", "desc": "+25% de chance de loot extra.", "type": "stat", "stat": "loot_bonus", "value": 0.25, "icon": "events"},
]

var _talent_points: int = 0
var _spent_talents: Array[String] = []
var _points_label: Label
var _category_buttons: Array[Button] = []
var _selected_category: String = "combat"
var _talent_grid: GridContainer
var _spell_grid: GridContainer


func _ready() -> void:
	var shell := PixelUI.create_modal_shell(
		self,
		"Árvore de Talentos",
		_on_back,
		Vector2(580.0, 760.0),
		"Pontos disponíveis: 0"
	)
	_points_label = shell["subtitle"]
	var body: VBoxContainer = shell["body"]

	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 6)
	body.add_child(cat_row)

	for cat in talent_categories:
		var btn := PixelUI.make_button(str(cat["title"]), Vector2(0, 38))
		btn.add_theme_font_size_override("font_size", 13)
		btn.clip_text = true
		btn.pressed.connect(_select_category.bind(str(cat["id"])))
		btn.name = "Cat_" + str(cat["id"])
		_category_buttons.append(btn)
		cat_row.add_child(btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	var scroll_content := VBoxContainer.new()
	scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_content.add_theme_constant_override("separation", 12)
	scroll.add_child(scroll_content)

	_talent_grid = GridContainer.new()
	_talent_grid.columns = 1
	_talent_grid.add_theme_constant_override("h_separation", 8)
	_talent_grid.add_theme_constant_override("v_separation", 8)
	_talent_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_content.add_child(_talent_grid)

	scroll_content.add_child(PixelUI.make_label("Magias da Vocação", 17, PixelUI.INK, false))

	_spell_grid = GridContainer.new()
	_spell_grid.columns = 1
	_spell_grid.add_theme_constant_override("h_separation", 8)
	_spell_grid.add_theme_constant_override("v_separation", 6)
	_spell_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_content.add_child(_spell_grid)

	_populate_spells(_spell_grid)
	_load_talents()
	_select_category("combat")

	if get_viewport() != null:
		get_viewport().size_changed.connect(_update_columns)
		_update_columns()


func _update_columns() -> void:
	if get_viewport() == null:
		return
	# Two spell columns only when the modal has room for them (max width 580).
	var wide := get_viewport().get_visible_rect().size.x >= 660.0
	if _spell_grid != null:
		_spell_grid.columns = 2 if wide else 1


func _populate_spells(grid: GridContainer) -> void:
	var vocation := ClassManager.current_vocation_data
	if vocation == null:
		return
	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	var save_spells: Array = SaveManager.get_class_stat(class_id, "unlocked_spells", [])

	for spell in vocation.spells:
		if spell == null:
			continue
		var unlocked: bool = save_spells.has(spell.spell_name) or spell.unlocked_by_default
		var card := PixelUI.make_panel(
			PixelUI.PEACH_CARD if unlocked else PixelUI.PEACH_CARD_ALT,
			Vector2(0, 0),
			Color("#A8843E")
		)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		if spell.icon != null:
			var icon: TextureRect = PixelUI.make_icon(spell.icon, 32)
			if not unlocked:
				icon.modulate = Color(0.55, 0.55, 0.55, 0.85)
			row.add_child(icon)

		var name_lbl := PixelUI.make_label(spell.display_name, 14, PixelUI.INK, false)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)

		var lvl_lbl := PixelUI.make_label("Nv.%d" % spell.level_required, 12, PixelUI.MUTED_TEXT, false)
		lvl_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(lvl_lbl)

		var cost_lbl := PixelUI.make_label("%d MP" % int(spell.mana_cost), 12, Color("#8FD3F0"), false)
		cost_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(cost_lbl)

		var status_lbl := PixelUI.make_label(
			"Liberada" if unlocked else "Bloq.",
			12,
			Color("#8EE08A") if unlocked else PixelUI.RED,
			false
		)
		status_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(status_lbl)

		grid.add_child(card)


func _select_category(cat_id: String) -> void:
	_selected_category = cat_id
	for btn in _category_buttons:
		var is_selected := btn.name == "Cat_" + cat_id
		var fill := PixelUI.GOLD if is_selected else PixelUI.TERRACOTTA
		var border := PixelUI.GOLD_BORDER if is_selected else PixelUI.INK
		btn.add_theme_color_override("font_color", PixelUI.INK if is_selected else PixelUI.LIGHT_TEXT)
		btn.add_theme_stylebox_override("normal", PixelUI._button_style(fill, border))
	_rebuild_talent_grid()


func _rebuild_talent_grid() -> void:
	for child in _talent_grid.get_children():
		child.queue_free()

	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	var save_level: int = int(SaveManager.get_class_stat(class_id, "level", 1))
	_talent_points = maxi(0, _calc_available_points(save_level) - _spent_talents.size())
	_points_label.text = "Pontos disponíveis: %d" % _talent_points

	for talent in talent_definitions:
		if str(talent["cat"]) != _selected_category:
			continue
		_add_talent_card(talent, save_level)


func _calc_available_points(level: int) -> int:
	return maxi(0, (level - 1) / 2)


func _add_talent_card(talent: Dictionary, player_level: int) -> void:
	var talent_id: String = str(talent["id"])
	var already_spent: bool = _spent_talents.has(talent_id)
	var meets_level: bool = player_level >= int(talent["level"])
	var can_afford: bool = _talent_points >= int(talent["cost"]) and not already_spent

	var card := PixelUI.make_panel(
		Color("#22301A") if already_spent else PixelUI.PEACH_CARD,
		Vector2(0, 0),
		Color("#8EE08A") if already_spent else Color("#A8843E")
	)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)

	row.add_child(PixelUI.make_pixel_icon(str(talent["icon"]), Vector2(20, 20)))

	var name_lbl := PixelUI.make_label(str(talent["title"]), 15, PixelUI.INK, false)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_lbl)

	var lvl_lbl := PixelUI.make_label("Nv. %d" % int(talent["level"]), 12, PixelUI.MUTED_TEXT, false)
	lvl_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(lvl_lbl)

	var desc := PixelUI.make_label(str(talent["desc"]), 13, PixelUI.MUTED_TEXT, false)
	v.add_child(desc)

	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 8)
	v.add_child(footer_row)

	footer_row.add_child(PixelUI.make_pixel_icon("gem", Vector2(16, 16)))
	var cost_lbl := PixelUI.make_label("%d pt" % int(talent["cost"]), 13, Color("#E9C46A"), false)
	cost_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	footer_row.add_child(cost_lbl)

	var status_lbl := PixelUI.make_label("", 12, PixelUI.INK, false)
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_row.add_child(status_lbl)

	if already_spent:
		status_lbl.text = "Adquirido"
		status_lbl.add_theme_color_override("font_color", Color("#8EE08A"))
	elif not meets_level:
		status_lbl.text = "Requer nível %d" % int(talent["level"])
		status_lbl.add_theme_color_override("font_color", PixelUI.RED)
	elif not can_afford:
		status_lbl.text = "Pontos insuficientes"
		status_lbl.add_theme_color_override("font_color", PixelUI.MUTED_TEXT)
	else:
		status_lbl.text = "Disponível"
		status_lbl.add_theme_color_override("font_color", Color("#8EE08A"))

	var btn := PixelUI.make_button(
		"Adquirido" if already_spent else "Adquirir",
		Vector2(104, 34),
		not already_spent and meets_level and can_afford
	)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.disabled = already_spent or not meets_level or _talent_points < int(talent["cost"])
	btn.pressed.connect(_acquire_talent.bind(talent_id, talent))
	footer_row.add_child(btn)

	_talent_grid.add_child(card)


func _acquire_talent(talent_id: String, talent: Dictionary) -> void:
	if _spent_talents.has(talent_id):
		return
	if _talent_points < int(talent["cost"]):
		return
	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	var player_level: int = int(SaveManager.get_class_stat(class_id, "level", 1))
	if player_level < int(talent["level"]):
		return

	_spent_talents.append(talent_id)
	_talent_points -= int(talent["cost"])
	SaveManager.set_class_stat(class_id, "spent_talents", _spent_talents.duplicate())

	_apply_talent_effect(talent)
	_rebuild_talent_grid()
	PixelUI.show_toast(self, "Talento adquirido: %s" % str(talent["title"]), PixelUI.GREEN)


func _apply_talent_effect(talent: Dictionary) -> void:
	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	if class_id.is_empty():
		return

	match str(talent["type"]):
		"stat":
			var stat: String = str(talent["stat"])
			var value: float = float(talent["value"])
			var current: float = float(SaveManager.get_class_stat(class_id, stat, 0.0))
			SaveManager.set_class_stat(class_id, stat, current + value)
		"spell":
			var spell_name: String = str(talent["spell"])
			SaveManager.unlock_spell(class_id, spell_name)


func _load_talents() -> void:
	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	if class_id.is_empty():
		return
	var saved: Variant = SaveManager.get_class_stat(class_id, "spent_talents", [])
	if saved is Array:
		_spent_talents.assign(saved)


func _on_back() -> void:
	back_pressed.emit()
