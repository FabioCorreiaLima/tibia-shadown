extends Node
## Testes da Fase 1 (parte 2): StateMachine, DamageCalculator e HealthBarComponent.

var _failed := false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var machine := StateMachine.new()
	add_child(machine)
	_check(machine.is_state(StateMachine.State.IDLE), "A máquina não começa parada.")
	_check(machine.transition_to(StateMachine.State.MOVING), "Não andou saindo de IDLE.")
	_check(not machine.transition_to(StateMachine.State.MOVING), "Aceitou repetir o mesmo estado.")
	# Lambdas copiam variáveis simples; um Array guarda o valor de volta.
	var reached_stunned := [false]
	machine.state_changed.connect(func(_previous, current): reached_stunned[0] = current == StateMachine.State.STUNNED)
	_check(machine.transition_to(StateMachine.State.STUNNED), "Não foi de MOVING para STUNNED.")
	_check(reached_stunned[0], "state_changed não avisou o novo estado.")
	machine.transition_to(StateMachine.State.DEAD)
	_check(not machine.transition_to(StateMachine.State.IDLE), "Saiu de DEAD sem forçar.")
	_check(machine.transition_to(StateMachine.State.IDLE, true), "Não saiu de DEAD nem forçando.")

	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var plain := DamageCalculator.calculate(30.0, 10.0, -1, PackedInt32Array(), 0.0, 2.0, rng)
	_check(is_equal_approx(plain.final_damage, 20.0), "Dano com defesa saiu errado.")
	_check(not plain.is_critical, "Marcou crítico sem chance de crítico.")
	var guarded := DamageCalculator.calculate(5.0, 50.0, -1, PackedInt32Array(), 0.0, 2.0, rng)
	_check(is_equal_approx(guarded.final_damage, 0.0), "Dano negativo passou pela defesa.")
	var immune := DamageCalculator.calculate(30.0, 0.0, 2, PackedInt32Array([2]), 0.0, 2.0, rng)
	_check(immune.is_immune and is_equal_approx(immune.total(), 0.0), "Imunidade a elemento não barrou o dano.")
	var always_crit := DamageCalculator.calculate(10.0, 0.0, -1, PackedInt32Array(), 1.0, 2.0, rng)
	_check(always_crit.is_critical and is_equal_approx(always_crit.final_damage, 20.0), "Crítico não dobrou o dano.")

	var bar_node := ProgressBar.new()
	add_child(bar_node)
	var health_bar := HealthBarComponent.new()
	health_bar.bar = bar_node
	health_bar.show_only_when_damaged = false
	add_child(health_bar)
	health_bar.setup(200.0)
	_check(is_equal_approx(bar_node.value, 1.0), "A barra não começa cheia.")
	health_bar.set_health(50.0)
	_check(is_equal_approx(bar_node.value, 0.25), "A barra não seguiu a vida.")
	_check(is_equal_approx(health_bar.health_fraction(), 0.25), "A fração de vida saiu errada.")

	if not _failed:
		print("Base test (part 2) passed.")
	get_tree().quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
