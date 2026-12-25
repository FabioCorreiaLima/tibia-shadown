extends Node2D
## What is seen and heard when a monster dies: its body (Corpse) and a sound.

@export var health_component: HealthComponent
@export var sprite: Node2D


func _ready() -> void:
	health_component.died.connect(on_died)


func on_died() -> void:
	var entity := owner as Node2D
	var entities := get_tree().get_first_node_in_group(Groups.ENTITIES_LAYER)
	if entity == null or entities == null:
		return
	Corpse.leave(sprite, entities, entity.global_position)
	CombatSfx.play(self, "monster_death", entity.global_position)
