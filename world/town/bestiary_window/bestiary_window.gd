class_name BestiaryWindow
extends TownWindow
## Bestiary window: how many of each monster the character beat, the prizes for
## it and, in another tab, every boss, where it lives and its story.

const TABS := [["monsters", "Monstros"], ["bosses", "Chefões"]]

var _list: PagedList
var _balance: Label
var _tab := "monsters"
var _busy := false


func open_bestiary() -> void:
	var book: Dictionary = _hub.desk.open_modal("Bestiário", "O Caçador Davi paga por cada monstro que você conhece a fundo", Vector2(620, 820))
	var body: VBoxContainer = book["body"]
	_tab = "monsters"
	_busy = false
	var tabs := PixelUI.make_tabs(TABS, _tab, "BestiaryTab", _show_tab)
	body.add_child(tabs)
	_balance = _add_balance(body, "gem", "BestiaryGems")
	_list = PagedList.new("BestiaryList")
	_list.tiles.columns = 1
	body.add_child(_list)
	_show_tab(_tab)
	_load()


## What the last hunts added may have come after the town was read.
func _load() -> void:
	var list := _list
	await ApiClient.bestiary.refresh()
	if list == _list and is_instance_valid(list) and _tab == "monsters":
		_fill(false)


func _show_tab(tab: String) -> void:
	_tab = tab
	_fill(true)


func _fill(from_start: bool) -> void:
	_balance.text = _gems_text()
	if _tab == "bosses":
		_list.fill(BossRegistry.all(), _boss_card, "", from_start)
	else:
		_list.fill(_monsters(), _monster_card, LOADING_TEXT, from_start)


## Who has a prize waiting comes first, then who was hunted the most.
static func _monsters() -> Array:
	var ids: Array = ApiClient.bestiary.monsters.keys()
	var place := {}
	for id: String in ids:
		place[id] = [0 if ApiClient.bestiary.has_prize(id) else 1, -ApiClient.bestiary.kills_of(id), place.size()]
	ids.sort_custom(func(a: String, b: String) -> bool: return place[a] < place[b])
	return ids


func _monster_card(id: String) -> IconCard:
	var bestiary := ApiClient.bestiary
	var monster: Dictionary = bestiary.monsters[id]
	var card := IconCard.new(PixelUI.make_icon(StageCreatures.picture_by_id(id), 64.0), str(monster["name"]), PixelUI.GOLD)
	card.name = "Monster_%s" % id
	var bonus := bestiary.damage_percent(id)
	card.add_text("Você causa +%d%% de dano nele" % bonus if bonus > 0 else "Vive em fases de nível %d ou mais" % int(monster["level"]),
		IconCard.GOOD if bonus > 0 else PixelUI.MUTED_TEXT)
	var step := bestiary.reached(id)
	if step < bestiary.steps.size():
		var next: Dictionary = bestiary.steps[step]
		card.add_bar(bestiary.kills_of(id), int(next["kills"]))
		card.add_text("Próximo: +%d%% de dano, %d de ouro e %s" % [int(next["damagePercent"]), int(monster["gold"][step]), _gems(int(next["gems"]))])
	else:
		card.add_text("Completo: %d abates" % bestiary.kills_of(id), PixelUI.GOLD)
	if bestiary.has_prize(id):
		card.set_outline(PixelUI.GOLD)
		var prize := bestiary.waiting(id)
		card.add_price("gold", prize["gold"], prize["gold"])
		card.add_price("gem", prize["gems"], prize["gems"])
		var button := PixelUI.make_button("Pegar", Vector2.ZERO, true)
		button.name = "Claim_%s" % id
		button.pressed.connect(_claim.bind(id, button))
		card.add_action(button)
	return card


static func _gems(amount: int) -> String:
	return PixelUI.count_text(amount, "gema", "gemas")


func _claim(id: String, button: Button) -> void:
	if _busy:
		return
	_busy = true
	button.disabled = true
	var answer: Dictionary = await ApiClient.bestiary.claim(id)
	_busy = false
	if answer.ok:
		var gained: Dictionary = answer.data["gained"]
		Toasts.say(_hub, "Você recebeu %d de ouro e %s." % [int(gained["gold"]), _gems(int(gained["gems"]))], PixelUI.GREEN)
	else:
		Toasts.say(_hub, str(answer.error), PixelUI.ERROR_TEXT)
	if is_instance_valid(_list):
		_fill(false)


func _boss_card(boss: BossData) -> IconCard:
	var face := PixelUI.make_icon(boss.portrait, 96.0)
	if face.texture == null and boss.sprite_frames != null:
		for anim in ["idle", "idledown"]:
			if boss.sprite_frames.has_animation(anim):
				face.texture = boss.sprite_frames.get_frame_texture(anim, 0)
				break
	var card := IconCard.new(face, boss.display_name, PixelUI.GOLD)
	card.name = "Boss_%s" % boss.enemy_id
	card.add_text(boss.title)
	card.add_text("Onde: %s\nVida: %d   Fases: %d" % [BossRegistry.stage_title(boss.stage_id), int(boss.max_health), boss.phases.size()], PixelUI.LIGHT_TEXT)
	if not boss.lore.is_empty():
		card.add_text(boss.lore)
	return card
