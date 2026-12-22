extends Node2D

@export var health_component: HealthComponent
@export var sprite: CanvasItem

@onready var particles_generator: GPUParticles2D = $GPUParticles2D
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var hit_random_audio_player: RandomStreamPlayer2DComponent = $HitRandomAudioPlayerComponent

func _ready() -> void:
	health_component.died.connect(on_died)


func on_died() -> void:
	if owner == null || not owner is Node2D:
		return
	
	var entity: Node2D = owner
	var spawn_position := entity.global_position
	var death_texture := _get_sprite_texture()
	if death_texture == null:
		push_error("DeathComponent could not read the dying sprite texture.")
		return
	particles_generator.texture = death_texture
	
	var entities := get_tree().get_first_node_in_group(Groups.ENTITIES_LAYER)
	get_parent().remove_child(self)
	entities.add_child(self)
	
	global_position = spawn_position
	animation_player.play('default')
	hit_random_audio_player.play_random()
	
func _get_sprite_texture() -> Texture2D:
	if sprite is Sprite2D:
		return (sprite as Sprite2D).texture
	if sprite is AnimatedSprite2D:
		var animated_sprite := sprite as AnimatedSprite2D
		if animated_sprite.sprite_frames != null:
			return animated_sprite.sprite_frames.get_frame_texture(
				animated_sprite.animation,
				animated_sprite.frame
			)
	return null

