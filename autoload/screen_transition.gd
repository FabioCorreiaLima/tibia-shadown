extends CanvasLayer
## The curtain between two screens: closes, lets the change happen halfway
## (`transitioned_halfway`) and opens again.

signal transitioned_halfway

## True from the start of a change of scene until it happens, so a second tap
## doesn't start another one.
var _changing_scene := false


func transition() -> void:
	$AnimationPlayer.play('default')
	await transitioned_halfway
	$AnimationPlayer.play_backwards('default')


func transition_to_scene(scene_path: String, unpause_tree: bool = false) -> void:
	if _changing_scene:
		return
	_changing_scene = true
	transition()
	await transitioned_halfway
	if unpause_tree:
		get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)
	_changing_scene = false


## Called by the animation when the screen is covered.
func emit_transition_halfway() -> void:
	transitioned_halfway.emit()
