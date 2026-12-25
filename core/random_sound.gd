class_name RandomSound
extends RefCounted
## Plays one of many sounds, a little higher or lower each time.

const LOWEST_PITCH := 0.9
const HIGHEST_PITCH := 1.1


## `player` is an AudioStreamPlayer or an AudioStreamPlayer2D.
static func play(player: Node, streams: Array[AudioStream]) -> void:
	if streams.is_empty():
		return
	player.set("pitch_scale", randf_range(LOWEST_PITCH, HIGHEST_PITCH))
	player.set("stream", streams.pick_random())
	player.call("play")
