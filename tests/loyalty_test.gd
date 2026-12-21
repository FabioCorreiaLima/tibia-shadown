extends SceneTree
## The loyalty window explains days, title, bonus and the next level in plain words.

func _initialize() -> void:
	var ranking_window = load("res://world/town/ranking_window/ranking_window.gd")
	var fails := 0
	var lines = ranking_window.loyalty_lines({"days": 21, "level": 3, "title": "Amigo da cidade", "experienceBonusPercent": 3, "nextLevelAt": 28, "nextTitle": "Morador", "playedToday": true})
	var want := ["Amigo da cidade (nível 3)", "21 dias jogados", "Você ganha 3% a mais de experiência nas fases.", "Faltam 7 dias para virar Morador.", "Hoje já contou."]
	for i in want.size():
		if lines[i] != want[i]:
			push_error("line %d: %s" % [i, lines[i]]); fails += 1
	var fresh = ranking_window.loyalty_lines({"days": 1, "level": 0, "title": "Recém-chegado", "experienceBonusPercent": 0, "nextLevelAt": 7, "nextTitle": "Visitante", "playedToday": false})
	if fresh[1] != "1 dia jogado" or fresh[2] != "Ainda sem bônus de experiência nas fases." or fresh[3] != "Faltam 6 dias para virar Visitante.":
		push_error("fresh: %s" % str(fresh)); fails += 1
	var top = ranking_window.loyalty_lines({"days": 90, "level": 10, "title": "Patrono", "experienceBonusPercent": 10, "nextLevelAt": null, "playedToday": true})
	if top[3] != "Você chegou ao nível mais alto de fidelidade.":
		push_error("top: %s" % top[3]); fails += 1
	print("FAILED %d" % fails if fails > 0 else "LOYALTY_TEST_PASSED")
	quit(1 if fails > 0 else 0)
