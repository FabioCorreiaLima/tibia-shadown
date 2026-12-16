extends Node
class_name EnemyAnimationController

## Controlador de animação dos inimigos.
## Extrai a lógica de animação do EnemyBase para um componente separado.

@onready var visuals: Node2D = get_node_or_null("Visuals")

var character_sprite: AnimatedSprite2D
var _facing_direction: String = "down"

signal animation_finished

func _ready() -> void:
	if character_sprite == null:
		character_sprite = get_node_or_null("Visuals/Texture") as AnimatedSprite2D

## Reproduz a animação de movimento ou idle com base se está se movendo.
func play_animation(moving: bool) -> void:
	if character_sprite == null or character_sprite.sprite_frames == null:
		return

	var animation_name := "walk" if moving else "idle"
	if character_sprite.sprite_frames.has_animation(animation_name) \
		and character_sprite.animation != animation_name:
		character_sprite.play(animation_name)

## Define a direção do inimigo para animações direcionais.
func set_facing_direction(direction: Vector2) -> void:
	if absf(direction.x) > absf(direction.y):
		_facing_direction = "right" if direction.x >= 0.0 else "left"
	else:
		_facing_direction = "down" if direction.y >= 0.0 else "up"

## Retorna a direção atual de facing.
func get_facing_direction() -> String:
	return _facing_direction
