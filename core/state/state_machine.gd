class_name StateMachine
extends Node
## Estados de uma entidade: parado, andando, atacando, atordoado, morto.
## Fase 1: existe sozinho, sem ninguém usar ainda. A ligação vem na Fase 3.

enum State {
	IDLE,
	MOVING,
	ATTACKING,
	STUNNED,
	DEAD
}

signal state_changed(previous: State, current: State)

## Estados dos quais ninguém sai sozinho (só com force).
const LOCKED_STATES: Array[State] = [State.DEAD]

@export var initial_state: State = State.IDLE

var current_state: State = State.IDLE

var _previous_state: State = State.IDLE


func _ready() -> void:
	current_state = initial_state
	_previous_state = current_state


func is_locked() -> bool:
	return current_state in LOCKED_STATES


## Troca de estado. Sem force, um estado travado não deixa sair.
func transition_to(next_state: State, force: bool = false) -> bool:
	if next_state == current_state:
		return false
	if is_locked() and not force:
		return false
	_previous_state = current_state
	current_state = next_state
	state_changed.emit(_previous_state, current_state)
	return true


func is_state(state: State) -> bool:
	return current_state == state
