extends Node
class_name CombatManager

## Gerencia eventos de combate entre entidades de forma centralizada,
## evitando que cada entidade chame diretamente take_damage em outras.

signal damage_dealt(source: EntityBase, target: EntityBase, result: DamageCalculator.DamageResult)
signal heal_applied(source: EntityBase, target: EntityBase, amount: float)
signal entity_died(entity: EntityBase)
signal combat_started(attacker: EntityBase, defender: EntityBase)
signal combat_ended(attacker: EntityBase, defender: EntityBase)

## Registra um ataque de source contra target, aplicando dano e emitindo sinais.
## Retorna o DamageCalculator.DamageResult com os valores finais.
func deal_damage(
	source: EntityBase,
	target: EntityBase,
	base_damage: float,
	element: int = DamageCalculator.Element.PHYSICAL,
) -> DamageCalculator.DamageResult:
	if source == null or target == null:
		push_error("CombatManager: source e target devem ser válidos.")
		var empty := DamageCalculator.DamageResult.new()
		return empty

	var result := DamageCalculator.calculate(
		base_damage * source.damage_multiplier,
		target.stats.defense,
		element,
		target.immune_elements,
	)

	## Aplica no alvo o dano que sobrou depois da defesa.
	if result.total() > 0.0:
		result.final_damage = target.apply_damage(result.total())

	damage_dealt.emit(source, target, result)

	if target.current_health <= 0.0 and not target.is_dead():
		entity_died.emit(target)

	return result

## Aplica cura em um alvo, opcionalmente vindo de uma fonte.
func heal(
	target: EntityBase,
	amount: float,
	source: EntityBase = null,
) -> float:
	if target == null or amount <= 0.0:
		return 0.0

	var healed := target.heal(amount)
	if healed > 0.0:
		heal_applied.emit(source, target, healed)

	return healed

## Emite sinal de início de combate entre duas entidades.
func start_combat(attacker: EntityBase, defender: EntityBase) -> void:
	combat_started.emit(attacker, defender)

## Emite sinal de fim de combate entre duas entidades.
func end_combat(attacker: EntityBase, defender: EntityBase) -> void:
	combat_ended.emit(attacker, defender)
