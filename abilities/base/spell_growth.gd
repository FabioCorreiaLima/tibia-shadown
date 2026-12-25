class_name SpellGrowth
extends RefCounted
## What a spell is worth in a stage: its base values, plus what its stars add
## and the talent and enchantment bonuses of the character.

const MIN_COOLDOWN := 1.0
const MAX_COOLDOWN_BONUS := 0.5

var _caster: EntityBase
var _bonuses: Dictionary


func _init(caster: EntityBase) -> void:
	_caster = caster
	_bonuses = StageBonuses.current()


func bonus(key: String) -> float:
	return float(_bonuses.get(key, 0.0))


## A copy of the spell with what stars 2 to `stars` add, summed on the base
## values (two stars of +10% damage = +20%). Spells in a stage cost no mana;
## their recharge time limits them.
func at_star(spell: SpellData, stars: int) -> SpellData:
	var total := _star_totals(spell, stars)
	var copy := spell.duplicate() as SpellData
	var heal := spell.heal_share * _caster.base_max_health if spell.heal_share > 0.0 else spell.heal_amount
	copy.mana_cost = 0.0
	copy.damage = spell.damage * (1.0 + total["damage"]) * (1.0 + bonus("spell_damage"))
	copy.heal_amount = heal * (1.0 + total["heal"]) * (1.0 + bonus("heal"))
	copy.damage_buff_multiplier = _stronger(spell.damage_buff_multiplier, total["buff"])
	copy.speed_buff_multiplier = _stronger(spell.speed_buff_multiplier, total["buff"])
	copy.defense_buff = spell.defense_buff * (1.0 + total["buff"])
	copy.duration = spell.duration + total["duration"]
	copy.area_radius = spell.area_radius * (1.0 + total["area"]) * (1.0 + bonus("spell_area"))
	copy.projectile_count = spell.projectile_count + int(total["projectiles"])
	copy.projectile_speed = spell.projectile_speed * (1.0 + total["speed"])
	copy.chain_jumps = spell.chain_jumps + int(total["chain_hits"])
	copy.cooldown = maxf(minf(MIN_COOLDOWN, spell.cooldown),
		(spell.cooldown - total["cooldown"]) * (1.0 - minf(MAX_COOLDOWN_BONUS, bonus("cooldown"))))
	return copy


static func _star_totals(spell: SpellData, stars: int) -> Dictionary[String, float]:
	var total: Dictionary[String, float] = {"damage": 0.0, "area": 0.0, "cooldown": 0.0, "projectiles": 0.0, "speed": 0.0,
		"chain_hits": 0.0, "heal": 0.0, "buff": 0.0, "duration": 0.0}
	for i in clampi(stars - 1, 0, spell.star_effects.size()):
		var effect := spell.star_effects[i]
		for key: String in effect:
			total[key] += float(effect[key])
	return total


## x1.2 made 50% stronger is x1.3; what a buff takes (x0.85) stays as it is.
static func _stronger(multiplier: float, more: float) -> float:
	return 1.0 + (multiplier - 1.0) * (1.0 + more) if multiplier > 1.0 else multiplier
