extends RefCounted

## Colors, text, buttons, panels and lists every screen is built with. Windows
## open with ModalShell and short messages go through Toasts.

const PIXEL_THEME: Theme = preload("res://ui/theme/mobile_pixel_theme.tres")
const SAFE_AREA_SCRIPT: Script = preload("res://ui/scripts/safe_area_container.gd")
const COIN_TEXTURE := preload("res://ui/art/gold/coin.png")
const GEM_TEXTURE := preload("res://ui/art/gems/gem.png")
const PIXEL_ICON_SCRIPT: Script = preload("res://ui/scripts/pixel_icon.gd")

const ORIGINAL_BACKGROUND: Texture2D = preload("res://ui/art/images/image_login.jpg")

# Fantasy palette.  The old names are kept so every screen picks up the new
# look: INK is now the light text colour, PEACH the navy panel fill.
const INK := Color("#F2E4C4")
const DARK_PANEL := Color(0.07, 0.06, 0.05, 0.94)
const PEACH := Color("#2C2824")
const PEACH_CARD := Color("#3A3530")
const PEACH_CARD_ALT := Color("#3E302A")
const SELECTED := Color("#C8963E")
const GOLD := Color("#E9C46A")
const GOLD_LINE := Color("#A8843E")
const GREEN := Color("#6FAE44")
const BLUE := Color("#4A86C8")
const RED := Color("#C2362C")
const MUTED_TEXT := Color("#B3A68C")
const LIGHT_TEXT := Color("#F2E4C4")
## For messages of something gone wrong: lighter than RED, to read on dark.
const ERROR_TEXT := Color("#FF9A86")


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
	root.add_child(make_background(background_art, scene))

	return add_safe_area(root)


## The room inside the screen's edge, away from the phone's notch.
static func add_safe_area(parent: Node) -> MarginContainer:
	var safe_area := MarginContainer.new()
	safe_area.name = "SafeArea"
	safe_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_area.set_script(SAFE_AREA_SCRIPT)
	parent.add_child(safe_area)
	return safe_area


## A column over the game, in the safe area: touches between its parts reach
## what is below.
static func add_hud_column(layer: CanvasLayer) -> VBoxContainer:
	var safe_area := add_safe_area(layer)
	safe_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_area.add_child(column)
	return column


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

	# The project's own ruins painting behind every menu, with a shade so the
	# panels stay readable ("login" keeps it brighter).
	var holder := Control.new()
	holder.name = "BackgroundArt"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var painting := TextureRect.new()
	painting.texture = ORIGINAL_BACKGROUND
	painting.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(painting)
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	var top_alpha := 0.05 if scene == "login" else 0.35
	var bottom_alpha := 0.35 if scene == "login" else 0.7
	gradient.set_color(0, Color(0.03, 0.03, 0.08, top_alpha))
	gradient.set_color(1, Color(0.03, 0.03, 0.08, bottom_alpha))
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2(0.5, 0.0)
	gradient_texture.fill_to = Vector2(0.5, 1.0)
	gradient_texture.width = 4
	gradient_texture.height = 128
	shade.texture = gradient_texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(shade)
	return holder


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


## A border around the letters, for text over the game.
static func outline(label: Label, size: int, color: Color = Color.BLACK) -> void:
	label.add_theme_color_override("font_outline_color", color)
	label.add_theme_constant_override("outline_size", size)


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
	border_color: Color = INK
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = minimum_size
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
		# light cards become dark stone, keeping a hint of their hue
		var tinted := PEACH_CARD.lerp(Color.from_hsv(color.h, 0.55, 0.45), 0.18 if color.s > 0.12 else 0.0)
		tinted.a = color.a
		return tinted
	return color


static func fantasy_border(color: Color) -> Color:
	if color.is_equal_approx(INK) or color.get_luminance() < 0.3:
		return GOLD_LINE
	return color


static func style_progress_bar(
	bar: ProgressBar,
	fill_color: Color = GREEN
) -> void:
	bar.custom_minimum_size.y = maxf(bar.custom_minimum_size.y, 20.0)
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


## A label with a small picture before it: "gold" for the coin, "gem" for the
## gem. The label keeps being the one to change; the row goes in the screen.
static func with_icon(icon_name: String, label: Label) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(make_pixel_icon(icon_name, Vector2(18, 18)))
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(label)
	return row


## The same inside a dark rounded tag, for balances, prices and points.
static func make_pill(icon_name: String, label: Label) -> PanelContainer:
	var pill := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.03, 0.75)
	style.set_corner_radius_all(6)
	style.content_margin_left = 8
	style.content_margin_right = 10
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", style)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(with_icon(icon_name, label))
	return pill


## Shows the coin ("gold") or the gem ("gem") before the text of a price button.
static func add_price_icon(button: Button, icon_name: String) -> void:
	button.icon = GEM_TEXTURE if icon_name == "gem" else COIN_TEXTURE
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", 20)
	button.add_theme_constant_override("h_separation", 6)


## Puts the coin or the gem before a label that is already on the screen.
static func put_icon_before(icon_name: String, label: Label) -> void:
	var parent := label.get_parent()
	var place := label.get_index()
	parent.remove_child(label)
	var pill := make_pill(icon_name, label)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(pill)
	parent.move_child(pill, place)


static func style_line_edit(field: LineEdit) -> void:
	field.custom_minimum_size.y = 44
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size", 16)
	field.add_theme_stylebox_override("normal", FantasySkin.field_style())
	field.add_theme_stylebox_override("focus", FantasySkin.field_style(true))
	field.add_theme_color_override("font_color", LIGHT_TEXT)
	field.add_theme_color_override("font_placeholder_color", MUTED_TEXT)
	field.add_theme_color_override("caret_color", GOLD)


static func make_icon(texture: Texture2D, size: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = "Icon"
	rect.texture = texture
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Takes every child out at once, so new ones can use the same names.
static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## A sunken frame with a picture in the middle, used for portraits.
static func make_portrait(texture: Texture2D, side: float) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2.ONE * side
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0E0C0A")
	style.border_color = GOLD_LINE
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(4.0)
	frame.add_theme_stylebox_override("panel", style)
	frame.add_child(make_icon(texture, side - 12.0))
	return frame


## A row of tabs with the current one in gold. `entries` are [id, text]; the
## buttons are named "<prefix>_<id>".
static func make_tabs(entries: Array, current: String, prefix: String, on_pick: Callable) -> HFlowContainer:
	# The ones that don't fit go to another line.
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	for entry: Array in entries:
		var tab := make_button(entry[1], Vector2(0, 42))
		tab.name = "%s_%s" % [prefix, entry[0]]
		tab.set_meta("tab", entry[0])
		tab.pressed.connect(func() -> void:
			mark_tab(tabs, entry[0])
			on_pick.call(entry[0])
		)
		tabs.add_child(tab)
	mark_tab(tabs, current)
	return tabs


static func mark_tab(tabs: Container, current: String) -> void:
	for tab: Button in tabs.get_children():
		FantasySkin.apply_button(tab, "gold" if tab.get_meta("tab") == current else "navy", 15)


## A field to look for something by its name; `on_search` gets the text.
static func make_search(prefix: String, hint: String, on_search: Callable, max_length := 40) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var input := LineEdit.new()
	input.name = prefix + "Search"
	input.placeholder_text = hint
	input.max_length = max_length
	input.custom_minimum_size = Vector2(0, 42)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.text_submitted.connect(on_search)
	row.add_child(input)
	var find := make_button("Buscar", Vector2(100, 42))
	find.name = prefix + "Find"
	find.size_flags_horizontal = Control.SIZE_FILL
	find.pressed.connect(func() -> void: on_search.call(input.text))
	row.add_child(find)
	return row


## "1 gema" or "3 gemas".
static func count_text(amount: int, one: String, many: String) -> String:
	return "%d %s" % [amount, one if amount == 1 else many]
