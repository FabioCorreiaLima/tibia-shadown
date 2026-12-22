class_name InputComponent
extends Node
## Teclado, joystick virtual e toque viram sinais. É a única peça do jogador que
## lê o Input. O AIComponent (monstros) e o NetworkSyncComponent (jogador remoto)
## vão emitir os mesmos sinais; assim o resto da entidade não precisa saber se
## quem decide é uma pessoa, o computador ou a rede.

## A direção que se quer andar, já normalizada. Sai a cada quadro; é zero quando
## nada está apertado.
signal move_requested(direction: Vector2)
## Pediu o dash (tecla ou botão do toque).
signal dash_requested
## Pediu um ataque numa posição do mundo. Só sai com attack_action preenchida.
signal attack_requested(target_position: Vector2)

## Desligado, o jogador para onde está (uma janela aberta, por exemplo).
@export var enabled: bool = true:
	set(value):
		if enabled and not value:
			movement_vector = Vector2.ZERO
			move_requested.emit(Vector2.ZERO)
		enabled = value
@export var move_left_action: StringName = &"move_left"
@export var move_right_action: StringName = &"move_right"
@export var move_up_action: StringName = &"move_up"
@export var move_down_action: StringName = &"move_down"
@export var dash_action: StringName = &"dash"
## Vazio: o jogador não ataca por tecla (as habilidades atacam sozinhas).
@export var attack_action: StringName = &""
## Joystick virtual: qualquer nó com get_movement_vector() -> Vector2.
@export var mobile_controls: Node

## Teclado e toque somados, sem normalizar. Só leitura de fora.
var movement_vector: Vector2 = Vector2.ZERO


func _process(_delta: float) -> void:
	if not enabled:
		return
	movement_vector = read_movement_vector()
	move_requested.emit(movement_vector.normalized())


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event.is_action_pressed(dash_action):
		dash_requested.emit()
	elif not attack_action.is_empty() and event.is_action_pressed(attack_action):
		attack_requested.emit(_aim_position())


## Teclado mais joystick virtual, do jeito que o jogo sempre leu.
func read_movement_vector() -> Vector2:
	var x := Input.get_action_strength(move_right_action) - Input.get_action_strength(move_left_action)
	var y := Input.get_action_strength(move_down_action) - Input.get_action_strength(move_up_action)
	var vector := Vector2(x, y)
	if mobile_controls != null and mobile_controls.has_method("get_movement_vector"):
		var touch: Variant = mobile_controls.call("get_movement_vector")
		if touch is Vector2:
			vector += touch
	return vector


## Onde o mouse está no mundo (zero se o dono não for um nó de desenho).
func _aim_position() -> Vector2:
	var owner_item := get_parent() as CanvasItem
	return owner_item.get_global_mouse_position() if owner_item != null else Vector2.ZERO
