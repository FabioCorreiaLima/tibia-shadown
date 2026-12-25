class_name RandomStreamPlayerComponent
extends AudioStreamPlayer
## Plays one of `streams`, the same everywhere.

@export var streams: Array[AudioStream]


func play_random() -> void:
	RandomSound.play(self, streams)
