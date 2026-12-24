extends Node2D
class_name SpellEffect

## A grenade blows up this long after it lands.
const GRENADE_FUSE := 3.0
## A chain spell jumps to the next enemy this often (how many times: SpellData.chain_jumps).
const CHAIN_STEP := 0.18
## Where a chain's arc touches someone, from the feet.
const CHEST := Vector2(0, -12)
## How a projectile that doesn't fly straight moves off its line (SpellVisuals "path").
const WEAVE_WIDTH := 12.0
const WEAVE_SPEED := 16.0
const LOB_HEIGHT := 0.45
const SPIN_SPEED := 22.0
const TAIL_STEP := 0.05

var spell_data: SpellData
var caster: EntityBase
var target: Node2D
var target_group: StringName = &"enemy"

var _elapsed: float = 0.0
var _applied_targets: Dictionary = {}
var _projectile_direction: Vector2 = Vector2.ZERO
var _visual_color: Color = Color.WHITE
var _support_applied: bool = false
var _buff_applied: bool = false
var _healed_targets: Dictionary = {}
var _look: Dictionary = {}            # pixel-art effect, see SpellVisuals
var _projectile_sprite: AnimatedSprite2D
var _wave_rings_shown := 0
var _chain_last: Node2D
var _chain_hits := 0
var _chain_clock := 0.0
var _exploded := false
var _flight_length := 1.0
var _tail_clock := 0.0


func configure(
	data: SpellData,
	caster_entity: EntityBase,
	target_entity: Node2D,
	group_name: StringName
) -> void:
	spell_data = data
	caster = caster_entity
	target = target_entity
	target_group = group_name
	global_position = caster.global_position
	# A grenade lands on the enemy it was thrown at and stays there.
	if spell_data.cast_type == SpellData.CastType.GRENADE and target != null:
		global_position = target.global_position
	_visual_color = _color_for_element(spell_data.element)
	if target != null:
		_projectile_direction = (target.global_position - global_position).normalized()
		_flight_length = maxf(global_position.distance_to(target.global_position), 1.0)
	_look = SpellVisuals.look_for(spell_data)
	queue_redraw()


func _ready() -> void:
	if spell_data == null or caster == null:
		push_error("SpellEffect must be configured before it enters the scene tree.")
		queue_free()
		return
	if not _look.is_empty():
		_start_visuals()


func _process(delta: float) -> void:
	# The caster died with the spell still on its way.
	if not is_instance_valid(caster):
		queue_free()
		return
	_elapsed += delta
	match spell_data.cast_type:
		SpellData.CastType.TARGET:
			_apply_to_target(target)
			queue_free()
		SpellData.CastType.AREA:
			_apply_in_radius(spell_data.area_radius)
			queue_free()
		SpellData.CastType.WAVE:
			var progress := clampf(_elapsed / spell_data.duration, 0.0, 1.0)
			_apply_in_radius(spell_data.area_radius * progress)
			_show_wave_rings(progress)
			queue_redraw()
		SpellData.CastType.PROJECTILE:
			_process_projectile(delta)
		SpellData.CastType.BUFF, SpellData.CastType.STANCE:
			_apply_support_effect()
			queue_free()
		SpellData.CastType.CHAIN:
			_process_chain(delta)
		SpellData.CastType.GRENADE:
			_process_grenade()
	if spell_data.heal_amount > 0.0 and not _support_applied:
		_apply_support_effect()
	if _elapsed >= spell_data.duration:
		queue_free()


func _draw() -> void:
	if spell_data != null and spell_data.cast_type == SpellData.CastType.GRENADE and not _exploded:
		# The warning on the ground: a circle that fills up until the blast.
		var fill := clampf(_elapsed / GRENADE_FUSE, 0.0, 1.0)
		draw_arc(Vector2.ZERO, spell_data.area_radius, 0.0, TAU, 48, Color(_visual_color, 0.8), 2.0, true)
		draw_circle(Vector2.ZERO, spell_data.area_radius * fill, Color(_visual_color, 0.18))
		return
	if spell_data == null:
		return
	# The edge of a monster's blast stays marked, so the player can step away.
	var from_monster := caster != null and not caster.is_in_group(Groups.PLAYER)
	if not _look.is_empty() and not (from_monster and spell_data.cast_type == SpellData.CastType.WAVE):
		return
	var radius := spell_data.area_radius
	if spell_data.cast_type == SpellData.CastType.WAVE:
		radius *= clampf(_elapsed / spell_data.duration, 0.0, 1.0)
	if spell_data.cast_type in [SpellData.CastType.AREA, SpellData.CastType.WAVE]:
		draw_arc(Vector2.ZERO, maxf(radius, 1.0), 0.0, TAU, 48, _visual_color, 3.0, true)
	else:
		draw_circle(Vector2.ZERO, 7.0, _visual_color)


func _process_projectile(delta: float) -> void:
	if not is_instance_valid(target):
		target = _find_nearest_target()
		if target == null:
			return
		_projectile_direction = (target.global_position - global_position).normalized()
	global_position += _projectile_direction * spell_data.projectile_speed * delta
	if _projectile_sprite != null:
		_place_projectile_sprite(delta)
	if global_position.distance_to(target.global_position) <= 16.0:
		_apply_to_target(target)
		SpellVisuals.land(get_parent(), _look, target.global_position)
		queue_free()


## The drawing may leave the line the shot follows; what it hits is the same.
func _place_projectile_sprite(delta: float) -> void:
	var off := Vector2.ZERO
	match _look.get("path", ""):
		"weave":
			off = _projectile_direction.orthogonal() * sin(_elapsed * WEAVE_SPEED) * WEAVE_WIDTH
		"lob":
			var left := clampf(global_position.distance_to(target.global_position) / _flight_length, 0.0, 1.0)
			off = Vector2.UP * sin(left * PI) * _flight_length * LOB_HEIGHT
	_projectile_sprite.position = CHEST + off
	if _look.has("spin"):
		_projectile_sprite.rotation += SPIN_SPEED * delta
	else:
		_projectile_sprite.rotation = _projectile_direction.angle()
	if not _look.has("tail"):
		return
	_tail_clock -= delta
	if _tail_clock > 0.0:
		return
	_tail_clock = TAIL_STEP
	var copy := SpellVisuals.play(get_parent(), _look, _look["projectile"], global_position + _projectile_sprite.position, _projectile_sprite.rotation, 0.0, true)
	if copy != null:
		copy.scale = _projectile_sprite.scale * 0.8
		copy.modulate.a = 0.5
		PixelEffect.end_after(copy, 0.0)


## Hits the target, then the nearest enemy not hit yet, a few times over.
func _process_chain(delta: float) -> void:
	if _chain_hits == 0:
		if not is_instance_valid(target):
			queue_free()
			return
		_chain_hit(target)
		return
	_chain_clock += delta
	if _chain_clock < CHAIN_STEP:
		return
	_chain_clock = 0.0
	var next := _next_chain_target()
	if next == null or _chain_hits > spell_data.chain_jumps:
		queue_free()
		return
	_chain_hit(next)


func _chain_hit(entity: Node2D) -> void:
	_apply_to_target(entity)
	if is_instance_valid(_chain_last):
		SpellVisuals.link(get_parent(), _look, _chain_last.global_position + CHEST, entity.global_position + CHEST)
	CombatSfx.play(self, "chain_zap", entity.global_position, _sound_offset())
	SpellVisuals.land(get_parent(), _look, entity.global_position + CHEST)
	_chain_last = entity
	_chain_hits += 1


## The nearest enemy to the last one hit, inside the spell's reach, that was not hit yet.
func _next_chain_target() -> Node2D:
	if not is_instance_valid(_chain_last):
		return null
	var best: Node2D
	var best_distance := maxf(spell_data.area_radius, 1.0)
	for candidate in get_tree().get_nodes_in_group(target_group):
		if not candidate is Node2D or candidate == caster or _applied_targets.has(candidate):
			continue
		var distance := _chain_last.global_position.distance_to((candidate as Node2D).global_position)
		if distance <= best_distance:
			best = candidate as Node2D
			best_distance = distance
	return best


## Waits for the fuse, then hurts everything in the circle where it landed.
func _process_grenade() -> void:
	if _exploded:
		return
	queue_redraw()
	if _elapsed < GRENADE_FUSE:
		return
	_exploded = true
	_apply_in_radius(spell_data.area_radius)
	CombatSfx.play(self, "explosion", global_position, _sound_offset())
	var parent := get_parent()
	if _look.has("center"):
		SpellVisuals.play(parent, _look, _look["center"], global_position + Vector2(0, -10))
	SpellPatterns.fill(get_parent(), _look, global_position, spell_data.area_radius, spell_data.duration)
	SpellVisuals.leave_on_ground(parent, _look, global_position, spell_data.area_radius)
	queue_free()


func _apply_in_radius(radius: float) -> void:
	if radius <= 0.0:
		return
	for candidate in get_tree().get_nodes_in_group(target_group):
		if not candidate is Node2D:
			continue
		var entity := candidate as Node2D
		if global_position.distance_to(entity.global_position) <= radius:
			_apply_to_target(entity)


func _apply_to_target(entity: Node2D) -> void:
	if not is_instance_valid(entity) or entity == caster or _applied_targets.has(entity):
		return
	_applied_targets[entity] = true
	if spell_data.cast_type in [SpellData.CastType.TARGET, SpellData.CastType.CHAIN] and _look.has("strike"):
		SpellVisuals.play(get_parent(), _look, _look["strike"], entity.global_position)
		if spell_data.cast_type == SpellData.CastType.TARGET:
			SpellVisuals.land(get_parent(), _look, entity.global_position + CHEST, 0.12)
	if spell_data.damage > 0.0 and entity.has_method("take_damage"):
		var lost: float = entity.call("take_damage", spell_data.damage * caster.damage_multiplier, spell_data.element)
		caster.damage_dealt.emit(spell_data.spell_name, lost)
		if entity is EntityBase:
			(entity as EntityBase).damage_taken.emit(caster.title(), spell_data.element, lost)
		SpellVisuals.mark(entity, _look)
		if spell_data.cast_type != SpellData.CastType.CHAIN:
			CombatSfx.play(self, CombatSfx.impact_sound(spell_data), entity.global_position, _sound_offset())
	if spell_data.taunt_targets and entity.has_method("set_forced_target"):
		entity.call("set_forced_target", caster, spell_data.duration)


func _apply_support_effect() -> void:
	if spell_data.heal_amount > 0.0:
		if spell_data.cast_type in [SpellData.CastType.AREA, SpellData.CastType.WAVE]:
			var radius := spell_data.area_radius
			if spell_data.cast_type == SpellData.CastType.WAVE:
				radius *= clampf(_elapsed / spell_data.duration, 0.0, 1.0)
			for candidate in get_tree().get_nodes_in_group(spell_data.support_target_group):
				if candidate is Node2D \
				and global_position.distance_to((candidate as Node2D).global_position) \
				<= radius \
				and not _healed_targets.has(candidate) \
				and candidate.has_method("heal"):
					candidate.call("heal", spell_data.heal_amount)
					_healed_targets[candidate] = true
		elif is_instance_valid(target) and target.has_method("heal"):
			if not _support_applied:
				target.call("heal", spell_data.heal_amount)
				_support_applied = true
		else:
			if not _support_applied:
				caster.heal(spell_data.heal_amount)
				_support_applied = true
	if spell_data.cast_type in [SpellData.CastType.BUFF, SpellData.CastType.STANCE]:
		if _buff_applied:
			return
		_buff_applied = true
		caster.apply_spell_buff(
			spell_data.damage_buff_multiplier,
			spell_data.defense_buff,
			spell_data.speed_buff_multiplier,
			spell_data.duration
		)


func _find_nearest_target() -> Node2D:
	var nearest: Node2D
	var nearest_distance := spell_data.area_radius * 8.0
	for candidate in get_tree().get_nodes_in_group(target_group):
		if not candidate is Node2D or candidate == caster:
			continue
		var entity := candidate as Node2D
		var distance := global_position.distance_to(entity.global_position)
		if distance < nearest_distance:
			nearest = entity
			nearest_distance = distance
	return nearest


func _color_for_element(element: SpellData.Element) -> Color:
	match element:
		SpellData.Element.FIRE:
			return Color("#ff6847")
		SpellData.Element.ENERGY:
			return Color("#f5df62")
		SpellData.Element.ICE:
			return Color("#6be7ff")
		SpellData.Element.EARTH:
			return Color("#97bf62")
		SpellData.Element.HOLY:
			return Color("#fff0ad")
		SpellData.Element.DEATH:
			return Color("#bc77e8")
	return Color("#e8d2b0")


## The pixel-art look of the spell (see SpellVisuals). The pieces
## live in the scene on their own, so they finish even after this node
## has done its work and gone.
func _start_visuals() -> void:
	var parent := get_parent()
	if spell_data.cast_type == SpellData.CastType.PROJECTILE and _look.has("projectile"):
		_projectile_sprite = SpellVisuals.play(self, _look, _look["projectile"], Vector2.ZERO, _projectile_direction.angle(), 0.0, true)
		if _projectile_sprite != null:
			_projectile_sprite.position = CHEST
			_projectile_sprite.scale = Vector2.ONE * float(_look.get("size", 1.0))
		if _look.has("flash"):
			SpellVisuals.play(parent, _look, _look["flash"], global_position + CHEST + _projectile_direction * 12.0, _projectile_direction.angle())
	var blast_later := spell_data.cast_type == SpellData.CastType.GRENADE
	if blast_later and _look.has("fuse"):
		_show_fuse()
	if _look.has("center") and not blast_later:
		SpellVisuals.play(parent, _look, _look["center"], global_position + Vector2(0, -10))
	if spell_data.cast_type == SpellData.CastType.AREA or (spell_data.cast_type == SpellData.CastType.WAVE and _look.has("pattern")):
		SpellPatterns.fill(get_parent(), _look, global_position, spell_data.area_radius, spell_data.duration)
	if spell_data.cast_type in [SpellData.CastType.AREA, SpellData.CastType.WAVE]:
		SpellVisuals.leave_on_ground(parent, _look, global_position, spell_data.area_radius)
	if _look.has("aura") or _look.has("plus") or _look.has("shield") or _look.has("status"):
		var who := caster
		if spell_data.heal_amount > 0.0 and target is Node2D and target != caster \
		and spell_data.cast_type == SpellData.CastType.TARGET:
			who = target as EntityBase if target is EntityBase else caster
		var lasts := spell_data.cast_type in [SpellData.CastType.BUFF, SpellData.CastType.STANCE] and spell_data.heal_amount <= 0.0
		SpellVisuals.on_caster(who, _look, spell_data.duration if lasts else SpellVisuals.HEAL_SECONDS)


## The rune circle that turns under a grenade until it blows up.
func _show_fuse() -> void:
	var circle := PortalEffects.play(self, _look["fuse"], Vector2.ZERO, true)
	if circle != null:
		circle.z_index = 0
		circle.modulate.a = 0.45
		circle.scale = Vector2.ONE * spell_data.area_radius * 2.0 / circle.sprite_frames.get_frame_texture("default", 0).get_width()


func _show_wave_rings(progress: float) -> void:
	if _look.is_empty() or not _look.has("ring"):
		return
	# Three rings of pieces as the wave grows outward.
	var steps := [0.3, 0.65, 1.0]
	while _wave_rings_shown < steps.size() and progress >= steps[_wave_rings_shown]:
		var r: float = spell_data.area_radius * steps[_wave_rings_shown]
		SpellVisuals.ring(get_parent(), _look, global_position, r, 0.01)
		_wave_rings_shown += 1


## Monsters' spells sound a little quieter than the player's.
func _sound_offset() -> float:
	return 0.0 if caster != null and caster.is_in_group(Groups.PLAYER) else CombatSfx.ENEMY_OFFSET_DB
