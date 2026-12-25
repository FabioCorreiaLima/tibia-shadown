class_name SpellText
## What the spell choice of a stage says about each spell.

## Spells whose size matters to the player.
const AREA_TYPES: Array[SpellData.CastType] = [
	SpellData.CastType.AREA, SpellData.CastType.WAVE, SpellData.CastType.GRENADE, SpellData.CastType.FIELD,
]


static func title(spell: SpellData) -> String:
	return spell.display_name if not spell.display_name.is_empty() else spell.spell_name.capitalize()


## A spell the player doesn't have yet, with the values it starts with.
static func to_learn(spell: SpellData) -> String:
	var lines: Array[String] = ["Nova magia"]
	if not spell.power_ups.is_empty():
		lines.append(spell.power_ups[0])
	if spell.damage > 0.0:
		lines.append(_damage(spell))
	if spell.heal_amount > 0.0:
		lines.append("Cura %d" % roundi(spell.heal_amount))
	lines.append_array(_buff_lines(spell))
	if spell.cast_type in AREA_TYPES and not spell.is_support():
		lines.append("Área %d" % roundi(spell.area_radius))
	lines.append("Recarga %s" % _seconds(spell.cooldown))
	if spell.projectile_count > 1:
		lines.append("Disparos %d" % spell.projectile_count)
	return "\n".join(lines)


## A supreme spell, against the attack it takes the place of.
static func to_evolve(from: SpellData, supreme: SpellData) -> String:
	var lines: Array[String] = ["Suprema de %s" % title(from), supreme.power_ups[0]]
	_add_change(lines, "Dano", from.damage, supreme.damage)
	lines.append("Área %d" % roundi(supreme.area_radius))
	lines.append("Recarga %s" % _seconds(supreme.cooldown))
	return "\n".join(lines)


## "Aumenta o dano em 10%" (the star itself is drawn on the card) and what
## changes, number by number.
static func to_star(star: int, now: SpellData, next: SpellData) -> String:
	var lines: Array[String] = [now.power_ups[star - 1] if star <= now.power_ups.size() else ""]
	_add_change(lines, "Dano", now.damage, next.damage)
	_add_change(lines, "Área", now.area_radius, next.area_radius)
	_add_change(lines, "Cura", now.heal_amount, next.heal_amount)
	if _buff_lines(next) != _buff_lines(now):
		lines.append_array(_buff_lines(next))
	if not is_equal_approx(next.cooldown, now.cooldown):
		lines.append("Recarga %s para %s" % [_seconds(now.cooldown), _seconds(next.cooldown)])
	_add_change(lines, "Disparos", now.projectile_count, next.projectile_count)
	_add_change(lines, "Velocidade", now.projectile_speed, next.projectile_speed)
	_add_change(lines, "Saltos", now.chain_jumps, next.chain_jumps)
	return "\n".join(lines)


static func _damage(spell: SpellData) -> String:
	var per_second := " por segundo" if spell.cast_type == SpellData.CastType.FIELD else ""
	return "Dano %d%s" % [roundi(spell.damage), per_second]


static func _add_change(lines: Array[String], what: String, now: float, next: float) -> void:
	if roundi(next) != roundi(now):
		lines.append("%s %d para %d" % [what, roundi(now), roundi(next)])


## What a buff gives and for how long; empty for the other spells.
static func _buff_lines(spell: SpellData) -> Array[String]:
	var lines: Array[String] = []
	if not is_equal_approx(spell.damage_buff_multiplier, 1.0):
		lines.append("Dano %+d%%" % roundi((spell.damage_buff_multiplier - 1.0) * 100.0))
	if not is_equal_approx(spell.speed_buff_multiplier, 1.0):
		lines.append("Velocidade %+d%%" % roundi((spell.speed_buff_multiplier - 1.0) * 100.0))
	if spell.defense_buff > 0.0:
		lines.append("Defesa +%d" % roundi(spell.defense_buff))
	if not lines.is_empty():
		lines.append("Dura %s" % _seconds(spell.duration))
	return lines


static func _seconds(value: float) -> String:
	return ("%d s" % roundi(value)) if is_equal_approx(value, roundf(value)) else ("%.1f s" % value).replace(".", ",")
