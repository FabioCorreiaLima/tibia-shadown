extends Control

@export var player_texture: Texture2D
@export var player_region := Rect2()
@export var enemy_textures: Array[Texture2D] = []

const FLOOR_COLORS := [Color("#77756A"), Color("#827E70"), Color("#6F7168")]
const OUTLINE := Color("#39252E")

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()

func _draw() -> void:
	var tile_size := 16.0
	var columns := ceili(size.x / tile_size)
	var rows := ceili(size.y / tile_size)
	for y in range(rows):
		for x in range(columns):
			var color_index := (x * 3 + y * 5 + x * y) % FLOOR_COLORS.size()
			var tile_rect := Rect2(x * tile_size, y * tile_size, tile_size, tile_size)
			draw_rect(tile_rect, FLOOR_COLORS[color_index])
			draw_rect(
				Rect2(tile_rect.position + Vector2(1, 1), tile_rect.size - Vector2(2, 2)),
				Color("#FFFFFF", 0.035),
				false,
				1.0
			)

	var margin := 8.0
	draw_rect(Rect2(Vector2.ZERO, size), OUTLINE, false, 4.0)
	if player_texture != null:
		var player_source := player_region
		if player_source.size == Vector2.ZERO:
			player_source = Rect2(Vector2.ZERO, player_texture.get_size())
		_draw_actor(
			player_texture,
			player_source,
			Vector2(size.x * 0.5 - 18.0, size.y * 0.5 - 18.0),
			Vector2(36, 36)
		)

	var positions := [
		Vector2(margin, margin),
		Vector2(size.x - 50.0, margin + 6.0),
		Vector2(margin + 12.0, size.y - 54.0),
		Vector2(size.x - 54.0, size.y - 56.0)
	]
	for index in range(mini(enemy_textures.size(), positions.size())):
		var enemy := enemy_textures[index]
		if enemy == null:
			continue
		var frame_size := Vector2(100, 100)
		if enemy.get_width() < 100:
			frame_size = enemy.get_size()
		_draw_actor(enemy, Rect2(Vector2.ZERO, frame_size), positions[index], Vector2(42, 42))

func _draw_actor(texture: Texture2D, source: Rect2, destination: Vector2, dimensions: Vector2) -> void:
	draw_texture_rect_region(
		texture,
		Rect2(destination, dimensions),
		source,
		Color.WHITE,
		false,
		true
	)
