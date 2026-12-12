extends AnimatedSprite2D
class_name PlayerTexture

func set_sprite_frames_resource(resource_path: String) -> void:
	var imported_frames := load(resource_path) as SpriteFrames
	if imported_frames == null:
		push_error("Could not load player animation resource: %s" % resource_path)
		return
	sprite_frames = imported_frames
	play("idledown" if has_directional_animations() else "idle")

func has_directional_animations() -> bool:
	return sprite_frames != null and sprite_frames.has_animation("idledown")

func set_player_skin(
	texture_path: String,
	region: Rect2 = Rect2(),
	walk_texture_path: String = "",
	attack_texture_path: String = ""
) -> void:
	var idle_texture := load(texture_path) as Texture2D
	if idle_texture == null:
		push_error("Could not load player texture: %s" % texture_path)
		return

	var frame_size := region.size if region.size != Vector2.ZERO else Vector2(idle_texture.get_size())
	sprite_frames = SpriteFrames.new()
	if sprite_frames.has_animation("default"):
		sprite_frames.remove_animation("default")
	sprite_frames.add_animation("idle")
	sprite_frames.add_animation("walk")
	_add_sprite_sheet("idle", idle_texture, frame_size)
	sprite_frames.set_animation_loop("idle", true)
	sprite_frames.set_animation_speed("idle", 8.0)

	if walk_texture_path.is_empty():
		_add_procedural_walk_frames(idle_texture, region, frame_size)
	else:
		var walk_texture := load(walk_texture_path) as Texture2D
		if walk_texture == null:
			push_error("Could not load player walk texture: %s" % walk_texture_path)
			return
		_add_sprite_sheet("walk", walk_texture, frame_size)

	sprite_frames.set_animation_loop("walk", true)
	sprite_frames.set_animation_speed("walk", 8.0 if walk_texture_path.is_empty() else 12.0)
	if not attack_texture_path.is_empty():
		var attack_texture := load(attack_texture_path) as Texture2D
		if attack_texture == null:
			push_error("Could not load player attack texture: %s" % attack_texture_path)
			return
		sprite_frames.add_animation("attack")
		_add_sprite_sheet("attack", attack_texture, frame_size)
		sprite_frames.set_animation_loop("attack", false)
		sprite_frames.set_animation_speed("attack", 12.0)
	play("idle")

func _add_procedural_walk_frames(
	texture: Texture2D,
	region: Rect2,
	frame_size: Vector2
) -> void:
	var image := texture.get_image()
	if image == null or image.is_empty():
		push_error("Could not read player texture for walk animation: %s" % texture.resource_path)
		return
	image.convert(Image.FORMAT_RGBA8)

	var region_position := Vector2i(region.position) if region.size != Vector2.ZERO else Vector2i.ZERO
	var source_region := Rect2i(region_position, Vector2i(frame_size))
	var source_frame := image.get_region(source_region)
	var frame_width := int(frame_size.x)
	var frame_height := int(frame_size.y)
	var lower_body_top := floori(frame_height * 0.58)
	var lower_body_rect := Rect2i(
		0,
		lower_body_top,
		frame_width,
		frame_height - lower_body_top
	)
	var lower_body := source_frame.get_region(lower_body_rect)
	var step_offsets: Array[Vector2i] = [
		Vector2i(-1, 0),
		Vector2i.ZERO,
		Vector2i(1, 0),
		Vector2i.ZERO
	]

	for offset in step_offsets:
		var walk_frame := Image.create(frame_width, frame_height, false, Image.FORMAT_RGBA8)
		walk_frame.blit_rect(
			source_frame,
			Rect2i(Vector2i.ZERO, Vector2i(frame_width, frame_height)),
			Vector2i.ZERO
		)
		walk_frame.fill_rect(lower_body_rect, Color.TRANSPARENT)
		walk_frame.blit_rect(
			lower_body,
			Rect2i(Vector2i.ZERO, lower_body_rect.size),
			Vector2i(offset.x, lower_body_top)
		)
		sprite_frames.add_frame("walk", ImageTexture.create_from_image(walk_frame))

func _add_sprite_sheet(animation_name: StringName, sheet: Texture2D, frame_size: Vector2) -> void:
	var frame_width := int(frame_size.x)
	var frame_height := int(frame_size.y)
	if frame_width <= 0 or frame_height <= 0 \
	or sheet.get_width() % frame_width != 0 \
	or sheet.get_height() % frame_height != 0:
		push_error("Sprite sheet dimensions do not match frame size: %s" % sheet.resource_path)
		return

	for y in range(0, sheet.get_height(), frame_height):
		for x in range(0, sheet.get_width(), frame_width):
			var frame := AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(x, y, frame_width, frame_height)
			sprite_frames.add_frame(animation_name, frame)
