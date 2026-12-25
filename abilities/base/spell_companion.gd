class_name SpellCompanion
extends Node2D
## The creature a SUMMON spell brings: it walks beside the caster, goes after
## the enemies near them and hits one at a time. Nothing hurts it. It is drawn
## as one of the monsters, in a spirit's colour so nobody takes it for one.

## spell_name -> class -> the family of EnemyAttackProfile it looks like, one that fights by hand.
const FAMILIES := {
	"utevo res": {"knight": "stonegolem", "paladin": "jackal", "sorcerer": "shadowwolf", "druid": "giantant"},
	"utevo gran res": {"knight": "lavabehemoth", "paladin": "frostlancer", "sorcerer": "abyssdemon", "druid": "frostbear"},
}
const SPIRIT := Color(0.72, 0.95, 1.0, 0.9)
## Beside the caster, not on them.
const BESIDE := Vector2(-34, 10)
const ARRIVED := 6.0
## How much faster it walks to catch up with the caster.
const CATCH_UP := 1.6
## Left this far behind, it appears beside the caster again.
const LOST_AREAS := 1.8

var spell: SpellData
var caster: EntityBase
var target_group: StringName = Groups.ENEMY

var _sprite := AnimatedSprite2D.new()
var _profile: EnemyAttackProfile
var _target: Node2D
var _facing := "down"
var _wait := 0.0
## Seconds until the blow lands and until the attack is over; 0 between attacks.
var _impact_left := 0.0
var _attack_left := 0.0


func _init(summon: SpellData, owner_entity: EntityBase, class_id: String) -> void:
	name = "SpellCompanion"
	spell = summon
	caster = owner_entity
	var family: String = FAMILIES[spell.spell_name][class_id]
	_profile = EnemyAttackProfile.for_family(family, false)
	var frames := StageCreatures.frames_for(family)
	var figure := EnemyFigure.of(frames, &"idledown", _profile.size)
	_sprite.sprite_frames = frames
	_sprite.scale = Vector2.ONE * figure.scale
	_sprite.position.y = figure.sprite_y
	_sprite.modulate = SPIRIT
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	position = caster.position + BESIDE


func _ready() -> void:
	_sprite.play(&"idledown")


func _physics_process(delta: float) -> void:
	if not is_instance_valid(caster):
		queue_free()
		return
	_wait = maxf(_wait - delta, 0.0)
	if _attack_left > 0.0:
		_attack(delta)
		return
	_target = _nearest_enemy()
	if _target == null:
		_follow(delta)
	elif global_position.distance_to(_target.global_position) > _profile.attack_range:
		_walk(_target.global_position, spell.projectile_speed, delta)
	elif _wait <= 0.0:
		_start_attack()
	else:
		_stand()


func _follow(delta: float) -> void:
	var place := caster.global_position + BESIDE
	var left := global_position.distance_to(place)
	if left > spell.area_radius * LOST_AREAS:
		global_position = place
	elif left > ARRIVED:
		_walk(place, spell.projectile_speed * CATCH_UP, delta)
	else:
		_stand()


func _walk(to: Vector2, speed: float, delta: float) -> void:
	_facing = AnimationComponent.direction_suffix(to - global_position)
	global_position = global_position.move_toward(to, speed * delta)
	_play("walk")


func _stand() -> void:
	_play("idle")


func _play(movement: String) -> void:
	var animation := StringName(movement + _facing)
	if _sprite.animation != animation and _sprite.sprite_frames.has_animation(animation):
		_sprite.play(animation)


func _start_attack() -> void:
	_facing = AnimationComponent.direction_suffix(_target.global_position - global_position)
	var animation := StringName(_profile.attack_animation("melee", _facing))
	var frames := _sprite.sprite_frames
	var speed := maxf(frames.get_animation_speed(animation), 1.0)
	_attack_left = float(frames.get_frame_count(animation)) / speed
	_impact_left = float(_profile.impact_frame("melee")) / speed
	_wait = spell.cooldown
	_sprite.play(animation)


func _attack(delta: float) -> void:
	_attack_left -= delta
	if _impact_left > 0.0:
		_impact_left -= delta
		if _impact_left <= 0.0:
			_strike()


func _strike() -> void:
	if not is_instance_valid(_target) or not _target.has_method("take_damage"):
		return
	var lost: float = _target.call("take_damage", spell.damage * caster.damage_multiplier, spell.element)
	caster.damage_dealt.emit(spell.spell_name, lost)
	CombatSfx.play(self, CombatSfx.impact_sound(spell), _target.global_position)


## The enemy nearest to it among the ones near the caster.
func _nearest_enemy() -> Node2D:
	var nearest: Node2D = null
	var reach := INF
	for candidate in get_tree().get_nodes_in_group(target_group):
		var enemy := candidate as Node2D
		if enemy == null or caster.global_position.distance_to(enemy.global_position) > spell.area_radius:
			continue
		var distance := global_position.distance_to(enemy.global_position)
		if distance < reach:
			nearest = enemy
			reach = distance
	return nearest
