extends Area2D
class_name EnemyGroundAttack

const VINE_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/bushmagevines.png")
const VINE_FRAME_SIZE := Vector2i(150, 150)
const DAMAGE_FRAME := 4

var _direction := "down"
var _damage := 1
var _tint := Color.WHITE
var _has_damaged := false

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

func configure(direction: Vector2, damage: int, tint: Color) -> void:
	_direction = _direction_suffix(direction)
	_damage = damage
	_tint = tint

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_sprite.sprite_frames = _make_vine_frames()
	_sprite.modulate = _tint
	_sprite.scale = Vector2.ONE * 0.7
	_sprite.frame_changed.connect(_on_frame_changed)
	_sprite.animation_finished.connect(queue_free)
	_sprite.play("vine" + _direction)

func _on_frame_changed() -> void:
	if _has_damaged or _sprite.frame != DAMAGE_FRAME:
		return
	_has_damaged = true
	for body in get_overlapping_bodies():
		if not body.is_in_group(Groups.PLAYER):
			continue
		var health_component := body.get_node_or_null("HealthComponent") as HealthComponent
		if health_component == null:
			push_error("Vine attack found a player without a HealthComponent.")
			continue
		health_component.damage(_damage)

func _make_vine_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var row_by_direction := {
		"down": 3,
		"left": 2,
		"right": 1,
		"up": 0
	}
	for direction in row_by_direction:
		var animation_name: String = "vine" + str(direction)
		frames.add_animation(animation_name)
		frames.set_animation_speed(animation_name, 5.0)
		frames.set_animation_loop(animation_name, false)
		var row: int = row_by_direction[direction]
		for column in range(6):
			var frame := AtlasTexture.new()
			frame.atlas = VINE_TEXTURE
			frame.region = Rect2(
				Vector2(column * VINE_FRAME_SIZE.x, row * VINE_FRAME_SIZE.y),
				VINE_FRAME_SIZE
			)
			frames.add_frame(animation_name, frame)
	return frames

func _direction_suffix(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x >= 0.0 else "left"
	return "down" if direction.y >= 0.0 else "up"
