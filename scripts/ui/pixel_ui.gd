extends RefCounted

const PIXEL_THEME: Theme = preload("res://resources/theme/mobile_pixel_theme.tres")
const SAFE_AREA_SCRIPT: Script = preload("res://scripts/ui/safe_area_container.gd")
const PIXEL_ICON_SCRIPT: Script = preload("res://scripts/ui/pixel_icon.gd")

const INK := Color("#402630")
const DARK_PANEL := Color(0.08, 0.10, 0.16, 0.92)
const DARK_BORDER := Color("#232B3A")
const PEACH := Color("#F7C59F")
const PEACH_CARD := Color("#FBE0C8")
const PEACH_CARD_ALT := Color("#F2C4A0")
const TERRACOTTA := Color("#B06161")
const TERRACOTTA_HOVER := Color("#C9756E")
const SELECTED := Color("#944D55")
const GOLD := Color("#F5C64E")
const GOLD_BORDER := Color("#7D551A")
const GREEN := Color("#6FAE72")
const BLUE := Color("#70B9D2")
const RED := Color("#B85354")
const MUTED_TEXT := Color("#6F5B5A")
const LIGHT_TEXT := Color("#FFF0D7")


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

	var root := Control.new()
	root.name = "BackgroundFallback"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var base := ColorRect.new()
	base.color = Color("#1B222E")
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(base)

	# Soft vertical gradient instead of a hard colour band, so the background
	# looks the same at any width/height.
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.24, 0.16, 0.20, 0.0))
	gradient.set_color(1, Color(0.24, 0.16, 0.20, 0.55))
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2(0.5, 0.0)
	gradient_texture.fill_to = Vector2(0.5, 1.0)
	gradient_texture.width = 8
	gradient_texture.height = 256

	var glow := TextureRect.new()
	glow.name = "Glow"
	glow.texture = gradient_texture
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(glow)
	return root


static func make_label(
	text_value: String,
	font_size: int = 18,
	color: Color = INK,
	centered: bool = false
) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	var is_dark_text := color.get_luminance() < 0.35
	label.add_theme_color_override(
		"font_outline_color",
		Color(1.0, 0.95, 0.88, 0.35) if is_dark_text else Color(0.10, 0.06, 0.08, 0.85)
	)
	label.add_theme_constant_override("outline_size", 1 if is_dark_text else 2)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func make_button(
	text_value: String,
	minimum_size: Vector2 = Vector2(0, 48),
	primary: bool = false
) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = minimum_size
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 18 if primary else 16)
	button.add_theme_color_override("font_color", INK if primary else LIGHT_TEXT)
	button.add_theme_color_override("font_hover_color", INK if primary else Color.WHITE)
	button.add_theme_color_override("font_pressed_color", INK if primary else Color("#FFE29A"))
	button.add_theme_color_override("font_focus_color", INK if primary else Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color("#CFC3BE"))

	var base_fill := GOLD if primary else TERRACOTTA
	var hover_fill := Color("#FAD66B") if primary else TERRACOTTA_HOVER
	var pressed_fill := Color("#D8A638") if primary else SELECTED
	var border := GOLD_BORDER if primary else INK

	button.add_theme_stylebox_override("normal", _button_style(base_fill, border))
	button.add_theme_stylebox_override("hover", _button_style(hover_fill, border))
	button.add_theme_stylebox_override("pressed", _button_style(pressed_fill, border))
	button.add_theme_stylebox_override("focus", _button_style(hover_fill, GOLD))
	button.add_theme_stylebox_override("disabled", _button_style(Color("#7C6D73"), Color("#4B3F44")))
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
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14.0
	style.content_margin_top = 12.0
	style.content_margin_right = 14.0
	style.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", style)
	return panel


static func make_dark_panel(minimum_size: Vector2 = Vector2.ZERO) -> PanelContainer:
	return make_panel(DARK_PANEL, minimum_size, DARK_BORDER)


static func style_progress_bar(
	bar: ProgressBar,
	fill_color: Color = GREEN,
	bg_color: Color = Color("#2C2127")
) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_color
	bg.border_color = INK
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.border_color = Color(1, 1, 1, 0.25)
	fill.border_width_top = 1
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


static func make_pixel_icon(icon_name: String, icon_size: Vector2) -> Control:
	var icon := Control.new()
	icon.set_script(PIXEL_ICON_SCRIPT)
	icon.set("icon_name", icon_name)
	icon.custom_minimum_size = icon_size
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


static func create_modal_shell(
	layer: CanvasLayer,
	title_text: String,
	on_close: Callable,
	max_size: Vector2 = Vector2(540.0, 740.0),
	subtitle_text: String = ""
) -> Dictionary:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.05, 0.08, 0.72)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(backdrop)

	var safe_margin := MarginContainer.new()
	safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_margin.set_script(SAFE_AREA_SCRIPT)
	layer.add_child(safe_margin)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	safe_margin.add_child(center)

	var panel := make_panel(PEACH, Vector2(300, 320), INK)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(panel)

	var resize_modal := func() -> void:
		if not is_instance_valid(panel):
			return
		var vp := layer.get_viewport()
		if vp == null:
			return
		var vp_size := vp.get_visible_rect().size
		# Leave room for the safe-area padding around the modal (same formula
		# as safe_area_container.gd), otherwise the panel overflows the screen.
		var pad_x := clampi(roundi(vp_size.x * 0.03), 10, 28)
		var pad_y := clampi(roundi(vp_size.y * 0.02), 10, 24)
		var w := clampf(vp_size.x - pad_x * 2.0 - 4.0, 260.0, max_size.x)
		var h := clampf(vp_size.y - pad_y * 2.0 - 4.0, 260.0, max_size.y)
		panel.custom_minimum_size = Vector2(w, h)

	resize_modal.call()
	var modal_viewport := layer.get_viewport()
	if modal_viewport != null:
		modal_viewport.size_changed.connect(resize_modal)
		# Disconnect before the panel is freed, otherwise the viewport keeps
		# calling a lambda whose captured nodes no longer exist.
		panel.tree_exiting.connect(func() -> void:
			if is_instance_valid(modal_viewport) and modal_viewport.size_changed.is_connected(resize_modal):
				modal_viewport.size_changed.disconnect(resize_modal)
		)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	content.add_child(header_row)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	header_row.add_child(title_box)

	var title_lbl := make_label(title_text, 22, INK, false)
	title_box.add_child(title_lbl)

	var subtitle_lbl: Label = null
	if not subtitle_text.is_empty():
		subtitle_lbl = make_label(subtitle_text, 14, MUTED_TEXT, false)
		title_box.add_child(subtitle_lbl)

	var close_btn := make_button("X", Vector2(40, 40))
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(on_close)
	header_row.add_child(close_btn)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 2)
	divider.color = Color(0.25, 0.15, 0.19, 0.25)
	content.add_child(divider)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	content.add_child(body)

	var back_btn := make_button("Voltar", Vector2(0, 44))
	back_btn.pressed.connect(on_close)
	content.add_child(back_btn)

	return {
		"panel": panel,
		"content": content,
		"body": body,
		"title": title_lbl,
		"subtitle": subtitle_lbl,
		"back_button": back_btn,
	}


static func show_toast(parent: Node, message: String, color: Color = LIGHT_TEXT) -> void:
	var holder := PanelContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.10, 0.16, 0.94)
	style.border_color = color
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14.0
	style.content_margin_top = 8.0
	style.content_margin_right = 14.0
	style.content_margin_bottom = 8.0
	holder.add_theme_stylebox_override("panel", style)

	var label := make_label(message, 15, color, true)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(180, 0)
	holder.add_child(label)

	var anchor := CenterContainer.new()
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.offset_top = -96
	anchor.offset_bottom = -24
	anchor.add_child(holder)
	parent.add_child(anchor)

	var tween := parent.create_tween()
	tween.tween_interval(1.6)
	tween.tween_property(anchor, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		if is_instance_valid(anchor):
			anchor.queue_free()
	)


static func style_line_edit(field: LineEdit) -> void:
	field.custom_minimum_size.y = 44
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size", 16)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#FCE6D2")
	normal.border_color = Color("#68414A")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	field.add_theme_stylebox_override("normal", normal)

	var focused := normal.duplicate() as StyleBoxFlat
	focused.border_color = TERRACOTTA
	focused.set_border_width_all(3)
	field.add_theme_stylebox_override("focus", focused)


static func style_link(button: Button) -> void:
	button.flat = true
	button.custom_minimum_size = Vector2(0, 36)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", TERRACOTTA)
	button.add_theme_font_size_override("font_size", 14)


static func _button_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(3)
	style.set_corner_radius_all(7)
	style.content_margin_left = 10.0
	style.content_margin_top = 6.0
	style.content_margin_right = 10.0
	style.content_margin_bottom = 6.0
	return style
