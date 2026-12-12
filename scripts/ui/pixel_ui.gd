extends RefCounted

const PIXEL_THEME: Theme = preload("res://resources/theme/mobile_pixel_theme.tres")
const SAFE_AREA_SCRIPT: Script = preload("res://scripts/ui/safe_area_container.gd")
const DragonHudButtons = preload("res://scripts/ui/dragon_hud_buttons.gd")

const INK := Color("#402630")
const DARK_PANEL := Color(0.06, 0.08, 0.13, 0.90)
const PEACH := Color("#F7C59F")
const TERRACOTTA := Color("#B06161")
const SELECTED := Color("#985D62")

static func prepare_screen(
	root: Control,
	background_art: Texture2D = null,
	pixel_font: Font = null
) -> MarginContainer:
	root.theme = PIXEL_THEME.duplicate()
	if pixel_font != null:
		root.theme.default_font = pixel_font
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(make_background(background_art))

	var safe_area := MarginContainer.new()
	safe_area.name = "SafeArea"
	safe_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_area.add_theme_constant_override("margin_left", 20)
	safe_area.add_theme_constant_override("margin_top", 32)
	safe_area.add_theme_constant_override("margin_right", 20)
	safe_area.add_theme_constant_override("margin_bottom", 28)
	safe_area.set_script(SAFE_AREA_SCRIPT)
	root.add_child(safe_area)
	return safe_area

static func make_background(art: Texture2D = null) -> Control:
	if art != null:
		var background := TextureRect.new()
		background.name = "BackgroundArt"
		background.texture = art
		background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return background

	var fallback := ColorRect.new()
	fallback.name = "BackgroundFallback"
	fallback.color = Color("#28313E")
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return fallback

static func make_label(
	text_value: String,
	font_size: int = 20,
	color: Color = INK,
	centered: bool = false
) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#402630"))
	label.add_theme_constant_override("outline_size", 1)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

static func make_button(
	text_value: String,
	minimum_size: Vector2 = Vector2(0, 68),
	primary: bool = false
) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = minimum_size
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 20 if primary else 18)
	button.add_theme_color_override("font_color", Color("#FFF0D7"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color("#FFE29A"))
	button.add_theme_stylebox_override("normal", _button_style(TERRACOTTA, INK))
	button.add_theme_stylebox_override("hover", _button_style(Color("#C77870"), INK))
	button.add_theme_stylebox_override("pressed", _button_style(SELECTED, INK))
	button.add_theme_stylebox_override("disabled", _button_style(Color("#81747A"), Color("#5C4D55")))
	DragonHudButtons.apply_if_available(button, text_value)
	return button

static func make_panel(
	color: Color = PEACH,
	minimum_size: Vector2 = Vector2.ZERO,
	border_color: Color = INK,
	frame_texture: Texture2D = null
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = minimum_size
	if frame_texture != null:
		var transparent_style := StyleBoxEmpty.new()
		transparent_style.content_margin_left = 18.0
		transparent_style.content_margin_top = 18.0
		transparent_style.content_margin_right = 18.0
		transparent_style.content_margin_bottom = 18.0
		panel.add_theme_stylebox_override("panel", transparent_style)
		var frame := NinePatchRect.new()
		frame.texture = frame_texture
		frame.patch_margin_left = 16
		frame.patch_margin_top = 16
		frame.patch_margin_right = 16
		frame.patch_margin_bottom = 16
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(frame)
		return panel

	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border_color
	style.set_border_width_all(5)
	style.content_margin_left = 16.0
	style.content_margin_top = 14.0
	style.content_margin_right = 16.0
	style.content_margin_bottom = 14.0
	panel.add_theme_stylebox_override("panel", style)
	return panel

static func make_dark_panel(minimum_size: Vector2 = Vector2.ZERO) -> PanelContainer:
	return make_panel(DARK_PANEL, minimum_size, Color("#19212D"))

static func style_line_edit(field: LineEdit) -> void:
	field.custom_minimum_size.y = 62
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size", 20)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#F7D8BF")
	normal.border_color = Color("#68414A")
	normal.set_border_width_all(3)
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	field.add_theme_stylebox_override("normal", normal)

	var focused := normal.duplicate() as StyleBoxFlat
	focused.border_color = TERRACOTTA
	focused.set_border_width_all(4)
	field.add_theme_stylebox_override("focus", focused)

static func style_link(button: Button) -> void:
	button.flat = true
	button.custom_minimum_size = Vector2(0, 52)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", TERRACOTTA)
	button.add_theme_font_size_override("font_size", 17)

static func _button_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(4)
	style.content_margin_left = 12.0
	style.content_margin_top = 8.0
	style.content_margin_right = 12.0
	style.content_margin_bottom = 8.0
	return style
