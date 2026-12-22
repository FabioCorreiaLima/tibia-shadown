extends Node

@export var end_screen_scene: PackedScene
@export var game_hud_scene: PackedScene

@onready var player: Player = %Player

var pause_menu_scene := preload('res://ui/scenes/pause_menu.tscn')
const RevivePopup = preload("res://ui/scenes/revive_popup.gd")
## Monsters this close are knocked out when the player gets back up.
const REVIVE_CLEAR_RADIUS := 220.0

var _revive_used := false

func _ready() -> void:
	player.health_component.died.connect(on_player_died)
	player.health_component.hold_death = true
	player.health_component.downed.connect(_on_player_downed)
	GameEvents.emit_stage_started(StringName(scene_file_path))
	$ArenaTimeUI.connect("pause_requested", _open_pause_menu)
	_setup_game_hud()
	var loot := StageLoot.new()
	loot.name = "StageLoot"
	loot.setup(NetworkManager.stage_loot)
	add_child(loot)
	# The online world times the hunt. This second record, kept in the server's
	# database, saves the result if the connection drops before the end.
	ApiClient.start_stage_run_for_scene(scene_file_path)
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
	# The HUD already shows the timer, the pause button and the XP bar,
	# so hide the older widgets instead of drawing them twice.
	$ArenaTimeUI.visible = false
	$ExperienceBar.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed('pause'):
		_open_pause_menu()
		get_viewport().set_input_as_handled()

func _open_pause_menu() -> void:
	if get_tree().paused:
		return
	add_child(pause_menu_scene.instantiate())

func _on_player_downed() -> void:
	if _revive_used:
		player.health_component.finish_death()
		return
	var popup := RevivePopup.new()
	popup.cost = ApiClient.revive_cost
	popup.gems = ApiClient.gems
	popup.pay_revive = ApiClient.revive_in_stage
	ApiClient.gems_changed.connect(popup.set_gems)
	popup.revived.connect(_revive_player)
	popup.gave_up.connect(_give_up)
	add_child(popup)
	get_tree().paused = true


func _revive_player() -> void:
	_revive_used = true
	get_tree().paused = false
	var health: HealthComponent = player.health_component
	health.revive(health.max_health)
	PortalEffects.teleport(player.get_parent(), "verdant", player.position)
	for enemy in get_tree().get_nodes_in_group(Groups.ENEMY):
		var body := enemy as Node2D
		if body == null or body.is_in_group(Groups.BOSS):
			continue
		if body.global_position.distance_to(player.global_position) <= REVIVE_CLEAR_RADIUS:
			var enemy_health := body.get_node_or_null("HealthComponent") as HealthComponent
			if enemy_health != null:
				enemy_health.damage(enemy_health.max_health)


func _give_up() -> void:
	get_tree().paused = false
	player.health_component.finish_death()


func on_player_died() -> void:
	GameEvents.emit_player_died(player)
	var end_screen_instance := end_screen_scene.instantiate()
	add_child(end_screen_instance)
	end_screen_instance.set_defeat()
	SaveManager.save()
