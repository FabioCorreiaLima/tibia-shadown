extends Node2D
class_name Bullet

const SPEED := 350.0
const MAX_LIFETIME := 2.0

@onready var texture: Sprite2D = $Visuals/Texture
@onready var hitbox_component: HitboxComponent = $HitboxComponent

var _direction := Vector2.UP
var _lifetime := 0.0
var speed := SPEED
## Sound played where the bullet hits an enemy (CombatSfx), or none.
var hit_sound := ""

func _ready() -> void:
	hitbox_component.collision_mask = 8
	hitbox_component.body_entered.connect(_on_body_entered)

func launch(direction: Vector2, damage: float, element: int) -> void:
	_direction = direction.normalized()
	rotation = _direction.angle() + PI / 2.0
	hitbox_component.damage = damage
	hitbox_component.element = element

func _physics_process(delta: float) -> void:
	global_position += _direction * speed * delta
	_lifetime += delta
	if _lifetime >= MAX_LIFETIME:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group(Groups.ENEMY):
		if not hit_sound.is_empty():
			CombatSfx.play(self, hit_sound, global_position)
		queue_free()
