extends RefCounted
class_name EntityStateMachine

## Máquina de estado base para entidades (jogador, inimigos, bosses).
## Fornece transições controladas e sinais de mudança de estado.

signal state_changed(previous: State, current: State)
signal state_entered(state: State)
signal state_exited(state: State)

## Estados possíveis de uma entidade.
enum State {
	IDLE,
	MOVING,
	ATTACKING,
	STUNNED,
	DEAD,
}

var current_state: State = State.IDLE
var _previous_state: State = State.IDLE
var _is_locked: bool = false

## Altera o estado da entidade se não estiver travado e o estado for diferente.
## Retorna true se a transição ocorreu.
func transition_to(new_state: State) -> bool:
	if _is_locked:
		return false
	if current_state == new_state:
		return false

	_previous_state = current_state
	current_state = new_state

	state_exited.emit(_previous_state)
	state_entered.emit(new_state)
	state_changed.emit(_previous_state, new_state)

	return true

## Retorna true se a entidade está no estado especificado.
func is_in(state: State) -> bool:
	return current_state == state

## Retorna true se a entidade pode agir (não está STUNNED ou DEAD).
func can_act() -> bool:
	return current_state != State.STUNNED and current_state != State.DEAD

## Trava a máquina de estado, impedindo transições.
## Útil durante animações ou cortes de cena.
func lock() -> void:
	_is_locked = true

## Destrava a máquina de estado.
func unlock() -> void:
	_is_locked = false

## Reinicia para IDLE.
func reset_to_idle() -> void:
	transition_to(State.IDLE)
