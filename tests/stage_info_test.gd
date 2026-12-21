extends SceneTree
## Checks the portal's stage pictures and the window with each stage's
## monsters, boss and possible drops.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/stage_info_test.gd
## Prints "STAGE_INFO_TEST_PASSED" and exits 0 on success.

const INFO := {
	"huntSeconds": 300, "experiencePerKill": 0.45, "goldPerKill": 1, "clearGems": 5, "firstClearGems": 20,
	"loot": {
		"monsters": {"items": [{"id": "potion_health", "chance": 0.75}, {"id": "espada_basica", "chance": 0.25}], "killsPerDropMin": 12, "killsPerDropMax": 36, "maxDrops": 6},
		"boss": {"items": [{"id": "botas_basicas", "chance": 1.0}], "count": 2, "materials": ["totem_de_lama"], "materialMin": 1, "materialMax": 2},
	},
}

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://world/town/hub_world.tscn")
	for i in 6:
		await process_frame
	_check_every_stage()
	await _check_window(current_scene)
	for failure in _failures:
		printerr("STAGE_INFO_TEST_FAILED: ", failure)
	if _failures.is_empty():
		print("STAGE_INFO_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


## What the window shows must be what the stage scene really spawns.
func _check_every_stage() -> void:
	var registry: GDScript = load("res://world/stages/stage_registry.gd")
	var creatures: GDScript = load("res://entities/enemies/stage_creatures/stage_creatures.gd")
	for stage in registry.all():
		var id := str(stage["id"])
		_check(registry.preview(id) != null, "%s has no picture" % id)
		var monsters: Array = creatures.monsters(id)
		_check(monsters.size() >= 5, "%s lists %d monsters" % [id, monsters.size()])
		for monster in monsters:
			_check(monster["picture"] != null and monster["health"] > 0, "%s: %s has no picture or life" % [id, monster["name"]])
		var scene: Node = load(str(stage["scene"])).instantiate()
		var manager := scene.get_node("EnemyManager")
		_check(load("res://entities/bosses/boss_registry.gd").for_stage(stage) == manager.data_boss, "%s shows another boss" % id)
		_check((manager.stage_profile != null) == creatures.has_profile(id), "%s shows other monsters" % id)
		if manager.stage_profile != null:
			_check(manager.stage_profile.enemy_profile_ids.size() == monsters.size(), "%s misses a monster" % id)
		scene.free()


func _check_window(town: Node) -> void:
	town.windows.portal.open_portal()
	await process_frame
	var card := town.find_child("Stage_dark_forest", true, false)
	var info_button := card.find_child("Info", true, false) as Button if card != null else null
	_check(info_button != null, "the stage card has no Informações button")
	if info_button == null:
		return
	# Nobody answers here: the window says so and still lists the creatures.
	info_button.pressed.emit()
	for i in 200:
		await process_frame
		if town.find_child("Monsters", true, false) != null:
			break
	var opened := town.find_child("StageInfo", true, false)
	_check(opened != null and opened.find_child("Monsters", true, false) != null, "without a server the monsters should show")

	var list := VBoxContainer.new()
	town.add_child(list)
	town.windows.stage_info.fill(list, {"id": "dark_forest", "title": "Floresta Sombria"}, INFO)
	_check(list.find_child("Monsters", true, false).get_child_count() == 5, "the forest has 5 monsters")
	_check(list.find_child("Boss", true, false).get_child_count() == 1, "the forest has a boss")
	var loot := list.find_child("MonsterLoot", true, false)
	_check(loot.get_child_count() == 2, "monsters can drop 2 items")
	_check(list.find_child("BossLoot", true, false).get_child_count() == 2, "the boss leaves an item and a material")
	(list.find_child("Item_potion_health", true, false) as Button).pressed.emit()
	_check("75,0% de cada item" in town.windows.stage_info._hint.text, "touching an item shows its odds, got %s" % town.windows.stage_info._hint.text)


func _check(ok: bool, text: String) -> void:
	if not ok:
		_failures.append(text)
