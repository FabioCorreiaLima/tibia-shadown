class_name DamageCalculator
extends RefCounted
## Conta única de dano: ataque contra defesa, elemento e crítico.
## As entidades guardam defesa e multiplicador de dano no StatsComponent;
## aqui só entra número. Quem ataca já manda o ataque multiplicado.

## Elementos de dano. -1 quer dizer "sem elemento", que nunca é barrado.
enum Element {
	PHYSICAL = 0,
	FIRE = 1,
	ENERGY = 2,
	ICE = 3,
	EARTH = 4,
	HOLY = 5,
	DEATH = 6,
}


## Com esta defesa, soften() tiraria metade do golpe; nunca tira mais que SOFTEN_LIMIT.
const SOFTEN_HALF := 25.0
const SOFTEN_LIMIT := 0.5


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
	# Só sorteia quando há chance de crítico, para não gastar o gerador à toa.
	if critical_chance > 0.0:
		var random := rng
		if random == null:
			random = RandomNumberGenerator.new()
			random.randomize()
		result.is_critical = random.randf() < critical_chance
	var damage := result.raw_damage
	if result.is_critical:
		damage *= maxf(critical_multiplier, 1.0)
	result.final_damage = maxf(damage - maxf(defense, 0.0), 0.0)
	return result


## Armadura contra golpes pequenos de monstro (1 a 3 de dano): a defesa tira uma
## parte do golpe em vez de um número fixo, que anularia todos eles.
static func soften(damage: float, defense: float) -> float:
	var guard := maxf(defense, 0.0)
	return damage * (1.0 - minf(guard / (guard + SOFTEN_HALF), SOFTEN_LIMIT))


## Cura que de fato cabe na vida que falta.
static func calculate_heal(amount: float, max_health: float, current_health: float) -> float:
	return clampf(amount, 0.0, maxf(max_health - current_health, 0.0))
