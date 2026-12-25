extends SceneTree
## The creature of the day doubles the experience its monsters leave.

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		print("FAIL: " + label)


func _run() -> void:
	await process_frame
	var api: Node = root.get_node("ApiClient")
	_check(is_equal_approx(api.daily.experience_multiplier("skeleton"), 1.0), "no bonus before the server answers")
	api.daily.apply_creature({"day": "2026-12-18", "creature": {"family": "skeleton", "name": "Esqueletos", "description": "", "experienceMultiplier": 2}})
	_check(is_equal_approx(api.daily.experience_multiplier("skeleton"), 2.0), "creature of the day gets x2")
	_check(is_equal_approx(api.daily.experience_multiplier("firesprite"), 1.0), "other families stay x1")
	_check(is_equal_approx(api.daily.experience_multiplier(""), 1.0), "unknown family stays x1")

	var heard: Array = []
	var events: Node = root.get_node("GameEvents")
	events.experience_vial_collected.connect(func(n: float) -> void: heard.append(n))
	var vial: Node2D = load("res://items/pickups/experience_vial/experience_vial.tscn").instantiate()
	vial.amount = 2.0
	root.add_child(vial)
	await process_frame
	vial.collect()
	_check(heard == [2.0], "big vial gives its amount, got %s" % str(heard))

	api.daily.apply_creature({"day": "2026-12-19", "creature": null})
	_check(api.daily.creature.is_empty() and is_equal_approx(api.daily.experience_multiplier("skeleton"), 1.0), "no creature clears the bonus")
	await process_frame
	if _failures.is_empty():
		print("DAILY_CREATURE_TEST_PASSED")
		quit(0)
	else:
		quit(1)
