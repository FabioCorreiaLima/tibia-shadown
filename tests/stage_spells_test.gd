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
	# close the choice and check the top bar and the revive flow
	for c in um.get_children():
		if c.has_signal("upgrade_selected"):
			c.queue_free()
	paused = false
	await process_frame
	await process_frame
	var hud: Node = null
	for c in current_scene.get_children():
		if c is CanvasLayer and c.get("health_bar") != null:
			hud = c
	_check(hud != null, "stage has the HUD")
	var bar: Node = hud.find_child("SpellBar", true, false) if hud != null else null
	_check(bar != null and bar.get_child_count() == 2, "spell icons sit in the top panel")
	var player = current_scene.get_node("%Player")
	var health = player.health_component
	# A vida tem uma fonte só: o jogador lê e escreve no HealthComponent.
	_check(player.current_health == health.current_health, "player life reads the HealthComponent")
	_check(player.base_max_health == health.max_health, "player max life reads the HealthComponent")
	var life_before: float = health.current_health
	var hit: float = player.take_damage(5.0 + player.base_defense + player.bonus_defense)
	_check(is_equal_approx(health.current_health, life_before - hit), "take_damage lowers the HealthComponent")
	_check(is_equal_approx(player.heal(hit), hit) and is_equal_approx(health.current_health, life_before), "heal raises the HealthComponent")
	health.damage(health.current_health + 10.0)
	await process_frame
	var popup: Node = null
	for c in current_scene.get_children():
		if c.has_signal("revived"):
			popup = c
	_check(popup != null, "death shows the revive window")
	_check(paused, "revive window pauses the stage")
	if popup != null:
		popup.revived.emit()
	await process_frame
	_check(not paused, "revive resumes the stage")
	_check(is_instance_valid(player) and health.current_health == health.max_health, "revive restores full life")
	if failures == 0:
		print("STAGE_SPELLS_TEST_PASSED")
	else:
		print("STAGE_SPELLS_TEST_FAILED ", failures)
	quit(1 if failures > 0 else 0)
