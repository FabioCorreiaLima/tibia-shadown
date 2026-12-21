extends EnemyBase
class_name BossBase

signal phase_changed(phase_index: int, phase: BossPhaseData)
signal boss_defeated(boss: BossBase)

## Defense, guard spells and element resistance never stop more than this share
## of a hit, so every vocation can bring any boss down.
const MAX_BLOCKED_SHARE := 0.5

@export var boss_data: BossData

var current_phase_index: int = -1
var _bar_layer: CanvasLayer
var _bar: ProgressBar
var _phase_label: Label
var _facing := "down"
## Size of the drawn figure on screen (sprite_scale included), set in _apply_size.
var figure_size := Vector2.ZERO


func _ready() -> void:
	if boss_data != null:
		enemy_data = boss_data
	super._ready()
	health_changed.connect(_on_life_changed)
	add_to_group(Groups.BOSS)
	_apply_size()
	_build_boss_bar()
	_update_boss_phase()


func _physics_process(delta: float) -> void:
	if boss_data != null:
		_update_boss_phase()
	super._physics_process(delta)
	_face_target()


## An element the boss is immune to counts as a strong resistance.
func take_damage(amount: float, element: int = -1) -> float:
	if _is_dead or amount <= 0.0:
		return 0.0
	var result := DamageCalculator.calculate(amount, stats.defense, element, stats.immune_elements)
	return apply_damage(maxf(result.total(), amount * (1.0 - MAX_BLOCKED_SHARE)))


## Weapon hits reach the HealthComponent directly, so the bar and the phases
## follow the life itself.
func _on_life_changed(_current: float, _maximum: float) -> void:
	if _is_dead:
		return
	_update_boss_phase()
	_update_boss_bar()


func _on_defeated() -> void:
	super._on_defeated()
	_leave_corpse()
	if _bar_layer != null:
		_bar_layer.queue_free()
	boss_defeated.emit(self)


## Bosses swing their claws, staffs and heads while they attack.  Sheets
## with one row per direction (idledown, walkleft, ...) work too.
func _play_animation(moving: bool) -> void:
	if character_sprite == null or character_sprite.sprite_frames == null:
		return
	var base := "walk" if moving else "idle"
	if state == StateMachine.State.ATTACKING and _anim_name("attack") != "":
		base = "attack"
	var animation_name := _anim_name(base)
	if animation_name != "" and character_sprite.animation != animation_name:
		character_sprite.play(animation_name)


## The animation to play for "idle", "walk", "attack" or "death": the plain
## name, or the one for the side the boss is facing.
func _anim_name(base: String) -> String:
	if character_sprite == null or character_sprite.sprite_frames == null:
		return ""
	var frames := character_sprite.sprite_frames
	if frames.has_animation(base):
		return base
	var directional := base + _facing
	return directional if frames.has_animation(directional) else ""


func _face_target() -> void:
	if character_sprite == null or _is_dead:
		return
	var target := _find_target()
	if target == null:
		return
	var offset := target.global_position - global_position
	if absf(offset.x) > 4.0:
		character_sprite.flip_h = offset.x < 0.0 and character_sprite.sprite_frames != null \
			and character_sprite.sprite_frames.has_animation("idle")
	if absf(offset.x) >= absf(offset.y):
		_facing = "left" if offset.x < 0.0 else "right"
	else:
		_facing = "up" if offset.y < 0.0 else "down"


func _apply_size() -> void:
	if boss_data == null:
		return
	var visuals := get_node_or_null("Visuals") as Node2D
	if visuals != null:
		visuals.scale = Vector2.ONE * boss_data.sprite_scale
	if character_sprite != null:
		character_sprite.modulate = boss_data.sprite_tint
	if character_sprite != null and character_sprite.sprite_frames != null:
		var idle := _anim_name("idle")
		var frame := character_sprite.sprite_frames.get_frame_texture(idle, 0) if idle != "" else null
		if frame != null:
			# Measure the drawn figure, not the frame: monster sheets leave a
			# lot of empty space around it (a Tiny RPG orc is 20 px in a
			# 100 px frame), and the boss is that sheet drawn bigger.
			var frame_size := frame.get_size()
			var used := Rect2(Vector2.ZERO, frame_size)
			var image := frame.get_image()
			if image != null and image.get_used_rect().size != Vector2i.ZERO:
				used = Rect2(image.get_used_rect())
			figure_size = used.size * boss_data.sprite_scale
			# Feet on the boss's position, health bar just over the head.
			character_sprite.position.y = -(used.end.y - frame_size.y * 0.5) + 2.0
			if health_bar != null:
				health_bar.offset_top = -figure_size.y - 10.0
				health_bar.offset_bottom = -figure_size.y - 4.0
	var shape := get_node_or_null("Collision") as CollisionShape2D
	if shape != null and shape.shape is CircleShape2D:
		var circle := (shape.shape as CircleShape2D).duplicate() as CircleShape2D
		var radius := 18.0 * maxf(boss_data.sprite_scale, 1.0)
		if figure_size.x > 0.0:
			radius = clampf(figure_size.x * 0.35, 14.0, 40.0)
		circle.radius = radius
		shape.shape = circle
	_fit_hurtbox()


## The area weapons hit covers the drawn figure.
func _fit_hurtbox() -> void:
	var hurt_shape := get_node_or_null("HurtboxComponent/Collision") as CollisionShape2D
	if hurt_shape == null or figure_size == Vector2.ZERO:
		return
	var rect := RectangleShape2D.new()
	rect.size = Vector2(maxf(figure_size.x * 0.8, 24.0), maxf(figure_size.y, 24.0))
	hurt_shape.shape = rect
	hurt_shape.position = Vector2(0.0, -rect.size.y * 0.5)


## A wide bar at the top of the screen with the boss name and current phase.
func _build_boss_bar() -> void:
	if boss_data == null or not is_inside_tree():
		return
	_bar_layer = CanvasLayer.new()
	_bar_layer.layer = 5
	_bar_layer.name = "BossBar"
	var holder := VBoxContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	holder.anchor_left = 0.15
	holder.anchor_right = 0.85
	holder.offset_left = 0.0
	holder.offset_right = 0.0
	holder.offset_top = 152.0  # below the game HUD
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_constant_override("separation", 2)
	_bar_layer.add_child(holder)
	var name_label := Label.new()
	name_label.text = boss_data.display_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_color_override("font_color", Color("#F2D27A"))
	name_label.add_theme_color_override("font_outline_color", Color("#140E16"))
	name_label.add_theme_constant_override("outline_size", 6)
	name_label.add_theme_font_size_override("font_size", 18)
	holder.add_child(name_label)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 14)
	_bar.show_percentage = false
	_bar.max_value = 1.0
	var back := StyleBoxFlat.new()
	back.bg_color = Color("#1E1418")
	back.border_color = Color("#8A6A3A")
	back.set_border_width_all(2)
	back.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#B8323A")
	fill.set_corner_radius_all(2)
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	holder.add_child(_bar)
	_phase_label = Label.new()
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_label.add_theme_color_override("font_color", Color("#E8D2B0"))
	_phase_label.add_theme_color_override("font_outline_color", Color("#140E16"))
	_phase_label.add_theme_constant_override("outline_size", 4)
	_phase_label.add_theme_font_size_override("font_size", 13)
	_phase_label.text = boss_data.title
	holder.add_child(_phase_label)
	add_child(_bar_layer)
	_update_boss_bar()


func _update_boss_bar() -> void:
	if _bar != null:
		_bar.value = current_health / maxf(base_max_health, 1.0)


## The body stays behind for a moment and plays its death animation.
func _leave_corpse() -> void:
	var death := _anim_name("death")
	if death == "":
		return
	var parent := get_parent()
	if parent == null:
		return
	var corpse := AnimatedSprite2D.new()
	corpse.sprite_frames = character_sprite.sprite_frames
	corpse.flip_h = character_sprite.flip_h
	corpse.modulate = character_sprite.modulate
	corpse.scale = Vector2.ONE * (boss_data.sprite_scale if boss_data != null else 1.0)
	corpse.position = character_sprite.position * corpse.scale
	corpse.global_position = global_position + corpse.position
	corpse.animation_finished.connect(corpse.queue_free)
	parent.add_child.call_deferred(corpse)
	corpse.play.call_deferred(death)


func _update_boss_phase() -> void:
	if _is_dead or boss_data == null or boss_data.phases.is_empty() or base_max_health <= 0.0:
		return
	var health_fraction := current_health / base_max_health
	var desired_phase := -1
	for index in range(boss_data.phases.size()):
		var phase := boss_data.phases[index]
		if phase != null and health_fraction <= phase.minimum_health_fraction:
			desired_phase = index
	if desired_phase < 0 or desired_phase == current_phase_index:
		return
	current_phase_index = desired_phase
	var phase := boss_data.phases[current_phase_index]
	base_damage_multiplier = maxf(phase.damage_multiplier, 0.0)
	base_movement_multiplier = maxf(phase.movement_multiplier, 0.0)
	if spell_caster != null and not phase.spells.is_empty():
		spell_caster.configure(phase.spells, self, Groups.PLAYER, boss_data.aggro_range)
	if _phase_label != null:
		_phase_label.text = phase.phase_name if current_phase_index > 0 else boss_data.title
	phase_changed.emit(current_phase_index, phase)
