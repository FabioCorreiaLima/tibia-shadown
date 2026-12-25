class_name RankingWindow
extends TownWindow
## Ranking and loyalty windows: characters by level range and loyalty points.


var _tabs: HFlowContainer
var _ranking_body: VBoxContainer
var _ranking_mine: Label
## Grows with every range asked for, so a late answer to an older one is dropped.
var _request := 0

const RANKING_BRACKETS := [["todos", "Todos"], ["1-9", "1 a 9"], ["10-29", "10 a 29"], ["30-49", "30 a 49"],
	["50-100", "50 a 100"], ["101-200", "101 a 200"], ["201-300", "201 a 300"], ["301-400", "301 a 400"]]


## How long the account has stayed with the town, and what that gives (Mestra Iara).
func open_loyalty() -> void:
	var shell: Dictionary = _hub.desk.open_modal("Fidelidade", "Cada dia em que você joga conta para a sua conta toda", Vector2(520, 520))
	var body: VBoxContainer = shell["body"]
	var list := _add_list(body, "LoyaltyInfo")
	_show_only(list, LOADING_TEXT)
	var answer: Dictionary = await ApiClient.ranking.loyalty()
	if not is_instance_valid(list):
		return
	if answer.ok and answer.data is Dictionary:
		show_loyalty(list, answer.data)
	else:
		_show_only(list, str(answer.error))


func show_loyalty(list: VBoxContainer, data: Dictionary) -> void:
	PixelUI.clear(list)
	var lines := loyalty_lines(data)
	var level := IconCard.for_art("loyalty", lines[0])
	level.add_text(lines[1], PixelUI.LIGHT_TEXT)
	if data.get("nextLevelAt") != null:
		level.add_bar(int(data.get("days", 0)), int(data["nextLevelAt"]))
	level.add_text(lines[3])
	list.add_child(level)
	list.add_child(IconCard.for_art("experience", lines[2], PixelUI.LIGHT_TEXT))
	list.add_child(IconCard.for_art("tasks", lines[4], PixelUI.LIGHT_TEXT))


## The lines of the loyalty window, in order: title, days, bonus, next level, today.
static func loyalty_lines(data: Dictionary) -> PackedStringArray:
	var days := int(data.get("days", 0))
	var lines := PackedStringArray()
	lines.append("%s (nível %d)" % [str(data.get("title", "")), int(data.get("level", 0))])
	lines.append("1 dia jogado" if days == 1 else "%d dias jogados" % days)
	var bonus := int(data.get("experienceBonusPercent", 0))
	lines.append("Ainda sem bônus de experiência nas fases." if bonus == 0 else "Você ganha %d%% a mais de experiência nas fases." % bonus)
	var next_at: Variant = data.get("nextLevelAt")
	if next_at == null:
		lines.append("Você chegou ao nível mais alto de fidelidade.")
	else:
		var left := int(next_at) - days
		lines.append("Faltam %s para virar %s." % ["1 dia" if left == 1 else "%d dias" % left, str(data.get("nextTitle", ""))])
	lines.append("Hoje já contou." if bool(data.get("playedToday", false)) else "Entre na cidade ou termine uma caçada para o dia de hoje contar.")
	return lines


## Opens the ranking on the active character's own level range when it is known.
func open_ranking(bracket: String = "") -> void:
	var shell: Dictionary = _hub.desk.open_modal("Classificação", "Quem chegou mais longe em cada faixa de nível", Vector2(560, 800))
	var body: VBoxContainer = shell["body"]
	_tabs = PixelUI.make_tabs(RANKING_BRACKETS, bracket, "RankingBracket", _load_ranking)
	body.add_child(_tabs)
	_ranking_mine = PixelUI.make_label("", 14, PixelUI.GOLD, true)
	_ranking_mine.name = "RankingMine"
	body.add_child(_ranking_mine)
	_ranking_body = _add_list(body, "RankingList", 4)
	_show_only(_ranking_body, LOADING_TEXT)
	var first := bracket
	var request := _request
	var mine: Dictionary = await ApiClient.ranking.mine()
	if mine.ok and mine.data is Dictionary:
		show_ranking_mine(mine.data)
		if first.is_empty():
			first = str(mine.data.get("bracket", "todos"))
	if request != _request or not is_instance_valid(_ranking_body):
		return   # a range was already picked, or the window closed
	await _load_ranking(first if not first.is_empty() else "todos")


func _load_ranking(bracket: String) -> void:
	_request += 1
	var request := _request
	PixelUI.mark_tab(_tabs, bracket)
	_show_only(_ranking_body, LOADING_TEXT)
	var answer: Dictionary = await ApiClient.ranking.table(bracket)
	if request != _request or not is_instance_valid(_ranking_body):
		return
	if answer.ok and answer.data is Dictionary:
		show_ranking(answer.data)
	else:
		_show_only(_ranking_body, str(answer.error))


static func bracket_title(key: String) -> String:
	for entry in RANKING_BRACKETS:
		if entry[0] == key:
			return "todos os níveis" if key == "todos" else "níveis %s" % entry[1]
	return key


func show_ranking_mine(data: Dictionary) -> void:
	if not is_instance_valid(_ranking_mine):
		return
	var position: Variant = data.get("position")
	var overall: Variant = data.get("overall")
	if position == null:
		_ranking_mine.text = ""
		return
	_ranking_mine.text = "Você está em %dº lugar em %s e em %dº no geral." % [int(position), bracket_title(str(data.get("bracket", ""))), int(overall if overall != null else position)]


func show_ranking(data: Dictionary) -> void:
	if not is_instance_valid(_ranking_body):
		return
	PixelUI.clear(_ranking_body)
	var bracket := str(data.get("bracket", "todos"))
	_ranking_body.add_child(PixelUI.make_label("Classificação de %s" % bracket_title(bracket), 15, PixelUI.LIGHT_TEXT, false))
	var items: Array = data.get("items", [])
	if items.is_empty():
		_ranking_body.add_child(PixelUI.make_label("Ninguém nessa faixa de nível ainda.", 14, PixelUI.MUTED_TEXT, true))
		return
	var own_id := _own_id()
	for p in items:
		var place := int(p.get("position", 0))
		var card := IconCard.for_player(p, "%dº" % place, int(p.get("playerId", 0)) == own_id, IconCard.place_color(place))
		card.name = "RankingRow_%d" % place
		_ranking_body.add_child(card)
