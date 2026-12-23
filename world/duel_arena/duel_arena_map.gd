class_name DuelArenaMap
extends Node2D
## The ground and the walls of the arena, built from what the server sent, so
## the pillars drawn are the ones that stop spells there.

const TILE := 16
const TILE_SET := preload("res://world/tiles/terrain_tileset.tres")
const TERRAINS := "res://world/tiles/terrains.json"
## Tiles around the arena, for screens wider or taller than it.
const OUTSIDE_TILES := 48

## Terrains of terrains.json; another arena has its own.
var floor_terrain := "sand"
var wall_terrain := "ruin_wall"
var outside_terrain := "forest_floor"
var size := Vector2.ZERO
var _walls: Array[Rect2] = []


func setup(map: Dictionary) -> void:
	size = Vector2(float(map.get("width", 384)), float(map.get("height", 560)))
	for wall: Array in map.get("walls", []):
		_walls.append(Rect2(float(wall[0]), float(wall[1]), float(wall[2]), float(wall[3])))
	_paint()
	_block()


## True when this point is inside a wall, where spells stop.
func is_wall(at: Vector2) -> bool:
	return _walls.any(func(wall: Rect2) -> bool: return wall.has_point(at))


func _paint() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TERRAINS))
	var layer := TileMapLayer.new()
	layer.name = "Ground"
	layer.tile_set = TILE_SET
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.z_index = -10
	# The server's walls are the only ones that count.
	layer.collision_enabled = false
	add_child(layer)
	var inside := Rect2(Vector2.ZERO, size)
	for y in range(-OUTSIDE_TILES, int(size.y / TILE) + OUTSIDE_TILES):
		for x in range(-OUTSIDE_TILES, int(size.x / TILE) + OUTSIDE_TILES):
			var middle := Vector2(x + 0.5, y + 0.5) * TILE
			var terrain := _terrain_at(middle) if inside.has_point(middle) else outside_terrain
			var variant := posmod(x * 7 + y * 13, int(data["variants"]))
			layer.set_cell(Vector2i(x, y), 0, Vector2i(variant, int(data["terrains"][terrain]["row"])))


## The terrain of a tile inside the arena, by its middle.
func _terrain_at(middle: Vector2) -> String:
	return wall_terrain if is_wall(middle) else floor_terrain


func _block() -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	add_child(body)
	for wall in _walls:
		var shape := RectangleShape2D.new()
		shape.size = wall.size
		var collision := CollisionShape2D.new()
		collision.shape = shape
		collision.position = wall.get_center()
		body.add_child(collision)
