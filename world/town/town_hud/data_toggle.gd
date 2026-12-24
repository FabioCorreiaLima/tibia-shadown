class_name TownDataToggle
extends Button
## The small arrow at the end of the town's buttons: folds the data at the top
## and the chat away and brings them back. The choice stays on this device.

const ARROW := Vector2(7.0, 4.0)

var _parts: Array[Control]


## `parts` are what it folds away.
func _init(parts: Array[Control]) -> void:
	name = "DataToggle"
	_parts = parts
	custom_minimum_size = Vector2(32, 40)
	FantasySkin.apply_button(self, "navy", 15)
	pressed.connect(_toggle)


func _ready() -> void:
	_show_choice()


func _toggle() -> void:
	GameSettings.set_town_data_hidden(not GameSettings.is_town_data_hidden())
	_show_choice()


func _show_choice() -> void:
	var folded := GameSettings.is_town_data_hidden()
	for part in _parts:
		part.visible = not folded
	# Not a tooltip: an open one takes the first Back, and the window stays open.
	accessibility_name = "Mostrar os dados" if folded else "Ocultar os dados"
	queue_redraw()


## Up while there is something to fold, down when there is something to open.
func _draw() -> void:
	var tip := ARROW if GameSettings.is_town_data_hidden() else -ARROW
	var middle := size / 2.0
	draw_polyline([middle + Vector2(-ARROW.x, -tip.y), middle + Vector2(0, tip.y), middle + Vector2(ARROW.x, -tip.y)],
		FantasySkin.TEXT, 3.0)
