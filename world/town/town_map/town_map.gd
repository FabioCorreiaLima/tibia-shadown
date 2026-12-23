class_name TownMap
extends Node2D
## The town's floor, what stands on it, its walls and the layers the player's
## abilities and effects look for.

const MAP_TEXTURE := preload("res://world/town/art/hub_map.png")
const PREFABS := "res://world/prefabs/props/%s.tscn"


func _init() -> void:
	y_sort_enabled = true


## `props` ({name, x, y}) and `walls` ([x, y, w, h]) are lists of hub_layout.json.
func setup(props: Array, walls: Array) -> void:
	_build_ground()
	_build_props(props)
	_build_walls(walls)
	for group_name in ["entities_layer", "foreground_layer"]:
		var layer := Node2D.new()
		layer.name = group_name.to_pascal_case()
		layer.add_to_group(group_name)
		add_child(layer)


func _build_ground() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color("#256B2B")
	backdrop.position = Vector2(-400, -400)
	backdrop.size = Vector2(2400, 2200)
	backdrop.z_index = -20
	add_child(backdrop)
	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.texture = MAP_TEXTURE
	ground.centered = false
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.z_index = -10
	add_child(ground)


## Houses, trees and lamps: whoever stands further up is behind them.
func _build_props(props: Array) -> void:
	for entry in props:
		var prop: Node2D = (load(PREFABS % str(entry["name"])) as PackedScene).instantiate()
		prop.position = Vector2(float(entry["x"]), float(entry["y"]))
		add_child(prop)


func _build_walls(walls: Array) -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	add_child(body)
	for rect in walls:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(float(rect[2]), float(rect[3]))
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = Vector2(float(rect[0]), float(rect[1])) + shape.size * 0.5
		body.add_child(col)
