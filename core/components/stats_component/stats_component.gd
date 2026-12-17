class_name StatsComponent
extends Node
## Defense, speed, damage and movement multipliers and element immunities of
## an entity, plus the temporary buffs from spells. Every number that changes
## how hard an entity hits or how fast it moves lives here.

signal stats_changed

@export var base_defense: float = 0.0:
	set(value):
		base_defense = value
		stats_changed.emit()
@export var base_movement_speed: float = 80.0:
	set(value):
		base_movement_speed = value
		stats_changed.emit()
## Permanent multipliers (talents, equipment, boss phase). Buffs stack on top.
@export var base_damage_multiplier: float = 1.0:
	set(value):
		base_damage_multiplier = value
		_recalculate()
@export var base_movement_multiplier: float = 1.0:
	set(value):
		base_movement_multiplier = value
		_recalculate()
@export var immune_elements: PackedInt32Array = PackedInt32Array()

## Results after buffs. Read them; change the base values or add a buff instead.
var damage_multiplier: float = 1.0
var movement_multiplier: float = 1.0
var bonus_defense: float = 0.0

var _buffs: Dictionary = {}
var _next_buff_id: int = 0


func total_defense() -> float:
	return base_defense + bonus_defense


func movement_speed() -> float:
	return base_movement_speed * movement_multiplier


func is_element_immune(element: int) -> bool:
	return element >= 0 and immune_elements.has(element)


## Adds a temporary buff and returns its id. The buff ends by itself after
## duration seconds; remove_buff ends it sooner.
func add_buff(damage_bonus: float, defense_bonus: float, speed_bonus: float, duration: float) -> int:
	if duration <= 0.0:
		push_error("A spell buff must have a positive duration.")
		return -1
	var buff_id := _next_buff_id
	_next_buff_id += 1
	_buffs[buff_id] = {
		"damage": maxf(damage_bonus, 0.0),
		"defense": defense_bonus,
		"speed": maxf(speed_bonus, 0.0),
	}
	_recalculate()
	if is_inside_tree():
		get_tree().create_timer(duration).timeout.connect(remove_buff.bind(buff_id))
	return buff_id


func remove_buff(buff_id: int) -> void:
	if _buffs.erase(buff_id):
		_recalculate()


func active_buff_count() -> int:
	return _buffs.size()


func _recalculate() -> void:
	damage_multiplier = base_damage_multiplier
	movement_multiplier = base_movement_multiplier
	bonus_defense = 0.0
	for buff: Dictionary in _buffs.values():
		damage_multiplier *= float(buff["damage"])
		movement_multiplier *= float(buff["speed"])
		bonus_defense += float(buff["defense"])
	stats_changed.emit()
