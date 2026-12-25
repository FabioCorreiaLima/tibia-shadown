class_name TownDesk
extends Node
## Opens windows and screens over the town and keeps the player still while
## one of them is open.

const SHOP_SCREEN := preload("res://ui/scenes/shop_screen.tscn")
const MISSIONS_SCREEN := preload("res://ui/scenes/missions_screen.tscn")
## Above the town's HUD (3) and the raid banner (5).
const WINDOW_LAYER := 6

var _player: Player
var _open_windows := 0


func setup(player: Player) -> void:
	_player = player


## Nothing is open.
func is_clear() -> bool:
	return _open_windows == 0


## Opens a window: the parts of ModalShell plus its "layer" and the "close" to call.
func open_modal(title: String, subtitle: String, max_size: Vector2) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.name = "Modal_" + title.validate_node_name()
	layer.layer = WINDOW_LAYER
	get_parent().add_child(layer)
	var shell := ModalShell.build(layer, title, layer.queue_free, max_size, subtitle)
	shell["layer"] = layer
	shell["close"] = layer.queue_free
	_track(layer)
	return shell


func open_screen(scene: PackedScene, setup_screen: Callable = Callable()) -> Node:
	var screen := scene.instantiate()
	if setup_screen.is_valid():
		setup_screen.call(screen)
	if screen is CanvasLayer:
		(screen as CanvasLayer).layer = WINDOW_LAYER
	if screen.has_signal("back_pressed"):
		screen.connect("back_pressed", screen.queue_free)
	_track(screen)
	get_parent().add_child(screen)
	return screen


func open_shop(merchant: String) -> void:
	open_screen(SHOP_SCREEN, func(screen: Node) -> void: screen.set("merchant", merchant))


func open_missions() -> void:
	open_screen(MISSIONS_SCREEN)


func open_feedback() -> void:
	_track(FeedbackWindow.open(get_parent()))


## Counts open windows: one may open before the last one is gone, and the talk
## key only works with none open.
func _track(window: Node) -> void:
	_open_windows += 1
	_player.input.enabled = false
	window.tree_exited.connect(func() -> void:
		_open_windows -= 1
		if is_instance_valid(_player):
			_player.input.enabled = is_clear()
	)
