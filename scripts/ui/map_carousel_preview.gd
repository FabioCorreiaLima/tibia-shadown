extends Control
class_name MapCarouselPreview

signal stage_changed(index: int)

const STAGE_PALETTES: Array[Dictionary] = [
	{"background": Color("#2A1D28"), "ground": Color("#46313E"), "path": Color("#9A6B56"), "accent": Color("#F5C64E")},
	{"background": Color("#1C2B22"), "ground": Color("#2D4735"), "path": Color("#7A6850"), "accent": Color("#8BD47E")},
	{"background": Color("#2E2720"), "ground": Color("#4B4034"), "path": Color("#9E8869"), "accent": Color("#E0B965")},
	{"background": Color("#1B2838"), "ground": Color("#2B4159"), "path": Color("#799AB5"), "accent": Color("#9BE0FF")},
]

var stage_count := 1
var selected_index := 0

var _touch_start := Vector2.ZERO
var _gesture_active := false
var _slide_direction := 1
var _next_index := 0
var _slide_progress := 0.0
var _is_animating := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true
	queue_redraw()


func show_stage(index: int) -> void:
	if stage_count <= 0:
		push_error("Map carousel requires at least one stage.")
		return
	selected_index = posmod(index, stage_count)
	stage_changed.emit(selected_index)
	queue_redraw()


func advance(direction: int) -> void:
	if _is_animating or stage_count <= 1 or direction == 0:
		return
	_slide_direction = 1 if direction > 0 else -1
	_next_index = posmod(selected_index + _slide_direction, stage_count)
	_is_animating = true
	var slide_tween := create_tween()
	slide_tween.tween_method(_set_slide_progress, 0.0, 1.0, 0.22)
	slide_tween.finished.connect(_finish_slide)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_gesture(event.position)
		else:
			_finish_gesture(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_gesture(event.position)
		else:
			_finish_gesture(event.position)
		accept_event()


func _begin_gesture(pos: Vector2) -> void:
	_touch_start = pos
	_gesture_active = true


func _finish_gesture(pos: Vector2) -> void:
	if not _gesture_active:
		return
	_gesture_active = false
	var horizontal_delta := pos.x - _touch_start.x
	if absf(horizontal_delta) >= 32.0:
		advance(-1 if horizontal_delta > 0.0 else 1)
	elif _touch_start.x < size.x * 0.28:
		advance(-1)
	else:
		advance(1)


func _set_slide_progress(value: float) -> void:
	_slide_progress = value
	queue_redraw()


func _finish_slide() -> void:
	selected_index = _next_index
	_slide_progress = 0.0
	_is_animating = false
	stage_changed.emit(selected_index)
	queue_redraw()


func _draw() -> void:
	if _is_animating:
		var current_x := -_slide_direction * _slide_progress * size.x
		_draw_map_card(current_x, selected_index)
		_draw_map_card(current_x + _slide_direction * size.x, _next_index)
	else:
		_draw_map_card(0.0, selected_index)


func _draw_map_card(offset_x: float, stage_idx: int) -> void:
	var card := Rect2(Vector2(offset_x, 0.0), size)
	var palette := _palette_for(stage_idx)
	draw_rect(card, palette["background"])

	var map_rect := Rect2(offset_x + 14.0, 14.0, maxf(size.x - 28.0, 20.0), maxf(size.y - 42.0, 20.0))
	draw_rect(map_rect, palette["ground"])
	_draw_crossroads(map_rect, palette["path"], palette["accent"])
	draw_rect(map_rect, Color(1, 1, 1, 0.14), false, 2.0)
	draw_rect(card, Color("#E0B965"), false, 3.0)

	# Indicadores de página centralizados no rodapé
	var dot_spacing := 14.0
	var total_dots_w := float(maxi(stage_count - 1, 0)) * dot_spacing
	var start_dot_x := offset_x + (size.x - total_dots_w) * 0.5
	var dot_y := size.y - 14.0
	for i in range(stage_count):
		var dot_color: Color = palette["accent"] if i == stage_idx else Color(1, 1, 1, 0.35)
		var radius := 4.5 if i == stage_idx else 3.0
		draw_circle(Vector2(start_dot_x + float(i) * dot_spacing, dot_y), radius, dot_color)

	_draw_arrow(Vector2(offset_x + 22.0, size.y * 0.5 - 4.0), -1)
	_draw_arrow(Vector2(offset_x + size.x - 22.0, size.y * 0.5 - 4.0), 1)


func _draw_crossroads(rect: Rect2, path_color: Color, accent_color: Color) -> void:
	draw_rect(Rect2(rect.position.x + rect.size.x * 0.43, rect.position.y, rect.size.x * 0.14, rect.size.y), path_color)
	draw_rect(Rect2(rect.position.x, rect.position.y + rect.size.y * 0.43, rect.size.x, rect.size.y * 0.14), path_color)
	draw_circle(rect.position + rect.size * 0.5, 7.0, accent_color)


func _palette_for(stage_idx: int) -> Dictionary:
	return STAGE_PALETTES[posmod(stage_idx, STAGE_PALETTES.size())]


func _draw_arrow(center: Vector2, direction: int) -> void:
	draw_circle(center, 12.0, Color(0.05, 0.06, 0.10, 0.55))
	var arrow_points := PackedVector2Array([
		center + Vector2(-direction * 4.0, -7.0),
		center + Vector2(direction * 5.0, 0.0),
		center + Vector2(-direction * 4.0, 7.0)
	])
	draw_colored_polygon(arrow_points, Color("#FFF0D7"))
