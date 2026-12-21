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
const TALK_DISTANCE := 62.0
## What the player can talk to right now (the "kind" key of _nearby).
const NEARBY_DEPARTURE := "departure"
const NEARBY_NPC := "npc"
const NEARBY_PORTAL := "portal"
const NEARBY_PLAYER := "player"

var player: Node2D
var _layout: Dictionary = {}
var _nearby: Dictionary = {}    # what the player can talk to now
var _send_timer := 0.0
var _open_windows := 0
var _entering := false          # waiting for the server to let us into a stage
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
	_build_raid()
	_build_remote_players()
	_build_hud()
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
	NetworkManager.raid_started.connect(func(_count: int) -> void:
		notice("Invasão! Monstros cercam a praça. Quem lutar ganha ouro."))
	NetworkManager.raid_ended.connect(func(won: bool) -> void:
		notice("A cidade venceu a invasão!" if won else "Os invasores foram embora antes de cair."))
	NetworkManager.raid_rewarded.connect(_on_raid_reward)
	NetworkManager.duel_invited.connect(_on_duel_invited)
	NetworkManager.duel_sent.connect(func(_id: int, to_name: String) -> void: notice("Convite de duelo enviado para %s." % to_name))
	NetworkManager.duel_declined.connect(_on_duel_declined)
	NetworkManager.duel_cancelled.connect(_on_duel_cancelled)
	NetworkManager.duel_finished.connect(show_duel_result)
	NetworkManager.outfit_changed.connect(_on_outfit_changed)


func _connect_api() -> void:
	ApiClient.outfits_changed.connect(apply_outfits)
	ApiClient.daily_creature_changed.connect(_town_hud.on_daily_creature)
	ApiClient.daily_boss_changed.connect(_town_hud.on_daily_boss)
	ApiClient.timed_events_changed.connect(_town_hud.on_timed_events)
	ApiClient.gems_changed.connect(_town_hud.on_gems_changed)
	PlayerInventory.changed.connect(_refresh_hud)
	tree_exiting.connect(func() -> void:
		if PlayerInventory.changed.is_connected(_refresh_hud):
			PlayerInventory.changed.disconnect(_refresh_hud)
	)


## Shows what is already known, tells the server we are here and asks for news.
func _enter_town() -> void:
	NetworkManager.local_name = _player_name()
	NetworkManager.local_vocation = PlayerInventory.vocation_id()
	_raid.sync(NetworkManager.raid_view)
	# Back in town: the next trip starts at normal danger unless picked again.
	ApiClient.current_danger = 0
	# Back from a stage: tell the server we are in town again.
	if not NetworkManager.in_stage.is_empty():
		NetworkManager.leave_stage()
	# With an account the town is online by default; without one it stays solo.
	if ApiClient.has_active_player() and not NetworkManager.is_online() and not NetworkManager.is_connecting():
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
	ApiClient.refresh_enchantments()
	ApiClient.refresh_items()
	ApiClient.refresh_gems()
	ApiClient.refresh_gold()
	ApiClient.refresh_idle_training()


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
	_raid.setup(player, _training)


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
	_town_hud.chat_pressed.connect(open_chat)
	_town_hud.events_refresh_due.connect(ApiClient.refresh_timed_events)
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
	if _send_timer <= 0.0:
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
			open_portal()
		NEARBY_PLAYER:
			open_duel_invite(int(_nearby["id"]))
		NEARBY_NPC:
			open_npc(str(_nearby["id"]))


## Lives in world/town/npc_window/npc_window.gd; HubWorld only forwards to it.
var _npc_win := NpcWindow.new(self)


func open_npc(npc_id: String) -> void:
	var data := _npcs.data_of(npc_id)
	if not data.is_empty():
		_npc_win.open_npc(data)


func open_modal(title: String, subtitle: String, max_size: Vector2) -> Dictionary:
	var shell := WorldUI.open_modal(self, title, subtitle, max_size)
	_track_window(shell["layer"])
	return shell


## Counts open windows: one may open before the last one is gone, and the talk
## key only works with none open.
func _track_window(window: Node) -> void:
	_open_windows += 1
	window.tree_exited.connect(func() -> void: _open_windows -= 1)


func _open_screen(scene: PackedScene, setup: Callable = Callable()) -> Node:
	var screen := scene.instantiate()
	if setup.is_valid():
		setup.call(screen)
	if screen is CanvasLayer:
		screen.layer = 6
	if screen.has_signal("back_pressed"):
		screen.back_pressed.connect(func() -> void: screen.queue_free())
	_track_window(screen)
	add_child(screen)
	return screen


func open_shop(merchant: String) -> void:
	_open_screen(SHOP_SCREEN, func(screen: Node) -> void: screen.set("merchant", merchant))


func open_missions() -> void:
	_open_screen(MISSIONS_SCREEN)


# ---------------------------------------------------------------- bestiary
## Lives in world/town/bestiary_window/bestiary_window.gd; HubWorld only forwards to it.
var _bestiary_win := BestiaryWindow.new(self)


func open_bestiary(shell: Dictionary) -> void:
	_bestiary_win.open_bestiary(shell)


func claim_daily(shell: Dictionary) -> void:
	await _bestiary_win.claim_daily(shell)


# ---------------------------------------------------------------- bank
## Lives in world/town/bank_window/bank_window.gd; HubWorld only forwards to it.
var _bank_win := BankWindow.new(self)


func open_bank(shell: Dictionary) -> void:
	_bank_win.open_bank(shell)


# ---------------------------------------------------------------- forge
## Lives in world/town/forge_window/forge_window.gd; HubWorld only forwards to it.
var _forge_win := ForgeWindow.new(self)


## What the character wears that the forge can raise: weapons and armor.
func forge_candidates() -> Array:
	return _forge_win.forge_candidates()


## Portuguese text for the forge's error codes from the server.
static func forge_error_text(code: String) -> String:
	return ForgeWindow.forge_error_text(code)


func open_forge(shell: Dictionary) -> void:
	await _forge_win.open_forge(shell)


# ---------------------------------------------------------------- ranking
## Lives in world/town/ranking_window/ranking_window.gd; HubWorld only forwards to it.
var _ranking_win := RankingWindow.new(self)


static func loyalty_lines(data: Dictionary) -> PackedStringArray:
	return RankingWindow.loyalty_lines(data)


## Opens the ranking on the active character's own level range when it is known.
## How long the account has stayed with the town, and what that gives (Mestra Iara).
func open_loyalty() -> void:
	await _ranking_win.open_loyalty()


func open_ranking(bracket: String = "") -> void:
	await _ranking_win.open_ranking(bracket)


func show_ranking_mine(data: Dictionary) -> void:
	_ranking_win.show_ranking_mine(data)


func show_ranking(data: Dictionary) -> void:
	_ranking_win.show_ranking(data)


# ---------------------------------------------------------------- ranked duels
## Lives in world/town/duels_window/duels_window.gd; HubWorld only forwards to it.
var _duels_win := DuelsWindow.new(self)


## Asks before sending a ranked duel invite to a character nearby.
func open_duel_invite(player_id: int) -> void:
	_duels_win.open_duel_invite(player_id)


func _on_duel_invited(from_id: int, from_name: String, level: int, seconds: float) -> void:
	_duels_win.on_duel_invited(from_id, from_name, level, seconds)


func _on_duel_cancelled(from_id: int) -> void:
	_duels_win.on_duel_cancelled(from_id)


func _on_duel_declined(_by_id: int, by_name: String, reason: String) -> void:
	_duels_win.on_duel_declined(_by_id, by_name, reason)


## Plays back a duel the server fought and shows the result.
func show_duel_result(duel: Dictionary) -> Node:
	return _duels_win.show_duel_result(duel)


## The season's duel table, the character's place and latest duels (Mestra Iara).
func open_duels() -> void:
	await _duels_win.open_duels()


static func duels_mine_text(data: Dictionary) -> String:
	return DuelsWindow.duels_mine_text(data)


# ---------------------------------------------------------------- player market
## Lives in world/town/market_window/market_window.gd; HubWorld only forwards to it.
var _market_win := MarketWindow.new(self)


static func market_error_text(code: String) -> String:
	return MarketWindow.market_error_text(code)


static func market_offer_text(listing: Dictionary) -> String:
	return MarketWindow.market_offer_text(listing)


static func market_price_text(amount: int, currency: String) -> String:
	return MarketWindow.market_price_text(amount, currency)


## Opens the market on "buy", "sell" or "mine".
func open_market(view: String = "buy") -> void:
	_market_win.open_market(view)


func show_market_view(view: String) -> void:
	await _market_win.show_market_view(view)

# ---------------------------------------------------------------- guilds
## Lives in world/town/guild_window/guild_window.gd; HubWorld only forwards to it.
var _guild_win := GuildWindow.new(self)


static func guild_error_text(code: String) -> String:
	return GuildWindow.guild_error_text(code)


func open_guild() -> void:
	await _guild_win.open_guild()


## Fills the guild window from the server's view of the character's guild.
func show_guild_view(view: Dictionary) -> void:
	await _guild_win.show_guild_view(view)


func show_guild_results(results: VBoxContainer, items: Array, status: Label) -> void:
	await _guild_win.show_guild_results(results, items, status)


# ---------------------------------------------------------------- enchantments
## Lives in world/town/outfits_window/outfits_window.gd; HubWorld only forwards to it.
var _outfits_win := OutfitsWindow.new(self)


## "2 h 05 min" for a time left in seconds.
static func time_left_text(seconds: int) -> String:
	return OutfitsWindow.time_left_text(seconds)


## Outfits from the traveler Caio: each one is bought once with gems and can be
## worn again at any time. They only change the colors of the clothes.
func open_outfits() -> void:
	await _outfits_win.open_outfits()


## "Traje rubi: 25 gemas", "Traje rubi: seu", "Traje rubi: você está usando".
static func outfit_row_text(entry: Dictionary, worn: String) -> String:
	return OutfitsWindow.outfit_row_text(entry, worn)


static func outfit_error_text(code: String) -> String:
	return OutfitsWindow.outfit_error_text(code)


func open_enchantments(shell: Dictionary) -> void:
	await _outfits_win.open_enchantments(shell)


# ---------------------------------------------------------------- portal
## Lives in world/town/portal_window/portal_window.gd; HubWorld only forwards to it.
var _portal_win := PortalWindow.new(self)


## The portal has one button per kind of trip: Caçar for the hunting
## grounds, and Desafio once stages of that kind exist.
func open_portal(mode: String = "hunt") -> void:
	_portal_win.open_portal(mode)


## The trips the portal offers: always Caçar, and Desafio when the stage list
## has challenge stages.
static func portal_modes() -> Array:
	return PortalWindow.portal_modes()


# ---------------------------------------------------------------- departures
## Starts the countdown above the portal. Everyone online in town sees it.
func begin_departure(stage: Dictionary, danger: int = 0) -> void:
	if _entering:
		return
	if ApiClient.is_idle_training():
		_toast("Receba o treino parado antes de caçar.")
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
	# Online, the server checks the level and starts the clock for this run.
	if NetworkManager.is_online() and not stage_id.is_empty():
		var reply: Dictionary = await NetworkManager.enter_stage(stage_id, danger)
		if not bool(reply.get("ok", false)):
			_entering = false
			_toast(str(reply.get("message", "Não foi possível entrar na fase.")))
			return
	ApiClient.current_danger = danger
	ScreenTransition.transition_to_scene(scene_path)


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


func _on_raid_reward(gold: int, gems: int) -> void:
	var text := "Pela invasão: %d de ouro" % gold
	if gems > 0:
		text += " e %d gemas" % gems
	notice(text)


func _toast(message: String) -> void:
	_town_hud.toast(message)


# ---------------------------------------------------------------- chat
## Lives in world/town/chat_window/chat_window.gd; HubWorld only forwards to it.
var _chat_win := ChatWindow.new(self)


func open_chat(channel: String = "global") -> void:
	_chat_win.open_chat(channel)


## Puts the outfits on again: this character's and everyone else's in town.
func apply_outfits() -> void:
	var own := player.get_node_or_null("%PlayerTexture") as CanvasItem if player != null else null
	if own != null:
		Outfits.apply(own, ApiClient.outfit_catalog, ApiClient.worn_outfit)
	_remote_players.apply_outfits()


func _on_outfit_changed(player_id: int, outfit: String) -> void:
	if ApiClient.has_active_player() and player_id == int(ApiClient.active_player.id):
		ApiClient.worn_outfit = "" if outfit == Outfits.DEFAULT else outfit
	apply_outfits()


