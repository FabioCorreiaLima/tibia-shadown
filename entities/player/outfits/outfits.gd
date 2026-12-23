class_name Outfits
extends RefCounted
## Outfits (trajes) only change how a character looks. The catalog comes from
## the server (home_outfit). Some have their own drawing, in a folder here with
## the outfit's key; the others dye the vocation's clothes through a shader.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SHADER := preload("res://entities/player/outfits/outfit_tint.gdshader")
const DEFAULT := "aventureiro"
const VOCATION_FRAMES := "res://entities/player/animations/%s.tres"
const DRAWN_FRAMES := "res://entities/player/outfits/%s/%s.tres"
## Some characters are drawn bigger than the 64 pixel ones; this brings them to size.
const DRAWN_SCALE := 0.54
const PLAIN_SIDE := 64


static func has_drawing(key: String) -> bool:
	# The key comes from the server and becomes part of a path.
	return key.is_valid_ascii_identifier() and ResourceLoader.exists(DRAWN_FRAMES % [key, key])


## The animations of a character of this vocation in this outfit.
static func frames_of(vocation: String, key: String) -> SpriteFrames:
	if has_drawing(key):
		return load(DRAWN_FRAMES % [key, key])
	var path := VOCATION_FRAMES % vocation
	return load(path if ResourceLoader.exists(path) else VOCATION_FRAMES % "knight")


## Puts the outfit on a character: its drawing and its dye. `body` is what holds
## the drawing's size, the sprite itself or the node around it.
static func dress(sprite: AnimatedSprite2D, body: Node2D, vocation: String, catalog: Array, key: String) -> void:
	var frames := frames_of(vocation, key)
	if sprite.sprite_frames != frames:
		var playing := sprite.animation
		sprite.sprite_frames = frames
		sprite.play(playing if frames.has_animation(playing) else &"idledown")
	var side := frames.get_frame_texture(&"idledown", 0).get_width()
	body.scale = Vector2.ONE * (DRAWN_SCALE if side > PLAIN_SIDE else 1.0)
	apply(sprite, catalog, key)


## The character's picture for cards and lists, in the outfit.
static func portrait(vocation: String, catalog: Array, key: String, side: float) -> PanelContainer:
	var frame := PixelUI.make_portrait(null, side)
	paint_portrait(frame, vocation, catalog, key)
	return frame


## Changes the picture of a portrait that is already on the screen.
static func paint_portrait(frame: PanelContainer, vocation: String, catalog: Array, key: String) -> void:
	var picture := frame.get_child(0) as TextureRect
	picture.texture = StageCreatures.picture(frames_of(vocation, key)) if has_drawing(key) else ClassManager.portrait_of(vocation)
	apply(picture, catalog, key)


## The catalog entry of an outfit key ("" is the adventurer's outfit).
static func find(catalog: Array, key: String) -> Dictionary:
	var wanted := DEFAULT if key.is_empty() else key
	for entry in catalog:
		if entry is Dictionary and str(entry.get("key", "")) == wanted:
			return entry
	return {}


## Dyes `sprite` with the outfit; the adventurer's outfit, or one not in the
## catalog, takes the dye off.
static func apply(sprite: CanvasItem, catalog: Array, key: String) -> void:
	if sprite == null:
		return
	var mat := sprite.material as ShaderMaterial
	var ours := mat != null and mat.shader == SHADER
	# A sprite that already has another effect (like a hit flash) keeps it.
	if sprite.material != null and not ours:
		return
	var entry := find(catalog, key)
	var strength := float(entry.get("strength", 0.0))
	if strength <= 0.0:
		sprite.material = null
		return
	if not ours:
		mat = ShaderMaterial.new()
		mat.shader = SHADER
		sprite.material = mat
	mat.set_shader_parameter("tint", Color.html(str(entry.get("tint", "#ffffff"))))
	mat.set_shader_parameter("strength", clampf(strength, 0.0, 1.0))
