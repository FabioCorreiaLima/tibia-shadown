class_name MenuBackground
extends Control
## The painting of the ruins behind the menus, with a shade so the panels
## stay readable.

const PAINTING: Texture2D = preload("res://ui/art/images/image_login.jpg")
const SHADE := Color(0.03, 0.03, 0.08)
## How dark the top and the bottom are.
const MENU_SHADE := Vector2(0.35, 0.7)
const LOGIN_SHADE := Vector2(0.05, 0.35)


func _init(shade: Vector2 = MENU_SHADE) -> void:
	name = "BackgroundArt"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_add_layer(PAINTING, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	_add_layer(_shade_texture(shade), TextureRect.STRETCH_SCALE)


func _add_layer(texture: Texture2D, stretch: TextureRect.StretchMode) -> void:
	var layer := TextureRect.new()
	layer.texture = texture
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = stretch
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(layer)


static func _shade_texture(shade: Vector2) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(SHADE, shade.x))
	gradient.set_color(1, Color(SHADE, shade.y))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	texture.width = 4
	texture.height = 128
	return texture
