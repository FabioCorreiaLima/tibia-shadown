extends SceneTree
## The town's top panel, its timers, how other players are drawn and the talk
## key while a window is open.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/town_hud_test.gd
## Prints "TOWN_HUD_TEST_PASSED" and exits 0 on success.

const TOWN := "res://world/town/hub_world.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		printerr("TOWN_HUD_TEST_FAILED: ", label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	api.wallet.gems = 7
	api.daily.apply_creature({"day": "2026-12-21", "creature": {"name": "Lobo", "family": "wolf", "experienceMultiplier": 2}})
	_check(change_scene_to_file(TOWN) == OK, "town opens")
	await _frames(6)
	var town := current_scene
	_check_panel(town)
	_check_hiding(town)
	_check_timers(town)
	await _check_remote_players(town)
	await _check_talk_key(town)
	if _failures.is_empty():
		print("TOWN_HUD_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


func _check_panel(town: Node) -> void:
	var hud := town.get_node("TownHud") as CanvasLayer
	_check(hud.layer == 3, "the HUD stays on layer 3, got %d" % hud.layer)
	var texts := ""
	for label in hud.find_children("*", "Label", true, false):
		texts += (label as Label).text + "\n"
	_check(texts.contains("  •  Nível "), "the panel shows name, vocation and level")
	_check(texts.contains("Desconectado"), "without a connection the panel says so")
	_check((hud.find_child("GemsLabel", true, false) as Label).text == "7", "gems already known show at once")
	_check(texts.contains("Criatura do dia: Lobo, experiência x2"), "the creature already known shows at once")


## The arrow folds the data at the top away, keeps the buttons, and brings it back.
func _check_hiding(town: Node) -> void:
	var arrow := town.find_child("DataToggle", true, false) as Button
	var data := town.find_child("PlayerLabel", true, false) as Control
	var menu := town.find_child("MenuButton", true, false) as Control
	_check(data.is_visible_in_tree(), "the data shows at first")
	var phone := Vector2(432, 960)
	var room: float = phone.x - load("res://ui/scripts/safe_area_container.gd").taken_by_margins(phone).x
	var row := arrow.get_parent_control().get_combined_minimum_size().x
	_check(row <= room, "the buttons and the arrow fit a phone standing up: %d of %d" % [row, room])
	arrow.pressed.emit()
	_check(not data.is_visible_in_tree() and menu.is_visible_in_tree(), "one tap hides the data, not the buttons")
	_check(root.get_node("GameSettings").is_town_data_hidden(), "the choice is kept")
	arrow.pressed.emit()
	_check(data.is_visible_in_tree(), "another tap brings it back")


func _check_timers(town: Node) -> void:
	var events := town.find_child("EventRefreshTimer", true, false) as Timer
	_check(events != null and events.timeout.get_connections().size() > 0, "the event timer does something")
	var idle := town.find_child("IdleTrainingTimer", true, false) as Timer
	_check(idle != null and idle.timeout.get_connections().size() > 0, "the idle training text is counted on")


func _check_remote_players(town: Node) -> void:
	var net: Node = root.get_node("NetworkManager")
	net.room.players[88] = {"pos": Vector2(300, 300), "name": "Bia", "vocation": "druid", "anim": ""}
	net.room.players_changed.emit()
	await _frames(1)
	var avatar := town.find_child("Remote_88", true, false)
	_check(avatar != null, "another player shows up")
	if avatar != null:
		_check((avatar.get_parent() as CanvasItem).y_sort_enabled, "other players are sorted by height on screen")
	net.room.players.erase(88)
	net.room.players_changed.emit()
	await _frames(2)
	_check(town.find_child("Remote_88", true, false) == null, "a player who left goes away")


## Opening the shop closes the talk: the talk key must stay off for the shop.
func _check_talk_key(town: Node) -> void:
	town.player.global_position = (town.get_node("NPCs/NPC_smith") as Node2D).global_position + Vector2(0, 20)
	await _frames(3)
	town.open_npc("smith")
	await _frames(2)
	(town.find_child("TradeButton", true, false) as Button).pressed.emit()
	await _frames(3)
	var before := town.get_child_count()
	_press_talk_key()
	await _frames(2)
	_check(town.get_child_count() == before, "the talk key does nothing while the shop is open")
	for child in town.get_children():
		if child.get("merchant") == "smith":
			child.queue_free()
	await _frames(2)
	_press_talk_key()
	await _frames(2)
	_check(town.find_child("TradeButton", true, false) != null, "the talk key works again after the shop closes")


func _press_talk_key() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.pressed = true
	root.push_input(event)
