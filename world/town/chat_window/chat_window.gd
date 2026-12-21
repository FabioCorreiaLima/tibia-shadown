class_name ChatWindow
extends RefCounted
## Chat window opened from the town: global and guild channels.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _hub: Node


func _init(hub: Node) -> void:
	_hub = hub


const CHAT_CHANNELS := [["global", "Global"], ["guild", "Guilda"]]


func open_chat(channel: String = "global") -> void:
	var shell: Dictionary = _hub.open_modal("Chat", "", Vector2(520, 720))
	var body: VBoxContainer = shell["body"]
	var tabs := HBoxContainer.new()
	tabs.name = "ChatTabs"
	tabs.add_theme_constant_override("separation", 6)
	body.add_child(tabs)
	for entry in CHAT_CHANNELS:
		var tab := Button.new()
		tab.name = "Tab_%s" % entry[0]
		tab.text = entry[1]
		tab.custom_minimum_size = Vector2(120, 40)
		FantasySkin.apply_button(tab, "gold" if entry[0] == channel else "navy", 15)
		tab.pressed.connect(func() -> void:
			if entry[0] == channel:
				return
			shell["close"].call()
			open_chat(entry[0])
		)
		tabs.add_child(tab)

	var info := PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, false)
	info.name = "ChatInfo"
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(info)
	if channel == "guild":
		var manage := PixelUI.make_button("Ver guildas e membros", Vector2(0, 40), false)
		manage.name = "GuildManageButton"
		manage.pressed.connect(func() -> void:
			shell["close"].call()
			_hub.open_guild()
		)
		body.add_child(manage)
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

	var refresh := func(_a = null, _b = null, _c = null) -> void:
		if not is_instance_valid(history):
			return
		var lines: Array = []
		for entry in NetworkManager.chat_lines(channel).slice(-12):
			lines.append("%s: %s" % [entry["name"], entry["text"]])
		var can_send := NetworkManager.is_online() and (channel == "global" or not NetworkManager.guild_name.is_empty())
		if not NetworkManager.is_online():
			info.text = "Reconectando ao mundo..." if ApiClient.has_active_player() else "Entre com sua conta para conversar."
		elif channel == "guild":
			info.text = "Guilda %s: só os membros online veem." % NetworkManager.guild_name if not NetworkManager.guild_name.is_empty() else "Você ainda não está numa guilda."
		else:
			info.text = "%d na cidade veem o que você escreve." % (NetworkManager.player_count())
		history.text = "\n".join(lines) if not lines.is_empty() else "Ninguém falou ainda."
		input.editable = can_send
		send_btn.disabled = not can_send
		input.placeholder_text = "Escreva para a guilda" if channel == "guild" else "Escreva para a cidade"
	refresh.call()
	for sig in [NetworkManager.chat_received, NetworkManager.guild_changed, NetworkManager.status_changed, NetworkManager.players_changed]:
		sig.connect(refresh)
	shell["layer"].tree_exiting.connect(func() -> void:
		for sig in [NetworkManager.chat_received, NetworkManager.guild_changed, NetworkManager.status_changed, NetworkManager.players_changed]:
			if sig.is_connected(refresh):
				sig.disconnect(refresh)
	)
	var send := func(_text: String = "") -> void:
		if input.text.strip_edges().is_empty() or send_btn.disabled:
			return
		NetworkManager.send_chat(input.text, channel)
		input.text = ""
	input.text_submitted.connect(send)
	send_btn.pressed.connect(send)
