extends Node
class_name HealthComponent

signal died
signal health_changed
signal health_decreased
## A blow landed: how strong it was and its element (-1 for none).
signal hurt(amount: float, element: int)
## Life came back, this much of it.
signal healed(amount: float)
## Sent instead of died while hold_death is on, so the stage can offer a revive.
signal downed

## The answer of hit() for something with no life of its own.
const CANT_BE_HURT := -1.0

@export var max_health: float = 10
var current_health: float
## When on, reaching zero health sends downed and waits for revive() or
## finish_death() instead of removing the owner at once.
var hold_death := false
## When on, nothing takes life away (a GM testing a stage); healing still works.
var invulnerable := false
## How much harder every blow lands: 1.05 is 5% more.
var weakness := 1.0
var _down := false
var _parent_entity: Node = null

## Registers the node that is removed (and reported) when this component dies.
## Without it, the scene owner is used, so a standalone component still works.
func set_parent_entity(entity: Node) -> void:
	_parent_entity = entity

func _ready() -> void:
	current_health = max_health

## A weapon hit on anything that can be hurt: straight to its HealthComponent,
## or through take_damage when its life is kept somewhere else (the server's
## invaders, the training dummies). Returns the life it took, or CANT_BE_HURT.
static func hit(target: Node, amount: float, element: int = -1) -> float:
	var health := target.get_node_or_null("HealthComponent") as HealthComponent
	if health != null:
		return health.damage(health.resist(amount, element), element)
	if target.has_method("take_damage"):
		return target.call("take_damage", amount, element)
	return CANT_BE_HURT


## A blow after its owner's weakness and what it resists of the element. Weapons go through armor.
func resist(amount: float, element: int) -> float:
	amount *= weakness
	var entity := _get_target() as EntityBase
	return amount if entity == null else DamageCalculator.resist(amount, entity.stats.resistance_to(element))


## Returns the life it took.
func damage(damage_amount: float, element: int = -1) -> float:
	if invulnerable and damage_amount > 0.0:
		return 0.0
	var before := current_health
	current_health = clamp(current_health - damage_amount, 0, max_health)
	health_changed.emit()
	if damage_amount > 0:
		health_decreased.emit()
	var lost := before - current_health
	if lost > 0.0:
		hurt.emit(damage_amount, element)
	elif lost < 0.0:
		healed.emit(-lost)
	Callable(check_death).call_deferred()
	return lost

func heal(heal_amount: float) -> void:
	damage(-heal_amount)

func get_health_percent() -> float:
	if max_health <= 0: return 0
	return min(current_health / max_health, 1)

func _get_target() -> Node:
	return _parent_entity if _parent_entity != null else owner

func check_death() -> void:
	if current_health != 0 or _down:
		return
	_down = true
	if hold_death:
		downed.emit()
		return
	var target := _get_target()
	if target != null and target.is_in_group(Groups.ENEMY):
		var events := get_node_or_null("/root/GameEvents")
		if events != null:
			var data: Resource = target.get_game_data() if target.has_method("get_game_data") else null
			events.emit_enemy_killed(target as Node2D, data)
	died.emit()
	if target != null:
		target.queue_free()

func revive(amount: float) -> void:
	_down = false
	current_health = clampf(amount, 1.0, max_health)
	health_changed.emit()

func finish_death() -> void:
	hold_death = false
	_down = false
	current_health = 0
	check_death()
