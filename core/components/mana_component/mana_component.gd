class_name ManaComponent
extends Node
## Mana of an entity: spending, restoring and regeneration over time.

signal mana_changed(current_mana: float, max_mana: float)

@export var max_mana: float = 100.0:
	set(value):
		max_mana = maxf(value, 0.0)
		current_mana = minf(current_mana, max_mana)
## Mana gained per second.
@export var regeneration: float = 0.0

var current_mana: float = 0.0:
	set(value):
		var clamped := clampf(value, 0.0, max_mana)
		if is_equal_approx(clamped, current_mana):
			current_mana = clamped
			return
		current_mana = clamped
		mana_changed.emit(current_mana, max_mana)
## Stops regeneration, for example when the owner dies.
var paused: bool = false


func _process(delta: float) -> void:
	if paused or regeneration <= 0.0 or current_mana >= max_mana:
		return
	current_mana += regeneration * delta


func refill() -> void:
	current_mana = max_mana


func has_mana(amount: float) -> bool:
	return current_mana >= amount


func spend(amount: float) -> bool:
	if amount < 0.0:
		push_error("Mana cost cannot be negative.")
		return false
	if current_mana < amount:
		return false
	current_mana -= amount
	return true


## Gives mana back and returns how much was actually added.
func restore(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var previous := current_mana
	current_mana += amount
	return current_mana - previous
