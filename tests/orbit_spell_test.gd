extends SceneTree
# Every vocation starts a stage with no spell, and its basic one (the first of its
# list): a shot with a 2 s recharge. The Exori ring (SpellData.orbit) is still
# in the game's code, but no vocation spell uses it any more.
# Run: godot --headless --path . --script res://tests/orbit_spell_test.gd

const BASICS := {"knight": "exori hur", "paladin": "exori san", "sorcerer": "exori vis", "druid": "exori frigo"}
var failures := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	for cls in BASICS.keys():
		root.get_node("ClassManager").set_class(cls)
		root.get_node("SaveManager").set_class_stat(cls, "level", 1)
		change_scene_to_file("res://world/arena/main.tscn")
		await create_timer(1.0).timeout
		var book = current_scene.get_node("UpgradeManager").spell_book
		var basic: String = BASICS[cls]
		_check(book.order.is_empty(), "%s starts with no spell, only the weapon's attack (got %s)" % [cls, book.order])
		book.learn(book._source[basic])
		var spell: SpellData = book._source[basic]
		_check(not spell.orbit, "%s: %s is not a ring" % [cls, basic])
		_check(spell.cast_type == SpellData.CastType.PROJECTILE, "%s: %s is a shot" % [cls, basic])
		_check(is_equal_approx(spell.cooldown, 2.0), "%s: %s recharges in 2 s" % [cls, basic])
		_check(not book._orbits.has(basic), "%s: nothing spins round the player" % cls)
	if failures == 0:
		print("ORBIT_SPELL_TEST_PASSED")
	quit(1 if failures > 0 else 0)
