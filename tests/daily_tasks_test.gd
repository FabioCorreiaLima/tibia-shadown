extends SceneTree
## The day's tasks screen shows the server's tasks and offers to collect only finished ones.

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures.append(label)
		print("FAIL: " + label)


func _find(node: Node, node_name: String) -> Node:
	return node.find_child(node_name, true, false)


func _run() -> void:
	await process_frame
	var screen: CanvasLayer = load("res://ui/scenes/missions_screen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	await process_frame
	# Not logged in: the screen says why instead of showing made-up tasks.
	_check(not screen._status.text.is_empty(), "offline message shown")
	_check(screen._list.get_child_count() == 0, "no tasks without the server")
	screen.show_tasks({
		"day": "2026-12-18", "resetsAt": "2099-01-01T03:00:00.000Z",
		"tasks": [
			{"key": "hunt_50", "title": "Caça do dia", "description": "Derrote 50 monstros.", "kind": "kills", "target": 50, "progress": 12, "rewardGems": 5, "done": false, "claimed": false},
			{"key": "clear_1", "title": "Primeira vitória", "description": "Vença um chefe.", "kind": "clears", "target": 1, "progress": 1, "rewardGems": 5, "done": true, "claimed": false},
			{"key": "runs_2", "title": "Explorador", "description": "Termine duas caçadas.", "kind": "runs", "target": 2, "progress": 2, "rewardGems": 4, "done": true, "claimed": true},
		],
	})
	await process_frame
	var cards: Array = screen._list.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
	_check(cards.size() == 3, "three task cards, got %d" % cards.size())
	var hunt: Node = _find(screen, "Task_hunt_50")
	var clear: Node = _find(screen, "Task_clear_1")
	var runs: Node = _find(screen, "Task_runs_2")
	_check(hunt != null and _find(hunt, "ClaimButton") == null, "unfinished task has no collect button")
	var claim: Button = _find(clear, "ClaimButton") if clear != null else null
	_check(claim != null and not claim.disabled and claim.text.contains("5"), "finished task can be collected")
	var done_button: Button = _find(runs, "ClaimButton") if runs != null else null
	_check(done_button != null and done_button.disabled and done_button.text == "Recebido", "collected task shows Recebido")
	_check(screen._status.text.begins_with("Novas tarefas em"), "reset time shown")
	screen.queue_free()
	await process_frame
	if _failures.is_empty():
		print("DAILY_TASKS_TEST_PASSED")
		quit(0)
	else:
		quit(1)
