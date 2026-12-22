class_name ModalShell
extends RefCounted
## The frame every window of the game opens in: dark backdrop, ornate panel,
## title with an X, a body to fill and "Voltar" at the foot.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const SafeArea = preload("res://ui/scripts/safe_area_container.gd")
const SMALLEST := 260.0


## Returns {panel, body, title, subtitle, back_button}. `max_size` is the
## largest the panel gets; on a small screen it takes what fits.
static func build(
	layer: CanvasLayer,
	title: String,
	on_close: Callable,
	max_size: Vector2 = Vector2(540.0, 740.0),
	subtitle: String = ""
) -> Dictionary:
	layer.add_child(ModalBackdrop.new(on_close))
	var panel := _add_panel(layer, max_size)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)

	var header := _header(title, subtitle, on_close)
	content.add_child(header["row"])
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 2)
	divider.color = Color(PixelUI.GOLD_LINE, 0.55)
	content.add_child(divider)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	content.add_child(body)
	var back := PixelUI.make_button("Voltar", Vector2(0, 44))
	back.pressed.connect(on_close)
	content.add_child(back)
	# The keyboard starts inside the window; the ring shows once it is used.
	back.grab_focus.call_deferred(true)
	return {"panel": panel, "body": body, "title": header["title"], "subtitle": header["subtitle"], "back_button": back}


static func _add_panel(layer: CanvasLayer, max_size: Vector2) -> PanelContainer:
	var safe_margin := MarginContainer.new()
	safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_margin.set_script(SafeArea)
	layer.add_child(safe_margin)
	var center := CenterContainer.new()
	safe_margin.add_child(center)
	var panel := PixelUI.make_panel()
	center.add_child(panel)
	var fit := func() -> void:
		var free := safe_margin.size - SafeArea.taken_by_margins(safe_margin.size) - Vector2(4.0, 4.0)
		panel.custom_minimum_size = free.min(max_size).max(Vector2.ONE * SMALLEST)
	safe_margin.resized.connect(fit)
	fit.call()
	return panel


## Title plaque, optional subtitle and the X: {row, title, subtitle}.
static func _header(title_text: String, subtitle_text: String, on_close: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 4)
	row.add_child(texts)

	var plaque := PanelContainer.new()
	plaque.add_theme_stylebox_override("panel", FantasySkin.plaque_style())
	texts.add_child(plaque)
	var title := PixelUI.make_label(title_text, 22, PixelUI.LIGHT_TEXT, true)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	plaque.add_child(title)
	var subtitle: Label = null
	if not subtitle_text.is_empty():
		subtitle = PixelUI.make_label(subtitle_text, 14, PixelUI.MUTED_TEXT, true)
		texts.add_child(subtitle)

	var close := PixelUI.make_button("X", Vector2(46, 44))
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(on_close)
	row.add_child(close)
	return {"row": row, "title": title, "subtitle": subtitle}
