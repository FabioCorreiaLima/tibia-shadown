extends Control
class_name MapCarouselPreview

signal stage_changed(index: int)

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
	slide_tween.tween_method(_set_slide_progress, 0.0, 1.0, 0.24)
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

func _begin_gesture(position: Vector2) -> void:
	_touch_start = position
	_gesture_active = true

func _finish_gesture(position: Vector2) -> void:
	if not _gesture_active:
		return
	_gesture_active = false
	var horizontal_delta := position.x - _touch_start.x
	if absf(horizontal_delta) >= 36.0:
		advance(-1 if horizontal_delta < 0.0 else 1)
	elif _touch_start.x < size.x * 0.22:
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
		_draw_map_card(current_x)
		_draw_map_card(current_x + _slide_direction * size.x)
	else:
		_draw_map_card(0.0)

func _draw_map_card(offset_x: float) -> void:
	var card := Rect2(Vector2(offset_x, 0.0), size)
	var palette := _palette()
	draw_rect(card, palette["background"])
	var map_rect := Rect2(offset_x + 12.0, 22.0, size.x - 24.0, size.y - 34.0)
	draw_rect(map_rect, palette["ground"])
	_draw_crossroads(map_rect, palette["path"])
	draw_rect(card, Color("#E0B965"), false, 3.0)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(offset_x + 10.0, 17.0),
		"ARENA ORIGINAL (TEMPORARIA)",
		HORIZONTAL_ALIGNMENT_LEFT,
		size.x - 20.0,
		10,
		Color("#FFF0D7")
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(offset_x + 10.0, size.y - 6.0),
		"Deslize para trocar de fase",
		HORIZONTAL_ALIGNMENT_LEFT,
		size.x - 20.0,
		11,
		Color("#FFF0D7")
	)
	_draw_arrow(Vector2(offset_x + 8.0, size.y * 0.5), -1)
	_draw_arrow(Vector2(offset_x + size.x - 8.0, size.y * 0.5), 1)

func _draw_crossroads(rect: Rect2, path_color: Color) -> void:
	draw_rect(Rect2(rect.position.x + rect.size.x * 0.43, rect.position.y, rect.size.x * 0.14, rect.size.y), path_color)
	draw_rect(Rect2(rect.position.x, rect.position.y + rect.size.y * 0.43, rect.size.x, rect.size.y * 0.14), path_color)
	draw_circle(rect.position + rect.size * 0.5, 7.0, Color("#F0C66C"))

func _palette() -> Dictionary:
	return {
		"background": Color("#30212B"),
		"ground": Color("#4A3540"),
		"path": Color("#986C58")
	}

func _draw_arrow(center: Vector2, direction: int) -> void:
	var arrow_points := PackedVector2Array([
		center + Vector2(direction * 7.0, -10.0),
		center + Vector2(-direction * 5.0, 0.0),
		center + Vector2(direction * 7.0, 10.0)
	])
	draw_colored_polygon(arrow_points, Color("#FFF0D7"))
