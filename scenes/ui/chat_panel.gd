extends CanvasLayer

signal back_pressed

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

var chat_manager: Node
var _input_field: LineEdit
var _message_list: VBoxContainer
var _scroll: ScrollContainer
var _global_btn: Button
var _guild_btn: Button
var _current_channel: String = "global"


func _ready() -> void:
	chat_manager = get_node_or_null("/root/ChatManager")
	if chat_manager == null:
		push_error("ChatPanel requires ChatManager autoload.")
		return

	chat_manager.message_received.connect(_on_message_received)
	chat_manager.channel_switched.connect(_on_channel_switched)

	_build_ui()
	_update_channel_buttons()
	_refresh_messages()


func _build_ui() -> void:
	var shell := PixelUI.create_modal_shell(
		self,
		"Chat",
		_close,
		Vector2(540.0, 700.0),
		"Guilda: %s" % str(chat_manager.get_guild_name())
	)
	var body: VBoxContainer = shell["body"]
	var back_btn: Button = shell["back_button"]
	back_btn.text = "Fechar"

	var channel_row := HBoxContainer.new()
	channel_row.add_theme_constant_override("separation", 8)
	body.add_child(channel_row)

	_global_btn = PixelUI.make_button("Global", Vector2(0, 38))
	_global_btn.pressed.connect(func() -> void: _switch_channel("global"))
	channel_row.add_child(_global_btn)

	_guild_btn = PixelUI.make_button("Guilda", Vector2(0, 38))
	_guild_btn.pressed.connect(func() -> void: _switch_channel("guild"))
	channel_row.add_child(_guild_btn)

	var list_panel := PixelUI.make_panel(Color("#10162E"), Vector2(0, 0), Color("#C48A2C"))
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(list_panel)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_panel.add_child(_scroll)

	_message_list = VBoxContainer.new()
	_message_list.add_theme_constant_override("separation", 6)
	_message_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_message_list)

	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 8)
	body.add_child(input_row)

	_input_field = LineEdit.new()
	_input_field.placeholder_text = "Digite sua mensagem..."
	PixelUI.style_line_edit(_input_field)
	_input_field.text_submitted.connect(func(_text: String) -> void: _on_submit())
	input_row.add_child(_input_field)

	var send_btn := PixelUI.make_button("Enviar", Vector2(88, 44), true)
	send_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	send_btn.pressed.connect(_on_submit)
	input_row.add_child(send_btn)


func _switch_channel(channel: String) -> void:
	_current_channel = channel
	chat_manager.switch_channel(channel)
	_update_channel_buttons()
	_refresh_messages()


func _update_channel_buttons() -> void:
	var global_active := _current_channel == "global"
	var guild_active := _current_channel == "guild"
	_global_btn.add_theme_color_override("font_color", PixelUI.INK if global_active else PixelUI.LIGHT_TEXT)
	_guild_btn.add_theme_color_override("font_color", PixelUI.INK if guild_active else PixelUI.LIGHT_TEXT)
	_global_btn.add_theme_stylebox_override(
		"normal",
		PixelUI._button_style(PixelUI.GOLD if global_active else PixelUI.TERRACOTTA, PixelUI.GOLD_BORDER if global_active else PixelUI.INK)
	)
	_guild_btn.add_theme_stylebox_override(
		"normal",
		PixelUI._button_style(PixelUI.GOLD if guild_active else PixelUI.TERRACOTTA, PixelUI.GOLD_BORDER if guild_active else PixelUI.INK)
	)


func _refresh_messages() -> void:
	for child in _message_list.get_children():
		child.queue_free()

	var messages: Array = chat_manager.get_messages(_current_channel)
	for msg in messages:
		_add_message_bubble(msg)

	call_deferred("scroll_to_bottom")


func scroll_to_bottom() -> void:
	if _scroll != null:
		var v_bar := _scroll.get_v_scroll_bar()
		if v_bar != null:
			_scroll.scroll_vertical = int(v_bar.max_value)


func _on_message_received(channel: String, message: Dictionary) -> void:
	if channel == _current_channel:
		_add_message_bubble(message)
		call_deferred("scroll_to_bottom")


func _on_channel_switched(channel: String) -> void:
	if channel == _current_channel:
		_refresh_messages()


func _format_short_time(raw_time: String) -> String:
	var t_idx := raw_time.find("T")
	if t_idx != -1 and raw_time.length() >= t_idx + 6:
		return raw_time.substr(t_idx + 1, 5)
	if raw_time.length() >= 5:
		return raw_time.substr(0, 5)
	return raw_time


func _add_message_bubble(message: Dictionary) -> void:
	var is_sys := bool(message.get("is_system", false))
	var container := HBoxContainer.new()
	container.add_theme_constant_override("separation", 6)
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var short_time := _format_short_time(str(message.get("time", "")))
	var time_lbl := PixelUI.make_label(short_time, 11, PixelUI.MUTED_TEXT, false)
	time_lbl.custom_minimum_size = Vector2(38, 0)
	time_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	time_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	container.add_child(time_lbl)

	var author_lbl := PixelUI.make_label(
		str(message.get("author", "")) + ":",
		12,
		PixelUI.MUTED_TEXT if is_sys else Color("#8FD3F0"),
		false
	)
	author_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	author_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	container.add_child(author_lbl)

	var text_lbl := PixelUI.make_label(
		str(message.get("text", "")),
		13,
		PixelUI.MUTED_TEXT if is_sys else PixelUI.INK,
		false
	)
	text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.add_child(text_lbl)

	_message_list.add_child(container)


func _on_submit() -> void:
	var text := _input_field.text.strip_edges()
	if text.is_empty():
		return

	if _current_channel == "guild":
		chat_manager.send_guild_message(text)
	else:
		chat_manager.send_message(text)

	_input_field.text = ""
	_input_field.grab_focus()


func _close() -> void:
	back_pressed.emit()
	queue_free()
