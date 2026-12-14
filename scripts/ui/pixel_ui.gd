extends RefCounted

const PIXEL_THEME: Theme = preload("res://resources/theme/mobile_pixel_theme.tres")
const SAFE_AREA_SCRIPT: Script = preload("res://scripts/ui/safe_area_container.gd")
const PIXEL_ICON_SCRIPT: Script = preload("res://scripts/ui/pixel_icon.gd")

const SCENIC_BACKGROUND_SCRIPT: Script = preload("res://scripts/ui/scenic_background.gd")

# Fantasy palette.  The old names are kept so every screen picks up the new
# look: INK is now the light text colour, PEACH the navy panel fill.
const INK := Color("#FFF4DC")
const DARK_PANEL := Color(0.05, 0.07, 0.15, 0.94)
const DARK_BORDER := Color("#C48A2C")
const PEACH := Color("#141B35")
const PEACH_CARD := Color("#1D2648")
const PEACH_CARD_ALT := Color("#2A1F3A")
const TERRACOTTA := Color("#C23A33")
const TERRACOTTA_HOVER := Color("#D8473C")
const SELECTED := Color("#F0A030")
const GOLD := Color("#F5C64E")
const GOLD_BORDER := Color("#7E5216")
const GOLD_LINE := Color("#C48A2C")
const GREEN := Color("#5FCB4E")
const BLUE := Color("#4FA8E8")
const RED := Color("#E0473C")
const MUTED_TEXT := Color("#B9B4D0")
const LIGHT_TEXT := Color("#FFF4DC")


static func prepare_screen(
	root: Control,
	background_art: Texture2D = null,
	pixel_font: Font = null,
	scene: String = "forest"
) -> MarginContainer:
	root.theme = PIXEL_THEME.duplicate()
	if pixel_font != null:
		root.theme.default_font = pixel_font
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(make_background(background_art, scene))

	var safe_area := MarginContainer.new()
	safe_area.name = "SafeArea"
	safe_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_area.set_script(SAFE_AREA_SCRIPT)
	root.add_child(safe_area)
	return safe_area


static func make_background(art: Texture2D = null, scene: String = "forest") -> Control:
	if art != null:
		var background := TextureRect.new()
		background.name = "BackgroundArt"
		background.texture = art
		background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return background

	var scenic := TextureRect.new()
	scenic.set_script(SCENIC_BACKGROUND_SCRIPT)
	scenic.set("scene", scene)
	return scenic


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
		Color(1.0, 0.95, 0.88, 0.35) if is_dark_text else Color(0.06, 0.03, 0.05, 0.9)
	)
	label.add_theme_constant_override("outline_size", 1 if is_dark_text else 3)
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
	FantasySkin.apply_button(button, "green" if primary else "red", 18 if primary else 16)
	return button


## Re-skins a button with one of the fantasy kinds: red, green, gold, navy.
static func skin_button(button: Button, kind: String) -> void:
	FantasySkin.apply_button(button, kind)


static func make_panel(
	color: Color = PEACH,
	minimum_size: Vector2 = Vector2.ZERO,
	border_color: Color = INK,
	frame_texture: Texture2D = null
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = minimum_size
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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

	panel.add_theme_stylebox_override("panel", panel_style(color, border_color))
	return panel


## Style for a panel fill.  The main panel colour gets the ornate gold frame,
## card colours get the thin gold card frame, anything else a flat navy box
## with a gold edge (light legacy fills are mapped to navy).
static func panel_style(color: Color = PEACH, border_color: Color = INK) -> StyleBox:
	if color.is_equal_approx(PEACH):
		return FantasySkin.ornate_panel_style()
	if color.is_equal_approx(PEACH_CARD) or color.is_equal_approx(DARK_PANEL):
		return FantasySkin.card_style()
	if color.is_equal_approx(PEACH_CARD_ALT):
		return FantasySkin.card_style(true)

	var style := StyleBoxFlat.new()
	style.bg_color = fantasy_fill(color)
	style.border_color = fantasy_border(border_color)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 12.0
	style.content_margin_top = 10.0
	style.content_margin_right = 12.0
	style.content_margin_bottom = 10.0
	return style


## Maps a fill colour from the old light palette onto the dark fantasy one.
static func fantasy_fill(color: Color) -> Color:
	if color.get_luminance() > 0.55:
		# light cards become navy, keeping a hint of their hue
		var tinted := PEACH_CARD.lerp(Color.from_hsv(color.h, 0.55, 0.45), 0.18 if color.s > 0.12 else 0.0)
		tinted.a = color.a
		return tinted
	return color


static func fantasy_border(color: Color) -> Color:
	if color.is_equal_approx(INK) or color.get_luminance() < 0.3:
		return GOLD_LINE
	return color


static func make_dark_panel(minimum_size: Vector2 = Vector2.ZERO) -> PanelContainer:
	return make_panel(DARK_PANEL, minimum_size, DARK_BORDER)


static func style_progress_bar(
	bar: ProgressBar,
	fill_color: Color = GREEN,
	_bg_color: Color = Color("#0A0E1C")
) -> void:
	bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bar.custom_minimum_size.y = maxf(bar.custom_minimum_size.y, 14.0)
	bar.add_theme_stylebox_override("background", FantasySkin.bar_background_style())
	bar.add_theme_stylebox_override("fill", FantasySkin.bar_fill_style(fill_color))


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
	title_box.add_theme_constant_override("separation", 4)
	header_row.add_child(title_box)

	var plaque := PanelContainer.new()
	plaque.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	plaque.add_theme_stylebox_override("panel", FantasySkin.plaque_style())
	title_box.add_child(plaque)

	var title_lbl := make_label(title_text, 22, LIGHT_TEXT, true)
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	plaque.add_child(title_lbl)

	var subtitle_lbl: Label = null
	if not subtitle_text.is_empty():
		subtitle_lbl = make_label(subtitle_text, 14, MUTED_TEXT, true)
		title_box.add_child(subtitle_lbl)

	var close_btn := make_button("X", Vector2(40, 40))
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(on_close)
	header_row.add_child(close_btn)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 2)
	divider.color = Color(GOLD_LINE, 0.55)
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
	style.bg_color = Color(0.05, 0.07, 0.15, 0.96)
	style.border_color = GOLD_LINE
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
	field.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	field.add_theme_font_size_override("font_size", 16)
	field.add_theme_stylebox_override("normal", FantasySkin.field_style())
	field.add_theme_stylebox_override("focus", FantasySkin.field_style(true))
	field.add_theme_color_override("font_color", LIGHT_TEXT)
	field.add_theme_color_override("font_placeholder_color", MUTED_TEXT)
	field.add_theme_color_override("caret_color", GOLD)


static func style_link(button: Button) -> void:
	button.flat = true
	button.custom_minimum_size = Vector2(0, 36)
	button.add_theme_color_override("font_color", GOLD)
	button.add_theme_color_override("font_hover_color", Color("#FFE79A"))
	button.add_theme_color_override("font_outline_color", Color("#140A10"))
	button.add_theme_constant_override("outline_size", 2)
	button.add_theme_font_size_override("font_size", 14)


## Kept for older call sites that pass a flat fill: returns the fantasy button
## art closest to that colour.
static func _button_style(fill: Color, _outline: Color = INK) -> StyleBox:
	return FantasySkin.button_style(FantasySkin.kind_for_fill(fill))
