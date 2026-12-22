extends SceneTree
## Checks the balance of the hunts: the monsters of a stage follow its level, the
## life of a character follows theirs, and a bow hits with its arrow.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/stage_balance_test.gd
## Prints "STAGE_BALANCE_TEST_PASSED" and exits 0 on success.

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)


func _run() -> void:
	await process_frame
	_check_neighbours()
	_check_stages()
	_check_life_by_level()
	_check_bow()
	for failure in _failures:
		printerr("STAGE_BALANCE_TEST_FAILED: ", failure)
	if _failures.is_empty():
		print("STAGE_BALANCE_TEST_PASSED")
	quit(0 if _failures.is_empty() else 1)


## The level says how strong the average is; the roster, who is above it.
func _check_neighbours() -> void:
	var weak := {"max_hp": 100, "projectile_damage": 10}
	var strong := {"max_hp": 9000, "projectile_damage": 60}
	var low := StageBalance.new(1, [weak, strong] as Array[Dictionary])
	var high := StageBalance.new(100, [weak, strong] as Array[Dictionary])
	_check(low.health_of(strong) > low.health_of(weak) and low.damage_of(strong) > low.damage_of(weak), "the stronger monster is stronger")
	_check(low.health_of(strong) <= low.health_of(weak) * StageBalance.STRONGEST / StageBalance.WEAKEST, "neighbours are not worlds apart")
	_check(high.health_of(weak) > low.health_of(strong), "the weakest of a high stage beats the strongest of the first")
	_check(high.damage_of(weak) > low.damage_of(weak), "and hits harder")


## Every stage of the portal: a higher level never brings an easier hunt.
func _check_stages() -> void:
	var registry: GDScript = load("res://world/stages/stage_registry.gd")
	var creatures: GDScript = load("res://entities/enemies/stage_creatures/stage_creatures.gd")
	var stages: Array = registry.all().filter(func(s: Dictionary) -> bool: return s["id"] != "lich_inferno")  # its classics have their own life
	stages.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["level"] < b["level"])
	var first := _average_health(creatures.monsters(stages[0]["id"]))
	var last := _average_health(creatures.monsters(stages[-1]["id"]))
	_check(last > first * 5.0, "the last stage (%.0f) is far above the first (%.0f)" % [last, first])
	for i in range(1, stages.size()):
		if int(stages[i]["level"]) < int(stages[i - 1]["level"]) + 15:
			continue
		_check(_average_health(creatures.monsters(stages[i]["id"])) > _average_health(creatures.monsters(stages[i - 1]["id"])),
			"%s is tougher than %s" % [stages[i]["id"], stages[i - 1]["id"]])


func _average_health(monsters: Array) -> float:
	var sum := 0.0
	for monster in monsters:
		sum += float(monster["health"])
	return sum / maxi(monsters.size(), 1)


func _check_life_by_level() -> void:
	var knight: VocationData = load("res://entities/player/vocations/knight.tres")
	_check(is_equal_approx(knight.health_at(1), knight.max_health), "level 1 has the vocation's own life")
	_check(is_equal_approx(knight.health_at(101), knight.max_health * 2.0), "a hundred levels double it")


func _check_bow() -> void:
	root.get_node("ClassManager").set_class("paladin")
	var inventory: Node = root.get_node("PlayerInventory")
	var api: Node = root.get_node("ApiClient")
	inventory.equipment = {"weapon": "arco_basico"}
	var bare: int = inventory.totals()["attack"]
	inventory.equipment = {"weapon": "arco_basico", "ammo": "flecha_basica"}
	var arrow := int(ItemDatabase.get_item("flecha_basica")["attack"])
	_check(inventory.totals()["attack"] == bare + arrow, "the arrow counts whole")
	api.forge_tiers = {"arco_basico": 10}
	_check(inventory.totals()["attack"] == (bare + arrow) * 2, "the forge of the bow makes the shot stronger")
	inventory.equipment = {"weapon": "espada_basica", "ammo": "flecha_basica"}
	_check(inventory.totals()["attack"] < arrow, "an arrow does nothing without a bow")
	api.forge_tiers = {}
	# Bows and crossbows hit less than their arrows; what is thrown hits by itself.
	for id in ItemDatabase.all_ids():
		var item := ItemDatabase.get_item(id)
		if str(item.get("type", "")) == "distance" and int(item.get("attack", 0)) < 30 and str(item.get("slot", "")) == "weapon":
			_check(ItemDatabase.uses_ammo(id), "%s shoots arrows" % id)
