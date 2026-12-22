class_name ChatWindow
extends TownWindow
## Chat window opened from the town: global and guild channels.


const CHAT_CHANNELS := [["global", "Global"], ["guild", "Guilda"]]
const SHOWN_LINES := 12


func open_chat(channel: String = "global") -> void:
	var shell: Dictionary = _hub.open_modal("Chat", "", Vector2(520, 720))
	var body: VBoxContainer = shell["body"]
	body.add_child(_channel_tabs(channel, shell["close"]))
	var info := PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, false)
	info.name = "ChatInfo"
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(info)
	if channel == "guild":
		body.add_child(_guild_button(shell["close"]))
	var history := PixelUI.make_label("", 14, PixelUI.LIGHT_TEXT, false)
	history.name = "ChatHistory"
	history.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	history.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(history)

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
		NetworkManager.send_chat(input.text, channel)
		input.text = ""
	input.text_submitted.connect(send)
	send_btn.pressed.connect(send)


func _channel_tabs(channel: String, close: Callable) -> HBoxContainer:
	var tabs := HBoxContainer.new()
	tabs.name = "ChatTabs"
	tabs.add_theme_constant_override("separation", 6)
	for entry in CHAT_CHANNELS:
		var tab := Button.new()
		tab.name = "Tab_%s" % entry[0]
		tab.text = entry[1]
		tab.custom_minimum_size = Vector2(120, 40)
		FantasySkin.apply_button(tab, "gold" if entry[0] == channel else "navy", 15)
		tab.pressed.connect(func() -> void:
			if entry[0] == channel:
				return
			close.call()
			open_chat(entry[0])
		)
		tabs.add_child(tab)
	return tabs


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
		NetworkManager.chat_received, NetworkManager.guild_changed, NetworkManager.status_changed, NetworkManager.players_changed,
	]
	for change in changes:
		change.connect(refresh)
	window.tree_exiting.connect(func() -> void:
		for change in changes:
			if change.is_connected(refresh):
				change.disconnect(refresh)
	)


func _can_send(channel: String) -> bool:
	return NetworkManager.is_online() and (channel == "global" or not NetworkManager.guild_name.is_empty())


func _info_text(channel: String) -> String:
	if not NetworkManager.is_online():
		return NetworkManager.OFFLINE_TEXT
	if channel != "guild":
		return "%d na cidade veem o que você escreve." % NetworkManager.player_count()
	if NetworkManager.guild_name.is_empty():
		return "Você ainda não está numa guilda."
	return "Guilda %s: só os membros online veem." % NetworkManager.guild_name


func _history_text(channel: String) -> String:
	var lines: Array = []
	for entry in NetworkManager.chat_lines(channel).slice(-SHOWN_LINES):
		lines.append("%s: %s" % [entry["name"], entry["text"]])
	return "Ninguém falou ainda." if lines.is_empty() else "\n".join(lines)