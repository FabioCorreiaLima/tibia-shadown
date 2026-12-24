class_name Corpse
extends Node2D
## What a dead creature leaves for a moment: its body, which goes away
## pixel by pixel where it stood. One with a death animation plays it first.

const DISSOLVE := preload("res://effects/corpse/dissolve.gdshader")
const SIDES: Array[String] = ["down", "left", "right", "up"]
const DISSOLVE_SECONDS := 0.6

var _sprite: Node2D
## True when the drawing has a death of its own, played before it goes.
var _dies_by_itself := false


## Leaves the body of the creature drawn by `source` in `layer`. `feet` is where
## it stood.
static func leave(source: Node2D, layer: Node, feet: Vector2) -> void:
	var corpse := Corpse.new()
	if source is AnimatedSprite2D:
		corpse._sprite = corpse._animated(source as AnimatedSprite2D)
	else:
		corpse._sprite = corpse._still(source as Sprite2D)
	corpse._sprite.transform = Transform2D(0.0, -feet) * source.global_transform
	corpse._sprite.modulate = source.modulate
	corpse._sprite.texture_filter = source.texture_filter
	corpse.add_child(corpse._sprite)
	corpse.position = layer.global_transform.affine_inverse() * feet if layer is Node2D else feet
	# The creature dies in the middle of the physics step.
	layer.add_child.call_deferred(corpse)


func _ready() -> void:
	var fade := ShaderMaterial.new()
	fade.shader = DISSOLVE
	fade.set_shader_parameter("gone", 0.0)
	_sprite.material = fade
	var end := create_tween()
	if _dies_by_itself:
		var body := _sprite as AnimatedSprite2D
		body.play()
		end.tween_interval(body.sprite_frames.get_frame_count(body.animation) / body.sprite_frames.get_animation_speed(body.animation))
	end.tween_property(fade, "shader_parameter/gone", 1.0, DISSOLVE_SECONDS)
	end.tween_callback(queue_free)


func _animated(source: AnimatedSprite2D) -> AnimatedSprite2D:
	var body := AnimatedSprite2D.new()
	body.sprite_frames = source.sprite_frames
	body.offset = source.offset
	body.flip_h = source.flip_h
	var death := _pose(source, "death")
	_dies_by_itself = not death.is_empty()
	# Standing, and not the white frame of the last hit.
	var pose := _pose(source, "idle") if death.is_empty() else death
	body.animation = pose if not pose.is_empty() else String(source.animation)
	return body


func _still(source: Sprite2D) -> Sprite2D:
	var body := Sprite2D.new()
	body.texture = source.texture
	body.offset = source.offset
	body.flip_h = source.flip_h
	return body


## The animation of this name for the side the creature faces and the size it is
## ("smalldeathleft"), or the one without sides; empty when it has none.
static func _pose(source: AnimatedSprite2D, pose: String) -> String:
	var playing := String(source.animation)
	var prefix := "small" if playing.begins_with("small") else ""
	for side in SIDES:
		if playing.ends_with(side) and source.sprite_frames.has_animation(prefix + pose + side):
			return prefix + pose + side
	return pose if source.sprite_frames.has_animation(pose) else ""
