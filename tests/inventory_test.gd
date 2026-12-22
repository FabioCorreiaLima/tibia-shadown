extends SceneTree
## Checks the bag and the market rules.  Run:
## godot --headless --path . --audio-driver Dummy --script res://tests/inventory_test.gd

func _initialize() -> void:
	_run()


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error("INVENTORY_TEST_FAILED: " + message)
		quit(1)


func _run() -> void:
	await process_frame
	var inv: Node = root.get_node("PlayerInventory")
	var api: Node = root.get_node("ApiClient")
	inv.bag = [{"id": "escudo_basico", "qty": 1}, {"id": "potion_health", "qty": 2}]
	inv.equipment = {"weapon": "espada_basica"}
	api.set_gold(100)

	_check(inv.equip_from_bag(0) == "", "equip shield")
	_check(inv.equipped("shield") == "escudo_basico", "shield worn")
	_check(inv.bag.size() == 1, "shield left the bag")
	_check(inv.totals()["defense"] == 5, "defense adds sword and shield")

	_check(inv.use_at(0) != "", "use potion")
	_check(int(inv.bag[0]["qty"]) == 1, "one potion spent")

	_check(inv.unequip("shield") == "", "unequip shield")
	_check(inv.equipped("shield") == "", "shield removed")
	_check(inv.bag.size() == 2, "shield back in bag")

	_check(inv.gold() == 100, "gold is the server's")
	_check(await inv.buy("espada_de_espinho") == "Ouro insuficiente.", "cannot buy without gold")
	# Without the server nothing is bought or sold, and the bag stays as it was.
	_check(await inv.buy("potion_health") != "", "no purchase without the server")
	_check(await inv.sell_at(1) == 0 and not inv.last_sale_error.is_empty(), "no sale without the server")
	_check(not (await root.get_node("ApiClient").claim_daily_gold()).ok, "no daily prize without the server")
	_check(inv.gold() == 100 and inv.bag.size() == 2, "gold and bag did not change")

	inv.bag = []
	for i in inv.BAG_SIZE:
		inv.bag.append({"id": "torch", "qty": 20})
	_check(not inv.can_fit("rope"), "full bag refuses items")

	# vocation and level rules (default character is a knight, level 1)
	inv.bag = [{"id": "varinha_basica", "qty": 1}, {"id": "espada_magica", "qty": 1}, {"id": "flecha_basica", "qty": 40}, {"id": "rope", "qty": 1}]
	inv.equipment = {}
	_check(inv.equip_from_bag(0).begins_with("Só"), "knight cannot hold a wand")
	_check(inv.equip_from_bag(1).begins_with("Requer"), "level 80 sword is refused")
	inv.move_in_bag(3, 0)
	_check(inv.bag[0]["id"] == "rope", "drag moves an item in the bag")
	_check(ItemDatabase.all_ids().size() >= 100, "full item list loaded")
	_check(ItemDatabase.merchant_stock("smith").size() > 20, "smith has stock")
	_check(ItemDatabase.get_item("espada_cristalina").get("rarity") == "legendary", "item data read")
	_check(inv.combat_bonuses()["damage_multiplier"] >= 1.0, "combat bonus computed")
	print("INVENTORY_TEST_PASSED")
	quit(0)
