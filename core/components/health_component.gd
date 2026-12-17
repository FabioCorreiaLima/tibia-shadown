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
var _down := false

func _ready() -> void:
	current_health = max_health

func damage(damage_amount: float) -> void:
	current_health = clamp(current_health - damage_amount, 0, max_health)
	health_changed.emit()
	if damage_amount > 0:
		health_decreased.emit()
	Callable(check_death).call_deferred()

func heal(heal_amount):
	damage(-heal_amount)

func get_health_percent() -> float:
	if max_health <= 0: return 0
	return min(current_health / max_health, 1)

func check_death():
	if current_health != 0 or _down:
		return
	if hold_death:
		_down = true
		downed.emit()
		return
	_down = true
	if owner != null and owner.is_in_group(Groups.ENEMY):
		var events := get_node_or_null("/root/GameEvents")
		if events != null:
			var data: Resource = owner.get_game_data() if owner.has_method("get_game_data") else null
			events.emit_enemy_killed(owner as Node2D, data)
	died.emit()
	owner.queue_free()

func revive(amount: float) -> void:
	_down = false
	current_health = clampf(amount, 1.0, max_health)
	health_changed.emit()

func finish_death() -> void:
	hold_death = false
	_down = false
	current_health = 0
	check_death()
