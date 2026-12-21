extends Node2D
class_name ChurchStage
## Builds a stage from a layout written by tools/world/build_church_stages.py
## or tools/world/build_wild_stages.py:
##   ground  a painted floor picture (church stages), and/or
##   tiles   a grid of terrain tiles from world/tiles/terrain_tileset.tres;
##           water, lava and open sky tiles collide by themselves
##   props   prefab scenes from world/prefabs/props/<name>.tscn, placed in
##           the Entities layer so the player walks behind and in front
##   walls   invisible rectangles
##   weather, particles  rain and floating specks (StageAtmosphere)
## The arena's old tile map is removed, so only this map blocks movement and
## monster spawns.

const PREFABS_DIR := "res://world/prefabs/props/"
const TERRAINS_PATH := "res://world/tiles/terrains.json"
## Physics layer 1 is what walls use: players, monsters and spawn checks see it.
const WALL_LAYER := 1
## What shows outside the map, behind the panels at the top of the screen.
const OUTSIDE_COLOR := Color(0.07, 0.07, 0.08)
const OUTSIDE_MARGIN := 600.0

@export_file("*.json") var layout_path: String

var props_built := 0
var solids_built := 0
var props_animated := 0
var tiles_built := 0


func _ready() -> void:
	var layout := _read_json(layout_path)
	if layout.is_empty():
		push_error("ChurchStage: cannot read %s" % layout_path)
		return
	var origin := Vector2(float(layout["origin"][0]), float(layout["origin"][1]))
	var arena := get_parent()
	var old_tiles := arena.get_node_or_null("TileMap")
	if old_tiles != null:
		old_tiles.queue_free()
	_build_edges(layout.get("size", []), origin, arena)
	if layout.has("ground"):
		_build_ground(str(layout["ground"]), origin)
	if layout.has("tiles"):
		_build_tiles(layout["tiles"], origin)
	_build_walls(layout.get("walls", []), origin)
	var entities := arena.get_node_or_null("Entities")
	_build_props(layout.get("props", []), origin, entities if entities != null else self)
	if layout.has("tint"):
		var tint := CanvasModulate.new()
		tint.name = "StageTint"
		var c: Array = layout["tint"]
		tint.color = Color(float(c[0]), float(c[1]), float(c[2]))
		arena.add_child.call_deferred(tint)
	if layout.has("weather") or layout.has("particles"):
		var atmosphere := StageAtmosphere.new()
		atmosphere.setup(str(layout.get("weather", "")), str(layout.get("particles", "")))
		arena.add_child.call_deferred(atmosphere)


## Keeps the camera on the map and paints the outside dark.
func _build_edges(size: Array, origin: Vector2, arena: Node) -> void:
	if size.size() < 2:
		return
	var map := Rect2(origin, Vector2(float(size[0]), float(size[1])))
	var outside := ColorRect.new()
	outside.name = "Outside"
	outside.color = OUTSIDE_COLOR
	outside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outside.z_index = -30
	outside.position = map.position - Vector2.ONE * OUTSIDE_MARGIN
	outside.size = map.size + Vector2.ONE * OUTSIDE_MARGIN * 2.0
	add_child(outside)
	var camera := arena.get_node_or_null("GameCamera")
	if camera != null:
		camera.set_bounds(map)


func _build_ground(path: String, origin: Vector2) -> void:
	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.texture = load(path)
	ground.centered = false
	ground.position = origin
	ground.z_index = -20
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(ground)


## Fills a TileMapLayer from the layout's grid.  Each row is a string with one
## letter per tile: "a" is the first name in "terrains", "b" the second...
func _build_tiles(tiles: Dictionary, origin: Vector2) -> void:
	var info := _read_json(TERRAINS_PATH)
	var known: Dictionary = info.get("terrains", {})
	var variants := int(info.get("variants", 1))
	var layer := TileMapLayer.new()
	layer.name = "Terrain"
	layer.tile_set = load(str(info.get("tileset", "res://world/tiles/terrain_tileset.tres")))
	layer.position = origin
	layer.z_index = -20
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rows_of_atlas: Array[int] = []
	for terrain in tiles.get("terrains", []):
		var entry: Variant = known.get(str(terrain))
		if entry == null:
			push_error("ChurchStage: unknown terrain %s" % terrain)
			rows_of_atlas.append(0)
		else:
			rows_of_atlas.append(int(entry["row"]))
	var y := 0
	for row in tiles.get("rows", []):
		var text := str(row)
		for x in text.length():
			var index := text.unicode_at(x) - 97
			if index < 0 or index >= rows_of_atlas.size():
				continue
			# A steady pick of variant per tile, so the ground doesn't look tiled.
			var variant := (x * 7 + y * 13) % variants
			layer.set_cell(Vector2i(x, y), 0, Vector2i(variant, rows_of_atlas[index]))
			tiles_built += 1
		y += 1
	add_child(layer)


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


func _build_props(props: Array, origin: Vector2, parent: Node) -> void:
	var scenes := {}
	for entry in props:
		var prop_name := str(entry["name"])
		if not scenes.has(prop_name):
			scenes[prop_name] = load(PREFABS_DIR + prop_name + ".tscn")
		var scene: PackedScene = scenes[prop_name]
		if scene == null:
			push_error("ChurchStage: missing prefab %s" % prop_name)
			continue
		var prop := scene.instantiate() as Node2D
		prop.name = "Prop_%s_%d" % [prop_name, props_built]
		prop.position = origin + Vector2(float(entry["x"]), float(entry["y"]))
		if prop.has_node("Solid"):
			solids_built += 1
		if prop is PrefabProp and (prop as PrefabProp).is_animated():
			props_animated += 1
		parent.add_child.call_deferred(prop)
		props_built += 1


static func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}
