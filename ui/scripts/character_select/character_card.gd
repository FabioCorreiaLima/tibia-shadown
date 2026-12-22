class_name CharacterCard
extends TapCard
## One character of the account in the list: portrait, name and vocation.

signal picked
## Two quick taps: play with this character at once.
signal picked_twice

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const DOUBLE_TAP_MSEC := 450

var _last_press_msec := -DOUBLE_TAP_MSEC - 1


func _init(character_name: String, player_class: PlayerClass) -> void:
	super()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tapped.connect(_on_tapped)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	row.add_child(PixelUI.make_portrait(player_class.portrait(), 60.0))
	row.add_child(_build_details(character_name, player_class))
	let_taps_through(self)
	set_selected(false)


func _on_tapped() -> void:
	var now := Time.get_ticks_msec()
	var is_double := now - _last_press_msec <= DOUBLE_TAP_MSEC
	_last_press_msec = now
	picked.emit()
	if is_double:
		picked_twice.emit()


func set_selected(on: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#4A3618") if on else PixelUI.PEACH_CARD
	style.border_color = PixelUI.GOLD if on else Color("#A8843E")
	style.set_border_width_all(4 if on else 2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10.0
	style.content_margin_top = 8.0
	style.content_margin_right = 10.0
	style.content_margin_bottom = 8.0
	add_theme_stylebox_override("panel", style)


func _build_details(character_name: String, player_class: PlayerClass) -> VBoxContainer:
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation", 2)
	details.add_child(PixelUI.make_label(character_name, 18, PixelUI.INK))
	details.add_child(PixelUI.make_label("Vocação: %s" % player_class.title, 14, PixelUI.SELECTED))
	details.add_child(PixelUI.make_label(player_class.description, 13, PixelUI.MUTED_TEXT))
	return details