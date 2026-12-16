extends Node
class_name InputHandler

## Centraliza o processamento de input do jogo,
## evitando que cada script de entidade leia Input diretamente.

## Ações de movimento mapeadas no project.godot.
const ACTION_MOVE_LEFT: StringName = "move_left"
const ACTION_MOVE_RIGHT: StringName = "move_right"
const ACTION_MOVE_UP: StringName = "move_up"
const ACTION_MOVE_DOWN: StringName = "move_down"
const ACTION_DASH: StringName = "dash"
const ACTION_PAUSE: StringName = "pause"
const ACTION_LEFT_CLICK: StringName = "left_click"

## Retorna o vetor de movimento combinando teclado e controles móveis.
## @param mobile_vector Vetor opcional de controles touch (ex: VirtualJoystick).
func get_movement_vector(mobile_vector: Vector2 = Vector2.ZERO) -> Vector2:
	var x := Input.get_action_strength(ACTION_MOVE_RIGHT) - Input.get_action_strength(ACTION_MOVE_LEFT)
	var y := Input.get_action_strength(ACTION_MOVE_DOWN) - Input.get_action_strength(ACTION_MOVE_UP)
	return Vector2(x, y) + mobile_vector

## Retorna true se a ação de dash foi pressionada neste frame.
func is_dash_pressed() -> bool:
	return Input.is_action_just_pressed(ACTION_DASH)

## Retorna true se a ação de pausa foi pressionada neste frame.
func is_pause_pressed() -> bool:
	return Input.is_action_just_pressed(ACTION_PAUSE)

## Retorna true se o clique esquerdo foi pressionado neste frame.
func is_left_click_pressed() -> bool:
	return Input.is_action_just_pressed(ACTION_LEFT_CLICK)

## Retorna a posição do mouse no viewport.
func get_mouse_position() -> Vector2:
	return get_viewport().get_mouse_position()

## Retorna a direção normalizada a partir do vetor de movimento.
func get_movement_direction(mobile_vector: Vector2 = Vector2.ZERO) -> Vector2:
	var vector := get_movement_vector(mobile_vector)
	return vector.normalized()

## Retorna o sufixo direcional para animações com base no vetor.
## Exemplo: "right", "left", "down", "up".
func get_direction_suffix(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x >= 0.0 else "left"
	return "down" if direction.y >= 0.0 else "up"
