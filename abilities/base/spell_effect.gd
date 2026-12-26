extends Node2D
class_name SpellEffect
## One cast of a spell in the scene: whom it hurts, heals or strengthens and
## when. What it looks like is in SpellLooks and SpellVisuals.

## A grenade blows up this long after it lands.
const GRENADE_FUSE := 3.0
## A field hurts whoever is in it once every this many seconds.
const FIELD_BEAT := 1.0
## A projectile this near has hit.
const HIT_DISTANCE := 16.0
## A projectile that lost its target looks for another this many times its area away.
const RETARGET_AREAS := 8.0
## A wave draws a ring of pieces when it gets to each of these shares of its size.
const WAVE_RINGS: Array[float] = [0.3, 0.65, 1.0]
## A chain sounds on each jump, and a field would sound every second.
const QUIET_HITS: Array[SpellData.CastType] = [SpellData.CastType.CHAIN, SpellData.CastType.FIELD]
## Where the blast of a spell is drawn, from the feet.
const CENTER_OFFSET := Vector2(0, -10)
const FUSE_ALPHA := 0.45
const COLORS: Dictionary[SpellData.Element, Color] = {
	SpellData.Element.PHYSICAL: Color("#e8d2b0"),
	SpellData.Element.FIRE: Color("#ff6847"),
	SpellData.Element.ENERGY: Color("#f5df62"),
	SpellData.Element.ICE: Color("#6be7ff"),
	SpellData.Element.EARTH: Color("#97bf62"),
	SpellData.Element.HOLY: Color("#fff0ad"),
	SpellData.Element.DEATH: Color("#bc77e8"),
}

var spell_data: SpellData
var caster: EntityBase
var target: Node2D
var target_group: StringName = Groups.ENEMY
var look: Dictionary = {}

var _elapsed := 0.0
var _hurt: Dictionary[Node2D, bool] = {}
var _direction := Vector2.ZERO
var _supported := false
var _rings_shown := 0
var _beats := 0
var _flight: SpellFlight
var _chain: SpellChain


func configure(data: SpellData, caster_entity: EntityBase, target_entity: Node2D, group_name: StringName) -> void:
	spell_data = data
	caster = caster_entity
	target = target_entity
	target_group = group_name
	look = SpellLooks.of(spell_data)
	global_position = caster.global_position
	# A grenade lands on the enemy it was thrown at and stays there.
	if spell_data.cast_type == SpellData.CastType.GRENADE and target != null:
		global_position = target.global_position
	if target != null:
		_direction = global_position.direction_to(target.global_position)


func _ready() -> void:
	if spell_data == null or caster == null:
		push_error("SpellEffect must be configured before it enters the scene tree.")
		queue_free()
		return
	if spell_data.cast_type == SpellData.CastType.CHAIN:
		_chain = SpellChain.new(self)
	if not look.is_empty():
		_start_visuals()


func _process(delta: float) -> void:
	# The caster died with the spell still on its way.
	if not is_instance_valid(caster):
		queue_free()
		return
	_elapsed += delta
	if _advance(delta) or _elapsed >= spell_data.duration:
		queue_free()
	if spell_data.heal_amount > 0.0:
		_support()


## Does the spell's part of this frame; true when it is over.
func _advance(delta: float) -> bool:
	match spell_data.cast_type:
		SpellData.CastType.TARGET:
			hit(target)
			return true
		SpellData.CastType.AREA:
			_hit_in_radius(spell_data.area_radius)
			return true
		SpellData.CastType.WAVE:
			_hit_in_radius(spell_data.area_radius * _wave_progress())
			_show_wave_rings()
			queue_redraw()
			return false
		SpellData.CastType.PROJECTILE:
			return _fly(delta)
		SpellData.CastType.CHAIN:
			return not _chain.advance(delta)
		SpellData.CastType.FIELD:
			_beat()
			# A stronger field takes the place of this one.
			return not SpellOrbit.is_held_by(caster, self)
		SpellData.CastType.GRENADE:
			queue_redraw()
			return _elapsed >= GRENADE_FUSE and _explode()
		_:
			_support()
			return true


## The field goes with the caster, and each beat hurts everyone in it again.
func _beat() -> void:
	global_position = caster.global_position
	if _elapsed < _beats * FIELD_BEAT or _elapsed >= spell_data.duration:
		return
	_beats += 1
	_hurt.clear()
	_hit_in_radius(spell_data.area_radius)
	SpellVisuals.leave_on_ground(get_parent(), look, global_position, spell_data.area_radius)


func _wave_progress() -> float:
	return clampf(_elapsed / spell_data.duration, 0.0, 1.0)


## Flies to the target, or to the nearest enemy when the target is gone.
func _fly(delta: float) -> bool:
	if not is_instance_valid(target):
		target = nearest_from(global_position, spell_data.area_radius * RETARGET_AREAS)
		if target == null:
			return false
		_direction = global_position.direction_to(target.global_position)
	global_position += _direction * spell_data.projectile_speed * delta
	var left := global_position.distance_to(target.global_position)
	if _flight != null:
		_flight.advance(delta, _direction, left)
	if left > HIT_DISTANCE:
		return false
	hit(target)
	SpellVisuals.land(get_parent(), look, target.global_position)
	return true


func _explode() -> bool:
	_hit_in_radius(spell_data.area_radius)
	play_sound("explosion", global_position)
	_show_center()
	_show_area()
	return true


## The nearest one of the target group not hurt yet and no further than `reach`.
func nearest_from(from: Vector2, reach: float) -> Node2D:
	var nearest: Node2D = null
	for candidate in get_tree().get_nodes_in_group(target_group):
		var entity := candidate as Node2D
		if entity == null or entity == caster or _hurt.has(entity):
			continue
		var distance := from.distance_to(entity.global_position)
		if distance <= reach:
			nearest = entity
			reach = distance
	return nearest


func _hit_in_radius(radius: float) -> void:
	if radius <= 0.0:
		return
	for candidate in get_tree().get_nodes_in_group(target_group):
		if candidate is Node2D and global_position.distance_to((candidate as Node2D).global_position) <= radius:
			hit(candidate as Node2D)


## Everyone is hit only once by the same cast.
func hit(entity: Node2D) -> void:
	if not is_instance_valid(entity) or entity == caster or _hurt.has(entity):
		return
	_hurt[entity] = true
	_show_strike(entity)
	if spell_data.damage > 0.0 and entity.has_method("take_damage"):
		var lost: float = entity.call("take_damage", spell_data.damage * caster.damage_multiplier, spell_data.element)
		caster.damage_dealt.emit(spell_data.spell_name, lost)
		if entity is EntityBase:
			(entity as EntityBase).damage_taken.emit(caster.title(), spell_data.element, lost)
		SpellVisuals.mark(entity, look)
		if not spell_data.cast_type in QUIET_HITS:
			play_sound(CombatSfx.impact_sound(spell_data), entity.global_position)
	if spell_data.taunt_targets and entity.has_method("set_forced_target"):
		entity.call("set_forced_target", caster, spell_data.duration)


## Heals and strengthens, once.
func _support() -> void:
	if _supported:
		return
	_supported = true
	if spell_data.heal_amount > 0.0:
		_heal()
	if spell_data.cast_type in [SpellData.CastType.BUFF, SpellData.CastType.STANCE]:
		caster.apply_spell_buff(spell_data.damage_buff_multiplier, spell_data.defense_buff,
			spell_data.speed_buff_multiplier, spell_data.duration)


func _heal() -> void:
	if spell_data.cast_type == SpellData.CastType.AREA:
		for candidate in get_tree().get_nodes_in_group(spell_data.support_target_group):
			if candidate is Node2D and candidate.has_method("heal") \
			and global_position.distance_to((candidate as Node2D).global_position) <= spell_data.area_radius:
				candidate.call("heal", spell_data.heal_amount)
	elif is_instance_valid(target) and target.has_method("heal"):
		target.call("heal", spell_data.heal_amount)
	else:
		caster.heal(spell_data.heal_amount)


## Monsters' spells sound a little quieter than the player's.
func play_sound(sound: String, at: Vector2) -> void:
	CombatSfx.play(self, sound, at, 0.0 if caster.is_in_group(Groups.PLAYER) else CombatSfx.ENEMY_OFFSET_DB)


func _draw() -> void:
	if spell_data == null:
		return
	var color := COLORS[spell_data.element]
	match spell_data.cast_type:
		SpellData.CastType.GRENADE:
			# The warning on the ground: a circle that fills up until the blast.
			draw_arc(Vector2.ZERO, spell_data.area_radius, 0.0, TAU, 48, Color(color, 0.8), 2.0, true)
			draw_circle(Vector2.ZERO, spell_data.area_radius * clampf(_elapsed / GRENADE_FUSE, 0.0, 1.0), Color(color, 0.18))
		SpellData.CastType.WAVE:
			# The edge of a monster's blast stays marked, so the player can step away.
			if not is_instance_valid(caster) or not caster.is_in_group(Groups.PLAYER):
				draw_arc(Vector2.ZERO, maxf(spell_data.area_radius * _wave_progress(), 1.0), 0.0, TAU, 48, color, 3.0, true)


## The pixel-art look of the spell. The pieces live in the scene on their own,
## so they finish even after this node has done its work and gone.
func _start_visuals() -> void:
	match spell_data.cast_type:
		SpellData.CastType.GRENADE:
			# The blast is drawn when it blows up.
			if look.has("fuse"):
				_show_fuse()
			return
		SpellData.CastType.PROJECTILE:
			if look.has("projectile"):
				_flight = SpellFlight.new(self, look, _direction,
					global_position.distance_to(target.global_position) if target != null else 1.0)
		SpellData.CastType.AREA:
			_show_area()
		SpellData.CastType.FIELD:
			SpellOrbit.put_on(caster, look, spell_data.area_radius, self)
		SpellData.CastType.WAVE:
			if look.has("pattern"):
				_show_area()
			else:
				SpellVisuals.leave_on_ground(get_parent(), look, global_position, spell_data.area_radius)
	_show_center()
	_show_support()


func _show_center() -> void:
	if look.has("center"):
		SpellVisuals.play(get_parent(), look, look["center"], global_position + CENTER_OFFSET)


func _show_area() -> void:
	SpellPatterns.fill(get_parent(), look, global_position, spell_data.area_radius, spell_data.duration)
	SpellVisuals.leave_on_ground(get_parent(), look, global_position, spell_data.area_radius)


## The rune circle that turns under a grenade until it blows up.
func _show_fuse() -> void:
	var circle := PortalEffects.play(self, look["fuse"], Vector2.ZERO, true)
	if circle != null:
		circle.z_index = SpellVisuals.GROUND_LAYER
		circle.modulate.a = FUSE_ALPHA
		circle.scale = Vector2.ONE * spell_data.area_radius * 2.0 / circle.sprite_frames.get_frame_texture("default", 0).get_width()


func _show_wave_rings() -> void:
	while _rings_shown < WAVE_RINGS.size() and _wave_progress() >= WAVE_RINGS[_rings_shown]:
		SpellVisuals.ring(get_parent(), look, global_position, spell_data.area_radius * WAVE_RINGS[_rings_shown], 0.01)
		_rings_shown += 1


func _show_strike(entity: Node2D) -> void:
	if not look.has("strike") or not spell_data.cast_type in [SpellData.CastType.TARGET, SpellData.CastType.CHAIN]:
		return
	SpellVisuals.play(get_parent(), look, look["strike"], entity.global_position)
	if spell_data.cast_type == SpellData.CastType.TARGET:
		SpellVisuals.land(get_parent(), look, entity.global_position + SpellVisuals.CHEST, 0.12)


## What shows on whoever the spell helps.
func _show_support() -> void:
	var healed := spell_data.cast_type == SpellData.CastType.TARGET and spell_data.heal_amount > 0.0 and target is EntityBase
	var lasts := spell_data.cast_type in [SpellData.CastType.BUFF, SpellData.CastType.STANCE] and spell_data.heal_amount <= 0.0
	SpellVisuals.on_caster(target if healed else caster, look, spell_data.duration if lasts else SpellVisuals.HEAL_SECONDS)
