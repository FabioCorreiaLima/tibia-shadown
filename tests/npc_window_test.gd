extends SceneTree
## Every option of every townsperson opens its window and closes the talk.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/npc_window_test.gd
## Prints "NPC_WINDOW_TEST_PASSED" and exits 0 on success.

const TOWN := "res://world/town/hub_world.tscn"
## Button -> title of the window it opens.
const WINDOWS := {
	"PlayerMarketButton": "Mercado dos jogadores", "ForgeButton": "Forja", "EnchantButton": "Encantamentos",
	"BankButton": "Banco", "ChestsButton": "Baús", "RouletteButton": "Roleta da sorte", "RankingButton": "Classificação", "DuelsButton": "Duelos ranqueados",
	"LoyaltyButton": "Fidelidade", "QuestsButton": "Missões", "BestiaryButton": "Bestiário", "GemExchangeButton": "Troca de gemas", "CatalogButton": "Catálogo de itens", "OutfitsButton": "Trajes", "PortalButton": "Portal",
}
## Buttons that open a full screen instead.
const SCREENS := ["TradeButton", "MissionsButton"]
## Buttons that keep the talk open.
const STAY := ["DailyButton", "LoreButton"]

var _failures: Array[String] = []
var _seen: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		printerr("NPC_WINDOW_TEST_FAILED: ", label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	_check(change_scene_to_file(TOWN) == OK, "town opens")
	await _frames(6)
	var town := current_scene
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/town/data/hub_layout.json"))
	for npc in layout["npcs"]:
		await _check_npc(town, str(npc["id"]), str(npc["name"]))
	for button_name in WINDOWS.keys() + SCREENS + STAY:
		_check(_seen.has(button_name), "somebody offers %s" % button_name)
	if _failures.is_empty():
		print("NPC_WINDOW_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


func _check_npc(town: Node, npc_id: String, npc_name: String) -> void:
	var names: Array[String] = []
	var before := town.get_children()
	town.open_npc(npc_id)
	for button_name in WINDOWS.keys() + SCREENS + STAY:
		if _button(town, button_name) != null:
			names.append(button_name)
	_check(not names.is_empty(), "%s offers something" % npc_id)
	await _close_new(town, before)
	for button_name in names:
		_seen[button_name] = true
		town.open_npc(npc_id)
		await _frames(1)
		_button(town, button_name).pressed.emit()
		await _frames(2)
		var talk_open := town.has_node("Modal_" + npc_name.validate_node_name())
		_check(talk_open == (button_name in STAY), "%s: %s leaves the talk %s" % [npc_id, button_name, "open" if talk_open else "closed"])
		if WINDOWS.has(button_name):
			_check(town.has_node("Modal_" + str(WINDOWS[button_name]).validate_node_name()), "%s: %s opens %s" % [npc_id, button_name, WINDOWS[button_name]])
		elif button_name in SCREENS:
			_check(town.get_children().any(func(n: Node) -> bool: return n.has_signal("back_pressed")), "%s: %s opens a screen" % [npc_id, button_name])
		await _close_new(town, before)


func _button(town: Node, button_name: String) -> Button:
	return town.find_child(button_name, true, false) as Button


func _close_new(town: Node, before: Array[Node]) -> void:
	for child in town.get_children():
		if not before.has(child):
			child.queue_free()
	await _frames(2)
	_check(town.desk._open_windows == 0, "no window counts as open after all are closed")
