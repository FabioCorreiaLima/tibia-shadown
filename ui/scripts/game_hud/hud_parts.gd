class_name HudParts
extends RefCounted
## Small pieces the parts of the stage HUD share.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const PANEL_COLOR := Color(0.08, 0.07, 0.06, 0.82)


static func panel(min_size := Vector2.ZERO) -> PanelContainer:
	var box := PixelUI.make_panel(PANEL_COLOR, min_size, PixelUI.GOLD_LINE)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


## A row or column that lets the touch through to the game below.
static func passive(box: BoxContainer, separation: int) -> BoxContainer:
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", separation)
	return box


static func outlined_label(font_size: int, color: Color, outline := 5) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", outline)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


## A label that covers `parent`, with its text in the middle.
static func centered_over(parent: Control, label: Label) -> Label:
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


## An icon with a number; returns the number's label.
static func stat_chip(parent: Container, icon_name: String) -> Label:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.45)
	style.set_corner_radius_all(4)
	style.content_margin_left = 3
	style.content_margin_right = 4
	chip.add_theme_stylebox_override("panel", style)
	parent.add_child(chip)
	var row := passive(HBoxContainer.new(), 3)
	chip.add_child(row)
	row.add_child(PixelUI.make_pixel_icon(icon_name, Vector2(16, 16)))
	var label := outlined_label(13, PixelUI.INK)
	label.text = "0"
	row.add_child(label)
	return label
