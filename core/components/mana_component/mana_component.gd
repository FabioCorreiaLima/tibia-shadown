class_name ManaComponent
extends Node
## Mana e regeneração: gastar, recuperar e regenerar com o tempo.

signal mana_changed(current: float, maximum: float)

@export var max_mana: float = 100.0:
	set(value):
		max_mana = maxf(value, 0.0)
		current_mana = minf(current_mana, max_mana)
@export var regeneration_per_second: float = 0.0

var current_mana: float = 0.0:
	set(value):
		var clamped := clampf(value, 0.0, max_mana)
		var changed := not is_equal_approx(clamped, current_mana)
		current_mana = clamped
		if changed:
			mana_changed.emit(current_mana, max_mana)
## Para a regeneração, por exemplo quando o dono morre.
var paused: bool = false


func _ready() -> void:
	refill()


func _process(delta: float) -> void:
	if paused or regeneration_per_second <= 0.0 or current_mana >= max_mana:
		return
	restore(regeneration_per_second * delta)


func refill() -> void:
	current_mana = max_mana


func can_spend(amount: float) -> bool:
	return amount >= 0.0 and current_mana >= amount


func spend(amount: float) -> bool:
	if not can_spend(amount):
		return false
	current_mana -= amount
	return true


## Devolve mana e diz quanto entrou de fato.
func restore(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var previous := current_mana
	current_mana += amount
	return current_mana - previous
