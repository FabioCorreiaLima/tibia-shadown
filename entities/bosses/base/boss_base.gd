extends EnemyBase
class_name BossBase

signal phase_changed(phase_index: int, phase: BossPhaseData)
signal boss_defeated(boss: BossBase)

## Defense, guard spells and element resistance never stop more than this share
## of a hit, so every vocation can bring any boss down.
const MAX_BLOCKED_SHARE := 0.5
## How far the area weapons hit goes past the circle that stops arrows.
const HURTBOX_MARGIN := 4.0

@export var boss_data: BossData

## How much harder it hits at the danger level being played.
var danger_damage := 1.0
var current_phase_index: int = -1
var _bar: BossBar
var _facing := "down"
## Size of the drawn figure on screen (sprite_scale included), set in _fit_sprite.
var figure_size := Vector2.ZERO


func _ready() -> void:
	if boss_data != null:
		enemy_data = boss_data
	super._ready()
	max_blocked_share = MAX_BLOCKED_SHARE
	health_changed.connect(_on_life_changed)
	add_to_group(Groups.BOSS)
	if boss_data != null:
		_fit_sprite()
		_fit_collision()
		_fit_hurtbox()
		_bar = BossBar.new(boss_data.display_name, boss_data.title)
		add_child(_bar)
		_refresh_bar()
	_update_boss_phase()


func _physics_process(delta: float) -> void:
	if boss_data != null:
		_update_boss_phase()
	super._physics_process(delta)
	_face_target()


## The element of the boss's first spell in this phase.
func element() -> int:
	var spells: Array = boss_data.phases[maxi(current_phase_index, 0)].spells if boss_data != null and not boss_data.phases.is_empty() else []
	return spells[0].element if not spells.is_empty() and spells[0] != null else SpellData.Element.PHYSICAL


## Comes out of a rift where it stands.
func arrive() -> void:
	PortalEffects.boss_arrival(self, element(), figure_size.y)


## Weapon hits reach the HealthComponent directly, so the bar and the phases
## follow the life itself.
func _on_life_changed(_current: float, _maximum: float) -> void:
	if _is_dead:
		return
	_update_boss_phase()
	_refresh_bar()


func _on_defeated() -> void:
	super._on_defeated()
	_leave_corpse()
	if _bar != null:
		_bar.queue_free()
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


## Size, tint and place of the drawing: feet on the boss's position and the
## small life bar just over the head.
func _fit_sprite() -> void:
	var visuals := get_node_or_null("Visuals") as Node2D
	if visuals != null:
		visuals.scale = Vector2.ONE * boss_data.sprite_scale
	if character_sprite == null:
		return
	character_sprite.modulate = boss_data.sprite_tint
	var idle := _anim_name("idle")
	var frame := character_sprite.sprite_frames.get_frame_texture(idle, 0) if idle != "" else null
	if frame == null:
		return
	var drawn := _drawn_part(frame)
	figure_size = drawn.size * boss_data.sprite_scale
	character_sprite.position.y = -(drawn.end.y - frame.get_size().y * 0.5) + 2.0
	if health_bar != null:
		health_bar.offset_top = -figure_size.y - 10.0
		health_bar.offset_bottom = -figure_size.y - 4.0


## The part of a frame with a drawing. Monster sheets leave a lot of empty
## space around it (a Tiny RPG orc is 20 px in a 100 px frame), and the boss
## is that sheet drawn bigger.
static func _drawn_part(frame: Texture2D) -> Rect2:
	var image := frame.get_image()
	if image != null and image.get_used_rect().has_area():
		return Rect2(image.get_used_rect())
	return Rect2(Vector2.ZERO, frame.get_size())


## The circle that walks around obstacles.
func _fit_collision() -> void:
	var collision := get_node_or_null("Collision") as CollisionShape2D
	if collision == null or not collision.shape is CircleShape2D:
		return
	# The scene's shape is shared by every boss.
	var circle := collision.shape.duplicate() as CircleShape2D
	circle.radius = clampf(figure_size.x * 0.35, 14.0, 40.0) if figure_size.x > 0.0 else 18.0 * maxf(boss_data.sprite_scale, 1.0)
	collision.shape = circle


## The area weapons hit covers the drawn figure and the whole circle that stops
## arrows, or the ones shot from below would end before reaching it.
func _fit_hurtbox() -> void:
	var hurt_shape := get_node_or_null("HurtboxComponent/Collision") as CollisionShape2D
	var collision := get_node_or_null("Collision") as CollisionShape2D
	if hurt_shape == null or collision == null or not collision.shape is CircleShape2D or figure_size == Vector2.ZERO:
		return
	var rect := RectangleShape2D.new()
	var reach := (collision.shape as CircleShape2D).radius + HURTBOX_MARGIN
	var height := maxf(figure_size.y, reach)
	rect.size = Vector2(maxf(figure_size.x * 0.8, reach * 2.0), height + reach)
	hurt_shape.shape = rect
	hurt_shape.position = Vector2(0.0, (reach - height) * 0.5)


func _refresh_bar() -> void:
	if _bar != null:
		_bar.show_life(current_health / maxf(base_max_health, 1.0))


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
		var candidate := boss_data.phases[index]
		if candidate != null and health_fraction <= candidate.minimum_health_fraction:
			desired_phase = index
	if desired_phase < 0 or desired_phase == current_phase_index:
		return
	current_phase_index = desired_phase
	var phase := boss_data.phases[current_phase_index]
	base_damage_multiplier = maxf(phase.damage_multiplier, 0.0) * danger_damage
	base_movement_multiplier = maxf(phase.movement_multiplier, 0.0)
	if spell_caster != null and not phase.spells.is_empty():
		spell_caster.configure(phase.spells, self, Groups.PLAYER, boss_data.aggro_range)
	if _bar != null:
		_bar.show_phase(phase.phase_name if current_phase_index > 0 else boss_data.title)
	if current_phase_index > 0:
		SpellVisuals.gather_power(self, element(), figure_size.y)
	phase_changed.emit(current_phase_index, phase)
