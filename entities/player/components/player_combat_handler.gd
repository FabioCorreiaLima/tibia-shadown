extends Node
class_name PlayerCombatHandler

## Controlador de combate do jogador por colisão.
## Extrai a lógica de dano por contato do Player para um componente separado.

@export var damage_interval: float = 0.5
@export var damage_amount: float = 1.0
@export var hurtbox_area: Area2D

signal damage_dealt
signal body_entered(body: Node2D)
signal body_exited(body: Node2D)

var number_colliding_bodies: int = 0
var _damage_timer: Timer

func _ready() -> void:
	_damage_timer = Timer.new()
	_damage_timer.wait_time = damage_interval
	_damage_timer.one_shot = true
	add_child(_damage_timer)
	_damage_timer.timeout.connect(_on_damage_timeout)

	if hurtbox_area != null:
		hurtbox_area.body_entered.connect(_on_body_entered)
		hurtbox_area.body_exited.connect(_on_body_exited)

## Verifica se deve aplicar dano por colisão (chamado periodicamente).
func check_deal_damage() -> void:
	if number_colliding_bodies == 0 or not _damage_timer.is_stopped():
		return
	_apply_damage()
	_damage_timer.start()

## Aplica dano através do HealthComponent do jogador (se existir).
func _apply_damage() -> void:
	var owner := get_owner()
	if owner == null:
		return
	var health_component := owner.get_node_or_null("HealthComponent")
	if health_component != null and health_component.has_method("damage"):
		health_component.damage(damage_amount)
		damage_dealt.emit()

func _on_body_entered(body: Node2D) -> void:
	if get_owner() == null:
		return
	var owner := get_owner() as Node2D
	if owner == null:
		return
	var dash_component := owner.get_node_or_null("DashComponent")
	if dash_component != null and dash_component.get("dashing", false):
		return

	number_colliding_bodies += 1
	body_entered.emit(body)
	check_deal_damage()

func _on_body_exited(body: Node2D) -> void:
	if number_colliding_bodies == 0:
		return
	number_colliding_bodies -= 1
	body_exited.emit(body)

func _on_damage_timeout() -> void:
	check_deal_damage()
