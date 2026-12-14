extends TextureRect
## Full-screen pixel-art backdrop.  Swaps between a portrait and a landscape
## painting so neither gets cropped badly, and darkens the bottom a little so
## menus on top stay readable.

@export_enum("forest", "sky") var scene: String = "forest"


func _ready() -> void:
	name = "BackgroundArt"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_pick_texture)
	_pick_texture()


func _pick_texture() -> void:
	var portrait := size.y >= size.x or size == Vector2.ZERO
	var art := "bg_%s_%s" % [scene, "portrait" if portrait else "landscape"]
	var next := FantasySkin.texture(art)
	if texture != next:
		texture = next
