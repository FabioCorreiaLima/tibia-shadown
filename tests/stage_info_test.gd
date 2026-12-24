extends SceneTree
## Checks the portal's stage pictures and the window with each stage's
## monsters, boss and possible drops.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/stage_info_test.gd
## Prints "STAGE_INFO_TEST_PASSED" and exits 0 on success.

const INFO := {
	"huntSeconds": 300, "experiencePerKill": 0.45, "goldPerKill": 1, "clearGems": 5, "firstClearGems": 20,
	"loot": {
		"monsters": {"creatures": [
			{"key": "poisonslime", "name": "Slime Venenoso", "items": [{"id": "potion_health", "chance": 0.75}, {"id": "potion_antidote", "chance": 0.25}]},
			{"key": "skeleton", "name": "Esqueleto", "items": [{"id": "espada_basica", "chance": 1.0}]}],
			"killsPerDropMin": 12, "killsPerDropMax": 36, "maxDrops": 6},
		"boss": {"items": [{"id": "botas_basicas", "chance": 1.0}], "count": 2, "materials": ["totem_de_lama"], "materialMin": 1, "materialMax": 2, "key": {"id": "chave_de_bronze", "chance": 0.3}},
	},
}

## More than this and a stage is a salad, not a place.
const MOST_KINDS := 6

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Nobody listens on this port, so the game finds no server.
	root.get_node("ApiClient").base_url = "http://127.0.0.1:9"
	change_scene_to_file("res://world/town/hub_world.tscn")
	for i in 6:
		await process_frame
	_check_every_stage()
	_check_monster_ids()
	await _check_window(current_scene)
	for failure in _failures:
		printerr("STAGE_INFO_TEST_FAILED: ", failure)
	if _failures.is_empty():
		print("STAGE_INFO_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


## A monster met in a stage is known by the same id the server's lists use.
func _check_monster_ids() -> void:
	var creatures: GDScript = load("res://entities/enemies/stage_creatures/stage_creatures.gd")
	for entry in creatures.CLASSIC:
		var enemy: Node = load(entry["scene"]).instantiate()
		_check(creatures.id_of(enemy) == entry["id"], "%s has id '%s'" % [entry["name"], creatures.id_of(enemy)])
		enemy.free()
	var skeleton: Node = load("res://entities/enemies/scenes/animated_enemy.tscn").instantiate()
	var entry: Dictionary = creatures.roster_by_id()["skeleton"]
	skeleton.configure_imported_profile(entry, creatures.frames_for("skeleton"), StageBalance.new(1, [entry] as Array[Dictionary]))
	_check(creatures.id_of(skeleton) == "skeleton", "the skeleton has id '%s'" % creatures.id_of(skeleton))
	skeleton.free()


## What the window shows must be what the stage scene really spawns.
func _check_every_stage() -> void:
	var registry: GDScript = load("res://world/stages/stage_registry.gd")
	var creatures: GDScript = load("res://entities/enemies/stage_creatures/stage_creatures.gd")
	for stage in registry.all():
		var id := str(stage["id"])
		_check(registry.preview(id) != null, "%s has no picture" % id)
		var monsters: Array = creatures.monsters(id)
		_check(monsters.size() >= 5 and monsters.size() <= MOST_KINDS, "%s lists %d monsters" % [id, monsters.size()])
		for monster in monsters:
			_check(monster["picture"] != null and monster["health"] > 0, "%s: %s has no picture or life" % [id, monster["name"]])
		var scene: Node = load(str(stage["scene"])).instantiate()
		var manager := scene.get_node("EnemyManager")
		_check(load("res://entities/bosses/boss_registry.gd").for_stage(stage) == manager.data_boss, "%s shows another boss" % id)
		var profile: Resource = manager.stage_profile
		_check(profile != null and profile.id == id, "%s has another stage's monsters" % id)
		if profile != null:
			var classics: int = creatures.CLASSIC.size() if profile.with_classics else 0
			_check(profile.enemy_profile_ids.size() + classics == monsters.size(), "%s misses a monster" % id)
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
	var give_up := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < give_up:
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
	var slime := list.find_child("Monster_poisonslime", true, false)
	_check(slime.find_child("Weak", true, false).text == "Fraco: Fogo", "the card says what the slime fears")
	for expected in [["poisonslime", 2], ["skeleton", 1], ["bushmage", 0]]:
		var row := list.find_child("Monster_%s" % expected[0], true, false)
		_check(row != null and row.get_node("Items").get_child_count() == expected[1], "%s should show %d items" % expected)
	_check(list.find_child("BossLoot", true, false).get_child_count() == 3, "the boss leaves an item, a material and a key")
	(list.find_child("Item_potion_health", true, false) as Button).pressed.emit()
	_check("75,0% de cada item que ele solta" in town.windows.stage_info._hint.text, "touching an item shows its odds, got %s" % town.windows.stage_info._hint.text)
	(list.find_child("Item_potion_health", true, false) as Button).pressed.emit()
	_check(town.windows.stage_info._hint.text == town.windows.stage_info.HINT, "a second touch closes the details")


func _check(ok: bool, text: String) -> void:
	if not ok:
		_failures.append(text)
