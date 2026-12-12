extends MarginContainer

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

	var screen_index := DisplayServer.window_get_current_screen()
	var screen_size := DisplayServer.screen_get_size(screen_index)
	if screen_size.x <= 0 or screen_size.y <= 0:
		return

	var safe_rect := DisplayServer.get_display_safe_area()
	if safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		safe_rect = Rect2i(Vector2i.ZERO, screen_size)

	var scale_x := viewport_size.x / float(screen_size.x)
	var scale_y := viewport_size.y / float(screen_size.y)
	add_theme_constant_override("margin_left", roundi(safe_rect.position.x * scale_x))
	add_theme_constant_override("margin_top", roundi(safe_rect.position.y * scale_y))
	add_theme_constant_override(
		"margin_right",
		roundi((screen_size.x - safe_rect.end.x) * scale_x)
	)
	add_theme_constant_override(
		"margin_bottom",
		roundi((screen_size.y - safe_rect.end.y) * scale_y)
	)
