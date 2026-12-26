extends Node
class_name SpellCasterComponent

## Spells of these kinds do nothing without an enemy to aim at.
const NEEDS_TARGET: Array[SpellData.CastType] = [
	SpellData.CastType.TARGET, SpellData.CastType.PROJECTILE,
	SpellData.CastType.CHAIN, SpellData.CastType.GRENADE,
]

@export var spells: Array[SpellData] = []
@export var target_group: StringName = &"enemy"
@export var maximum_target_distance: float = 500.0

var caster: EntityBase
## By the name of the spell: a power picked in the stage replaces the spell by a
## better copy, which keeps the wait of the old one.
var _cooldown_remaining: Dictionary[String, float] = {}

func _ready() -> void:
	caster = get_parent() as EntityBase
	if caster == null and not spells.is_empty():
		push_error("SpellCasterComponent must be a child of an EntityBase or be configured with one.")

func _process(delta: float) -> void:
	for spell: String in _cooldown_remaining.keys():
		var remaining := _cooldown_remaining[spell] - delta
		if remaining <= 0.0:
			_cooldown_remaining.erase(spell)
		else:
			_cooldown_remaining[spell] = remaining

func configure(
	spell_list: Array[SpellData],
	caster_entity: EntityBase,
	group_name: StringName = &"enemy",
	target_distance: float = 500.0
) -> void:
	spells = spell_list.duplicate()
	caster = caster_entity
	target_group = group_name
	maximum_target_distance = target_distance

func can_cast(spell: SpellData) -> bool:
	if spell == null or caster == null or not spells.has(spell):
		return false
	if cooldown_left(spell) > 0.0:
		return false
	return caster.current_mana >= spell.mana_cost

## Seconds until the spell can be cast again.
func cooldown_left(spell: SpellData) -> float:
	return _cooldown_remaining.get(spell.spell_name, 0.0)

## The spell can be cast again right away.
func forget_wait(spell: SpellData) -> void:
	_cooldown_remaining.erase(spell.spell_name)

func cast_by_name(spell_name: String, target: Node2D = null) -> bool:
	for spell in spells:
		if spell != null and spell.spell_name == spell_name:
			return cast_spell(spell, target)
	return false

func cast_next_available(target: Node2D = null) -> bool:
	for spell in spells:
		if can_cast(spell) and cast_spell(spell, target):
			return true
	return false

func cast_spell(spell: SpellData, target: Node2D = null) -> bool:
	if caster == null:
		push_error("Cannot cast a spell without a caster entity.")
		return false
	if spell == null or not spells.has(spell):
		push_error("Cannot cast a spell that is not assigned to this SpellCasterComponent.")
		return false
	if not can_cast(spell):
		return false
	if spell.effect_scene == null:
		push_error("Spell '%s' has no effect scene." % spell.spell_name)
		return false

	var aim := _resolve_target(spell, target)
	if spell.cast_type in NEEDS_TARGET and not _in_reach(aim):
		return false
	if not caster.spend_mana(spell.mana_cost):
		return false
	# The cast sound, picked by how the spell is cast and its element.
	CombatSfx.play(caster, CombatSfx.cast_sound(spell), caster.global_position,
		0.0 if caster.is_in_group(Groups.PLAYER) else CombatSfx.ENEMY_OFFSET_DB)
	_cooldown_remaining[spell.spell_name] = spell.cooldown
	if not _spawn_effect(spell, aim):
		_cooldown_remaining.erase(spell.spell_name)
		caster.restore_mana(spell.mana_cost)
		return false
	return true

## Who the spell goes to: buffs always the caster, heals the caster when nobody
## was given, and the rest the nearest enemy.
func _resolve_target(spell: SpellData, target: Node2D) -> Node2D:
	if spell.cast_type in [SpellData.CastType.BUFF, SpellData.CastType.STANCE]:
		return caster
	if target != null:
		return target
	return caster if spell.heal_amount > 0.0 else _find_nearest_target()

func _in_reach(target: Node2D) -> bool:
	if target == null:
		return false
	return target == caster \
		or caster.global_position.distance_to(target.global_position) <= maximum_target_distance

## Puts the spell's effect in the scene. False (with an error) when it cannot.
func _spawn_effect(spell: SpellData, target: Node2D) -> bool:
	var scene_root := get_tree().current_scene
	if scene_root == null:
		push_error("Cannot cast a spell without an active scene.")
		return false
	var effect := spell.effect_scene.instantiate() as SpellEffect
	if effect == null:
		push_error("Spell '%s' effect scene must have a SpellEffect root." % spell.spell_name)
		return false
	effect.configure(spell, caster, target, target_group)
	scene_root.add_child(effect)
	if spell.cast_type == SpellData.CastType.PROJECTILE and spell.projectile_count > 1:
		_fire_extra_shots(spell, target, scene_root)
	return true

## The other shots of a PROJECTILE spell with projectile_count > 1: each goes
## to the next nearest enemy, or back to the first target when there are
## fewer enemies than shots. They leave a little to the side of the caster
## so the shots can be told apart.
func _fire_extra_shots(spell: SpellData, first_target: Node2D, scene_root: Node) -> void:
	var targets: Array[Node2D] = [first_target]
	for candidate in _targets_by_distance():
		if candidate != first_target:
			targets.append(candidate)
	var side := Vector2.ZERO
	if first_target != null:
		side = (first_target.global_position - caster.global_position).normalized().orthogonal()
	for shot in range(1, spell.projectile_count):
		var extra := spell.effect_scene.instantiate() as SpellEffect
		if extra == null:
			return
		var shot_target: Node2D = targets[shot % targets.size()]
		extra.configure(spell, caster, shot_target, target_group)
		# alternate sides: +12, -12, +24, -24 ...
		var offset := 12.0 * float((shot + 1) / 2) * (1.0 if shot % 2 == 1 else -1.0)
		extra.global_position += side * offset
		scene_root.add_child(extra)

## Enemies in reach, nearest first.
func _targets_by_distance() -> Array[Node2D]:
	var found: Array[Node2D] = []
	for candidate in get_tree().get_nodes_in_group(target_group):
		if candidate is Node2D and candidate != caster \
		and caster.global_position.distance_to((candidate as Node2D).global_position) <= maximum_target_distance:
			found.append(candidate as Node2D)
	found.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return caster.global_position.distance_squared_to(a.global_position) \
			< caster.global_position.distance_squared_to(b.global_position))
	return found

func _find_nearest_target() -> Node2D:
	if caster == null:
		return null
	var nearest: Node2D
	var nearest_distance := maximum_target_distance
	for candidate in get_tree().get_nodes_in_group(target_group):
		if not candidate is Node2D or candidate == caster:
			continue
		var target_node := candidate as Node2D
		var distance := caster.global_position.distance_to(target_node.global_position)
		if distance <= nearest_distance:
			nearest = target_node
			nearest_distance = distance
	return nearest
