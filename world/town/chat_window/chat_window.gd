class_name ChatWindow
extends TownWindow
## Chat window opened from the town: global and guild channels.

const CHAT_CHANNELS := [["global", "Global"], ["guild", "Guilda"]]
const SHOWN_LINES := 40


var _channel := "global"
var _info: Label
var _history: Label
var _input: LineEdit
var _send_button: Button


func open_chat(channel: String = "global") -> void:
	_channel = channel
	var shell := _hub.desk.open_modal("Chat", "", Vector2(520, 720))
	var body: VBoxContainer = shell["body"]
	var tabs := PixelUI.make_tabs(CHAT_CHANNELS, channel, "Tab", func(picked: String) -> void:
		shell["close"].call()
		open_chat(picked)
	)
	tabs.name = "ChatTabs"
	body.add_child(tabs)
	_info = PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, false)
	_info.name = "ChatInfo"
	body.add_child(_info)
	if channel == "guild":
		body.add_child(_guild_button(shell["close"]))
	_history = PixelUI.make_label("", 14, PixelUI.LIGHT_TEXT, false)
	_history.name = "ChatHistory"
	var lines := _add_list(body, "ChatLines")
	(lines.get_parent() as TouchScroll).follows_end = true
	lines.add_child(_history)
	body.add_child(_build_writing_row())
	_refresh()
	_refresh_while_open(shell["layer"])


func _build_writing_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_input = LineEdit.new()
	_input.name = "ChatInput"
	_input.max_length = 120
	_input.custom_minimum_size = Vector2(0, 44)
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.placeholder_text = "Escreva para a guilda" if _channel == "guild" else "Escreva para a cidade"
	_input.text_submitted.connect(func(_text: String) -> void: _send())
	row.add_child(_input)
	_send_button = PixelUI.make_button("Enviar", Vector2(96, 44), true)
	_send_button.name = "SendButton"
	_send_button.pressed.connect(_send)
	row.add_child(_send_button)
	return row


func _send() -> void:
	if _input.text.strip_edges().is_empty() or _send_button.disabled:
		return
	NetworkManager.chat.send(_input.text, _channel)
	_input.text = ""


func _refresh() -> void:
	if not is_instance_valid(_history):
		return
	_info.text = _info_text()
	_history.text = _history_text()
	_input.editable = _can_send()
	_send_button.disabled = not _input.editable


func _guild_button(close: Callable) -> Button:
	var manage := PixelUI.make_button("Ver guildas e membros", Vector2(0, 40), false)
	manage.name = "GuildManageButton"
	manage.pressed.connect(func() -> void:
		close.call()
		_hub.windows.guild.open_guild()
	)
	return manage


## Follows every change that shows in the chat, until the window closes.
func _refresh_while_open(window: Node) -> void:
	var changes: Array[Signal] = [
		NetworkManager.chat.received, NetworkManager.chat.guild_changed, NetworkManager.status_changed, NetworkManager.room.players_changed,
	]
	var refresh := func(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void: _refresh()
	for change in changes:
		change.connect(refresh)
	window.tree_exiting.connect(func() -> void:
		for change in changes:
			if change.is_connected(refresh):
				change.disconnect(refresh)
	)


func _can_send() -> bool:
	return NetworkManager.is_online() and (_channel == "global" or not NetworkManager.chat.guild_name.is_empty())


func _info_text() -> String:
	if not NetworkManager.is_online():
		return NetworkManager.OFFLINE_TEXT
	if _channel != "guild":
		return "%d na cidade veem o que você escreve." % NetworkManager.room.count()
	if NetworkManager.chat.guild_name.is_empty():
		return "Você ainda não está numa guilda."
	return "Guilda %s: só os membros online veem." % NetworkManager.chat.guild_name


func _history_text() -> String:
	var lines: PackedStringArray = []
	for entry in NetworkManager.chat.lines(_channel).slice(-SHOWN_LINES):
		lines.append("%s: %s" % [entry["name"], entry["text"]])
	return "Ninguém falou ainda." if lines.is_empty() else "\n".join(lines)
