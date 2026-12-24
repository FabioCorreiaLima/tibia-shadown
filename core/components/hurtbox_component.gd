extends Area2D
class_name HurtboxComponent
## The part of a character that weapons hit: passes the damage on to the
## HealthComponent and shows the number.

signal hit

@export var health_component: HealthComponent


func _ready() -> void:
	area_entered.connect(_on_area_entered)


func _on_area_entered(area: Area2D) -> void:
	var hitbox := area as HitboxComponent
	if hitbox == null or health_component == null:
		return
	var amount := health_component.resist(hitbox.damage, hitbox.element)
	health_component.damage(amount)
	FloatingText.show_damage(get_tree(), global_position + Vector2.UP * 16, amount)
	hit.emit()
