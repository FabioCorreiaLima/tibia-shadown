class_name DamageCalculator
extends RefCounted
## Conta única de dano: ataque contra defesa, elemento e crítico.
## Fase 1: existe sozinho, sem ninguém usar ainda. A ligação vem na Fase 3.
## As entidades guardam defense e damage_multiplier; aqui só entra número.


## Resultado de um cálculo, para a entidade saber o que mostrar e o que aplicar.
class DamageResult:
	var raw_damage: float = 0.0
	var final_damage: float = 0.0
	var is_critical: bool = false
	var is_immune: bool = false
	var element: int = -1

	func total() -> float:
		return 0.0 if is_immune else final_damage


static func calculate(
	attack: float,
	defense: float = 0.0,
	element: int = -1,
	immune_elements: PackedInt32Array = PackedInt32Array(),
	critical_chance: float = 0.0,
	critical_multiplier: float = 2.0,
	rng: RandomNumberGenerator = null
) -> DamageResult:
	var result := DamageResult.new()
	result.raw_damage = maxf(attack, 0.0)
	result.element = element
	if element >= 0 and immune_elements.has(element):
		result.is_immune = true
		return result
	var random := rng
	if random == null:
		random = RandomNumberGenerator.new()
		random.randomize()
	result.is_critical = critical_chance > 0.0 and random.randf() < critical_chance
	var damage := result.raw_damage
	if result.is_critical:
		damage *= maxf(critical_multiplier, 1.0)
	result.final_damage = maxf(damage - maxf(defense, 0.0), 0.0)
	return result
