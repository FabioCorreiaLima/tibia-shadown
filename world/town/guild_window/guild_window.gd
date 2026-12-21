class_name GuildWindow
extends RefCounted
## Guild window: create, find and join guilds, and manage members and requests.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _hub: Node


## True while a guild action waits for the server, so a double click sends one request.
var _guild_acting := false


func _init(hub: Node) -> void:
	_hub = hub


var _guild_body: VBoxContainer = null


static func guild_error_text(code: String) -> String:
	match code:
		"NOT_ENOUGH_GEMS":
			return "Você não tem gemas suficientes para fundar uma guilda."
		"GUILD_NAME_INVALID":
			return "O nome precisa ter de 3 a 20 letras, números ou espaços."
		"GUILD_NAME_TAKEN":
			return "Já existe uma guilda com esse nome."
		"ALREADY_IN_GUILD":
			return "Esse personagem já está numa guilda."
		"REQUEST_EXISTS":
			return "Você já pediu para entrar numa guilda. Cancele o pedido antes de pedir outra."
		"GUILD_FULL":
			return "Essa guilda está cheia."
		"NOT_GUILD_LEADER":
			return "Só o líder da guilda pode fazer isso."
	return "Não deu agora. Tente de novo em instantes."


func open_guild() -> void:
	var shell: Dictionary = _hub.open_modal("Guilda", "", Vector2(560, 760))
	_guild_body = shell["body"]
	_guild_body.name = "GuildBody"
	_guild_body.add_child(PixelUI.make_label("Carregando...", 15, PixelUI.MUTED_TEXT, false))
	var answer: Dictionary = await ApiClient.guild_info()
	if not is_instance_valid(_guild_body):
		return
	if answer.ok and answer.data is Dictionary:
		show_guild_view(answer.data)
	else:
		_guild_message(str(answer.get("error", "Não deu para abrir as guildas agora.")))


func _guild_message(text: String) -> void:
	for child in _guild_body.get_children():
		child.queue_free()
	_guild_body.add_child(PixelUI.make_label(text, 15, PixelUI.LIGHT_TEXT, true))


## Runs one guild action; the server answers with the new view, or an error code.
func _guild_action(call: Callable, status: Label) -> void:
	if _guild_acting:
		return
	_guild_acting = true
	var answer: Dictionary = await call.call()
	_guild_acting = false
	if not is_instance_valid(_guild_body):
		return
	if answer.ok and answer.data is Dictionary:
		show_guild_view(answer.data)
	elif is_instance_valid(status):
		status.text = guild_error_text(str(answer.get("code", "")))


## Fills the guild window from the server's view of the character's guild.
func show_guild_view(view: Dictionary) -> void:
	if _guild_body == null or not is_instance_valid(_guild_body):
		return
	for child in _guild_body.get_children():
		child.queue_free()
	var status := PixelUI.make_label("", 14, Color("#FFCF7A"), true)
	status.name = "GuildStatus"
	var rules: Dictionary = view.get("rules", {}) if view.get("rules") is Dictionary else {}
	var guild: Variant = view.get("guild")
	if guild is Dictionary:
		var role := str(view.get("role", "member"))
		_guild_body.add_child(PixelUI.make_label(str(guild.get("name", "")), 20, PixelUI.GOLD, false))
		if not str(guild.get("description", "")).is_empty():
			_guild_body.add_child(PixelUI.make_label(str(guild["description"]), 14, PixelUI.MUTED_TEXT, true))
		_guild_body.add_child(PixelUI.make_label("Líder: %s. %d de %d membros." % [guild.get("leaderName", ""), int(guild.get("members", 0)), int(rules.get("maxMembers", 30))], 14, PixelUI.LIGHT_TEXT, true))
		var members := VBoxContainer.new()
		members.name = "GuildMembers"
		_guild_body.add_child(members)
		for m in view.get("members", []):
			var row := HBoxContainer.new()
			var text := "%s, nível %d%s" % [m.get("name", ""), int(m.get("level", 1)), " (líder)" if str(m.get("role", "")) == "leader" else ""]
			var label := PixelUI.make_label(text, 14, PixelUI.LIGHT_TEXT, true)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			if role == "leader" and str(m.get("role", "")) != "leader":
				var kick := PixelUI.make_button("Tirar", Vector2(90, 36), false)
				kick.name = "GuildRemove_%d" % int(m.get("playerId", 0))
				var member_id := int(m.get("playerId", 0))
				kick.pressed.connect(func() -> void: _guild_action(func() -> Dictionary: return await ApiClient.remove_guild_member(member_id), status))
				row.add_child(kick)
			members.add_child(row)
		var requests: Array = view.get("requests", [])
		if role == "leader" and not requests.is_empty():
			_guild_body.add_child(PixelUI.make_label("Pedidos para entrar", 15, PixelUI.GOLD, false))
			for r in requests:
				var row := HBoxContainer.new()
				var label := PixelUI.make_label("%s, nível %d" % [r.get("name", ""), int(r.get("level", 1))], 14, PixelUI.LIGHT_TEXT, true)
				label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(label)
				var request_id := int(r.get("id", 0))
				for pair in [["Aceitar", true], ["Recusar", false]]:
					var btn := PixelUI.make_button(pair[0], Vector2(96, 36), pair[1])
					btn.name = "Guild%s_%d" % ["Accept" if pair[1] else "Reject", request_id]
					var accept: bool = pair[1]
					btn.pressed.connect(func() -> void: _guild_action(func() -> Dictionary: return await ApiClient.answer_guild_request(request_id, accept), status))
					row.add_child(btn)
				_guild_body.add_child(row)
		var leave := PixelUI.make_button("Sair da guilda", Vector2(0, 42), false)
		leave.name = "GuildLeave"
		leave.pressed.connect(func() -> void: _guild_action(func() -> Dictionary: return await ApiClient.leave_guild(), status))
		_guild_body.add_child(leave)
		_guild_body.add_child(status)
		return

	var pending: Variant = view.get("pendingRequest")
	if pending is Dictionary:
		_guild_body.add_child(PixelUI.make_label("Você pediu para entrar em %s. O líder ainda não respondeu." % pending.get("guildName", ""), 15, PixelUI.LIGHT_TEXT, true))
		var cancel := PixelUI.make_button("Cancelar pedido", Vector2(0, 42), false)
		cancel.name = "GuildCancelRequest"
		cancel.pressed.connect(func() -> void: _guild_action(func() -> Dictionary: return await ApiClient.cancel_guild_request(), status))
		_guild_body.add_child(cancel)
	else:
		_guild_body.add_child(PixelUI.make_label("Você não está numa guilda. Procure uma para pedir entrada ou funde a sua.", 14, PixelUI.MUTED_TEXT, true))
		var search_row := HBoxContainer.new()
		var search := LineEdit.new()
		search.name = "GuildSearch"
		search.placeholder_text = "Nome da guilda"
		search.max_length = 20
		search.custom_minimum_size = Vector2(0, 42)
		search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		search_row.add_child(search)
		var find := PixelUI.make_button("Buscar", Vector2(100, 42), false)
		find.name = "GuildFind"
		search_row.add_child(find)
		_guild_body.add_child(search_row)
		var results := VBoxContainer.new()
		results.name = "GuildResults"
		_guild_body.add_child(results)
		var run_search := func() -> void:
			var answer: Dictionary = await ApiClient.list_guilds(search.text.strip_edges())
			if not is_instance_valid(results):
				return
			show_guild_results(results, answer.data.get("items", []) if answer.ok and answer.data is Dictionary else [], status)
		find.pressed.connect(run_search)
		run_search.call()

		_guild_body.add_child(PixelUI.make_label("Fundar uma guilda (%d gemas)" % int(rules.get("createCost", 20)), 15, PixelUI.GOLD, false))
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
		found.pressed.connect(func() -> void: _guild_action(func() -> Dictionary: return await ApiClient.create_guild(name_input.text, desc_input.text), status))
		_guild_body.add_child(found)
	_guild_body.add_child(status)


func show_guild_results(results: VBoxContainer, items: Array, status: Label) -> void:
	for child in results.get_children():
		child.queue_free()
	if items.is_empty():
		results.add_child(PixelUI.make_label("Nenhuma guilda encontrada.", 14, PixelUI.MUTED_TEXT, false))
		return
	for g in items:
		var row := HBoxContainer.new()
		var label := PixelUI.make_label("%s (%d membros)" % [g.get("name", ""), int(g.get("members", 0))], 14, PixelUI.LIGHT_TEXT, true)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var guild_id := int(g.get("id", 0))
		var ask := PixelUI.make_button("Pedir entrada", Vector2(150, 36), false)
		ask.name = "GuildAsk_%d" % guild_id
		ask.pressed.connect(func() -> void: _guild_action(func() -> Dictionary: return await ApiClient.request_guild(guild_id), status))
		row.add_child(ask)
		results.add_child(row)
