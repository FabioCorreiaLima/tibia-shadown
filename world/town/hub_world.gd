extends Node2D
## The town everyone meets in after picking a character: NPCs for the market,
## the smith, the bank and missions, and a portal to every hunting ground.
## When NetworkManager is in a room, other players walk around here too.

const LAYOUT_PATH := "res://world/town/data/hub_layout.json"
const PLAYER_SCENE := preload("res://entities/player/scenes/player.tscn")
const SHOP_SCREEN := preload("res://ui/scenes/shop_screen.tscn")
const INVENTORY_SCREEN := preload("res://ui/scenes/inventory_screen.tscn")
const MISSIONS_SCREEN := preload("res://ui/scenes/missions_screen.tscn")
const PROFILE_SCREEN := preload("res://ui/scenes/profile_screen.tscn")
const TALENT_SCREEN := preload("res://ui/scenes/talent_screen.tscn")
const ARENA := "res://world/duel_arena/duel_arena.tscn"
const TALK_DISTANCE := 62.0
## Above the town's HUD (3) and the raid banner (5).
const WINDOW_LAYER := 6
## What the player can talk to right now (the "kind" key of _nearby).
const NEARBY_DEPARTURE := "departure"
const NEARBY_NPC := "npc"
const NEARBY_PORTAL := "portal"
const NEARBY_PLAYER := "player"

var player: Player
## The windows of the town, such as windows.market or windows.guild.
var windows := TownWindows.new(self)
var _layout: Dictionary = {}
var _nearby: Dictionary = {}    # what the player can talk to now
var _send_timer := 0.0
var _open_windows := 0
var _entering := false          # on the way to a stage or to the arena
var _npcs: TownNpcs
var _portal: TownPortal
var _training: TrainingGround
var _raid: RaidLayer
var _town_hud: TownHud
var _remote_players: RemotePlayers


func _ready() -> void:
	_layout = _load_layout()
	_build_map()
	_spawn_player()
	_build_npcs()
	_build_portal()
	_build_training()
	_build_remote_players()
	_build_hud()
	_build_raid()
	_connect_network()
	_connect_api()
	_enter_town()


func _connect_network() -> void:
	NetworkManager.status_changed.connect(_town_hud.show_net_status)
	NetworkManager.players_changed.connect(_on_players_changed)
	NetworkManager.position_corrected.connect(_on_server_position)
	NetworkManager.server_error.connect(_toast)
	NetworkManager.chat_received.connect(_on_chat)
	NetworkManager.portal_countdown.connect(_portal.show_remote_departure)
	NetworkManager.portal_cancelled.connect(_portal.remove_remote_departure)
	NetworkManager.raid_changed.connect(_raid.sync)
	_raid.player_knocked_out.connect(func(seconds: float) -> void:
		notice("Você caiu! De volta à luta em %d segundos." % int(seconds)))
	NetworkManager.raid_started.connect(func(_count: int) -> void:
		notice("Invasão! Monstros cercam a praça. Quem lutar ganha ouro."))
	NetworkManager.raid_ended.connect(func(won: bool) -> void:
		notice("A cidade venceu a invasão!" if won else "Os invasores foram embora antes de cair."))
	NetworkManager.raid_rewarded.connect(_on_raid_reward)
	NetworkManager.duel_invited.connect(windows.duels.on_duel_invited)
	NetworkManager.duel_sent.connect(func(_id: int, to_name: String) -> void: notice("Convite de duelo enviado para %s." % to_name))
	NetworkManager.duel_declined.connect(windows.duels.on_duel_declined)
	NetworkManager.duel_cancelled.connect(windows.duels.on_duel_cancelled)
	NetworkManager.duel_finished.connect(windows.duels.show_duel_result)
	NetworkManager.arena_started.connect(_enter_arena)
	NetworkManager.arena_waiting_changed.connect(windows.duels.on_arena_waiting)
	NetworkManager.outfit_changed.connect(_on_outfit_changed)


func _connect_api() -> void:
	ApiClient.outfits_changed.connect(apply_outfits)
	ApiClient.daily_creature_changed.connect(_town_hud.on_daily_creature)
	ApiClient.daily_boss_changed.connect(_town_hud.on_daily_boss)
	ApiClient.timed_events_changed.connect(_town_hud.on_timed_events)
	ApiClient.gems_changed.connect(_town_hud.on_gems_changed)
	PlayerInventory.changed.connect(_refresh_hud)
	ApiClient.idle_training_changed.connect(func(_status: Dictionary) -> void: _refresh_hud())
	ApiClient.sync_failed.connect(_toast)


## Shows what is already known, tells the server we are here and asks for news.
func _enter_town() -> void:
	ContentService.check_for_updates()
	NetworkManager.local_name = _player_name()
	NetworkManager.local_vocation = PlayerInventory.vocation_id()
	_raid.sync(NetworkManager.raid_view)
	# Back in town: the next trip starts at normal danger unless picked again.
	ApiClient.current_danger = 0
	# Back from a stage: tell the server we are in town again.
	if not NetworkManager.in_stage.is_empty():
		NetworkManager.leave_stage()
	if not NetworkManager.is_online() and not NetworkManager.is_connecting():
		NetworkManager.connect_online()
	_town_hud.on_daily_creature(ApiClient.daily_creature)
	_town_hud.on_daily_boss(ApiClient.daily_boss)
	_town_hud.on_timed_events(ApiClient.timed_events)
	_town_hud.on_gems_changed(ApiClient.gems)
	_town_hud.refresh_chat()
	_on_players_changed()
	ApiClient.refresh_danger_levels()
	ApiClient.refresh_daily_creature()
	ApiClient.refresh_daily_boss()
	ApiClient.refresh_timed_events()
	ApiClient.refresh_forge()
	ApiClient.refresh_wear()
	ApiClient.refresh_enchantments()
	ApiClient.refresh_items()
	ApiClient.refresh_gems()
	ApiClient.refresh_gold()
	ApiClient.refresh_idle_training()


## What changes by the clock: the events and, when the day turns, its creature and boss.
func _refresh_day() -> void:
	ApiClient.refresh_timed_events()
	ApiClient.refresh_daily_creature()
	ApiClient.refresh_daily_boss()


func _load_layout() -> Dictionary:
	var file := FileAccess.open(LAYOUT_PATH, FileAccess.READ)
	if file == null:
		push_error("hub_world: missing %s" % LAYOUT_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}


func _player_name() -> String:
	var name_text := str(SaveManager.get_player_name()).strip_edges()
	return name_text if not name_text.is_empty() else "Aventureiro"


# ---------------------------------------------------------------- building
func _build_map() -> void:
	var map := TownMap.new()
	map.name = "TownMap"
	add_child(map)
	map.setup(_layout.get("walls", []))


func _build_npcs() -> void:
	_npcs = TownNpcs.new()
	_npcs.name = "NPCs"
	add_child(_npcs)
	_npcs.setup(_layout.get("npcs", []), player)


func _build_portal() -> void:
	var pos: Array = _layout.get("portal", [384, 64])
	_portal = TownPortal.new()
	_portal.name = "Portal"
	_portal.position = Vector2(float(pos[0]), float(pos[1]))
	add_child(_portal)
	_portal.setup(player)
	_portal.departed.connect(_enter_stage)
	_portal.walked_away.connect(_toast.bind("Você se afastou do portal."))


func _build_raid() -> void:
	_raid = RaidLayer.new()
	_raid.name = "RaidLayer"
	add_child(_raid)
	_raid.setup(player, _training, _town_hud.raid_banner)


func _build_training() -> void:
	var data: Dictionary = _layout.get("training", {})
	if data.is_empty():
		return
	_training = TrainingGround.new()
	_training.name = "TrainingGround"
	add_child(_training)
	_training.setup(data, player)
	_training.training_changed.connect(func(active: bool) -> void:
		if active:
			_toast("Campo de treino: seus ataques e magias acertam os bonecos.")
	)


func _build_remote_players() -> void:
	_remote_players = RemotePlayers.new()
	_remote_players.name = "RemotePlayers"
	add_child(_remote_players)


func _build_hud() -> void:
	_town_hud = TownHud.new()
	_town_hud.name = "TownHud"
	add_child(_town_hud)
	_town_hud.build_hud()
	_town_hud.talk_pressed.connect(_interact)
	_town_hud.inventory_pressed.connect(_open_screen.bind(INVENTORY_SCREEN))
	_town_hud.profile_pressed.connect(_open_screen.bind(PROFILE_SCREEN))
	_town_hud.talents_pressed.connect(_open_screen.bind(TALENT_SCREEN))
	_town_hud.chat_pressed.connect(windows.chat.open_chat)
	_town_hud.events_refresh_due.connect(_refresh_day)
	var idle_training := IdleTraining.new()
	idle_training.name = "IdleTraining"
	add_child(idle_training)
	idle_training.setup(_town_hud, _training)


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate()
	player.set("town_mode", true)
	var spawn: Array = _layout.get("spawn", [384, 448])
	player.position = Vector2(float(spawn[0]), float(spawn[1]))
	var abilities := player.get_node_or_null("Abilities")
	if abilities != null:
		abilities.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(player)
	player.add_child(TownSprites.name_tag(_player_name(), TownSprites.vocation_color(PlayerInventory.vocation_id()), -50))
	var camera := Camera2D.new()
	camera.name = "TownCamera"
	camera.zoom = Vector2(1.7, 1.7)
	var size: Array = _layout.get("size", [768, 640])
	camera.limit_left = 0
	camera.limit_top = -90
	camera.limit_right = int(size[0])
	camera.limit_bottom = int(size[1])
	camera.position_smoothing_enabled = true
	player.add_child(camera)
	camera.make_current()


func _refresh_hud() -> void:
	_town_hud.set_player_info(_player_name(), PlayerInventory.vocation_id(), PlayerInventory.player_level())
	_town_hud.set_gold(PlayerInventory.gold())
	_town_hud.show_net_status(NetworkManager.status_text())


# ---------------------------------------------------------------- per frame
func _process(delta: float) -> void:
	if player == null:
		return
	_update_nearby()
	_send_timer -= delta
	if _send_timer <= 0.0 and not _entering:
		_send_timer = 1.0 / NetworkManager.SEND_RATE
		var texture := player.get_node_or_null("%PlayerTexture") as AnimatedSprite2D
		NetworkManager.send_state(player.global_position, str(texture.animation) if texture != null else "")
	_remote_players.update_remote_nodes(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_ENTER, KEY_SPACE]:
		if not _nearby.is_empty() and _open_windows == 0:
			_interact()
			get_viewport().set_input_as_handled()


func _update_nearby() -> void:
	var found := _find_nearby()
	if found.hash() == _nearby.hash():
		return
	_nearby = found
	match str(_nearby.get("kind", "")):
		NEARBY_DEPARTURE:
			_town_hud.show_talk_button("Cancelar saída")
		NEARBY_PORTAL:
			_town_hud.show_talk_button("Entrar no portal")
		NEARBY_PLAYER:
			_town_hud.show_talk_button("Desafiar %s" % str(_nearby["name"]))
		NEARBY_NPC:
			_town_hud.show_talk_button("Falar com %s" % str(_nearby["name"]))
		_:
			_town_hud.hide_talk_button()


## What the talk button would do from here: a running departure comes first,
## then the portal, the townspeople and, with nobody else around, a duel with
## the closest character.
func _find_nearby() -> Dictionary:
	if _portal.is_departing():
		return {"kind": NEARBY_DEPARTURE}
	var here := player.global_position
	if here.distance_to(_portal.global_position) < TALK_DISTANCE + 10.0:
		return {"kind": NEARBY_PORTAL}
	var npc := _npcs.closest(here, TALK_DISTANCE)
	if not npc.is_empty():
		return {"kind": NEARBY_NPC, "id": str(npc["id"]), "name": str(npc["name"])}
	var found: Dictionary = {}
	var best_dist := TALK_DISTANCE
	for id in NetworkManager.remote_players:
		var state: Dictionary = NetworkManager.remote_players[id]
		var pos: Vector2 = state.get("pos", Vector2.ZERO)
		var dist := here.distance_to(pos)
		if dist < best_dist:
			best_dist = dist
			found = {"kind": NEARBY_PLAYER, "id": int(id), "name": str(state.get("name", ""))}
	return found


# ---------------------------------------------------------------- talking
func _interact() -> void:
	match str(_nearby.get("kind", "")):
		NEARBY_DEPARTURE:
			cancel_departure()
		NEARBY_PORTAL:
			windows.portal.open_portal()
		NEARBY_PLAYER:
			windows.duels.open_duel_invite(int(_nearby["id"]))
		NEARBY_NPC:
			open_npc(str(_nearby["id"]))


func open_npc(npc_id: String) -> void:
	var data := _npcs.data_of(npc_id)
	if not data.is_empty():
		windows.npc.open_npc(data)


## Opens a window over the town: the parts of ModalShell plus its "layer" and
## the "close" to call.
func open_modal(title: String, subtitle: String, max_size: Vector2) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.name = "Modal_" + title.validate_node_name()
	layer.layer = WINDOW_LAYER
	add_child(layer)
	var shell := ModalShell.build(layer, title, layer.queue_free, max_size, subtitle)
	shell["layer"] = layer
	shell["close"] = layer.queue_free
	_track_window(layer)
	return shell


## Counts open windows: one may open before the last one is gone, and the talk
## key only works with none open.
func _track_window(window: Node) -> void:
	_open_windows += 1
	_let_player_walk(false)
	window.tree_exited.connect(func() -> void:
		_open_windows -= 1
		_let_player_walk(_open_windows == 0)
	)


## With a window open the keys write in its fields instead of walking.
func _let_player_walk(on: bool) -> void:
	if is_instance_valid(player) and player.input != null:
		player.input.enabled = on


func _open_screen(scene: PackedScene, setup: Callable = Callable()) -> Node:
	var screen := scene.instantiate()
	if setup.is_valid():
		setup.call(screen)
	if screen is CanvasLayer:
		screen.layer = WINDOW_LAYER
	if screen.has_signal("back_pressed"):
		screen.back_pressed.connect(func() -> void: screen.queue_free())
	_track_window(screen)
	add_child(screen)
	return screen


func open_shop(merchant: String) -> void:
	_open_screen(SHOP_SCREEN, func(screen: Node) -> void: screen.set("merchant", merchant))


func open_missions() -> void:
	_open_screen(MISSIONS_SCREEN)


# ---------------------------------------------------------------- departures
## Starts the countdown above the portal. Everyone online in town sees it.
func begin_departure(stage: Dictionary, danger: int = 0) -> void:
	if _entering:
		return
	if ApiClient.is_idle_training():
		_toast("Receba o treino parado antes de caçar.")
		return
	if not NetworkManager.is_online():
		_toast(NetworkManager.OFFLINE_TEXT)
		return
	_portal.begin_departure(stage, danger, _player_name())


func cancel_departure() -> void:
	_portal.cancel_departure()


func is_departing() -> bool:
	return _portal.is_departing()


func _enter_stage(scene_path: String, stage_id: String, danger: int) -> void:
	if _entering:
		return
	_entering = true
	# The server checks the level and starts the clock for this run.
	var reply: Dictionary = await NetworkManager.enter_stage(stage_id, danger)
	if not bool(reply.get("ok", false)):
		_entering = false
		_portal.rest()
		_toast(str(reply.get("message", "Não foi possível entrar na fase.")))
		return
	ApiClient.current_danger = danger
	ScreenTransition.transition_to_scene(scene_path)


## The server put this character in a live fight.
func _enter_arena() -> void:
	_entering = true
	ScreenTransition.transition_to_scene(ARENA)


func _on_server_position(pos: Vector2) -> void:
	if player != null and is_instance_valid(player):
		player.global_position = pos


func _on_players_changed() -> void:
	_remote_players.sync_remote_nodes()
	_refresh_hud()


func _on_chat(_channel: String, _from: String, _text: String) -> void:
	_town_hud.refresh_chat()


func notice(message: String) -> void:
	_town_hud.notice(message)


func _on_raid_reward(gold: int, gems: int, gear: Dictionary) -> void:
	var text := "Pela invasão: %d de ouro" % gold
	if gems > 0:
		text += " e " + TownHud.PixelUI.count_text(gems, "gema", "gemas")
	notice("\n".join([text] + GearNews.lines(gear)))


func _toast(message: String) -> void:
	_town_hud.toast(message)


## Puts the outfits on again: this character's and everyone else's in town.
func apply_outfits() -> void:
	var own := player.get_node_or_null("%PlayerTexture") as CanvasItem if player != null else null
	if own != null:
		Outfits.apply(own, ApiClient.outfit_catalog, ApiClient.worn_outfit)
	_remote_players.apply_outfits()


func _on_outfit_changed(player_id: int, outfit: String) -> void:
	if player_id == int(ApiClient.active_player.get("id", 0)):
		ApiClient.worn_outfit = "" if outfit == Outfits.DEFAULT else outfit
		PortalEffects.play(player, "prism_blink_blink_in", Vector2(0, -16))
	apply_outfits()
