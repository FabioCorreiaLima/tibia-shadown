extends Area2D
class_name HurtboxComponent
## The part of a character that weapons hit: passes the damage on to the
## HealthComponent and shows the number of every blow it takes, also of spells.

signal hit

@export var health_component: HealthComponent


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	if health_component != null:
		health_component.hurt.connect(_show_number)


func _on_area_entered(area: Area2D) -> void:
	var hitbox := area as HitboxComponent
	if hitbox == null or health_component == null:
		return
	var lost := health_component.damage(health_component.resist(hitbox.damage, hitbox.element), hitbox.element)
	var shooter := Groups.first_player(self) as EntityBase
	if shooter != null:
		shooter.damage_dealt.emit(EntityBase.WEAPON, lost)
	hit.emit()


## A little to the side each time, so the numbers of a volley can be read.
func _show_number(amount: float, element: int) -> void:
	FloatingText.show_damage(get_tree(), global_position + Vector2(randf_range(-10.0, 10.0), -16.0), amount, element)
