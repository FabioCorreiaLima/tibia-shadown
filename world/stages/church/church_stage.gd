extends Node2D
class_name ChurchStage
## Builds a church stage from a layout written by
## tools/world/build_church_stages.py: a painted floor, props that stand in
## the Entities layer (so the player walks behind and in front of them) and
## invisible walls.  The arena's old tile map is removed, so only this map
## blocks movement and monster spawns.

const PROPS_DIR := "res://world/stages/church/art/props/"
const FOOTPRINTS_PATH := "res://world/stages/church/layouts/props.json"
## Physics layer 1 is what walls use: players, monsters and spawn checks see it.
const WALL_LAYER := 1
## Props that give off light: colour of the flicker drawn over their top.
const LIGHTS := {
	"candelabra": Color(1.0, 0.72, 0.32),
	"lamp": Color(1.0, 0.82, 0.45),
	"altar": Color(0.45, 0.78, 1.0),
	"fountain": Color(0.55, 0.85, 1.0),
	"candelabra_night": Color(0.55, 1.0, 0.45),
	"lamp_night": Color(0.55, 1.0, 0.45),
	"altar_night": Color(0.75, 0.45, 1.0),
}
## Props that sway a little in the wind, with how far they lean.
const SWAY := {
	"banner": 0.07,
	"tree": 0.025,
	"plant": 0.05,
	"flowers": 0.06,
	"hedge": 0.015,
	"hedge_long": 0.01,
}

@export_file("*.json") var layout_path: String

var props_built := 0
var solids_built := 0
var props_animated := 0
var _glow_texture: Texture2D


func _ready() -> void:
	var layout := _read_json(layout_path)
	if layout.is_empty():
		push_error("ChurchStage: cannot read %s" % layout_path)
		return
	var footprints := _read_json(FOOTPRINTS_PATH)
	var origin := Vector2(float(layout["origin"][0]), float(layout["origin"][1]))
	var arena := get_parent()
	var old_tiles := arena.get_node_or_null("TileMap")
	if old_tiles != null:
		old_tiles.queue_free()
	_build_ground(str(layout["ground"]), origin)
	_build_walls(layout.get("walls", []), origin)
	var entities := arena.get_node_or_null("Entities")
	_build_props(layout.get("props", []), footprints, origin, entities if entities != null else self)
	if layout.has("tint"):
		var tint := CanvasModulate.new()
		tint.name = "StageTint"
		var c: Array = layout["tint"]
		tint.color = Color(float(c[0]), float(c[1]), float(c[2]))
		arena.add_child.call_deferred(tint)


func _build_ground(path: String, origin: Vector2) -> void:
	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.texture = load(path)
	ground.centered = false
	ground.position = origin
	ground.z_index = -20
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(ground)


func _build_walls(walls: Array, origin: Vector2) -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	add_child(body)
	for rect in walls:
		var size := Vector2(float(rect[2]), float(rect[3]))
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = size
		shape.shape = box
		shape.position = origin + Vector2(float(rect[0]), float(rect[1])) + size / 2.0
		body.add_child(shape)
		solids_built += 1


func _build_props(props: Array, footprints: Dictionary, origin: Vector2, parent: Node) -> void:
	var textures := {}
	for entry in props:
		var prop_name := str(entry["name"])
		if not textures.has(prop_name):
			textures[prop_name] = load(PROPS_DIR + prop_name + ".png")
		var texture: Texture2D = textures[prop_name]
		if texture == null:
			push_error("ChurchStage: missing prop art %s" % prop_name)
			continue
		var holder := Node2D.new()
		holder.name = "Prop_%s_%d" % [prop_name, props_built]
		holder.position = origin + Vector2(float(entry["x"]), float(entry["y"]))
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.centered = false
		sprite.offset = Vector2(-floorf(texture.get_width() / 2.0), -texture.get_height())
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		holder.add_child(sprite)
		_animate_prop(prop_name, holder, sprite, texture)
		var foot: Variant = footprints.get(prop_name)
		if foot is Array:
			var body := StaticBody2D.new()
			body.collision_layer = WALL_LAYER
			body.collision_mask = 0
			var shape := CollisionShape2D.new()
			var box := RectangleShape2D.new()
			box.size = Vector2(float(foot[0]), float(foot[1]))
			shape.shape = box
			shape.position = Vector2(0, -float(foot[2]) - box.size.y / 2.0)
			body.add_child(shape)
			holder.add_child(body)
			solids_built += 1
		parent.add_child.call_deferred(holder)
		props_built += 1


func _animate_prop(prop_name: String, holder: Node2D, sprite: Sprite2D, texture: Texture2D) -> void:
	var animated := false
	if LIGHTS.has(prop_name):
		var glow := Sprite2D.new()
		glow.name = "Glow"
		glow.texture = _glow()
		var material := CanvasItemMaterial.new()
		material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = material
		var color: Color = LIGHTS[prop_name]
		glow.modulate = Color(color.r, color.g, color.b, 0.55)
		var top := 6.0 if prop_name.begins_with("altar") or prop_name == "fountain" else 3.0
		glow.position = Vector2(0, -texture.get_height() + top)
		var size := clampf(texture.get_width() / 32.0, 0.5, 1.4)
		glow.scale = Vector2.ONE * size
		holder.add_child(glow)
		var tween := glow.create_tween().set_loops()
		var fast := prop_name.begins_with("candelabra") or prop_name.begins_with("lamp")
		var beat := randf_range(0.12, 0.22) if fast else randf_range(0.9, 1.4)
		tween.tween_property(glow, "modulate:a", randf_range(0.65, 0.8), beat).set_trans(Tween.TRANS_SINE)
		tween.parallel().tween_property(glow, "scale", Vector2.ONE * size * 1.12, beat).set_trans(Tween.TRANS_SINE)
		tween.tween_property(glow, "modulate:a", randf_range(0.35, 0.5), beat * 1.3).set_trans(Tween.TRANS_SINE)
		tween.parallel().tween_property(glow, "scale", Vector2.ONE * size * 0.92, beat * 1.3).set_trans(Tween.TRANS_SINE)
		animated = true
	if SWAY.has(prop_name):
		# The sprite's origin is the foot of the prop, so leaning it keeps
		# the base still and moves the top.
		var lean: float = SWAY[prop_name]
		var time := randf_range(1.6, 2.4)
		sprite.skew = -lean
		var tween := sprite.create_tween().set_loops()
		tween.tween_interval(randf_range(0.0, 0.6))
		tween.tween_property(sprite, "skew", lean, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(sprite, "skew", -lean, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		animated = true
	if animated:
		props_animated += 1


func _glow() -> Texture2D:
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


static func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}
