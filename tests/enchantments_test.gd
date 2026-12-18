extends SceneTree
## Enchantments from the mage add to the character while they run.

const TOWN := "res://world/town/hub_world.tscn"

var _failures: Array[String] = []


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
	var api: Node = root.get_node("ApiClient")
	var inv: Node = root.get_node("PlayerInventory")
	var rules := {"durationHours": 6, "maxHours": 12, "kinds": {
		"lamina_ardente": {"title": "Lâmina ardente", "cost": 6, "damagePercent": 10},
		"pele_de_pedra": {"title": "Pele de pedra", "cost": 6, "defense": 3},
		"sangue_forte": {"title": "Sangue forte", "cost": 6, "maxHealth": 40}}}
	api.set_enchantments({"rules": rules, "active": []})
	var before: Dictionary = inv.combat_bonuses()
	api.set_enchantments({"rules": rules, "active": [{"kind": "lamina_ardente", "secondsLeft": 3600}, {"kind": "sangue_forte", "secondsLeft": 7300}]})
	var after: Dictionary = inv.combat_bonuses()
	_check(is_equal_approx(after["damage_multiplier"], before["damage_multiplier"] + 0.1), "lâmina ardente adds 10% damage")
	_check(is_equal_approx(after["max_health"], before["max_health"] + 40.0), "sangue forte adds 40 health")
	_check(is_equal_approx(after["defense"], before["defense"]), "pele de pedra is not running")
	_check(api.enchantment_seconds_left("sangue_forte") > 7000, "time left counts locally")
	api.set_enchantments({"rules": rules, "active": [{"kind": "pele_de_pedra", "secondsLeft": 0}]})
	_check(is_equal_approx(inv.combat_bonuses()["defense"], before["defense"]), "an ended enchantment adds nothing")

	var err := change_scene_to_file(TOWN)
	_check(err == OK, "town opens")
	await _frames(6)
	var town := current_scene
	api.set_enchantments({"rules": rules, "active": [{"kind": "sangue_forte", "secondsLeft": 7500}]})
	town.open_npc("mage")
	await _frames(2)
	var open: Button = town.find_child("EnchantButton", true, false)
	_check(open != null, "the mage offers enchantments")
	if open != null:
		open.pressed.emit()
		await _frames(3)
		var buy: Button = town.find_child("Enchant_lamina_ardente", true, false)
		_check(buy != null and buy.text == "Encantar: 6 gemas", "new enchantment row, got %s" % (buy.text if buy != null else "<none>"))
		var renew: Button = town.find_child("Enchant_sangue_forte", true, false)
		_check(renew != null and renew.text == "Renovar: 6 gemas", "running enchantment can be renewed")
	_check(town.time_left_text(7500) == "2 h 05 min", "time left text")
	api.set_enchantments({"active": []})
	await _frames(2)
	if _failures.is_empty():
		print("ENCHANTMENTS_TEST_PASSED")
		quit(0)
	else:
		quit(1)
