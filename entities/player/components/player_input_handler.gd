extends Node
class_name PlayerInputHandler

## Controlador de input específico para o jogador.
## Centraliza leitura de teclado, controles móveis e gamepad.

@export var mobile_controls: Node

var _movement_vector: Vector2 = Vector2.ZERO

## Retorna o vetor de movimento combinando teclado e controles móveis.
func get_movement_vector() -> Vector2:
	var x := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var y := Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	_movement_vector = Vector2(x, y)

	if mobile_controls != null and mobile_controls.has_method("get_movement_vector"):
		var mobile: Variant = mobile_controls.get_movement_vector()
		if mobile is Vector2:
			_movement_vector += mobile

	return _movement_vector

## Retorna true se a ação de dash foi pressionada neste frame.
func is_dash_pressed() -> bool:
	return Input.is_action_just_pressed("dash")

## Retorna true se a ação de pausa foi pressionada neste frame.
func is_pause_pressed() -> bool:
	return Input.is_action_just_pressed("pause")

## Retorna o sufixo direcional para animações.
func get_direction_suffix(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x >= 0.0 else "left"
	return "down" if direction.y >= 0.0 else "up"
