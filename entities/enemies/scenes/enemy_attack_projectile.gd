extends Area2D
class_name EnemyAttackProjectile

@export var lifetime := 4.0

var _direction := Vector2.ZERO
var _damage := 1.0
var _element := -1
## The name of the monster, which may be dead when the shot arrives.
var _attacker := ""
var _speed := 220.0
var _sprite_frames: SpriteFrames
var _tint := Color.WHITE
var _visual_scale := 1.0
## The art points right and turns to where it flies.
var _turns := false
var _hit_radius := 6.0
var _spent := false

@onready var _visual: AnimatedSprite2D = $Visual
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D

func configure(
	direction: Vector2,
	damage: float,
	element: int,
	attacker: String,
	tint: Color,
	profile: EnemyAttackProfile
) -> void:
	_direction = direction.normalized()
	_damage = damage
	_element = element
	_attacker = attacker
	_tint = tint
	_sprite_frames = profile.projectile_frames()
	_visual_scale = profile.projectile_scale
	_hit_radius = profile.projectile_hit_radius
	_speed = profile.projectile_speed
	_turns = profile.projectile_turns()

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if _sprite_frames == null or not _sprite_frames.has_animation("projectile"):
		push_error("Enemy projectile requires projectile SpriteFrames.")
		queue_free()
		return
	_visual.sprite_frames = _sprite_frames
	_visual.play("projectile")
	_visual.modulate = _tint
	_visual.scale = Vector2.ONE * _visual_scale
	if _turns:
		_visual.rotation = _direction.angle()
	var circle := _collision_shape.shape.duplicate() as CircleShape2D
	circle.radius = _hit_radius
	_collision_shape.shape = circle
	get_tree().create_timer(lifetime, false).timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
	global_position += _direction * _speed * delta

func _on_body_entered(body: Node2D) -> void:
	if _spent:
		return
	if not body.is_in_group(Groups.PLAYER):
		return

	_spent = true
	StageEnemy.strike(body, _damage, _element, _attacker)
	queue_free()
