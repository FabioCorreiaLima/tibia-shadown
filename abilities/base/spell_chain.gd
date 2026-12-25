class_name SpellChain
extends RefCounted
## A chain spell on its way: hits the target, then the nearest enemy not hit
## yet, a few times over (SpellData.chain_jumps).

const STEP_SECONDS := 0.18

var _effect: SpellEffect
var _last: Node2D
var _hits := 0
var _clock := 0.0


func _init(effect: SpellEffect) -> void:
	_effect = effect


## False when there is nobody else to hit.
func advance(delta: float) -> bool:
	if _hits == 0:
		# The target may have fallen while the spell was on its way.
		return is_instance_valid(_effect.target) and _hit(_effect.target)
	_clock += delta
	if _clock < STEP_SECONDS:
		return true
	_clock = 0.0
	if _hits > _effect.spell_data.chain_jumps or not is_instance_valid(_last):
		return false
	return _hit(_effect.nearest_from(_last.global_position, maxf(_effect.spell_data.area_radius, 1.0)))


func _hit(entity: Node2D) -> bool:
	if entity == null:
		return false
	var at := entity.global_position + SpellVisuals.CHEST
	_effect.hit(entity)
	if is_instance_valid(_last):
		SpellVisuals.link(_effect.get_parent(), _effect.look, _last.global_position + SpellVisuals.CHEST, at)
	_effect.play_sound("chain_zap", entity.global_position)
	SpellVisuals.land(_effect.get_parent(), _effect.look, at)
	_last = entity
	_hits += 1
	return true
