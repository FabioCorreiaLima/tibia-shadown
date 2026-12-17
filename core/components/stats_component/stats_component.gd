class_name StatsComponent
extends Node
## Ataque, defesa, velocidade, imunidades e bônus temporários num lugar só.
## Fase 1: existe ao lado do EntityBase; a troca das entidades vem na Fase 3.

signal stats_changed

@export var base_damage_multiplier: float = 1.0
@export var base_movement_speed: float = 80.0
@export var base_defense: float = 0.0
@export var immune_elements: PackedInt32Array = PackedInt32Array()

var damage_multiplier: float = 1.0
var movement_multiplier: float = 1.0
var bonus_defense: float = 0.0

var defense: float:
	get:
		return maxf(base_defense + bonus_defense, 0.0)

var movement_speed: float:
	get:
		return base_movement_speed * movement_multiplier

var _modifiers: Dictionary = {}
var _next_id: int = 0


func _ready() -> void:
	_recalculate()


func is_element_immune(element: int) -> bool:
	return element >= 0 and immune_elements.has(element)


## Soma um bônus. Com duração > 0 ele some sozinho; sem duração, use remove_modifier().
func add_modifier(damage_mult: float = 1.0, defense_add: float = 0.0, speed_mult: float = 1.0, duration: float = 0.0) -> int:
	var modifier_id := _next_id
	_next_id += 1
	_modifiers[modifier_id] = {
		"damage": maxf(damage_mult, 0.0),
		"defense": defense_add,
		"speed": maxf(speed_mult, 0.0),
	}
	_recalculate()
	if duration > 0.0 and is_inside_tree():
		get_tree().create_timer(duration).timeout.connect(remove_modifier.bind(modifier_id))
	return modifier_id


func remove_modifier(modifier_id: int) -> void:
	if _modifiers.erase(modifier_id):
		_recalculate()


func _recalculate() -> void:
	damage_multiplier = base_damage_multiplier
	movement_multiplier = 1.0
	bonus_defense = 0.0
	for modifier in _modifiers.values():
		damage_multiplier *= float(modifier["damage"])
		movement_multiplier *= float(modifier["speed"])
		bonus_defense += float(modifier["defense"])
	stats_changed.emit()
