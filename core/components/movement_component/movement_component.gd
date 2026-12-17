class_name MovementComponent
extends Node
## Velocidade, aceleração e dash de um corpo. Quem decide para onde ir
## (InputComponent, AIComponent, rede) só manda a direção; aqui ficam a conta e o
## move_and_slide. A velocidade máxima vem do StatsComponent da entidade, então
## talentos, equipamento e buffs de magia valem de verdade no movimento.

## Depois de cada passo, com a velocidade que ficou.
signal moved(velocity: Vector2)
## O dash começou, na direção pedida (zero se nada estava apertado).
signal dashed(direction: Vector2)
## O dash terminou. Ainda falta o tempo de recarga para dar outro.
signal dash_finished

@export var enabled: bool = true
## Velocidade máxima quando não há StatsComponent ligado.
@export var base_speed: float = 40.0
## Quanto mais alto, mais rápido o corpo pega a velocidade pedida.
@export var acceleration: float = 30.0
@export var dash_speed: float = 250.0
@export var dash_acceleration: float = 50.0
@export var dash_duration: float = 0.4
@export var dash_cooldown: float = 0.2

## O corpo que anda. A entidade preenche.
var body: CharacterBody2D = null
## De onde sai a velocidade máxima. Sem ele, vale base_speed.
var stats: StatsComponent = null

## Velocidade máxima de agora, com os bônus.
var max_speed: float:
	get:
		return stats.movement_speed if stats != null else base_speed

var velocity: Vector2 = Vector2.ZERO
var dashing: bool = false
var can_dash: bool = true
## A última direção pedida.
var direction: Vector2 = Vector2.ZERO

var _dash_time_left: float = 0.0
var _cooldown_left: float = 0.0


## Ligado ao move_requested de quem decide.
func set_direction(new_direction: Vector2) -> void:
	direction = new_direction.limit_length(1.0)


## Começa um dash, se der. Devolve false durante o dash e a recarga.
func start_dash() -> bool:
	if dashing or not can_dash:
		return false
	dashing = true
	can_dash = false
	_dash_time_left = dash_duration
	_cooldown_left = dash_cooldown
	dashed.emit(direction)
	return true


## Anda como antes: no _process, e não no _physics_process.
func _process(delta: float) -> void:
	step(delta)


## Um passo: conta o tempo do dash, acelera e move o corpo.
func step(delta: float) -> void:
	_tick_dash(delta)
	if not enabled or body == null or not body.is_inside_tree():
		return
	if dashing:
		_accelerate(dash_speed, dash_acceleration, delta)
	else:
		_accelerate(max_speed, acceleration, delta)
	body.velocity = velocity
	body.move_and_slide()
	velocity = body.velocity
	moved.emit(velocity)


func _accelerate(speed: float, rate: float, delta: float) -> void:
	velocity = velocity.lerp(direction * speed, 1.0 - exp(-rate * delta))


func _tick_dash(delta: float) -> void:
	if dashing:
		_dash_time_left -= delta
		if _dash_time_left <= 0.0:
			dashing = false
			dash_finished.emit()
	elif not can_dash:
		_cooldown_left -= delta
		if _cooldown_left <= 0.0:
			can_dash = true
