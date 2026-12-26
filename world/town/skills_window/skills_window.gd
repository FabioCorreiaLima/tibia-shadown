class_name SkillsWindow
extends ServiceWindow
## Where training points are spent: attack and defense, one step at a time.

## [skill, picture (ArtIcons), title, what it does now, what the next step does]
const SKILLS := [
	[SkillsApi.ATTACK, "duel", "Ataque", "Você causa +%s de dano", "Próximo passo: +%s"],
	[SkillsApi.DEFENSE, "defense", "Defesa", "Você recebe -%s de dano", "Próximo passo: -%s"],
]
const NOTE := "Os pontos vêm das fases, do campo de treino e das missões. Nas fases, mais monstros abatidos e mais perigo dão mais pontos."


func open_skills() -> void:
	_open_service("Skills", "Treino", "Pontos de treino sobem o ataque e a defesa", NOTE, "battle")
	_load(ApiClient.skills.refresh, not ApiClient.skills.skills.is_empty())


func _refresh() -> void:
	super._refresh()
	if is_instance_valid(_balance):
		_balance.text = "Seus pontos: %d" % ApiClient.skills.points


func _fill_list() -> void:
	for entry: Array in SKILLS:
		var skill: Dictionary = ApiClient.skills.skills.get(entry[0], {})
		if not skill.is_empty():
			_list.add_child(_card(entry, skill))


func _card(entry: Array, skill: Dictionary) -> IconCard:
	var card := IconCard.for_art(entry[1], entry[2])
	card.name = "Skill_%s" % entry[0]
	card.add_text(str(entry[3]) % SkillsApi.percent_text(float(skill["percent"])), IconCard.GOOD)
	card.add_bar(int(skill["step"]), int(skill["steps"]))
	if skill.get("cost") == null:
		card.add_text("No máximo.", PixelUI.GOLD)
		return card
	var cost := int(skill["cost"])
	card.add_text(str(entry[4]) % SkillsApi.percent_text(float(skill["nextPercent"])))
	card.add_price("battle", cost, ApiClient.skills.points)
	var button := PixelUI.make_button("Treinar", Vector2.ZERO, true)
	button.name = "Train_%s" % entry[0]
	button.disabled = ApiClient.skills.points < cost
	button.pressed.connect(func() -> void:
		_request(button, ApiClient.skills.train.bind(entry[0]), func(_data: Dictionary) -> String:
			return "%s subiu um passo." % entry[2]))
	card.add_action(button)
	return card
