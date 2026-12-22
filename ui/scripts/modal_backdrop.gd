class_name ModalBackdrop
extends ColorRect
## The dark screen behind an open window. It keeps clicks away from what is
## under it and closes the window with Esc or the phone's Back button. The
## window opened last is the last of the tree, so it hears the key first.

## MobileControls hides the joystick and buttons while one of these is open.
const GROUP := &"modal_backdrop"

var _on_close: Callable


func _init(on_close: Callable) -> void:
	_on_close = on_close
	color = Color(0.04, 0.05, 0.08, 0.72)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_to_group(GROUP)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_close.call()
