extends SceneTree
## The bestiary: kills of a hunt are counted by monster, the steps pay, the
## bonus goes into the blows and the window shows what is waiting first.
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/bestiary_test.gd

const STEPS := [
	{"kills": 100, "damagePercent": 1, "gems": 1}, {"kills": 500, "damagePercent": 3, "gems": 3},
	{"kills": 2000, "damagePercent": 5, "gems": 6}]

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: " + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _monster(key: String, kills: int, claimed: int) -> Dictionary:
	return {"key": key, "name": key.capitalize(), "level": 1, "kills": kills, "claimed": claimed, "gold": [50, 150, 400]}


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	var status := {"steps": STEPS, "monsters": [
		_monster("mummy", 0, 0), _monster("skeleton", 600, 1), _monster("orc", 2000, 3), _monster("bat", 99, 0)]}
	api.town.apply({"bestiary": status})
	_check(api.bestiary.damage_percent("skeleton") == 3 and api.bestiary.damage_percent("bat") == 0, "bonus of the step reached")
	_check(api.bestiary.waiting("skeleton") == {"gold": 150, "gems": 3}, "only the step not paid yet: %s" % api.bestiary.waiting("skeleton"))
	_check(not api.bestiary.has_prize("orc") and not api.bestiary.has_prize("nobody"), "nothing more to pay")

	await _check_hunt()
	api.bestiary.apply(status)
	await _check_window(api)
	if _failures == 0:
		print("BESTIARY_TEST_PASSED")
	quit(mini(_failures, 1))


func _check_hunt() -> void:
	change_scene_to_file("res://world/stages/mina_abandonada.tscn")
	await create_timer(1.0).timeout
	current_scene.get_node("%Player").get_node("Abilities").process_mode = Node.PROCESS_MODE_DISABLED
	current_scene.get_node("EnemyManager").process_mode = Node.PROCESS_MODE_DISABLED
	for enemy in get_nodes_in_group("enemy"):
		enemy.free()
	var statistics: Node = get_first_node_in_group("hunt_statistics")
	statistics.fallen.clear()
	var orc: Node2D = load("res://entities/enemies/scenes/orc/orc_enemy.tscn").instantiate()
	current_scene.get_node("%Player").get_parent().add_child(orc)
	var health: Node = orc.get_node("HealthComponent")
	_check(is_equal_approx(health.weakness, 1.05), "5%% more damage against orcs, got %s" % health.weakness)
	var plain: float = health.resist(100.0, -1)
	_check(is_equal_approx(plain, 105.0), "the blow is stronger, got %s" % plain)
	health.damage(100000.0)
	await _frames(3)
	_check(statistics.fallen == {"orc": 1}, "counted by the monster's id: %s" % statistics.fallen)


func _check_window(api: Node) -> void:
	change_scene_to_file("res://world/town/hub_world.tscn")
	await _frames(6)
	var window: RefCounted = current_scene.windows.bestiary
	window.open_bestiary()
	await _frames(3)
	var names: Array = window._list.tiles.get_children().map(func(card: Node) -> String: return str(card.name))
	_check(names == ["Monster_skeleton", "Monster_orc", "Monster_bat", "Monster_mummy"], "prizes first, then the most hunted: %s" % [names])
	var button := window._list.find_child("Claim_skeleton", true, false) as Button
	_check(button != null and window._list.find_child("Claim_orc", true, false) == null, "only who has a prize has the button")
	button.pressed.emit()
	await _frames(3)
	_check(window._list.find_child("Claim_skeleton", true, false) != null and api.bestiary.has_prize("skeleton"), "offline nothing is paid")
	window._show_tab("bosses")
	await _frames(2)
	_check(window._list.tiles.get_child_count() > 10 and str(window._list.tiles.get_child(0).name).begins_with("Boss_"), "the bosses are in their tab")
