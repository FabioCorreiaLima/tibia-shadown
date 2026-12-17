extends RefCounted
class_name DamageCalculator

## Centraliza o cálculo de dano entre entidades, evitando lógica duplicada
## em EntityBase, HealthComponent, Player, EnemyBase e BossBase.

## Elementos de dano reconhecidos pelo sistema.
enum Element {
	PHYSICAL = 0,
	FIRE = 1,
	ENERGY = 2,
	ICE = 3,
	EARTH = 4,
	HOLY = 5,
	DEATH = 6,
}

## Resultado de um cálculo de dano.
class DamageResult:
	var damage_applied: float = 0.0
	var damage_mitigated: float = 0.0
	var is_critical: bool = false
	var is_blocked: bool = false
	var element: int = Element.PHYSICAL

## Calcula o dano final após defesa, bônus, multiplicadores e imunidades.
##
## @param base_damage Dano bruto antes de mitigação.
## @param defense Defesa total do alvo (base + bônus).
## @param damage_multiplier Multiplicador de dano do atacante (buffs, talentos, equipamento).
## @param element_element Elemento do dano (para verificação de imunidade); -1 = sem elemento.
## @param immune_elements Array de elementos aos quais o alvo é imune.
## @param critical_chance Chance de crítico (0.0 a 1.0). Padrão 0.0.
## @param critical_multiplier Multiplicador de crítico. Padrão 2.0.
static func calculate(
	base_damage: float,
	defense: float,
	damage_multiplier: float = 1.0,
	element_element: int = Element.PHYSICAL,
	immune_elements: PackedInt32Array = PackedInt32Array(),
	critical_chance: float = 0.0,
	critical_multiplier: float = 2.0,
) -> DamageResult:
	var result := DamageResult.new()
	result.element = element_element

	## Verifica imunidade ao elemento.
	if element_element >= 0 and immune_elements.has(element_element):
		result.damage_applied = 0.0
		result.damage_mitigated = base_damage
		result.is_blocked = true
		return result

	## Aplica multiplicador de dano do atacante.
	var modified_damage := base_damage * damage_multiplier

	## Verifica crítico (só sorteia quando há chance).
	if critical_chance > 0.0 and randf() < critical_chance:
		result.is_critical = true
		modified_damage *= critical_multiplier

	## Aplica mitigação por defesa (mínimo 0).
	var mitigated := maxf(modified_damage - maxf(defense, 0.0), 0.0)
	result.damage_mitigated = modified_damage - mitigated
	result.damage_applied = mitigated

	return result

## Calcula cura após modifiers de cura (se houver no futuro).
static func calculate_heal(
	base_heal: float,
	heal_multiplier: float = 1.0,
	max_health: float = 100.0,
	current_health: float = 100.0,
) -> float:
	var modified_heal := base_heal * heal_multiplier
	var space := max_health - current_health
	return minf(modified_heal, maxf(space, 0.0))
