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
	var save: Node = root.get_node("SaveManager")
	inv.bag = [{"id": "shield_wood", "qty": 1}, {"id": "potion_health", "qty": 2}]
	inv.equipment = {"weapon": "sword_short"}
	save.set_meta_upgrade_currency(100)

	_check(inv.equip_from_bag(0) == "", "equip shield")
	_check(inv.equipped("shield") == "shield_wood", "shield worn")
	_check(inv.bag.size() == 1, "shield left the bag")
	_check(inv.totals()["defense"] == 16, "defense adds sword and shield")

	_check(inv.use_at(0) != "", "use potion")
	_check(int(inv.bag[0]["qty"]) == 1, "one potion spent")

	_check(inv.unequip("shield") == "", "unequip shield")
	_check(inv.equipped("shield") == "", "shield removed")
	_check(inv.bag.size() == 2, "shield back in bag")

	_check(inv.buy("sword_steel") != "", "cannot buy without gold")
	_check(inv.buy("potion_health") == "", "buy potion")
	_check(int(inv.bag[0]["qty"]) == 2, "potion stacked")
	_check(save.get_meta_upgrade_currency() == 55, "gold spent")

	var value: int = inv.sell_at(1)
	_check(value == 10, "sell shield for 10")
	_check(save.get_meta_upgrade_currency() == 65, "gold received")

	inv.bag = []
	for i in inv.BAG_SIZE:
		inv.bag.append({"id": "torch", "qty": 20})
	_check(not inv.can_fit("rope"), "full bag refuses items")
	print("INVENTORY_TEST_PASSED")
	quit(0)
