extends MarginContainer
## Keeps what is inside away from the screen's edge, and on phones from the
## notch and the rounded corners too.


func _ready() -> void:
	resized.connect(_update_margins)
	_update_margins()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_DPI_CHANGE:
		_update_margins()


func _update_margins() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var margins := margins_for(size)
	add_theme_constant_override("margin_left", margins.x)
	add_theme_constant_override("margin_top", margins.y)
	add_theme_constant_override("margin_right", margins.z)
	add_theme_constant_override("margin_bottom", margins.w)


## Left, top, right and bottom margins for a screen of this size.
static func margins_for(screen: Vector2) -> Vector4i:
	var pad_x := clampi(roundi(screen.x * 0.03), 10, 28)
	var pad_y := clampi(roundi(screen.y * 0.02), 10, 24)
	return Vector4i(pad_x, pad_y, pad_x, pad_y) + _notch_insets(screen)


## Width and height the margins take from a screen of this size.
static func taken_by_margins(screen: Vector2) -> Vector2:
	var margins := margins_for(screen)
	return Vector2(margins.x + margins.z, margins.y + margins.w)


## Only on phones: on a desktop the "safe area" can report the taskbar and
## would shrink everything for nothing.
static func _notch_insets(screen: Vector2) -> Vector4i:
	if not OS.has_feature("mobile"):
		return Vector4i.ZERO
	var real := Vector2(DisplayServer.screen_get_size(DisplayServer.window_get_current_screen()))
	var safe := DisplayServer.get_display_safe_area()
	if real.x <= 0.0 or real.y <= 0.0 or not safe.has_area():
		return Vector4i.ZERO
	var scale_to_ui := screen / real
	return Vector4i(
		maxi(0, roundi(safe.position.x * scale_to_ui.x)),
		maxi(0, roundi(safe.position.y * scale_to_ui.y)),
		maxi(0, roundi((real.x - safe.end.x) * scale_to_ui.x)),
		maxi(0, roundi((real.y - safe.end.y) * scale_to_ui.y))
	)
