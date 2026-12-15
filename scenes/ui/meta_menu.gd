extends CanvasLayer

const LegacyMenuLayout = preload("res://scripts/ui/legacy_menu_layout.gd")

signal back_pressed

@export var upgrades: Array[MetaUpgrade] = []

var meta_upgrade_car_scene = preload('res://scenes/ui/meta_upgrade_card.tscn')

@onready var grid_container = %GridContainer
@onready var back_button: Button = %BackButton

func _ready():
	back_button.pressed.connect(on_back_pressed)
	var layout := LegacyMenuLayout.install(self, null, true)
	layout.fit_grid(grid_container, 170.0, 3)

	for upgrade in upgrades:
		var meta_upgrade_card_instance = meta_upgrade_car_scene.instantiate()
		grid_container.add_child(meta_upgrade_card_instance)
		meta_upgrade_card_instance.set_meta_upgrade(upgrade)

func on_back_pressed():
	# Opened on its own (e.g. after a run via the end screen): go back to the hub.
	if get_tree().current_scene == self:
		ScreenTransition.transition_to_scene('res://scenes/ui/MainHubScreen.tscn')
		return
	# Opened as an overlay from the old main menu: let the opener close it.
	ScreenTransition.transition()
	await ScreenTransition.transitioned_halfway
	back_pressed.emit()
