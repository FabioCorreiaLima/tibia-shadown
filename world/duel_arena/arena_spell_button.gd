class_name ArenaSpellButton
extends Control
## A spell of the arena under the finger: holding it casts again as soon as it
## recharges. It takes its own touch, so the other thumb can keep walking.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

signal wanted(key: String)

var key := ""
var held := false
## Physical key that also casts it.
var shortcut: Key = KEY_NONE

var _cooldown := 1.0
var _left := 0.0
var _shade := ColorRect.new()
var _seconds: Label


func _init(spell: Dictionary, vocation: String, side: float, shortcut_key: Key, shortcut_text: String) -> void:
	key = str(spell.get("key", ""))
	name = "Spell_" + key.replace(" ", "_")
	shortcut = shortcut_key
	_cooldown = maxf(float(spell.get("cooldown", 1000)) / 1000.0, 0.05)
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = Control.SIZE_SHRINK_END
	var frame := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#14110E")
	style.border_color = PixelUI.GOLD_LINE
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	frame.add_theme_stylebox_override("panel", style)
	_fill(frame, 0.0)
	var icon := PixelUI.make_icon(ArenaSpells.art(vocation, key)["icon"], side - 8.0)
	_fill(icon, 4.0)
	_shade.color = Color(0, 0, 0, 0.65)
	_fill(_shade, 3.0)
	_seconds = _label("", HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, 20)
	if not DisplayServer.is_touchscreen_available():
		_label(shortcut_text, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_BOTTOM, 16)
	_show_recharge()


func _fill(control: Control, margin: float) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(margin))


func _label(text: String, horizontal: HorizontalAlignment, vertical: VerticalAlignment, font_size: int) -> Label:
	var label := PixelUI.make_label(text, font_size, Color.WHITE, false)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.horizontal_alignment = horizontal
	label.vertical_alignment = vertical
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	_fill(label, 4.0)
	return label


## The server took the cast: starts to recharge.
func start_recharge() -> void:
	_left = _cooldown


func is_ready() -> bool:
	return _left <= 0.0


func let_go() -> void:
	held = false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		held = event.pressed
		if held:
			_want()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo and event.physical_keycode == shortcut:
		held = event.pressed
		if held:
			_want()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_left = maxf(_left - delta, 0.0)
	_show_recharge()
	if held:
		_want()


func _want() -> void:
	if is_ready():
		wanted.emit(key)


func _show_recharge() -> void:
	_shade.anchor_top = 1.0 - _left / _cooldown
	_shade.visible = _left > 0.0
	_seconds.text = str(ceili(_left)) if _left > 0.0 and _cooldown > 1.0 else ""
	modulate = Color(1.15, 1.15, 1.15) if held else Color.WHITE
