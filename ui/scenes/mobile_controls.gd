extends CanvasLayer
class_name MobileControls

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

@onready var joystick: MobileVirtualJoystick = $Controls/Joystick
@onready var dash_button: Button = $Controls/DashButton
@onready var pause_button: Button = $Controls/PauseButton
@onready var controls: Control = $Controls

func _ready() -> void:
	visible = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if not visible:
		set_process(false)
		return
	# Keeps checking while the game is paused, so the controls come back
	# only when the window or pause menu closes.
	process_mode = Node.PROCESS_MODE_ALWAYS

	dash_button.button_down.connect(_send_action.bind("dash", true))
	dash_button.button_up.connect(_send_action.bind("dash", false))
	pause_button.button_down.connect(_send_action.bind("pause", true))
	pause_button.button_up.connect(_send_action.bind("pause", false))

## Hides the joystick and buttons while a window is open or the game is
## paused, so they don't cover the window's buttons.
func _process(_delta: float) -> void:
	var covered := get_tree().paused or _window_open()
	if controls.visible == covered:
		controls.visible = not covered
		if covered:
			joystick.release()
			_send_action("dash", false)


func _window_open() -> bool:
	for backdrop in get_tree().get_nodes_in_group(PixelUI.MODAL_GROUP):
		if backdrop is CanvasItem and backdrop.is_visible_in_tree():
			return true
	return false


func get_movement_vector() -> Vector2:
	return joystick.get_direction()

func set_pause_button_visible(value: bool) -> void:
	pause_button.visible = value

func set_dash_button_visible(value: bool) -> void:
	dash_button.visible = value

func _send_action(action_name: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action_name
	event.pressed = pressed
	Input.parse_input_event(event)
