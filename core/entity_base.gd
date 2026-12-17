extends CharacterBody2D
class_name EntityBase
## Base of every creature in the game (player, monsters, bosses). It keeps no
## numbers of its own: life is in the HealthComponent, mana in the
## ManaComponent, defense, speed and buffs in the StatsComponent, and the
## current state in an EntityStateMachine. The properties below are shortcuts
## to those components, so the scenes and data that set them keep working.

signal health_changed(current_health: float, maximum_health: float)
signal entity_died(entity: EntityBase)

@export var base_max_health: float = 100.0:
	get:
		return _health_node.max_health if _health_node != null else _own_max_health
	set(value):
		if _health_node != null:
			_health_node.max_health = value
		else:
			_own_max_health = value
@export var base_max_mana: float = 100.0:
	get:
		return mana.max_mana
	set(value):
		mana.max_mana = value
@export var base_movement_speed: float = 80.0:
	get:
		return stats.base_movement_speed
	set(value):
		stats.base_movement_speed = value
@export var base_defense: float = 0.0:
	get:
		return stats.base_defense
	set(value):
		stats.base_defense = value
@export var mana_regeneration: float = 0.0:
	get:
		return mana.regeneration
	set(value):
		mana.regeneration = value
@export var faction: StringName = &"neutral"
@export var immune_elements: PackedInt32Array = PackedInt32Array():
	get:
		return stats.immune_elements
	set(value):
		stats.immune_elements = value
@export var health_bar: ProgressBar
@export var visual_root: CanvasItem

## Components every entity has. Created here, so no scene needs to add them.
var stats: StatsComponent = StatsComponent.new()
var mana: ManaComponent = ManaComponent.new()
var state_machine: EntityStateMachine = EntityStateMachine.new()

## Life. With a HealthComponent child (the player and the animated monsters)
## it reads and writes that component, so there is one source.
var current_health: float:
	get:
		return _health_node.current_health if _health_node != null else _own_health
	set(value):
		if _health_node != null:
			_health_node.current_health = value
		else:
			_own_health = value
var current_mana: float:
	get:
		return mana.current_mana
	set(value):
		mana.current_mana = value
var state: EntityStateMachine.State:
	get:
		return state_machine.current_state
var base_damage_multiplier: float:
	get:
		return stats.base_damage_multiplier
	set(value):
		stats.base_damage_multiplier = value
var base_movement_multiplier: float:
	get:
		return stats.base_movement_multiplier
	set(value):
		stats.base_movement_multiplier = value
## Results after buffs, read only.
var damage_multiplier: float:
	get:
		return stats.damage_multiplier
var movement_multiplier: float:
	get:
		return stats.movement_multiplier
var bonus_defense: float:
	get:
		return stats.bonus_defense

var _is_dead: bool = false
var _health_node: HealthComponent = null
var _own_health: float = 0.0
var _own_max_health: float = 100.0


func _init() -> void:
	stats.name = "StatsComponent"
	mana.name = "ManaComponent"
	add_child(stats)
	add_child(mana)


func _ready() -> void:
	_health_node = get_node_or_null("HealthComponent") as HealthComponent
	if _health_node != null:
		_health_node.health_changed.connect(_on_health_node_changed)
		_health_node.died.connect(_on_health_node_died)
	else:
		current_health = base_max_health
	mana.refill()
	if health_bar == null:
		health_bar = get_node_or_null("HealthBar") as ProgressBar
	if visual_root == null:
		visual_root = get_node_or_null("Visuals") as CanvasItem
	_update_health_bar()


func is_dead() -> bool:
	return _is_dead


## Damage before defense: the DamageCalculator takes off defense and
## immunities, then apply_damage removes the rest from life.
func take_damage(amount: float, element: int = -1) -> float:
	if _is_dead or amount <= 0.0:
		return 0.0
	var result := DamageCalculator.calculate(
		amount, stats.total_defense(), 1.0, element, stats.immune_elements
	)
	return apply_damage(result.damage_applied)


## Removes damage that was already calculated (defense and immunities done).
func apply_damage(amount: float) -> float:
	if _is_dead or amount <= 0.0:
		return 0.0
	if _health_node != null:
		# The HealthComponent reports the change, handles death and the hit effect.
		_health_node.damage(amount)
		return amount
	current_health = maxf(current_health - amount, 0.0)
	_update_health_bar()
	health_changed.emit(current_health, base_max_health)
	_play_hit_feedback()
	if current_health <= 0.0:
		_die()
	return amount


func heal(amount: float) -> float:
	if _is_dead or amount <= 0.0:
		return 0.0
	var previous_health := current_health
	if _health_node != null:
		_health_node.heal(amount)
		return current_health - previous_health
	current_health += DamageCalculator.calculate_heal(amount, 1.0, base_max_health, current_health)
	var healed_amount := current_health - previous_health
	if healed_amount > 0.0:
		_update_health_bar()
		health_changed.emit(current_health, base_max_health)
	return healed_amount


func spend_mana(amount: float) -> bool:
	return mana.spend(amount)


func restore_mana(amount: float) -> float:
	return mana.restore(amount)


func apply_spell_buff(
	damage_bonus_multiplier: float,
	defense_bonus_amount: float,
	speed_bonus_multiplier: float,
	duration: float
) -> void:
	stats.add_buff(damage_bonus_multiplier, defense_bonus_amount, speed_bonus_multiplier, duration)


func is_element_immune(element: int) -> bool:
	return stats.is_element_immune(element)


## Changes the state. A dead entity stays dead.
func set_state(next_state: EntityStateMachine.State) -> void:
	state_machine.transition_to(next_state)


func _die() -> void:
	if _is_dead:
		return
	_mark_dead()
	queue_free()


func _mark_dead() -> void:
	_is_dead = true
	mana.paused = true
	state_machine.transition_to(EntityStateMachine.State.DEAD)
	state_machine.lock()
	entity_died.emit(self)


func _on_health_node_changed() -> void:
	_update_health_bar()
	health_changed.emit(current_health, base_max_health)


## The HealthComponent already removes the entity from the scene; here we
## only mark the death.
func _on_health_node_died() -> void:
	if _is_dead:
		return
	_mark_dead()


func _update_health_bar() -> void:
	if health_bar == null:
		return
	health_bar.max_value = 1.0
	health_bar.value = current_health / maxf(base_max_health, 1.0)


func _play_hit_feedback() -> void:
	if visual_root == null:
		return
	var original_modulate := visual_root.modulate
	var tween := create_tween()
	tween.tween_property(visual_root, "modulate", Color(1.0, 0.45, 0.45), 0.06)
	tween.tween_property(visual_root, "modulate", original_modulate, 0.12)
