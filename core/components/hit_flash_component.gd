class_name HitFlashComponent
extends Node
## Makes a character blink white when hurt, and draws the outline around it.

@export var health_component: HealthComponent
@export var sprite: CanvasItem
@export var hit_flash_material: ShaderMaterial

var hit_flash_tween: Tween

func _ready() -> void:
	health_component.health_decreased.connect(on_health_decreased_changed)
	sprite.material = hit_flash_material

func on_health_decreased_changed() -> void:
	if hit_flash_tween != null && hit_flash_tween.is_valid():
		hit_flash_tween.kill()
	
	(sprite.material as ShaderMaterial).set_shader_parameter('lerp_percent', 1.0)
	hit_flash_tween = create_tween()
	hit_flash_tween.tween_property(
		sprite.material, 'shader_parameter/lerp_percent', 0.0, .25
	).set_ease(
		Tween.EASE_IN
	).set_trans(
		Tween.TRANS_CUBIC
	)


## `width` pixels of the game around the drawing, whatever its scale.
func show_outline(color: Color, width: float = 1.5) -> void:
	var outlined := sprite.material as ShaderMaterial
	outlined.set_shader_parameter("outline_color", color)
	outlined.set_shader_parameter("outline_width", width / absf((sprite as Node2D).global_scale.y))
