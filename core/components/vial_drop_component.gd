extends Node
class_name VialDropComponent
## Leaves the experience of a monster where it died.

@export_range(0, 1) var drop_percent: float = .5
@export var health_component: HealthComponent
@export var vial_scene: PackedScene


func _ready() -> void:
	health_component.died.connect(_on_died)


func _on_died() -> void:
	# The creature of the day always leaves experience, and more of it.
	var creature: float = ApiClient.daily.experience_multiplier((owner as AnimatedEnemy).family) if owner is AnimatedEnemy else 1.0
	if creature <= 1.0 and randf() > _chance():
		return
	var vial := vial_scene.instantiate() as Node2D
	# Higher danger levels make every vial worth more.
	vial.set("amount", creature * ApiClient.danger.experience_multiplier())
	Groups.entities_layer(self).add_child(vial)
	vial.global_position = (owner as Node2D).global_position


## The Faro de Caçador talent makes monsters leave experience more often.
func _chance() -> float:
	return drop_percent + float(TalentTree.current_bonuses().get("vial_drop", 0.0))
