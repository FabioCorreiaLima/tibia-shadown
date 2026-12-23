class_name WalkingEnemy
extends EnemyBase
## A monster that only walks up to the player and hurts by touching: the mummy,
## the bat and the wizard of the stage without its own list of monsters.

## These are drawn 16 pixels tall; twice that makes them small monsters (EnemyFigure).
const DRAWN_SCALE := 2.0

## Which way the drawing looks before it is turned.
@export var drawn_facing_right := true
## Moves only while the walk animation says so (it calls set_is_moving).
@export var walks_in_steps := false

@onready var health_component: HealthComponent = $HealthComponent
@onready var velocity_component: VelocityComponent = $VelocityComponent
@onready var _visuals: Node2D = $Visuals

var _stepping := false


func _ready() -> void:
	super._ready()
	_visuals.scale = Vector2.ONE * DRAWN_SCALE
	health_component.max_health *= ApiClient.danger_health_multiplier()
	health_component.current_health = health_component.max_health
	($HurtboxComponent as HurtboxComponent).hit.connect(($HitRandomAudioPlayerComponent as RandomStreamPlayer2DComponent).play_random)


func _physics_process(_delta: float) -> void:
	if walks_in_steps and not _stepping:
		velocity_component.decelerate()
	else:
		velocity_component.accelerate_to_player()
	velocity_component.move(self)
	var side := signf(velocity.x)
	if side != 0.0:
		_visuals.scale = Vector2(side if drawn_facing_right else -side, 1.0) * DRAWN_SCALE


func set_is_moving(moving: bool) -> void:
	_stepping = moving
