class_name Toasts
extends CanvasLayer
## Short messages at the foot of the screen, above every window. There is one
## of these for the whole game, made by the first message. A message seen again
## only gets more time, and long ones stay longer.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const NODE_NAME := "Toasts"
const LAYER := 90
const MOST_AT_ONCE := 3
const SHORTEST_SECONDS := 1.6
const SECONDS_PER_LETTER := 0.045
const LONGEST_SECONDS := 7.0
const FADE_SECONDS := 0.45

var _column: VBoxContainer
var _fades: Dictionary = {}   # message box -> its Tween


## `from` is any node of the game's tree.
static func say(from: Node, message: String, color: Color = PixelUI.LIGHT_TEXT) -> void:
	var root := from.get_tree().root
	var toasts := root.get_node_or_null(NODE_NAME) as Toasts
	if toasts == null:
		toasts = Toasts.new()
		root.add_child(toasts)
	toasts._show(message, color)


## The messages on screen, the newest last.
static func shown(from: Node) -> PackedStringArray:
	var texts := PackedStringArray()
	var toasts := from.get_tree().root.get_node_or_null(NODE_NAME) as Toasts
	if toasts != null:
		for box in toasts._column.get_children():
			texts.append(_label_of(box).text)
	return texts


func _init() -> void:
	name = NODE_NAME
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_column = VBoxContainer.new()
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_column.offset_bottom = -28.0
	_column.add_theme_constant_override("separation", 6)
	add_child(_column)


func _show(message: String, color: Color) -> void:
	for box in _column.get_children():
		if _label_of(box).text == message:
			_column.move_child(box, -1)
			_fade_later(box, message)
			return
	while _column.get_child_count() >= MOST_AT_ONCE:
		_remove(_column.get_child(0))
	var added := _make_box(message, color)
	_column.add_child(added)
	_fade_later(added, message)


func _make_box(message: String, color: Color) -> PanelContainer:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.15, 0.96)
	style.border_color = PixelUI.GOLD_LINE
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14.0
	style.content_margin_top = 8.0
	style.content_margin_right = 14.0
	style.content_margin_bottom = 8.0
	box.add_theme_stylebox_override("panel", style)
	var label := PixelUI.make_label(message, 15, color, true)
	var room := get_tree().root.get_visible_rect().size.x - 60.0
	label.custom_minimum_size.x = clampf(message.length() * 9.0, 180.0, clampf(room, 180.0, 420.0))
	box.add_child(label)
	return box


func _fade_later(box: Control, message: String) -> void:
	if _fades.has(box):
		(_fades[box] as Tween).kill()
	box.modulate.a = 1.0
	var fade := box.create_tween()
	fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_interval(clampf(message.length() * SECONDS_PER_LETTER, SHORTEST_SECONDS, LONGEST_SECONDS))
	fade.tween_property(box, "modulate:a", 0.0, FADE_SECONDS)
	fade.tween_callback(_remove.bind(box))
	_fades[box] = fade


func _remove(box: Node) -> void:
	_fades.erase(box)
	_column.remove_child(box)
	box.queue_free()


static func _label_of(box: Node) -> Label:
	return box.get_child(0) as Label
