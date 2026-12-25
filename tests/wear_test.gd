extends SceneTree
## Worn-down equipment: at zero uses it gives nothing until the smith repairs it.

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
	# Loaded here: it uses autoloads, which are not there when this script compiles.
	var news: GDScript = load("res://ui/scripts/gear_news.gd")
	var weapon := "espada_basica"
	inv.equipment = {"weapon": weapon}
	inv.bag = [{"id": weapon, "qty": 1}]
	api.enchantments.apply({"rules": {"uses": 40, "kinds": {"lamina_ardente": {"title": "Lâmina ardente", "slot": "weapon", "damagePercent": 10}}}, "active": []})
	api.wear.apply({"rules": {"repairPerUse": {"common": 1}}, "wear": []})
	var whole: int = inv.gear.totals()["attack"]
	_check(whole > 0 and api.wear.uses_left(weapon) == 40 and api.wear.repair_cost(weapon) == 0, "a new weapon has its 40 uses")
	_check(not api.wear.is_broken("potion_health"), "what never wears never breaks")

	var gear := {"wear": [{"itemKey": weapon, "usesLeft": 3}], "broken": [], "endedEnchantments": ["lamina_ardente"], "enchantments": []}
	api.wear.apply_gear(gear)
	_check(inv.gear.totals()["attack"] == whole and api.wear.repair_cost(weapon) == 37, "still works with 3 uses")
	_check("|".join(news.lines(gear)) == "Espada Básica: faltam 3 usos.|O encantamento Lâmina ardente acabou: o espaço está vazio.", "warns, got %s" % [news.lines(gear)])
	gear = {"wear": [{"itemKey": weapon, "usesLeft": 0}], "broken": [weapon], "endedEnchantments": [], "enchantments": [{"kind": "lamina_ardente", "itemKey": weapon, "usesLeft": 7}]}
	api.wear.apply_gear(gear)
	_check(inv.gear.totals()["attack"] == 0, "a broken weapon gives nothing")
	_check(api.enchantments.uses_left("lamina_ardente") == 7, "its enchantment stays")
	_check(news.lines(gear).size() == 1, "one line for what broke")
	_check(inv.equip_from_bag(0) == ErrorText.of("ITEM_BROKEN"), "it can't be put on")

	_check(change_scene_to_file(TOWN) == OK, "town opens")
	await _frames(6)
	var town := current_scene
	api.wallet.set_gold(100)
	api.wear.apply_gear(gear)
	town.open_npc("smith")
	await _frames(2)
	var open: Button = town.find_child("RepairButton", true, false)
	_check(open != null, "the smith offers repairs")
	if open != null:
		open.pressed.emit()
		await _frames(3)
		var fix: Button = town.find_child("Repair_%s" % weapon, true, false)
		_check(fix != null and not fix.disabled and api.wear.repair_cost(weapon) == 40, "the weapon can be repaired for 40 gold")
		_check(town.find_child("Repair_all", true, false) == null, "one kind is listed once")
	api.wear.apply({})
	api.enchantments.apply({"active": []})
	await _frames(2)
	if _failures.is_empty():
		print("WEAR_TEST_PASSED")
		quit(0)
	else:
		quit(1)
