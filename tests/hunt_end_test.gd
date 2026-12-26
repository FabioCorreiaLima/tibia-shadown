extends SceneTree
## Checks the end of a hunt: every blow is counted for who dealt it, each one
## shows its number, and the last window has the gains and the statistics.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/hunt_end_test.gd
## Prints "HUNT_END_TEST_PASSED" and exits 0 on success.

const FIRE := 1

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)


func _run() -> void:
	await process_frame
	change_scene_to_file("res://world/stages/mina_abandonada.tscn")
	await create_timer(1.0).timeout
	var stage := current_scene
	var player: Node2D = stage.get_node("%Player")
	player.get_node("Abilities").process_mode = Node.PROCESS_MODE_DISABLED
	stage.get_node("EnemyManager").process_mode = Node.PROCESS_MODE_DISABLED
	for enemy in get_nodes_in_group("enemy"):
		enemy.free()
	var statistics: Node = get_first_node_in_group("hunt_statistics")
	_check(statistics != null, "the stage counts")
	for amounts: Dictionary in [statistics.dealt, statistics.taken_from, statistics.taken_as, statistics.kills]:
		amounts.clear()

	await _check_blows(stage, player, statistics)
	_check_pause(stage)
	await _check_window(stage, statistics)
	if _failures.is_empty():
		print("HUNT_END_TEST_PASSED")
		quit(0)
	else:
		for failure in _failures:
			printerr("HUNT_END_TEST_FAILED: ", failure)
		quit(1)


func _check_blows(stage: Node, player: Node2D, statistics: Node) -> void:
	var numbers := _numbers().size()
	var enemy := _monster(player)
	var spell: SpellData = stage.get_node("UpgradeManager").spell_book.vocation_spells()[0]
	stage.get_node("UpgradeManager").spell_book.learn(spell)
	stage.get_node("UpgradeManager").spell_book.set_process(false)
	statistics.dealt.clear()
	var effect: Node2D = load("res://abilities/base/spell_effect.gd").new()
	effect.spell_data = spell
	effect.caster = player
	player.get_parent().add_child(effect)
	effect.set_process(false)
	enemy.health_component.max_health = 100000.0
	enemy.health_component.current_health = 100000.0
	effect.hit(enemy)
	var lost: float = 100000.0 - enemy.health_component.current_health
	_check(lost > 0.0 and is_equal_approx(statistics.dealt.get(spell.spell_name, 0.0), lost), "a spell counts what it took: %s" % str(statistics.dealt))
	_check(_numbers().size() > numbers, "and shows its number")
	effect.free()

	# The blow that kills counts only the life there was.
	enemy.health_component.current_health = 5.0
	load("res://core/components/health_component.gd").hit(enemy, 50.0)
	await create_timer(0.2).timeout
	_check(statistics.kills == {"Esqueleto de Elite": 1.0}, "kills by name: %s" % str(statistics.kills))
	_check(statistics.pictures.get("Esqueleto de Elite") != null, "with a picture")

	var health: Node = player.health_component
	health.max_health = 1000.0
	health.current_health = 1000.0
	player.take_monster_hit(100.0, FIRE, "Lobo")
	var hurt: float = 1000.0 - health.current_health
	_check(hurt > 0.0 and is_equal_approx(statistics.taken_from["Lobo"], hurt) and is_equal_approx(statistics.taken_as[FIRE], hurt), "who hurt the hero, and how")
	var before: float = statistics.healed
	health.heal(5000.0)
	_check(is_equal_approx(statistics.healed - before, hurt), "healing counts only what was missing")
	health.invulnerable = true
	player.take_monster_hit(100.0, FIRE, "Lobo")
	_check(is_equal_approx(statistics.taken_from["Lobo"], hurt), "a blow that takes nothing counts nothing")


func _check_window(stage: Node, statistics: Node) -> void:
	statistics.dealt[""] = 12.0
	var screen: Node = load("res://ui/scenes/end_screen.tscn").instantiate()
	stage.add_child(screen)
	await create_timer(0.1).timeout
	_check(screen.description_label.text == "Mina Abandonada", "names the stage")
	var item := {"id": "potion_health", "qty": 3}
	screen._on_stage_recorded({"timeSeconds": 321, "kills": 87, "experienceGained": 40, "goldGained": 12, "gemsGained": 0, "loot": [item], "lootLost": 1, "training": {"gained": 9, "points": 20}, "sold": {"items": 1, "gold": 7}})
	var facts: Array = screen._facts.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).map(func(n: Label) -> String: return n.text)
	_check(facts == ["Tempo 05:21", "Abates 87"], "the server's time and kills: %s" % str(facts))
	var grid: Node = screen._gains.get_node("Grid")
	_check(grid.get_node_or_null("Gain_experience") != null and grid.get_node_or_null("Gain_gem") == null, "shows only what was gained")
	_check(grid.get_node_or_null("Gain_training") != null, "and the training points")
	var said: Array = screen._gains.find_children("*", "Label", true, false).map(func(n: Label) -> String: return n.text)
	_check("Seu filtro vendeu 1 item por 7 de ouro." in said, "and what the filter sold: %s" % str(said))
	var slot: Button = grid.get_node("Info_potion_health")
	slot.pressed.emit()
	_check(screen._gains.get_node_or_null("ItemInfo") != null, "touching an item explains it")
	slot.pressed.emit()
	_check(screen._gains.get_node_or_null("ItemInfo") == null, "and touching again closes it")

	var http: Dictionary = screen._as_message({"run": {"timeSeconds": 9, "kills": 2}, "gold": {"gained": 5, "balance": 50}, "experience": {"gained": 7, "level": 3, "levelsGained": 1}})
	_check([http.timeSeconds, http.goldGained, http.gemsGained, http.experienceGained, http.level] == [9, 5, 0, 7, 3], "the HTTP answer reads the same")

	(screen.find_child("StatisticsButton", true, false) as Button).pressed.emit()
	await process_frame
	var window: Node = screen.get_node_or_null("HuntStatisticsWindow")
	_check(window != null, "the button opens the statistics")
	if window != null:
		var texts: Array = window.find_children("*", "Label", true, false).map(func(n: Label) -> String: return n.text)
		for expected in ["Ataque da arma", "Lobo", "Fogo", "1x Esqueleto de Elite"]:
			_check(expected in texts, "the statistics say %s" % expected)
		_check(window.grouped(1234567) == "1.234.567" and window.grouped(999) == "999", "groups the thousands")


## The pause menu opens the same window.
func _check_pause(stage: Node) -> void:
	var menu: Node = load("res://ui/scenes/pause_menu.tscn").instantiate()
	stage.add_child(menu)
	(menu.find_child("StatisticsButton", true, false) as Button).pressed.emit()
	_check(menu.get_node_or_null("HuntStatisticsWindow") != null, "the pause shows the statistics")
	menu.free()
	paused = false


func _monster(player: Node2D) -> Node2D:
	var enemy: Node2D = load("res://entities/enemies/scenes/animated_enemy.tscn").instantiate()
	var creatures: GDScript = load("res://entities/enemies/stage_creatures/stage_creatures.gd")
	var entry: Dictionary = creatures.roster_by_id()["skeletonelite"]
	enemy.configure(entry, creatures.frames_for(entry["family"]), StageBalance.new(1, [] as Array[Dictionary]))
	player.get_parent().add_child(enemy)
	enemy.global_position = player.global_position + Vector2(300, 0)
	return enemy


func _numbers() -> Array:
	return get_first_node_in_group("foreground_layer").get_children().filter(func(n: Node) -> bool: return n is FloatingText)
