extends SceneTree
## Enchantments from the mage add to the character while they run, and only
## while the item they are on is worn.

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
	var rules := {"uses": 40, "kinds": {
		"lamina_ardente": {"title": "Lâmina ardente", "slot": "weapon", "cost": 6, "damagePercent": 10, "materials": {"cristal_flamejante": 5, "marfim_afiado": 3}},
		"pele_de_pedra": {"title": "Pele de pedra", "slot": "body", "cost": 6, "defense": 3, "materials": {"cerne_petreo": 5}},
		"sangue_forte": {"title": "Sangue forte", "slot": "body", "cost": 6, "maxHealth": 40, "materials": {"seiva_apodrecida": 5}},
		"passo_leve": {"title": "Passo leve", "slot": "body", "cost": 6, "stageBonus": {"move_speed": 0.1}, "materials": {"pena_eterea": 3}},
		"bencao_vital": {"title": "Bênção vital", "slot": "body", "cost": 6, "stageBonus": {"health_regen": 1}, "materials": {"orvalho_glacial": 3}}}}
	inv.equipment["weapon"] = "espada_basica"
	inv.equipment["body"] = "camiseta_basica"
	api.enchantments.apply({"rules": rules, "active": []})
	var before: Dictionary = inv.gear.combat_bonuses()
	api.enchantments.apply({"rules": rules, "active": [{"kind": "lamina_ardente", "usesLeft": 20, "itemKey": "espada_basica"}, {"kind": "sangue_forte", "usesLeft": 33, "itemKey": "camiseta_basica"}]})
	var after: Dictionary = inv.gear.combat_bonuses()
	_check(is_equal_approx(after["damage_multiplier"], before["damage_multiplier"] + 0.1), "lâmina ardente adds 10% damage")
	_check(is_equal_approx(after["max_health"], before["max_health"] + 40.0), "sangue forte adds 40 health")
	_check(is_equal_approx(after["defense"], before["defense"]), "pele de pedra is not running")
	_check(api.enchantments.uses_left("sangue_forte") == 33, "uses left from the server")
	api.enchantments.apply({"rules": rules, "active": [{"kind": "pele_de_pedra", "usesLeft": 0, "itemKey": "camiseta_basica"}]})
	_check(is_equal_approx(inv.gear.combat_bonuses()["defense"], before["defense"]), "an ended enchantment adds nothing")
	api.enchantments.apply({"rules": rules, "active": [{"kind": "lamina_ardente", "usesLeft": 20, "itemKey": "faca"}]})
	_check(is_equal_approx(inv.gear.combat_bonuses()["damage_multiplier"], before["damage_multiplier"]), "an enchantment on an item not worn adds nothing")

	# What only helps in a stage joins the talents of the same name.
	var stage_bonuses: GDScript = load("res://entities/player/stage_bonuses.gd")
	var speed := float(stage_bonuses.current().get("move_speed", 0.0))
	api.enchantments.apply({"rules": rules, "active": [{"kind": "passo_leve", "usesLeft": 9, "itemKey": "camiseta_basica"}]})
	_check(is_equal_approx(stage_bonuses.current().get("move_speed", 0.0), speed + 0.1), "passo leve adds 10% speed")
	_check(api.enchantments.using("pena_eterea") == ["Passo leve"], "a material says what it is for")

	# A broken item keeps its enchantment, but it waits for the repair.
	api.enchantments.apply({"rules": rules, "active": [{"kind": "lamina_ardente", "usesLeft": 20, "itemKey": "espada_basica"}]})
	api.wear.apply({"wear": [{"itemKey": "espada_basica", "usesLeft": 0}]})
	_check(is_zero_approx(api.enchantments.bonuses()["damage_percent"]) and api.enchantments.uses_left("lamina_ardente") == 20, "waits on a broken item")
	api.wear.apply({})

	var err := change_scene_to_file(TOWN)
	_check(err == OK, "town opens")
	await _frames(6)
	var town := current_scene
	inv.equipment["weapon"] = "espada_basica"
	inv.equipment["body"] = "camiseta_basica"
	api.enchantments.apply({"rules": rules, "active": [{"kind": "sangue_forte", "usesLeft": 33, "itemKey": "camiseta_basica"}]})
	town.open_npc("mage")
	await _frames(2)
	var open: Button = town.find_child("EnchantButton", true, false)
	_check(open != null, "the mage offers enchantments")
	if open != null:
		open.pressed.emit()
		await _frames(3)
		var buy: Button = town.find_child("Enchant_lamina_ardente", true, false)
		_check(buy != null and buy.text == "Encantar", "new enchantment row, got %s" % (buy.text if buy != null else "<none>"))
		var renew: Button = town.find_child("Enchant_sangue_forte", true, false)
		_check(renew != null and renew.text == "Renovar", "running enchantment can be renewed")
		var list: Node = town.find_child("EnchantList", true, false)
		var texts := ""
		if list != null:
			for label in list.find_children("*", "Label", true, false):
				texts += (label as Label).text + "\n"
		_check(town.find_child("Info_cristal_flamejante", true, false) != null and texts.contains("0/5"), "the card shows the materials, got %s" % texts)
		_check(texts.contains("+10% de velocidade nas fases") and texts.contains("Recupera 1 de vida por segundo"), "each effect is written, got %s" % texts)
		_check(texts.contains("Vai na arma"), "the row says which item gets it")
		_check(texts.contains("Arma\nEncantamento: vazio") and texts.contains("Armadura\nSangue forte\n33 de 40"), "each slot says what it holds, got %s" % texts)
	api.enchantments.apply({"active": []})
	await _frames(2)
	if _failures.is_empty():
		print("ENCHANTMENTS_TEST_PASSED")
		quit(0)
	else:
		quit(1)
