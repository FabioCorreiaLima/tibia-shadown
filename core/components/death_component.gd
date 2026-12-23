extends Node2D
## What is seen and heard when a monster dies: its body (Corpse) and a sound.

@export var health_component: HealthComponent
@export var sprite: Node2D

@onready var hit_random_audio_player: RandomStreamPlayer2DComponent = $HitRandomAudioPlayerComponent


func _ready() -> void:
	health_component.died.connect(on_died)


func on_died() -> void:
	var entity := owner as Node2D
	var entities := get_tree().get_first_node_in_group(Groups.ENTITIES_LAYER)
	if entity == null or entities == null:
		return
	var feet := entity.global_position
	Corpse.leave(sprite, entities, feet)
	# The sound outlives the monster.
	get_parent().remove_child(self)
	entities.add_child(self)
	global_position = feet
	hit_random_audio_player.finished.connect(queue_free)
	hit_random_audio_player.play_random()
