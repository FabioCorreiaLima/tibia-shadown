class_name RankingWindow
extends TownWindow
## Ranking and loyalty windows: characters by level range and loyalty points.


var _ranking_body: VBoxContainer = null
var _ranking_mine: Label = null
## Grows with every range asked for, so a late answer to an older one is dropped.
var _request := 0

const RANKING_BRACKETS := [["todos", "Todos"], ["1-9", "1 a 9"], ["10-29", "10 a 29"], ["30-59", "30 a 59"], ["60+", "60+"]]


## How long the account has stayed with the town, and what that gives (Mestra Iara).
func open_loyalty() -> void:
	var shell: Dictionary = _hub.open_modal("Fidelidade", "Cada dia em que você joga conta para a sua conta toda", Vector2(520, 520))
	var body: VBoxContainer = shell["body"]
	var list := VBoxContainer.new()
	list.name = "LoyaltyInfo"
	list.add_theme_constant_override("separation", 8)
	body.add_child(list)
	var answer: Dictionary = await ApiClient.loyalty()
	if not is_instance_valid(list):
		return
	if answer.ok and answer.data is Dictionary:
		show_loyalty(list, answer.data)
	else:
		list.add_child(PixelUI.make_label("Não deu para ler a fidelidade agora.", 14, PixelUI.MUTED_TEXT, true))


func show_loyalty(list: VBoxContainer, data: Dictionary) -> void:
	for child in list.get_children():
		child.queue_free()
	var lines := loyalty_lines(data)
	for i in lines.size():
		var label := PixelUI.make_label(lines[i], 18 if i == 0 else 14, PixelUI.GOLD if i == 0 else PixelUI.MUTED_TEXT, true)
		label.name = "LoyaltyLine_%d" % i
		list.add_child(label)


## The lines of the loyalty window, in order: title, days, bonus, next level, today.
static func loyalty_lines(data: Dictionary) -> PackedStringArray:
	var days := int(data.get("days", 0))
	var lines := PackedStringArray()
	lines.append("%s (nível %d)" % [str(data.get("title", "")), int(data.get("level", 0))])
	lines.append("1 dia jogado" if days == 1 else "%d dias jogados" % days)
	var bonus := int(data.get("experienceBonusPercent", 0))
	lines.append("Ainda sem bônus de experiência nas fases." if bonus == 0 else "Você ganha %d%% a mais de experiência nas fases." % bonus)
	var next_at = data.get("nextLevelAt")
	if next_at == null:
		lines.append("Você chegou ao nível mais alto de fidelidade.")
	else:
		var left := int(next_at) - days
		lines.append("Faltam %s para virar %s." % ["1 dia" if left == 1 else "%d dias" % left, str(data.get("nextTitle", ""))])
	lines.append("Hoje já contou." if bool(data.get("playedToday", false)) else "Entre na cidade ou termine uma caçada para o dia de hoje contar.")
	return lines


## Opens the ranking on the active character's own level range when it is known.
func open_ranking(bracket: String = "") -> void:
	var shell: Dictionary = _hub.open_modal("Classificação", "Quem chegou mais longe em cada faixa de nível", Vector2(560, 800))
	var body: VBoxContainer = shell["body"]
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	body.add_child(tabs)
	for entry in RANKING_BRACKETS:
		var btn := PixelUI.make_button(entry[1], Vector2(0, 40), false)
		btn.name = "RankingBracket_%s" % entry[0]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: await _load_ranking(entry[0]))
		tabs.add_child(btn)
	_ranking_mine = PixelUI.make_label("", 14, PixelUI.GOLD, true)
	_ranking_mine.name = "RankingMine"
	body.add_child(_ranking_mine)
	_ranking_body = VBoxContainer.new()
	_ranking_body.name = "RankingList"
	_ranking_body.add_theme_constant_override("separation", 4)
	body.add_child(_ranking_body)
	var first := bracket
	var request := _request
	if ApiClient.has_active_player():
		var mine: Dictionary = await ApiClient.my_ranking()
		if mine.ok and mine.data is Dictionary:
			show_ranking_mine(mine.data)
			if first.is_empty():
				first = str(mine.data.get("bracket", "todos"))
	if request != _request:
		return   # a range was already picked while this one was being read
	await _load_ranking(first if not first.is_empty() else "todos")


func _load_ranking(bracket: String) -> void:
	_request += 1
	var request := _request
	var answer: Dictionary = await ApiClient.ranking(bracket)
	if request != _request:
		return
	if answer.ok and answer.data is Dictionary:
		show_ranking(answer.data)
	elif is_instance_valid(_ranking_body):
		for child in _ranking_body.get_children():
			child.queue_free()
		_ranking_body.add_child(PixelUI.make_label("Não deu para ler a classificação agora.", 14, PixelUI.MUTED_TEXT, true))


static func bracket_title(key: String) -> String:
	for entry in RANKING_BRACKETS:
		if entry[0] == key:
			return "todos os níveis" if key == "todos" else "níveis %s" % entry[1]
	return key


func show_ranking_mine(data: Dictionary) -> void:
	if not is_instance_valid(_ranking_mine):
		return
	var position = data.get("position")
	var overall = data.get("overall")
	if position == null:
		_ranking_mine.text = ""
		return
	_ranking_mine.text = "Você está em %dº lugar em %s e em %dº no geral." % [int(position), bracket_title(str(data.get("bracket", ""))), int(overall if overall != null else position)]


func show_ranking(data: Dictionary) -> void:
	if not is_instance_valid(_ranking_body):
		return
	# Take the old rows out now, so new rows keep their names (RankingRow_1...).
	for child in _ranking_body.get_children():
		_ranking_body.remove_child(child)
		child.queue_free()
	var bracket := str(data.get("bracket", "todos"))
	_ranking_body.add_child(PixelUI.make_label("Classificação de %s" % bracket_title(bracket), 15, PixelUI.LIGHT_TEXT, false))
	var items: Array = data.get("items", [])
	if items.is_empty():
		_ranking_body.add_child(PixelUI.make_label("Ninguém nessa faixa de nível ainda.", 14, PixelUI.MUTED_TEXT, true))
		return
	var own_id := _own_id()
	for p in items:
		var vocation := str(p.get("vocation", "")) if p.get("vocation") != null else ""
		var text := "%dº  %s, nível %d%s" % [int(p.get("position", 0)), p.get("name", ""), int(p.get("level", 1)), (", " + vocation) if not vocation.is_empty() else ""]
		var label := PixelUI.make_label(text, 14, PixelUI.GOLD if int(p.get("playerId", 0)) == own_id else PixelUI.LIGHT_TEXT, false)
		label.name = "RankingRow_%d" % int(p.get("position", 0))
		_ranking_body.add_child(label)
