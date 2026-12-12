extends Node

@export var end_screen_scene: PackedScene

@onready var player: Player = %Player

var pause_menu_scene = preload('res://scenes/ui/pause_menu.tscn')

func _ready():
	player.health_component.died.connect(on_player_died)
	$ArenaTimeUI.connect("pause_requested", _open_pause_menu)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed('pause'):
		_open_pause_menu()
		get_tree().root.set_input_as_handled()

func _open_pause_menu() -> void:
	if get_tree().paused:
		return
	add_child(pause_menu_scene.instantiate())

func on_player_died():
	var end_screen_instance = end_screen_scene.instantiate()
	add_child(end_screen_instance)
	end_screen_instance.set_defeat()
	SaveManager.save()
