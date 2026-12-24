class_name TownHurtArea
extends Area2D
## What the player's spells and weapons hit in the town: the training dummies
## and the monsters of the invasion. Weapon attacks arrive as HitboxComponent
## areas, like on the monsters of a stage.

const WEAPONS_MASK := 4


## Gives `body` its solid circle and, around it, the area that calls `on_hit`.
static func add_to(body: CollisionObject2D, body_radius: float, area: Rect2, on_hit: Callable) -> void:
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	body.add_child(_collision(circle, Vector2.ZERO))
	var hurt := TownHurtArea.new()
	hurt.name = "HurtArea"
	hurt.collision_layer = 0
	hurt.collision_mask = WEAPONS_MASK
	var box := RectangleShape2D.new()
	box.size = area.size
	hurt.add_child(_collision(box, area.get_center()))
	hurt.area_entered.connect(on_hit)
	body.add_child(hurt)


static func _collision(shape: Shape2D, at: Vector2) -> CollisionShape2D:
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = at
	return collision
