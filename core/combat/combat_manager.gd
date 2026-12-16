extends Node
class_name CombatManager

## Gerencia eventos de combate entre entidades de forma centralizada,
## evitando que cada entidade chame diretamente take_damage em outras.

signal damage_dealt(source: EntityBase, target: EntityBase, result: DamageCalculator.DamageResult)
signal heal_applied(source: EntityBase, target: EntityBase, amount: float)
signal entity_died(entity: EntityBase)
signal combat_started(attacker: EntityBase, defender: EntityBase)
signal combat_ended(attacker: EntityBase, defender: EntityBase)

var _calculator: DamageCalculator = DamageCalculator.new()

## Registra um ataque de source contra target, aplicando dano e emitindo sinais.
## Retorna o DamageCalculator.DamageResult com os valores finais.
func deal_damage(
	source: EntityBase,
	target: EntityBase,
	base_damage: float,
	element: DamageCalculator.Element = DamageCalculator.Element.PHYSICAL,
) -> DamageCalculator.DamageResult:
	if source == null or target == null:
		push_error("CombatManager: source e target devem ser válidos.")
		var empty := DamageCalculator.DamageResult.new()
		return empty

	if target.is_element_immune(element):
		var result := DamageCalculator.DamageResult.new()
		result.element = element
		result.is_blocked = true
		result.damage_mitigated = base_damage
		damage_dealt.emit(source, target, result)
		return result

	var result := _calculator.calculate(
		base_damage,
		target.base_defense + target.bonus_defense,
		source.damage_multiplier,
		element,
		target.immune_elements,
	)

	## Aplica dano no alvo.
	if result.damage_applied > 0.0:
		var actual := target.take_damage(result.damage_applied, int(element))
		result.damage_applied = actual

	damage_dealt.emit(source, target, result)

	if target.current_health <= 0.0 and not target._is_dead:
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
