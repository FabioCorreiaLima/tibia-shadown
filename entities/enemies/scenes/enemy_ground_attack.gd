extends Area2D
class_name EnemyGroundAttack

const VINE_TEXTURE: Texture2D = preload("res://entities/enemies/sprites/bushmagevines.png")
const VINE_FRAME_SIZE := Vector2i(150, 150)
const DAMAGE_FRAME := 4

## Cut from the sheet once and shared by every vine.
static var _vine_frames: SpriteFrames

var _direction := "down"
var _damage := 1.0
var _element := -1
var _tint := Color.WHITE
## The name of the monster, which may be dead when the vine hits.
var _attacker := ""
var _has_damaged := false

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

func configure(direction: Vector2, damage: float, element: int, tint: Color, attacker: String) -> void:
	_direction = AnimationComponent.direction_suffix(direction)
	_damage = damage
	_element = element
	_tint = tint
	_attacker = attacker

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	if _vine_frames == null:
		_vine_frames = _make_vine_frames()
	_sprite.sprite_frames = _vine_frames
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
		if body.is_in_group(Groups.PLAYER):
			AnimatedEnemy.strike(body, _damage, _element, _attacker)

static func _make_vine_frames() -> SpriteFrames:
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
