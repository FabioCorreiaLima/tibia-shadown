extends CharacterBody2D
class_name EntityBase
## Base of every creature in the game (player, monsters, bosses). It keeps no
## numbers of its own: life is in the HealthComponent, mana in the
## ManaComponent, defense, speed and buffs in the StatsComponent, and the
## current state in a StateMachine. The properties below are shortcuts
## to those components, so the scenes and data that set them keep working.

signal health_changed(current_health: float, maximum_health: float)
## Took this much life from someone; `source` is the name of the spell, or WEAPON.
signal damage_dealt(source: String, amount: float)
## Someone with this title took life from here; element is -1 for none.
signal damage_taken(attacker: String, element: int, amount: float)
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
		return mana.regeneration_per_second
	set(value):
		mana.regeneration_per_second = value
@export var resistances: Dictionary[int, float] = {}:
	get:
		return stats.resistances
	set(value):
		stats.resistances = value
## A barra da cena. Quem desenha é o HealthBarComponent, criado no _ready.
@export var health_bar: ProgressBar
@export var visual_root: CanvasItem

## Components every entity has. Created here, so no scene needs to add them.
var stats: StatsComponent = StatsComponent.new()
## Desenha a barra de vida. Fica null quando a entidade não tem barra.
var health_bar_component: HealthBarComponent = null
var mana: ManaComponent = ManaComponent.new()
var state_machine: StateMachine = StateMachine.new()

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
var state: StateMachine.State:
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

## The source of a blow that is not a spell.
const WEAPON := ""

## The most defense and immunities take from a blow, from 0 to 1 (all of it).
var max_blocked_share := 1.0

var _is_dead: bool = false
var _health_node: HealthComponent = null
var _own_health: float = 0.0
var _own_max_health: float = 100.0
var _hit_flash: Tween = null
## The color to go back to after the flash.
var _color_at_rest := Color.WHITE


func _init() -> void:
	stats.name = "StatsComponent"
	mana.name = "ManaComponent"
	state_machine.name = "StateMachine"
	add_child(stats)
	add_child(mana)
	add_child(state_machine)


func _ready() -> void:
	_health_node = get_node_or_null("HealthComponent") as HealthComponent
	if _health_node != null:
		_health_node.health_changed.connect(_on_health_node_changed)
		_health_node.died.connect(_on_health_node_died)
		_health_node.set_parent_entity(self)
	else:
		current_health = base_max_health
	if health_bar == null:
		health_bar = get_node_or_null("HealthBar") as ProgressBar
	_setup_health_bar_component()
	if visual_root == null:
		visual_root = get_node_or_null("Visuals") as CanvasItem
	_update_health_bar()


func is_dead() -> bool:
	return _is_dead


## Damage before defense: the DamageCalculator takes off defense and
## resistances, then the HealthComponent (or local fallback) applies it.
func take_damage(amount: float, element: int = -1) -> float:
	if _is_dead or amount <= 0.0:
		return 0.0
	var result := DamageCalculator.calculate(amount, stats.defense, stats.resistance_to(element))
	return apply_damage(maxf(result.final_damage, amount * (1.0 - max_blocked_share)), element)


## Removes damage that was already calculated (defense and resistances done),
## less the share its protection keeps away.
## Delegates to HealthComponent when present, otherwise uses local storage.
## Returns the life it took.
func apply_damage(amount: float, element: int = -1) -> float:
	if _is_dead or amount <= 0.0:
		return 0.0
	amount *= 1.0 - stats.protection
	if _health_node != null:
		# The HealthComponent reports the change, handles death and the hit effect.
		return _health_node.damage(amount, element)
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
	current_health += DamageCalculator.calculate_heal(amount, base_max_health, current_health)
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
	stats.add_modifier(damage_bonus_multiplier, defense_bonus_amount, speed_bonus_multiplier, duration)


## Changes the state. A dead entity stays dead.
func set_state(next_state: StateMachine.State) -> void:
	state_machine.transition_to(next_state)


func _die() -> void:
	if _is_dead:
		return
	_mark_dead()
	queue_free()


func _mark_dead() -> void:
	_is_dead = true
	mana.paused = true
	state_machine.transition_to(StateMachine.State.DEAD, true)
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


## Dados de jogo desta entidade (EnemyData, BossData...). A base não tem.
func get_game_data() -> GameData:
	return null


## What the player calls it.
func title() -> String:
	var data := get_game_data()
	return String(name) if data == null else data.display_name


func _setup_health_bar_component() -> void:
	health_bar_component = get_node_or_null("HealthBarComponent") as HealthBarComponent
	if health_bar_component == null and health_bar != null:
		health_bar_component = HealthBarComponent.new()
		health_bar_component.name = "HealthBarComponent"
		# A barra das entidades fica sempre à mostra, como antes.
		health_bar_component.show_only_when_damaged = false
		health_bar_component.bar = health_bar
		add_child(health_bar_component)


func _update_health_bar() -> void:
	if health_bar_component != null:
		health_bar_component.set_health(current_health, base_max_health)


func _play_hit_feedback() -> void:
	if visual_root == null:
		return
	# Hit again while still red: the color at rest is the one from before.
	if _hit_flash != null and _hit_flash.is_running():
		_hit_flash.kill()
	else:
		_color_at_rest = visual_root.modulate
	_hit_flash = create_tween()
	_hit_flash.tween_property(visual_root, "modulate", Color(1.0, 0.45, 0.45), 0.06)
	_hit_flash.tween_property(visual_root, "modulate", _color_at_rest, 0.12)
