extends CanvasLayer

const PixelUI = preload("res://scripts/ui/pixel_ui.gd")

const INK := Color("#402630")
const PEACH := Color("#F7C59F")
const GOLD := Color("#F5C64E")
const BLUE := Color("#70B9D2")
const GREEN := Color("#6FAE72")
const RED := Color("#B85354")
const GRAY := Color("#81747A")

@onready var chat_manager: ChatManager

var _input_field: LineEdit
var _message_list: VBoxContainer
var _global_btn: Button
var _guild_btn: Button
var _current_channel: String = "global"

func _ready() -> void:
	chat_manager = get_node("/root/ChatManager") as ChatManager
	if chat_manager == null:
		push_error("ChatPanel requires ChatManager autoload.")
		return

	chat_manager.message_received.connect(_on_message_received)
	chat_manager.channel_switched.connect(_on_channel_switched)

	_build_ui()
	_refresh_messages()

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0, 0, 0, 0.5)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PixelUI.make_panel(PEACH, Vector2(380, 520), INK)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)

	var title := PixelUI.make_label("Chat", 22, INK, true)
	content.add_child(title)

	# Canais
	var channel_row := HBoxContainer.new()
	channel_row.add_theme_constant_override("separation", 6)
	channel_row.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(channel_row)

	_global_btn = PixelUI.make_button("Global", Vector2(80, 36))
	_global_btn.pressed.connect(func() -> void: _switch_channel("global"))
	channel_row.add_child(_global_btn)

	_guild_btn = PixelUI.make_button("Guilda", Vector2(80, 36))
	_guild_btn.pressed.connect(func() -> void: _switch_channel("guild"))
	channel_row.add_child(_guild_btn)

	var guild_lbl := PixelUI.make_label(chat_manager.get_guild_name(), 12, GRAY, true)
	guild_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	channel_row.add_child(guild_lbl)

	# Lista de mensagens
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	_message_list = VBoxContainer.new()
	_message_list.add_theme_constant_override("separation", 4)
	_message_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_message_list)

	# Campo de entrada
	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 6)
	content.add_child(input_row)

	_input_field = LineEdit.new()
	_input_field.placeholder_text = "Digite sua mensagem..."
	_input_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_field.custom_minimum_size = Vector2(0, 34)
	_input_field.text_submitted.connect(_on_submit)
	input_row.add_child(_input_field)

	var send_btn := PixelUI.make_button("Enviar", Vector2(70, 34))
	send_btn.pressed.connect(_on_submit)
	input_row.add_child(send_btn)

	var filler := Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(filler)

	var back_btn := PixelUI.make_button("Fechar", Vector2(0, 40))
	back_btn.pressed.connect(func() -> void: queue_free())
	content.add_child(back_btn)

func _switch_channel(channel: String) -> void:
	_current_channel = channel
	chat_manager.switch_channel(channel)
	_update_channel_buttons()
	_refresh_messages()

func _update_channel_buttons() -> void:
	var global_fill := _current_channel == "global" ? GOLD : PixelUI.TERRACOTTA
	var guild_fill := _current_channel == "guild" ? GOLD : PixelUI.TERRACOTTA
	_global_btn.add_theme_stylebox_override("normal", PixelUI._button_style(global_fill, INK))
	_guild_btn.add_theme_stylebox_override("normal", PixelUI._button_style(guild_fill, INK))

func _refresh_messages() -> void:
	for child in _message_list.get_children():
		child.queue_free()

	var messages := chat_manager.get_messages(_current_channel)
	for msg in messages:
		_add_message_bubble(msg)

	scroll_to_bottom()

func scroll_to_bottom() -> void:
	var scroll := get_node_or_null("ScrollContainer") or find_child("ScrollContainer", true, false)
	if scroll != null:
		scroll.scroll_vertical = scroll.get_max_scroll()

func _on_message_received(channel: String, message: Dictionary) -> void:
	if channel == _current_channel:
		_add_message_bubble(message)
		scroll_to_bottom()

func _on_channel_switched(channel: String) -> void:
	if channel == _current_channel:
		_refresh_messages()

func _add_message_bubble(message: Dictionary) -> void:
	var container := HBoxContainer.new()
	container.add_theme_constant_override("separation", 6)
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var time_lbl := PixelUI.make_label(message["time"], 10, GRAY, true)
	time_lbl.custom_minimum_size = Vector2(40, 0)
	time_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	container.add_child(time_lbl)

	var author_lbl := PixelUI.make_label(message["author"] + ":", 12, BLUE if not message["is_system"] else GRAY, true)
	author_lbl.custom_minimum_size = Vector2(80, 0)
	author_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	container.add_child(author_lbl)

	var text_lbl := PixelUI.make_label(message["text"], 12, INK)
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.add_child(text_lbl)

	if message["is_system"]:
		container.add_theme_color_override("font_color", GRAY)

	_message_list.add_child(container)

func _on_submit() -> void:
	var text := _input_field.text
	if text.is_empty():
		return

	if _current_channel == "guild":
		chat_manager.send_guild_message(text)
	else:
		chat_manager.send_message(text)

	_input_field.text = ""
	_refresh_messages()
