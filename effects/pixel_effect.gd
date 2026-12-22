class_name PixelEffect
extends RefCounted
## Plays the pixel-art sheets of effects/sprites: one row of square frames,
## 12 fps. Made by tools/sprites/build_effect_sheets.py.

const FPS := 12.0
const FADE_SECONDS := 0.3

static var _cache: Dictionary = {}


## The frames of a sheet. `ending` is another sheet played right after it.
static func frames(path: String, loop: bool, ending: String = "") -> SpriteFrames:
	var key := "%s|%s|%s" % [path, loop, ending]
	if _cache.has(key):
		return _cache[key]
	var out := SpriteFrames.new()
	out.set_animation_loop("default", loop)
	out.set_animation_speed("default", FPS)
	for sheet in [path, ending]:
		if not sheet.is_empty() and not add_sheet(out, "default", sheet):
			return null
	_cache[key] = out
	return out


## Adds every frame of a sheet to an animation. False when the sheet is missing.
static func add_sheet(to: SpriteFrames, animation: StringName, path: String) -> bool:
	var texture := load(path) as Texture2D
	if texture == null:
		return false
	var size := texture.get_height()
	for i in int(texture.get_width() / float(size)):
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(i * size, 0, size, size)
		to.add_frame(animation, frame)
	return true


## A sprite showing the frames at a point of parent's space, not playing yet.
## One that doesn't loop leaves the scene when it ends.
static func add(parent: Node, sprite_frames: SpriteFrames, at: Vector2) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = sprite_frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 2
	sprite.position = at
	if not sprite_frames.get_animation_loop("default"):
		sprite.animation_finished.connect(sprite.queue_free)
	parent.add_child(sprite)
	return sprite


## Starts it after a while; until then it doesn't show.
static func start(sprite: AnimatedSprite2D, delay: float = 0.0) -> void:
	if delay <= 0.0:
		sprite.play()
		return
	sprite.visible = false
	var wait := sprite.create_tween()
	wait.tween_interval(delay)
	wait.tween_callback(sprite.show)
	wait.tween_callback(sprite.play)


## Fades a looping one away after the given seconds.
static func end_after(sprite: AnimatedSprite2D, seconds: float) -> void:
	var stay := sprite.create_tween()
	stay.tween_interval(seconds)
	stay.tween_property(sprite, "modulate:a", 0.0, FADE_SECONDS)
	stay.tween_callback(sprite.queue_free)
