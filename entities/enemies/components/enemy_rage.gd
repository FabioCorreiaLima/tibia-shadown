class_name EnemyRage
extends Timer
## A monster left alive gets angrier: at each step it hits harder, walks faster
## and its outline burns redder. Bosses have their own phases and don't use this.

## Seconds of the hunt between one step and the next.
const STEP_SECONDS := 15.0
const DAMAGE_PER_STEP := 0.2
const SPEED_PER_STEP := 0.1
## One outline for each step; there are as many steps as colours.
const OUTLINES: Array[Color] = [Color("#FFC93C"), Color("#FF7A1A"), Color("#FF2418")]

signal grew

var step := 0


func _init() -> void:
	name = "Rage"
	wait_time = STEP_SECONDS
	autostart = true
	timeout.connect(_grow)


func damage_multiplier() -> float:
	return 1.0 + DAMAGE_PER_STEP * step


func speed_multiplier() -> float:
	return 1.0 + SPEED_PER_STEP * step


func outline() -> Color:
	return OUTLINES[step - 1]


func _grow() -> void:
	step += 1
	if step == OUTLINES.size():
		stop()
	grew.emit()
