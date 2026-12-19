extends CanvasLayer
class_name MobileControls

@onready var joystick: MobileVirtualJoystick = $Controls/Joystick
@onready var dash_button: Button = $Controls/DashButton
@onready var pause_button: Button = $Controls/PauseButton

func _ready() -> void:
	visible = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if not visible:
		return

	dash_button.button_down.connect(_send_action.bind("dash", true))
	dash_button.button_up.connect(_send_action.bind("dash", false))
	pause_button.button_down.connect(_send_action.bind("pause", true))
	pause_button.button_up.connect(_send_action.bind("pause", false))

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
