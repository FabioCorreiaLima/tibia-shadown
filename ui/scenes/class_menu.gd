extends CanvasLayer

const LegacyMenuLayout = preload("res://ui/scripts/legacy_menu_layout.gd")

var player_class_card_scene = preload('res://ui/scenes/player_class_card.tscn')

signal back_pressed

@onready var grid_container = %GridContainer
@onready var back_button: Button = %BackButton

func _ready():
	back_button.pressed.connect(on_back_pressed)
	var layout := LegacyMenuLayout.install(self, null, true)
	layout.fit_grid(grid_container, 170.0, 3)
	for player_class_id in ClassManager.PLAYER_CLASSES.keys():
		var player_class_card_instance = player_class_card_scene.instantiate()
		grid_container.add_child(player_class_card_instance)
		player_class_card_instance.set_class_card(player_class_id)

func on_back_pressed():
	# Opened on its own (e.g. after a run via the end screen): go back to the hub.
	if get_tree().current_scene == self:
		ScreenTransition.transition_to_scene('res://ui/scenes/MainHubScreen.tscn')
		return
	# Opened as an overlay from the old main menu: let the opener close it.
	ScreenTransition.transition()
	await ScreenTransition.transitioned_halfway
	back_pressed.emit()
