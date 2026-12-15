extends Node2D
## The town everyone meets in after picking a character: NPCs for the market,
## the smith, the bank and missions, and a portal to every hunting ground.
## When NetworkManager is in a room, other players walk around here too.

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")
const LAYOUT_PATH := "res://data/world/hub_layout.json"
const MAP_TEXTURE := preload("res://assets/world/hub_map.png")
const PORTAL_TEXTURE := preload("res://assets/world/portal.png")
const PLAYER_SCENE := preload("res://scenes/game_object/player/player.tscn")
const SHOP_SCREEN := preload("res://scenes/ui/shop_screen.tscn")
const INVENTORY_SCREEN := preload("res://scenes/ui/inventory_screen.tscn")
const MISSIONS_SCREEN := preload("res://scenes/ui/missions_screen.tscn")
const MAIN_MENU := "res://scenes/ui/MainHubScreen.tscn"
const TALK_DISTANCE := 62.0
const VOCATION_FRAMES := "res://resources/characters/%s.tres"
const NPC_FRAMES := "res://assets/world/npcs/%s.tres"
const VOCATION_COLORS := {
	"knight": Color("#E9C46A"), "paladin": Color("#8EE08A"),
	"sorcerer": Color("#F07A6A"), "druid": Color("#8FD3F0"),
}

var player: Node2D
var _layout: Dictionary = {}
var _npcs: Array = []           # {data, node}
var _portal: Node2D
var _nearby: Dictionary = {}    # what the player can talk to now
var _talk_button: Button
var _hud_status: Label
var _hud_gold: Label
var _remote_nodes: Dictionary = {}
var _send_timer := 0.0
var _modal_open := false


func _ready() -> void:
	_layout = _load_layout()
	_build_map()
	_build_npcs()
	_build_portal()
	_spawn_player()
	_build_hud()
	NetworkManager.local_name = _player_name()
	NetworkManager.local_vocation = PlayerInventory.vocation_id()
	NetworkManager.status_changed.connect(_on_net_status)
	NetworkManager.players_changed.connect(_sync_remote_nodes)
	PlayerInventory.changed.connect(_refresh_hud)
	tree_exiting.connect(func() -> void:
		if PlayerInventory.changed.is_connected(_refresh_hud):
			PlayerInventory.changed.disconnect(_refresh_hud)
	)
	_refresh_hud()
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
	_hud_gold = PixelUI.make_label("", 16, PixelUI.GOLD, false)
	_hud_gold.autowrap_mode = TextServer.AUTOWRAP_OFF
	top_row.add_child(_hud_gold)

	var buttons := HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 6)
	column.add_child(buttons)
	for entry in [["Mochila", "BagButton", _open_inventory, "gold"], ["Online", "OnlineButton", _open_online, "navy"], ["Menu", "MenuButton", _go_menu, "red"]]:
		var btn := Button.new()
		btn.text = entry[0]
		btn.name = entry[1]
		btn.custom_minimum_size = Vector2(96, 40)
		FantasySkin.apply_button(btn, entry[3], 15)
		btn.pressed.connect(entry[2])
		buttons.add_child(btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)

	_talk_button = Button.new()
	_talk_button.name = "TalkButton"
	_talk_button.custom_minimum_size = Vector2(0, 52)
	_talk_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	FantasySkin.apply_button(_talk_button, "green", 18)
	_talk_button.pressed.connect(_interact)
	_talk_button.visible = false
	column.add_child(_talk_button)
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
		_hud_status.text = "Online: %s  ·  %d na cidade" % [text, NetworkManager.player_count()]
	else:
		_hud_status.text = "Modo solo  ·  Online para jogar junto"


# ---------------------------------------------------------------- per frame
func _process(delta: float) -> void:
	if player == null:
		return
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
	var best_dist := TALK_DISTANCE
	for entry in _npcs:
		var dist := player.global_position.distance_to(entry["node"].global_position)
		if dist < best_dist:
			best_dist = dist
			best = {"kind": "npc", "data": entry["data"]}
	if _portal != null and player.global_position.distance_to(_portal.global_position) < TALK_DISTANCE + 10.0:
		best = {"kind": "portal"}
	if best.hash() == _nearby.hash():
		return
	_nearby = best
	if _nearby.is_empty():
		_talk_button.visible = false
	elif _nearby["kind"] == "portal":
		_talk_button.text = "  Entrar no portal  "
		_talk_button.visible = true
	else:
		_talk_button.text = "  Falar com %s  " % str(_nearby["data"]["name"])
		_talk_button.visible = true


# ---------------------------------------------------------------- talking
func _interact() -> void:
	if _nearby.is_empty():
		return
	if _nearby["kind"] == "portal":
		open_portal()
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
	face.texture = load("res://assets/world/npc_%s.png" % npc_id)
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
		"bank":
			options.append(["Abrir o banco", "BankButton", _open_bank.bind(shell)])
		"quests":
			var daily_text := "Pegar recompensa do dia (%d ouro)" % PlayerInventory.DAILY_REWARD
			options.append([daily_text, "DailyButton", _claim_daily.bind(shell)])
			options.append(["Ver missões", "MissionsButton", _open_missions.bind(shell)])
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


func _open_missions(shell: Dictionary) -> void:
	shell["close"].call()
	_open_screen(MISSIONS_SCREEN)


func _claim_daily(shell: Dictionary) -> void:
	var gained := PlayerInventory.claim_daily()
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


# ---------------------------------------------------------------- portal
func open_portal() -> void:
	var shell := _modal("Portal", "Escolha para onde ir", Vector2(560, 760))
	var body: VBoxContainer = shell["body"]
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
		text.add_child(PixelUI.make_label(str(stage["title"]), 18, PixelUI.GOLD if available else PixelUI.MUTED_TEXT, false))
		text.add_child(PixelUI.make_label(str(stage["description"]), 13, PixelUI.LIGHT_TEXT if available else PixelUI.MUTED_TEXT, false))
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
			btn.pressed.connect(_enter_stage.bind(str(stage["scene"])))
		row.add_child(btn)


func _enter_stage(scene_path: String) -> void:
	ScreenTransition.transition_to_scene(scene_path)


# ---------------------------------------------------------------- online
func _open_online() -> void:
	var shell := _modal("Jogar online", "", Vector2(520, 700))
	var body: VBoxContainer = shell["body"]
	var status := PixelUI.make_label(NetworkManager.status_text(), 16, PixelUI.GOLD, true)
	status.name = "NetStatus"
	body.add_child(status)
	var on_status := func(text: String) -> void:
		if is_instance_valid(status):
			status.text = text
	NetworkManager.status_changed.connect(on_status)
	shell["layer"].tree_exiting.connect(func() -> void:
		if NetworkManager.status_changed.is_connected(on_status):
			NetworkManager.status_changed.disconnect(on_status)
	)
	body.add_child(WorldUI.card("Uma pessoa cria a sala e as outras entram pelo endereço dela. Funciona na mesma rede Wi-Fi ou com um IP aberto na internet. Ainda não existe um servidor central.", PixelUI.MUTED_TEXT, 13))

	var address := LineEdit.new()
	address.name = "Address"
	address.placeholder_text = "Endereço da sala, ex.: 192.168.0.10"
	address.text = "127.0.0.1"
	address.custom_minimum_size = Vector2(0, 44)
	body.add_child(address)
	var port := LineEdit.new()
	port.name = "Port"
	port.text = str(NetworkManager.DEFAULT_PORT)
	port.custom_minimum_size = Vector2(0, 44)
	body.add_child(port)

	var host_btn := PixelUI.make_button("Criar sala", Vector2(0, 46), true)
	host_btn.name = "HostButton"
	host_btn.pressed.connect(func() -> void:
		var err := NetworkManager.host(port.text.to_int() if port.text.is_valid_int() else NetworkManager.DEFAULT_PORT)
		if not err.is_empty():
			PixelUI.show_toast(shell["layer"], err, PixelUI.RED)
		_refresh_hud()
	)
	body.add_child(host_btn)
	var join_btn := PixelUI.make_button("Entrar na sala", Vector2(0, 46), true)
	join_btn.name = "JoinButton"
	join_btn.pressed.connect(func() -> void:
		var err := NetworkManager.join(address.text, port.text.to_int() if port.text.is_valid_int() else NetworkManager.DEFAULT_PORT)
		if not err.is_empty():
			PixelUI.show_toast(shell["layer"], err, PixelUI.RED)
		_refresh_hud()
	)
	body.add_child(join_btn)
	var leave_btn := PixelUI.make_button("Sair da sala", Vector2(0, 44))
	leave_btn.name = "LeaveButton"
	leave_btn.pressed.connect(func() -> void:
		NetworkManager.leave()
		_refresh_hud()
	)
	body.add_child(leave_btn)


func _go_menu() -> void:
	ScreenTransition.transition_to_scene(MAIN_MENU)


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
		avatar.add_child(sprite)
		avatar.add_child(_name_tag(str(state["name"]), VOCATION_COLORS.get(str(state["vocation"]), Color.WHITE), -50))
		add_child(avatar)
		_remote_nodes[id] = avatar
	_refresh_hud()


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
