class_name ManaComponent
extends Node
## Mana e regeneração. Fase 1: existe ao lado do EntityBase; a troca vem na Fase 3.

signal mana_changed(current: float, maximum: float)

var current_mana: float = 0.0

@export var max_mana: float = 100.0:
	set(value):
		max_mana = maxf(value, 0.0)
		current_mana = minf(current_mana, max_mana)
@export var regeneration_per_second: float = 0.0


func _ready() -> void:
	current_mana = max_mana
	mana_changed.emit(current_mana, max_mana)


func _process(delta: float) -> void:
	if regeneration_per_second <= 0.0 or current_mana >= max_mana:
		return
	restore(regeneration_per_second * delta)


func can_spend(amount: float) -> bool:
	return amount >= 0.0 and current_mana >= amount


func spend(amount: float) -> bool:
	if not can_spend(amount):
		return false
	current_mana -= amount
	mana_changed.emit(current_mana, max_mana)
	return true


func restore(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var previous := current_mana
	current_mana = minf(current_mana + amount, max_mana)
	if current_mana != previous:
		mana_changed.emit(current_mana, max_mana)
	return current_mana - previous
