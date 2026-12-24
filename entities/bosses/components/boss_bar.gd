class_name BossBar
extends CanvasLayer
## The wide bar at the top of the screen with the boss's name, life and
## current phase. The life goes from green to yellow to red as it falls.

const OUTLINE := Color("#140E16")
## Below the stage HUD.
const TOP := 152.0

var _life: ProgressBar
var _fill := StyleBoxFlat.new()
var _phase: Label


func _init(boss_name: String, title: String) -> void:
	name = "BossBar"
	layer = 5
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	column.anchor_left = 0.15
	column.anchor_right = 0.85
	column.offset_left = 0.0
	column.offset_right = 0.0
	column.offset_top = TOP
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	add_child(column)
	column.add_child(_build_label(boss_name, 18, Color("#F2D27A"), 6))
	_life = _build_life()
	column.add_child(_life)
	_phase = _build_label(title, 13, Color("#E8D2B0"), 4)
	column.add_child(_phase)


## share: 1 is full life, 0 is dead.
func show_life(share: float) -> void:
	_life.value = share
	_fill.bg_color = FantasySkin.life_color(share)


func show_phase(text: String) -> void:
	_phase.text = text


func _build_life() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 14)
	bar.show_percentage = false
	bar.max_value = 1.0
	var back := StyleBoxFlat.new()
	back.bg_color = Color("#1E1418")
	back.border_color = Color("#8A6A3A")
	back.set_border_width_all(2)
	back.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", back)
	_fill.bg_color = FantasySkin.life_color(1.0)
	_fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill", _fill)
	return bar


func _build_label(text: String, font_size: int, color: Color, outline: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", outline)
	return label
