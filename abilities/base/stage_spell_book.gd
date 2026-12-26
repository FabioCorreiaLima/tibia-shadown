extends Node
class_name StageSpellBook
## The spells the player picked during one stage, none at the start: until the
## first pick the character only has the attack of the weapon. Each pick
## teaches a spell, gives one star to a spell already learned or turns it into
## its supreme spell (SpellGrowth
## has the values, SpellText what the cards say). Learned spells are cast on
## their own: attacks when an enemy is in reach, heals when life is low. The
## others are on all the time: SpellBoons and SpellCompanion.

signal spells_changed

const ATTACK_SLOTS := 4
## The same for every vocation. As many as the attacks: each supreme spell asks for a support of its own.
const SUPPORT_SLOTS := 4
const CAST_CHECK_INTERVAL := 0.15
const CAST_RANGE := 420.0
const ATTACK_REACH := 400.0
const MIN_AREA_REACH := 60.0
## A passive spell is never cast, so what it looks like shows for this long when it gets stronger.
const GIFT_SECONDS := 1.5
## Heals come out under this share of the life.
const HEAL_UNDER := 0.7

var player: EntityBase
var caster: SpellCasterComponent
var growth: SpellGrowth
var boons: SpellBoons
var companion: SpellCompanion
var stars: Dictionary[String, int] = {}   # spell_name -> its star, in the order they were learned
var _source: Dictionary[String, SpellData] = {}   # spell_name -> the spell of the vocation
var _copies: Dictionary[String, SpellData] = {}   # spell_name -> the spell with its stars, the one cast
var _check_left := 0.0


func setup(player_node: EntityBase) -> void:
	player = player_node
	growth = SpellGrowth.new(player)
	boons = SpellBoons.new(player)
	add_child(boons)
	caster = player.get("spell_caster") as SpellCasterComponent
	if caster == null:
		caster = SpellCasterComponent.new()
		caster.name = "SpellCaster"
		player.add_child(caster)
	_give_to_caster([])
	for spell in vocation_spells():
		_source[spell.spell_name] = spell


## Nothing else is cast.
func stop() -> void:
	set_process(false)
	if is_instance_valid(companion):
		companion.queue_free()
	if is_instance_valid(caster):
		_give_to_caster([])


## The names of the learned spells, in the order they were learned.
func learned() -> Array[String]:
	var names: Array[String] = []
	names.assign(stars.keys())
	return names


## The attacks, or the support spells, learned in this stage, in the order they were learned.
func learned_spells(support: bool) -> Array[SpellData]:
	var out: Array[SpellData] = []
	for spell_name in stars:
		if _source[spell_name].is_support() == support:
			out.append(_source[spell_name])
	return out


## The spell with this name, also one that a supreme spell took the place of; null when it isn't of this stage.
func spell_named(spell_name: String) -> SpellData:
	return _source.get(spell_name)


## The slots, and one more for each spell learned beyond them (extra_offers).
func slot_count(support: bool) -> int:
	var slots := SUPPORT_SLOTS if support else ATTACK_SLOTS + int(growth.bonus("spell_slots"))
	return maxi(slots, learned_spells(support).size())


func has_room_for(spell: SpellData) -> bool:
	return learned_spells(spell.is_support()).size() < slot_count(spell.is_support())


## The vocation spells the character's level allows. Only the ones with stars
## go into a stage.
func vocation_spells() -> Array[SpellData]:
	return _allowed_spells(func(spell: SpellData) -> bool: return spell.has_stars())


## The supreme spells the character's level allows.
func supreme_spells() -> Array[SpellData]:
	return _allowed_spells(func(spell: SpellData) -> bool: return spell.is_supreme())


func _allowed_spells(wanted: Callable) -> Array[SpellData]:
	var out: Array[SpellData] = []
	var vocation: VocationData = ClassManager.current_vocation_data
	if vocation == null:
		return out
	var level := _character_level()
	for spell in vocation.spells:
		if spell != null and spell.level_required <= level and wanted.call(spell):
			out.append(spell)
	return out


func learn(spell: SpellData) -> void:
	if spell == null or stars.has(spell.spell_name):
		return
	_source[spell.spell_name] = spell
	_set_star(spell.spell_name, 1)


## The supreme spell is the last star of the spell it grew from, and takes its slot.
func evolve(supreme: SpellData) -> void:
	var from := supreme.evolves_from.spell_name
	stars.erase(from)
	_copies.erase(from)
	_source[supreme.spell_name] = supreme
	_set_star(supreme.spell_name, supreme.evolves_from.max_stars())


## The star of the spell: 1 when just learned, 0 when it was not.
func rank(spell_name: String) -> int:
	return stars.get(spell_name, 0)


func apply_upgrade(upgrade: SpellUpgrade) -> void:
	var spell_name := upgrade.spell.spell_name
	if upgrade.kind == SpellUpgrade.Kind.LEARN:
		learn(upgrade.spell)
	elif upgrade.kind == SpellUpgrade.Kind.EVOLVE:
		evolve(upgrade.spell)
	elif stars.has(spell_name) and stars[spell_name] < last_star(upgrade.spell):
		_set_star(spell_name, stars[spell_name] + 1)


## How far the stars of a spell go: all of them, or all but the last when that one is its supreme spell.
func last_star(spell: SpellData) -> int:
	var grows := supreme_spells().any(func(supreme: SpellData) -> bool: return supreme.evolves_from == spell)
	return spell.max_stars() - 1 if grows else spell.max_stars()


## Choices for the spells: the next star of each one learned and new ones
## while there are free slots. Support comes after the first attack.
func spell_offers() -> Array[SpellUpgrade]:
	var out: Array[SpellUpgrade] = []
	for spell_name in stars:
		if stars[spell_name] < last_star(_source[spell_name]):
			out.append(_offer_star(_source[spell_name]))
	for spell in vocation_spells():
		if _is_new(spell) and has_room_for(spell):
			out.append(_offer_new(spell))
	return out


## New spells for when the others don't fill the cards: there are always three
## to choose from, so these come over the slots and before their level.
func extra_offers() -> Array[SpellUpgrade]:
	var out: Array[SpellUpgrade] = []
	var allowed := vocation_spells()
	for spell in ClassManager.current_vocation_data.spells:
		if spell.has_stars() and _is_new(spell) and not (has_room_for(spell) and spell in allowed):
			out.append(_offer_new(spell))
	return out


func _is_new(spell: SpellData) -> bool:
	return not knows(spell) and (not spell.is_support() or not learned_spells(false).is_empty())


## The supreme spells ready to take the place of the ones they grow from: those
## have every star but the last, and the spell each one asks for was learned.
func supreme_offers() -> Array[SpellUpgrade]:
	var out: Array[SpellUpgrade] = []
	for supreme in supreme_spells():
		var from := supreme.evolves_from
		if rank(from.spell_name) == last_star(from) and knows(supreme.evolves_with):
			out.append(_make_offer(supreme, SpellUpgrade.Kind.EVOLVE,
				SpellText.to_evolve(_copies[from.spell_name], growth.at_star(supreme, 1))))
	return out


## Whether the spell, or the supreme one it became, was learned.
func knows(spell: SpellData) -> bool:
	return stars.has(spell.spell_name) or has_evolved(spell)


## Whether a supreme spell already took the place of this one.
func has_evolved(spell: SpellData) -> bool:
	return stars.keys().any(func(learned_name: String) -> bool: return _source[learned_name].evolves_from == spell)


## Seconds until the spell can be cast again.
func cooldown_seconds(spell_name: String) -> float:
	if not _copies.has(spell_name) or _copies[spell_name].cast_type == SpellData.CastType.FIELD:
		return 0.0
	return caster.cooldown_left(_copies[spell_name])


## The same as a share of its whole recharge.
func cooldown_fraction(spell_name: String) -> float:
	if not _copies.has(spell_name):
		return 0.0
	return clampf(cooldown_seconds(spell_name) / maxf(_copies[spell_name].cooldown, 0.01), 0.0, 1.0)


func _process(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(caster):
		return
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CAST_CHECK_INTERVAL
	if bool(player.get("_is_dead")):
		return
	var nearest := _nearest_enemy_distance()
	for spell_name in stars:
		var spell := _copies[spell_name]
		if not spell.is_always_on() and caster.can_cast(spell) and _should_cast(spell, nearest):
			caster.cast_spell(spell)


func _set_star(spell_name: String, star: int) -> void:
	stars[spell_name] = star
	_copies[spell_name] = growth.at_star(_source[spell_name], star)
	var spells: Array[SpellData] = []
	spells.assign(_copies.values())
	_give_to_caster(spells)
	boons.give(spells)
	if _source[spell_name].cast_type == SpellData.CastType.FIELD:
		# It never waits, so the new star shows at once.
		caster.forget_wait(_source[spell_name])
	_show_always_on(_copies[spell_name])
	spells_changed.emit()


## What a spell that is never cast shows: its look, or its companion, where the one before it was.
func _show_always_on(spell: SpellData) -> void:
	if spell.cast_type == SpellData.CastType.PASSIVE:
		SpellVisuals.on_caster(player, SpellLooks.of(spell), GIFT_SECONDS)
	elif spell.cast_type == SpellData.CastType.SUMMON:
		var next := SpellCompanion.new(spell, player, ClassManager.current_class.id)
		if is_instance_valid(companion):
			next.position = companion.position
			companion.queue_free()
		companion = next
		player.get_parent().add_child(companion)


func _give_to_caster(spells: Array[SpellData]) -> void:
	caster.configure(spells, player, Groups.ENEMY, CAST_RANGE)


func _offer_new(spell: SpellData) -> SpellUpgrade:
	return _make_offer(spell, SpellUpgrade.Kind.LEARN, SpellText.to_learn(growth.at_star(spell, 1)))


func _offer_star(spell: SpellData) -> SpellUpgrade:
	var star := stars[spell.spell_name] + 1
	return _make_offer(spell, SpellUpgrade.Kind.STAR,
		SpellText.to_star(star, _copies[spell.spell_name], growth.at_star(spell, star)))


func _make_offer(spell: SpellData, kind: SpellUpgrade.Kind, description: String) -> SpellUpgrade:
	var offer := SpellUpgrade.new()
	offer.spell = spell
	offer.kind = kind
	offer.id = "spell:%s:%d" % [spell.spell_name, kind]
	offer.icon = spell.icon
	offer.name = SpellText.title(spell)
	offer.description = description
	# A supreme spell is the last star of the one it grows from.
	var counted := spell.evolves_from if spell.is_supreme() else spell
	offer.stars_max = counted.max_stars()
	offer.stars_now = rank(counted.spell_name)
	offer.stars_next = offer.stars_now + 1
	return offer


func _should_cast(spell: SpellData, nearest: float) -> bool:
	if spell.heal_amount > 0.0 and spell.is_support():
		return _health_share() < HEAL_UNDER
	match spell.cast_type:
		SpellData.CastType.FIELD:
			# It is around the character all the time.
			return true
		SpellData.CastType.AREA, SpellData.CastType.WAVE:
			return nearest < maxf(spell.area_radius * 0.9, MIN_AREA_REACH)
		_:
			return nearest < ATTACK_REACH


func _health_share() -> float:
	var health := player.get_node_or_null("HealthComponent") as HealthComponent
	return health.get_health_percent() if health != null else 1.0


func _nearest_enemy_distance() -> float:
	var best := INF
	for enemy in get_tree().get_nodes_in_group(Groups.ENEMY):
		if enemy is Node2D:
			best = minf(best, player.global_position.distance_to((enemy as Node2D).global_position))
	return best


func _character_level() -> int:
	if ClassManager.current_class == null:
		return 1
	return int(SaveManager.get_class_stat(ClassManager.current_class.id, "level", 1))
