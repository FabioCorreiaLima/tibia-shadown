extends Node2D
## The fight against the boss of the invasion. Everyone who went through the red
## portal is here, against the same boss with the same life. The server owns the
## boss and the hits; its attacks run on each player's game and hurt that player.

const PLAYER_SCENE := preload("res://entities/player/scenes/player.tscn")
const TOWN := "res://world/town/hub_world.tscn"
const ZOOM := 1.7
## Tall enough for the panel at the top not to cover the wall behind the boss.
const ROOM_ABOVE := 120
const FALL_SECONDS := 2.5
const FALL_TEXT := "Você caiu!\nO portal continua aberto: voltar não gasta stamina."

var player: Player
var boss := RaidBoss.new()
var hud := RaidArenaHud.new()
var _map := RaidArenaMap.new()
var _others := RemotePlayers.new()
var _blows := RaidBlows.new()
var _send_in := 0.0
## Falling, walking out or the end of the invasion: nobody fights any more.
var _over := false


func _ready() -> void:
	var opened := NetworkManager.raid.arena
	# It was over before the scene opened, or the connection fell.
	if opened.is_empty():
		_go_to_town.call_deferred()
		return
	y_sort_enabled = true
	_map.name = "Map"
	add_child(_map)
	_map.setup(opened["map"])
	_add_player(opened["you"])
	_others.name = "RemotePlayers"
	add_child(_others)
	_add_layers()
	if not _add_boss(opened):
		_leave.call_deferred()
		return
	_connect_network()
	_on_boss_changed(opened)
	_on_players_changed()


func _add_player(at: Vector2) -> void:
	player = PLAYER_SCENE.instantiate()
	player.town_mode = true
	player.position = at
	add_child(player)
	player.health_bar.visible = true
	player.health_component.hold_death = true
	player.health_component.downed.connect(_on_player_downed)
	var camera := Camera2D.new()
	camera.name = "ArenaCamera"
	camera.zoom = Vector2.ONE * ZOOM
	camera.limit_left = 0
	camera.limit_top = -ROOM_ABOVE
	camera.limit_right = int(_map.size.x)
	camera.limit_bottom = int(_map.size.y)
	camera.position_smoothing_enabled = true
	player.add_child(camera)
	camera.make_current()


## Where the spells of the boss draw what goes over everyone.
func _add_layers() -> void:
	var foreground := Node2D.new()
	foreground.name = "Foreground"
	foreground.z_index = 30
	foreground.add_to_group(Groups.FOREGROUND_LAYER)
	add_child(foreground)


## False when this game is too old to know the boss.
func _add_boss(opened: Dictionary) -> bool:
	boss.boss_data = BossRegistry.find(opened["boss"])
	if boss.boss_data == null:
		return false
	boss.name = "Boss"
	boss.invader_id = int(opened["id"])
	boss.position = opened["pos"]
	add_child(boss)
	hud.name = "RaidArenaHud"
	add_child(hud)
	hud.setup(boss.boss_data.display_name, opened["endsAt"], player.health_component)
	hud.left.connect(_leave)
	_blows.name = "RaidBlows"
	add_child(_blows)
	_blows.setup(_others, _target)
	return true


## What a blow of the others lands on.
func _target(id: int) -> RaidBoss:
	return boss if id == boss.invader_id and not _over else null


func _connect_network() -> void:
	NetworkManager.raid.boss_changed.connect(_on_boss_changed)
	NetworkManager.room.players_changed.connect(_on_players_changed)
	NetworkManager.room.position_corrected.connect(_on_corrected)
	NetworkManager.raid.ended.connect(_on_raid_ended)
	NetworkManager.raid.rewarded.connect(hud.show_prize)
	NetworkManager.raid.arena_lost.connect(_on_connection_lost)


func _process(delta: float) -> void:
	if _over or player == null:
		return
	_others.update_remote_nodes(delta)
	_send_in -= delta
	if _send_in <= 0.0:
		_send_in = 1.0 / RoomNet.SEND_RATE
		NetworkManager.room.send_state(player.global_position, str(player.player_texture.animation))


# ---------------------------------------------------------------- the server
func _on_boss_changed(state: Dictionary) -> void:
	boss.place = state["pos"]
	boss.set_life(state["hp"], state["max"])
	hud.show_life(state["hp"], state["max"])


func _on_players_changed() -> void:
	# Once it is over, the list is already of who is in town.
	if _over:
		return
	_others.sync_remote_nodes()
	hud.show_fighters(NetworkManager.room.count())


func _on_corrected(pos: Vector2) -> void:
	if not _over:
		player.global_position = pos


func _on_raid_ended(won: bool) -> void:
	if not _stop():
		return
	if won:
		boss.set_life(0.0, 1.0)
		hud.show_life(0.0, 1.0)
		boss.fall()
		hud.show_result("%s caiu!" % boss.boss_data.display_name, "A cidade venceu a invasão.")
	else:
		hud.show_result("O tempo acabou", "%s foi embora antes de cair." % boss.boss_data.display_name)


func _on_connection_lost() -> void:
	if _stop():
		_go_to_town()


# ---------------------------------------------------------------- leaving
func _on_player_downed() -> void:
	if not _stop():
		return
	hud.say(FALL_TEXT)
	await get_tree().create_timer(FALL_SECONDS).timeout
	_leave()


## Holds everything still. False when it was already over.
func _stop() -> bool:
	if _over:
		return false
	_over = true
	player.input.enabled = false
	player.get_node("Abilities").process_mode = Node.PROCESS_MODE_DISABLED
	boss.set_physics_process(false)
	return true


func _leave() -> void:
	_over = true
	NetworkManager.raid.leave_arena()
	_go_to_town()


func _go_to_town() -> void:
	ScreenTransition.transition_to_scene(TOWN)
