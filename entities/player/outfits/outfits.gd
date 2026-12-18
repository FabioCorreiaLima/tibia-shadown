class_name Outfits
extends RefCounted
## Outfits (trajes) only change how a character looks. The catalog comes from
## the server (home_outfit); a sprite wears one through a shader that dyes the
## clothes in the outfit's color.

const SHADER := preload("res://entities/player/outfits/outfit_tint.gdshader")
const DEFAULT := "aventureiro"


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
