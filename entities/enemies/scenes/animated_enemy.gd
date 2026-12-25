class_name AnimatedEnemy
extends StageEnemy
## A monster of enemy_roster.json, set up with configure(). Drawn in four
## directions, it walks up to the player and attacks as its family does
## (EnemyAttackProfile): by hand, with vines or shooting.

const BOSS_SPEED := 28
const HIT_FLASH_SECONDS := 0.35
const MUZZLE_DISTANCE := 14.0
const SHOT_GAP := 10.0
const GROUND_ATTACK_SCENE: PackedScene = preload("res://entities/enemies/scenes/enemy_ground_attack.tscn")
const PROJECTILE_SCENE: PackedScene = preload("res://entities/enemies/scenes/enemy_attack_projectile.tscn")

@onready var sprite: AnimatedSprite2D = $Visuals/Texture

## Which monster of enemy_roster.json this is.
var roster_id := ""
## The drawing it uses, which the creature of the day goes by.
var family := ""
var _frames: SpriteFrames
var _profile: EnemyAttackProfile
var _life := 1.0
var _damage := 1.0
var _speed := 0
## Colour of the monster's attacks; its own art is already coloured.
var _tint := Color.WHITE
var _facing := "down"
var _cooldown_left := 0.0
var _flash_left := 0.0
## The attack going on: "melee", "vine" or "projectile"; empty between attacks.
var _attack := ""
var _attack_left := 0.0
## Seconds until the blow lands; below zero when it already did.
var _impact_left := 0.0


## A monster of the roster, as strong as the balance of its stage says. Call
## it before the monster enters the scene.
func configure(entry: Dictionary, frames: SpriteFrames, balance: StageBalance) -> void:
	roster_id = str(entry.get("id", ""))
	family = str(entry.get("family", ""))
	nature = StringName(str(entry["nature"]))
	name = str(entry.get("name", "Enemy")).replace(" ", "")
	_frames = frames
	_profile = EnemyAttackProfile.for_family(family, bool(entry.get("small", false)))
	_life = balance.health_of(entry)
	_damage = balance.damage_of(entry) * ApiClient.danger.damage_multiplier()
	_speed = BOSS_SPEED if bool(entry.get("boss", false)) else _profile.speed
	_tint = Color(str(entry.get("tint", "#FFFFFF")))


func _ready() -> void:
	super._ready()
	if _profile == null:
		push_error("AnimatedEnemy must be configured before it enters the scene tree.")
		queue_free()
		return
	_set_life(_life)
	_set_speed(_speed)
	_cooldown_left = _profile.cooldown * 0.5
	_stand(sprite, _frames, _animation("idle", "down"), _profile.size)
	health_component.health_decreased.connect(_flash)


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _flash_left > 0.0:
		_flash_left -= delta
		return
	if not _attack.is_empty():
		_advance_attack(delta)
		return
	_walk_to_player()
	_face(velocity_component.velocity)
	var target := _find_target()
	if target != null and _profile.wants_to_attack(global_position.distance_to(target.global_position), _cooldown_left):
		_start_attack(target)
		return
	var walk := _animation("walk" if velocity_component.velocity.length() > 1.0 else "idle", _facing)
	if sprite.animation != walk and _frames.has_animation(walk):
		sprite.play(walk)


## Turns to where the monster walks; standing still keeps the last facing.
func _face(direction: Vector2) -> void:
	if maxf(absf(direction.x), absf(direction.y)) > 0.1:
		_facing = AnimationComponent.direction_suffix(direction)


func _animation(movement: String, facing: String) -> StringName:
	return StringName(("small" if _profile.small else "") + movement + facing)


## A blow makes the monster blink and stop what it was doing.
func _flash() -> void:
	var animation := _animation("hitflash", _facing)
	if not _frames.has_animation(animation):
		animation = StringName("hitflash" + _facing)
	if _frames.has_animation(animation):
		_flash_left = minf(_seconds(animation, _frames.get_frame_count(animation)), HIT_FLASH_SECONDS)
		_attack = ""
		sprite.play(animation)


## How long this many frames of the animation last.
func _seconds(animation: StringName, count: int) -> float:
	return float(count) / maxf(_frames.get_animation_speed(animation), 1.0)


func _start_attack(target: Node2D) -> void:
	_facing = AnimationComponent.direction_suffix(target.global_position - global_position)
	var mode := _profile.mode_for(global_position.distance_to(target.global_position))
	var animation := _profile.attack_animation(mode, _facing)
	if not _frames.has_animation(animation):
		return
	var count := _frames.get_frame_count(animation)
	_attack = mode
	_attack_left = _seconds(animation, count)
	_impact_left = _seconds(animation, mini(_profile.impact_frame(mode), count - 1))
	_cooldown_left = _profile.cooldown
	sprite.play(animation)


func _advance_attack(delta: float) -> void:
	velocity_component.decelerate()
	velocity_component.move(self)
	_attack_left -= delta
	if _impact_left >= 0.0:
		_impact_left -= delta
		if _impact_left <= 0.0:
			_impact_left = -1.0
			_land_attack()
	if _attack_left <= 0.0:
		_attack = ""


func _land_attack() -> void:
	var target := _find_target()
	if target == null:
		return
	var direction := global_position.direction_to(target.global_position)
	match _attack:
		"melee":
			if global_position.distance_to(target.global_position) <= _profile.attack_range:
				strike(target, _blow(), attack_element, title())
		"vine":
			var vine := GROUND_ATTACK_SCENE.instantiate() as EnemyGroundAttack
			vine.configure(direction, _blow(), attack_element, _tint, title())
			_add_to_stage(vine, global_position)
		_:
			_shoot(direction)


## What one blow takes: its strength, more with the rage.
func _blow() -> float:
	return _damage * rage.damage_multiplier()


## One shot for each direction of the family, side by side.
func _shoot(direction: Vector2) -> void:
	var directions := _profile.shot_directions(direction)
	for index in directions.size():
		var shot := PROJECTILE_SCENE.instantiate() as EnemyAttackProjectile
		shot.configure(directions[index], _blow(), attack_element, title(), _tint, _profile)
		var side := float(index - (directions.size() - 1) / 2) * SHOT_GAP
		_add_to_stage(shot, global_position + direction * MUZZLE_DISTANCE + direction.orthogonal() * side)


## Attacks live apart from the monster, which may die before they land.
func _add_to_stage(attack: Node2D, at: Vector2) -> void:
	var layer := Groups.entities_layer(self)
	layer.add_child(attack)
	attack.global_position = at
