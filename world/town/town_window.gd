class_name TownWindow
extends RefCounted
## Base of every window of the town. A window gets the town, opens itself with
## _hub.open_modal() and reaches the other windows through _hub.windows.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")

var _hub: Node


func _init(hub: Node) -> void:
	_hub = hub


## The active character's id on the server.
func _own_id() -> int:
	return int(ApiClient.active_player.get("id", 0))


## A column of rows inside a window, 8 px apart.
func _add_list(body: VBoxContainer, list_name: String) -> VBoxContainer:
	var list := VBoxContainer.new()
	list.name = list_name
	list.add_theme_constant_override("separation", 8)
	body.add_child(list)
	return list


## A line of a list: the text takes the room and the button, if any, the end.
func _make_row(text: String, font_size: int, button: Button = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := PixelUI.make_label(text, font_size, PixelUI.LIGHT_TEXT, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if button != null:
		row.add_child(button)
	return row


func _clear(list: Node) -> void:
	for child in list.get_children():
		child.queue_free()
