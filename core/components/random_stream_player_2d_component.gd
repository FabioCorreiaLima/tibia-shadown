class_name RandomStreamPlayer2DComponent
extends AudioStreamPlayer2D
## Plays one of `streams` from a place in the world.

@export var streams: Array[AudioStream]


func play_random() -> void:
	RandomSound.play(self, streams)
