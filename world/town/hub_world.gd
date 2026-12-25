class_name HubWorld
extends Node2D
## The town everyone meets in after picking a character: townspeople, the
## portal to the stages, the training ground and the other players. It puts
## the town together; each part does its own work: `desk` opens windows, `talk`
## finds who is near, `trips` leaves town and `news` hears the server.

const LAYOUT_PATH := "res://world/town/data/hub_layout.json"
const PLAYER_SCENE := preload("res://entities/player/scenes/player.tscn")
const CAMERA_ZOOM := Vector2(1.7, 1.7)
## Room for the panel at the top of the screen.
const CAMERA_TOP := -90
const NAME_TAG_Y := -50.0
const BLINK := "prism_blink_blink_in"
const BLINK_OFFSET := Vector2(0, -16)

var player: Player
## The windows of the town, such as windows.market or windows.guild.
var windows := TownWindows.new(self)
var desk: TownDesk
var talk: TownTalk
var trips: TownTrips
var news: TownNews
var hud: TownHud
var npcs: TownNpcs
var raid: RaidLayer
var training: TrainingGround
var idle_training: IdleTraining
var remote_players: RemotePlayers
var _layout: Dictionary = {}
var _send_timer := 0.0


func _ready() -> void:
	_layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	_build_places()
	_build_hud()
	_build_raid()
	_build_parts()
	NetworkManager.room.players_changed.connect(_on_players_changed)
	NetworkManager.room.position_corrected.connect(func(at: Vector2) -> void: player.global_position = at)
	NetworkManager.room.outfit_changed.connect(_on_outfit_changed)
	ApiClient.outfits.changed.connect(apply_outfits)
	PlayerInventory.changed.connect(_refresh_hud)
	ApiClient.idle.changed.connect(func(_status: Dictionary) -> void: _refresh_hud())
	_enter_town()


func _process(delta: float) -> void:
	_send_timer -= delta
	if _send_timer <= 0.0 and not trips.leaving and not ApiClient.idle.is_away():
		_send_timer = 1.0 / RoomNet.SEND_RATE
		var texture := player.get_node("%PlayerTexture") as AnimatedSprite2D
		NetworkManager.room.send_state(player.global_position, str(texture.animation))
	remote_players.update_remote_nodes(delta)


## A message in the middle of the screen, for what happens in the town.
func notice(message: String) -> void:
	hud.notice(message)


## A short line at the foot of the screen, for an answer to the player.
func toast(message: String) -> void:
	hud.toast(message)


func open_npc(npc_id: String) -> void:
	var data := npcs.data_of(npc_id)
	if not data.is_empty():
		windows.npc.open_npc(data)


## Puts the outfits on again: this character's and everyone else's in town.
func apply_outfits() -> void:
	player.wear_outfit()
	hud.top.show_portrait(PlayerInventory.vocation_id())
	remote_players.apply_outfits()


# ---------------------------------------------------------------- building
func _add(part: Node, node_name: String) -> Node:
	part.name = node_name
	add_child(part)
	return part


func _place(key: String) -> Vector2:
	return Vector2(float(_layout[key][0]), float(_layout[key][1]))


func _build_places() -> void:
	var map := _add(TownMap.new(), "TownMap") as TownMap
	map.setup(_layout.get("props", []), _layout.get("walls", []))
	_spawn_player()
	npcs = _add(TownNpcs.new(), "NPCs") as TownNpcs
	npcs.setup(_layout.get("npcs", []), player)
	training = _add(TrainingGround.new(), "TrainingGround") as TrainingGround
	training.setup(_layout["training"], player)
	training.training_changed.connect(func(active: bool) -> void:
		if active:
			toast("Campo de treino: seus ataques e magias acertam os bonecos."))
	remote_players = _add(RemotePlayers.new(), "RemotePlayers") as RemotePlayers


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate() as Player
	player.town_mode = true
	player.position = _place("spawn")
	player.get_node("Abilities").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(player)
	player.add_child(TownSprites.name_tag(_player_name(), TownSprites.vocation_color(PlayerInventory.vocation_id()), NAME_TAG_Y))
	var size := _place("size")
	var camera := Camera2D.new()
	camera.name = "TownCamera"
	camera.zoom = CAMERA_ZOOM
	camera.limit_left = 0
	camera.limit_top = CAMERA_TOP
	camera.limit_right = int(size.x)
	camera.limit_bottom = int(size.y)
	camera.position_smoothing_enabled = true
	player.add_child(camera)
	camera.make_current()


func _build_hud() -> void:
	hud = _add(TownHud.new(), "TownHud") as TownHud
	hud.build_hud()
	hud.menu_pressed.connect(windows.menu.open_menu)
	hud.chat_pressed.connect(windows.chat.open_chat)
	idle_training = _add(IdleTraining.new(), "IdleTraining") as IdleTraining
	idle_training.away_changed.connect(_show_away)
	idle_training.setup(hud, training)


func _build_raid() -> void:
	raid = _add(RaidLayer.new(), "RaidLayer") as RaidLayer
	raid.setup(player, training, hud.raid_banner)
	(_add(RaidBlows.new(), "RaidBlows") as RaidBlows).setup(remote_players, raid.invader)


func _build_parts() -> void:
	desk = _add(TownDesk.new(), "Desk") as TownDesk
	desk.setup(player)
	var portal := TownPortal.new()
	portal.position = _place("portal")
	_add(portal, "Portal")
	portal.setup(player, _layout.get("portal_art", {}))
	trips = _add(TownTrips.new(), "Trips") as TownTrips
	trips.setup(self, portal)
	talk = _add(TownTalk.new(), "Talk") as TownTalk
	talk.setup(self)
	hud.talk_pressed.connect(talk.interact)
	news = _add(TownNews.new(), "News") as TownNews
	news.setup(self)


## Shows what is already known, tells the server we are here and asks for news.
func _enter_town() -> void:
	ContentService.check_for_updates()
	# Back in town: the next trip starts at normal danger unless picked again.
	ApiClient.danger.current = 0
	if not NetworkManager.stage.current.is_empty():
		NetworkManager.stage.leave()
	if not NetworkManager.is_online() and not NetworkManager.is_connecting():
		NetworkManager.connect_online()
	news.show_known()
	_on_players_changed()
	ApiClient.town.refresh()


# ---------------------------------------------------------------- what is shown
static func _player_name() -> String:
	var written := str(SaveManager.get_player_name()).strip_edges()
	return written if not written.is_empty() else "Aventureiro"


func _refresh_hud() -> void:
	hud.top.set_player_info(_player_name(), PlayerInventory.vocation_id(), PlayerInventory.player_level())
	hud.top.set_gold(PlayerInventory.gold())
	hud.top.show_net_status(NetworkManager.status_text())


func _on_players_changed() -> void:
	remote_players.sync_remote_nodes()
	_refresh_hud()


## Out of sight and still while it trains or hunts offline; the player goes on
## watching the town.
func _show_away(away: bool) -> void:
	player.visible = not away
	player.process_mode = Node.PROCESS_MODE_DISABLED if away else Node.PROCESS_MODE_INHERIT
	PortalEffects.play(self, BLINK, player.position + BLINK_OFFSET)


func _on_outfit_changed(player_id: int, outfit: String) -> void:
	if player_id == int(ApiClient.active_player.get("id", 0)):
		ApiClient.outfits.worn = "" if outfit == Outfits.DEFAULT else outfit
		PortalEffects.play(player, BLINK, BLINK_OFFSET)
	apply_outfits()
