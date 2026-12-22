extends Node
class_name ArenaTimeManager

signal arena_difficulty_increased(arena_difficulty: int)
## The time is up and the stage's boss is on its way.
signal boss_time_started

const DIFFICULTY_INTERVAL = 5
## Seconds to see the boss fall and its items before the victory screen.
const VICTORY_DELAY := 3.0

@export var end_screen_scene: PackedScene
@onready var timer: Timer = $Timer

var arena_difficulty := 0
## True from the end of the clock until the boss falls.
var boss_time := false
var _finished := false

func _ready() -> void:
	timer.timeout.connect(on_timer_timeout)

func _process(_delta: float) -> void:
	var next_time_target := timer.wait_time - ((arena_difficulty + 1) * DIFFICULTY_INTERVAL)
	if timer.time_left <= next_time_target:
		arena_difficulty += 1
		arena_difficulty_increased.emit(arena_difficulty)

## The clock brings the boss; only its defeat ends the stage. A stage without a
## boss ends with the clock.
func on_timer_timeout() -> void:
	if boss_time or _finished:
		return
	if boss_time_started.get_connections().is_empty():
		finish_stage()
		return
	boss_time = true
	boss_time_started.emit()


func on_boss_defeated(_boss: Node = null) -> void:
	boss_time = false
	# The stage is won: what is left of the hunt can't turn it into a defeat.
	var player := get_tree().get_first_node_in_group(Groups.PLAYER) as EntityBase
	if player != null:
		(player.get_node("HealthComponent") as HealthComponent).invulnerable = true
	await get_tree().create_timer(VICTORY_DELAY, false).timeout
	finish_stage()


func finish_stage() -> void:
	var player := get_tree().get_first_node_in_group(Groups.PLAYER)
	if _finished or player == null or player.is_queued_for_deletion():
		return
	_finished = true
	GameEvents.emit_stage_cleared(StringName(owner.scene_file_path) if owner != null else &"")
	var end_screen_instance := end_screen_scene.instantiate()
	add_child(end_screen_instance)
	end_screen_instance.play_jingle()
	SaveManager.save()
