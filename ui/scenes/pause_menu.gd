extends CanvasLayer
## The pause of a hunt: go on, its statistics so far, options or back to the town.

const LegacyMenuLayout = preload("res://ui/scripts/legacy_menu_layout.gd")
const OPTIONS_MENU := preload("res://ui/scenes/options_menu.tscn")
const TOWN_SCENE := "res://world/town/hub_world.tscn"

var _layout: Node
## True while it closes or the options open: the next tap waits.
var _busy := false

@onready var resume_button: Button = %ResumeButton
@onready var options_button: Button = %OptionsButton
@onready var quit_button: Button = %QuitButton


func _ready() -> void:
	get_tree().paused = true
	HuntStatisticsWindow.add_button(self, resume_button.get_parent(), 1)
	_layout = LegacyMenuLayout.install(self, %PanelContainer, false, 260.0, 360.0)
	resume_button.pressed.connect(close)
	options_button.pressed.connect(_open_options)
	quit_button.pressed.connect(ScreenTransition.transition_to_scene.bind(TOWN_SCENE, true))
	$AnimationPlayer.play('default')
	_layout.open()
	resume_button.grab_focus.call_deferred(true)


## The options, when open, are above and hear the key first.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if _busy:
		return
	_busy = true
	$AnimationPlayer.play_backwards('default')
	await _layout.close()
	get_tree().paused = false
	queue_free()


func _open_options() -> void:
	if _busy:
		return
	_busy = true
	ScreenTransition.transition()
	await ScreenTransition.transitioned_halfway
	var options := OPTIONS_MENU.instantiate()
	options.back_pressed.connect(_close_options.bind(options), CONNECT_ONE_SHOT)
	add_child(options)


func _close_options(options: Node) -> void:
	ScreenTransition.transition()
	await ScreenTransition.transitioned_halfway
	options.queue_free()
	_busy = false
