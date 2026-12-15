extends CanvasLayer

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

## Emitted by the pause button. The game scene listens and opens its own pause
## menu so there is only one pause flow; when nobody listens the HUD opens it.
signal pause_requested

@export var health_bar: ProgressBar
@export var mana_bar: ProgressBar
@export var xp_bar: ProgressBar
@export var time_label: Label
@export var pause_button: Button

var _player: Node2D
var _health_component: HealthComponent
var _entity_base: EntityBase
var _experience_manager: ExperienceManager
var _stage_charge: Node
var _charge_label: Label
var _arena_time_manager: ArenaTimeManager


func _ready() -> void:
	_build_responsive_hud_if_needed()

	_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player != null:
		_health_component = _player.get_node_or_null("HealthComponent") as HealthComponent
		_entity_base = _player as EntityBase
		if _health_component != null:
			_health_component.health_changed.connect(_on_health_changed)
			_health_component.died.connect(_on_player_died)
			_refresh_health()
		if _entity_base != null:
			_refresh_mana()

	# In a stage the gold bar is the spell charge: it fills from the
	# experience monsters drop and opens the spell choice when full.
	_stage_charge = get_tree().get_first_node_in_group("stage_charge")
	if _stage_charge != null and xp_bar != null:
		_stage_charge.charge_updated.connect(_on_charge_updated)
		_add_charge_label()
		_on_charge_updated(_stage_charge.charge, _stage_charge.charge_target(), _stage_charge.charges_used, _stage_charge.MAX_CHARGES)
	_experience_manager = get_tree().get_first_node_in_group("experience_manager") as ExperienceManager
	if _stage_charge != null:
		_experience_manager = null
	elif _experience_manager == null:
		_experience_manager = get_node_or_null("/root/ExperienceManager") as ExperienceManager
	if _experience_manager != null:
		_experience_manager.experience_updated.connect(_on_xp_updated)
		_refresh_xp()
	elif xp_bar != null and _stage_charge == null:
		xp_bar.visible = false

	_arena_time_manager = get_tree().get_first_node_in_group("arena_time_manager") as ArenaTimeManager
	if _arena_time_manager == null:
		_arena_time_manager = get_node_or_null("/root/ArenaTimeManager") as ArenaTimeManager
	if _arena_time_manager != null:
		_refresh_time()

	if pause_button != null:
		pause_button.pressed.connect(_on_pause_pressed)


func _build_responsive_hud_if_needed() -> void:
	if health_bar != null and mana_bar != null and xp_bar != null and time_label != null and pause_button != null:
		return

	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.set_script(PixelUI.SAFE_AREA_SCRIPT)
	add_child(safe)

	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 6)
	safe.add_child(root)

	# framed top bar, same card style as the menus
	var top_panel := PixelUI.make_panel(PixelUI.PEACH_CARD)
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_panel)

	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 10)
	top_panel.add_child(top_bar)

	var bars_col := VBoxContainer.new()
	bars_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_col.add_theme_constant_override("separation", 4)
	top_bar.add_child(bars_col)

	var vitals_row := HBoxContainer.new()
	vitals_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_row.add_theme_constant_override("separation", 8)
	bars_col.add_child(vitals_row)

	health_bar = ProgressBar.new()
	health_bar.custom_minimum_size = Vector2(90, 20)
	health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health_bar.show_percentage = false
	PixelUI.style_progress_bar(health_bar, PixelUI.GREEN)
	vitals_row.add_child(health_bar)

	mana_bar = ProgressBar.new()
	mana_bar.custom_minimum_size = Vector2(90, 20)
	mana_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mana_bar.show_percentage = false
	PixelUI.style_progress_bar(mana_bar, PixelUI.BLUE)
	vitals_row.add_child(mana_bar)

	xp_bar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 16)
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.show_percentage = false
	PixelUI.style_progress_bar(xp_bar, PixelUI.GOLD)
	bars_col.add_child(xp_bar)

	var right_box := HBoxContainer.new()
	right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_box.add_theme_constant_override("separation", 8)
	top_bar.add_child(right_box)

	time_label = PixelUI.make_label("0:00", 16, PixelUI.GOLD, true)
	time_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	right_box.add_child(time_label)

	pause_button = PixelUI.make_button("Pausa", Vector2(72, 34))
	pause_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	pause_button.add_theme_font_size_override("font_size", 13)
	right_box.add_child(pause_button)


func _process(_delta: float) -> void:
	# Mana regenerates every frame and has no signal, so poll it.
	_refresh_mana()
	if _arena_time_manager != null and time_label != null:
		var elapsed := _arena_time_manager.get_time_elapsed()
		time_label.text = format_seconds_to_string(elapsed)


func _refresh_health() -> void:
	if _health_component == null:
		return
	if health_bar != null:
		health_bar.max_value = _health_component.max_health
		health_bar.value = _health_component.current_health


func _refresh_mana() -> void:
	if _entity_base == null:
		return
	if mana_bar != null:
		mana_bar.max_value = _entity_base.base_max_mana
		mana_bar.value = _entity_base.current_mana


func _add_charge_label() -> void:
	_charge_label = Label.new()
	_charge_label.name = "ChargeLabel"
	_charge_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_charge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_charge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_charge_label.add_theme_font_size_override("font_size", 11)
	_charge_label.add_theme_color_override("font_color", Color("#FFF4D0"))
	_charge_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_charge_label.add_theme_constant_override("outline_size", 4)
	_charge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_bar.add_child(_charge_label)


func _on_charge_updated(current: float, target: float, charges: int, max_charges: int) -> void:
	if xp_bar == null:
		return
	xp_bar.max_value = target
	xp_bar.value = target if charges >= max_charges else current
	if _charge_label != null:
		_charge_label.text = "Magias %d/%d" % [charges, max_charges]


func _refresh_xp() -> void:
	if _experience_manager == null:
		return
	if xp_bar != null:
		xp_bar.max_value = _experience_manager.target_experience
		xp_bar.value = _experience_manager.current_experience


func _refresh_time() -> void:
	if time_label != null and _arena_time_manager != null:
		time_label.text = format_seconds_to_string(_arena_time_manager.get_time_elapsed())


func _on_health_changed() -> void:
	_refresh_health()


func _on_player_died() -> void:
	if time_label != null:
		time_label.text = "0:00"


func _on_xp_updated(_current: float, _target: float) -> void:
	_refresh_xp()


func _on_pause_pressed() -> void:
	if not pause_requested.get_connections().is_empty():
		pause_requested.emit()
		return
	if get_tree().paused:
		return
	var pause_scene := preload("res://ui/scenes/pause_menu.tscn")
	add_child(pause_scene.instantiate())


func format_seconds_to_string(seconds: float) -> String:
	var minutes := int(floor(seconds / 60.0))
	var remaining_seconds := int(floor(seconds)) % 60
	return "%d:%02d" % [minutes, remaining_seconds]
