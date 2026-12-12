extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")
const SpellDataScript = preload("res://src/abilities/spell_data.gd")

const INK := Color("#402630")
const PEACH := Color("#F7C59F")
const GOLD := Color("#F5C64E")
const GREEN := Color("#6FAE72")
const BLUE := Color("#70B9D2")
const RED := Color("#B85354")
const LOCKED := Color("#81747A")

# Categorias de talento: nome, ícone, cor
var talent_categories: Array[Dictionary] = [
	{"id": "combat", "title": "Combate", "icon": "battle", "color": RED},
	{"id": "magic", "title": "Magia", "icon": "bag", "color": BLUE},
	{"id": "survival", "title": "Sobrevivência", "icon": "shield", "color": GREEN},
	{"id": "utility", "title": "Utilidade", "icon": "events", "color": GOLD},
]

# Talentos disponíveis: id, categoria, nível requerido, custo em pontos, título, descrição, efeito aplicado
var talent_definitions: Array[Dictionary] = [
	# Combate
	{"id": "warrior_stamina", "cat": "combat", "level": 1, "cost": 1, "title": "Resistência de Guerreiro", "desc": "+20 de vida máxima.", "type": "stat", "stat": "max_health", "value": 20.0, "icon": "shield"},
	{"id": "weapon_mastery", "cat": "combat", "level": 3, "cost": 2, "title": "Maestria em Armas", "desc": "+10% de dano físico.", "type": "stat", "stat": "damage_multiplier", "value": 0.10, "icon": "battle"},
	{"id": "critical_strike", "cat": "combat", "level": 6, "cost": 3, "title": "Golpe Crítico", "desc": "+15% de dano adicional.", "type": "stat", "stat": "damage_multiplier", "value": 0.15, "icon": "battle"},
	{"id": "taunt_mastery", "cat": "combat", "level": 8, "cost": 3, "title": "Mestre da Provocação", "desc": "Exeta Res dura 50% mais.", "type": "spell", "spell": "exeta res", "buff": "duration", "value": 1.5, "icon": "skull"},

	# Magia
	{"id": "mana_affinity", "cat": "magic", "level": 1, "cost": 1, "title": "Afinidade com Mana", "desc": "+30 de mana máxima.", "type": "stat", "stat": "max_mana", "value": 30.0, "icon": "bag"},
	{"id": "mana_regeneration", "cat": "magic", "level": 3, "cost": 2, "title": "Regeneração de Mana", "desc": "+1 de mana por segundo.", "type": "stat", "stat": "mana_regeneration", "value": 1.0, "icon": "bag"},
	{"id": "spell_potency", "cat": "magic", "level": 5, "cost": 3, "title": "Potência Mágica", "desc": "+10% de dano de magia.", "type": "stat", "stat": "damage_multiplier", "value": 0.10, "icon": "bag"},
	{"id": "quick_cast", "cat": "magic", "level": 7, "cost": 3, "title": "Conjuração Rápida", "desc": "-20% de cooldown em magias.", "type": "stat", "stat": "cooldown_reduction", "value": 0.20, "icon": "bag"},

	# Sobrevivência
	{"id": "tough_skin", "cat": "survival", "level": 2, "cost": 2, "title": "Pele Endurecida", "desc": "+3 de defesa.", "type": "stat", "stat": "defense", "value": 3.0, "icon": "shield"},
	{"id": "second_wind", "cat": "survival", "level": 5, "cost": 3, "title": "Segundo Vôle", "desc": "+25% de cura recebida.", "type": "stat", "stat": "heal_bonus", "value": 0.25, "icon": "shield"},
	{"id": "hardy", "cat": "survival", "level": 8, "cost": 3, "title": "Resiliente", "desc": "+40 de vida máxima.", "type": "stat", "stat": "max_health", "value": 40.0, "icon": "shield"},

	# Utilidade
	{"id": "movement_training", "cat": "utility", "level": 2, "cost": 2, "title": "Treinamento de Movimento", "desc": "+15% de velocidade de movimento.", "type": "stat", "stat": "movement_speed", "value": 0.15, "icon": "person"},
	{"id": "dash_recovery", "cat": "utility", "level": 4, "cost": 3, "title": "Recuperação de Dash", "desc": "Dash recarrega 20% mais rápido.", "type": "stat", "stat": "dash_recovery", "value": 0.20, "icon": "person"},
	{"id": "loot_mastery", "cat": "utility", "level": 6, "cost": 3, "title": "Mestre do Loot", "desc": "+25% de chance de loot extra.", "type": "stat", "stat": "loot_bonus", "value": 0.25, "icon": "events"},
]

var _talent_points: int = 0
var _spent_talents: Array[String] = []
var _talent_buttons: Dictionary = {}

var _points_label: Label
var _category_buttons: Array[Button] = []
var _selected_category: String = "combat"
var _talent_grid: GridContainer

func _ready() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0, 0, 0, 0.6)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PixelUI.make_panel(PEACH, Vector2(360, 700), INK)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)

	var title := PixelUI.make_label("Árvore de Talentos", 24, INK, true)
	content.add_child(title)

	# Cabeçalho com pontos
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	content.add_child(header)

	var points_title := PixelUI.make_label("Pontos de Talento:", 16, INK)
	header.add_child(points_title)

	_points_label = PixelUI.make_label("0", 20, GOLD, true)
	_points_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_points_label)

	# Categorias
	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 6)
	cat_row.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(cat_row)

	for cat in talent_categories:
		var btn := PixelUI.make_button(cat["title"], Vector2(0, 44))
		btn.pressed.connect(_select_category.bind(cat["id"]))
		btn.name = "Cat_" + cat["id"]
		_category_buttons.append(btn)
		cat_row.add_child(btn)

	# Scroll de talentos
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	_talent_grid = GridContainer.new()
	_talent_grid.columns = 1
	_talent_grid.add_theme_constant_override("h_separation", 8)
	_talent_grid.add_theme_constant_override("v_separation", 8)
	_talent_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_talent_grid)

	# Atalhos de magia da vocação
	var spells_title := PixelUI.make_label("Magias da Vocação", 18, INK, true)
	content.add_child(spells_title)

	var spell_scroll := ScrollContainer.new()
	spell_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spell_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spell_scroll.custom_minimum_size = Vector2(0, 120)
	spell_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(spell_scroll)

	var spell_grid := GridContainer.new()
	spell_grid.columns = 2
	spell_grid.add_theme_constant_override("h_separation", 6)
	spell_grid.add_theme_constant_override("v_separation", 4)
	spell_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spell_scroll.add_child(spell_grid)

	_populate_spells(spell_grid)

	var filler := Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(filler)

	var back_btn := PixelUI.make_button("Voltar", Vector2(0, 46))
	back_btn.pressed.connect(_on_back)
	content.add_child(back_btn)

	# Carregar progresso salvo
	_load_talents()
	_select_category("combat")

func _populate_spells(grid: GridContainer) -> void:
	var vocation := ClassManager.current_vocation_data
	if vocation == null:
		return
	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	var save_spells := SaveManager.get_class_stat(class_id, "unlocked_spells", [])

	for spell in vocation.spells:
		if spell == null:
			continue
		var card := PixelUI.make_panel(Color("#F7D8BF"), Vector2(0, 0), Color("#68414A"))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		card.add_child(v)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)

		var name_lbl := PixelUI.make_label(spell.display_name, 14, INK, true)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)

		var lvl_lbl := PixelUI.make_label("Nv. %d" % spell.level_required, 12, Color("#6F5B5A"), true)
		row.add_child(lvl_lbl)

		var cost_lbl := PixelUI.make_label("%d MP" % int(spell.mana_cost), 12, BLUE, true)
		row.add_child(cost_lbl)

		var unlocked := (save_spells.has(spell.spell_name) or spell.unlocked_by_default) : bool
		var status_lbl := PixelUI.make_label(unlocked ? "Desbloqueado" : "Bloqueado", 12, unlocked ? GREEN : RED, true)
		row.add_child(status_lbl)

		grid.add_child(card)

func _select_category(cat_id: String) -> void:
	_selected_category = cat_id
	for btn in _category_buttons:
		var is_selected = btn.name == "Cat_" + cat_id
		var fill := is_selected ? PEACH : PixelUI.TERRACOTTA
		btn.add_theme_stylebox_override("normal", PixelUI._button_style(fill, INK))
	_rebuild_talent_grid()

func _rebuild_talent_grid() -> void:
	for child in _talent_grid.get_children():
		child.queue_free()

	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	var save_spells := SaveManager.get_class_stat(class_id, "unlocked_spells", [])
	var save_level := SaveManager.get_class_stat(class_id, "level", 1)
	var save_xp := SaveManager.get_class_stat(class_id, "xp", 0)
	_talent_points = _calc_available_points(save_level) - _spent_talents.size()
	_points_label.text = "%d" % _talent_points

	for talent in talent_definitions:
		if talent["cat"] != _selected_category:
			continue
		_add_talent_card(talent, save_level, save_spells)

func _calc_available_points(level: int) -> int:
	# 1 ponto de talento a cada 2 níveis, começando no nível 3
	return maxf(0, (level - 1) / 2)

func _add_talent_card(talent: Dictionary, player_level: int, unlocked_spells: Array) -> void:
	var talent_id := talent["id"]
	var already_spent := _spent_talents.has(talent_id)
	var meets_level := player_level >= talent["level"]
	var can_afford := _talent_points >= talent["cost"] and not already_spent

	var card := PixelUI.make_panel(already_spent ? Color("#D8F0DC") : Color("#F7D8BF"), Vector2(0, 0), Color("#68414A"))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)

	var icon := _make_pixel_icon(talent["icon"], Vector2(20, 20))
	row.add_child(icon)

	var name_lbl := PixelUI.make_label(talent["title"], 14, INK, true)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_lbl)

	var lvl_lbl := PixelUI.make_label("Nv. %d" % talent["level"], 12, Color("#6F5B5A"), true)
	row.add_child(lvl_lbl)

	var desc := PixelUI.make_label(talent["desc"], 12, Color("#5A4646"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)

	var cost_row := HBoxContainer.new()
	cost_row.add_theme_constant_override("separation", 4)
	cost_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(cost_row)

	var cost_icon := _make_pixel_icon("gem", Vector(16, 16))
	cost_row.add_child(cost_icon)
	var cost_lbl := PixelUI.make_label("%d pt" % talent["cost"], 12, GOLD, true)
	cost_row.add_child(cost_lbl)

	var status_lbl := PixelUI.make_label("", 12, GREEN, true)
	cost_row.add_child(status_lbl)

	if already_spent:
		status_lbl.text = "Adquirido"
		status_lbl.add_theme_color_override("font_color", GREEN)
	elif not meets_level:
		status_lbl.text = "Requer nível %d" % talent["level"]
		status_lbl.add_theme_color_override("font_color", RED)
	elif not can_afford:
		status_lbl.text = "Pontos insuficientes"
		status_lbl.add_theme_color_override("font_color", LOCKED)
	else:
		status_lbl.text = "Clique para adquirir"
		status_lbl.add_theme_color_override("font_color", GREEN)

	var btn := Button.new()
	btn.text = already_spent ? "Adquirido" : "Adquirir"
	btn.custom_minimum_size = Vector2(0, 32)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.disabled = already_spent or not meets_level or _talent_points < talent["cost"]
	btn.pressed.connect(_acquire_talent.bind(talent_id, talent))
	v.add_child(btn)

	_talent_grid.add_child(card)
	_talent_buttons[talent_id] = {"btn": btn, "status": status_lbl, "talent": talent}

func _make_pixel_icon(icon_name: String, icon_size: Vector2) -> Control:
	var icon := Control.new()
	var script := preload("res://scripts/ui/pixel_icon.gd")
	icon.set_script(script)
	icon.set("icon_name", icon_name)
	icon.custom_minimum_size = icon_size
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func _acquire_talent(talent_id: String, talent: Dictionary) -> void:
	if _spent_talents.has(talent_id):
		return
	if _talent_points < talent["cost"]:
		return
	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	var player_level := SaveManager.get_class_stat(class_id, "level", 1)
	if player_level < talent["level"]:
		return

	_spent_talents.append(talent_id)
	_talent_points -= talent["cost"]
	SaveManager.set_class_stat(class_id, "spent_talents", _spent_talents.duplicate())

	_apply_talent_effect(talent)
	_points_label.text = "%d" % _talent_points
	_rebuild_talent_grid()

	# Feedback visual
	var toast := PixelUI.make_label("Talento adquirido: %s" % talent["title"], 16, GREEN, true)
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	toast.add_theme_constant_override("outline_size", 2)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.offset_top = -120
	add_child(toast)
	var tween := create_tween()
	tween.tween_property(toast, "modulate:a", 0.0, 1.2).set_delay(2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: toast.queue_free())

func _apply_talent_effect(talent: Dictionary) -> void:
	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	if class_id.is_empty():
		return

	match talent["type"]:
		"stat":
			var stat := talent["stat"]
			var value := talent["value"]
			var current := SaveManager.get_class_stat(class_id, stat, 0.0)
			if stat == "damage_multiplier" or stat == "cooldown_reduction" or stat == "movement_speed" or stat == "dash_recovery" or stat == "loot_bonus" or stat == "heal_bonus":
				# Multiplicador/bônus percentual
				SaveManager.set_class_stat(class_id, stat, current + value)
			else:
				# Valor absoluto
				SaveManager.set_class_stat(class_id, stat, current + value)

		"spell":
			var spell_name := talent["spell"]
			SaveManager.unlock_spell(class_id, spell_name)

func _load_talents() -> void:
	var class_id := ClassManager.current_class.id if ClassManager.current_class != null else ""
	if class_id.is_empty():
		return
	var saved := SaveManager.get_class_stat(class_id, "spent_talents", [])
	if saved is Array:
		_spent_talents = saved.duplicate()

func _on_back() -> void:
	back_pressed.emit()
