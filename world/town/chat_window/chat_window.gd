class_name ChatWindow
extends TownWindow
## Chat window opened from the town: global and guild channels.


const CHAT_CHANNELS := [["global", "Global"], ["guild", "Guilda"]]
const SHOWN_LINES := 40


func open_chat(channel: String = "global") -> void:
	var shell: Dictionary = _hub.open_modal("Chat", "", Vector2(520, 720))
	var body: VBoxContainer = shell["body"]
	var tabs := PixelUI.make_tabs(CHAT_CHANNELS, channel, "Tab", func(picked: String) -> void:
		shell["close"].call()
		open_chat(picked)
	)
	tabs.name = "ChatTabs"
	body.add_child(tabs)
	var info := PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, false)
	info.name = "ChatInfo"
	body.add_child(info)
	if channel == "guild":
		body.add_child(_guild_button(shell["close"]))
	var history := PixelUI.make_label("", 14, PixelUI.LIGHT_TEXT, false)
	history.name = "ChatHistory"
	var lines := _add_list(body, "ChatLines")
	(lines.get_parent() as TouchScroll).follows_end = true
	lines.add_child(history)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	body.add_child(row)
	var input := LineEdit.new()
	input.name = "ChatInput"
	input.max_length = 120
	input.custom_minimum_size = Vector2(0, 44)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(input)
	var send_btn := PixelUI.make_button("Enviar", Vector2(96, 44), true)
	send_btn.name = "SendButton"
	row.add_child(send_btn)

	var refresh := func(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
		if not is_instance_valid(history):
			return
		info.text = _info_text(channel)
		history.text = _history_text(channel)
		var can_send := _can_send(channel)
		input.editable = can_send
		send_btn.disabled = not can_send
		input.placeholder_text = "Escreva para a guilda" if channel == "guild" else "Escreva para a cidade"
	refresh.call()
	_refresh_while_open(refresh, shell["layer"])
	var send := func(_text: String = "") -> void:
		if input.text.strip_edges().is_empty() or send_btn.disabled:
			return
		NetworkManager.chat.send(input.text, channel)
		input.text = ""
	input.text_submitted.connect(send)
	send_btn.pressed.connect(send)


func _guild_button(close: Callable) -> Button:
	var manage := PixelUI.make_button("Ver guildas e membros", Vector2(0, 40), false)
	manage.name = "GuildManageButton"
	manage.pressed.connect(func() -> void:
		close.call()
		_hub.windows.guild.open_guild()
	)
	return manage


## Calls refresh on every change that shows in the chat, until the window closes.
func _refresh_while_open(refresh: Callable, window: Node) -> void:
	var changes: Array[Signal] = [
		NetworkManager.chat.received, NetworkManager.chat.guild_changed, NetworkManager.status_changed, NetworkManager.room.players_changed,
	]
	for change in changes:
		change.connect(refresh)
	window.tree_exiting.connect(func() -> void:
		for change in changes:
			if change.is_connected(refresh):
				change.disconnect(refresh)
	)


func _can_send(channel: String) -> bool:
	return NetworkManager.is_online() and (channel == "global" or not NetworkManager.chat.guild_name.is_empty())


func _info_text(channel: String) -> String:
	if not NetworkManager.is_online():
		return NetworkManager.OFFLINE_TEXT
	if channel != "guild":
		return "%d na cidade veem o que você escreve." % NetworkManager.room.count()
	if NetworkManager.chat.guild_name.is_empty():
		return "Você ainda não está numa guilda."
	return "Guilda %s: só os membros online veem." % NetworkManager.chat.guild_name


func _history_text(channel: String) -> String:
	var lines: Array = []
	for entry in NetworkManager.chat.lines(channel).slice(-SHOWN_LINES):
		lines.append("%s: %s" % [entry["name"], entry["text"]])
	return "Ninguém falou ainda." if lines.is_empty() else "\n".join(lines)
