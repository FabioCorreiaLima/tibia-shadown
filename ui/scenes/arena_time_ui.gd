extends CanvasLayer

const DragonHudButtons = preload("res://ui/scripts/dragon_hud_buttons.gd")

signal pause_requested

@export var arena_time_manager: ArenaTimeManager
@onready var label: Label = $%Label

func _process(delta) -> void:
	if arena_time_manager == null:
		return
	
	var time_elapsed = arena_time_manager.get_time_elapsed()

	label.text = format_seconds_to_string(time_elapsed)

func _ready() -> void:
	var pause_button := Button.new()
	pause_button.name = "PauseButton"
	pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause_button.offset_left = -132.0
	pause_button.offset_top = 8.0
	pause_button.offset_right = -12.0
	pause_button.offset_bottom = 48.0
	pause_button.custom_minimum_size = Vector2(120, 40)
	DragonHudButtons.apply_if_available(pause_button, "Pause")
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	add_child(pause_button)

func format_seconds_to_string(seconds: float) -> String:
	var minutes = floor(seconds / 60)
	var remaining_seconds = seconds - (minutes * 60)
	
	return str(minutes) + ":" + ("%02d" % floor(remaining_seconds))
