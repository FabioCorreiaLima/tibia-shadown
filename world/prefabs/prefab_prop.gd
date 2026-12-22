extends Node2D
class_name PrefabProp
## A reusable object for stages and the town: a tree, a crate, a brazier...
## Each one is a scene in world/prefabs/props/ (made by
## tools/world/build_prefabs.py) with
##   Sprite  the art, drawn with its foot on this node's position, so a
##           prefab stands where you drop it and y-sorts like a creature
##   Solid   an optional StaticBody2D on layer 1 around the foot, which the
##           player, monsters and spawn checks treat as a wall
## Drop one into any y-sorted node (a stage's Entities, the town) and it
## lights up or sways by itself.

## Colour of the soft light drawn over the prop; leave alpha at 0 for none.
@export var light_color := Color(0, 0, 0, 0)
## How far above the foot the light sits, in pixels.
@export var light_height := 0.0
## Size of the light; 1 is about 48 pixels across.
@export var light_size := 1.0
## Flicker like a flame instead of pulsing slowly.
@export var light_flicker := false
## How far the top leans when it sways in the wind; 0 keeps it still.
@export var sway := 0.0
## Frames a second when the art is a strip of frames (Sprite.hframes); 0 = still.
@export var frame_rate := 0.0

static var _glow_texture: Texture2D


func is_animated() -> bool:
	return light_color.a > 0.0 or sway > 0.0 or frame_rate > 0.0


func _ready() -> void:
	if light_color.a > 0.0:
		_add_light()
	var sprite := get_node_or_null("Sprite") as Sprite2D
	if frame_rate > 0.0 and sprite != null and sprite.hframes > 1:
		sprite.frame = randi() % sprite.hframes
		var frames := sprite.create_tween().set_loops()
		frames.tween_interval(1.0 / frame_rate)
		frames.tween_callback(func() -> void: sprite.frame = (sprite.frame + 1) % sprite.hframes)
	if sway > 0.0 and sprite != null:
		# The sprite's origin is the foot, so leaning keeps the base still.
		var time := randf_range(1.6, 2.4)
		sprite.skew = -sway
		var tween := sprite.create_tween().set_loops()
		tween.tween_interval(randf_range(0.0, 0.6))
		tween.tween_property(sprite, "skew", sway, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(sprite, "skew", -sway, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _add_light() -> void:
	var glow := Sprite2D.new()
	glow.name = "Glow"
	glow.texture = _glow()
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = material
	glow.modulate = Color(light_color.r, light_color.g, light_color.b, 0.55)
	glow.position = Vector2(0, -light_height)
	glow.scale = Vector2.ONE * light_size
	add_child(glow)
	var tween := glow.create_tween().set_loops()
	var beat := randf_range(0.12, 0.22) if light_flicker else randf_range(0.9, 1.4)
	tween.tween_property(glow, "modulate:a", randf_range(0.65, 0.8), beat).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(glow, "scale", Vector2.ONE * light_size * 1.12, beat).set_trans(Tween.TRANS_SINE)
	tween.tween_property(glow, "modulate:a", randf_range(0.35, 0.5), beat * 1.3).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(glow, "scale", Vector2.ONE * light_size * 0.92, beat * 1.3).set_trans(Tween.TRANS_SINE)


static func _glow() -> Texture2D:
	if _glow_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(0.5, 0.0)
		texture.width = 48
		texture.height = 48
		_glow_texture = texture
	return _glow_texture
