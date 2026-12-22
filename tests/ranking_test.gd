extends SceneTree
## The ranking window lists characters by level range and says where the
## active character stands.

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


## Every text on or inside a node, one per line.
func _texts(node: Node) -> String:
	if node == null:
		return ""
	return "\n".join(node.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))


func _run() -> void:
	await process_frame
	var err := change_scene_to_file(TOWN)
	_check(err == OK, "town opens")
	await _frames(6)
	var town := current_scene
	# Wait for the real ranking answer (a test API may answer) before feeding our rows.
	await town.windows.ranking.open_ranking("todos")
	await _frames(2)
	for key in ["todos", "1-9", "10-29", "30-49", "50-100", "101-200", "201-300", "301-400"]:
		_check(town.find_child("RankingBracket_%s" % key, true, false) != null, "tab for %s" % key)
	town.windows.ranking.show_ranking({"bracket": "10-29", "items": [
		{"position": 1, "playerId": 9, "name": "Bia", "level": 12, "vocation": "Druid"},
		{"position": 2, "playerId": 8, "name": "Ana", "level": 11, "vocation": null}]})
	await _frames(2)
	var first := _texts(town.find_child("RankingRow_1", true, false))
	_check(first == "1º\nBia (12)\nVocação: Druida", "a row shows place, name, level and vocation")
	var second := _texts(town.find_child("RankingRow_2", true, false))
	_check(second == "2º\nAna (11)", "a row without vocation reads well")
	town.windows.ranking.show_ranking_mine({"bracket": "10-29", "position": 2, "overall": 5})
	var mine: Label = town.find_child("RankingMine", true, false)
	_check(mine != null and mine.text == "Você está em 2º lugar em níveis 10 a 29 e em 5º no geral.", "own place in the range and overall")
	town.windows.ranking.show_ranking({"bracket": "301-400", "items": []})
	await _frames(2)
	_check(town.find_child("RankingRow_1", true, false) == null, "an empty range shows no rows")
	if _failures.is_empty():
		print("RANKING_TEST_PASSED")
		quit(0)
	else:
		quit(1)
