extends Node
## Keeps the menus made as .tscn (options, pause, end of the hunt) usable on
## any window size: the main panel follows the width of the window, the buttons
## are tall enough to touch and, when asked, the painting of the other screens
## goes behind. Put it in with LegacyMenuLayout.install(...).

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const BUTTON_SIZE := Vector2(200.0, 42.0)
const SIDE_MARGIN := 24.0
## What the panel's frame takes from the height, with a little air.
const PANEL_FRAME := 60.0

var _panel: Control
var _scroll: TouchScroll
var _min_width := 0.0
var _max_width := 0.0


static func install(layer: CanvasLayer, panel: PanelContainer, add_background: bool, min_width: float, max_width: float) -> Node:
	if add_background:
		var background := PixelUI.make_background()
		layer.add_child(background)
		layer.move_child(background, 0)
	for button: Button in layer.find_children("*", "Button", true, false):
		button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, BUTTON_SIZE.y)
		if button.get_parent() is VBoxContainer:
			button.custom_minimum_size.x = maxf(button.custom_minimum_size.x, BUTTON_SIZE.x)
	panel.add_theme_stylebox_override("panel", FantasySkin.ornate_panel_style())
	var helper: Node = (load("res://ui/scripts/legacy_menu_layout.gd") as GDScript).new()
	helper.name = "LegacyMenuLayout"
	helper._panel = panel
	helper._scroll = _put_in_scroll(panel, panel.get_child(0) as Container)
	helper._min_width = min_width
	helper._max_width = max_width
	layer.add_child(helper)
	return helper


static func _put_in_scroll(panel: PanelContainer, inside: Container) -> TouchScroll:
	# Leaving the tree makes the nodes forget their scene, and with it the
	# %UniqueName of each one.
	var named := inside.find_children("*", "", true, true).filter(func(node: Node) -> bool: return node.owner == inside.owner)
	var scene := inside.owner
	panel.remove_child(inside)
	var scroll := TouchScroll.new(0, inside)
	panel.add_child(scroll)
	for node in named:
		node.owner = scene
	return scroll


func _ready() -> void:
	get_viewport().size_changed.connect(_update_layout)
	_panel.resized.connect(_center_pivot)
	_scroll.content.minimum_size_changed.connect(_update_layout)
	_update_layout()
	_center_pivot()


## The panel grows from its middle when it opens.
func open() -> void:
	_scale(Vector2.ZERO, Vector2.ONE, Tween.EASE_OUT)


func close() -> void:
	await _scale(Vector2.ONE, Vector2.ZERO, Tween.EASE_IN).finished


func _scale(from: Vector2, to: Vector2, ease_type: Tween.EaseType) -> Tween:
	_panel.scale = from
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_panel, "scale", to, 0.3).set_ease(ease_type).set_trans(Tween.TRANS_BACK)
	return tween


func _update_layout() -> void:
	var room := get_viewport().get_visible_rect().size
	_panel.custom_minimum_size.x = minf(clampf(room.x - SIDE_MARGIN * 2.0, _min_width, _max_width), room.x - 8.0)
	# As tall as what is inside; on a low window it scrolls.
	_scroll.custom_minimum_size.y = minf(_scroll.content.get_combined_minimum_size().y, room.y - PANEL_FRAME)


func _center_pivot() -> void:
	_panel.pivot_offset = _panel.size / 2.0
