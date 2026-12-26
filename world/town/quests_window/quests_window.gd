class_name QuestsWindow
extends ServiceWindow
## The story of Mestra Iara: the chapter being played with its prize, the ones
## that come next and, to read again, the ones already done.

## How many of the next chapters show their names.
const NEXT_SHOWN := 3
const PICTURE := 72.0


func open_quests() -> void:
	_open_service("Quests", "Missões", "A história de Sombraval, contada pela Mestra Iara",
		"Um capítulo de cada vez. O que você já fez antes também conta.")
	_load(ApiClient.quests.refresh, not ApiClient.quests.chapters.is_empty())


func _fill_list() -> void:
	var quests := ApiClient.quests
	if quests.chapters.is_empty():
		return
	if quests.current().is_empty():
		_list.add_child(PixelUI.make_label("Você terminou a história. Obrigada, diz Mestra Iara.", 16, PixelUI.GOLD, true))
	else:
		_list.add_child(_current_card(quests.current()))
	var next := quests.chapters.slice(quests.done + 1, quests.done + 1 + NEXT_SHOWN)
	if not next.is_empty():
		_add_heading("Próximos capítulos")
		for chapter: Dictionary in next:
			_list.add_child(_card(chapter, quests.chapters.find(chapter), "Abre no nível %d" % int(chapter["requiredLevel"]), PixelUI.MUTED_TEXT))
	if quests.done > 0:
		_add_heading("Capítulos terminados: %d de %d" % [quests.done, quests.chapters.size()])
		for index in range(quests.done - 1, -1, -1):
			_list.add_child(_card(quests.chapters[index], index, str(quests.chapters[index]["description"]), PixelUI.LIGHT_TEXT))


func _current_card(chapter: Dictionary) -> IconCard:
	var card := _card(chapter, ApiClient.quests.done, str(chapter["description"]), PixelUI.LIGHT_TEXT)
	card.name = "CurrentQuest"
	card.set_outline(PixelUI.GOLD)
	card.add_text(goal_text(chapter), PixelUI.GOLD)
	card.add_bar(ApiClient.quests.progress, int(chapter["amount"]))
	var level := int(chapter["requiredLevel"])
	if PlayerInventory.player_level() < level:
		card.add_text("Pede nível %d." % level, IconCard.BAD)
	_add_reward(card, chapter["reward"])
	var button := PixelUI.make_button("Receber", Vector2.ZERO, true)
	button.name = "ClaimQuest"
	button.disabled = not ApiClient.quests.is_ready()
	button.pressed.connect(func() -> void:
		_request(button, ApiClient.quests.claim, func(_data: Dictionary) -> String:
			return "Capítulo terminado: %s." % chapter["title"]))
	card.add_action(button)
	return card


## What the chapter asks for, in one line.
static func goal_text(chapter: Dictionary) -> String:
	var amount := int(chapter["amount"])
	match str(chapter["kind"]):
		"kills":
			return "Derrote %d: %s" % [amount, chapter["targetName"]]
		"danger":
			return "Vença %s no perigo %d" % [chapter["targetName"], amount]
	return "Vença %s" % chapter["targetName"] if amount == 1 else "Vença %s %d vezes" % [chapter["targetName"], amount]


func _card(chapter: Dictionary, index: int, text: String, color: Color) -> IconCard:
	var target := str(chapter["target"])
	var texture := StageCreatures.picture_by_id(target) if chapter["kind"] == "kills" else StageRegistry.preview(target)
	var card := IconCard.new(PixelUI.make_icon(texture if texture != null else ArtIcons.texture("tasks"), PICTURE),
		"%d. %s" % [index + 1, chapter["title"]], PixelUI.GOLD)
	card.name = "Quest_%s" % chapter["key"]
	card.add_text(text, color)
	return card


func _add_reward(card: IconCard, reward: Dictionary) -> void:
	var pills := HFlowContainer.new()
	pills.add_theme_constant_override("h_separation", 6)
	pills.add_theme_constant_override("v_separation", 6)
	for prize: Array in [["gold", reward["gold"], "%d"], ["energy", reward["experience"], "%d de experiência"], ["battle", reward["training"], "%d de treino"]]:
		if int(prize[1]) > 0:
			pills.add_child(PixelUI.make_pill(prize[0], PixelUI.make_label(str(prize[2]) % int(prize[1]), 14, PixelUI.GOLD, false)))
	card.add_detail(pills)
	for item: Dictionary in reward["items"]:
		var item_id := str(item["id"])
		if ItemDatabase.has(item_id):
			var slot := IconCard.item_slot(item_id, int(item["qty"]), 44.0)
			slot.pressed.connect(func() -> void: ItemInfo.toggle(card, item_id))
			card.add_foot(slot)


func _add_heading(text: String) -> void:
	_list.add_child(PixelUI.make_label(text, 16, PixelUI.GOLD, false))
