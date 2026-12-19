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
const VOCATION_FRAMES := "res://entities/player/animations/%s.tres"
const NPC_FRAMES := "res://entities/npcs/animations/%s.tres"
const VOCATION_COLORS := {
	"knight": Color("#E9C46A"), "paladin": Color("#8EE08A"),
	"sorcerer": Color("#F07A6A"), "druid": Color("#8FD3F0"),
}

var player: Node2D
var _layout: Dictionary = {}
var _npcs: Array = []           # {data, node}
var _portal: Node2D
var _hud_chat: Label
var _nearby: Dictionary = {}    # what the player can talk to now
var _talk_button: Button
var _hud_status: Label
var _hud_gold: Label
var _hud_gems: Label
var _hud_creature: Label
var _hud_boss: Label
var _hud_event: Label
## Danger level picked for each stage in the portal, kept while in town.
var _danger_choice: Dictionary = {}
var _remote_nodes: Dictionary = {}
var _send_timer := 0.0
var _modal_open := false
var _departures: PortalDepartures
var _departure: Dictionary = {}  # {scene, id, title} while the local countdown runs
var _training: TrainingGround
var _raid: RaidLayer
var _idle_button: Button
var _idle_busy := false


func _ready() -> void:
	_layout = _load_layout()
	_build_map()
	_build_npcs()
	_build_portal()
	_spawn_player()
	_build_training()
	_build_raid()
	_build_hud()
	NetworkManager.local_name = _player_name()
	NetworkManager.local_vocation = PlayerInventory.vocation_id()
	NetworkManager.status_changed.connect(_on_net_status)
	NetworkManager.players_changed.connect(_sync_remote_nodes)
	NetworkManager.position_corrected.connect(_on_server_position)
	NetworkManager.server_error.connect(_on_server_error)
	NetworkManager.chat_received.connect(_on_chat)
	NetworkManager.portal_countdown.connect(_on_remote_departure)
	NetworkManager.portal_cancelled.connect(_on_remote_departure_cancelled)
	NetworkManager.raid_changed.connect(_raid.sync)
	NetworkManager.raid_started.connect(func(_count: int) -> void:
		_notice("Invasão! Monstros cercam a praça. Quem lutar ganha ouro."))
	NetworkManager.raid_ended.connect(func(won: bool) -> void:
		_notice("A cidade venceu a invasão!" if won else "Os invasores foram embora antes de cair."))
	NetworkManager.raid_rewarded.connect(_on_raid_reward)
	NetworkManager.duel_invited.connect(_on_duel_invited)
	NetworkManager.duel_sent.connect(func(_id: int, to_name: String) -> void: _notice("Convite de duelo enviado para %s." % to_name))
	NetworkManager.duel_declined.connect(_on_duel_declined)
	NetworkManager.duel_cancelled.connect(_on_duel_cancelled)
	NetworkManager.duel_finished.connect(show_duel_result)
	NetworkManager.outfit_changed.connect(_on_outfit_changed)
	ApiClient.outfits_changed.connect(apply_outfits)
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
	PlayerInventory.changed.connect(_refresh_hud)
	tree_exiting.connect(func() -> void:
		if PlayerInventory.changed.is_connected(_refresh_hud):
			PlayerInventory.changed.disconnect(_refresh_hud)
	)
	_refresh_hud()
	_refresh_chat()
	_sync_remote_nodes()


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


## Text and visibility of the idle training button: shown at the camp, and
## anywhere while training so the experience can be collected.
func _refresh_idle_button() -> void:
	if _idle_button == null:
		return
	var training := ApiClient.is_idle_training()
	var at_camp := _training != null and _training.is_active()
	_idle_button.visible = ApiClient.has_active_player() and (training or at_camp)
	if training:
		var ready := ApiClient.idle_training_experience_now()
		_idle_button.text = "Treino parado: %d de experiência (receber)" % ready
	else:
		_idle_button.text = "Começar treino parado"
	_idle_button.disabled = _idle_busy


func _on_idle_button() -> void:
	if _idle_busy:
		return
	_idle_busy = true
	_refresh_idle_button()
	if ApiClient.is_idle_training():
		var result := await ApiClient.claim_idle_training()
		if result.ok:
			var gained := int((result.data.get("experience", {}) as Dictionary).get("gained", 0)) if result.data.get("experience") is Dictionary else 0
			_toast("Treino terminado: +%d de experiência." % gained if gained > 0 else "Treino terminado. Antes de 10 minutos ele não dá experiência.")
		else:
			_toast("Não deu para terminar o treino agora.")
	else:
		var result := await ApiClient.start_idle_training()
		_toast("Treino parado começou: 6 de experiência por hora, até 12 horas. Para caçar, receba o treino antes." if result.ok else "Não deu para começar o treino agora.")
	_idle_busy = false
	_refresh_idle_button()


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


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "TownHud"
	hud.layer = 3
	add_child(hud)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	hud.add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", FantasySkin.card_style(false))
	top.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	top.custom_minimum_size = Vector2(300, 0)
	column.add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top.add_child(top_row)
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_theme_constant_override("separation", 0)
	top_row.add_child(who)
	var voc := PlayerInventory.vocation_id()
	var who_label := PixelUI.make_label("%s  ·  %s nv %d" % [_player_name(), ItemDatabase.VOCATION_NAMES.get(voc, voc), PlayerInventory.player_level()], 15, PixelUI.LIGHT_TEXT, false)
	who_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	who.add_child(who_label)
	_hud_status = PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, false)
	_hud_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	who.add_child(_hud_status)
	_hud_creature = PixelUI.make_label("", 13, Color("#F4C95D"), false)
	_hud_creature.name = "DailyCreatureLabel"
	_hud_creature.autowrap_mode = TextServer.AUTOWRAP_OFF
	who.add_child(_hud_creature)
	ApiClient.daily_creature_changed.connect(_on_daily_creature)
	_on_daily_creature(ApiClient.daily_creature)
	ApiClient.refresh_daily_creature()
	_hud_boss = PixelUI.make_label("", 13, Color("#FF9F7A"), false)
	_hud_boss.name = "DailyBossLabel"
	_hud_boss.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hud_boss.visible = false
	who.add_child(_hud_boss)
	ApiClient.daily_boss_changed.connect(_on_daily_boss)
	_on_daily_boss(ApiClient.daily_boss)
	ApiClient.refresh_daily_boss()
	ApiClient.refresh_forge()
	ApiClient.refresh_enchantments()
	ApiClient.refresh_items()
	_hud_event = PixelUI.make_label("", 13, Color("#C9A2FF"), false)
	_hud_event.name = "EventBanner"
	_hud_event.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hud_event.visible = false
	who.add_child(_hud_event)
	ApiClient.timed_events_changed.connect(_on_timed_events)
	_on_timed_events(ApiClient.timed_events)
	ApiClient.refresh_timed_events()
	var event_timer := Timer.new()
	event_timer.name = "EventRefreshTimer"
	event_timer.wait_time = 120.0
	event_timer.autostart = true
	event_timer.timeout.connect(ApiClient.refresh_timed_events)
	hud.add_child(event_timer)
	_hud_gold = PixelUI.make_label("", 16, PixelUI.GOLD, false)
	_hud_gold.autowrap_mode = TextServer.AUTOWRAP_OFF
	top_row.add_child(_hud_gold)
	_hud_gems = PixelUI.make_label("", 16, Color("#9FE3FF"), false)
	_hud_gems.name = "GemsLabel"
	_hud_gems.autowrap_mode = TextServer.AUTOWRAP_OFF
	top_row.add_child(_hud_gems)
	# Gems live on the server: show what we know now and ask for the latest count.
	ApiClient.gems_changed.connect(_on_gems_changed)
	_on_gems_changed(ApiClient.gems)
	ApiClient.refresh_gems()
	ApiClient.refresh_gold()

	var buttons := HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 6)
	column.add_child(buttons)
	for entry in [
		["Mochila", "BagButton", _open_inventory, "gold", "bag"],
		["Personagem", "CharacterButton", _open_profile, "red", "person"],
		["Talentos", "TalentsButton", _open_talents, "green", "talent"],
		["Chat", "ChatButton", _open_chat, "navy", "chat"],
	]:
		var btn := Button.new()
		btn.text = entry[0]
		btn.name = entry[1]
		btn.custom_minimum_size = Vector2(96, 40)
		FantasySkin.apply_button(btn, entry[3], 16)
		# a small drawn icon before the name (tools/ui_art/build_bar_icons.py)
		btn.icon = load("res://ui/art/icons/bar_%s.png" % entry[4])
		btn.add_theme_constant_override("icon_max_width", 20)
		btn.add_theme_constant_override("h_separation", 6)
		btn.pressed.connect(entry[2])
		buttons.add_child(btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)

	_hud_chat = PixelUI.make_label("", 13, PixelUI.LIGHT_TEXT, false)
	_hud_chat.name = "ChatLog"
	_hud_chat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_chat.custom_minimum_size = Vector2(0, 0)
	_hud_chat.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_hud_chat.add_theme_constant_override("outline_size", 4)
	column.add_child(_hud_chat)

	_talk_button = Button.new()
	_talk_button.name = "TalkButton"
	_talk_button.custom_minimum_size = Vector2(0, 52)
	_talk_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	FantasySkin.apply_button(_talk_button, "green", 18)
	_talk_button.pressed.connect(_interact)
	_talk_button.visible = false
	column.add_child(_talk_button)

	# Idle training: start it at the training camp, collect it anywhere.
	_idle_button = Button.new()
	_idle_button.name = "IdleTrainingButton"
	_idle_button.custom_minimum_size = Vector2(0, 44)
	_idle_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	FantasySkin.apply_button(_idle_button, "gold", 15)
	_idle_button.pressed.connect(_on_idle_button)
	_idle_button.visible = false
	column.add_child(_idle_button)
	ApiClient.idle_training_changed.connect(func(_s: Dictionary) -> void: _refresh_idle_button())
	var idle_timer := Timer.new()
	idle_timer.name = "IdleTrainingTimer"
	idle_timer.wait_time = 20.0
	idle_timer.autostart = true
	idle_timer.timeout.connect(_refresh_idle_button)
	add_child(idle_timer)
	ApiClient.refresh_idle_training()
	var bottom_pad := Control.new()
	bottom_pad.custom_minimum_size = Vector2(0, 150)
	bottom_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(bottom_pad)


func _refresh_hud() -> void:
	if _hud_gold != null:
		_hud_gold.text = "%d ouro" % PlayerInventory.gold()
	_on_net_status(NetworkManager.status_text())


func _on_net_status(text: String) -> void:
	if _hud_status == null:
		return
	if NetworkManager.is_online():
		_hud_status.text = "Online  ·  %d na cidade" % NetworkManager.player_count()
	elif NetworkManager.is_connecting() or text.begins_with("Reconectando"):
		_hud_status.text = text
	else:
		_hud_status.text = "Modo solo  ·  Online para jogar junto"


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
	_update_remote_nodes(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_ENTER, KEY_SPACE]:
		if not _nearby.is_empty() and not _modal_open:
			_interact()
			get_viewport().set_input_as_handled()


func _update_nearby() -> void:
	var best: Dictionary = {}
	if not _departure.is_empty():
		best = {"kind": "departure"}
		if best.hash() != _nearby.hash():
			_nearby = best
			_talk_button.text = "  Cancelar saída  "
			_talk_button.visible = true
		return
	var best_dist := TALK_DISTANCE
	for entry in _npcs:
		var dist := player.global_position.distance_to(entry["node"].global_position)
		if dist < best_dist:
			best_dist = dist
			best = {"kind": "npc", "data": entry["data"]}
	if _portal != null and player.global_position.distance_to(_portal.global_position) < TALK_DISTANCE + 10.0:
		best = {"kind": "portal"}
	if best.is_empty():
		# Nobody else to talk to: offer a duel to the closest character in reach.
		var near_dist := TALK_DISTANCE
		for id in _remote_nodes.keys():
			var node: Node2D = _remote_nodes[id]
			var dist := player.global_position.distance_to(node.global_position)
			if dist < near_dist and NetworkManager.remote_players.has(id):
				near_dist = dist
				best = {"kind": "player", "id": int(id), "name": str(NetworkManager.remote_players[id].get("name", ""))}
	if best.hash() == _nearby.hash():
		return
	_nearby = best
	if _nearby.is_empty():
		_talk_button.visible = false
	elif _nearby["kind"] == "portal":
		_talk_button.text = "  Entrar no portal  "
		_talk_button.visible = true
	elif _nearby["kind"] == "player":
		_talk_button.text = "  Desafiar %s  " % str(_nearby["name"])
		_talk_button.visible = true
	else:
		_talk_button.text = "  Falar com %s  " % str(_nearby["data"]["name"])
		_talk_button.visible = true


# ---------------------------------------------------------------- talking
func _interact() -> void:
	if _nearby.is_empty():
		return
	if _nearby["kind"] == "departure":
		cancel_departure()
	elif _nearby["kind"] == "portal":
		open_portal()
	elif _nearby["kind"] == "player":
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
	if _hud_creature == null or not is_instance_valid(_hud_creature):
		return
	_hud_creature.visible = not creature.is_empty()
	_hud_creature.text = "Criatura do dia: %s, experiência x%s" % [
		str(creature.get("name", "")), _multiplier_text(float(creature.get("experienceMultiplier", 1.0)))
	] if not creature.is_empty() else ""


func _on_timed_events(events: Dictionary) -> void:
	if _hud_event == null or not is_instance_valid(_hud_event):
		return
	var text := ApiClient.timed_event_text(events)
	_hud_event.text = text
	_hud_event.visible = not text.is_empty()


func _on_daily_boss(boss: Dictionary) -> void:
	if _hud_boss == null or not is_instance_valid(_hud_boss):
		return
	var stage: Variant = boss.get("stage")
	_hud_boss.visible = stage is Dictionary
	if not stage is Dictionary:
		_hud_boss.text = ""
		return
	var title := str((stage as Dictionary).get("title", ""))
	if bool(boss.get("claimed", false)):
		_hud_boss.text = "Chefe do dia: %s (bônus recebido)" % title
	else:
		_hud_boss.text = "Chefe do dia: %s, +%d gemas" % [title, int(boss.get("bonusGems", 0))]


func _multiplier_text(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value


func _on_gems_changed(gems: int) -> void:
	if _hud_gems != null and is_instance_valid(_hud_gems):
		_hud_gems.text = "%d gemas" % gems if gems >= 0 else ""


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
func _open_bestiary(shell: Dictionary) -> void:
	shell["close"].call()
	var book := _modal("Chefões", "O que o Caçador Davi já enfrentou", Vector2(620, 820))
	var body: VBoxContainer = book["body"]
	var scroll := ScrollContainer.new()
	scroll.name = "BestiaryList"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for boss in BossRegistry.all():
		list.add_child(_boss_card(boss))


func _boss_card(boss: BossData) -> Control:
	var panel := PanelContainer.new()
	panel.name = "Boss_%s" % boss.enemy_id
	panel.add_theme_stylebox_override("panel", FantasySkin.card_style(false))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var face := TextureRect.new()
	face.texture = boss.portrait
	if face.texture == null and boss.sprite_frames != null:
		for anim in ["idle", "idledown"]:
			if boss.sprite_frames.has_animation(anim):
				face.texture = boss.sprite_frames.get_frame_texture(anim, 0)
				break
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2(96, 96)
	row.add_child(face)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	row.add_child(text)
	text.add_child(PixelUI.make_label(boss.display_name, 18, PixelUI.GOLD, true))
	text.add_child(PixelUI.make_label(boss.title, 13, PixelUI.MUTED_TEXT, true))
	var facts := "Onde: %s\nVida: %d   Fases: %d" % [BossRegistry.stage_title(boss.stage_id), int(boss.max_health), boss.phases.size()]
	text.add_child(PixelUI.make_label(facts, 14, PixelUI.LIGHT_TEXT, true))
	if not boss.lore.is_empty():
		text.add_child(PixelUI.make_label(boss.lore, 13, PixelUI.MUTED_TEXT, true))
	return panel


func _claim_daily(shell: Dictionary) -> void:
	var gained: int = await PlayerInventory.claim_daily()
	if not is_instance_valid(shell["layer"]):
		return
	if gained > 0:
		PixelUI.show_toast(shell["layer"], "Você recebeu %d de ouro. Volte amanhã!" % gained, PixelUI.GREEN)
	else:
		PixelUI.show_toast(shell["layer"], "Você já pegou a recompensa de hoje.", PixelUI.MUTED_TEXT)


# ---------------------------------------------------------------- bank
func _open_bank(shell: Dictionary) -> void:
	shell["close"].call()
	var bank := _modal("Banco", "", Vector2(480, 560))
	var body: VBoxContainer = bank["body"]
	var info := PixelUI.make_label("", 17, PixelUI.LIGHT_TEXT, true)
	info.name = "BankInfo"
	body.add_child(info)
	if PlayerInventory.bank_on_server():
		info.text = "Seu ouro fica guardado no servidor: %d ouro" % PlayerInventory.gold()
		body.add_child(PixelUI.make_label("Com a sua conta, nenhum ouro se perde, então não precisa depositar nem sacar.", 13, PixelUI.MUTED_TEXT, true))
		return
	var refresh := func() -> void:
		info.text = "Com você: %d ouro\nNo banco: %d ouro" % [PlayerInventory.gold(), PlayerInventory.bank_gold]
	refresh.call()
	body.add_child(PixelUI.make_label("O ouro do banco fica guardado e pode ser sacado a qualquer hora.", 13, PixelUI.MUTED_TEXT, true))
	for entry in [["Depositar 100", "Deposit100", func() -> void: PlayerInventory.deposit(100)],
			["Depositar tudo", "DepositAll", func() -> void: PlayerInventory.deposit(PlayerInventory.gold())],
			["Sacar 100", "Withdraw100", func() -> void: PlayerInventory.withdraw(100)],
			["Sacar tudo", "WithdrawAll", func() -> void: PlayerInventory.withdraw(PlayerInventory.bank_gold)]]:
		var btn := PixelUI.make_button(entry[0], Vector2(0, 44), str(entry[1]).begins_with("Deposit"))
		btn.name = entry[1]
		var action: Callable = entry[2]
		btn.pressed.connect(func() -> void:
			action.call()
			refresh.call()
		)
		body.add_child(btn)


# ---------------------------------------------------------------- forge
## What the character wears that the forge can raise: weapons and armor.
func forge_candidates() -> Array:
	var list := []
	for slot in ItemDatabase.SLOTS:
		if slot == "ammo" or slot == "backpack":
			continue
		var item_id := PlayerInventory.equipped(slot)
		if item_id.is_empty():
			continue
		var item := ItemDatabase.get_item(item_id)
		if int(item.get("attack", 0)) <= 0 and int(item.get("defense", 0)) <= 0 and int(item.get("armor", 0)) <= 0:
			continue
		list.append({"slot": slot, "id": item_id, "name": str(item.get("name", item_id)), "tier": ApiClient.forge_tier(item_id)})
	return list


## Portuguese text for the forge's error codes from the server.
static func forge_error_text(code: String) -> String:
	match code:
		"NOT_ENOUGH_GOLD":
			return "Você não tem ouro suficiente para essa forja."
		"MAX_TIER":
			return "Esse item já está no nível máximo."
		"NOT_FORGEABLE":
			return "Só armas e armaduras podem ser forjadas."
		"FORGE_CONFLICT":
			return "O item mudou durante a forja. Tente de novo; o ouro voltou."
	return "Não deu para forjar agora. Tente de novo em instantes."


func _open_forge(shell: Dictionary) -> void:
	shell["close"].call()
	var forge := _modal("Forja", "Ferreira Tália sobe o nível do que você veste", Vector2(540, 680))
	var body: VBoxContainer = forge["body"]
	var gems_label := PixelUI.make_label("", 15, PixelUI.GOLD, false)
	gems_label.name = "ForgeGold"
	body.add_child(gems_label)
	body.add_child(PixelUI.make_label("Cada nível dá 10% a mais de ataque, defesa e armadura do item. Se a forja falhar, o item fica como estava e o ouro é gasto.", 13, PixelUI.MUTED_TEXT, true))
	var list := VBoxContainer.new()
	list.name = "ForgeList"
	list.add_theme_constant_override("separation", 8)
	body.add_child(list)
	var result_label := PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, true)
	result_label.name = "ForgeResult"
	body.add_child(result_label)
	var fill := func(_self: Callable) -> void:
		gems_label.text = "Seu ouro: %d" % PlayerInventory.gold()
		for child in list.get_children():
			child.queue_free()
		var candidates := forge_candidates()
		if candidates.is_empty():
			list.add_child(PixelUI.make_label("Vista uma arma ou armadura para forjar.", 14, PixelUI.MUTED_TEXT, true))
			return
		var rules: Dictionary = ApiClient.forge_rules
		var max_tier := int(rules.get("maxTier", 5))
		for entry in candidates:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var tier := int(entry["tier"])
			var name_label := PixelUI.make_label("%s +%d" % [entry["name"], tier], 15, PixelUI.LIGHT_TEXT, true)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_label)
			var btn := PixelUI.make_button("Nível máximo", Vector2(200, 42), false)
			btn.name = "Forge_%s" % entry["id"]
			if tier < max_tier:
				var cost := int((rules.get("costs", []) as Array)[tier])
				var chance := int((rules.get("chances", []) as Array)[tier])
				btn.text = "Forjar: %d ouro, %d%%" % [cost, chance]
				btn.pressed.connect(func() -> void:
					btn.disabled = true
					var answer: Dictionary = await ApiClient.forge_item(str(entry["id"]))
					if not is_instance_valid(result_label):
						return
					if answer.ok:
						var data: Dictionary = answer.data
						result_label.text = ("A forja deu certo: %s agora é +%d." if bool(data.get("success", false)) else "A forja falhou, e %s continua +%d.") % [entry["name"], int(data.get("tier", tier))]
					else:
						result_label.text = forge_error_text(str(answer.get("code", "")))
					_self.call(_self)
				)
			else:
				btn.disabled = true
			row.add_child(btn)
			list.add_child(row)
	fill.call(fill)


# ---------------------------------------------------------------- ranking
var _ranking_body: VBoxContainer = null
var _ranking_mine: Label = null

const RANKING_BRACKETS := [["todos", "Todos"], ["1-9", "1 a 9"], ["10-29", "10 a 29"], ["30-59", "30 a 59"], ["60+", "60+"]]


## Opens the ranking on the active character's own level range when it is known.
## How long the account has stayed with the town, and what that gives (Mestra Iara).
func open_loyalty() -> void:
	var shell := _modal("Fidelidade", "Cada dia em que você joga conta para a sua conta toda", Vector2(520, 520))
	var body: VBoxContainer = shell["body"]
	var list := VBoxContainer.new()
	list.name = "LoyaltyInfo"
	list.add_theme_constant_override("separation", 8)
	body.add_child(list)
	var answer: Dictionary = await ApiClient.loyalty()
	if not is_instance_valid(list):
		return
	if answer.ok and answer.data is Dictionary:
		show_loyalty(list, answer.data)
	else:
		list.add_child(PixelUI.make_label("Não deu para ler a fidelidade agora.", 14, PixelUI.MUTED_TEXT, true))


func show_loyalty(list: VBoxContainer, data: Dictionary) -> void:
	for child in list.get_children():
		child.queue_free()
	var lines := loyalty_lines(data)
	for i in lines.size():
		var label := PixelUI.make_label(lines[i], 18 if i == 0 else 14, PixelUI.GOLD if i == 0 else PixelUI.MUTED_TEXT, true)
		label.name = "LoyaltyLine_%d" % i
		list.add_child(label)


## The lines of the loyalty window, in order: title, days, bonus, next level, today.
static func loyalty_lines(data: Dictionary) -> PackedStringArray:
	var days := int(data.get("days", 0))
	var lines := PackedStringArray()
	lines.append("%s (nível %d)" % [str(data.get("title", "")), int(data.get("level", 0))])
	lines.append("1 dia jogado" if days == 1 else "%d dias jogados" % days)
	var bonus := int(data.get("experienceBonusPercent", 0))
	lines.append("Ainda sem bônus de experiência nas fases." if bonus == 0 else "Você ganha %d%% a mais de experiência nas fases." % bonus)
	var next_at = data.get("nextLevelAt")
	if next_at == null:
		lines.append("Você chegou ao nível mais alto de fidelidade.")
	else:
		var left := int(next_at) - days
		lines.append("Faltam %s para virar %s." % ["1 dia" if left == 1 else "%d dias" % left, str(data.get("nextTitle", ""))])
	lines.append("Hoje já contou." if bool(data.get("playedToday", false)) else "Entre na cidade ou termine uma caçada para o dia de hoje contar.")
	return lines


func open_ranking(bracket: String = "") -> void:
	var shell := _modal("Classificação", "Quem chegou mais longe em cada faixa de nível", Vector2(560, 800))
	var body: VBoxContainer = shell["body"]
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	body.add_child(tabs)
	for entry in RANKING_BRACKETS:
		var btn := PixelUI.make_button(entry[1], Vector2(0, 40), false)
		btn.name = "RankingBracket_%s" % entry[0]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: await _load_ranking(entry[0]))
		tabs.add_child(btn)
	_ranking_mine = PixelUI.make_label("", 14, PixelUI.GOLD, true)
	_ranking_mine.name = "RankingMine"
	body.add_child(_ranking_mine)
	_ranking_body = VBoxContainer.new()
	_ranking_body.name = "RankingList"
	_ranking_body.add_theme_constant_override("separation", 4)
	body.add_child(_ranking_body)
	var first := bracket
	if ApiClient.has_active_player():
		var mine: Dictionary = await ApiClient.my_ranking()
		if mine.ok and mine.data is Dictionary:
			show_ranking_mine(mine.data)
			if first.is_empty():
				first = str(mine.data.get("bracket", "todos"))
	await _load_ranking(first if not first.is_empty() else "todos")


func _load_ranking(bracket: String) -> void:
	var answer: Dictionary = await ApiClient.ranking(bracket)
	if answer.ok and answer.data is Dictionary:
		show_ranking(answer.data)
	elif is_instance_valid(_ranking_body):
		for child in _ranking_body.get_children():
			child.queue_free()
		_ranking_body.add_child(PixelUI.make_label("Não deu para ler a classificação agora.", 14, PixelUI.MUTED_TEXT, true))


static func bracket_title(key: String) -> String:
	for entry in RANKING_BRACKETS:
		if entry[0] == key:
			return "todos os níveis" if key == "todos" else "níveis %s" % entry[1]
	return key


func show_ranking_mine(data: Dictionary) -> void:
	if not is_instance_valid(_ranking_mine):
		return
	var position = data.get("position")
	var overall = data.get("overall")
	if position == null:
		_ranking_mine.text = ""
		return
	_ranking_mine.text = "Você está em %dº lugar em %s e em %dº no geral." % [int(position), bracket_title(str(data.get("bracket", ""))), int(overall if overall != null else position)]


func show_ranking(data: Dictionary) -> void:
	if not is_instance_valid(_ranking_body):
		return
	# Take the old rows out now, so new rows keep their names (RankingRow_1...).
	for child in _ranking_body.get_children():
		_ranking_body.remove_child(child)
		child.queue_free()
	var bracket := str(data.get("bracket", "todos"))
	_ranking_body.add_child(PixelUI.make_label("Classificação de %s" % bracket_title(bracket), 15, PixelUI.LIGHT_TEXT, false))
	var items: Array = data.get("items", [])
	if items.is_empty():
		_ranking_body.add_child(PixelUI.make_label("Ninguém nessa faixa de nível ainda.", 14, PixelUI.MUTED_TEXT, true))
		return
	var own_id := int(ApiClient.active_player.get("id", 0)) if ApiClient.has_active_player() else 0
	for p in items:
		var vocation := str(p.get("vocation", "")) if p.get("vocation") != null else ""
		var text := "%dº  %s, nível %d%s" % [int(p.get("position", 0)), p.get("name", ""), int(p.get("level", 1)), (", " + vocation) if not vocation.is_empty() else ""]
		var label := PixelUI.make_label(text, 14, PixelUI.GOLD if int(p.get("playerId", 0)) == own_id else PixelUI.LIGHT_TEXT, false)
		label.name = "RankingRow_%d" % int(p.get("position", 0))
		_ranking_body.add_child(label)


# ---------------------------------------------------------------- ranked duels
const DUEL_REASONS := {
	"declined": "%s recusou o duelo.",
	"expired": "%s não respondeu ao convite de duelo.",
	"busy": "%s não pode duelar agora.",
	"left": "O outro personagem saiu do jogo.",
	"DUEL_LEVEL_RANGE": "Duelos ranqueados são entre personagens da mesma faixa de nível.",
	"DUEL_DAILY_LIMIT": "Você já fez todos os duelos ranqueados de hoje.",
	"DUEL_OPPONENT_LIMIT": "%s já fez todos os duelos ranqueados de hoje.",
	"DUEL_PAIR_LIMIT": "Vocês dois já duelaram o bastante hoje.",
}
var _duel_invite_shell: Dictionary = {}
var _duel_invite_from := 0
var _duels_body: VBoxContainer = null


## Asks before sending a ranked duel invite to a character nearby.
func open_duel_invite(player_id: int) -> void:
	var state: Dictionary = NetworkManager.remote_players.get(player_id, {})
	if state.is_empty():
		return
	var shell := _modal("Duelo ranqueado", "", Vector2(480, 380))
	var body: VBoxContainer = shell["body"]
	body.add_child(PixelUI.make_label("Desafiar %s, nível %d, para um duelo ranqueado?" % [str(state.get("name", "")), int(state.get("level", 1))], 15, PixelUI.LIGHT_TEXT, true))
	body.add_child(PixelUI.make_label("O servidor faz a luta com o nível e o que cada um veste. Quem vence ganha 3 pontos na temporada e 20 de ouro.", 13, PixelUI.MUTED_TEXT, true))
	var send := PixelUI.make_button("Desafiar", Vector2(0, 46), true)
	send.name = "SendDuelInvite"
	send.pressed.connect(func() -> void:
		NetworkManager.send_duel_invite(player_id)
		shell["close"].call()
	)
	body.add_child(send)


func _on_duel_invited(from_id: int, from_name: String, level: int, seconds: float) -> void:
	_close_duel_invite()
	var shell := _modal("Convite de duelo", "", Vector2(480, 380))
	_duel_invite_shell = shell
	_duel_invite_from = from_id
	var body: VBoxContainer = shell["body"]
	body.add_child(PixelUI.make_label("%s, nível %d, desafia você para um duelo ranqueado." % [from_name, level], 15, PixelUI.LIGHT_TEXT, true))
	body.add_child(PixelUI.make_label("O convite fica aberto por %d segundos." % int(seconds), 13, PixelUI.MUTED_TEXT, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	for entry in [["Aceitar", "AcceptDuel", true], ["Recusar", "DeclineDuel", false]]:
		var btn := PixelUI.make_button(entry[0], Vector2(0, 46), entry[2])
		btn.name = entry[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var accept: bool = entry[2]
		btn.pressed.connect(func() -> void:
			NetworkManager.send_duel_answer(from_id, accept)
			_close_duel_invite()
		)
		row.add_child(btn)
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if _duel_invite_from == from_id:
			_close_duel_invite()
	)


func _close_duel_invite() -> void:
	if not _duel_invite_shell.is_empty() and is_instance_valid(_duel_invite_shell["layer"]):
		_duel_invite_shell["close"].call()
	_duel_invite_shell = {}
	_duel_invite_from = 0


func _on_duel_cancelled(from_id: int) -> void:
	if from_id == _duel_invite_from:
		_close_duel_invite()


func _on_duel_declined(_by_id: int, by_name: String, reason: String) -> void:
	var text := str(DUEL_REASONS.get(reason, "O duelo não aconteceu."))
	_notice(text % by_name if text.contains("%s") else text)


## Plays back a duel the server fought and shows the result.
func show_duel_result(duel: Dictionary) -> Node:
	_close_duel_invite()
	var shell := _modal("Duelo ranqueado", "", Vector2(520, 520))
	var replay := DuelReplay.new()
	replay.name = "DuelReplay"
	replay.setup(duel, int(ApiClient.active_player.get("id", 0)) if ApiClient.has_active_player() else 0)
	shell["body"].add_child(replay)
	var skip := PixelUI.make_button("Pular", Vector2(0, 40), false)
	skip.name = "SkipDuel"
	skip.pressed.connect(replay.skip)
	shell["body"].add_child(skip)
	replay.finished.connect(func() -> void:
		if is_instance_valid(skip):
			skip.text = "Fechar"
			skip.pressed.disconnect(replay.skip)
			skip.pressed.connect(shell["close"])
	)
	return replay


## The season's duel table, the character's place and latest duels (Mestra Iara).
func open_duels() -> void:
	var shell := _modal("Duelos ranqueados", "Temporada do mês", Vector2(560, 800))
	_duels_body = shell["body"]
	_duels_body.add_child(PixelUI.make_label("Chegue perto de outro jogador na cidade e toque em Desafiar.", 13, PixelUI.MUTED_TEXT, true))
	var mine_label := PixelUI.make_label("", 14, PixelUI.GOLD, true)
	mine_label.name = "DuelsMine"
	_duels_body.add_child(mine_label)
	var list := VBoxContainer.new()
	list.name = "DuelsList"
	list.add_theme_constant_override("separation", 4)
	_duels_body.add_child(list)
	if ApiClient.has_active_player():
		var mine: Dictionary = await ApiClient.my_duels()
		if mine.ok and mine.data is Dictionary and is_instance_valid(mine_label):
			mine_label.text = duels_mine_text(mine.data)
	var table: Dictionary = await ApiClient.duel_table()
	if is_instance_valid(list):
		show_duel_table(list, table.data if table.ok and table.data is Dictionary else {})


static func duels_mine_text(data: Dictionary) -> String:
	var left := int(data.get("duelsLeftToday", 0))
	var position = data.get("position")
	if position == null:
		return "Você ainda não duelou nesta temporada. Restam %d duelos hoje." % left
	var s: Dictionary = data.get("standing", {})
	var wins := int(s.get("wins", 0))
	var losses := int(s.get("losses", 0))
	return "Você está em %dº, com %d pontos (%d %s, %d %s). Restam %d duelos hoje." % [int(position), int(s.get("points", 0)),
		wins, "vitória" if wins == 1 else "vitórias", losses, "derrota" if losses == 1 else "derrotas", left]


func show_duel_table(list: VBoxContainer, data: Dictionary) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var items: Array = data.get("items", [])
	if items.is_empty():
		list.add_child(PixelUI.make_label("Ninguém duelou nesta temporada ainda.", 14, PixelUI.MUTED_TEXT, true))
		return
	var own_id := int(ApiClient.active_player.get("id", 0)) if ApiClient.has_active_player() else 0
	var position := 0
	for line in items:
		position += 1
		var text := "%dº  %s, nível %d: %d pontos" % [position, str(line.get("name", "")), int(line.get("level", 1)), int(line.get("points", 0))]
		var label := PixelUI.make_label(text, 14, PixelUI.GOLD if int(line.get("playerId", 0)) == own_id else PixelUI.LIGHT_TEXT, false)
		label.name = "DuelRow_%d" % position
		list.add_child(label)


# ---------------------------------------------------------------- player market
var _market_body: VBoxContainer = null
var _market_status: Label = null


static func market_error_text(code: String) -> String:
	match code:
		"NOT_ENOUGH_GEMS":
			return "Você não tem gemas suficientes para essa oferta."
		"NOT_ENOUGH_GOLD":
			return "Você não tem ouro suficiente para essa oferta."
		"LISTING_GONE":
			return "Essa oferta já saiu do mercado."
		"OWN_LISTING":
			return "Essa oferta é sua."
		"TOO_MANY_LISTINGS":
			return "Você já tem o máximo de ofertas. Retire uma antes de vender outra."
		"INVALID_QUANTITY":
			return "Essa quantidade não cabe numa oferta."
		"ITEM_NOT_FOUND":
			return "Esse item não pode ser vendido no mercado."
	return "Não deu agora. Tente de novo em instantes."


## Opens the market on "buy", "sell" or "mine".
func open_market(view: String = "buy") -> void:
	var shell := _modal("Mercado dos jogadores", "Compre e venda itens por ouro ou gemas", Vector2(580, 800))
	var body: VBoxContainer = shell["body"]
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	body.add_child(tabs)
	for tab in [["Comprar", "MarketTabBuy", "buy"], ["Vender", "MarketTabSell", "sell"], ["Minhas ofertas", "MarketTabMine", "mine"]]:
		var btn := PixelUI.make_button(tab[0], Vector2(0, 42), false)
		btn.name = tab[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(show_market_view.bind(tab[2]))
		tabs.add_child(btn)
	_market_status = PixelUI.make_label("", 14, PixelUI.LIGHT_TEXT, true)
	_market_status.name = "MarketStatus"
	body.add_child(_market_status)
	_market_body = VBoxContainer.new()
	_market_body.name = "MarketList"
	_market_body.add_theme_constant_override("separation", 8)
	body.add_child(_market_body)
	show_market_view(view)


func _market_clear() -> bool:
	if not is_instance_valid(_market_body):
		return false
	for child in _market_body.get_children():
		child.queue_free()
	return true


func _market_say(text: String) -> void:
	if is_instance_valid(_market_status):
		_market_status.text = text


func _market_row(text: String, button_text: String, button_name: String, action: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := PixelUI.make_label(text, 14, PixelUI.LIGHT_TEXT, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if not button_text.is_empty():
		var btn := PixelUI.make_button(button_text, Vector2(130, 40), false)
		btn.name = button_name
		btn.pressed.connect(func() -> void:
			btn.disabled = true
			action.call()
		)
		row.add_child(btn)
	_market_body.add_child(row)


static func market_offer_text(listing: Dictionary) -> String:
	var key := str(listing.get("itemKey", ""))
	var item_name := str(ItemDatabase.get_item(key).get("name", (listing.get("item", {}) as Dictionary).get("name", key)))
	var qty := int(listing.get("quantity", 1))
	return "%s%s por %s" % [item_name, (" x%d" % qty) if qty > 1 else "", market_price_text(int(listing.get("price", 0)), str(listing.get("currency", "gems")))]


## "120 ouro" or "15 gemas".
static func market_price_text(amount: int, currency: String) -> String:
	return ("%d ouro" if currency == "gold" else "%d gemas") % amount


func _market_balance_text() -> String:
	return "Seu ouro: %d   Suas gemas: %d" % [PlayerInventory.gold(), maxi(ApiClient.gems, 0)]


func show_market_view(view: String) -> void:
	if not _market_clear():
		return
	_market_say(_market_balance_text())
	match view:
		"buy":
			await _market_buy_view()
		"sell":
			_market_sell_view()
		"mine":
			await _market_mine_view()


func _market_buy_view(search: String = "") -> void:
	var search_row := HBoxContainer.new()
	var input := LineEdit.new()
	input.name = "MarketSearch"
	input.placeholder_text = "Nome do item"
	input.max_length = 40
	input.text = search
	input.custom_minimum_size = Vector2(0, 42)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_row.add_child(input)
	var find := PixelUI.make_button("Buscar", Vector2(100, 42), false)
	find.name = "MarketFind"
	find.pressed.connect(func() -> void:
		if _market_clear():
			await _market_buy_view(input.text)
	)
	search_row.add_child(find)
	_market_body.add_child(search_row)
	var answer: Dictionary = await ApiClient.market_offers(search)
	if not is_instance_valid(_market_body):
		return
	if not answer.ok:
		_market_body.add_child(PixelUI.make_label(market_error_text(str(answer.get("code", ""))), 14, PixelUI.MUTED_TEXT, true))
		return
	var own_id := int(ApiClient.active_player.get("id", 0)) if ApiClient.has_active_player() else 0
	var offers := []
	for listing in (answer.data.get("items", []) as Array):
		if listing is Dictionary and int(listing.get("sellerId", 0)) != own_id and ItemDatabase.has(str(listing.get("itemKey", ""))):
			offers.append(listing)
	if offers.is_empty():
		_market_body.add_child(PixelUI.make_label("Nenhuma oferta de outros jogadores agora.", 14, PixelUI.MUTED_TEXT, true))
		return
	for listing in offers:
		var id := int(listing.get("id", 0))
		var text := "%s, de %s" % [market_offer_text(listing), listing.get("sellerName", "")]
		_market_row(text, "Comprar", "MarketBuy_%d" % id, func() -> void:
			var key := str(listing.get("itemKey", ""))
			var qty := int(listing.get("quantity", 1))
			if not PlayerInventory.can_fit(key, qty):
				_market_say("Sua mochila não tem espaço para esse item.")
				show_market_view("buy")
				return
			var bought: Dictionary = await ApiClient.market_buy(id)
			if bought.ok:
				_market_say("Você comprou %s. %s" % [market_offer_text(listing), _market_balance_text()])
			else:
				_market_say(market_error_text(str(bought.get("code", ""))))
			if is_instance_valid(_market_body) and _market_clear():
				await _market_buy_view(input.text if is_instance_valid(input) else "")
		)


func _market_sell_view() -> void:
	var rules: Dictionary = ApiClient.market_rules
	_market_body.add_child(PixelUI.make_label("O mercado fica com %d%% do preço. A oferta fica à venda por %d dias, e você pode retirá-la quando quiser." % [int(rules.get("feePercent", 5)), int(rules.get("days", 7))], 13, PixelUI.MUTED_TEXT, true))
	var counts := {}
	for entry in PlayerInventory.bag:
		counts[str(entry["id"])] = int(counts.get(str(entry["id"]), 0)) + int(entry["qty"])
	if counts.is_empty():
		_market_body.add_child(PixelUI.make_label("Sua mochila está vazia.", 14, PixelUI.MUTED_TEXT, true))
		return
	for key in counts.keys():
		var item_name := str(ItemDatabase.get_item(key).get("name", key))
		var have := int(counts[key])
		_market_row("%s%s" % [item_name, (" x%d" % have) if have > 1 else ""], "Vender", "MarketSellItem_%s" % key, _market_sell_form.bind(key, have))


func _market_sell_form(item_key: String, have: int) -> void:
	if not _market_clear():
		return
	var rules: Dictionary = ApiClient.market_rules
	var item_name := str(ItemDatabase.get_item(item_key).get("name", item_key))
	_market_body.add_child(PixelUI.make_label("Vender %s" % item_name, 16, PixelUI.GOLD, true))
	var max_qty := mini(have, mini(ItemDatabase.max_stack(item_key), int(rules.get("maxQuantity", 100))))
	var qty_input := SpinBox.new()
	qty_input.name = "MarketQty"
	qty_input.min_value = 1
	qty_input.max_value = maxi(max_qty, 1)
	qty_input.value = 1
	qty_input.prefix = "Quantidade"
	qty_input.editable = max_qty > 1
	qty_input.custom_minimum_size = Vector2(0, 42)
	_market_body.add_child(qty_input)
	var currency_input := OptionButton.new()
	currency_input.name = "MarketCurrency"
	currency_input.add_item("Cobrar em ouro")
	currency_input.add_item("Cobrar em gemas")
	currency_input.custom_minimum_size = Vector2(0, 42)
	_market_body.add_child(currency_input)
	var currency := func() -> String:
		return "gems" if currency_input.selected == 1 else "gold"
	var price_input := SpinBox.new()
	price_input.name = "MarketPrice"
	price_input.min_value = int(rules.get("minPrice", 2))
	price_input.max_value = int(rules.get("maxPrice", 100000))
	price_input.value = maxi(int(rules.get("minPrice", 2)), 10)
	price_input.prefix = "Preço"
	price_input.custom_minimum_size = Vector2(0, 42)
	_market_body.add_child(price_input)
	var payout := PixelUI.make_label("", 14, PixelUI.MUTED_TEXT, true)
	payout.name = "MarketPayout"
	_market_body.add_child(payout)
	var update_payout := func(_v: float = 0.0) -> void:
		payout.text = "Você recebe %s quando alguém comprar." % market_price_text(ApiClient.market_payout(int(price_input.value)), currency.call())
	price_input.value_changed.connect(update_payout)
	currency_input.item_selected.connect(func(_i: int) -> void: update_payout.call())
	update_payout.call()
	var confirm := PixelUI.make_button("Pôr à venda", Vector2(0, 46), true)
	confirm.name = "MarketConfirmSell"
	_market_body.add_child(confirm)
	var back := PixelUI.make_button("Voltar", Vector2(0, 40), false)
	back.name = "MarketBack"
	back.pressed.connect(show_market_view.bind("sell"))
	_market_body.add_child(back)
	confirm.pressed.connect(func() -> void:
		var qty := int(qty_input.value)
		if PlayerInventory.count_of(item_key) < qty:
			_market_say("Você não tem mais esse item na mochila.")
			show_market_view("sell")
			return
		confirm.disabled = true
		var answer: Dictionary = await ApiClient.market_sell(item_key, qty, int(price_input.value), currency.call())
		if answer.ok:
			_market_say("%s está à venda por %s." % [item_name, market_price_text(int(price_input.value), currency.call())])
			show_market_view("mine")
		else:
			_market_say(market_error_text(str(answer.get("code", ""))))
			if is_instance_valid(confirm):
				confirm.disabled = false
	)


func _market_mine_view() -> void:
	var answer: Dictionary = await ApiClient.my_market()
	if not is_instance_valid(_market_body):
		return
	if not answer.ok:
		_market_body.add_child(PixelUI.make_label(market_error_text(str(answer.get("code", ""))), 14, PixelUI.MUTED_TEXT, true))
		return
	var listings: Array = answer.data.get("listings", [])
	_market_body.add_child(PixelUI.make_label("%d de %d ofertas" % [listings.size(), int(ApiClient.market_rules.get("maxListings", 10))], 13, PixelUI.MUTED_TEXT, false))
	if listings.is_empty():
		_market_body.add_child(PixelUI.make_label("Você não tem ofertas no mercado.", 14, PixelUI.MUTED_TEXT, true))
		return
	for listing in listings:
		var id := int(listing.get("id", 0))
		var text := market_offer_text(listing) + (" (venceu)" if bool(listing.get("expired", false)) else "")
		_market_row(text, "Retirar", "MarketCancel_%d" % id, func() -> void:
			var key := str(listing.get("itemKey", ""))
			var qty := int(listing.get("quantity", 1))
			if not PlayerInventory.can_fit(key, qty):
				_market_say("Libere espaço na mochila para retirar a oferta.")
				show_market_view("mine")
				return
			var back: Dictionary = await ApiClient.market_cancel(id)
			if back.ok:
				_market_say("A oferta saiu do mercado e o item voltou para a mochila.")
			else:
				_market_say(market_error_text(str(back.get("code", ""))))
			show_market_view("mine")
		)


# ---------------------------------------------------------------- guilds
var _guild_body: VBoxContainer = null


static func guild_error_text(code: String) -> String:
	match code:
		"NOT_ENOUGH_GEMS":
			return "Você não tem gemas suficientes para fundar uma guilda."
		"GUILD_NAME_INVALID":
			return "O nome precisa ter de 3 a 20 letras, números ou espaços."
		"GUILD_NAME_TAKEN":
			return "Já existe uma guilda com esse nome."
		"ALREADY_IN_GUILD":
			return "Esse personagem já está numa guilda."
		"REQUEST_EXISTS":
			return "Você já pediu para entrar numa guilda. Cancele o pedido antes de pedir outra."
		"GUILD_FULL":
			return "Essa guilda está cheia."
		"NOT_GUILD_LEADER":
			return "Só o líder da guilda pode fazer isso."
	return "Não deu agora. Tente de novo em instantes."


func open_guild() -> void:
	var shell := _modal("Guilda", "", Vector2(560, 760))
	_guild_body = shell["body"]
	_guild_body.name = "GuildBody"
	_guild_body.add_child(PixelUI.make_label("Carregando...", 15, PixelUI.MUTED_TEXT, false))
	var answer: Dictionary = await ApiClient.guild_info()
	if not is_instance_valid(_guild_body):
		return
	if answer.ok and answer.data is Dictionary:
		show_guild_view(answer.data)
	else:
		_guild_message(str(answer.get("error", "Não deu para abrir as guildas agora.")))


func _guild_message(text: String) -> void:
	for child in _guild_body.get_children():
		child.queue_free()
	_guild_body.add_child(PixelUI.make_label(text, 15, PixelUI.LIGHT_TEXT, true))


## Runs one guild action; the server answers with the new view, or an error code.
func _guild_action(call: Callable, status: Label) -> void:
	var answer: Dictionary = await call.call()
	if not is_instance_valid(_guild_body):
		return
	if answer.ok and answer.data is Dictionary:
		show_guild_view(answer.data)
	elif is_instance_valid(status):
		status.text = guild_error_text(str(answer.get("code", "")))


## Fills the guild window from the server's view of the character's guild.
func show_guild_view(view: Dictionary) -> void:
	if _guild_body == null or not is_instance_valid(_guild_body):
		return
	for child in _guild_body.get_children():
		child.queue_free()
	var status := PixelUI.make_label("", 14, Color("#FFCF7A"), true)
	status.name = "GuildStatus"
	var rules: Dictionary = view.get("rules", {}) if view.get("rules") is Dictionary else {}
	var guild: Variant = view.get("guild")
	if guild is Dictionary:
		var role := str(view.get("role", "member"))
		_guild_body.add_child(PixelUI.make_label(str(guild.get("name", "")), 20, PixelUI.GOLD, false))
		if not str(guild.get("description", "")).is_empty():
			_guild_body.add_child(PixelUI.make_label(str(guild["description"]), 14, PixelUI.MUTED_TEXT, true))
		_guild_body.add_child(PixelUI.make_label("Líder: %s. %d de %d membros." % [guild.get("leaderName", ""), int(guild.get("members", 0)), int(rules.get("maxMembers", 30))], 14, PixelUI.LIGHT_TEXT, true))
		var members := VBoxContainer.new()
		members.name = "GuildMembers"
		_guild_body.add_child(members)
		for m in view.get("members", []):
			var row := HBoxContainer.new()
			var text := "%s, nível %d%s" % [m.get("name", ""), int(m.get("level", 1)), " (líder)" if str(m.get("role", "")) == "leader" else ""]
			var label := PixelUI.make_label(text, 14, PixelUI.LIGHT_TEXT, true)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			if role == "leader" and str(m.get("role", "")) != "leader":
				var kick := PixelUI.make_button("Tirar", Vector2(90, 36), false)
				kick.name = "GuildRemove_%d" % int(m.get("playerId", 0))
				var member_id := int(m.get("playerId", 0))
				kick.pressed.connect(func() -> void: _guild_action(func() -> Dictionary: return await ApiClient.remove_guild_member(member_id), status))
				row.add_child(kick)
			members.add_child(row)
		var requests: Array = view.get("requests", [])
		if role == "leader" and not requests.is_empty():
			_guild_body.add_child(PixelUI.make_label("Pedidos para entrar", 15, PixelUI.GOLD, false))
			for r in requests:
				var row := HBoxContainer.new()
				var label := PixelUI.make_label("%s, nível %d" % [r.get("name", ""), int(r.get("level", 1))], 14, PixelUI.LIGHT_TEXT, true)
				label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(label)
				var request_id := int(r.get("id", 0))
				for pair in [["Aceitar", true], ["Recusar", false]]:
					var btn := PixelUI.make_button(pair[0], Vector2(96, 36), pair[1])
					btn.name = "Guild%s_%d" % ["Accept" if pair[1] else "Reject", request_id]
					var accept: bool = pair[1]
					btn.pressed.connect(func() -> void: _guild_action(func() -> Dictionary: return await ApiClient.answer_guild_request(request_id, accept), status))
					row.add_child(btn)
				_guild_body.add_child(row)
		var leave := PixelUI.make_button("Sair da guilda", Vector2(0, 42), false)
		leave.name = "GuildLeave"
		leave.pressed.connect(func() -> void: _guild_action(func() -> Dictionary: return await ApiClient.leave_guild(), status))
		_guild_body.add_child(leave)
		_guild_body.add_child(status)
		return

	var pending: Variant = view.get("pendingRequest")
	if pending is Dictionary:
		_guild_body.add_child(PixelUI.make_label("Você pediu para entrar em %s. O líder ainda não respondeu." % pending.get("guildName", ""), 15, PixelUI.LIGHT_TEXT, true))
		var cancel := PixelUI.make_button("Cancelar pedido", Vector2(0, 42), false)
		cancel.name = "GuildCancelRequest"
		cancel.pressed.connect(func() -> void: _guild_action(func() -> Dictionary: return await ApiClient.cancel_guild_request(), status))
		_guild_body.add_child(cancel)
	else:
		_guild_body.add_child(PixelUI.make_label("Você não está numa guilda. Procure uma para pedir entrada ou funde a sua.", 14, PixelUI.MUTED_TEXT, true))
		var search_row := HBoxContainer.new()
		var search := LineEdit.new()
		search.name = "GuildSearch"
		search.placeholder_text = "Nome da guilda"
		search.max_length = 20
		search.custom_minimum_size = Vector2(0, 42)
		search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		search_row.add_child(search)
		var find := PixelUI.make_button("Buscar", Vector2(100, 42), false)
		find.name = "GuildFind"
		search_row.add_child(find)
		_guild_body.add_child(search_row)
		var results := VBoxContainer.new()
		results.name = "GuildResults"
		_guild_body.add_child(results)
		var run_search := func() -> void:
			var answer: Dictionary = await ApiClient.list_guilds(search.text.strip_edges())
			if not is_instance_valid(results):
				return
			show_guild_results(results, answer.data.get("items", []) if answer.ok and answer.data is Dictionary else [], status)
		find.pressed.connect(run_search)
		run_search.call()

		_guild_body.add_child(PixelUI.make_label("Fundar uma guilda (%d gemas)" % int(rules.get("createCost", 20)), 15, PixelUI.GOLD, false))
		var name_input := LineEdit.new()
		name_input.name = "GuildNewName"
		name_input.placeholder_text = "Nome, de 3 a 20 letras"
		name_input.max_length = int(rules.get("nameMax", 20))
		name_input.custom_minimum_size = Vector2(0, 42)
		_guild_body.add_child(name_input)
		var desc_input := LineEdit.new()
		desc_input.name = "GuildNewDescription"
		desc_input.placeholder_text = "Uma frase sobre a guilda (opcional)"
		desc_input.max_length = int(rules.get("descriptionMax", 200))
		desc_input.custom_minimum_size = Vector2(0, 42)
		_guild_body.add_child(desc_input)
		var found := PixelUI.make_button("Fundar guilda", Vector2(0, 44), true)
		found.name = "GuildCreate"
		found.pressed.connect(func() -> void: _guild_action(func() -> Dictionary: return await ApiClient.create_guild(name_input.text, desc_input.text), status))
		_guild_body.add_child(found)
	_guild_body.add_child(status)


func show_guild_results(results: VBoxContainer, items: Array, status: Label) -> void:
	for child in results.get_children():
		child.queue_free()
	if items.is_empty():
		results.add_child(PixelUI.make_label("Nenhuma guilda encontrada.", 14, PixelUI.MUTED_TEXT, false))
		return
	for g in items:
		var row := HBoxContainer.new()
		var label := PixelUI.make_label("%s (%d membros)" % [g.get("name", ""), int(g.get("members", 0))], 14, PixelUI.LIGHT_TEXT, true)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var guild_id := int(g.get("id", 0))
		var ask := PixelUI.make_button("Pedir entrada", Vector2(150, 36), false)
		ask.name = "GuildAsk_%d" % guild_id
		ask.pressed.connect(func() -> void: _guild_action(func() -> Dictionary: return await ApiClient.request_guild(guild_id), status))
		row.add_child(ask)
		results.add_child(row)


# ---------------------------------------------------------------- enchantments
## "2 h 05 min" for a time left in seconds.
static func time_left_text(seconds: int) -> String:
	var hours := seconds / 3600
	var minutes := (seconds % 3600) / 60
	return "%d h %02d min" % [hours, minutes] if hours > 0 else "%d min" % maxi(1, minutes)


static func enchantment_effect_text(rule: Dictionary) -> String:
	if int(rule.get("damagePercent", 0)) > 0:
		return "+%d%% de dano" % int(rule["damagePercent"])
	if int(rule.get("defense", 0)) > 0:
		return "+%d de defesa" % int(rule["defense"])
	if int(rule.get("maxHealth", 0)) > 0:
		return "+%d de vida máxima" % int(rule["maxHealth"])
	return ""


# ---------------------------------------------------------------- outfits
## Outfits from the traveler Caio: each one is bought once with gems and can be
## worn again at any time. They only change the colors of the clothes.
func open_outfits() -> void:
	var modal := _modal("Trajes", "Viajante Caio trouxe tecidos de todas as terras do portal", Vector2(560, 660))
	var body: VBoxContainer = modal["body"]
	var gems_label := PixelUI.make_label("", 15, PixelUI.GOLD, false)
	gems_label.name = "OutfitGems"
	body.add_child(gems_label)
	body.add_child(PixelUI.make_label("Os trajes só mudam a cor da roupa, na cidade e nas fases. Todos os jogadores online veem.", 13, PixelUI.MUTED_TEXT, true))
	var list := VBoxContainer.new()
	list.name = "OutfitList"
	list.add_theme_constant_override("separation", 8)
	body.add_child(list)
	var result_label := PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, true)
	result_label.name = "OutfitResult"
	body.add_child(result_label)
	var fill := func(_self: Callable) -> void:
		if not is_instance_valid(list):
			return
		gems_label.text = "Suas gemas: %d" % maxi(ApiClient.gems, 0)
		for child in list.get_children():
			child.queue_free()
		if ApiClient.outfit_catalog.is_empty():
			list.add_child(PixelUI.make_label("Entre com sua conta para ver os trajes.", 14, PixelUI.MUTED_TEXT, true))
			return
		var worn := Outfits.DEFAULT if ApiClient.worn_outfit.is_empty() else ApiClient.worn_outfit
		for entry in ApiClient.outfit_catalog:
			var key := str(entry.get("key", ""))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var swatch := ColorRect.new()
			swatch.custom_minimum_size = Vector2(28, 28)
			swatch.color = Color.html(str(entry.get("tint", "#ffffff"))) if float(entry.get("strength", 0.0)) > 0.0 else Color(0.55, 0.45, 0.35)
			swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(swatch)
			var label := PixelUI.make_label(outfit_row_text(entry, worn), 14, PixelUI.LIGHT_TEXT, true)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			if key != worn:
				var owned := ApiClient.owned_outfits.has(key)
				var btn := PixelUI.make_button("Vestir" if owned else "Comprar: %d gemas" % int(entry.get("priceGems", 0)), Vector2(190, 42), false)
				btn.name = "Outfit_%s" % key
				btn.pressed.connect(func() -> void:
					btn.disabled = true
					var answer: Dictionary
					if owned:
						answer = await ApiClient.wear_outfit(key)
					else:
						answer = await ApiClient.buy_outfit(key)
					if not is_instance_valid(result_label):
						return
					result_label.text = ("Você está com o %s." % str(entry.get("title", key))) if answer.ok else outfit_error_text(str(answer.get("code", "")))
					_self.call(_self)
				)
				row.add_child(btn)
			list.add_child(row)
	fill.call(fill)
	if ApiClient.has_active_player():
		await ApiClient.refresh_outfits()
		fill.call(fill)


## "Traje rubi: 25 gemas", "Traje rubi: seu", "Traje rubi: você está usando".
static func outfit_row_text(entry: Dictionary, worn: String) -> String:
	var key := str(entry.get("key", ""))
	var title := str(entry.get("title", key))
	if key == worn:
		return "%s: você está usando" % title
	if ApiClient.owned_outfits.has(key):
		return "%s: seu" % title
	return "%s: %d gemas" % [title, int(entry.get("priceGems", 0))]


static func outfit_error_text(code: String) -> String:
	match code:
		"NOT_ENOUGH_GEMS":
			return "Você não tem gemas suficientes para esse traje."
		"OUTFIT_OWNED":
			return "Esse traje já é seu."
		"OUTFIT_NOT_OWNED":
			return "Compre esse traje antes de vestir."
	return "Não deu para trocar de traje agora. Tente de novo em instantes."


func _open_enchantments(shell: Dictionary) -> void:
	shell["close"].call()
	var modal := _modal("Encantamentos", "Maga Selene encanta a arma ou a armadura que você veste", Vector2(560, 660))
	var body: VBoxContainer = modal["body"]
	var gems_label := PixelUI.make_label("", 15, PixelUI.GOLD, false)
	gems_label.name = "EnchantGold"
	body.add_child(gems_label)
	var hours := int(ApiClient.enchantment_rules.get("durationHours", 6))
	body.add_child(PixelUI.make_label("Cada encantamento dura %d horas, contando mesmo com o jogo fechado. Renovar soma mais %d horas, até %d no total." % [hours, hours, int(ApiClient.enchantment_rules.get("maxHours", 12))], 13, PixelUI.MUTED_TEXT, true))
	var list := VBoxContainer.new()
	list.name = "EnchantList"
	list.add_theme_constant_override("separation", 8)
	body.add_child(list)
	var result_label := PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, true)
	result_label.name = "EnchantResult"
	body.add_child(result_label)
	var fill := func(_self: Callable) -> void:
		gems_label.text = "Seu ouro: %d" % PlayerInventory.gold()
		for child in list.get_children():
			child.queue_free()
		var kinds: Dictionary = ApiClient.enchantment_rules.get("kinds", {}) if ApiClient.enchantment_rules.get("kinds") is Dictionary else {}
		if kinds.is_empty():
			list.add_child(PixelUI.make_label("Entre com sua conta para ver os encantamentos.", 14, PixelUI.MUTED_TEXT, true))
			return
		for kind in kinds:
			var rule: Dictionary = kinds[kind]
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var left := ApiClient.enchantment_seconds_left(str(kind))
			var text := "%s: %s" % [str(rule.get("title", kind)), enchantment_effect_text(rule)]
			if left > 0:
				text += " (falta %s)" % time_left_text(left)
			text += "\n" + enchantment_item_text(rule, ApiClient.enchantment_item(str(kind)) if left > 0 else "")
			var needs := enchantment_materials_text(rule)
			if not needs.is_empty():
				text += "\n" + needs
			var label := PixelUI.make_label(text, 14, PixelUI.LIGHT_TEXT, true)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			var btn := PixelUI.make_button("%s: %d ouro" % ["Renovar" if left > 0 else "Encantar", int(rule.get("cost", 0))], Vector2(190, 42), false)
			btn.name = "Enchant_%s" % kind
			btn.pressed.connect(func() -> void:
				btn.disabled = true
				var answer: Dictionary = await ApiClient.enchant(str(kind))
				if not is_instance_valid(result_label):
					return
				if answer.ok:
					result_label.text = "%s está ativo." % str(rule.get("title", kind))
				else:
					result_label.text = enchantment_error_text(str(answer.get("code", "")))
				_self.call(_self)
			)
			row.add_child(btn)
			list.add_child(row)
	fill.call(fill)


## Which item the enchantment goes on: the one worn in its slot.
static func enchantment_item_text(rule: Dictionary, enchanted: String) -> String:
	var slot := str(rule.get("slot", ""))
	var worn := PlayerInventory.equipped(slot)
	var place := "na arma" if slot == "weapon" else "na armadura"
	if worn.is_empty():
		return "Vai %s: vista uma primeiro." % place
	var worn_name := str(ItemDatabase.get_item(worn).get("name", worn))
	if not enchanted.is_empty() and enchanted != worn:
		return "Está em %s, que você não veste agora. Encantar passa para %s." % [str(ItemDatabase.get_item(enchanted).get("name", enchanted)), worn_name]
	return "Vai %s: %s." % [place, worn_name]


## "Materiais: Cristal Flamejante 3/5, Marfim Afiado 4/3", counting what is in the bag.
static func enchantment_materials_text(rule: Dictionary) -> String:
	var needs: Variant = rule.get("materials", {})
	if not (needs is Dictionary) or (needs as Dictionary).is_empty():
		return ""
	var parts: Array[String] = []
	for key in needs:
		parts.append("%s %d/%d" % [str(ItemDatabase.get_item(str(key)).get("name", key)), PlayerInventory.count_of(str(key)), int(needs[key])])
	return "Materiais: " + ", ".join(parts)


static func enchantment_error_text(code: String) -> String:
	match code:
		"NOT_ENOUGH_GOLD":
			return "Você não tem ouro suficiente para esse encantamento."
		"NO_ITEM_IN_SLOT":
			return "Vista a arma ou a armadura que vai receber o encantamento."
		"MISSING_MATERIALS":
			return "Faltam materiais. Eles caem nas caçadas de cada fase."
		"ENCHANTMENT_FULL":
			return "Esse encantamento já está com o tempo máximo."
	return "Não deu para encantar agora. Tente de novo em instantes."


# ---------------------------------------------------------------- portal
## The portal has one button per kind of trip: Caçar for the hunting
## grounds, and Desafio once stages of that kind exist.
func open_portal(mode: String = "hunt") -> void:
	var shell := _modal("Portal", "Escolha para onde ir", Vector2(560, 760))
	var body: VBoxContainer = shell["body"]
	var modes := portal_modes()
	if modes.size() > 1:
		var tabs := HBoxContainer.new()
		tabs.name = "PortalModes"
		tabs.add_theme_constant_override("separation", 6)
		body.add_child(tabs)
		for entry in modes:
			var tab := Button.new()
			tab.name = "Mode_%s" % entry["id"]
			tab.text = entry["title"]
			tab.custom_minimum_size = Vector2(120, 40)
			FantasySkin.apply_button(tab, "gold" if entry["id"] == mode else "navy", 15)
			tab.pressed.connect(func() -> void:
				shell["close"].call()
				open_portal(entry["id"])
			)
			tabs.add_child(tab)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var level := PlayerInventory.player_level()
	for stage in StageRegistry.all():
		if _stage_mode(stage) != mode:
			continue
		var available := StageRegistry.is_available(stage)
		var card := PanelContainer.new()
		card.name = "Stage_%s" % str(stage["id"])
		card.add_theme_stylebox_override("panel", FantasySkin.card_style(available))
		list.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 2)
		row.add_child(text)
		var stage_title := str(stage["title"])
		if str(stage["id"]) == ApiClient.daily_boss_stage_id():
			stage_title += " (chefe do dia)"
		text.add_child(PixelUI.make_label(stage_title, 18, PixelUI.GOLD if available else PixelUI.MUTED_TEXT, false))
		text.add_child(PixelUI.make_label(str(stage["description"]), 13, PixelUI.LIGHT_TEXT if available else PixelUI.MUTED_TEXT, false))
		var stage_id := str(stage["id"])
		var unlocked := ApiClient.danger_unlocked_for(stage_id)
		var choice := {"danger": mini(int(_danger_choice.get(stage_id, 0)), unlocked)}
		if available and unlocked > 0 and level >= int(stage.get("level", 1)):
			var danger_btn := Button.new()
			danger_btn.name = "Danger"
			danger_btn.custom_minimum_size = Vector2(0, 32)
			danger_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			danger_btn.tooltip_text = "Toque para trocar o nível de perigo"
			FantasySkin.apply_button(danger_btn, "red", 13)
			danger_btn.text = danger_label(int(choice["danger"]))
			danger_btn.pressed.connect(func() -> void:
				choice["danger"] = (int(choice["danger"]) + 1) % (unlocked + 1)
				_danger_choice[stage_id] = choice["danger"]
				danger_btn.text = danger_label(int(choice["danger"]))
			)
			text.add_child(danger_btn)
		var btn := Button.new()
		btn.name = "Go"
		btn.custom_minimum_size = Vector2(96, 44)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not available:
			btn.text = "Em breve"
			btn.disabled = true
			FantasySkin.apply_button(btn, "navy", 14)
		elif level < int(stage.get("level", 1)):
			btn.text = "Nível %d" % int(stage["level"])
			btn.disabled = true
			FantasySkin.apply_button(btn, "navy", 14)
		else:
			btn.text = "Entrar"
			FantasySkin.apply_button(btn, "green", 16)
			btn.pressed.connect(func() -> void:
				shell["close"].call()
				begin_departure(stage, int(choice["danger"]))
			)
		row.add_child(btn)


## The trips the portal offers: always Caçar, and Desafio when the stage list
## has challenge stages.
static func portal_modes() -> Array:
	var modes := [{"id": "hunt", "title": "Caçar"}]
	for stage in StageRegistry.all():
		if _stage_mode(stage) == "challenge":
			modes.append({"id": "challenge", "title": "Desafio"})
			break
	return modes


static func _stage_mode(stage: Dictionary) -> String:
	return str(stage.get("mode", "hunt"))


## The text on a stage's danger button.
func danger_label(level: int) -> String:
	if level <= 0:
		return "Perigo: normal"
	return "Perigo %d: monstros +%d%%, experiência +%d%%" % [
		level,
		roundi(float(ApiClient.danger_rules.get("monsterHealthPerLevel", 0.3)) * 100.0 * level),
		roundi(float(ApiClient.danger_rules.get("experiencePerLevel", 0.25)) * 100.0 * level),
	]


## Starts the countdown above the portal. Everyone online in town sees it.
func begin_departure(stage: Dictionary, danger: int = 0) -> void:
	if not _departure.is_empty():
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
	# Online, the server checks the level and starts the clock for this run.
	if NetworkManager.is_online() and not stage_id.is_empty():
		var reply: Dictionary = await NetworkManager.enter_stage(stage_id, danger)
		if not bool(reply.get("ok", false)):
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
	if _hud_chat == null:
		return
	var lines: Array = []
	for entry in NetworkManager.chat_log.slice(-4):
		var tag := "[Guilda] " if str(entry.get("channel", "global")) == "guild" else ""
		lines.append("%s%s: %s" % [tag, entry["name"], entry["text"]])
	_hud_chat.text = "\n".join(lines)
	_hud_chat.visible = not lines.is_empty()


func _notice(message: String) -> void:
	var layer := get_node_or_null("TownHud")
	PixelUI.show_toast(layer if layer != null else self, message, PixelUI.GOLD)


func _on_raid_reward(gold: int, gems: int) -> void:
	var text := "Pela invasão: %d de ouro" % gold
	if gems > 0:
		text += " e %d gemas" % gems
	_notice(text)


func _toast(message: String) -> void:
	var layer := get_node_or_null("TownHud")
	PixelUI.show_toast(layer if layer != null else self, message, PixelUI.RED)


# ---------------------------------------------------------------- chat
const CHAT_CHANNELS := [["global", "Global"], ["guild", "Guilda"]]


func _open_chat(channel: String = "global") -> void:
	var shell := _modal("Chat", "", Vector2(520, 720))
	var body: VBoxContainer = shell["body"]
	var tabs := HBoxContainer.new()
	tabs.name = "ChatTabs"
	tabs.add_theme_constant_override("separation", 6)
	body.add_child(tabs)
	for entry in CHAT_CHANNELS:
		var tab := Button.new()
		tab.name = "Tab_%s" % entry[0]
		tab.text = entry[1]
		tab.custom_minimum_size = Vector2(120, 40)
		FantasySkin.apply_button(tab, "gold" if entry[0] == channel else "navy", 15)
		tab.pressed.connect(func() -> void:
			if entry[0] == channel:
				return
			shell["close"].call()
			_open_chat(entry[0])
		)
		tabs.add_child(tab)

	var info := PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, false)
	info.name = "ChatInfo"
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(info)
	if channel == "guild":
		var manage := PixelUI.make_button("Ver guildas e membros", Vector2(0, 40), false)
		manage.name = "GuildManageButton"
		manage.pressed.connect(func() -> void:
			shell["close"].call()
			open_guild()
		)
		body.add_child(manage)
	var history := PixelUI.make_label("", 14, PixelUI.LIGHT_TEXT, false)
	history.name = "ChatHistory"
	history.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	history.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(history)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	body.add_child(row)
	var input := LineEdit.new()
	input.name = "ChatInput"
	input.max_length = 120
	input.custom_minimum_size = Vector2(0, 44)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(input)
	var send_btn := PixelUI.make_button("Enviar", Vector2(96, 44), true)
	send_btn.name = "SendButton"
	row.add_child(send_btn)

	var refresh := func(_a = null, _b = null, _c = null) -> void:
		if not is_instance_valid(history):
			return
		var lines: Array = []
		for entry in NetworkManager.chat_lines(channel).slice(-12):
			lines.append("%s: %s" % [entry["name"], entry["text"]])
		var can_send := NetworkManager.is_online() and (channel == "global" or not NetworkManager.guild_name.is_empty())
		if not NetworkManager.is_online():
			info.text = "Reconectando ao mundo..." if ApiClient.has_active_player() else "Entre com sua conta para conversar."
		elif channel == "guild":
			info.text = "Guilda %s: só os membros online veem." % NetworkManager.guild_name if not NetworkManager.guild_name.is_empty() else "Você ainda não está numa guilda."
		else:
			info.text = "%d na cidade veem o que você escreve." % (NetworkManager.player_count())
		history.text = "\n".join(lines) if not lines.is_empty() else "Ninguém falou ainda."
		input.editable = can_send
		send_btn.disabled = not can_send
		input.placeholder_text = "Escreva para a guilda" if channel == "guild" else "Escreva para a cidade"
	refresh.call()
	for sig in [NetworkManager.chat_received, NetworkManager.guild_changed, NetworkManager.status_changed, NetworkManager.players_changed]:
		sig.connect(refresh)
	shell["layer"].tree_exiting.connect(func() -> void:
		for sig in [NetworkManager.chat_received, NetworkManager.guild_changed, NetworkManager.status_changed, NetworkManager.players_changed]:
			if sig.is_connected(refresh):
				sig.disconnect(refresh)
	)
	var send := func(_text: String = "") -> void:
		if input.text.strip_edges().is_empty() or send_btn.disabled:
			return
		NetworkManager.send_chat(input.text, channel)
		input.text = ""
	input.text_submitted.connect(send)
	send_btn.pressed.connect(send)


# ---------------------------------------------------------------- other players
func _sync_remote_nodes() -> void:
	for id in _remote_nodes.keys():
		if not NetworkManager.remote_players.has(id):
			_remote_nodes[id].queue_free()
			_remote_nodes.erase(id)
	for id in NetworkManager.remote_players.keys():
		if _remote_nodes.has(id):
			continue
		var state: Dictionary = NetworkManager.remote_players[id]
		var avatar := Node2D.new()
		avatar.name = "Remote_%d" % int(id)
		avatar.position = state["pos"]
		avatar.add_child(_shadow(10.0))
		var sprite := AnimatedSprite2D.new()
		sprite.name = "Sprite"
		var frames_path := VOCATION_FRAMES % str(state["vocation"])
		if not ResourceLoader.exists(frames_path):
			frames_path = VOCATION_FRAMES % "knight"
		sprite.sprite_frames = load(frames_path)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.offset = Vector2(0, -14)
		sprite.play("idledown")
		Outfits.apply(sprite, ApiClient.outfit_catalog, str(state.get("outfit", "")))
		avatar.add_child(sprite)
		avatar.add_child(_name_tag(str(state["name"]), VOCATION_COLORS.get(str(state["vocation"]), Color.WHITE), -50))
		add_child(avatar)
		_remote_nodes[id] = avatar
	_refresh_hud()


## Puts the outfits on again: this character's and everyone else's in town.
func apply_outfits() -> void:
	if player != null and is_instance_valid(player):
		Outfits.apply(player.get_node_or_null("%PlayerTexture") as CanvasItem, ApiClient.outfit_catalog, ApiClient.worn_outfit)
	for id in _remote_nodes.keys():
		var state: Dictionary = NetworkManager.remote_players.get(id, {})
		Outfits.apply(_remote_nodes[id].get_node_or_null("Sprite") as CanvasItem, ApiClient.outfit_catalog, str(state.get("outfit", "")))


func _on_outfit_changed(player_id: int, outfit: String) -> void:
	if ApiClient.has_active_player() and player_id == int(ApiClient.active_player.id):
		ApiClient.worn_outfit = "" if outfit == Outfits.DEFAULT else outfit
	apply_outfits()


func _update_remote_nodes(delta: float) -> void:
	for id in _remote_nodes.keys():
		if not NetworkManager.remote_players.has(id):
			continue
		var target: Vector2 = NetworkManager.remote_players[id]["pos"]
		var node: Node2D = _remote_nodes[id]
		node.position = node.position.lerp(target, clampf(delta * 10.0, 0.0, 1.0))
		var anim := str(NetworkManager.remote_players[id].get("anim", ""))
		var sprite := node.get_node_or_null("Sprite") as AnimatedSprite2D
		if sprite != null and not anim.is_empty() and sprite.sprite_frames.has_animation(anim) and sprite.animation != anim:
			sprite.play(anim)
