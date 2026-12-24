extends EnemyBase
class_name AnimatedEnemy

const FRAME_SIZE := 100
const ATTACK_RANGE := 20.0
const BOSS_SPEED := 28
const ENEMY_GROUND_ATTACK_SCENE: PackedScene = preload(
	"res://entities/enemies/scenes/enemy_ground_attack.tscn"
)
const ENEMY_PROJECTILE_SCENE: PackedScene = preload(
	"res://entities/enemies/scenes/enemy_attack_projectile.tscn"
)
static var _sprite_frames_cache: Dictionary = {}

@export var idle_strip: Texture2D
@export var walk_strip: Texture2D
@export var attack_01_strip: Texture2D
@export var attack_02_strip: Texture2D
@export var hurt_strip: Texture2D
@export var death_strip: Texture2D
@export var imported_sprite_frames: SpriteFrames
@export var max_health: float = 10.0
@export var max_speed: int = 40
@export var acceleration: float = 5.0
@export_range(0.0, 1.0) var drop_percent: float = 0.35

@onready var health_component: HealthComponent = $HealthComponent
@onready var velocity_component: VelocityComponent = $VelocityComponent
@onready var vial_drop_component: VialDropComponent = $VialDropComponent
@onready var hurtbox_component: HurtboxComponent = $HurtboxComponent
@onready var hit_random_audio_player: RandomStreamPlayer2DComponent = $HitRandomAudioPlayerComponent
@onready var visuals: Node2D = $Visuals
@onready var sprite: AnimatedSprite2D = $Visuals/Texture

## Which monster of enemy_roster.json this is; empty when the scene sets it up.
var roster_id := ""
## The drawing it uses, which the creature of the day goes by.
var family := ""
var _next_attack_is_primary := true
var _imported_small := false
var _facing_direction := "down"
## Colour of the monster's attacks; its own art is already coloured.
var _imported_tint := Color.WHITE
## Reach, cooldown, attack kind and projectile of this monster family.
var _profile := EnemyAttackProfile.for_family("", false)
var _attack_cooldown_remaining := 0.0
var _attack_damage := 1.0
var _attack_duration := 0.0
var _attack_impact_time := 0.0
var _attack_elapsed := 0.0
var _attack_active := false
var _attack_applied := false
var _attack_mode := "projectile"
var _attack_animation := ""
var _hit_flash_remaining := 0.0
var _attack_impact_frame := 0

func _ready() -> void:
	super._ready()
	# Danger levels make every monster of the run tougher and hit harder.
	max_health *= ApiClient.danger_health_multiplier()
	_attack_damage *= ApiClient.danger_damage_multiplier()
	health_component.max_health = max_health
	health_component.current_health = max_health
	velocity_component.max_speed = max_speed
	velocity_component.acceleration = acceleration
	vial_drop_component.drop_percent = drop_percent

	if imported_sprite_frames != null:
		_stand(imported_sprite_frames, "smallidledown" if _imported_small else "idledown", _profile.size)
		_attack_cooldown_remaining = _profile.cooldown * 0.5
	else:
		_stand(_get_sprite_frames(), "idle", "small")
	hurtbox_component.hit.connect(on_hit)
	health_component.health_decreased.connect(on_health_decreased)

## Shows the drawing in the size of its class, feet on the monster's position.
func _stand(frames: SpriteFrames, standing: StringName, size: String) -> void:
	var figure := EnemyFigure.of(frames, standing, size)
	sprite.sprite_frames = frames
	sprite.scale = Vector2.ONE * figure.scale
	sprite.position.y = figure.sprite_y
	($Visuals/ShadowComponent as Node2D).scale *= figure.bulk
	sprite.play(standing)

func _physics_process(delta: float) -> void:
	if imported_sprite_frames != null:
		_process_imported_enemy(delta)
		return

	velocity_component.accelerate_to_player()
	velocity_component.move(self)

	if abs(velocity_component.velocity.x) > 0.1:
		visuals.scale.x = -sign(velocity_component.velocity.x)

	if _play_combat_animation():
		return

	var next_animation := "walk" if velocity_component.velocity.length() > 1.0 else "idle"
	if sprite.animation != next_animation:
		sprite.play(next_animation)

func on_hit() -> void:
	hit_random_audio_player.play_random()

func on_health_decreased() -> void:
	if imported_sprite_frames == null:
		sprite.play("hurt")
		return
	var hit_animation := "hitflash" + _facing_direction
	if _imported_small and sprite.sprite_frames.has_animation("small" + hit_animation):
		hit_animation = "small" + hit_animation
	if sprite.sprite_frames.has_animation(hit_animation):
		_hit_flash_remaining = minf(
			float(sprite.sprite_frames.get_frame_count(hit_animation))
				/ maxf(sprite.sprite_frames.get_animation_speed(hit_animation), 1.0),
			0.35
		)
		sprite.play(hit_animation)

## A monster of the roster, as strong as the balance of its stage says.
func configure_imported_profile(profile: Dictionary, frames: SpriteFrames, balance: StageBalance) -> void:
	roster_id = str(profile.get("id", ""))
	imported_sprite_frames = frames
	max_health = balance.health_of(profile)
	_imported_small = bool(profile.get("small", false))
	family = str(profile.get("family", ""))
	var is_boss := bool(profile.get("boss", false))
	_imported_tint = Color(str(profile.get("tint", "#FFFFFF")))
	_attack_damage = balance.damage_of(profile)
	nature = StringName(str(profile["nature"]))
	_profile = EnemyAttackProfile.for_family(family, _imported_small)
	max_speed = BOSS_SPEED if is_boss else _profile.speed
	name = str(profile.get("name", "ImportedEnemy")).replace(" ", "")

func title() -> String:
	return StageCreatures.name_of(self)

func _play_combat_animation() -> bool:
	if sprite.animation == "hurt" and sprite.is_playing():
		return true
	if sprite.animation in ["attack_01", "attack_02"] and sprite.is_playing():
		return true

	var player := _target()
	if player == null or global_position.distance_to(player.global_position) > ATTACK_RANGE:
		return false

	var animation_name := "attack_01" if _next_attack_is_primary else "attack_02"
	_next_attack_is_primary = not _next_attack_is_primary
	sprite.play(animation_name)
	return true

func _process_imported_enemy(delta: float) -> void:
	_attack_cooldown_remaining = maxf(_attack_cooldown_remaining - delta, 0.0)
	if _hit_flash_remaining > 0.0:
		_hit_flash_remaining = maxf(_hit_flash_remaining - delta, 0.0)
		if _hit_flash_remaining > 0.0:
			return
		_attack_active = false

	if _attack_active:
		velocity_component.decelerate()
		velocity_component.move(self)
		_attack_elapsed += delta
		if not _attack_applied and _attack_elapsed >= _attack_impact_time:
			_apply_imported_attack()
			_attack_applied = true
		if _attack_elapsed >= _attack_duration:
			_attack_active = false
		return

	velocity_component.accelerate_to_player()
	velocity_component.move(self)
	_face_movement(velocity_component.velocity)

	var prefix := "small" if _imported_small else ""

	var player := _target()
	if player != null:
		var distance := global_position.distance_to(player.global_position)
		if _profile.wants_to_attack(distance, _attack_cooldown_remaining):
			_start_imported_attack(player)
			return

	var moving := velocity_component.velocity.length() > 1.0
	var animation_name := prefix + ("walk" if moving else "idle") + _facing_direction
	if sprite.sprite_frames.has_animation(animation_name) and sprite.animation != animation_name:
		sprite.play(animation_name)

## Turns to where the monster walks; standing still keeps the last facing.
func _face_movement(direction: Vector2) -> void:
	if maxf(absf(direction.x), absf(direction.y)) > 0.1:
		_facing_direction = AnimationComponent.direction_suffix(direction)

func _start_imported_attack(player: Node2D) -> void:
	_facing_direction = AnimationComponent.direction_suffix(player.global_position - global_position)
	var distance := global_position.distance_to(player.global_position)
	_attack_mode = _profile.mode_for(distance)
	_attack_animation = _profile.attack_animation(_attack_mode, _facing_direction)
	if not sprite.sprite_frames.has_animation(_attack_animation):
		return

	sprite.play(_attack_animation)
	_attack_active = true
	_attack_applied = false
	_attack_elapsed = 0.0
	_attack_cooldown_remaining = _profile.cooldown
	var frame_count := sprite.sprite_frames.get_frame_count(_attack_animation)
	var animation_speed := sprite.sprite_frames.get_animation_speed(_attack_animation)
	_attack_duration = float(frame_count) / maxf(animation_speed, 1.0)
	_attack_impact_frame = mini(_profile.impact_frame(_attack_mode), frame_count - 1)
	_attack_impact_time = float(_attack_impact_frame) / maxf(animation_speed, 1.0)

func _apply_imported_attack() -> void:
	var player := _target()
	if player == null:
		return
	var distance := global_position.distance_to(player.global_position)
	if _attack_mode == "melee":
		if distance <= _profile.attack_range:
			strike(player, _attack_damage, attack_element, title())
		return

	var direction := (player.global_position - global_position).normalized()
	if _attack_mode == "vine":
		_spawn_vine_attack(direction)
		return
	_spawn_imported_projectile(direction)

func _spawn_vine_attack(direction: Vector2) -> void:
	var entities_layer := get_tree().get_first_node_in_group(Groups.ENTITIES_LAYER) as Node
	if entities_layer == null:
		push_error("Cannot spawn a vine attack: entities_layer group was not found.")
		return
	var vine := ENEMY_GROUND_ATTACK_SCENE.instantiate() as EnemyGroundAttack
	if vine == null:
		push_error("Could not create a bush mage vine attack.")
		return
	vine.configure(direction, _attack_damage, attack_element, _imported_tint, title())
	entities_layer.add_child(vine)
	vine.global_position = global_position

func _spawn_imported_projectile(direction: Vector2) -> void:
	var entities_layer := get_tree().get_first_node_in_group(Groups.ENTITIES_LAYER) as Node
	if entities_layer == null:
		push_error("Cannot fire an imported enemy attack: entities_layer group was not found.")
		return

	var directions := _profile.shot_directions(direction)
	var frames := _profile.projectile_frames()
	for index in range(directions.size()):
		var projectile := ENEMY_PROJECTILE_SCENE.instantiate() as EnemyAttackProjectile
		if projectile == null:
			push_error("Could not instantiate an imported enemy attack projectile.")
			continue
		projectile.configure(
			directions[index],
			_attack_damage,
			attack_element,
			title(),
			frames,
			_imported_tint,
			_profile.projectile_scale,
			_profile.projectile_hit_radius,
			_profile.projectile_speed,
			_profile.projectile_turns()
		)
		entities_layer.add_child(projectile)
		var side_offset := float(index - (directions.size() - 1) / 2) * 10.0
		projectile.global_position = (
			global_position
			+ direction * 14.0
			+ direction.orthogonal() * side_offset
		)

## A monster's blow: the player's gear softens it. `attacker` is the monster's name.
static func strike(target: Node, damage: float, element: int, attacker: String) -> void:
	if target is Player:
		(target as Player).take_monster_hit(damage, element, attacker)
	elif HealthComponent.hit(target, damage) == HealthComponent.CANT_BE_HURT:
		push_error("A monster hit something that can't be hurt: %s" % target.name)

## The one the monster chases and attacks: respects forced target (taunt).
func _target() -> Node2D:
	return _find_target()

func _get_sprite_frames() -> SpriteFrames:
	var strips: Array[Texture2D] = [
		idle_strip,
		walk_strip,
		attack_01_strip,
		attack_02_strip,
		hurt_strip,
		death_strip
	]
	for strip in strips:
		if strip == null:
			push_error("%s is missing an animation strip." % name)
			return SpriteFrames.new()

	var cache_key := "|".join([
		idle_strip.resource_path,
		walk_strip.resource_path,
		attack_01_strip.resource_path,
		attack_02_strip.resource_path,
		hurt_strip.resource_path,
		death_strip.resource_path
	])
	if _sprite_frames_cache.has(cache_key):
		return _sprite_frames_cache[cache_key] as SpriteFrames

	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	_add_animation(frames, "idle", idle_strip, true)
	_add_animation(frames, "walk", walk_strip, true)
	_add_animation(frames, "attack_01", attack_01_strip, false)
	_add_animation(frames, "attack_02", attack_02_strip, false)
	_add_animation(frames, "hurt", hurt_strip, false)
	_add_animation(frames, "death", death_strip, false)

	_sprite_frames_cache[cache_key] = frames
	return frames

func _add_animation(
	frames: SpriteFrames,
	animation_name: StringName,
	strip: Texture2D,
	loops: bool
) -> void:
	if strip.get_width() % FRAME_SIZE != 0:
		push_error("%s sprite strip width must be divisible by %d." % [animation_name, FRAME_SIZE])
		return

	frames.add_animation(animation_name)
	frames.set_animation_speed(animation_name, 8.0)
	frames.set_animation_loop(animation_name, loops)

	var frame_count := int(strip.get_width() / FRAME_SIZE)
	for frame_index in range(frame_count):
		var frame := AtlasTexture.new()
		frame.atlas = strip
		frame.region = Rect2(frame_index * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
		frames.add_frame(animation_name, frame)
