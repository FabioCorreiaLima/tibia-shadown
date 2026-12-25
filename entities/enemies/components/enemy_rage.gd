class_name EnemyRage
extends Timer
## A monster left alive gets angrier: at each step it hits harder, walks faster
## and its outline burns redder. Bosses have their own phases and don't use this.

## Seconds between one step and the next. At the start the player only has the
## weapon and every monster takes long to fall; two minutes later the spells are
## there and hardly any lives past eight seconds. So the wait shrinks meanwhile.
const FIRST_STEP_SECONDS := 20.0
const LAST_STEP_SECONDS := 8.0
const FULL_PACE_DIFFICULTY := 24
const DAMAGE_PER_STEP := 0.2
const SPEED_PER_STEP := 0.1
## One outline for each step; there are as many steps as colours.
const OUTLINES: Array[Color] = [Color("#FFC93C"), Color("#FF7A1A"), Color("#FF2418")]

signal grew

var step := 0


func _init() -> void:
	name = "Rage"
	wait_time = FIRST_STEP_SECONDS
	autostart = true
	timeout.connect(_grow)


## The wait for a monster that comes at this difficulty (ArenaTimeManager).
static func step_seconds(arena_difficulty: int) -> float:
	return lerpf(FIRST_STEP_SECONDS, LAST_STEP_SECONDS, minf(float(arena_difficulty) / FULL_PACE_DIFFICULTY, 1.0))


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
