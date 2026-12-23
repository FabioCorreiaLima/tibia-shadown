class_name Corpse
extends Node2D
## What a dead creature leaves for a moment: it falls where it stood and turns to
## ash. One with a death animation plays it; any other sinks to the ground.

const DISSOLVE := preload("res://effects/corpse/dissolve.gdshader")
const SIDES: Array[String] = ["down", "left", "right", "up"]
const FALL_SECONDS := 0.22
const FALLEN := Vector2(1.15, 0.6)
const DISSOLVE_SECONDS := 0.5

var _sprite: Node2D
var _falls_by_itself := true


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
	var ash := ShaderMaterial.new()
	ash.shader = DISSOLVE
	ash.set_shader_parameter("gone", 0.0)
	_sprite.material = ash
	var end := create_tween()
	if _falls_by_itself:
		end.tween_property(self, "scale", FALLEN, FALL_SECONDS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	else:
		var body := _sprite as AnimatedSprite2D
		body.play()
		end.tween_interval(body.sprite_frames.get_frame_count(body.animation) / body.sprite_frames.get_animation_speed(body.animation))
	end.tween_property(ash, "shader_parameter/gone", 1.0, DISSOLVE_SECONDS)
	end.tween_callback(queue_free)


func _animated(source: AnimatedSprite2D) -> AnimatedSprite2D:
	var body := AnimatedSprite2D.new()
	body.sprite_frames = source.sprite_frames
	body.offset = source.offset
	body.flip_h = source.flip_h
	var death := _pose(source, "death")
	_falls_by_itself = death.is_empty()
	# Standing, and not the white frame of the last hit.
	var pose := _pose(source, "idle") if _falls_by_itself else death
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
