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
var _portrait: TextureRect
var _health_text: Label
var _attack_label: Label
var _defense_label: Label
var _speed_label: Label
var _gold_label: Label
var _kills_label: Label
var _gems_label: Label
var _level_label: Label
var _spell_row: HBoxContainer
var _spell_bar: HBoxContainer
var _stats_wait := 0.0

const PORTRAIT := 70.0
const SpellBarScript = preload("res://ui/scenes/stage_spell_bar.gd")


func _ready() -> void:
	_build_responsive_hud_if_needed()

	_connect_player()
	_connect_stage_charge()
	_connect_experience()
	_connect_arena_time()
	_connect_counts()
	if pause_button != null:
		pause_button.pressed.connect(_on_pause_pressed)


func _connect_player() -> void:
	_player = get_tree().get_first_node_in_group(Groups.PLAYER) as Node2D
	if _player != null:
		_health_component = _player.get_node_or_null("HealthComponent") as HealthComponent
		_entity_base = _player as EntityBase
		if _health_component != null:
			_health_component.health_changed.connect(_on_health_changed)
			_health_component.died.connect(_on_player_died)
			_refresh_health()
		if _entity_base != null:
			_refresh_mana()
		_set_portrait()
		_refresh_stats.call_deferred()


## In a stage the wide bar is the spell charge: it fills from the
## experience monsters drop and opens the spell choice when full.
func _connect_stage_charge() -> void:
	_stage_charge = get_tree().get_first_node_in_group(Groups.STAGE_CHARGE)
	if _stage_charge != null and xp_bar != null:
		_stage_charge.charge_updated.connect(_on_charge_updated)
		_add_charge_label()
		_on_charge_updated(_stage_charge.charge, _stage_charge.charge_target(), _stage_charge.charges_used, _stage_charge.MAX_CHARGES)
		if _stage_charge.has_signal("spell_book_ready"):
			_stage_charge.spell_book_ready.connect(_on_spell_book_ready)
		if _stage_charge.get("spell_book") != null:
			_on_spell_book_ready(_stage_charge.spell_book)


## Outside a stage the wide bar is the character's experience.
func _connect_experience() -> void:
	if _stage_charge != null:
		return
	_experience_manager = get_tree().get_first_node_in_group(Groups.EXPERIENCE_MANAGER) as ExperienceManager
	if _experience_manager == null:
		_experience_manager = get_node_or_null("/root/ExperienceManager") as ExperienceManager
	if _experience_manager != null:
		_experience_manager.experience_updated.connect(_on_xp_updated)
		_refresh_xp()
	elif xp_bar != null:
		xp_bar.visible = false


func _connect_arena_time() -> void:
	_arena_time_manager = get_tree().get_first_node_in_group(Groups.ARENA_TIME_MANAGER) as ArenaTimeManager
	if _arena_time_manager == null:
		_arena_time_manager = get_node_or_null("/root/ArenaTimeManager") as ArenaTimeManager
	if _arena_time_manager != null:
		_refresh_time()


## Kills, gold, gems and level.
func _connect_counts() -> void:
	var events := get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("enemy_killed"):
		events.enemy_killed.connect(_refresh_counts)
	var api := get_node_or_null("/root/ApiClient")
	if api != null and api.has_signal("gems_changed"):
		api.gems_changed.connect(func(_g: int) -> void: _refresh_counts())
	_refresh_counts()
	if _level_label != null:
		_level_label.text = str(_character_level())


## Top of the screen, in the spirit of mobile hunting games:
##  [portrait] [life bar        ] [  timer  ]
##             [atk  def  speed ] [gold kills]
##             [spells + recharge]
##  [ wide spell charge bar             level ]
##                                    [ pause ]
func _build_responsive_hud_if_needed() -> void:
	if health_bar != null and xp_bar != null and time_label != null and pause_button != null:
		return

	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.set_script(PixelUI.SAFE_AREA_SCRIPT)
	add_child(safe)

	var root := VBoxContainer.new()
	root.name = "HudRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 6)
	safe.add_child(root)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 6)
	root.add_child(top)
	top.add_child(_build_player_panel())
	top.add_child(_build_stage_panel())
	_build_charge_bar()
	root.add_child(xp_bar)
	root.add_child(_build_pause_row())


## Left side: portrait, life, stats and spells.
func _build_player_panel() -> PanelContainer:
	var left := PixelUI.make_panel(Color(0.08, 0.07, 0.06, 0.82), Vector2.ZERO, PixelUI.GOLD_LINE)
	left.name = "PlayerPanel"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left_row := HBoxContainer.new()
	left_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_row.add_theme_constant_override("separation", 6)
	left.add_child(left_row)
	left_row.add_child(_build_portrait())

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_constant_override("separation", 4)
	_build_health_bar()
	info.add_child(health_bar)

	var stats := HBoxContainer.new()
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_theme_constant_override("separation", 4)
	info.add_child(stats)
	_attack_label = _stat_chip(stats, "battle")
	_defense_label = _stat_chip(stats, "shield")
	_speed_label = _stat_chip(stats, "energy")

	_spell_row = HBoxContainer.new()
	_spell_row.name = "SpellRow"
	_spell_row.custom_minimum_size = Vector2(0, 34)
	_spell_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(_spell_row)
	left_row.add_child(info)
	return left


func _build_portrait() -> Panel:
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_box := StyleBoxFlat.new()
	frame_box.bg_color = Color("#241E19")
	frame_box.border_color = PixelUI.GOLD_LINE
	frame_box.set_border_width_all(3)
	frame_box.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel", frame_box)
	_portrait = TextureRect.new()
	_portrait.name = "Portrait"
	_portrait.position = Vector2(4, 4)
	_portrait.size = Vector2(PORTRAIT - 8, PORTRAIT - 8)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(_portrait)
	return frame


func _build_health_bar() -> void:
	health_bar = ProgressBar.new()
	health_bar.name = "HealthBar"
	health_bar.custom_minimum_size = Vector2(110, 18)
	health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health_bar.show_percentage = false
	PixelUI.style_progress_bar(health_bar, PixelUI.RED)
	_health_text = _outlined(12, Color.WHITE)
	_health_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_health_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_health_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	health_bar.add_child(_health_text)


## Right side: stage timer, gold, kills and gems.
func _build_stage_panel() -> VBoxContainer:
	var right := VBoxContainer.new()
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_theme_constant_override("separation", 4)
	var clock := PixelUI.make_panel(Color(0.08, 0.07, 0.06, 0.82), Vector2(126, 0), PixelUI.GOLD_LINE)
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(clock)
	time_label = _outlined(30, PixelUI.INK)
	time_label.name = "TimeLabel"
	time_label.text = "0:00"
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.add_child(time_label)
	var counts := HBoxContainer.new()
	counts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counts.add_theme_constant_override("separation", 4)
	right.add_child(counts)
	_gold_label = _stat_chip(counts, "gold")
	_kills_label = _stat_chip(counts, "skull")
	var gem_row := HBoxContainer.new()
	gem_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(gem_row)
	_gems_label = _stat_chip(gem_row, "gem")
	_gems_label.name = "GemsLabel"
	return right


## Wide charge bar with the character level at its right end.
func _build_charge_bar() -> void:
	xp_bar = ProgressBar.new()
	xp_bar.name = "ChargeBar"
	xp_bar.custom_minimum_size = Vector2(0, 24)
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.show_percentage = false
	PixelUI.style_progress_bar(xp_bar, PixelUI.BLUE)
	_level_label = _outlined(16, PixelUI.INK)
	_level_label.name = "LevelLabel"
	_level_label.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_level_label.offset_left = -60
	_level_label.offset_right = -8
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	xp_bar.add_child(_level_label)


func _build_pause_row() -> HBoxContainer:
	var pause_row := HBoxContainer.new()
	pause_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_row.alignment = BoxContainer.ALIGNMENT_END
	pause_button = PixelUI.make_button("II", Vector2(50, 46))
	pause_button.name = "PauseButton"
	pause_button.add_theme_font_size_override("font_size", 20)
	pause_button.tooltip_text = "Pausa"
	pause_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	pause_button.custom_minimum_size = Vector2(50, 46)
	pause_row.add_child(pause_button)
	return pause_row


func _outlined(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


func _stat_chip(parent: Container, icon_name: String) -> Label:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.45)
	box.set_corner_radius_all(4)
	box.content_margin_left = 3
	box.content_margin_right = 4
	chip.add_theme_stylebox_override("panel", box)
	parent.add_child(chip)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 3)
	chip.add_child(row)
	row.add_child(PixelUI.make_pixel_icon(icon_name, Vector2(16, 16)))
	var label := _outlined(13, PixelUI.INK)
	label.text = "0"
	row.add_child(label)
	return label


func _on_spell_book_ready(book: StageSpellBook) -> void:
	if _spell_row == null or _spell_bar != null:
		return
	_spell_bar = SpellBarScript.new()
	_spell_row.add_child(_spell_bar)
	_spell_bar.setup(book)


func _set_portrait() -> void:
	if _portrait == null or _player == null:
		return
	var sprite := _player.get_node_or_null("%PlayerTexture") as AnimatedSprite2D
	if sprite == null:
		sprite = _player.find_child("PlayerTexture", true, false) as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		return
	var frames := sprite.sprite_frames
	for anim in ["idle_down", "idle", "walk_down", "walk"]:
		if frames.has_animation(anim) and frames.get_frame_count(anim) > 0:
			_portrait.texture = _trimmed(frames.get_frame_texture(anim, 0))
			return
	var names := frames.get_animation_names()
	if names.size() > 0 and frames.get_frame_count(names[0]) > 0:
		_portrait.texture = _trimmed(frames.get_frame_texture(names[0], 0))


## Sprite frames carry a lot of empty space around the character, so the
## portrait uses only the drawn part, with a pixel of room around it.
func _trimmed(texture: Texture2D) -> Texture2D:
	if texture == null:
		return null
	var image := texture.get_image()
	if image == null:
		return texture
	if image.is_compressed():
		image.decompress()
	var used := image.get_used_rect().grow(2).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if used.size.x <= 0 or used.size.y <= 0:
		return texture
	return ImageTexture.create_from_image(image.get_region(used))


func _refresh_stats() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if _attack_label != null:
		_attack_label.text = str(roundi(float(_player.get("damage_multiplier") if _player.get("damage_multiplier") != null else 1.0) * 100.0))
	if _defense_label != null:
		_defense_label.text = str(roundi(float(_player.get("base_defense") if _player.get("base_defense") != null else 0.0)))
	var movement = _player.get("movement")
	if _speed_label != null and movement != null:
		_speed_label.text = str(int(movement.max_speed))


func _refresh_counts() -> void:
	if _gold_label != null:
		var inventory := get_node_or_null("/root/PlayerInventory")
		_gold_label.text = str(inventory.gold()) if inventory != null else "0"
	if _kills_label != null:
		var events := get_node_or_null("/root/GameEvents")
		_kills_label.text = str(events.stage_kills) if events != null else "0"
	if _gems_label != null:
		var api := get_node_or_null("/root/ApiClient")
		var count: int = int(api.gems) if api != null else -1
		_gems_label.text = str(count) if count >= 0 else "-"


func _character_level() -> int:
	var cm := get_node_or_null("/root/ClassManager")
	var sm := get_node_or_null("/root/SaveManager")
	if cm == null or sm == null or cm.current_class == null:
		return 1
	return int(sm.get_class_stat(cm.current_class.id, "level", 1))


func _process(_delta: float) -> void:
	# Mana regenerates every frame and has no signal, so poll it.
	_refresh_mana()
	_refresh_time()
	_stats_wait -= _delta
	if _stats_wait <= 0.0:
		_stats_wait = 0.5
		_refresh_stats()


func _refresh_health() -> void:
	if _health_component == null:
		return
	if health_bar != null:
		health_bar.max_value = _health_component.max_health
		health_bar.value = _health_component.current_health
	if _health_text != null:
		_health_text.text = "%d/%d" % [ceili(_health_component.current_health), ceili(_health_component.max_health)]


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
	if _level_label != null:
		_level_label.text = str(_character_level())


func _refresh_xp() -> void:
	if _experience_manager == null:
		return
	if xp_bar != null:
		xp_bar.max_value = _experience_manager.target_experience
		xp_bar.value = _experience_manager.current_experience


func _refresh_time() -> void:
	if time_label != null and _arena_time_manager != null:
		if _arena_time_manager.boss_time:
			time_label.text = "Chefe"
			return
		time_label.text = format_seconds_to_string(_time_left())


## The stage clock counts down to the end of the hunt.
func _time_left() -> float:
	if _arena_time_manager == null:
		return 0.0
	var timer := _arena_time_manager.get_node_or_null("Timer") as Timer
	if timer != null:
		return timer.time_left
	return _arena_time_manager.get_time_elapsed()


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
	return "%02d:%02d" % [minutes, remaining_seconds]
