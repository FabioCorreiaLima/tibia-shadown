extends EnemyBase
class_name BossBase

signal phase_changed(phase_index: int, phase: BossPhaseData)
signal boss_defeated(boss: BossBase)

@export var boss_data: BossData

var current_phase_index: int = -1


func _ready() -> void:
	if boss_data != null:
		enemy_data = boss_data
	super._ready()
	_update_boss_phase()


func _physics_process(delta: float) -> void:
	if boss_data != null:
		_update_boss_phase()
	super._physics_process(delta)


func take_damage(amount: float, element: int = -1) -> float:
	var damage_applied := super.take_damage(amount, element)
	if not _is_dead:
		_update_boss_phase()
	return damage_applied


func _die() -> void:
	if _is_dead:
		return
	boss_defeated.emit(self)
	super._die()


func _update_boss_phase() -> void:
	if _is_dead or boss_data == null or boss_data.phases.is_empty() or base_max_health <= 0.0:
		return
	var health_fraction := current_health / base_max_health
	var desired_phase := -1
	for index in range(boss_data.phases.size()):
		var phase := boss_data.phases[index]
		if phase != null and health_fraction <= phase.minimum_health_fraction:
			desired_phase = index
	if desired_phase < 0 or desired_phase == current_phase_index:
		return
	current_phase_index = desired_phase
	var phase := boss_data.phases[current_phase_index]
	base_damage_multiplier = maxf(phase.damage_multiplier, 0.0)
	base_movement_multiplier = maxf(phase.movement_multiplier, 0.0)
	damage_multiplier = base_damage_multiplier
	movement_multiplier = base_movement_multiplier
	if spell_caster != null and not phase.spells.is_empty():
		spell_caster.configure(phase.spells, self, &"player", boss_data.aggro_range)
	phase_changed.emit(current_phase_index, phase)
