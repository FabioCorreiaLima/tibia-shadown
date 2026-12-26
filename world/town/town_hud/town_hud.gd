class_name TownHud
extends CanvasLayer
## HUD da cidade: o painel do topo (TownTopPanel), os botões do menu e do chat,
## as últimas mensagens, falar e o treino ou a caça offline.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

signal talk_pressed
signal idle_pressed
signal menu_pressed
signal chat_pressed
## Hora de pedir de novo os eventos ao servidor.
signal events_refresh_due

## Acima do mundo, abaixo da faixa da invasão (5) e das janelas (6).
const HUD_LAYER := 3

## Gold, gems, the character and the notices of the day.
var top := TownTopPanel.new()
var hud_chat: Label
var menu_button: Button
var raid_banner: Label
var talk_button: Button
var idle_button: Button
## Só aparece enquanto o personagem treina ou caça offline.
var away_panel := AwayPanel.new()


func build_hud() -> void:
	layer = HUD_LAYER
	_add_event_timer()
	var column := PixelUI.add_hud_column(self)
	column.add_child(top)
	var chat_box := VBoxContainer.new()
	chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var menu := _build_menu_buttons()
	menu.add_child(TownDataToggle.new([top, chat_box]))
	column.add_child(menu)
	column.add_child(UpdateNotice.new())
	raid_banner = _build_raid_banner()
	column.add_child(raid_banner)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)

	hud_chat = PixelUI.make_label("", 13, PixelUI.LIGHT_TEXT, false)
	hud_chat.name = "ChatLog"
	hud_chat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_chat.custom_minimum_size = Vector2(0, 0)
	PixelUI.outline(hud_chat, 4, Color(0, 0, 0, 0.85))
	chat_box.add_child(hud_chat)
	column.add_child(chat_box)

	talk_button = _action_button("TalkButton", 52, "green", 18, talk_pressed)
	column.add_child(talk_button)
	idle_button = _action_button("IdleTrainingButton", 44, "gold", 15, idle_pressed)
	column.add_child(idle_button)
	column.add_child(away_panel)

	# Espaço do joystick.
	var bottom_pad := Control.new()
	bottom_pad.custom_minimum_size = Vector2(0, 150)
	bottom_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(bottom_pad)


func _add_event_timer() -> void:
	var event_timer := Timer.new()
	event_timer.name = "EventRefreshTimer"
	event_timer.wait_time = 120.0
	event_timer.autostart = true
	event_timer.timeout.connect(events_refresh_due.emit)
	add_child(event_timer)


## Below the buttons, however tall the notices of the day make the panel.
func _build_raid_banner() -> Label:
	var banner := PixelUI.make_label("", 16, Color("#FFD27A"), true)
	banner.name = "RaidBanner"
	PixelUI.outline(banner, 6, Color("#1A0B05"))
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.visible = false
	return banner


## Everything about the character is behind "Menu"; the chat keeps a tap of its own.
func _build_menu_buttons() -> HBoxContainer:
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for entry: Array in [["Menu", "MenuButton", menu_pressed, "red", "menu"], ["Chat", "ChatButton", chat_pressed, "navy", "talk"]]:
		var button := PixelUI.make_button(entry[0], Vector2(112, 44))
		button.name = entry[1]
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		FantasySkin.apply_button(button, entry[3], 16)
		button.icon = ArtIcons.texture(entry[4])
		button.add_theme_constant_override("icon_max_width", 18)
		button.pressed.connect((entry[2] as Signal).emit)
		buttons.add_child(button)
	menu_button = buttons.get_node("MenuButton")
	return buttons


## A button in the middle, there only when it has something to do (talk, train).
func _action_button(button_name: String, height: float, style: String, font_size: int, pressed_signal: Signal) -> Button:
	var btn := Button.new()
	btn.name = button_name
	btn.custom_minimum_size = Vector2(0, height)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	FantasySkin.apply_button(btn, style, font_size)
	btn.pressed.connect(pressed_signal.emit)
	btn.visible = false
	return btn


## "Menu" with how many requests and messages of friends wait inside.
func show_waiting(waiting: int) -> void:
	menu_button.text = with_waiting("Menu", waiting)


static func with_waiting(text: String, waiting: int) -> String:
	return text if waiting <= 0 else "%s (%d)" % [text, waiting]


func show_talk_button(text: String) -> void:
	talk_button.text = "  %s  " % text
	talk_button.visible = true


func hide_talk_button() -> void:
	talk_button.visible = false


func show_idle_button(shown: bool, text: String, busy: bool) -> void:
	idle_button.visible = shown
	idle_button.text = text
	idle_button.disabled = busy


func refresh_chat() -> void:
	var lines: Array = []
	for entry in NetworkManager.chat.history.slice(-4):
		var tag := "[Guilda] " if str(entry.get("channel", "global")) == "guild" else ""
		lines.append("%s%s: %s" % [tag, entry["name"], entry["text"]])
	hud_chat.text = "\n".join(lines)
	hud_chat.visible = not lines.is_empty()


func notice(message: String) -> void:
	Toasts.say(self, message, PixelUI.GOLD)


func toast(message: String) -> void:
	Toasts.say(self, message, PixelUI.ERROR_TEXT)
