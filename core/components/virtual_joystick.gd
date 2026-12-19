extends Control
class_name MobileVirtualJoystick

const RADIUS := 42.0
const DEADZONE := 0.14

var _touch_index := -1
var _mouse_pressed := false
var _direction := Vector2.ZERO

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_update_direction(event.position)
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			_update_direction(size * 0.5)
		accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_direction(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_pressed = event.pressed
		if _mouse_pressed:
			_update_direction(event.position)
		else:
			_update_direction(size * 0.5)
		accept_event()
	elif event is InputEventMouseMotion and _mouse_pressed:
		_update_direction(event.position)
		accept_event()

## Lets go of the stick, as if the finger left it.
func release() -> void:
	_touch_index = -1
	_mouse_pressed = false
	_update_direction(size * 0.5)


func get_direction() -> Vector2:
	return _direction

func _update_direction(position: Vector2) -> void:
	var displacement := (position - size * 0.5).limit_length(RADIUS)
	_direction = displacement / RADIUS
	if _direction.length() < DEADZONE:
		_direction = Vector2.ZERO
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, 60.0, Color(0.05, 0.07, 0.12, 0.48))
	draw_arc(center, 60.0, 0.0, TAU, 48, Color(0.26, 0.88, 0.70, 0.8), 2.0)
	draw_circle(center + _direction * RADIUS, 21.0, Color(0.26, 0.88, 0.70, 0.82))
