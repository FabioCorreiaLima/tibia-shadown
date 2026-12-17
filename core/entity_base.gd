extends CharacterBody2D
class_name EntityBase

signal health_changed(current_health: float, maximum_health: float)
signal entity_died(entity: EntityBase)

enum EntityState {
	IDLE,
	MOVING,
	ATTACKING,
	STUNNED,
	DEAD
}

## Vida máxima. Se a entidade tem um filho HealthComponent (o jogador e os
## inimigos antigos), ele guarda a vida e esta propriedade lê e escreve nele,
## para existir uma fonte só.
@export var base_max_health: float = 100.0:
	get:
		return _health_node.max_health if _health_node != null else _own_max_health
	set(value):
		if _health_node != null:
			_health_node.max_health = value
		else:
			_own_max_health = value
@export var base_max_mana: float = 100.0
@export var base_movement_speed: float = 80.0
@export var base_defense: float = 0.0
@export var mana_regeneration: float = 0.0
@export var faction: StringName = &"neutral"
@export var immune_elements: PackedInt32Array = PackedInt32Array()
@export var health_bar: ProgressBar
@export var visual_root: CanvasItem

## Vida atual. Mesma regra de base_max_health: com HealthComponent, lê e escreve nele.
var current_health: float:
	get:
		return _health_node.current_health if _health_node != null else _own_health
	set(value):
		if _health_node != null:
			_health_node.current_health = value
		else:
			_own_health = value
var current_mana: float
var state: EntityState = EntityState.IDLE
var base_damage_multiplier: float = 1.0
var base_movement_multiplier: float = 1.0
var damage_multiplier: float = 1.0
var movement_multiplier: float = 1.0
var bonus_defense: float = 0.0

var _active_buffs: Dictionary = {}
var _next_buff_id: int = 0
var _is_dead: bool = false
var _health_node: HealthComponent = null
var _own_health: float = 0.0
var _own_max_health: float = 100.0


func _ready() -> void:
	_health_node = get_node_or_null("HealthComponent") as HealthComponent
	if _health_node != null:
		_health_node.health_changed.connect(_on_health_node_changed)
		_health_node.died.connect(_on_health_node_died)
	else:
		current_health = base_max_health
	current_mana = base_max_mana
	if health_bar == null:
		health_bar = get_node_or_null("HealthBar") as ProgressBar
	if visual_root == null:
		visual_root = get_node_or_null("Visuals") as CanvasItem
	_update_health_bar()


func _process(delta: float) -> void:
	if _is_dead or mana_regeneration <= 0.0 or current_mana >= base_max_mana:
		return
	current_mana = minf(base_max_mana, current_mana + mana_regeneration * delta)


func take_damage(amount: float, element: int = -1) -> float:
	if _is_dead or amount <= 0.0 or is_element_immune(element):
		return 0.0
	var mitigated_damage := maxf(amount - maxf(base_defense + bonus_defense, 0.0), 0.0)
	if mitigated_damage <= 0.0:
		return 0.0
	if _health_node != null:
		# O HealthComponent avisa a mudança, trata a morte e o efeito de dano.
		_health_node.damage(mitigated_damage)
		return mitigated_damage
	current_health = maxf(current_health - mitigated_damage, 0.0)
	_update_health_bar()
	health_changed.emit(current_health, base_max_health)
	_play_hit_feedback()
	if current_health <= 0.0:
		_die()
	return mitigated_damage


func heal(amount: float) -> float:
	if _is_dead or amount <= 0.0:
		return 0.0
	var previous_health := current_health
	if _health_node != null:
		_health_node.heal(amount)
		return current_health - previous_health
	current_health = minf(current_health + amount, base_max_health)
	var healed_amount := current_health - previous_health
	if healed_amount > 0.0:
		_update_health_bar()
		health_changed.emit(current_health, base_max_health)
	return healed_amount


func spend_mana(amount: float) -> bool:
	if amount < 0.0:
		push_error("Mana cost cannot be negative.")
		return false
	if current_mana < amount:
		return false
	current_mana -= amount
	return true


func restore_mana(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var previous_mana := current_mana
	current_mana = minf(current_mana + amount, base_max_mana)
	return current_mana - previous_mana


func apply_spell_buff(
	damage_bonus_multiplier: float,
	defense_bonus_amount: float,
	speed_bonus_multiplier: float,
	duration: float
) -> void:
	if duration <= 0.0:
		push_error("A spell buff must have a positive duration.")
		return
	var buff_id := _next_buff_id
	_next_buff_id += 1
	_active_buffs[buff_id] = {
		"damage": maxf(damage_bonus_multiplier, 0.0),
		"defense": defense_bonus_amount,
		"speed": maxf(speed_bonus_multiplier, 0.0)
	}
	_recalculate_buffs()
	get_tree().create_timer(duration).timeout.connect(_remove_spell_buff.bind(buff_id))


func is_element_immune(element: int) -> bool:
	return element >= 0 and immune_elements.has(element)


func set_state(next_state: EntityState) -> void:
	if _is_dead and next_state != EntityState.DEAD:
		return
	state = next_state


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	state = EntityState.DEAD
	entity_died.emit(self)
	queue_free()


func _on_health_node_changed() -> void:
	_update_health_bar()
	health_changed.emit(current_health, base_max_health)


## O HealthComponent já remove a entidade da cena; aqui só marcamos a morte.
func _on_health_node_died() -> void:
	if _is_dead:
		return
	_is_dead = true
	state = EntityState.DEAD
	entity_died.emit(self)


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


func _remove_spell_buff(buff_id: int) -> void:
	if not _active_buffs.has(buff_id):
		return
	_active_buffs.erase(buff_id)
	_recalculate_buffs()


func _recalculate_buffs() -> void:
	damage_multiplier = base_damage_multiplier
	movement_multiplier = base_movement_multiplier
	bonus_defense = 0.0
	for buff in _active_buffs.values():
		damage_multiplier *= float(buff["damage"])
		movement_multiplier *= float(buff["speed"])
		bonus_defense += float(buff["defense"])
