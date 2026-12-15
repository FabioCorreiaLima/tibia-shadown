extends SceneTree
# Plays a stage as a knight and checks the spell choice and the talent tree:
# the gold bar opens a choice when full, spells can be learned and improved,
# the spell bar shows each spell, and the talent tree only keeps talents whose
# parent is owned.
# Run: godot --headless --path . --script res://tests/stage_spells_test.gd

var failures := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var tree_script = load("res://abilities/talents/talent_tree.gd")
	_check(tree_script.nodes().size() == 15, "15 talent nodes")
	_check(tree_script.sanitize(["vigor", "ghost", "quick_cast"], 30) == ["vigor"], "sanitize drops unknown and orphan talents")
	_check(tree_script.block_reason("weapon_mastery", [], 30) == "parent", "child needs its parent")
	_check(tree_script.block_reason("weapon_mastery", ["vigor"], 30) == "", "child opens after parent")
	for n in tree_script.nodes():
		_check(tree_script.icon_for(str(n["id"])) != null, "icon for " + str(n["id"]))

	root.get_node("ClassManager").set_class("knight")
	root.get_node("SaveManager").set_class_stat("knight", "level", 12)
	change_scene_to_file("res://world/arena/main.tscn")
	await create_timer(1.0).timeout
	var um = current_scene.get_node("UpgradeManager")
	var book = um.spell_book
	_check(book != null, "stage has a spell book")
	_check(book.order.size() == 1, "starts with one spell")
	_check(book.slot_count() == 4, "four spell slots")
	_check(um.MAX_CHARGES == 38, "bar fills up to 38 times")
	var first: String = book.order[0]
	var target: int = um.charge_target()
	for i in target:
		root.get_node("GameEvents").emit_experience_vial_collected(1)
	await process_frame
	_check(um.charges_used == 1, "full bar opens a choice")
	_check(paused, "choice pauses the stage")
	var offers: Array = book.spell_offers()
	var learn = offers.filter(func(o): return o.kind == 0)
	var damage = offers.filter(func(o): return o.kind == 1)
	_check(learn.size() > 0, "offers a new spell")
	_check(damage.size() > 0, "offers more damage")
	var before: float = book._copies[first].damage
	book.apply_upgrade(damage[0])
	_check(book._copies[first].damage > before, "damage pick raises damage")
	_check(book.rank(first) == 2, "rank goes up")
	book.apply_upgrade(learn[0])
	_check(book.order.size() == 2, "learned a second spell")
	print("spells: ", book.order, " ranks ", book.order.map(func(k): return book.rank(k)))
	if failures == 0:
		print("STAGE_SPELLS_TEST_PASSED")
	else:
		print("STAGE_SPELLS_TEST_FAILED ", failures)
	quit(1 if failures > 0 else 0)
