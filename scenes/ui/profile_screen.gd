extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

const INK := Color("#402630")
const PEACH := Color("#F7C59F")
const GREEN := Color("#6FAE72")
const BLUE := Color("#70B9D2")
const GOLD := Color("#F5C64E")
const LIGHT_GREEN := Color("#9FE0A7")

func _ready() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0, 0, 0, 0.6)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PixelUI.make_panel(PEACH, Vector2(340, 660), INK)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)

	var title := PixelUI.make_label("Perfil do Personagem", 24, INK, true)
	content.add_child(title)

	var player_class := ClassManager.current_class
	var vocation := ClassManager.current_vocation_data
	var class_id := player_class.id if player_class != null else "no_class"
	var level := SaveManager.get_class_stat(class_id, "level", 1)
	var vocation_name := vocation.display_name if vocation != null else ""
	if vocation_name.is_empty():
		vocation_name = player_class.title if player_class != null else "Aventureiro"

	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation", 10)
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(identity)

	var avatar := TextureRect.new()
	avatar.custom_minimum_size = Vector2(72, 72)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if player_class != null and not player_class.texture_path.is_empty():
		var tex := load(player_class.texture_path) as Texture2D
		if tex != null:
			avatar.texture = tex
	if avatar.texture == null:
		var fallback := load("res://assets/player/skins/soldier_idle.png") as Texture2D
		if fallback != null:
			avatar.texture = fallback
	identity.add_child(avatar)

	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 2)
	var name_lbl := PixelUI.make_label(vocation_name, 20, INK, true)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(name_lbl)
	var sub_lbl := PixelUI.make_label("Nível %d  •  %s" % [level, vocation_name], 14, Color("#6F5B5A"), true)
	sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(sub_lbl)
	identity.add_child(details)

	var stats_title := PixelUI.make_label("Atributos", 18, INK, true)
	content.add_child(stats_title)

	var stats_grid := GridContainer.new()
	stats_grid.columns = 2
	stats_grid.add_theme_constant_override("h_separation", 8)
	stats_grid.add_theme_constant_override("v_separation", 6)
	stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(stats_grid)

	var max_health := SaveManager.get_player_stat("max_health", vocation.max_health if vocation != null else (player_class.max_health if player_class != null else 100.0))
	var max_mana := SaveManager.get_player_stat("max_mana", vocation.max_mana if vocation != null else 50.0)
	var defense := SaveManager.get_player_stat("defense", vocation.defense if vocation != null else 0.0)
	var speed := SaveManager.get_player_stat("movement_speed", vocation.movement_speed if vocation != null else (player_class.move_speed if player_class != null else 80))

	_stats_grid_add(stats_grid, "Vida máxima", "%d" % int(max_health), GREEN)
	_stats_grid_add(stats_grid, "Mana máxima", "%d" % int(max_mana), BLUE)
	_stats_grid_add(stats_grid, "Defesa", "%d" % int(defense), GOLD)
	_stats_grid_add(stats_grid, "Velocidade", "%d" % int(speed), LIGHT_GREEN)

	var xp_title := PixelUI.make_label("Experiência", 18, INK, true)
	content.add_child(xp_title)

	var xp_bar := ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 10)
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.max_value = 100
	xp_bar.value = minf(100.0, float(level) * 10.0)
	xp_bar.show_percentage = true
	content.add_child(xp_bar)

	var equip_title := PixelUI.make_label("Classe equipada", 18, INK, true)
	content.add_child(equip_title)

	var equip_lbl := PixelUI.make_label(player_class.title if player_class != null else "Aventureiro", 16, INK, true)
	content.add_child(equip_lbl)

	var filler := Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(filler)

	var back_btn := PixelUI.make_button("Voltar", Vector2(0, 46))
	back_btn.pressed.connect(_on_back)
	content.add_child(back_btn)

func _stats_grid_add(grid: GridContainer, label: String, value: String, color: Color) -> void:
	var lbl := PixelUI.make_label(label, 14, INK, false)
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	grid.add_child(lbl)
	var val := PixelUI.make_label(value, 14, color, true)
	val.autowrap_mode = TextServer.AUTOWRAP_OFF
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(val)

func _on_back() -> void:
	back_pressed.emit()
