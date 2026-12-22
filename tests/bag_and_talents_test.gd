extends SceneTree
## The bag window equips, takes off and drops items, by button and by drag;
## the talent window takes talents while there are points.

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	await _bag()
	await _talents()
	if not _failed:
		print("BAG_AND_TALENTS_TEST_PASSED")
	quit(1 if _failed else 0)


func _bag() -> void:
	var inventory: Node = root.get_node("PlayerInventory")
	inventory.bag = [{"id": "potion_health", "qty": 2}, {"id": "escudo_basico", "qty": 1}]
	inventory.equipment = {}
	var screen: Node = load("res://ui/scenes/inventory_screen.tscn").instantiate()
	root.add_child(screen)
	_press(screen, "BagSlot1")
	_press(screen, "EquipButton")
	_check(inventory.equipped("shield") == "escudo_basico", "the button equips")
	_check(screen._selection == {"kind": "equip", "slot": "shield"}, "the worn item stays selected")
	await process_frame
	_press(screen, "UnequipButton")
	_check(inventory.equipped("shield") == "" and inventory.bag.size() == 2, "the button takes it off")

	screen.find_child("Equip_ring", true, false).drop_target.call({"kind": "bag", "index": 1})
	_check(inventory.bag.size() == 2, "a shield doesn't go on a finger")
	screen.find_child("Equip_shield", true, false).drop_target.call({"kind": "bag", "index": 1})
	_check(inventory.equipped("shield") == "escudo_basico", "dragging equips")
	screen.find_child("BagSlot9", true, false).drop_target.call({"kind": "equip", "slot": "shield"})
	_check(inventory.equipped("shield") == "", "dragging takes it off")

	await process_frame
	_press(screen, "BagSlot0")
	_press(screen, "DropButton")
	_check(root.find_child("ConfirmYes", true, false) != null, "dropping asks first")
	_press(screen, "ConfirmYes")
	_check(inventory.bag.size() == 1 and screen._selection.is_empty(), "the whole stack is dropped")
	_locks_and_taps(screen, inventory)
	screen.queue_free()
	await process_frame


## One tap opens an item, another closes it; a locked item can't be destroyed.
func _locks_and_taps(screen: Node, inventory: Node) -> void:
	inventory.bag = [{"id": "escudo_basico", "qty": 1}, {"id": "potion_health", "qty": 1}]
	inventory.equipment = {}
	screen._selection = {}
	screen._refresh()
	_press(screen, "BagSlot0")
	_check(screen.find_child("DropButton", true, false) != null, "a tap opens the item")
	_press(screen, "BagSlot0")
	_check(screen._selection.is_empty(), "a second tap closes it")
	_press(screen, "BagSlot0")
	inventory.lock_bag(0, true)
	screen._refresh()
	_check(_last(screen, "DropButton").disabled and _last(screen, "DismantleButton").disabled, "a locked item can't be dropped or dismantled")
	_check(screen._bag_slots[0].locked and not screen._bag_slots[1].locked, "the padlock shows on the locked item")
	inventory.remove_at(0, 1)
	_check(inventory.bag.size() == 2 and inventory.count_free("escudo_basico") == 0, "the locked item stays")
	inventory.equip_from_bag(0)
	_check(inventory.equipment_locked == ["shield"], "the lock goes with the item")
	inventory.unequip("shield")
	_check(inventory.equipment_locked.is_empty() and inventory.is_locked(inventory.bag[-1]), "and comes back with it")
	inventory.lock_bag(1, false)
	screen._selection = {"kind": "bag", "index": 1}
	screen._refresh()
	_last(screen, "DismantleButton").pressed.emit()
	_check(root.find_child("ConfirmYes", true, false) != null, "dismantling asks first")
	root.find_child("ConfirmDialog", true, false).free()


## The newest one: the card it replaced leaves the tree at the end of the frame.
func _last(screen: Node, button_name: String) -> Button:
	return screen._detail_holder.get_child(-1).find_child(button_name, true, false)


func _talents() -> void:
	var save: Node = root.get_node("SaveManager")
	var class_id: String = root.get_node("ClassManager").current_class.id
	save.set_class_stat(class_id, "level", 1)
	save.set_class_stat(class_id, "spent_talents", [])
	var tree: GDScript = load("res://abilities/talents/talent_tree.gd")
	var screen: Node = load("res://ui/scenes/talent_screen.tscn").instantiate()
	root.add_child(screen)
	var button: Button = screen.find_child("AcquireButton", true, false)
	screen._level = 12
	screen._select(screen._first_open())
	var points: int = tree.points_for_level(12)
	for i in 40:
		if not button.disabled:
			button.pressed.emit()
	var spent: int = tree.spent_points(screen._spent_talents)
	_check(spent > 0 and spent <= points, "%d of %d points spent" % [spent, points])
	_check(save.get_class_stat(class_id, "spent_talents", []) == screen._spent_talents, "the talents are saved")
	screen._select(screen._spent_talents[0])
	_check(button.disabled and button.text == "Adquirido", "a talent is taken once")
	screen.queue_free()


func _press(screen: Node, button_name: String) -> void:
	var button := screen.find_child(button_name, true, false)
	_check(button != null, "%s is missing" % button_name)
	if button != null:
		button.pressed.emit()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		push_error("BAG_AND_TALENTS_TEST_FAILED: " + what)
