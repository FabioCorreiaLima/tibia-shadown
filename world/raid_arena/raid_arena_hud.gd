class_name RaidArenaHud
extends CanvasLayer
## Over the arena of the invasion's boss: its name and life, the time left, who
## is fighting, the way out and how it ended.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const LEAVE := "Sair"

signal left

var _life: ProgressBar
var _life_text: Label
var _clock: Label
var _count: Label
var _message: Label
var _prize: Label
var _ends_at_ms := 0.0


func setup(boss_name: String, ends_at_ms: float) -> void:
	layer = 5
	_ends_at_ms = ends_at_ms
	var margin := MarginContainer.new()
	margin.name = "Hud"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.set_script(PixelUI.SAFE_AREA_SCRIPT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	column.add_child(_build_top(boss_name))
	_message = PixelUI.make_label("", 26, PixelUI.GOLD, true)
	_message.name = "Message"
	_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.add_theme_color_override("font_outline_color", Color("#1A0B05"))
	_message.add_theme_constant_override("outline_size", 10)
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_message)


func _build_top(boss_name: String) -> Control:
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", FantasySkin.card_style())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	top.add_child(column)
	var row := HBoxContainer.new()
	column.add_child(row)
	var title := PixelUI.make_label(boss_name, 20, PixelUI.GOLD, false)
	title.name = "BossTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var leave := PixelUI.make_button(LEAVE, Vector2(84, 34))
	leave.name = "Leave"
	leave.focus_mode = Control.FOCUS_NONE
	leave.pressed.connect(left.emit)
	row.add_child(leave)
	_life = ProgressBar.new()
	_life.name = "BossLife"
	_life.show_percentage = false
	PixelUI.style_progress_bar(_life, PixelUI.RED)
	column.add_child(_life)
	_life_text = PixelUI.make_label("", 15, Color.WHITE, true)
	_life_text.add_theme_color_override("font_outline_color", Color.BLACK)
	_life_text.add_theme_constant_override("outline_size", 4)
	_life_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_life.add_child(_life_text)
	_life_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var info := HBoxContainer.new()
	column.add_child(info)
	_count = PixelUI.make_label("", 14, PixelUI.LIGHT_TEXT, false)
	_count.name = "Fighters"
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_count)
	_clock = PixelUI.make_label("", 14, PixelUI.LIGHT_TEXT, false)
	_clock.name = "Clock"
	_clock.autowrap_mode = TextServer.AUTOWRAP_OFF
	info.add_child(_clock)
	return top


func show_life(hp: float, most: float) -> void:
	_life.max_value = most
	_life.value = hp
	_life_text.text = "%d%%" % ceili(hp / most * 100.0)


func show_fighters(count: int) -> void:
	_count.text = "Você luta só" if count <= 1 else "%d lutando" % count


func say(text: String) -> void:
	_message.text = text


func _process(_delta: float) -> void:
	var seconds := int(maxf(0.0, _ends_at_ms / 1000.0 - Time.get_unix_time_from_system()))
	var text := "%d:%02d para acabar" % [seconds / 60, seconds % 60]
	if _clock.text != text:
		_clock.text = text


## How it ended. The prize arrives a moment later, in show_prize().
func show_result(title: String, reason: String) -> void:
	say("")
	var window := CanvasLayer.new()
	window.name = "RaidResult"
	window.layer = 11
	add_child(window)
	var shell := ModalShell.build(window, "Invasão", left.emit, Vector2(420, 330))
	(shell["back_button"] as Button).text = "Voltar à cidade"
	var body: VBoxContainer = shell["body"]
	body.add_child(PixelUI.make_label(title, 24, PixelUI.GOLD, true))
	body.add_child(PixelUI.make_label(reason, 16, PixelUI.LIGHT_TEXT, true))
	_prize = PixelUI.make_label("", 16, PixelUI.GOLD, true)
	_prize.name = "Prize"
	body.add_child(_prize)


func show_prize(gold: int, gems: int, gear: Dictionary) -> void:
	if _prize != null:
		_prize.text = GearNews.raid_prize(gold, gems, gear)
