extends Node
class_name StageSpellBook
## The spells the player picked during one stage, none at the start: until the
## first pick the character only has the attack of the weapon. Each pick teaches a spell
## or raises its rank. Spells with stars (the list's power-ups, see
## SpellData.star_effects) go up one star per pick, star 5 at most; the others
## get more damage, a bigger area or a faster recharge. Learned spells are
## cast on their own: attacks and buffs when an enemy is in reach, heals when life is low.

signal spells_changed

## Spells whose size is an area the player can make bigger.
const AREA_TYPES: Array[SpellData.CastType] = [
	SpellData.CastType.AREA, SpellData.CastType.WAVE, SpellData.CastType.GRENADE,
]
const BASE_SLOTS := 4
const SUPPORT_SLOTS := 2                # the same for every vocation
const MAX_IMPROVEMENTS := 8           # per spell
const DAMAGE_STEP := 0.25             # +25% damage (or healing) per pick
const AREA_STEP := 0.20               # +20% area per pick
const COOLDOWN_STEP := 1.0            # -1 s recharge per pick
const MIN_COOLDOWN := 1.0
const CAST_CHECK_INTERVAL := 0.15
## The Exori ring (SpellData.orbit) grows by this share of the screen per
## area pick, until it reaches the edge of the screen.
const ORBIT_AREA_STEP := 0.10
const ORBIT_FALLBACK_SCREEN_RADIUS := 480.0

var player: Node2D
var caster: SpellCasterComponent
var learned: Dictionary = {}          # spell_name -> {"damage": n, "area": n, "cooldown": n, "stars": n}
var order: Array[String] = []         # spell_name in the order they were learned
var _source: Dictionary = {}          # spell_name -> original SpellData
var _copies: Dictionary = {}          # spell_name -> improved SpellData in use
var _bonuses: Dictionary = {}
var _check_left := 0.0
var _orbits: Dictionary = {}          # spell_name -> OrbitSpell spinning round the player


func setup(player_node: Node2D) -> void:
	player = player_node
	_bonuses = StageBonuses.current()
	caster = player.get("spell_caster") as SpellCasterComponent
	if caster == null:
		caster = SpellCasterComponent.new()
		caster.name = "SpellCaster"
		player.add_child(caster)
	var empty: Array[SpellData] = []
	caster.configure(empty, player as EntityBase, &"enemy", 420.0)
	for spell in vocation_spells():
		_source[spell.spell_name] = spell


## Stops every spell this book started: the Exori rings and the caster's list.
func stop() -> void:
	for orbit in _orbits.values():
		if is_instance_valid(orbit):
			orbit.queue_free()
	_orbits.clear()
	if caster != null and is_instance_valid(caster):
		var none: Array[SpellData] = []
		caster.configure(none, player as EntityBase, &"enemy", 420.0)


## The attacks, or the support spells, learned in this stage, in the order they were learned.
func learned_spells(support: bool) -> Array[SpellData]:
	var out: Array[SpellData] = []
	for spell_name in order:
		var spell: SpellData = _source[spell_name]
		if spell.is_support() == support:
			out.append(spell)
	return out


## The spell with this name as it is now, or null when it was not learned.
func spell_named(spell_name: String) -> SpellData:
	return _source.get(spell_name) if learned.has(spell_name) else null


func slot_count(support: bool) -> int:
	return SUPPORT_SLOTS if support else BASE_SLOTS + int(_bonuses.get("spell_slots", 0.0))


func has_room_for(spell: SpellData) -> bool:
	return learned_spells(spell.is_support()).size() < slot_count(spell.is_support())


func character_level() -> int:
	if ClassManager.current_class == null:
		return 1
	return int(SaveManager.get_class_stat(ClassManager.current_class.id, "level", 1))


## The vocation spells the character's level allows. Only the ones with stars
## go into a stage.
func vocation_spells() -> Array[SpellData]:
	var out: Array[SpellData] = []
	var vocation: VocationData = ClassManager.current_vocation_data
	if vocation == null:
		return out
	var level := character_level()
	for spell in vocation.spells:
		if spell != null and spell.has_stars() and spell.level_required <= level:
			out.append(spell)
	return out


func learn(spell: SpellData) -> void:
	if spell == null or learned.has(spell.spell_name):
		return
	_source[spell.spell_name] = spell
	order.append(spell.spell_name)
	learned[spell.spell_name] = {"damage": 0, "area": 0, "cooldown": 0, "stars": 1}
	_refresh(spell.spell_name)


func improve(spell_name: String, what: String) -> void:
	if not learned.has(spell_name):
		return
	learned[spell_name][what] = int(learned[spell_name][what]) + 1
	_refresh(spell_name)


func rank(spell_name: String) -> int:
	if not learned.has(spell_name):
		return 0
	var ups: Dictionary = learned[spell_name]
	if (_source[spell_name] as SpellData).has_stars():
		return int(ups["stars"])
	return 1 + int(ups["damage"]) + int(ups["area"]) + int(ups["cooldown"])


func _refresh(spell_name: String) -> void:
	_copies[spell_name] = improved_copy(_source[spell_name], learned[spell_name])
	var list: Array[SpellData] = []
	for k in order:
		var copy: SpellData = _copies[k]
		if copy.orbit:
			_update_orbit(k, copy)
		else:
			list.append(copy)
	caster.configure(list, player as EntityBase, &"enemy", 420.0)
	spells_changed.emit()


func _update_orbit(spell_name: String, copy: SpellData) -> void:
	var orbit: OrbitSpell = _orbits.get(spell_name)
	if orbit == null or not is_instance_valid(orbit):
		orbit = OrbitSpell.new()
		orbit.name = "Orbit_" + spell_name.replace(" ", "_")
		player.add_child(orbit)
		_orbits[spell_name] = orbit
	orbit.configure(copy, player as EntityBase, copy.area_radius, OrbitSpell.look_for(_source[spell_name]))


## Half of the shorter side of what the camera shows, in world pixels: the
## biggest the Exori ring can get, touching the edges of the screen.
func screen_radius() -> float:
	if player == null or not player.is_inside_tree():
		return ORBIT_FALLBACK_SCREEN_RADIUS
	var view := player.get_viewport()
	var size := view.get_visible_rect().size
	var camera := view.get_camera_2d()
	if camera != null and camera.zoom.x > 0.0 and camera.zoom.y > 0.0:
		size /= camera.zoom
	return minf(size.x, size.y) * 0.5


func orbit_at_max(spell_name: String) -> bool:
	if not _copies.has(spell_name):
		return false
	return (_copies[spell_name] as SpellData).area_radius >= screen_radius() - 0.5


func apply_upgrade(upgrade: SpellUpgrade) -> void:
	match upgrade.kind:
		SpellUpgrade.Kind.LEARN:
			learn(upgrade.spell)
		SpellUpgrade.Kind.DAMAGE:
			improve(upgrade.spell.spell_name, "damage")
		SpellUpgrade.Kind.AREA:
			improve(upgrade.spell.spell_name, "area")
		SpellUpgrade.Kind.COOLDOWN:
			improve(upgrade.spell.spell_name, "cooldown")
		SpellUpgrade.Kind.STAR:
			var key := upgrade.spell.spell_name
			if learned.has(key) and int(learned[key]["stars"]) < upgrade.spell.max_stars():
				improve(key, "stars")


## A copy of the spell with its improvements and the talent and enchantment bonuses applied.
## Spells in a stage cost no mana; their recharge time limits them.
func improved_copy(spell: SpellData, ups: Dictionary) -> SpellData:
	if spell.has_stars():
		return _starred_copy(spell, int(ups.get("stars", 1)))
	var s := spell.duplicate() as SpellData
	var dmg := 1.0 + DAMAGE_STEP * float(ups.get("damage", 0))
	s.mana_cost = 0.0
	s.damage = spell.damage * dmg * (1.0 + float(_bonuses.get("spell_damage", 0.0)))
	s.heal_amount = spell.heal_amount * dmg * (1.0 + float(_bonuses.get("heal", 0.0)))
	if spell.orbit:
		var full := screen_radius()
		s.area_radius = minf(full, (spell.area_radius + ORBIT_AREA_STEP * full * float(ups.get("area", 0))) \
			* (1.0 + float(_bonuses.get("spell_area", 0.0))))
	else:
		s.area_radius = spell.area_radius * (1.0 + AREA_STEP * float(ups.get("area", 0))) \
			* (1.0 + float(_bonuses.get("spell_area", 0.0)))
	var cd := spell.cooldown - COOLDOWN_STEP * float(ups.get("cooldown", 0))
	cd *= 1.0 - minf(0.5, float(_bonuses.get("cooldown", 0.0)))
	s.cooldown = maxf(minf(MIN_COOLDOWN, spell.cooldown), cd)
	return s


## A copy of a spell with stars: what stars 2 to `stars` add, summed on the
## base values (two stars of +10% damage = +20%), plus the talent and enchantment bonuses.
func _starred_copy(spell: SpellData, stars: int) -> SpellData:
	var total := star_totals(spell, stars)
	var s := spell.duplicate() as SpellData
	s.mana_cost = 0.0
	s.damage = spell.damage * (1.0 + float(total["damage"])) * (1.0 + float(_bonuses.get("spell_damage", 0.0)))
	var heal := spell.heal_share * _whole_life() if spell.heal_share > 0.0 else spell.heal_amount
	s.heal_amount = heal * (1.0 + float(total["heal"])) * (1.0 + float(_bonuses.get("heal", 0.0)))
	s.damage_buff_multiplier = _stronger(spell.damage_buff_multiplier, total["buff"])
	s.speed_buff_multiplier = _stronger(spell.speed_buff_multiplier, total["buff"])
	s.defense_buff = spell.defense_buff * (1.0 + float(total["buff"]))
	s.duration = spell.duration + float(total["duration"])
	s.area_radius = spell.area_radius * (1.0 + float(_bonuses.get("spell_area", 0.0)))
	s.projectile_count = spell.projectile_count + int(total["projectiles"])
	s.projectile_speed = spell.projectile_speed * (1.0 + float(total["speed"]))
	s.chain_jumps = spell.chain_jumps + int(total["chain_hits"])
	var cd := spell.cooldown - float(total["cooldown"])
	cd *= 1.0 - minf(0.5, float(_bonuses.get("cooldown", 0.0)))
	s.cooldown = maxf(minf(MIN_COOLDOWN, spell.cooldown), cd)
	return s


func _whole_life() -> float:
	return (player as EntityBase).base_max_health if player is EntityBase else 0.0


## x1.2 made 50% stronger is x1.3; what a buff takes (x0.85) stays as it is.
static func _stronger(multiplier: float, more: float) -> float:
	return 1.0 + (multiplier - 1.0) * (1.0 + more) if multiplier > 1.0 else multiplier


## What stars 2 to `stars` of the spell add together.
static func star_totals(spell: SpellData, stars: int) -> Dictionary:
	var total := {"damage": 0.0, "cooldown": 0.0, "projectiles": 0, "speed": 0.0, "chain_hits": 0,
		"heal": 0.0, "buff": 0.0, "duration": 0.0}
	for i in clampi(stars - 1, 0, spell.star_effects.size()):
		var effect: Dictionary = spell.star_effects[i]
		for key in effect:
			total[key] = total.get(key, 0) + effect[key]
	return total


static func spell_title(spell: SpellData) -> String:
	return spell.display_name if not spell.display_name.is_empty() else spell.spell_name.capitalize()


## Choices for the spells: new ones while there are free slots, and one
## improvement of each kind that fits each spell already learned. Support
## comes after the first attack.
func spell_offers() -> Array[SpellUpgrade]:
	var out: Array[SpellUpgrade] = []
	for key in order:
		var spell: SpellData = _source[key]
		var now: SpellData = _copies[key]
		if spell.has_stars():
			if int(learned[key]["stars"]) < spell.max_stars():
				out.append(_make_offer(spell, SpellUpgrade.Kind.STAR))
			continue
		if spell.orbit:
			# The ring grows until it fills the screen, whatever else was picked.
			if not orbit_at_max(key):
				out.append(_make_offer(spell, SpellUpgrade.Kind.AREA))
			var ups: Dictionary = learned[key]
			if int(ups["damage"]) + int(ups["cooldown"]) >= MAX_IMPROVEMENTS:
				continue
		elif rank(key) - 1 >= MAX_IMPROVEMENTS:
			continue
		if spell.damage > 0.0 or spell.heal_amount > 0.0:
			out.append(_make_offer(spell, SpellUpgrade.Kind.DAMAGE))
		if spell.cast_type in AREA_TYPES and not spell.orbit:
			out.append(_make_offer(spell, SpellUpgrade.Kind.AREA))
		if now.cooldown - COOLDOWN_STEP >= MIN_COOLDOWN:
			out.append(_make_offer(spell, SpellUpgrade.Kind.COOLDOWN))
	var attacks := not learned_spells(false).is_empty()
	for spell in vocation_spells():
		if not learned.has(spell.spell_name) and has_room_for(spell) and (attacks or not spell.is_support()):
			out.append(_make_offer(spell, SpellUpgrade.Kind.LEARN))
	return out


func _make_offer(spell: SpellData, kind: SpellUpgrade.Kind) -> SpellUpgrade:
	var up := SpellUpgrade.new()
	up.spell = spell
	up.kind = kind
	up.id = "spell:%s:%d" % [spell.spell_name, kind]
	up.max_quantity = 1
	up.icon = spell.icon
	up.name = spell_title(spell)
	up.description = _describe(spell, kind)
	if spell.has_stars():
		up.stars_max = spell.max_stars()
		up.stars_now = int(learned[spell.spell_name]["stars"]) if learned.has(spell.spell_name) else 0
		up.stars_next = up.stars_now + 1 if kind in [SpellUpgrade.Kind.STAR, SpellUpgrade.Kind.LEARN] else up.stars_now
	return up


func _describe(spell: SpellData, kind: SpellUpgrade.Kind) -> String:
	if kind == SpellUpgrade.Kind.LEARN:
		var s := improved_copy(spell, {})
		var parts: Array[String] = []
		if spell.orbit:
			parts.append("Gira sem parar")
		if s.damage > 0.0:
			parts.append("Dano %d" % roundi(s.damage))
		if s.heal_amount > 0.0:
			parts.append("Cura %d" % roundi(s.heal_amount))
		parts.append_array(_buff_lines(s))
		if spell.cast_type in AREA_TYPES and not spell.is_support():
			parts.append("Área %d" % roundi(s.area_radius))
		parts.append("Recarga %s" % _secs(s.cooldown))
		if s.projectile_count > 1:
			parts.append("Disparos %d" % s.projectile_count)
		if spell.has_stars() and not spell.power_ups.is_empty():
			parts.push_front(spell.power_ups[0])
		return "Nova magia\n" + "\n".join(parts)
	var ups: Dictionary = learned[spell.spell_name]
	var now := improved_copy(spell, ups)
	var next_ups := ups.duplicate()
	match kind:
		SpellUpgrade.Kind.STAR:
			var star := int(ups["stars"]) + 1
			next_ups["stars"] = star
			return _describe_star(spell, star, now, improved_copy(spell, next_ups))
		SpellUpgrade.Kind.DAMAGE:
			next_ups["damage"] = int(ups["damage"]) + 1
			var nxt := improved_copy(spell, next_ups)
			if spell.damage > 0.0:
				return "+25%% de dano\nDano %d para %d" % [roundi(now.damage), roundi(nxt.damage)]
			return "+25%% de cura\nCura %d para %d" % [roundi(now.heal_amount), roundi(nxt.heal_amount)]
		SpellUpgrade.Kind.AREA:
			next_ups["area"] = int(ups["area"]) + 1
			var nxt := improved_copy(spell, next_ups)
			if spell.orbit:
				return "+10%% da tela\nÁrea %d para %d" % [roundi(now.area_radius), roundi(nxt.area_radius)]
			return "+20%% de área\nÁrea %d para %d" % [roundi(now.area_radius), roundi(nxt.area_radius)]
		_:
			next_ups["cooldown"] = int(ups["cooldown"]) + 1
			var nxt := improved_copy(spell, next_ups)
			return "-1 s de recarga\nRecarga %s para %s" % [_secs(now.cooldown), _secs(nxt.cooldown)]


## "Aumenta o dano em 10%" (the star itself is drawn on the card) and what
## changes, number by number.
func _describe_star(spell: SpellData, star: int, now: SpellData, nxt: SpellData) -> String:
	var lines: Array[String] = []
	var text := spell.power_ups[star - 1] if star - 1 < spell.power_ups.size() else ""
	lines.append(text)
	if roundi(nxt.damage) != roundi(now.damage):
		lines.append("Dano %d para %d" % [roundi(now.damage), roundi(nxt.damage)])
	if roundi(nxt.heal_amount) != roundi(now.heal_amount):
		lines.append("Cura %d para %d" % [roundi(now.heal_amount), roundi(nxt.heal_amount)])
	if _buff_lines(nxt) != _buff_lines(now):
		lines.append_array(_buff_lines(nxt))
	if not is_equal_approx(nxt.cooldown, now.cooldown):
		lines.append("Recarga %s para %s" % [_secs(now.cooldown), _secs(nxt.cooldown)])
	if nxt.projectile_count != now.projectile_count:
		lines.append("Disparos %d para %d" % [now.projectile_count, nxt.projectile_count])
	if roundi(nxt.projectile_speed) != roundi(now.projectile_speed):
		lines.append("Velocidade %d para %d" % [roundi(now.projectile_speed), roundi(nxt.projectile_speed)])
	if nxt.chain_jumps != now.chain_jumps:
		lines.append("Saltos %d para %d" % [now.chain_jumps, nxt.chain_jumps])
	return "\n".join(lines)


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
		lines.append("Dura %s" % _secs(spell.duration))
	return lines


static func _secs(v: float) -> String:
	return ("%d s" % roundi(v)) if is_equal_approx(v, roundf(v)) else ("%.1f s" % v).replace(".", ",")


func cooldown_fraction(spell_name: String) -> float:
	if not _copies.has(spell_name) or caster == null or (_copies[spell_name] as SpellData).orbit:
		return 0.0
	var copy: SpellData = _copies[spell_name]
	var left := caster.cooldown_left(copy)
	return clampf(left / maxf(copy.cooldown, 0.01), 0.0, 1.0)


func cooldown_seconds(spell_name: String) -> float:
	if not _copies.has(spell_name) or caster == null or (_copies[spell_name] as SpellData).orbit:
		return 0.0
	return caster.cooldown_left(_copies[spell_name])


func _process(delta: float) -> void:
	if player == null or caster == null or not is_instance_valid(player):
		return
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CAST_CHECK_INTERVAL
	if bool(player.get("_is_dead")):
		return
	var nearest := _nearest_enemy_distance()
	for key in order:
		var s: SpellData = _copies[key]
		if s.orbit:
			continue
		if not caster.can_cast(s):
			continue
		if _should_cast(s, nearest):
			caster.cast_spell(s)


func _should_cast(s: SpellData, nearest: float) -> bool:
	if s.heal_amount > 0.0 and s.damage <= 0.0:
		return _health_fraction() < 0.7
	match s.cast_type:
		SpellData.CastType.BUFF, SpellData.CastType.STANCE:
			return nearest < 260.0
		SpellData.CastType.AREA, SpellData.CastType.WAVE:
			return nearest < maxf(s.area_radius * 0.9, 60.0)
		_:
			return nearest < 400.0


func _health_fraction() -> float:
	var hc := player.get_node_or_null("HealthComponent")
	if hc != null and hc.has_method("get_health_percent"):
		return float(hc.get_health_percent())
	return 1.0


func _nearest_enemy_distance() -> float:
	var best := INF
	for e in get_tree().get_nodes_in_group(Groups.ENEMY):
		if e is Node2D:
			best = minf(best, player.global_position.distance_to((e as Node2D).global_position))
	return best
