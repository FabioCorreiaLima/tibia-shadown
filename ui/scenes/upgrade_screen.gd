extends CanvasLayer

const PixelUI = preload("res://ui/scripts/pixel_ui.gd")
const CARD_WIDTH := 116.0

signal upgrade_selected(upgrade: AbilityUpgrade)

@export var upgrade_card_scene: PackedScene
@onready var card_container: Container = %CardContainer
@onready var animation_player: AnimationPlayer = $AnimationPlayer

func _ready() -> void:
	get_tree().paused = true
	_frame_cards()


## Puts the cards in a framed window with a title, three side by side.
func _frame_cards() -> void:
	var margin: MarginContainer = $MarginContainer
	var center := CenterContainer.new()
	margin.add_child(center)
	var panel := PixelUI.make_panel()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(PixelUI.make_label("Escolha uma magia", 20, PixelUI.GOLD, true))
	card_container.reparent(box, false)
	var gap := float(card_container.get_theme_constant("h_separation"))
	card_container.custom_minimum_size.x = CARD_WIDTH * 3.0 + gap * 2.0
	
func set_ability_upgrades(upgrades: Array[AbilityUpgrade]) -> void:
	var delay = 0
	for upgrade in upgrades:
		var card_instance = upgrade_card_scene.instantiate()
		card_container.add_child(card_instance)
		card_instance.set_ability_upgrade(upgrade)
		card_instance.play_in(delay)
		card_instance.selected.connect(on_upgrade_selected.bind(upgrade))
		delay += 0.2

func on_upgrade_selected(upgrade: AbilityUpgrade) -> void:
	upgrade_selected.emit(upgrade)
	animation_player.play('out')
	await animation_player.animation_finished
	get_tree().paused = false
	queue_free()
