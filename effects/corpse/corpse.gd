class_name Corpse
extends Node2D
## What a dead creature leaves for a moment: its body falls where it stood, lies
## there and fades. One with a death animation plays it; any other dies the way
## its kind of body does (DeathStyle).

const DISSOLVE := preload("res://effects/corpse/dissolve.gdshader")
const SIDES: Array[String] = ["down", "left", "right", "up"]
const DUST := "res://abilities/spells/knight/effects/dust_hit.png"
const LYING := PI * 0.5
const LIE_SECONDS := 0.45
const DISSOLVE_SECONDS := 0.45

var _sprite: Node2D
## Empty when the drawing has its own death.
var _style: StringName = DeathStyle.TOPPLE
var _ground := 0.0
## How tall the body stands.
var _height := 0.0

static var _drawn: Dictionary = {}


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
	_ground = position.y
	if _sprite is AnimatedSprite2D:
		_height = drawn_rect(_texture()).size.y * absf(_sprite.scale.y)
	var fade := ShaderMaterial.new()
	fade.shader = DISSOLVE
	fade.set_shader_parameter("gone", 0.0)
	_sprite.material = fade
	var end := create_tween()
	var lie_seconds := LIE_SECONDS
	match _style:
		"":
			var body := _sprite as AnimatedSprite2D
			body.play()
			lie_seconds = 0.0
			end.tween_interval(body.sprite_frames.get_frame_count(body.animation) / body.sprite_frames.get_animation_speed(body.animation))
		DeathStyle.TOPPLE: _topple(end)
		DeathStyle.FLIP: _flip(end)
		DeathStyle.MELT: _melt(end)
		_: _break_apart(end)
	end.tween_interval(lie_seconds)
	end.tween_property(fade, "shader_parameter/gone", 1.0, DISSOLVE_SECONDS)
	end.tween_callback(queue_free)


## Leans back from the blow, falls to its side and settles.
func _topple(end: Tween) -> void:
	var side := _fall_side()
	end.tween_property(self, "rotation", -0.2 * side, 0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	end.tween_property(self, "rotation", LYING * side, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	end.tween_callback(_dust.bind(side * _height * 0.5))
	end.tween_property(self, "rotation", (LYING - 0.14) * side, 0.07)
	end.tween_property(self, "rotation", LYING * side, 0.07)


## A hop that turns it upside down.
func _flip(end: Tween) -> void:
	end.tween_method(func(share: float) -> void:
		scale.y = cos(share * PI)
		position.y = _ground - sin(share * PI) * _height * 0.6 - share * _height, 0.0, 1.0, 0.34)
	end.tween_callback(_dust.bind(0.0))
	end.tween_property(self, "position:y", _ground - _height - 3.0, 0.06)
	end.tween_property(self, "position:y", _ground - _height, 0.06)


## Shakes and spreads on the ground.
func _melt(end: Tween) -> void:
	end.tween_property(self, "scale", Vector2(0.85, 1.2), 0.1)
	end.tween_property(self, "scale", Vector2(1.45, 0.4), 0.18).set_ease(Tween.EASE_IN)
	end.tween_property(self, "scale", Vector2(1.7, 0.2), 0.35).set_ease(Tween.EASE_OUT)


func _break_apart(end: Tween) -> void:
	var pieces := CorpsePieces.new()
	pieces.setup(_sprite as AnimatedSprite2D, _texture(), drawn_rect(_texture()), _style == DeathStyle.VANISH)
	pieces.material = _sprite.material
	add_child(pieces)
	_sprite.hide()
	end.tween_interval(0.5)


## Away from where it looks; one seen from the front falls to either side.
func _fall_side() -> float:
	var pose := String((_sprite as AnimatedSprite2D).animation) if _sprite is AnimatedSprite2D else ""
	if pose.ends_with("left"):
		return 1.0
	if pose.ends_with("right"):
		return -1.0
	return 1.0 if randf() < 0.5 else -1.0


func _dust(aside: float) -> void:
	PixelEffect.start(PixelEffect.add(get_parent(), PixelEffect.frames(DUST, false), Vector2(position.x + aside, _ground)))


func _texture() -> Texture2D:
	var body := _sprite as AnimatedSprite2D
	return body.sprite_frames.get_frame_texture(body.animation, 0)


## The part of a frame with something drawn. Reading a picture is slow: once each.
static func drawn_rect(texture: Texture2D) -> Rect2:
	var key := texture.get_instance_id()
	if not _drawn.has(key):
		_drawn[key] = Rect2(texture.get_image().get_used_rect())
	return _drawn[key]


func _animated(source: AnimatedSprite2D) -> AnimatedSprite2D:
	var body := AnimatedSprite2D.new()
	body.sprite_frames = source.sprite_frames
	body.offset = source.offset
	body.flip_h = source.flip_h
	var death := _pose(source, "death")
	_style = DeathStyle.of(source.sprite_frames) if death.is_empty() else &""
	# Standing, and not the white frame of the last hit.
	var pose := _pose(source, "idle") if death.is_empty() else death
	body.animation = pose if not pose.is_empty() else String(source.animation)
	if _style == DeathStyle.FLIP:
		_show_side(body)
	return body


## A beast on its back is only seen well from the side.
func _show_side(body: AnimatedSprite2D) -> void:
	if body.sprite_frames.has_animation(&"idleleft") and not String(body.animation).ends_with("right"):
		body.animation = &"idleleft"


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
