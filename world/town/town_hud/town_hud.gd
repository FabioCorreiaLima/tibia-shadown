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

var hud_chat: Label
var hud_status: Label
var hud_gold: Label
var hud_gems: Label
var hud_creature: Label
var hud_boss: Label
var hud_event: Label
var talk_button: Button
var idle_button: Button

var _modal_open := false
var _idle_busy := false

var hub: Node2D

func build_hud() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", FantasySkin.card_style(false))
	top.size_flags_horizontal = Control.SIZE_FILL
	column.add_child(top)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top.add_child(top_row)

	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_theme_constant_override("separation", 0)
	top_row.add_child(who)

	var who_label := PixelUI.make_label("", 15, PixelUI.LIGHT_TEXT, false)
	who_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	who_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who_label.clip_text = true
	who.add_child(who_label)

	hud_status = PixelUI.make_label("", 13, PixelUI.MUTED_TEXT, false)
	hud_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.add_child(hud_status)

	hud_creature = PixelUI.make_label("", 13, Color("#F4C95D"), false)
	hud_creature.name = "DailyCreatureLabel"
	hud_creature.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.add_child(hud_creature)

	hud_boss = PixelUI.make_label("", 13, Color("#FF9F7A"), false)
	hud_boss.name = "DailyBossLabel"
	hud_boss.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud_boss.visible = false
	who.add_child(hud_boss)

	hud_event = PixelUI.make_label("", 13, Color("#C9A2FF"), false)
	hud_event.name = "EventBanner"
	hud_event.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud_event.visible = false
	who.add_child(hud_event)

	var event_timer := Timer.new()
	event_timer.name = "EventRefreshTimer"
	event_timer.wait_time = 120.0
	event_timer.autostart = true
	add_child(event_timer)

	hud_gold = PixelUI.make_label("", 16, PixelUI.GOLD, false)
	hud_gold.autowrap_mode = TextServer.AUTOWRAP_OFF
	top_row.add_child(hud_gold)

	hud_gems = PixelUI.make_label("", 16, Color("#9FE3FF"), false)
	hud_gems.name = "GemsLabel"
	hud_gems.autowrap_mode = TextServer.AUTOWRAP_OFF
	top_row.add_child(hud_gems)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 4)
	column.add_child(buttons)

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

	talk_button = Button.new()
	talk_button.name = "TalkButton"
	talk_button.custom_minimum_size = Vector2(0, 52)
	talk_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	FantasySkin.apply_button(talk_button, "green", 18)
	talk_button.pressed.connect(talk_pressed.emit)
	talk_button.visible = false
	column.add_child(talk_button)

	idle_button = Button.new()
	idle_button.name = "IdleTrainingButton"
	idle_button.custom_minimum_size = Vector2(0, 44)
	idle_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	FantasySkin.apply_button(idle_button, "gold", 15)
	idle_button.pressed.connect(idle_pressed.emit)
	idle_button.visible = false
	column.add_child(idle_button)

	var bottom_pad := Control.new()
	bottom_pad.custom_minimum_size = Vector2(0, 150)
	bottom_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(bottom_pad)

func set_player_info(name: String, vocation_id: String, level: int) -> void:
	var voc_name: String = str(ItemDatabase.VOCATION_NAMES.get(vocation_id, vocation_id))
	var container := get_node_or_null("MarginContainer/VBoxContainer/PanelContainer/HBoxContainer/VBoxContainer")
	if container != null and container.get_child_count() > 0:
		var label := container.get_child(0)
		if label is Label:
			label.text = "%s  ·  %s nv %d" % [name, voc_name, level]

func refresh_hud(gold: int, status_text: String) -> void:
	if hud_gold != null:
		hud_gold.text = "%d ouro" % gold
	if hud_status != null:
		hud_status.text = status_text

func on_net_status(text: String) -> void:
	if hud_status == null:
		return
	if NetworkManager.is_online():
		hud_status.text = "Online  ·  %d na cidade" % NetworkManager.player_count()
	elif NetworkManager.is_connecting() or text.begins_with("Reconectando"):
		hud_status.text = text
	else:
		hud_status.text = "Modo solo  ·  Online para jogar junto"

func on_gems_changed(gems: int) -> void:
	if hud_gems != null and is_instance_valid(hud_gems):
		hud_gems.text = "%d gemas" % gems if gems >= 0 else ""

func on_daily_creature(creature: Dictionary) -> void:
	if hud_creature == null or not is_instance_valid(hud_creature):
		return
	hud_creature.visible = not creature.is_empty()
	hud_creature.text = "Criatura do dia: %s, experiência x%s" % [
		str(creature.get("name", "")), _multiplier_text(float(creature.get("experienceMultiplier", 1.0)))
	] if not creature.is_empty() else ""

func on_timed_events(events: Dictionary) -> void:
	if hud_event == null or not is_instance_valid(hud_event):
		return
	var text := ApiClient.timed_event_text(events)
	hud_event.text = text
	hud_event.visible = not text.is_empty()

func on_daily_boss(boss: Dictionary) -> void:
	if hud_boss == null or not is_instance_valid(hud_boss):
		return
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
	if hud_chat == null:
		return
	var lines: Array = []
	for entry in NetworkManager.chat_log.slice(-4):
		var tag := "[Guilda] " if str(entry.get("channel", "global")) == "guild" else ""
		lines.append("%s%s: %s" % [tag, entry["name"], entry["text"]])
	hud_chat.text = "\n".join(lines)
	hud_chat.visible = not lines.is_empty()

func refresh_idle_button(training: bool, at_camp: bool, ready: int = 0, busy: bool = false) -> void:
	if idle_button == null:
		return
	idle_button.visible = ApiClient.has_active_player() and (training or at_camp)
	if training:
		idle_button.text = "Treino parado: %d de experiência (receber)" % ready if ready > 0 else "Treino parado. Antes de 10 minutos ele não dá experiência."
	else:
		idle_button.text = "Começar treino parado"
	idle_button.disabled = busy
	_idle_busy = busy

func on_idle_button() -> void:
	if _idle_busy:
		return
	idle_pressed.emit()

func notice(message: String) -> void:
	var layer := get_node_or_null("TownHud")
	PixelUI.show_toast(layer if layer != null else self, message, PixelUI.GOLD)

func toast(message: String) -> void:
	var layer := get_node_or_null("TownHud")
	PixelUI.show_toast(layer if layer != null else self, message, PixelUI.RED)