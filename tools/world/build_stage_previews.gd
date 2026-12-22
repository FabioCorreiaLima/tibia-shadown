extends SceneTree
## Photographs every stage, with its monsters and boss standing in it, for the
## portal. Run it again after changing a stage's map or monsters (needs a screen):
##
##   godot --path . --resolution 640x256 --audio-driver Dummy --script res://tools/world/build_stage_previews.gd [-- stage_id ...]

const OUT := "res://world/stages/previews/%s.jpg"
const SIZE := Vector2i(640, 256)
const ZOOM := 1.25
## Where the boss and the monsters stand, from the middle of the picture.
const BOSS_SPOT := Vector2(0, 30)
const SPOTS: Array[Vector2] = [
	Vector2(-90, -15), Vector2(95, -10), Vector2(-150, 45), Vector2(155, 50), Vector2(-75, 75), Vector2(80, 80), Vector2(-205, -5),
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	var wanted := OS.get_cmdline_user_args()
	for stage in load("res://world/stages/stage_registry.gd").all():
		if wanted.is_empty() or str(stage["id"]) in wanted:
			await _photograph(stage)
	quit()


func _photograph(stage: Dictionary) -> void:
	change_scene_to_file(str(stage["scene"]))
	await create_timer(0.8).timeout
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	var player := get_first_node_in_group(&"player") as Node2D
	var center := player.global_position
	var layer := get_first_node_in_group(&"entities_layer") as Node2D
	player.hide()
	for enemy in get_nodes_in_group(&"enemy"):
		enemy.queue_free()
	for canvas in root.find_children("*", "CanvasLayer", true, false):
		canvas.hide()
	var creatures: GDScript = load("res://entities/enemies/stage_creatures/stage_creatures.gd")
	var monsters: Array = creatures.monsters(str(stage["id"]))
	for i in mini(monsters.size(), SPOTS.size()):
		_stand(layer, monsters[i]["picture"], center + SPOTS[i], monsters[i]["scale"], Color.WHITE)
	var boss: Resource = load("res://entities/bosses/boss_registry.gd").for_stage(stage)
	if boss != null:
		_stand(layer, creatures.picture(boss.sprite_frames), center + BOSS_SPOT, boss.sprite_scale, boss.sprite_tint)
	var camera := Camera2D.new()
	camera.zoom = Vector2.ONE * ZOOM
	current_scene.add_child(camera)
	camera.global_position = center
	camera.make_current()
	current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 4:
		await process_frame
	var image := root.get_texture().get_image()
	image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_NEAREST)
	image.convert(Image.FORMAT_RGB8)
	image.save_jpg(ProjectSettings.globalize_path(OUT % stage["id"]), 0.85)
	print("ok ", stage["id"])


func _stand(layer: Node2D, texture: Texture2D, at: Vector2, size: float, tint: Color) -> void:
	if texture == null:
		return
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset.y = -texture.get_height() / 2.0
	sprite.scale = Vector2.ONE * size
	sprite.modulate = tint
	layer.add_child(sprite)
	sprite.global_position = at
