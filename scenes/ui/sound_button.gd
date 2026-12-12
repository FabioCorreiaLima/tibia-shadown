extends Button

const DragonHudButtons = preload("res://scripts/ui/dragon_hud_buttons.gd")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pressed.connect(on_pressed)
	DragonHudButtons.apply_if_available(self)

func on_pressed() -> void:
	$RandomStreamPlayerComponent.play_random()
