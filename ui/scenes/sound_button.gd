extends Button

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pressed.connect(on_pressed)
	# The project theme gives every button the fantasy red style; the
	# menus that need a green "go" button re-skin it with FantasySkin.

func on_pressed() -> void:
	$RandomStreamPlayerComponent.play_random()
