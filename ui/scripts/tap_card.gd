class_name TapCard
extends PanelContainer
## A panel that works as one button: tapped with the mouse or a finger, or with
## Enter when it has the focus. It answers when the press is let go on it, so a
## drag that scrolls the list never picks a card.
##
## Only mouse events count: a touch also arrives as a mouse press, and taking
## both would make one tap look like two.

signal tapped

var _pressed := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		accept_event()
		tapped.emit()
		return
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		_pressed = true
	elif _pressed:
		_pressed = false
		if Rect2(Vector2.ZERO, size).has_point(click.position):
			tapped.emit()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_SCROLL_BEGIN:
			_pressed = false
		NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT:
			queue_redraw()
		NOTIFICATION_DRAW:
			if has_focus(true):
				draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color("#F2D27A"), false, 2.0)


## Nothing inside the card may catch the tap.
static func let_taps_through(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		let_taps_through(child)
