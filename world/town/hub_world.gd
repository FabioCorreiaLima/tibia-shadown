extends Node2D
## The town everyone meets in after picking a character: NPCs for the market,
## the smith, the bank and missions, and a portal to every hunting ground.
## When NetworkManager is in a room, other players walk around here too.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const LAYOUT_PATH := "res://world/town/data/hub_layout.json"
const MAP_TEXTURE := preload("res://world/town/art/hub_map.png")
const PORTAL_TEXTURE := preload("res://world/town/art/portal.png")
const PLAYER_SCENE := preload("res://entities/player/scenes/player.tscn")
const SHOP_SCREEN := preload("res://ui/scenes/shop_screen.tscn")
const INVENTORY_SCREEN := preload("res://ui/scenes/inventory_screen.tscn")
const MISSIONS_SCREEN := preload("res://ui/scenes/missions_screen.tscn")
const PROFILE_SCREEN := preload("res://ui/scenes/profile_screen.tscn")
const TALENT_SCREEN := preload("res://ui/scenes/talent_screen.tscn")
const TALK_DISTANCE := 62.0
## Seconds between choosing a hunt and going through the portal. Walking
## away from the portal or pressing Cancelar stops it.
const DEPARTURE_SECONDS := 3.0
const DEPARTURE_REACH := 140.0
## What the player can talk to right now (the "kind" key of _nearby).
const NEARBY_DEPARTURE := "departure"
const NEARBY_NPC := "npc"
const NEARBY_PORTAL := "portal"
const NEARBY_PLAYER := "player"
const VOCATION_FRAMES := "res://entities/player/animations/%s.tres"
const NPC_FRAMES := "res://entities/npcs/animations/%s.tres"
const VOCATION_COLORS := {
	"knight": Color("#E9C46A"), "paladin": Color("#8EE08A"),
	"sorcerer": Color("#F07A6A"), "druid": Color("#8FD3F0"),
}

var player: Node2D
var _layout: Dictionary = {}
var _npcs: Array = []           # {data, node}
var _nearby: Dictionary = {}    # what the player can talk to now
var _portal: Node2D
var _send_timer := 0.0
var _modal_open := false
var _departures: PortalDepartures
var _departure: Dictionary = {}  # {scene, id, title} while the local countdown runs
var _training: TrainingGround
var _raid: RaidLayer
var _idle_busy := false
var _entering := false          # waiting for the server to let us into a stage
var _town_hud: TownHud
var _remote_players: RemotePlayers


func _ready() -> void:
	_layout = _load_layout()
	_build_map()
	_build_npcs()
	_build_portal()
	_spawn_player()
	_build_training()
	_build_raid()
	_town_hud = TownHud.new()
	_town_hud.name = "TownHud"
	_town_hud.hub = self
	add_child(_town_hud)
	_town_hud.build_hud()
	_town_hud.talk_pressed.connect(_interact)
	_town_hud.idle_pressed.connect(_on_idle_button)
	_town_hud.inventory_pressed.connect(_open_inventory)
	_town_hud.profile_pressed.connect(_open_profile)
	_town_hud.talents_pressed.connect(_open_talents)
	_town_hud.chat_pressed.connect(_open_chat)
	_remote_players = RemotePlayers.new()
	add_child(_remote_players)
	NetworkManager.local_name = _player_name()
	NetworkManager.local_vocation = PlayerInventory.vocation_id()
	NetworkManager.status_changed.connect(_town_hud.on_net_status)
	NetworkManager.players_changed.connect(_remote_players.sync_remote_nodes)
	NetworkManager.position_corrected.connect(_on_server_position)
	NetworkManager.server_error.connect(_on_server_error)
	NetworkManager.chat_received.connect(_on_chat)
	NetworkManager.portal_countdown.connect(_on_remote_departure)
	NetworkManager.portal_cancelled.connect(_on_remote_departure_cancelled)
	NetworkManager.raid_changed.connect(_raid.sync)
	NetworkManager.raid_started.connect(func(_count: int) -> void:
		_town_hud.notice("Invasão! Monstros cercam a praça. Quem lutar ganha ouro."))
	NetworkManager.raid_ended.connect(func(won: bool) -> void:
		_town_hud.notice("A cidade venceu a invasão!" if won else "Os invasores foram embora antes de cair."))
	NetworkManager.raid_rewarded.connect(_on_raid_reward)
	NetworkManager.duel_invited.connect(_on_duel_invited)
	NetworkManager.duel_sent.connect(func(_id: int, to_name: String) -> void: _town_hud.notice("Convite de duelo enviado para %s." % to_name))
	NetworkManager.duel_declined.connect(_on_duel_declined)
	NetworkManager.duel_cancelled.connect(_on_duel_cancelled)
	NetworkManager.duel_finished.connect(show_duel_result)
	NetworkManager.outfit_changed.connect(_on_outfit_changed)
	ApiClient.outfits_changed.connect(apply_outfits)
	ApiClient.outfits_changed.connect(_remote_players.apply_outfits)
	ApiClient.daily_creature_changed.connect(_town_hud.on_daily_creature)
	ApiClient.daily_boss_changed.connect(_town_hud.on_daily_boss)
	ApiClient.timed_events_changed.connect(_town_hud.on_timed_events)
	ApiClient.gems_changed.connect(_town_hud.on_gems_changed)
	ApiClient.idle_training_changed.connect(func(_s: Dictionary) -> void:
		_town_hud.refresh_idle_button(
			ApiClient.is_idle_training(),
			_training != null and _training.is_active(),
			ApiClient.idle_training_experience_now(),
			_idle_busy
		))
	_raid.sync(NetworkManager.raid_view)
	# Back in town: the next trip starts at normal danger unless picked again.
	ApiClient.current_danger = 0
	ApiClient.refresh_danger_levels()
	# Back from a stage: tell the server we are in town again.
	if not NetworkManager.in_stage.is_empty():
		NetworkManager.leave_stage()
	# With an account the town is online by default; without one it stays solo.
	if ApiClient.has_active_player() and not NetworkManager.is_online() and not NetworkManager.is_connecting():
		NetworkManager.connect_online()
	PlayerInventory.changed.connect(_on_player_inventory_changed)
	tree_exiting.connect(func() -> void:
		if PlayerInventory.changed.is_connected(_on_player_inventory_changed):
			PlayerInventory.changed.disconnect(_on_player_inventory_changed)
	)
	_town_hud.refresh_hud(PlayerInventory.gold(), NetworkManager.status_text())
	_town_hud.refresh_chat()
	_remote_players.sync_remote_nodes()
	ApiClient.refresh_daily_creature()
	ApiClient.refresh_daily_boss()
	ApiClient.refresh_timed_events()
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
	var backdrop := ColorRect.new()
	backdrop.color = Color("#2E5A22")
	backdrop.position = Vector2(-400, -400)
	backdrop.size = Vector2(2400, 2200)
	backdrop.z_index = -20
	add_child(backdrop)
	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.texture = MAP_TEXTURE
	ground.centered = false
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.z_index = -10
	add_child(ground)
	var walls := StaticBody2D.new()
	walls.name = "Walls"
	add_child(walls)
	for rect in _layout.get("walls", []):
		var shape := RectangleShape2D.new()
		shape.size = Vector2(float(rect[2]), float(rect[3]))
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = Vector2(float(rect[0]), float(rect[1])) + shape.size * 0.5
		walls.add_child(col)
	# layers the player's abilities and effects look for
	for group_name in ["entities_layer", "foreground_layer"]:
		var layer := Node2D.new()
		layer.name = group_name.to_pascal_case()
		layer.add_to_group(group_name)
		add_child(layer)


func _build_npcs() -> void:
	var holder := Node2D.new()
	holder.name = "NPCs"
	holder.y_sort_enabled = true
	add_child(holder)
	for data in _layout.get("npcs", []):
		var npc := Node2D.new()
		npc.name = "NPC_%s" % str(data["id"])
		npc.position = Vector2(float(data["pos"][0]), float(data["pos"][1]))
		var sprite := AnimatedSprite2D.new()
		sprite.name = "Sprite"
		sprite.sprite_frames = load(NPC_FRAMES % str(data["id"]))
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.offset = Vector2(0, -20)
		sprite.play("idledown")
		sprite.frame = randi() % maxi(sprite.sprite_frames.get_frame_count("idledown"), 1)
		npc.add_child(sprite)
		var shadow := _shadow(11.0)
		npc.add_child(shadow)
		npc.move_child(shadow, 0)
		var body := StaticBody2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 9.0
		var col := CollisionShape2D.new()
		col.shape = shape
		body.add_child(col)
		npc.add_child(body)
		npc.add_child(_name_tag(str(data["name"]), Color("#F2E4C4"), -50))
		holder.add_child(npc)
		_npcs.append({"data": data, "node": npc, "sprite": sprite, "look": "down", "look_timer": randf_range(2.0, 5.0)})


func _shadow(radius: float) -> Polygon2D:
	var shadow := Polygon2D.new()
	var points := PackedVector2Array()
	for i in 16:
		var angle := TAU * float(i) / 16.0
		points.append(Vector2(cos(angle) * radius, sin(angle) * radius * 0.4))
	shadow.polygon = points
	shadow.color = Color(0.08, 0.09, 0.16, 0.35)
	shadow.z_index = -1
	return shadow


## NPCs look around now and then, and turn to face the player who comes close.
func _animate_npcs(delta: float) -> void:
	for entry in _npcs:
		var sprite: AnimatedSprite2D = entry["sprite"]
		var node: Node2D = entry["node"]
		var to_player := player.global_position - node.global_position
		var look: String = entry["look"]
		if to_player.length() < TALK_DISTANCE * 1.6:
			look = _direction_name(to_player)
		else:
			entry["look_timer"] = float(entry["look_timer"]) - delta
			if float(entry["look_timer"]) <= 0.0:
				entry["look_timer"] = randf_range(2.5, 6.0)
				look = ["down", "down", "left", "right"].pick_random()
		if look != entry["look"] or not sprite.animation.begins_with("idle"):
			entry["look"] = look
			sprite.play("idle" + look)


func _direction_name(vector: Vector2) -> String:
	if absf(vector.x) > absf(vector.y):
		return "right" if vector.x >= 0.0 else "left"
	return "down" if vector.y >= 0.0 else "up"


func _build_portal() -> void:
	var pos: Array = _layout.get("portal", [384, 64])
	_portal = Node2D.new()
	_portal.name = "Portal"
	_portal.position = Vector2(float(pos[0]), float(pos[1]))
	add_child(_portal)
	var swirl := Sprite2D.new()
	swirl.texture = PORTAL_TEXTURE
	swirl.scale = Vector2(1.5, 0.84)
	swirl.position = Vector2(0, -4)
	_portal.add_child(swirl)
	var glow := PointLight2D.new()
	glow.texture = PORTAL_TEXTURE
	glow.color = Color("#B48CF0")
	glow.energy = 0.6
	_portal.add_child(glow)
	var spin := create_tween().set_loops()
	spin.tween_property(swirl, "rotation", TAU, 4.0).from(0.0)
	var pulse := create_tween().set_loops()
	pulse.tween_property(swirl, "modulate:a", 0.7, 0.9)
	pulse.tween_property(swirl, "modulate:a", 1.0, 0.9)
	glow.texture_scale = 2.0
	_portal.add_child(_name_tag("Portal", Color("#C8A0F0"), -58))
	_departures = PortalDepartures.new()
	_departures.name = "Departures"
	_portal.add_child(_departures)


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
		_refresh_idle_button()
	)


func _name_tag(text: String, color: Color, y: float) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#0C0806"))
	label.add_theme_constant_override("outline_size", 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.scale = Vector2(0.5, 0.5)
	label.size = Vector2(240, 24)
	label.position = Vector2(-60, y)
	label.z_index = 20
	return label


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate()
	player.set("town_mode", true)
	var spawn: Array = _layout.get("spawn", [384, 448])
	player.position = Vector2(float(spawn[0]), float(spawn[1]))
	var abilities := player.get_node_or_null("Abilities")
	if abilities != null:
		abilities.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(player)
	player.add_child(_name_tag(_player_name(), VOCATION_COLORS.get(PlayerInventory.vocation_id(), Color.WHITE), -50))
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


func _on_player_inventory_changed() -> void:
	_town_hud.refresh_hud(PlayerInventory.gold(), NetworkManager.status_text())

func _refresh_idle_button() -> void:
	var training := ApiClient.is_idle_training()
	var at_camp := _training != null and _training.is_active()
	var ready := ApiClient.idle_training_experience_now()
	_town_hud.refresh_idle_button(training, at_camp, ready, _idle_busy)

func _on_idle_button() -> void:
	if _idle_busy:
		return
	_idle_busy = true
	_refresh_idle_button()
	if ApiClient.is_idle_training():
		var result := await ApiClient.claim_idle_training()
		if result.ok:
			var gained := int((result.data.get("experience", {}) as Dictionary).get("gained", 0)) if result.data.get("experience") is Dictionary else 0
			_town_hud.toast("Treino terminado: +%d de experiência." % gained if gained > 0 else "Treino terminado. Antes de 10 minutos ele não dá experiência.")
		else:
			_town_hud.toast("Não deu para terminar o treino agora.")
	else:
		var result := await ApiClient.start_idle_training()
		_town_hud.toast("Treino parado começou: 6 de experiência por hora, até 12 horas. Para caçar, receba o treino antes." if result.ok else "Não deu para começar o treino agora.")
	_idle_busy = false
	_refresh_idle_button()

# ---------------------------------------------------------------- per frame
func _process(delta: float) -> void:
	if player == null:
		return
	_update_departure()
	_update_nearby()
	_animate_npcs(delta)
	_send_timer -= delta
	if _send_timer <= 0.0:
		_send_timer = 1.0 / NetworkManager.SEND_RATE
		var texture := player.get_node_or_null("%PlayerTexture") as AnimatedSprite2D
		NetworkManager.send_state(player.global_position, str(texture.animation) if texture != null else "")
	_remote_players.update_remote_nodes(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_ENTER, KEY_SPACE]:
		if not _nearby.is_empty() and not _modal_open:
			_interact()
			get_viewport().set_input_as_handled()


func _update_nearby() -> void:
	var best: Dictionary = {}
	if not _departure.is_empty():
		best = {"kind": NEARBY_DEPARTURE}
		if best.hash() != _nearby.hash():
			_nearby = best
			_town_hud.talk_button.text = "  Cancelar saída  "
			_town_hud.talk_button.visible = true
		return
	var best_dist := TALK_DISTANCE
	for entry in _npcs:
		var dist := player.global_position.distance_to(entry["node"].global_position)
		if dist < best_dist:
			best_dist = dist
			best = {"kind": NEARBY_NPC, "data": entry["data"]}
	if _portal != null and player.global_position.distance_to(_portal.global_position) < TALK_DISTANCE + 10.0:
		best = {"kind": NEARBY_PORTAL}
	if best.is_empty():
		# Nobody else to talk to: offer a duel to the closest character in reach.
		var near_dist := TALK_DISTANCE
		for id in NetworkManager.remote_players.keys():
			var state: Dictionary = NetworkManager.remote_players[id]
			var pos: Vector2 = state.get("pos", Vector2.ZERO)
			var dist := player.global_position.distance_to(pos)
			if dist < near_dist:
				near_dist = dist
				best = {"kind": NEARBY_PLAYER, "id": int(id), "name": str(state.get("name", ""))}
	if best.hash() == _nearby.hash():
		return
	_nearby = best
	if _nearby.is_empty():
		_town_hud.talk_button.visible = false
	elif _nearby["kind"] == NEARBY_PORTAL:
		_town_hud.talk_button.text = "  Entrar no portal  "
		_town_hud.talk_button.visible = true
	elif _nearby["kind"] == NEARBY_PLAYER:
		_town_hud.talk_button.text = "  Desafiar %s  " % str(_nearby["name"])
		_town_hud.talk_button.visible = true
	else:
		_town_hud.talk_button.text = "  Falar com %s  " % str(_nearby["data"]["name"])
		_town_hud.talk_button.visible = true


# ---------------------------------------------------------------- talking
func _interact() -> void:
	if _nearby.is_empty():
		return
	if _nearby["kind"] == NEARBY_DEPARTURE:
		cancel_departure()
	elif _nearby["kind"] == NEARBY_PORTAL:
		open_portal()
	elif _nearby["kind"] == NEARBY_PLAYER:
		open_duel_invite(int(_nearby["id"]))
	else:
		open_npc(str(_nearby["data"]["id"]))


func _npc_data(npc_id: String) -> Dictionary:
	for entry in _npcs:
		if str(entry["data"]["id"]) == npc_id:
			return entry["data"]
	return {}


func open_npc(npc_id: String) -> void:
	var data := _npc_data(npc_id)
	if data.is_empty():
		return
	var shell := _modal(str(data["name"]), "", Vector2(520, 420))
	var body: VBoxContainer = shell["body"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var face := TextureRect.new()
	face.texture = load("res://entities/npcs/portraits/npc_%s.png" % npc_id)
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2(64, 96)
	row.add_child(face)
	var speech := WorldUI.card(str(data["greeting"]), PixelUI.LIGHT_TEXT, 16)
	speech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(speech)

	var options := []
	match str(data.get("role", "")):
		"shop":
			options.append(["Ver mercadorias", "TradeButton", _open_shop.bind(str(data.get("merchant", "general")), shell)])
			if str(data.get("merchant", "")) == "general":
				options.append(["Mercado dos jogadores", "PlayerMarketButton", func() -> void:
					shell["close"].call()
					open_market()
				])
			elif str(data.get("merchant", "")) == "smith":
				options.append(["Forjar equipamento", "ForgeButton", _open_forge.bind(shell)])
			elif str(data.get("merchant", "")) == "magic":
				options.append(["Encantamentos", "EnchantButton", _open_enchantments.bind(shell)])
		"bank":
			options.append(["Abrir o banco", "BankButton", _open_bank.bind(shell)])
		"quests":
			var daily_text := "Pegar recompensa do dia (%d ouro)" % PlayerInventory.DAILY_REWARD
			options.append([daily_text, "DailyButton", _claim_daily.bind(shell)])
			options.append(["Tarefas do dia", "MissionsButton", _open_missions.bind(shell)])
			options.append(["Ver a classificação", "RankingButton", func() -> void:
				shell["close"].call()
				open_ranking()
			])
			options.append(["Duelos ranqueados", "DuelsButton", func() -> void:
				shell["close"].call()
				open_duels()
			])
			options.append(["Fidelidade", "LoyaltyButton", func() -> void:
				shell["close"].call()
				open_loyalty()
			])
		"bestiary":
			options.append(["Ver os chefões", "BestiaryButton", _open_bestiary.bind(shell)])
		"lore":
			options.append(["Contar mais", "LoreButton", _next_lore_line.bind(data, speech)])
			if npc_id == "traveler":
				options.append(["Ver trajes", "OutfitsButton", func() -> void:
					shell["close"].call()
					open_outfits()
				])
		"talk":
			options.append(["Abrir o portal", "PortalButton", func() -> void:
				shell["close"].call()
				open_portal()
			])
	for option in options:
		var btn := PixelUI.make_button(option[0], Vector2(0, 46), true)
		btn.name = option[1]
		btn.pressed.connect(option[2])
		body.add_child(btn)


func _modal(title: String, subtitle: String, max_size: Vector2) -> Dictionary:
	var shell := WorldUI.open_modal(self, title, subtitle, max_size)
	_modal_open = true
	shell["layer"].tree_exited.connect(func() -> void: _modal_open = false)
	return shell


func _open_screen(scene: PackedScene, setup: Callable = Callable()) -> Node:
	var screen := scene.instantiate()
	if setup.is_valid():
		setup.call(screen)
	if screen is CanvasLayer:
		screen.layer = 6
	if screen.has_signal("back_pressed"):
		screen.back_pressed.connect(func() -> void: screen.queue_free())
	_modal_open = true
	screen.tree_exited.connect(func() -> void: _modal_open = false)
	add_child(screen)
	return screen


func _open_shop(merchant: String, shell: Dictionary) -> void:
	shell["close"].call()
	_open_screen(SHOP_SCREEN, func(screen: Node) -> void: screen.set("merchant", merchant))


func _open_inventory() -> void:
	_open_screen(INVENTORY_SCREEN)


func _open_profile() -> void:
	_open_screen(PROFILE_SCREEN)


func _open_talents() -> void:
	_open_screen(TALENT_SCREEN)


func _on_daily_creature(creature: Dictionary) -> void:
	_town_hud.on_daily_creature(creature)


func _on_timed_events(events: Dictionary) -> void:
	_town_hud.on_timed_events(events)


func _on_daily_boss(boss: Dictionary) -> void:
	_town_hud.on_daily_boss(boss)


func _multiplier_text(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value


func _on_gems_changed(gems: int) -> void:
	_town_hud.on_gems_changed(gems)


func _open_missions(shell: Dictionary) -> void:
	shell["close"].call()
	_open_screen(MISSIONS_SCREEN)


## Townspeople with stories say one line at a time, in order, then start over.
func _next_lore_line(data: Dictionary, speech: Control) -> void:
	var lines: Array = data.get("lines", [])
	if lines.is_empty():
		return
	var index := int(data.get("_line", -1)) + 1
	if index >= lines.size():
		index = 0
	data["_line"] = index
	var label := _first_label(speech)
	if label != null:
		label.text = str(lines[index])


func _first_label(node: Node) -> Label:
	if node is Label:
		return node
	for child in node.get_children():
		var found := _first_label(child)
		if found != null:
			return found
	return null


# ---------------------------------------------------------------- bestiary
## Lives in world/town/bestiary_window/bestiary_window.gd; HubWorld only forwards to it.
var _bestiary_win := BestiaryWindow.new(self)


func _open_bestiary(shell: Dictionary) -> void:
	_bestiary_win.open_bestiary(shell)


func _claim_daily(shell: Dictionary) -> void:
	await _bestiary_win.claim_daily(shell)


# ---------------------------------------------------------------- bank
## Lives in world/town/bank_window/bank_window.gd; HubWorld only forwards to it.
var _bank_win := BankWindow.new(self)


func _open_bank(shell: Dictionary) -> void:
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


func _open_forge(shell: Dictionary) -> void:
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


func _open_enchantments(shell: Dictionary) -> void:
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
	if not _departure.is_empty() or _entering:
		return
	if ApiClient.is_idle_training():
		_toast("Receba o treino parado antes de caçar.")
		return
	_departure = {"scene": str(stage["scene"]), "id": str(stage["id"]), "title": str(stage["title"]), "danger": danger}
	_departures.show_countdown(PortalDepartures.LOCAL_ID, _player_name(), _departure["title"], DEPARTURE_SECONDS)
	NetworkManager.send_portal_countdown(_departure["id"])


func cancel_departure() -> void:
	if _departure.is_empty():
		return
	_departure = {}
	_departures.remove(PortalDepartures.LOCAL_ID)
	NetworkManager.send_portal_cancel()


func _update_departure() -> void:
	if _departure.is_empty():
		return
	if player.global_position.distance_to(_portal.global_position) > DEPARTURE_REACH:
		cancel_departure()
		_toast("Você se afastou do portal.")
		return
	if _departures.seconds_left(PortalDepartures.LOCAL_ID) > 0.0:
		return
	var trip := _departure
	_departure = {}
	_departures.remove(PortalDepartures.LOCAL_ID)
	_enter_stage(trip["scene"], trip["id"], int(trip.get("danger", 0)))


func _on_remote_departure(player_id: int, player_name: String, stage_id: String, seconds: float) -> void:
	var title := stage_id
	for stage in StageRegistry.all():
		if str(stage["id"]) == stage_id:
			title = str(stage["title"])
	_departures.show_countdown(player_id, player_name, title, seconds)


func _on_remote_departure_cancelled(player_id: int) -> void:
	_departures.remove(player_id)


func _enter_stage(scene_path: String, stage_id: String = "", danger: int = 0) -> void:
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


func _on_server_error(message: String) -> void:
	_toast(message)


func _on_chat(_channel: String, _player_name: String, _text: String) -> void:
	_refresh_chat()


func _refresh_chat() -> void:
	_town_hud.refresh_chat()


func _notice(message: String) -> void:
	_town_hud.notice(message)


func _on_raid_reward(gold: int, gems: int) -> void:
	var text := "Pela invasão: %d de ouro" % gold
	if gems > 0:
		text += " e %d gemas" % gems
	_notice(text)


func _toast(message: String) -> void:
	_town_hud.toast(message)


# ---------------------------------------------------------------- chat
## Lives in world/town/chat_window/chat_window.gd; HubWorld only forwards to it.
var _chat_win := ChatWindow.new(self)


func _open_chat(channel: String = "global") -> void:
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



