class_name StageEnemy
extends EnemyBase
## A common monster of a stage: walks after the player and is hurt through its
## HealthComponent. The danger level played makes it tougher.

@onready var health_component: HealthComponent = $HealthComponent
@onready var velocity_component: VelocityComponent = $VelocityComponent
@onready var visuals: Node2D = $Visuals


func _ready() -> void:
	super._ready()
	($HurtboxComponent as HurtboxComponent).hit.connect(($HitRandomAudioPlayerComponent as RandomStreamPlayer2DComponent).play_random)


func title() -> String:
	return StageCreatures.name_of(self)


## Its life at the danger level being played.
func _set_life(amount: float) -> void:
	health_component.max_health = amount * ApiClient.danger.health_multiplier()
	health_component.current_health = health_component.max_health


func _walk_to_player() -> void:
	velocity_component.accelerate_to_player()
	velocity_component.move(self)


## Shows the drawing in the size of its class, feet on the monster's position.
func _stand(sprite: AnimatedSprite2D, frames: SpriteFrames, standing: StringName, size: String) -> void:
	var figure := EnemyFigure.of(frames, standing, size)
	sprite.sprite_frames = frames
	sprite.scale = Vector2.ONE * figure.scale
	sprite.position.y = figure.sprite_y
	($Visuals/ShadowComponent as Node2D).scale *= figure.bulk
	sprite.play(standing)


## A monster's blow: the player's gear softens it. `attacker` is the monster's name.
static func strike(target: Node, damage: float, element: int, attacker: String) -> void:
	if target is Player:
		(target as Player).take_monster_hit(damage, element, attacker)
	elif HealthComponent.hit(target, damage) == HealthComponent.CANT_BE_HURT:
		push_error("A monster hit something that can't be hurt: %s" % target.name)
