class_name HuntSpeed
extends Node
## Runs the hunt at normal or double speed. At double speed everything goes twice
## as fast: the clock, the monsters that come and the player's own blows. The hunt
## is the same one, over in half the time, so what it pays does not change.

const NORMAL := 1.0
const DOUBLE := 2.0

## The player's choice, kept for the next hunts until the game closes.
static var chosen := NORMAL


func _init() -> void:
	name = "HuntSpeed"
	# Works through the pauses, where the windows must run at normal speed.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	Engine.time_scale = NORMAL if get_tree().paused else chosen


func _exit_tree() -> void:
	Engine.time_scale = NORMAL


static func toggle() -> void:
	chosen = NORMAL if is_double() else DOUBLE


static func is_double() -> bool:
	return chosen == DOUBLE
