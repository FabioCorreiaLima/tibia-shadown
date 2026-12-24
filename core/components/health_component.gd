extends Node
class_name HealthComponent

signal died
signal health_changed
signal health_decreased
## Sent instead of died while hold_death is on, so the stage can offer a revive.
signal downed

@export var max_health: float = 10
var current_health: float
## When on, reaching zero health sends downed and waits for revive() or
## finish_death() instead of removing the owner at once.
var hold_death := false
## When on, nothing takes life away (a GM testing a stage); healing still works.
var invulnerable := false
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
## invaders, the training dummies). Returns false when it can't be hurt.
static func hit(target: Node, amount: float, element: int = -1) -> bool:
	var health := target.get_node_or_null("HealthComponent") as HealthComponent
	if health != null:
		health.damage(health.resist(amount, element))
		return true
	if target.has_method("take_damage"):
		target.call("take_damage", amount, element)
		return true
	return false


## A blow after what its owner resists of the element. Weapons go through armor.
func resist(amount: float, element: int) -> float:
	var entity := _get_target() as EntityBase
	return amount if entity == null else DamageCalculator.resist(amount, entity.stats.resistance_to(element))


func damage(damage_amount: float) -> void:
	if invulnerable and damage_amount > 0.0:
		return
	current_health = clamp(current_health - damage_amount, 0, max_health)
	health_changed.emit()
	if damage_amount > 0:
		health_decreased.emit()
	Callable(check_death).call_deferred()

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
