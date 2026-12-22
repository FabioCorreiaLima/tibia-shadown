class_name TownWindow
extends RefCounted
## Base of every window of the town. A window gets the town, opens itself with
## _hub.open_modal() and reaches the other windows through _hub.windows.

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const LOADING_TEXT := "Carregando..."

var _hub: Node


func _init(hub: Node) -> void:
	_hub = hub


## The active character's id on the server.
func _own_id() -> int:
	return int(ApiClient.active_player.get("id", 0))


## A column of rows that scrolls when it doesn't fit in the window.
func _add_list(body: VBoxContainer, list_name: String, separation: int = 8) -> VBoxContainer:
	var scroll := TouchScroll.new(separation)
	scroll.content.name = list_name
	body.add_child(scroll)
	return scroll.content as VBoxContainer


## A line of a list: the text takes the room and the button, if any, the end.
func _make_row(text: String, font_size: int, button: Button = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := PixelUI.make_label(text, font_size, PixelUI.LIGHT_TEXT, false)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if button != null:
		_dock(button)
		row.add_child(button)
	return row


## A button at the end of a row keeps its own width.
func _dock(button: Button) -> void:
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Leaves only this line in the list: "Carregando...", nothing found, an error.
func _show_only(list: Node, text: String) -> void:
	PixelUI.clear(list)
	list.add_child(PixelUI.make_label(text, 14, PixelUI.MUTED_TEXT, true))


## How much the character has, always in sight: "gold" or "gem".
func _add_balance(parent: Node, icon: String, label_name: String) -> Label:
	var label := PixelUI.make_label("", 15, PixelUI.GOLD, false)
	label.name = label_name
	parent.add_child(PixelUI.with_icon(icon, label))
	return label


static func _gold_text() -> String:
	return "Seu ouro: %d" % PlayerInventory.gold()


static func _gems_text() -> String:
	return "Suas gemas: %d" % maxi(ApiClient.gems, 0)
