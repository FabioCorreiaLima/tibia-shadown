class_name HudPlayerPanel
extends MarginContainer
## Left side of the stage HUD: portrait, life, attack/defense/speed and the
## spells of this stage.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SpellBarScript = preload("res://ui/scenes/stage_spell_bar.gd")
const PORTRAIT_SIZE := 70.0
## Standing still, facing the player: every class has it.
const PORTRAIT_ANIMATION := &"idledown"
## Attack, defense and speed change with items and spells and have no
## signal, so they are read again this often.
const STATS_INTERVAL := 0.5

var _player: PlayerBase
var _health: HealthComponent
var _portrait: TextureRect
var _health_bar: ProgressBar
var _health_text: Label
var _attack_label: Label
var _defense_label: Label
var _speed_label: Label
var _spell_row: HBoxContainer
var _stats_wait := 0.0


func _init() -> void:
	name = "PlayerPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := HudParts.panel()
	add_child(panel)
	var row := HudParts.passive(HBoxContainer.new(), 6)
	panel.add_child(row)
	row.add_child(_build_portrait())

	var info := HudParts.passive(VBoxContainer.new(), 4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	info.add_child(_build_health_bar())
	var stats := HudParts.passive(HBoxContainer.new(), 4)
	info.add_child(stats)
	_attack_label = HudParts.stat_chip(stats, "battle")
	_defense_label = HudParts.stat_chip(stats, "shield")
	_speed_label = HudParts.stat_chip(stats, "energy")
	_spell_row = HBoxContainer.new()
	_spell_row.name = "SpellRow"
	_spell_row.custom_minimum_size = Vector2(0, 34)
	_spell_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(_spell_row)


func _process(delta: float) -> void:
	_stats_wait -= delta
	if _stats_wait <= 0.0:
		_stats_wait = STATS_INTERVAL
		_refresh_stats()


func show_player(player: PlayerBase) -> void:
	_player = player
	_health = player.get_node("HealthComponent") as HealthComponent
	_health.health_changed.connect(_refresh_health)
	_refresh_health()
	_refresh_portrait()
	_refresh_stats.call_deferred()


func show_spells(book: StageSpellBook) -> void:
	if _spell_row.get_child_count() > 0:
		return
	var bar := SpellBarScript.new()
	_spell_row.add_child(bar)
	bar.setup(book)


func _refresh_health() -> void:
	_health_bar.max_value = _health.max_health
	_health_bar.value = _health.current_health
	var color := FantasySkin.life_color(_health.get_health_percent())
	var fill := _health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	fill.bg_color = color
	fill.border_color = color.lightened(0.45)
	_health_text.text = "%d/%d" % [ceili(_health.current_health), ceili(_health.max_health)]


func _refresh_stats() -> void:
	if not is_instance_valid(_player):
		return
	_attack_label.text = str(roundi(_player.damage_multiplier * 100.0))
	_defense_label.text = str(roundi(_player.base_defense))
	_speed_label.text = str(int(_player.movement.max_speed))


func _refresh_portrait() -> void:
	var sprite := _player.get_node_or_null("%PlayerTexture") as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		return
	if sprite.sprite_frames.has_animation(PORTRAIT_ANIMATION):
		_portrait.texture = _trimmed(sprite.sprite_frames.get_frame_texture(PORTRAIT_ANIMATION, 0))


## Sprite frames carry a lot of empty space around the character, so the
## portrait uses only the drawn part, with a little room around it.
static func _trimmed(texture: Texture2D) -> Texture2D:
	var image := texture.get_image() if texture != null else null
	if image == null:
		return texture
	if image.is_compressed():
		image.decompress()
	var used := image.get_used_rect().grow(2).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	return ImageTexture.create_from_image(image.get_region(used)) if used.has_area() else texture


func _build_portrait() -> Panel:
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#241E19")
	style.border_color = PixelUI.GOLD_LINE
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel", style)
	_portrait = TextureRect.new()
	_portrait.name = "Portrait"
	_portrait.position = Vector2(4, 4)
	_portrait.size = Vector2(PORTRAIT_SIZE - 8, PORTRAIT_SIZE - 8)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(_portrait)
	return frame


func _build_health_bar() -> ProgressBar:
	_health_bar = ProgressBar.new()
	_health_bar.name = "HealthBar"
	_health_bar.custom_minimum_size = Vector2(110, 18)
	_health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_health_bar.show_percentage = false
	PixelUI.style_progress_bar(_health_bar, PixelUI.RED)
	_health_text = HudParts.centered_over(_health_bar, HudParts.outlined_label(12, Color.WHITE))
	return _health_bar
