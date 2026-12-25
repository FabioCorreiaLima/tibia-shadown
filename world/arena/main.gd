extends Node

@export var end_screen_scene: PackedScene
@export var game_hud_scene: PackedScene

@onready var player: Player = %Player

var pause_menu_scene := preload('res://ui/scenes/pause_menu.tscn')

@onready var _lives := StageLives.new(player)

func _ready() -> void:
	player.health_component.died.connect(on_player_died)
	GameEvents.emit_stage_started(StringName(scene_file_path))
	add_child(_lives)
	_setup_game_hud()
	add_child(HuntStatistics.new(player))
	add_child(HuntSpeed.new())
	var loot := StageLoot.new()
	loot.name = "StageLoot"
	loot.setup(NetworkManager.stage.loot)
	add_child(loot)
	# The online world times the hunt. This second record, kept in the server's
	# database, saves the result if the connection drops before the end.
	ApiClient.stages.start_for_scene(scene_file_path)
	PortalEffects.teleport(player.get_parent(), StageRegistry.portal_theme(scene_file_path), player.position)

func _setup_game_hud() -> void:
	if game_hud_scene == null:
		return
	# The HUD looks the managers up by group.
	$ExperienceManager.add_to_group(Groups.EXPERIENCE_MANAGER)
	$ArenaTimeManager.add_to_group(Groups.ARENA_TIME_MANAGER)
	var hud := game_hud_scene.instantiate()
	add_child(hud)
	if hud.has_signal("pause_requested"):
		hud.pause_requested.connect(_open_pause_menu)
		hud.show_hearts(_lives.hearts)
		_lives.hearts_changed.connect(hud.show_hearts)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		_open_pause_menu()
		get_viewport().set_input_as_handled()

func _open_pause_menu() -> void:
	if get_tree().paused:
		return
	add_child(pause_menu_scene.instantiate())

func on_player_died() -> void:
	GameEvents.emit_player_died(player)
	var end_screen_instance := end_screen_scene.instantiate()
	add_child(end_screen_instance)
	end_screen_instance.set_defeat()
	SaveManager.save()
