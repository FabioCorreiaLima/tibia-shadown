extends MarginContainer

@export var base_margin_horizontal: int = 16
@export var base_margin_vertical: int = 16

func _ready() -> void:
	_update_safe_margins()
	get_viewport().size_changed.connect(_update_safe_margins)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED or what == NOTIFICATION_WM_DPI_CHANGE:
		_update_safe_margins()

func _update_safe_margins() -> void:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	var pad_x := clampi(roundi(viewport_size.x * 0.03), 10, 28)
	var pad_y := clampi(roundi(viewport_size.y * 0.02), 10, 24)
	if base_margin_horizontal > 0:
		pad_x = mini(base_margin_horizontal, pad_x) if viewport_size.x < 380.0 else pad_x
	if base_margin_vertical > 0:
		pad_y = mini(base_margin_vertical, pad_y) if viewport_size.y < 520.0 else pad_y

	var safe_left := 0
	var safe_top := 0
	var safe_right := 0
	var safe_bottom := 0

	# The display safe area (notches, rounded corners) only matters on phones.
	# On desktop it can report the taskbar/menu bar and shrink the UI for nothing.
	var screen_index := DisplayServer.window_get_current_screen()
	var screen_size := DisplayServer.screen_get_size(screen_index)
	if OS.has_feature("mobile") and screen_size.x > 0 and screen_size.y > 0:
		var safe_rect := DisplayServer.get_display_safe_area()
		if safe_rect.size.x > 0 and safe_rect.size.y > 0:
			var scale_x := viewport_size.x / float(screen_size.x)
			var scale_y := viewport_size.y / float(screen_size.y)
			safe_left = maxi(0, roundi(safe_rect.position.x * scale_x))
			safe_top = maxi(0, roundi(safe_rect.position.y * scale_y))
			safe_right = maxi(0, roundi((screen_size.x - safe_rect.end.x) * scale_x))
			safe_bottom = maxi(0, roundi((screen_size.y - safe_rect.end.y) * scale_y))

	add_theme_constant_override("margin_left", pad_x + safe_left)
	add_theme_constant_override("margin_top", pad_y + safe_top)
	add_theme_constant_override("margin_right", pad_x + safe_right)
	add_theme_constant_override("margin_bottom", pad_y + safe_bottom)
