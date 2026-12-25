extends RefCounted
## The pages of docs/catalogo, written from the game's own files. The tool
## build_catalog.gd saves them and tests/docs_catalog_test.gd warns when one is old.

const FOLDER := "res://docs/catalogo/%s.md"
const NOTE := "Página gerada dos dados do jogo por `tools/docs/build_catalog.gd`. Não edite à mão: rode a ferramenta de novo.\n"
const VOCATIONS := ["knight", "paladin", "sorcerer", "druid"]
const VOCATION_PATH := "res://entities/player/vocations/%s.tres"
const SHARED_SPELLS := "res://abilities/spells/shared/"
const SPELL_COLUMNS: Array[String] = ["Magia", "Nível", "Tipo", "Elemento", "Dano", "Cura", "Recarga (s)", "Suprema de"]
const TALENTS := "res://data/talents/talent_tree.json"
const CATEGORIES := {"weapon": "Armas e munição", "armor": "Armaduras e escudos", "accessory": "Acessórios",
	"material": "Materiais e chaves", "consumable": "Poções e ferramentas"}
const NATURES := {&"fire": "Fogo", &"ice": "Gelo", &"water": "Água", &"earth": "Terra", &"storm": "Tempestade",
	&"light": "Luz", &"undead": "Morto-vivo", &"armored": "Blindado", &"beast": "Fera"}
const CASTS := {
	SpellData.CastType.TARGET: "Alvo", SpellData.CastType.AREA: "Área", SpellData.CastType.WAVE: "Onda",
	SpellData.CastType.PROJECTILE: "Disparo", SpellData.CastType.BUFF: "Reforço", SpellData.CastType.STANCE: "Postura",
	SpellData.CastType.CHAIN: "Corrente", SpellData.CastType.GRENADE: "Granada", SpellData.CastType.FIELD: "Campo",
	SpellData.CastType.PASSIVE: "Sempre ativa", SpellData.CastType.SUMMON: "Companheiro",
}


## File name -> text of every page.
static func all() -> Dictionary[String, String]:
	return {"itens": _items(), "fases": _stages(), "monstros": _monsters(), "chefes": _bosses(), "magias": _spells(), "talentos": _talents()}


static func _page(title: String, about: String) -> PackedStringArray:
	return ["# %s\n" % title, NOTE, about + "\n"]


static func _table(columns: Array, rows: Array) -> String:
	var lines: PackedStringArray = [_row(columns), _row(columns.map(func(_c: String) -> String: return "---"))]
	for row: Array in rows:
		lines.append(_row(row))
	return "\n".join(lines) + "\n"


static func _row(cells: Array) -> String:
	return "| %s |" % " | ".join(cells.map(func(cell: Variant) -> String: return _cell(cell)))


static func _cell(value: Variant) -> String:
	if value is float:
		return String.num(value, 1).trim_suffix(".0")
	return str(value).replace("|", "/").replace("\n", " ")


static func _items() -> String:
	var page := _page("Itens", "%d itens. Ataque, defesa e armadura são os da peça comum; a raridade de cada peça soma por cima.\nO que cada monstro solta está no jogo, em \"Catálogo de itens\"." % ItemDatabase.all_ids().size())
	for category: String in CATEGORIES:
		var rows := []
		for id: String in ItemDatabase.all_ids():
			if ItemDatabase.category(id) == category:
				rows.append(_item_row(id))
		rows.sort_custom(func(a: Array, b: Array) -> bool: return _order(a[1], a[2], a[0]) < _order(b[1], b[2], b[0]))
		page.append("## %s\n" % CATEGORIES[category])
		page.append(_table(["Item", "Tipo", "Nível", "Vocação", "Ataque", "Defesa", "Elemento", "Bônus", "Protege de", "Compra", "Venda", "Pó"], rows))
	return "\n".join(page)


static func _item_row(id: String) -> Array:
	var item := ItemDatabase.get_item(id)
	var element := Elements.KEYS.find(str(item.get("element", "")))
	return [item["name"], ItemDatabase.type_name(id), int(item.get("level", 1)), ItemDatabase.vocation_text(id),
		_number(item, "attack"), _number(item, "defense") if item.has("defense") else _number(item, "armor"),
		Elements.NAMES[element] if element >= 0 else "", str(item.get("bonus", item.get("effect", ""))),
		Elements.shares_text(item.get("protects", {})), int(item.get("price", 0)), int(item.get("sell", 0)), ItemDatabase.dust(id)]


static func _number(item: Dictionary, key: String) -> String:
	return str(int(item[key])) if item.has(key) else ""


static func _stages() -> String:
	var stages: Array = StageRegistry.all().duplicate()
	stages.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _order("", a["level"], a["title"]) < _order("", b["level"], b["title"]))
	var page := _page("Fases", "%d fases, da menor para a maior exigência de nível." % stages.size())
	page.append(_table(["Fase", "Nível", "Chefe", "Monstros"], stages.map(_stage_row)))
	return "\n".join(page)


static func _stage_row(stage: Dictionary) -> Array:
	var boss: BossData = BossRegistry.for_stage(stage)
	var names: Array = _creatures().monsters(stage["id"]).map(func(m: Dictionary) -> String: return m["name"])
	return [stage["title"], int(stage["level"]), boss.display_name if boss != null else "", ", ".join(names)]


static func _monsters() -> String:
	var found := {}
	for stage: Dictionary in StageRegistry.all():
		for monster: Dictionary in _creatures().monsters(stage["id"]):
			if not found.has(monster["id"]):
				found[monster["id"]] = {"name": monster["name"], "nature": monster["nature"], "stages": []}
			found[monster["id"]]["stages"].append(stage["title"])
	var rows := []
	for monster: Dictionary in found.values():
		var kind: Dictionary = EnemyNature.KINDS[monster["nature"]]
		rows.append([monster["name"], NATURES[monster["nature"]], Elements.NAMES[kind["attack"]],
			Elements.names_in(kind["resistances"], false), Elements.names_in(kind["resistances"], true), ", ".join(monster["stages"])])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var page := _page("Monstros", "%d monstros. A vida e o golpe dependem do nível da fase (`world/stages/stage_balance.gd`).\nCada um leva %d%% menos dano do que resiste e %d%% mais do que teme." % [
		rows.size(), roundi(EnemyNature.RESISTS * 100.0), roundi(-EnemyNature.SUFFERS * 100.0)])
	page.append(_table(["Monstro", "Natureza", "Ataca com", "Resiste a", "Fraco contra", "Fases"], rows))
	return "\n".join(page)


static func _bosses() -> String:
	var bosses := BossRegistry.all()
	var page := _page("Chefes", "%d chefes. A vida é a do perigo normal." % bosses.size())
	var rows := bosses.map(func(boss: BossData) -> Array: return [boss.display_name, BossRegistry.stage_title(boss.stage_id),
		boss.max_health, boss.defense, boss.phases.size(), _resisted(boss, false), _resisted(boss, true)])
	page.append(_table(["Chefe", "Fase", "Vida", "Defesa", "Etapas da luta", "Resiste a", "Fraco contra"], rows))
	page.append("## Histórias\n")
	for boss in bosses:
		page.append("- **%s**, %s: %s" % [boss.display_name, boss.title, boss.lore.replace("\n", " ")])
	return "\n".join(page) + "\n"


static func _resisted(boss: BossData, weak: bool) -> String:
	var parts: PackedStringArray = []
	for element: int in boss.resistances:
		if (boss.resistances[element] < 0.0) == weak:
			parts.append("%s %d%%" % [Elements.NAMES[element], roundi(absf(boss.resistances[element]) * 100.0)])
	return ", ".join(parts)


static func _spells() -> String:
	var page := _page("Vocações e magias", "O nível é o do personagem. Na partida ninguém começa com magia: elas aparecem para escolher.\nOs números são os dos arquivos do jogo; a tabela `home_spells` do banco pode ajustá-los.")
	for id: String in VOCATIONS:
		var vocation: VocationData = load(VOCATION_PATH % id)
		page.append("## %s\n" % ItemDatabase.VOCATION_NAMES[id])
		page.append("Vida %d no nível 1 e %d no 100. Velocidade %d.\n" % [vocation.health_at(1), vocation.health_at(100), vocation.movement_speed])
		page.append(_table(SPELL_COLUMNS, _spells_of(vocation, false).map(_spell_row)))
	page.append("## Suporte de todas as vocações\n")
	page.append(_table(SPELL_COLUMNS, _spells_of(load(VOCATION_PATH % VOCATIONS[0]), true).map(_spell_row)))
	return "\n".join(page)


## The spells of its own, or the ones it shares with the others.
static func _spells_of(vocation: VocationData, shared: bool) -> Array[SpellData]:
	return vocation.spells.filter(func(spell: SpellData) -> bool: return spell.resource_path.begins_with(SHARED_SPELLS) == shared)


static func _spell_row(spell: SpellData) -> Array:
	var grows := "%s + %s" % [spell.evolves_from.display_name, spell.evolves_with.display_name] if spell.is_supreme() else ""
	return [spell.display_name, spell.level_required, CASTS[spell.cast_type], Elements.NAMES[spell.element],
		_unless_zero(spell.damage), "%d%%" % roundi(spell.heal_share * 100.0) if spell.heal_share > 0.0 else "",
		"" if spell.is_always_on() else _cell(spell.cooldown), grows]


static func _unless_zero(value: float) -> String:
	return _cell(value) if value > 0.0 else ""


static func _talents() -> String:
	var tree: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TALENTS))
	var titles := {}
	for node: Dictionary in tree["nodes"]:
		titles[node["id"]] = node["title"]
	var page := _page("Talentos", "%d talentos, iguais para todas as vocações. Um ponto a cada %d níveis." % [tree["nodes"].size(), int(tree["points_per_levels"])])
	page.append(_table(["Talento", "O que faz", "Nível", "Pontos", "Depois de"], tree["nodes"].map(func(node: Dictionary) -> Array:
		return [node["title"], node["desc"], int(node["level"]), int(node["cost"]), titles.get(node["parent"], "")])))
	return "\n".join(page)


## What to sort by: the kind, then the level, then the name.
static func _order(kind: String, level: int, title: String) -> String:
	return "%s|%04d|%s" % [kind, level, title]


## Loaded only when asked: it needs the autoloads, which don't exist yet when a tool script is read.
static func _creatures() -> GDScript:
	return load("res://entities/enemies/stage_creatures/stage_creatures.gd")
