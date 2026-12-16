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

@export_file("*.json") var layout_path: String

var props_built := 0
var solids_built := 0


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


static func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}
