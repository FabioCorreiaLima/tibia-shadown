class_name CharacterCard
extends PanelContainer
## One character of the account in the list: portrait, name and vocation.

signal pressed
## Two quick taps: play with this character at once.
signal double_pressed

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const DOUBLE_TAP_MSEC := 450

var _last_press_msec := -DOUBLE_TAP_MSEC - 1


func _init(character_name: String, player_class: PlayerClass) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	row.add_child(_build_portrait(player_class))
	row.add_child(_build_details(character_name, player_class))
	_ignore_mouse(row)
	set_selected(false)


func _gui_input(event: InputEvent) -> void:
	var is_press: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) \
		or (event is InputEventScreenTouch and event.pressed)
	if not is_press:
		return
	var now := Time.get_ticks_msec()
	var is_double := now - _last_press_msec <= DOUBLE_TAP_MSEC
	_last_press_msec = now
	pressed.emit()
	if is_double:
		double_pressed.emit()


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


func _build_portrait(player_class: PlayerClass) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(60, 60)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0E0C0A")
	style.border_color = PixelUI.GOLD_LINE
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(4.0)
	frame.add_theme_stylebox_override("panel", style)

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(48, 48)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = player_class.portrait()
	frame.add_child(portrait)
	return frame


func _build_details(character_name: String, player_class: PlayerClass) -> VBoxContainer:
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation", 2)
	details.add_child(PixelUI.make_label(character_name, 18, PixelUI.INK))
	details.add_child(PixelUI.make_label("Vocação: %s" % player_class.title, 14, PixelUI.SELECTED))
	details.add_child(PixelUI.make_label(player_class.description, 13, PixelUI.MUTED_TEXT))
	return details


## The whole card is one button, so nothing inside it catches the tap.
static func _ignore_mouse(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control:
			_ignore_mouse(child)
