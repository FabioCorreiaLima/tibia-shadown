class_name HudToggle
extends Button
## The eye of the town and of the stages: hides what is written over the game
## and brings it back. The choice stays on this device (GameSettings).

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const EYE_OPEN: Texture2D = preload("res://ui/art/icons/eye_open.png")
const EYE_CLOSED: Texture2D = preload("res://ui/art/icons/eye_closed.png")

var _parts: Array[Control]


## `parts` are the pieces of the screen it hides.
func _init(parts: Array[Control]) -> void:
	name = "HudToggle"
	_parts = parts
	custom_minimum_size = Vector2(50, 46)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FantasySkin.apply_button(self, "navy", 16)
	add_theme_constant_override("icon_max_width", 26)
	pressed.connect(_toggle)


func _ready() -> void:
	_show_choice()


func _toggle() -> void:
	GameSettings.set_hud_hidden(not GameSettings.is_hud_hidden())
	_show_choice()


func _show_choice() -> void:
	var hidden_now := GameSettings.is_hud_hidden()
	for part in _parts:
		part.visible = not hidden_now
	icon = EYE_CLOSED if hidden_now else EYE_OPEN
	# Not a tooltip: an open one takes the first Back, and the window stays open.
	accessibility_name = "Mostrar os dados na tela" if hidden_now else "Ocultar os dados da tela"
