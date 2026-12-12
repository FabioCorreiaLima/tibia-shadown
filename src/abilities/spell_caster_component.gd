extends Node
class_name SpellCasterComponent

@export var spells: Array[SpellData] = []
@export var target_group: StringName = &"enemy"
@export var maximum_target_distance: float = 500.0

var caster: EntityBase
var _cooldown_remaining: Dictionary = {}
var _spell_sound: AudioStream = preload("res://assets/audio/switch1.ogg")

func _ready() -> void:
	caster = get_parent() as EntityBase
	if caster == null and not spells.is_empty():
		push_error("SpellCasterComponent must be a child of an EntityBase or be configured with one.")

func configure(
	spell_list: Array[SpellData],
	tcaster_entity: EntityBase,
	group_name: StringName = &"enemy",
	ttarget_distance: float = 500.0
) -> void:
	spells = spell_list.duplicate()
	caster = caster_entity
	target_group = group_name
	maximum_target_distance = target_distance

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

	var resolved_target := target
	if spell.cast_type in [SpellData.CastType.BUFF, SpellData.CastType.STANCE]:
		resolved_target = caster
	elif spell.heal_amount > 0.0 and resolved_target == null:
		resolved_target = caster
	elif resolved_target == null:
		resolved_target = _find_nearest_target()
	if spell.cast_type in [SpellData.CastType.TARGET, SpellData.CastType.PROJECTILE] \
	and resolved_target == null:
		return false
	if spell.cast_type in [SpellData.CastType.TARGET, SpellData.CastType.PROJECTILE] \
	and resolved_target != caster \
	and caster.global_position.distance_to(resolved_target.global_position) > maximum_target_distance:
		return false
	if not caster.spend_mana(spell.mana_cost):
		return false

	# Play spell sound
	var audio_player := AudioStreamPlayer3D.new()
	audio_player.stream = _spell_sound
	audio_player.position = caster.global_position
	get_tree().root.add_child(audio_player)
	
	var effect := spell.effect_scene.instantiate() as SpellEffect
	if effect == null:
		caster.restore_mana(spell.mana_cost)
		push_error("Spell '%s' effect scene must have a SpellEffect root." % spell.spell_name)
		return false
	_cooldown_remaining[spell] = spell.cooldown
	var scene_root := get_tree().current_scene
	if scene_root == null:
		caster.restore_mana(spell.mana_cost)
		_cooldown_remaining.erase(spell)
		push_error("Cannot cast a spell without an active scene.")
		return false
	effect.configure(spell, caster, resolved_target, target_group)
	scene_root.add_child(effect)
	return true
