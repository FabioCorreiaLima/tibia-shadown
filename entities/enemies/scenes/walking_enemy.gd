class_name WalkingEnemy
extends StageEnemy
## A monster that only walks up to the player and hurts by touching: the mummy,
## the bat and the wizard of the stage without its own list of monsters.

## These are drawn 16 pixels tall; twice that makes them small monsters (EnemyFigure).
const DRAWN_SCALE := 2.0

## Which way the drawing looks before it is turned.
@export var drawn_facing_right := true
## Moves only while the walk animation says so (it calls set_is_moving).
@export var walks_in_steps := false

var _stepping := false


func _ready() -> void:
	super._ready()
	visuals.scale = Vector2.ONE * DRAWN_SCALE
	_set_life(health_component.max_health)


func _physics_process(_delta: float) -> void:
	if walks_in_steps and not _stepping:
		velocity_component.decelerate()
		velocity_component.move(self)
	else:
		_walk_to_player()
	var side := signf(velocity.x)
	if side != 0.0:
		visuals.scale = Vector2(side if drawn_facing_right else -side, 1.0) * DRAWN_SCALE


func set_is_moving(moving: bool) -> void:
	_stepping = moving
