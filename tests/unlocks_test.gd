extends SceneTree
## Each window says from which level on it opens and offers its buttons only then.

const TOWN := "res://world/town/hub_world.tscn"

var _failures: Array[String] = []
## Loaded once the game is up: it needs the autoloads.
var _names: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		print("FAIL: " + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await process_frame
	_names = load("res://autoload/api/unlocks_api.gd")
	var api: Node = root.get_node("ApiClient")
	var save: Node = root.get_node("SaveManager")
	var hero: String = root.get_node("PlayerInventory").vocation_id()
	var level := func(value: int) -> void:
		save.set_class_stat(hero, "level", value)
	var had: Variant = save.get_class_stat(hero, "level", 1)
	_check(change_scene_to_file(TOWN) == OK, "town opens")
	await _frames(6)

	level.call(9)
	_check(api.unlocks.locked_text(_names.MARKET) == "Comprar e vender no mercado abre no nível 10.", "says the level: %s" % api.unlocks.locked_text(_names.MARKET))
	level.call(10)
	_check(api.unlocks.locked_text(_names.MARKET).is_empty() and api.unlocks.is_unlocked(_names.DUEL), "level 10 opens the market and duels")
	api.unlocks.apply({"market": 12})
	_check(not api.unlocks.is_unlocked(_names.MARKET) and api.unlocks.is_unlocked(_names.DUEL), "the server's level is the one that counts")
	api.unlocks.apply({"market": 10})
	api.unlocks.apply(null)
	_check(api.unlocks.level_for(_names.MARKET) == 10, "an older server changes nothing")

	level.call(1)
	await _check_windows(current_scene, false)
	level.call(30)
	await _check_windows(current_scene, true)
	level.call(int(had))
	if _failures.is_empty():
		print("UNLOCKS_TEST_PASSED")
		quit(0)
	else:
		quit(1)


## Opens each window anew and looks for what the level opens.
func _check_windows(town: Node, open: bool) -> void:
	var inventory: Node = root.get_node("PlayerInventory")
	var saved_bag: Array = inventory.bag.duplicate(true)
	inventory.bag = [{"id": "potion_health", "qty": 1}]
	town.windows.market.open_market("sell")
	await _frames(3)
	_check((_last("MarketSellItem_potion_health") != null) == open, "market, open: %s" % open)
	inventory.bag = saved_bag
	await _close(town)

	town.windows.guild.open_guild()
	await _frames(3)
	town.windows.guild.show_guild_view({"rules": {}, "guild": null, "pendingRequest": null})
	await _frames(2)
	_check((_last("GuildCreate") != null) == open, "founding a guild, open: %s" % open)
	town.windows.guild.show_guild_results(_last("GuildResults"), [{"id": 4, "name": "Lobos", "members": 2}])
	await _frames(2)
	_check((_last("GuildAsk_4") != null) == open, "asking to join, open: %s" % open)
	await _close(town)

	town.windows.duels.open_duels()
	await _frames(2)
	_check((_last("LookForOpponent") as Button).disabled != open, "looking for an opponent, open: %s" % open)
	await _close(town)

	town.windows.portal.open_portal()
	await _frames(3)
	var offline := _last("GoOffline") as Button
	_check(offline.disabled != open and offline.text == ("Caçar offline" if open else "Offline: nível 30"), "offline hunt: %s" % offline.text)
	await _close(town)


func _last(node_name: String) -> Node:
	return root.find_child(node_name, true, false)


## Closes what is over the town, so the next look finds only the new window.
func _close(town: Node) -> void:
	for layer in town.find_children("Modal_*", "CanvasLayer", false, false):
		layer.queue_free()
	await _frames(2)
