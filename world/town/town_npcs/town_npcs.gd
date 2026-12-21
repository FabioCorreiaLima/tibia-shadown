class_name TownNpcs
extends Node2D
## The townspeople: builds them from hub_layout.json, makes them look around
## and face the player, and tells which one is close enough to talk to.

const NPC_FRAMES := "res://entities/npcs/animations/%s.tres"
## Closer than this, a townsperson turns to face the player.
const FACE_DISTANCE := 99.0

var _player: Node2D
var _entries: Array[Dictionary] = []   # {data, node, sprite, look, look_timer}


func _init() -> void:
	y_sort_enabled = true


## `list` is the "npcs" entry of hub_layout.json.
func setup(list: Array, player: Node2D) -> void:
	_player = player
	for data in list:
		_add_npc(data)


## The layout entry of one townsperson, or {} when nobody has that id.
func data_of(npc_id: String) -> Dictionary:
	for entry in _entries:
		if str(entry["data"]["id"]) == npc_id:
			return entry["data"]
	return {}


## The layout entry of the closest townsperson within `reach`, or {}.
func closest(point: Vector2, reach: float) -> Dictionary:
	var best: Dictionary = {}
	var best_dist := reach
	for entry in _entries:
		var dist := point.distance_to((entry["node"] as Node2D).global_position)
		if dist < best_dist:
			best_dist = dist
			best = entry["data"]
	return best


func _add_npc(data: Dictionary) -> void:
	var npc := Node2D.new()
	npc.name = "NPC_%s" % str(data["id"])
	npc.position = Vector2(float(data["pos"][0]), float(data["pos"][1]))
	npc.add_child(TownSprites.shadow(11.0))
	var sprite := AnimatedSprite2D.new()
	sprite.name = "Sprite"
	sprite.sprite_frames = load(NPC_FRAMES % str(data["id"]))
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = Vector2(0, -20)
	sprite.play("idledown")
	sprite.frame = randi() % maxi(sprite.sprite_frames.get_frame_count("idledown"), 1)
	npc.add_child(sprite)
	var shape := CircleShape2D.new()
	shape.radius = 9.0
	var col := CollisionShape2D.new()
	col.shape = shape
	var body := StaticBody2D.new()
	body.add_child(col)
	npc.add_child(body)
	npc.add_child(TownSprites.name_tag(str(data["name"]), Color("#F2E4C4"), -50))
	add_child(npc)
	_entries.append({"data": data, "node": npc, "sprite": sprite, "look": "down", "look_timer": randf_range(2.0, 5.0)})


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	for entry in _entries:
		var sprite: AnimatedSprite2D = entry["sprite"]
		var to_player := _player.global_position - (entry["node"] as Node2D).global_position
		var look: String = entry["look"]
		if to_player.length() < FACE_DISTANCE:
			look = _direction_name(to_player)
		else:
			entry["look_timer"] = float(entry["look_timer"]) - delta
			if float(entry["look_timer"]) <= 0.0:
				entry["look_timer"] = randf_range(2.5, 6.0)
				look = ["down", "down", "left", "right"].pick_random()
		if look != entry["look"] or not sprite.animation.begins_with("idle"):
			entry["look"] = look
			sprite.play("idle" + look)


func _direction_name(vector: Vector2) -> String:
	if absf(vector.x) > absf(vector.y):
		return "right" if vector.x >= 0.0 else "left"
	return "down" if vector.y >= 0.0 else "up"
