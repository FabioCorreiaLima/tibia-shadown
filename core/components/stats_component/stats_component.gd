class_name StatsComponent
extends Node
## Ataque, defesa, velocidade, resistências e bônus temporários num lugar só.
## A EntityBase cria um e guarda nele todo número que muda o quanto ela bate,
## o quanto aguenta e o quão rápido anda.

signal stats_changed

## Multiplicadores permanentes (talentos, equipamento, fase do chefão).
## Os bônus de magia somam por cima deles.
@export var base_damage_multiplier: float = 1.0:
	set(value):
		base_damage_multiplier = value
		_recalculate()
@export var base_movement_multiplier: float = 1.0:
	set(value):
		base_movement_multiplier = value
		_recalculate()
@export var base_movement_speed: float = 80.0:
	set(value):
		base_movement_speed = value
		stats_changed.emit()
@export var base_defense: float = 0.0:
	set(value):
		base_defense = value
		stats_changed.emit()
## Elemento (DamageCalculator.Element) -> a parte do golpe que ele não leva;
## negativo é fraqueza, leva a mais.
@export var resistances: Dictionary[int, float] = {}
## A parte de qualquer dano que ele não leva, depois da defesa e das resistências.
var protection := 0.0

## Resultados com os bônus. Leia estes; para mudar, mexa na base ou some um bônus.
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


func resistance_to(element: int) -> float:
	return resistances.get(element, 0.0)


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
		get_tree().create_timer(duration, false).timeout.connect(remove_modifier.bind(modifier_id))
	return modifier_id


func remove_modifier(modifier_id: int) -> void:
	if _modifiers.erase(modifier_id):
		_recalculate()


func modifier_count() -> int:
	return _modifiers.size()


func _recalculate() -> void:
	damage_multiplier = base_damage_multiplier
	movement_multiplier = base_movement_multiplier
	bonus_defense = 0.0
	for modifier: Dictionary in _modifiers.values():
		damage_multiplier *= float(modifier["damage"])
		movement_multiplier *= float(modifier["speed"])
		bonus_defense += float(modifier["defense"])
	stats_changed.emit()
