class_name TownHud
extends CanvasLayer
## HUD da cidade: ouro, gemas, status de conexão, criatura/chefe do dia,
## eventos, chat, botões de mochila/personagem/talentos/chat e treino parado.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

signal talk_pressed
signal idle_pressed
signal inventory_pressed
signal profile_pressed
signal talents_pressed
signal chat_pressed
## Hora de pedir de novo os eventos ao servidor.
signal events_refresh_due

## Acima do mundo, abaixo da faixa da invasão (5) e das janelas (6).
const HUD_LAYER := 3

var hud_player: Label
var hud_chat: Label
var hud_status: Label
var hud_gold: Label
var hud_gems: Label
var hud_creature: Label
var hud_boss: Label
var hud_event: Label
var raid_banner: Label
var talk_button: Button
var idle_button: Button


func build_hud() -> void:
	layer = HUD_LAYER
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_script(PixelUI.SAFE_AREA_SCRIPT)
	add_child(margin)
	_add_event_timer()

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	column.add_child(_build_top_panel())
	column.add_child(_build_menu_buttons())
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
	hud_chat.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hud_chat.add_theme_constant_override("outline_size", 4)
	column.add_child(hud_chat)

	talk_button = _action_button("TalkButton", 52, "green", 18, talk_pressed)
	column.add_child(talk_button)
	idle_button = _action_button("IdleTrainingButton", 44, "gold", 15, idle_pressed)
	column.add_child(idle_button)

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


## Painel do topo: quem é o jogador e os avisos do dia, com ouro e gemas à direita.
func _build_top_panel() -> PanelContainer:
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", FantasySkin.card_style(false))
	top.size_flags_horizontal = Control.SIZE_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	top.add_child(row)

	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_theme_constant_override("separation", 0)
	row.add_child(who)
	hud_player = PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, false)
	hud_player.name = "PlayerLabel"
	hud_player.autowrap_mode = TextServer.AUTOWRAP_OFF
	hud_player.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_player.clip_text = true
	who.add_child(hud_player)
	hud_status = _info_label("NetStatusLabel", PixelUI.MUTED_TEXT)
	who.add_child(hud_status)
	hud_creature = _info_label("DailyCreatureLabel", Color("#F4C95D"))
	who.add_child(hud_creature)
	hud_boss = _info_label("DailyBossLabel", Color("#FF9F7A"))
	hud_boss.visible = false
	who.add_child(hud_boss)
	hud_event = _info_label("EventBanner", Color("#C9A2FF"))
	hud_event.visible = false
	who.add_child(hud_event)

	hud_gold = PixelUI.make_label("", 16, PixelUI.GOLD, false)
	hud_gold.name = "GoldLabel"
	row.add_child(PixelUI.with_icon("gold", hud_gold))
	hud_gems = PixelUI.make_label("", 16, Color("#9FE3FF"), false)
	hud_gems.name = "GemsLabel"
	row.add_child(PixelUI.with_icon("gem", hud_gems))
	on_gems_changed(-1)
	return top


## Below the buttons, however tall the notices of the day make the panel.
func _build_raid_banner() -> Label:
	var banner := PixelUI.make_label("", 16, Color("#FFD27A"), true)
	banner.name = "RaidBanner"
	banner.add_theme_color_override("font_outline_color", Color("#1A0B05"))
	banner.add_theme_constant_override("outline_size", 6)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.visible = false
	return banner


func _info_label(label_name: String, color: Color) -> Label:
	var label := PixelUI.make_label("", 13, color, false)
	label.name = label_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _build_menu_buttons() -> HBoxContainer:
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 4)
	for entry in [
		["Mochila", "BagButton", inventory_pressed, "gold", "bag"],
		["Personagem", "CharacterButton", profile_pressed, "red", "person"],
		["Talentos", "TalentsButton", talents_pressed, "green", "talent"],
		["Chat", "ChatButton", chat_pressed, "navy", "chat"],
	]:
		var btn := Button.new()
		btn.text = entry[0]
		btn.name = entry[1]
		btn.custom_minimum_size = Vector2(0, 40)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		FantasySkin.apply_button(btn, entry[3], 15)
		btn.icon = load("res://ui/art/icons/bar_%s.png" % entry[4])
		btn.add_theme_constant_override("icon_max_width", 18)
		btn.add_theme_constant_override("h_separation", 4)
		var signal_to_emit: Signal = entry[2]
		btn.pressed.connect(signal_to_emit.emit)
		buttons.add_child(btn)

	return buttons


## Botão central que só aparece quando há o que fazer (falar, treinar).
func _action_button(button_name: String, height: float, style: String, font_size: int, pressed_signal: Signal) -> Button:
	var btn := Button.new()
	btn.name = button_name
	btn.custom_minimum_size = Vector2(0, height)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	FantasySkin.apply_button(btn, style, font_size)
	btn.pressed.connect(pressed_signal.emit)
	btn.visible = false
	return btn


func set_player_info(player_name: String, vocation_id: String, level: int) -> void:
	var vocation := str(ItemDatabase.VOCATION_NAMES.get(vocation_id, vocation_id))
	hud_player.text = "%s  ·  %s nv %d" % [player_name, vocation, level]


func set_gold(gold: int) -> void:
	hud_gold.text = str(gold)


func show_net_status(text: String) -> void:
	if NetworkManager.is_online():
		hud_status.text = "Online  ·  %d na cidade" % NetworkManager.player_count()
	else:
		hud_status.text = text


func show_talk_button(text: String) -> void:
	talk_button.text = "  %s  " % text
	talk_button.visible = true


func hide_talk_button() -> void:
	talk_button.visible = false


func show_idle_button(shown: bool, text: String, busy: bool) -> void:
	idle_button.visible = shown
	idle_button.text = text
	idle_button.disabled = busy


func on_gems_changed(gems: int) -> void:
	hud_gems.text = str(maxi(gems, 0))
	# Below zero the server hasn't told the balance yet.
	(hud_gems.get_parent() as Control).visible = gems >= 0


func on_daily_creature(creature: Dictionary) -> void:
	hud_creature.visible = not creature.is_empty()
	hud_creature.text = "Criatura do dia: %s, experiência x%s" % [
		str(creature.get("name", "")), _multiplier_text(float(creature.get("experienceMultiplier", 1.0)))
	] if not creature.is_empty() else ""


func on_timed_events(events: Dictionary) -> void:
	var text := ApiClient.timed_event_text(events)
	hud_event.text = text
	hud_event.visible = not text.is_empty()


func on_daily_boss(boss: Dictionary) -> void:
	var stage: Variant = boss.get("stage")
	hud_boss.visible = stage is Dictionary
	if not stage is Dictionary:
		hud_boss.text = ""
		return
	var title := str((stage as Dictionary).get("title", ""))
	if bool(boss.get("claimed", false)):
		hud_boss.text = "Chefe do dia: %s (bônus recebido)" % title
	else:
		hud_boss.text = "Chefe do dia: %s, +%d gemas" % [title, int(boss.get("bonusGems", 0))]


func _multiplier_text(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value


func refresh_chat() -> void:
	var lines: Array = []
	for entry in NetworkManager.chat_log.slice(-4):
		var tag := "[Guilda] " if str(entry.get("channel", "global")) == "guild" else ""
		lines.append("%s%s: %s" % [tag, entry["name"], entry["text"]])
	hud_chat.text = "\n".join(lines)
	hud_chat.visible = not lines.is_empty()


func notice(message: String) -> void:
	Toasts.say(self, message, PixelUI.GOLD)


func toast(message: String) -> void:
	Toasts.say(self, message, PixelUI.ERROR_TEXT)
