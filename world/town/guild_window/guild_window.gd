class_name GuildWindow
extends TownWindow
## Guild window: create, find and join guilds, and manage members and requests.


var _guild_body: VBoxContainer
var _status: Label
## True while a guild action waits for the server, so a double click sends one request.
var _guild_acting := false


func open_guild() -> void:
	var shell: Dictionary = _hub.desk.open_modal("Guilda", "", Vector2(560, 760))
	_guild_body = _add_list(shell["body"], "GuildBody")
	_status = PixelUI.make_label("", 14, Color("#FFCF7A"), true)
	_status.name = "GuildStatus"
	_status.visible = false
	shell["body"].add_child(_status)
	_guild_acting = false
	_show_only(_guild_body, LOADING_TEXT)
	var answer: Dictionary = await ApiClient.guilds.mine()
	if not is_instance_valid(_guild_body):
		return
	if answer.ok and answer.data is Dictionary:
		show_guild_view(answer.data)
	else:
		_show_only(_guild_body, str(answer.error))


## Runs one guild action; the server answers with the new view, or an error code.
func _guild_action(action: Callable) -> void:
	if _guild_acting:
		return
	_guild_acting = true
	var answer: Dictionary = await action.call()
	_guild_acting = false
	if not is_instance_valid(_guild_body):
		return
	if answer.ok and answer.data is Dictionary:
		show_guild_view(answer.data)
	else:
		_say(str(answer.error))


func _confirm(title: String, question: String, yes_text: String, action: Callable) -> void:
	ConfirmDialog.ask(_hub, title, question, yes_text, _guild_action.bind(action))


func _say(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()


## Fills the guild window from the server's view of the character's guild.
func show_guild_view(view: Dictionary) -> void:
	if not is_instance_valid(_guild_body):
		return
	PixelUI.clear(_guild_body)
	_say("")
	var rules: Dictionary = view.get("rules", {}) if view.get("rules") is Dictionary else {}
	if view.get("guild") is Dictionary:
		_show_own_guild(view, rules)
	elif view.get("pendingRequest") is Dictionary:
		_show_pending_request(view["pendingRequest"])
	else:
		var locked := ApiClient.unlocks.locked_text(UnlocksApi.GUILD)
		_guild_body.add_child(PixelUI.make_label("Você não está numa guilda. Procure uma para pedir entrada ou funde a sua." if locked.is_empty() else locked, 14, PixelUI.MUTED_TEXT, true))
		_add_search()
		if locked.is_empty():
			_add_founding_form(rules)


func _show_own_guild(view: Dictionary, rules: Dictionary) -> void:
	var guild: Dictionary = view["guild"]
	var is_leader := str(view.get("role", "member")) == "leader"
	var about := _guild_card(guild)
	if not str(guild.get("description", "")).is_empty():
		about.add_text(str(guild["description"]))
	about.add_text("Líder: %s" % guild.get("leaderName", ""), PixelUI.LIGHT_TEXT)
	_guild_body.add_child(about)
	_guild_body.add_child(PixelUI.make_label("Membros (%d/%d)" % [int(guild.get("members", 0)), int(rules.get("maxMembers", 30))], 18, PixelUI.GOLD, false))
	var members := VBoxContainer.new()
	members.name = "GuildMembers"
	members.add_theme_constant_override("separation", 6)
	_guild_body.add_child(members)
	for member in view.get("members", []):
		members.add_child(_member_card(member, is_leader))
	var requests: Array = view.get("requests", [])
	if is_leader and not requests.is_empty():
		_guild_body.add_child(PixelUI.make_label("Pedidos para entrar", 15, PixelUI.GOLD, false))
		for request in requests:
			_guild_body.add_child(_request_card(request))
	var leave := PixelUI.make_button("Sair da guilda", Vector2(0, 42), false)
	leave.name = "GuildLeave"
	leave.pressed.connect(_confirm.bind("Sair da guilda", "Sair da guilda %s? Para voltar, você precisa pedir entrada de novo." % guild.get("name", ""), "Sair", ApiClient.guilds.leave))
	_guild_body.add_child(leave)


## A guild by its picture and name.
func _guild_card(guild: Dictionary) -> IconCard:
	return IconCard.for_art("guild", str(guild.get("name", "")))


## One member of the guild; the leader also gets a button to remove the others.
func _member_card(member: Dictionary, can_remove: bool) -> IconCard:
	var member_leads := str(member.get("role", "")) == "leader"
	var card := IconCard.for_player(member, "Líder" if member_leads else "", int(member.get("playerId", 0)) == _own_id(), PixelUI.GOLD)
	if can_remove and not member_leads:
		var member_id := int(member.get("playerId", 0))
		var kick := PixelUI.make_button("Tirar", Vector2(90, 36), false)
		kick.name = "GuildRemove_%d" % member_id
		kick.pressed.connect(_confirm.bind("Tirar da guilda", "Tirar %s da guilda?" % member.get("name", ""), "Tirar", ApiClient.guilds.remove_member.bind(member_id)))
		card.add_action(kick)
	return card


## Someone asking to join, with the leader's two answers.
func _request_card(request: Dictionary) -> IconCard:
	var card := IconCard.for_player(request, "", false)
	var request_id := int(request.get("id", 0))
	var answers: Array[Button] = []
	for accept: bool in [true, false]:
		var btn := PixelUI.make_button("Aceitar" if accept else "Recusar", Vector2.ZERO, accept)
		btn.name = "Guild%s_%d" % ["Accept" if accept else "Reject", request_id]
		btn.pressed.connect(_guild_action.bind(ApiClient.guilds.answer_request.bind(request_id, accept)))
		answers.append(btn)
	card.add_choices(answers[0], answers[1])
	return card


func _show_pending_request(pending: Dictionary) -> void:
	_guild_body.add_child(PixelUI.make_label("Você pediu para entrar em %s. O líder ainda não respondeu." % pending.get("guildName", ""), 15, PixelUI.LIGHT_TEXT, true))
	var cancel := PixelUI.make_button("Cancelar pedido", Vector2(0, 42), false)
	cancel.name = "GuildCancelRequest"
	cancel.pressed.connect(_guild_action.bind(ApiClient.guilds.cancel_request))
	_guild_body.add_child(cancel)


func _add_search() -> void:
	var results := VBoxContainer.new()
	results.name = "GuildResults"
	results.add_theme_constant_override("separation", 6)
	var search := func(text: String) -> void:
		_show_only(results, LOADING_TEXT)
		var answer: Dictionary = await ApiClient.guilds.find(text.strip_edges())
		if not is_instance_valid(results):
			return
		if answer.ok and answer.data is Dictionary:
			show_guild_results(results, answer.data.get("items", []))
		else:
			_show_only(results, str(answer.error))
	_guild_body.add_child(PixelUI.make_search("Guild", "Nome da guilda", search, 20))
	_guild_body.add_child(results)
	search.call("")


func _add_founding_form(rules: Dictionary) -> void:
	_guild_body.add_child(PixelUI.with_icon("gem", PixelUI.make_label("Fundar uma guilda (%d gemas)" % int(rules.get("createCost", 20)), 15, PixelUI.GOLD, false)))
	var name_input := LineEdit.new()
	name_input.name = "GuildNewName"
	name_input.placeholder_text = "Nome, de 3 a 20 letras"
	name_input.max_length = int(rules.get("nameMax", 20))
	name_input.custom_minimum_size = Vector2(0, 42)
	_guild_body.add_child(name_input)
	var desc_input := LineEdit.new()
	desc_input.name = "GuildNewDescription"
	desc_input.placeholder_text = "Uma frase sobre a guilda (opcional)"
	desc_input.max_length = int(rules.get("descriptionMax", 200))
	desc_input.custom_minimum_size = Vector2(0, 42)
	_guild_body.add_child(desc_input)
	var found := PixelUI.make_button("Fundar guilda", Vector2(0, 44), true)
	found.name = "GuildCreate"
	found.pressed.connect(func() -> void: _guild_action(ApiClient.guilds.create.bind(name_input.text, desc_input.text)))
	_guild_body.add_child(found)


func show_guild_results(results: VBoxContainer, items: Array) -> void:
	PixelUI.clear(results)
	if items.is_empty():
		_show_only(results, "Nenhuma guilda encontrada.")
		return
	for g in items:
		var card := _guild_card(g)
		card.add_text(PixelUI.count_text(int(g.get("members", 0)), "membro", "membros"))
		results.add_child(card)
		if not ApiClient.unlocks.is_unlocked(UnlocksApi.GUILD):
			continue
		var guild_id := int(g.get("id", 0))
		var ask := PixelUI.make_button("Pedir entrada", Vector2(150, 36), false)
		ask.name = "GuildAsk_%d" % guild_id
		ask.pressed.connect(_guild_action.bind(ApiClient.guilds.ask_in.bind(guild_id)))
		card.add_action(ask)
