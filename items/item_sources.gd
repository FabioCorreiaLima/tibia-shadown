class_name ItemSources
extends RefCounted
## Where each item comes from: the shops that sell it and the monsters and
## bosses that drop it, as the server says.

## Item id -> {stage title: [monsters]}, and item id -> [stage titles] for bosses.
static var _monsters: Dictionary = {}
static var _bosses: Dictionary = {}
static var _loading := false


## Asks the server once; returns whether there is something new to show.
static func refresh() -> bool:
	if _loading or not _monsters.is_empty():
		return false
	_loading = true
	var answer: Dictionary = await ApiClient.stages.drops()
	_loading = false
	if answer.ok and answer.data is Dictionary:
		apply(answer.data)
	return true


## Turns the server's list of stages into one of items.
static func apply(data: Dictionary) -> void:
	_monsters = {}
	_bosses = {}
	for stage: Dictionary in data.get("stages", []):
		var title := BossRegistry.stage_title(str(stage.get("stageId", "")))
		for monster: Dictionary in stage.get("monsters", []):
			for item_id in monster.get("items", []):
				var places: Dictionary = _monsters.get_or_add(str(item_id), {})
				places.get_or_add(title, []).append(str(monster.get("name", "")))
		for item_id in stage.get("boss", []):
			_bosses.get_or_add(str(item_id), []).append(title)


## One place per line.
static func text(item_id: String) -> String:
	var lines: Array[String] = []
	var shops := ItemDatabase.sellers(item_id)
	if not shops.is_empty():
		lines.append("Loja: %s, por %d de ouro." % [", ".join(shops), int(ItemDatabase.get_item(item_id).get("price", 0))])
	var places: Dictionary = _monsters.get(item_id, {})
	for title: String in places:
		lines.append("%s: %s." % [title, ", ".join(places[title])])
	if _bosses.has(item_id):
		lines.append("Chefe de %s." % ", ".join(_bosses[item_id]))
	if _loading and _monsters.is_empty():
		lines.append("Procurando nas caçadas...")
	if lines.is_empty():
		return "Sem resposta do servidor sobre onde esse item cai." if _monsters.is_empty() else "Ainda não aparece em lojas nem caçadas."
	return "Onde conseguir:\n" + "\n".join(lines)
