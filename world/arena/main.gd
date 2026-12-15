extends Node

@export var end_screen_scene: PackedScene
@export var game_hud_scene: PackedScene
@export var dual_screen_scene: PackedScene

@onready var player: Player = %Player

var pause_menu_scene = preload('res://ui/scenes/pause_menu.tscn')

func _ready():
	player.health_component.died.connect(on_player_died)
	$ArenaTimeUI.connect("pause_requested", _open_pause_menu)
	_setup_game_hud()
	# Solo, the server starts the clock now. Online, it already did at the portal.
	if NetworkManager.in_stage.is_empty():
		ApiClient.start_stage_run_for_scene(scene_file_path)

func _setup_game_hud() -> void:
	if game_hud_scene == null:
		return
	# The HUD looks the managers up by group.
	$ExperienceManager.add_to_group("experience_manager")
	$ArenaTimeManager.add_to_group("arena_time_manager")
	var hud = game_hud_scene.instantiate()
	add_child(hud)
	if hud.has_signal("pause_requested"):
		hud.pause_requested.connect(_open_pause_menu)
	# The HUD already shows the timer, the pause button and the XP bar,
	# so hide the older widgets instead of drawing them twice.
	$ArenaTimeUI.visible = false
	$ExperienceBar.visible = false

	if dual_screen_scene != null:
		var dual = dual_screen_scene.instantiate()
		add_child(dual)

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
