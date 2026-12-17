class_name HealthBarComponent
extends Node
## Barra de vida acima da entidade. Fase 1: existe sozinho, sem ninguém usar ainda.

@export var bar: ProgressBar
@export var show_only_when_damaged: bool = true

var maximum_health: float = 1.0
var current_health: float = 1.0


func _ready() -> void:
	if bar == null:
		bar = get_parent().get_node_or_null("HealthBar") as ProgressBar
	setup(maximum_health, current_health)


func setup(max_health: float, health: float = -1.0) -> void:
	maximum_health = maxf(max_health, 1.0)
	current_health = health if health >= 0.0 else maximum_health
	refresh()


func set_health(health: float, max_health: float = -1.0) -> void:
	if max_health > 0.0:
		maximum_health = maxf(max_health, 1.0)
	current_health = clampf(health, 0.0, maximum_health)
	refresh()


func health_fraction() -> float:
	return clampf(current_health / maxf(maximum_health, 1.0), 0.0, 1.0)


func refresh() -> void:
	if bar == null:
		return
	bar.max_value = 1.0
	bar.value = health_fraction()
	if show_only_when_damaged:
		bar.visible = health_fraction() < 1.0
