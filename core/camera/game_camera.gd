extends Camera2D

## Zoom on a portrait window (phone held upright).
@export var zoom_vector: Vector2 = Vector2.ONE
## Zoom on a landscape or square window (computer, browser). Zero = the
## same as zoom_vector.
@export var landscape_zoom_vector: Vector2 = Vector2.ZERO

const SMOOTHNESS = 20
## Window is "upright" from this height / width on (same as ScreenScale).
const PORTRAIT_RATIO := 1.2
var target_position = Vector2.ZERO

func _ready() -> void:
	make_current()
	get_tree().root.size_changed.connect(_apply_zoom)
	_apply_zoom()

func _apply_zoom() -> void:
	var window_size := Vector2(get_tree().root.size)
	var landscape := window_size.x > 0.0 and window_size.y / window_size.x < PORTRAIT_RATIO
	if landscape and landscape_zoom_vector != Vector2.ZERO:
		zoom = landscape_zoom_vector
	else:
		zoom = zoom_vector

func _process(delta: float) -> void:
	acquire_target()
	global_position = global_position.lerp(target_position, 1.0 - exp(-delta * SMOOTHNESS))
	
func acquire_target():
	var player_nodes = get_tree().get_nodes_in_group('player')
	if player_nodes.size() > 0:
		var player = player_nodes[0] as Node2D
		target_position = player.global_position
