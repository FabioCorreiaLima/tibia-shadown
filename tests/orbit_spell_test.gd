extends SceneTree
# Every vocation starts a stage with its Exori ring: it spins round the
# player without stopping, grows by 10% of the screen per area pick and stops
# growing at the edge of the screen.
# Run: godot --headless --path . --script res://tests/orbit_spell_test.gd

const RINGS := {"knight": "exori", "paladin": "exori arco", "sorcerer": "exori flam", "druid": "exori frigo"}
var failures := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	for cls in RINGS.keys():
		root.get_node("ClassManager").set_class(cls)
		root.get_node("SaveManager").set_class_stat(cls, "level", 1)
		change_scene_to_file("res://world/arena/main.tscn")
		await create_timer(1.0).timeout
		var book = current_scene.get_node("UpgradeManager").spell_book
		var ring: String = RINGS[cls]
		_check(book.order.size() >= 1 and book.order[0] == ring, "%s starts with %s (got %s)" % [cls, ring, book.order])
		var player: Node2D = book.player
		var orbit = player.get_node_or_null("Orbit_" + ring.replace(" ", "_"))
		_check(orbit != null, "%s has the ring round the player" % cls)
		if orbit == null:
			continue
		var full: float = book.screen_radius()
		var r0: float = orbit.radius
		var a0: float = orbit._angle
		await create_timer(0.3).timeout
		_check(not is_equal_approx(orbit._angle, a0), "%s ring spins" % cls)
		_check(book.cooldown_fraction(ring) == 0.0, "%s ring never waits to recharge" % cls)
		var picks := 0
		while not book.orbit_at_max(ring) and picks < 40:
			var area = book.spell_offers().filter(func(o): return o.kind == 2 and o.spell.spell_name == ring)
			if area.is_empty():
				break
			var before: float = orbit.radius
			book.apply_upgrade(area[0])
			picks += 1
			var grew: float = orbit.radius - before
			_check(grew > 0.0 and grew <= full * 0.1 + 0.5, "%s pick %d grows by at most 10%% of the screen (%.1f)" % [cls, picks, grew])
		_check(book.orbit_at_max(ring), "%s ring reaches the screen edge" % cls)
		_check(absf(orbit.radius - full) < 1.0, "%s ring stops at the screen edge (%.0f of %.0f)" % [cls, orbit.radius, full])
		_check(book.spell_offers().filter(func(o): return o.kind == 2 and o.spell.spell_name == ring).is_empty(), "%s no more area once full" % cls)
		print("%s: ring %.0f -> %.0f in %d picks, screen %.0f" % [cls, r0, orbit.radius, picks, full])
	if failures == 0:
		print("ORBIT_SPELL_TEST_PASSED")
	quit(1 if failures > 0 else 0)
